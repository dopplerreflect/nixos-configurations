# Windy Station

A weather provider plugin for Dux Modular Shell (DMS) that reads a public
[Windy station](https://stations.windy.com) and feeds the weather widgets.

The station is fixed, so the location DMS sends is ignored. The plugin reports
the station's latest reading as the current conditions, plus hourly averages and
today's high and low from its recent observations. Future hours, the forecast
icon and sun times are filled in by the other enabled providers.

Station `FEAykiY` (Warren Rd, Lexington TX) is in America/Chicago. The station
id and timezone can be overridden with `WINDY_STATION_ID` and
`WINDY_STATION_TIMEZONE`.

## Sources

Ecowitt's cloud API is preferred: Windy publishes this station's temperature
rounded to whole degrees Celsius, so an Ecowitt dashboard reading of 47 °F
(8.3 °C) reaches Windy as 8 °C and the widgets show 46 °F for as long as the
temperature stays in that degree. With Ecowitt credentials installed the
provider reads `device/real_time` for current conditions and `device/history`
(five-minute samples, last 24 hours) for the hourly chart and today's high and
low, which keeps tenths of a degree and matches the dashboard.

Without usable credentials, or when the Ecowitt call fails, the provider writes
the reason to stderr and falls back to the Windy station feed. Windy returns
roughly three days of five-minute readings, so the hourly chart covers that
window in fallback mode.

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

There is no `secrets.nix` in this repo, so `agenix -e` cannot know the
recipients for a new file. Encrypt it directly instead — the two recipients are
this host (from `/etc/ssh/ssh_host_ed25519_key`) and the user (from
`~/.config/sops/age/keys.txt`):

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
sudo agenix -d secrets/ecowitt-credentials.age -i /home/doppler/.config/sops/age/keys.txt
```

The `nixos-rebuild build` or `test` in the next step fails at evaluation until
`secrets/ecowitt-credentials.age` exists, since the flake references it.

To rotate either existing secret (agenix reads the recipients from the file
header, so no rules file is needed):

```sh
sudo agenix -e secrets/ecowitt-credentials.age -i /home/doppler/.config/sops/age/keys.txt
sudo nixos-rebuild test --flake .#thinkpad
```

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
Settings → Date, time & region → Weather → Weather providers. Drag it in that
list to set its priority against Open-Meteo and MET Norway.

## Test

```sh
# Preferred: Ecowitt
echo '{"latitude":30.37,"longitude":-97.13}' \
  | ECOWITT_CREDENTIALS_FILE=/run/agenix/ecowitt-credentials ./windy-station.js

# Fallback: Windy only
echo '{"latitude":30.37,"longitude":-97.13}' \
  | WINDY_API_KEY_FILE=/run/agenix/windy-api-key ./windy-station.js
```

With both credentials installed, `current.temperature_2m` should match the
Ecowitt dashboard to a tenth of a degree (`temperature_2m` is Celsius;
multiply by 9/5 and add 32 for Fahrenheit). A Windy reply is rendered as whole
degrees, which is the problem the Ecowitt path avoids.

An Ecowitt failure prints the reason on stderr and falls back to Windy; a Windy
failure (non-2xx) exits non-zero with the reason on stderr. No readings at all
prints nothing and exits 0, which DMS treats as "no forecast". If a secret is
missing or unreadable the script names the path it tried.
