#!/usr/bin/env node
// Windy Station weather provider for Dux Modular Shell (DMS).
//
// DMS runs this once per lookup with the requested location on stdin and reads an
// Open-Meteo-shaped forecast from stdout. A station is fixed to one place, so the
// location is ignored and everything comes from the station's recent observations.
//
// Ecowitt's cloud API is preferred when its credentials are available: Windy
// publishes this station's temperature rounded to whole degrees Celsius, while
// Ecowitt keeps tenths. The Windy station feed is the fallback.
//
// Override with WINDY_STATION_ID, WINDY_API_KEY, WINDY_API_KEY_FILE,
// WINDY_STATION_TIMEZONE, ECOWITT_CREDENTIALS_FILE, ECOWITT_APPLICATION_KEY,
// ECOWITT_API_KEY, ECOWITT_MAC, ECOWITT_IMEI and ECOWITT_API_BASE.

const fs = require("node:fs");

const STATION_ID = process.env.WINDY_STATION_ID || "FEAykiY";
// agenix decrypts the keys at activation, keeping them out of the repo and the store.
const API_KEY_FILE = process.env.WINDY_API_KEY_FILE || "/run/agenix/windy-api-key";
const ECOWITT_CREDENTIALS_FILE =
  process.env.ECOWITT_CREDENTIALS_FILE || "/run/agenix/ecowitt-credentials";
// The station is near Lexington, Texas.
const TIMEZONE = process.env.WINDY_STATION_TIMEZONE || "America/Chicago";
const STATION_LAT = Number(process.env.WINDY_STATION_LAT || 30.3673);
const STATION_LON = Number(process.env.WINDY_STATION_LON || -97.1273);

const ENDPOINT = `https://stations.windy.com/api/v2/opendata/station/${encodeURIComponent(STATION_ID)}/observation`;
const ECOWITT_ENDPOINT =
  process.env.ECOWITT_API_BASE || "https://api.ecowitt.net/api/v3/device";
const FETCH_TIMEOUT_MS = 10000;

const KELVIN = 273.15;
const MS_TO_KMH = 3.6;
const PA_TO_HPA = 0.01;

function fail(message) {
  process.stderr.write(`${message}\n`);
  process.exit(1);
}

function warn(message) {
  process.stderr.write(`windy station: ${message}\n`);
}

function readApiKey() {
  if (process.env.WINDY_API_KEY) return process.env.WINDY_API_KEY;
  try {
    return fs.readFileSync(API_KEY_FILE, "utf8").trim();
  } catch (error) {
    return null;
  }
}

// application_key, api_key and mac (or imei) come from ecowitt.net;
// the file is a plain "key=value" list decrypted by agenix at activation.
function readEcowittCredentials() {
  const direct = {
    applicationKey: process.env.ECOWITT_APPLICATION_KEY,
    apiKey: process.env.ECOWITT_API_KEY,
    mac: process.env.ECOWITT_MAC,
    imei: process.env.ECOWITT_IMEI,
  };
  if (direct.applicationKey && direct.apiKey && (direct.mac || direct.imei)) return direct;

  let text;
  try {
    text = fs.readFileSync(ECOWITT_CREDENTIALS_FILE, "utf8");
  } catch (error) {
    if (error.code === "ENOENT") return null;
    throw new Error(`cannot read ${ECOWITT_CREDENTIALS_FILE}: ${error.code || error.message}`);
  }

  const values = {};
  for (const line of text.split("\n")) {
    const match = /^\s*([A-Za-z_]+)\s*=\s*(.*?)\s*$/.exec(line);
    if (match) values[match[1]] = match[2];
  }

  const credentials = {
    applicationKey: values.application_key || values.applicationKey,
    apiKey: values.api_key || values.apiKey,
    mac: values.mac,
    imei: values.imei,
  };
  if (!credentials.applicationKey || !credentials.apiKey || (!credentials.mac && !credentials.imei)) {
    throw new Error(`${ECOWITT_CREDENTIALS_FILE} needs application_key, api_key and mac`);
  }
  return credentials;
}

function readStdin() {
  return new Promise((resolve) => {
    let data = "";
    process.stdin.setEncoding("utf8");
    process.stdin.on("data", (chunk) => (data += chunk));
    process.stdin.on("end", () => resolve(data));
  });
}

const isNumber = (value) => typeof value === "number" && Number.isFinite(value);

function round1(value) {
  return Math.round(value * 10) / 10;
}

// Ecowitt sends values as strings and "--" for a sensor that dropped out.
function numeric(value) {
  if (value === null || value === undefined || value === "") return null;
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
}

const LOCAL_FORMAT = new Intl.DateTimeFormat("en-US", {
  timeZone: TIMEZONE,
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  hourCycle: "h23",
});

