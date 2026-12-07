#!/usr/bin/env node
// Windy Station weather provider for Dux Modular Shell (DMS).
//
// DMS runs this once per lookup with the requested location on stdin and reads an
// Open-Meteo-shaped forecast from stdout. A station is fixed to one place, so the
// location is ignored and everything comes from the station's recent observations.
//
// Override with WINDY_STATION_ID, WINDY_API_KEY, WINDY_API_KEY_FILE and
// WINDY_STATION_TIMEZONE.

const fs = require("node:fs");

const STATION_ID = process.env.WINDY_STATION_ID || "FEAykiY";
// agenix decrypts the key at activation, keeping it out of the repo and the store.
const API_KEY_FILE = process.env.WINDY_API_KEY_FILE || "/run/agenix/windy-api-key";
// The station is near Lexington, Texas.
const TIMEZONE = process.env.WINDY_STATION_TIMEZONE || "America/Chicago";

const ENDPOINT = `https://stations.windy.com/api/v2/opendata/station/${encodeURIComponent(STATION_ID)}/observation`;
const FETCH_TIMEOUT_MS = 10000;

const KELVIN = 273.15;
const MS_TO_KMH = 3.6;
const PA_TO_HPA = 0.01;

function fail(message) {
  process.stderr.write(`${message}\n`);
  process.exit(1);
}

function readApiKey() {
  if (process.env.WINDY_API_KEY) return process.env.WINDY_API_KEY;
  try {
    return fs.readFileSync(API_KEY_FILE, "utf8").trim();
  } catch (error) {
    fail(`windy station: cannot read API key from ${API_KEY_FILE}: ${error.code || error.message}`);
  }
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

async function main() {
  await readStdin();

  const apiKey = readApiKey();
  if (!apiKey) fail(`windy station: ${API_KEY_FILE} is empty`);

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
  if (!readings.length) return;

  const latest = readings[readings.length - 1];
  const hourly = hourlyFrom(readings);
  const daily = dailyFrom(readings, localDate(latest.date));
  if (!hourly.time.length || !daily.time.length) return;

  const current = {
    time: localMinute(latest.date),
    temperature_2m: latest.temperature,
    relative_humidity_2m: latest.humidity,
    is_day: latest.solar === null ? null : latest.solar > 1 ? 1 : 0,
    surface_pressure: latest.pressure,
    wind_speed_10m: latest.windSpeed,
    wind_direction_10m: latest.windDirection,
  };

  const header = observations.header || {};
  process.stdout.write(
    JSON.stringify({
      latitude: header.lat,
      longitude: header.lon,
      timezone: TIMEZONE,
      utc_offset_seconds: utcOffsetSeconds(latest.date),
      current,
      hourly,
      daily,
    })
  );
}

main().catch((error) => fail(`windy station: ${error.message}`));
