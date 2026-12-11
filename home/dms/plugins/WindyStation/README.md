# Windy Station

A weather provider plugin for Dux Modular Shell (DMS) that reports the current
conditions of an Ecowitt station and leaves the forecast to the next provider,
Open-Meteo by default.

The station is fixed, so the location DMS sends is ignored.

## How the two halves are split

DMS asks the enabled weather providers at once. The first one in the list that
answers is the source, and the later ones fill in every reading the source leaves
empty. This provider reports the station's current conditions and the hour and day
slots of a seven-day window, with no readings in those slots:

- The current panes (current conditions, readings) use `current`: the station's
  temperature, humidity, pressure, wind and day or night flag.
- The hourly and daily panes use the hourly and daily slots, which Open-Meteo
  fills in full. DMS fills or computes the sun and moon times itself.

Readings the station has no sensor for, such as the weather code and the feels-like
temperature, come from the same provider.

So the plugin must stand above Open-Meteo (or another forecast provider) in
Settings → Weather → Weather providers, and that provider must stay enabled. DMS
gives the other providers three seconds after this one answers, so with Open-Meteo
switched off or slow, the hourly and daily panes stay empty.

The station's own history is not used. The seven-day window is the one Open-Meteo
answers for (`forecast_days=7` in the shell); with a different setting there, the
days beyond it would stay empty.

## Sources of the current conditions

Ecowitt's cloud API is preferred: Windy publishes this station's temperature
rounded to whole degrees Celsius, so an Ecowitt dashboard reading of 47 °F
(8.3 °C) reaches Windy as 8 °C and the widgets show 46 °F for as long as the
temperature stays in that degree. With Ecowitt credentials installed the provider
reads `device/real_time`, which keeps tenths of a degree and matches the dashboard.

Without usable credentials, or when the Ecowitt call fails, the provider writes the
reason to stderr and uses the latest reading of the Windy station feed instead.
Windy returns about three days of five-minute readings; only the latest is used.

Station `FEAykiY` (Warren Rd, Lexington TX) is in America/Chicago. The station id
and timezone can be overridden with `WINDY_STATION_ID` and
`WINDY_STATION_TIMEZONE`.

## API keys

Neither key is in this repo in plaintext. Both files in `secrets/` are encrypted
with [agenix](https://github.com/ryantm/agenix) to this host's SSH ed25519 key
and the user's age key (`~/.config/sops/age/keys.txt`). The `age` block in
`hosts/thinkpad/default.nix` decrypts them at activation to `/run/agenix/`, owned
by `doppler` with mode `0400`, and the provider reads the file per request, so
the keys never land in the nix store.

| Secret | Decrypts to | Used for |
| --- | --- | --- |
| `secrets/windy-api-key.age` | `/run/agenix/windy-api-key` | Windy fallback |
| `secrets/ecowitt-credentials.age` | `/run/agenix/ecowitt-credentials` | Preferred source |

The Windy key is a single string. The Ecowitt file is a `key=value` list:

```
application_key=...
api_key=...
mac=XX:XX:XX:XX:XX:XX
```

Use `imei=` instead of `mac=` for a device that reports an IMEI. Both keys come
from ecowitt.net under User Center → Private Center → API Keys; the MAC is shown
in the WS View Plus app or the device list on ecowitt.net.

### Creating the Ecowitt secret

`agenix-rules.nix` in the repo root lists the two recipients: this host (from
`/etc/ssh/ssh_host_ed25519_key`) and the user (from
`~/.config/sops/age/keys.txt`). `agenix` looks the secret up by the name you
type, so run these commands from the repo root and give the path relative to it.
A path typed from another directory, or an absolute path, does not match a name
in the rules file. Encrypt a new file directly:

```sh
umask 077
cat > /tmp/ecowitt-credentials <<'EOF'
application_key=…
api_key=…
mac=XX:XX:XX:XX:XX:XX
EOF
nix shell nixpkgs#age -c age \
  -r age189c6t39enexzc0wdl0cnwctcx60xhw5ntyjlhf5mrnmdsqqyzvrq6yu86c \
  -r age1d7cxya9wxd042c2waxlmu7cwg7yjacwkmjpgte0a47lkcmn0yszsjz3anx \
  -o secrets/ecowitt-credentials.age /tmp/ecowitt-credentials
rm /tmp/ecowitt-credentials
```

The host build fails at evaluation until `secrets/ecowitt-credentials.age`
exists, since the flake references it.

### Reading and rotating the secrets

Follow `secrets/README.md`: `age -d` to read a file, `agenix -e` to change one
value, `agenix -r` to rekey every file.

### Environment overrides

- `WINDY_API_KEY_FILE` / `WINDY_API_KEY` — Windy key file, or the key itself.
- `ECOWITT_CREDENTIALS_FILE` — defaults to `/run/agenix/ecowitt-credentials`.
- `ECOWITT_APPLICATION_KEY`, `ECOWITT_API_KEY`, `ECOWITT_MAC` (or
  `ECOWITT_IMEI`) — use these instead of the file, useful by hand.
- `ECOWITT_API_BASE` — point at a fixture server when testing the parser.

## Install

With the DMS NixOS module:

```nix
programs.dank-material-shell.plugins.WindyStation.src =
  ../../home/dms/plugins/WindyStation;
```

plus `inputs.agenix.nixosModules.default` in the host imports, the `age` block
from `hosts/thinkpad/default.nix`, and the encrypted files in `secrets/`. Then
enable the plugin under Settings → Plugins, and switch the provider on under
Settings → Date, time & region → Weather → Weather providers. Put it above
Open-Meteo and keep Open-Meteo enabled.

A change to the script needs a rebuild, because the Nix module installs the
plugin from the store.

## Test

```sh
# Preferred: Ecowitt
echo '{"latitude":30.37,"longitude":-97.13}' \
  | ECOWITT_CREDENTIALS_FILE=/run/agenix/ecowitt-credentials ./windy-station.js

# Fallback: Windy only
echo '{"latitude":30.37,"longitude":-97.13}' \
  | WINDY_API_KEY_FILE=/run/agenix/windy-api-key ./windy-station.js
```

The output holds `current` with the station's readings, and seven days of
`hourly.time` and `daily.time` with no values in them. `current.temperature_2m`
is Celsius; multiply by 9/5 and add 32 for Fahrenheit, and it should match the
Ecowitt dashboard to a tenth of a degree. A Windy reply is rendered as whole
degrees, which is the problem the Ecowitt path avoids.

The merged result is what the shell shows: with Open-Meteo after this provider,
`filled` lists `openmeteo` and every hour and day slot holds Open-Meteo's
forecast. An Ecowitt failure prints the reason on stderr and falls back to Windy;
a Windy failure (non-2xx) exits non-zero with the reason on stderr. If a secret is
missing or unreadable the script names the path it tried.