function localParts(date) {
  const parts = {};
  for (const part of LOCAL_FORMAT.formatToParts(date)) parts[part.type] = part.value;
  return parts;
}

function localMinute(date) {
  const parts = localParts(date);
  return `${parts.year}-${parts.month}-${parts.day}T${parts.hour}:${parts.minute}`;
}

function localHour(date) {
  return `${localMinute(date).slice(0, 13)}:00`;
}

function localDate(date) {
  const parts = localParts(date);
  return `${parts.year}-${parts.month}-${parts.day}`;
}

// Ecowitt history wants a naive UTC timestamp.
function utcStamp(date) {
  return date.toISOString().slice(0, 19).replace("T", " ");
}

function utcOffsetSeconds(date) {
  const name = new Intl.DateTimeFormat("en-US", {
    timeZone: TIMEZONE,
    timeZoneName: "longOffset",
  })
    .formatToParts(date)
    .find((part) => part.type === "timeZoneName")?.value;
  const match = /GMT([+-])(\d{2}):(\d{2})/.exec(name || "");
  if (!match) return 0;
  const sign = match[1] === "-" ? -1 : 1;
  return sign * (Number(match[2]) * 3600 + Number(match[3]) * 60);
}

// Everything is normalised to the units Open-Meteo uses: °C, hPa and km/h.
function toCelsius(value, unit) {
  if (!isNumber(value)) return null;
  if (/f\b|°f|℉/i.test(unit || "")) return round1((value - 32) * (5 / 9));
  return round1(value);
}

function toHectopascal(value, unit) {
  if (!isNumber(value)) return null;
  if (/inhg/i.test(unit || "")) return round1(value * 33.8639);
  if (/mmhg/i.test(unit || "")) return round1(value * 1.33322);
  return round1(value);
}

function toKmh(value, unit) {
  if (!isNumber(value)) return null;
  if (/mph/i.test(unit || "")) return round1(value * 1.609344);
  if (/km\/h/i.test(unit || "")) return round1(value);
  if (/kn/i.test(unit || "")) return round1(value * 1.852);
  return round1(value * MS_TO_KMH);
}

// Windy reports Kelvin, m/s and Pa; Open-Meteo wants °C, km/h and hPa.
function readingsFrom(observations) {
  const data = observations.data || {};
  const timestamps = Array.isArray(data.ts) ? data.ts : [];
  const readings = [];

  for (let i = 0; i < timestamps.length; i++) {
    if (!isNumber(timestamps[i])) continue;
    const date = new Date(timestamps[i]);
    if (Number.isNaN(date.getTime())) continue;

    const kelvin = (value) => (isNumber(value) && value > 0 ? round1(value - KELVIN) : null);
    const pressure = (value) => (isNumber(value) && value > 0 ? round1(value * PA_TO_HPA) : null);
    const speed = (value) => (isNumber(value) ? round1(value * MS_TO_KMH) : null);
    const number = (value) => (isNumber(value) ? value : null);

    readings.push({
      date,
      temperature: kelvin(data.temp?.[i]),
      dewPoint: kelvin(data.dew_point?.[i]),
      humidity: number(data.rh?.[i]),
      pressure: pressure(data.pressure?.[i]),
      windSpeed: speed(data.wind?.[i]),
      windDirection: number(data.wind_dir?.[i]),
      uv: number(data.uv?.[i]),
      solar: number(data.solar_radiation?.[i]),
    });
  }

  readings.sort((a, b) => a.date - b.date);
  return readings;
}

// Ecowitt history stores each metric as { unit, list: { unixSeconds: value } }.
function ecowittReadings(history) {
  const data = history || {};
  const list = (group, metric) => data[group]?.[metric]?.list || {};

  const temperatures = list("outdoor", "temperature");
  const dewPoints = list("outdoor", "dew_point");
  const humidities = list("outdoor", "humidity");
  const pressures = list("pressure", "relative");
  const windSpeeds = list("wind", "wind_speed");
  const windDirections = list("wind", "wind_direction");
  const uvIndices = list("solar_and_uvi", "uvi");
  const solarRadiation = list("solar_and_uvi", "solar");

  const temperatureUnit = data.outdoor?.temperature?.unit;
  const dewPointUnit = data.outdoor?.dew_point?.unit;
  const pressureUnit = data.pressure?.relative?.unit;
  const windUnit = data.wind?.wind_speed?.unit;

  const readings = [];
  for (const key of Object.keys(temperatures)) {
    const seconds = Number(key);
    if (!Number.isFinite(seconds)) continue;
    const date = new Date(seconds * 1000);
    if (Number.isNaN(date.getTime())) continue;

    readings.push({
      date,
      temperature: toCelsius(numeric(temperatures[key]), temperatureUnit),
      dewPoint: toCelsius(numeric(dewPoints[key]), dewPointUnit),
      humidity: numeric(humidities[key]),
      pressure: toHectopascal(numeric(pressures[key]), pressureUnit),
      windSpeed: toKmh(numeric(windSpeeds[key]), windUnit),
      windDirection: numeric(windDirections[key]),
      uv: numeric(uvIndices[key]),
      solar: numeric(solarRadiation[key]),
    });
  }

  readings.sort((a, b) => a.date - b.date);
  return readings;
}

// Ecowitt real-time leaves are { time, unit, value } for the latest reading.
function ecowittCurrent(data) {
  const outdoor = data.outdoor || {};
  const pressure = data.pressure?.relative;
  const wind = data.wind || {};
  const solar = data.solar_and_uvi || {};

  const leaves = [
    outdoor.temperature,
    outdoor.humidity,
    outdoor.dew_point,
    pressure,
    wind.wind_speed,
    wind.wind_direction,
    solar.solar,
    solar.uvi,
  ];
  const times = leaves
    .map((leaf) => Number(leaf?.time))
    .filter((seconds) => Number.isFinite(seconds) && seconds > 0);
  if (!times.length) return null;

  return {
    date: new Date(Math.max(...times) * 1000),
    temperature: toCelsius(numeric(outdoor.temperature?.value), outdoor.temperature?.unit),
    humidity: numeric(outdoor.humidity?.value),
    dewPoint: toCelsius(numeric(outdoor.dew_point?.value), outdoor.dew_point?.unit),
    pressure: toHectopascal(numeric(pressure?.value), pressure?.unit),
    windSpeed: toKmh(numeric(wind.wind_speed?.value), wind.wind_speed?.unit),
    windDirection: numeric(wind.wind_direction?.value),
    uv: numeric(solar.uvi?.value),
    solar: numeric(solar.solar?.value),
  };
}

function average(values) {
  const present = values.filter(isNumber);
  if (!present.length) return null;
  return round1(present.reduce((sum, value) => sum + value, 0) / present.length);
}

function maximum(values) {
  const present = values.filter(isNumber);
  return present.length ? Math.max(...present) : null;
}

function minimum(values) {
  const present = values.filter(isNumber);
  return present.length ? Math.min(...present) : null;
}

// Observations are every five minutes; DMS wants one entry per local hour.
function hourlyFrom(readings) {
  const buckets = new Map();

  for (const reading of readings) {
    const key = localHour(reading.date);
    let bucket = buckets.get(key);
    if (!bucket) {
      bucket = { key, temperature: [], dewPoint: [], humidity: [], pressure: [], windSpeed: [], uv: [], solar: [] };
      buckets.set(key, bucket);
    }
    bucket.temperature.push(reading.temperature);
    bucket.dewPoint.push(reading.dewPoint);
    bucket.humidity.push(reading.humidity);
    bucket.pressure.push(reading.pressure);
    bucket.windSpeed.push(reading.windSpeed);
    bucket.uv.push(reading.uv);
    bucket.solar.push(reading.solar);
  }

  const hours = [...buckets.values()].sort((a, b) => (a.key < b.key ? -1 : 1));
  const hourly = {
    time: hours.map((hour) => hour.key),
    temperature_2m: [],
    relative_humidity_2m: [],
    dew_point_2m: [],
    wind_speed_10m: [],
    surface_pressure: [],
    uv_index: [],
    is_day: [],
  };

  for (const hour of hours) {
    hourly.temperature_2m.push(average(hour.temperature));
    hourly.relative_humidity_2m.push(average(hour.humidity));
    hourly.dew_point_2m.push(average(hour.dewPoint));
    hourly.wind_speed_10m.push(average(hour.windSpeed));
    hourly.surface_pressure.push(average(hour.pressure));
    hourly.uv_index.push(maximum(hour.uv));
    const solar = maximum(hour.solar);
    hourly.is_day.push(solar === null ? null : solar > 1 ? 1 : 0);
  }

  return hourly;
}

// DMS expects daily to start with today, so earlier days are dropped.
function dailyFrom(readings, today) {
  const days = new Map();

  for (const reading of readings) {
    const key = localDate(reading.date);
    if (key < today) continue;
    let day = days.get(key);
    if (!day) {
      day = { key, temperature: [] };
      days.set(key, day);
    }
    day.temperature.push(reading.temperature);
  }

  const sorted = [...days.values()].sort((a, b) => (a.key < b.key ? -1 : 1));
  const daily = {
    time: sorted.map((day) => day.key),
    temperature_2m_max: [],
    temperature_2m_min: [],
  };

  for (const day of sorted) {
    daily.temperature_2m_max.push(maximum(day.temperature));
    daily.temperature_2m_min.push(minimum(day.temperature));
  }

  return daily;
}

function currentFrom(reading) {
  return {
    time: localMinute(reading.date),
    temperature_2m: reading.temperature,
    relative_humidity_2m: reading.humidity,
    is_day: reading.solar === null ? null : reading.solar > 1 ? 1 : 0,
    surface_pressure: reading.pressure,
    wind_speed_10m: reading.windSpeed,
    wind_direction_10m: reading.windDirection,
  };
}

function forecastFrom({ latitude, longitude, readings, current }) {
  const hourly = hourlyFrom(readings);
  const daily = dailyFrom(readings, localDate(current.date));
  if (!hourly.time.length || !daily.time.length) return null;

  return {
    latitude,
    longitude,
    timezone: TIMEZONE,
    utc_offset_seconds: utcOffsetSeconds(current.date),
    current: currentFrom(current),
    hourly,
    daily,
  };
}

async function windyForecast() {
  const apiKey = readApiKey();
  if (!apiKey) {
    fail(`windy station: cannot read API key from ${API_KEY_FILE}`);
  }

  const url = `${ENDPOINT}?key=${encodeURIComponent(apiKey)}`;
  const response = await fetch(url, {
    headers: {
      Accept: "application/json",
      "User-Agent": "dux-shell-windy-station/1.0 (+https://stations.windy.com)",
    },
    signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
  });
  if (!response.ok) fail(`windy station: HTTP ${response.status}`);

  const observations = await response.json();
  const readings = readingsFrom(observations);
  // No output with exit 0 is "no forecast": the providers below answer instead.
  if (!readings.length) return null;

  const latest = readings[readings.length - 1];
  const header = observations.header || {};
  return forecastFrom({
    latitude: header.lat,
    longitude: header.lon,
    readings,
    current: latest,
  });
}

async function ecowittRequest(credentials, endpoint, params) {
  const url = new URL(`${ECOWITT_ENDPOINT}/${endpoint}`);
  url.searchParams.set("application_key", credentials.applicationKey);
  url.searchParams.set("api_key", credentials.apiKey);
  if (credentials.mac) url.searchParams.set("mac", credentials.mac);
  else url.searchParams.set("imei", credentials.imei);
  for (const [key, value] of Object.entries(params)) url.searchParams.set(key, value);

  const response = await fetch(url, {
    headers: {
      Accept: "application/json",
      "User-Agent": "dux-shell-windy-station/1.0 (+https://ecowitt.net)",
    },
    signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
  });
  if (!response.ok) throw new Error(`HTTP ${response.status}`);

  const payload = await response.json();
  if (payload.code !== 0) throw new Error(`${payload.msg || "error"} (code ${payload.code})`);
  return payload.data || {};
}

async function ecowittForecast(credentials) {
  const units = {
    temp_unitid: "1",
    pressure_unitid: "3",
    wind_speed_unitid: "6",
  };
  const channels = "outdoor,pressure,wind,solar_and_uvi";

  const realTime = await ecowittRequest(credentials, "real_time", { ...units, call_back: channels });
  const current = ecowittCurrent(realTime);
  if (!current || current.temperature === null) throw new Error("no current temperature");

  // 5-minute history covers the last day at the finest resolution Ecowitt keeps.
  let readings = [];
  try {
    const end = new Date();
    const start = new Date(end.getTime() - 23 * 3600 * 1000);
    const history = await ecowittRequest(credentials, "history", {
      ...units,
      call_back: channels,
      cycle_type: "5min",
      start_date: utcStamp(start),
      end_date: utcStamp(end),
    });
    readings = ecowittReadings(history);
  } catch (error) {
    warn(`Ecowitt history unavailable (${error.message}); using the latest reading only`);
  }
  if (!readings.length) readings = [current];

  return forecastFrom({
    latitude: STATION_LAT,
    longitude: STATION_LON,
    readings,
    current,
  });
}

async function main() {
  await readStdin();

  let credentials = null;
  try {
    credentials = readEcowittCredentials();
  } catch (error) {
    warn(error.message);
  }

  if (credentials) {
    try {
      const forecast = await ecowittForecast(credentials);
      if (forecast) {
        process.stdout.write(JSON.stringify(forecast));
        return;
      }
    } catch (error) {
      warn(`Ecowitt unavailable (${error.message}); falling back to the Windy station feed`);
    }
  }

  const forecast = await windyForecast();
  if (forecast) process.stdout.write(JSON.stringify(forecast));
}

main().catch((error) => fail(`windy station: ${error.message}`));
