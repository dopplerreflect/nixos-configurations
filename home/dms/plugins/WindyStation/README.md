# Windy Station

A weather provider plugin for Dux Modular Shell (DMS) that reads a public
[Windy station](https://stations.windy.com) and feeds the weather widgets.

The station is fixed, so the location DMS sends is ignored. The plugin reports
the station's latest reading as the current conditions, plus hourly averages and
today's high and low from its recent observations. Windy keeps roughly the last
14 hours of five-minute readings, so the hourly chart covers that window;
future hours, the forecast icon and sun times are filled in by the other enabled
providers.

Station `FEAykiY` (Warren Rd, Lexington TX) is in America/Chicago. The station
id and timezone can be overridden with `WINDY_STATION_ID` and
`WINDY_STATION_TIMEZONE`.

## API key

The key is not in this repo in plaintext. `secrets/windy-api-key.age` holds it
encrypted with [agenix](https://github.com/ryantm/agenix) to this host's SSH
ed25519 key and the user's age key (`~/.config/sops/age/keys.txt`).
`age.secrets.windy-api-key` in `hosts/thinkpad/default.nix` decrypts it at
activation to `/run/agenix/windy-api-key`, owned by `doppler` with mode `0400`,
and the provider reads that file per request, so the key never lands in the nix
store.

It has two recipients: this host (`age189c6t39enexzc0wdl0cnwctcx60xhw5ntyjlhf5mrnmdsqqyzvrq6yu86c`,
from `/etc/ssh/ssh_host_ed25519_key`) and the user
(`age1d7cxya9wxd042c2waxlmu7cwg7yjacwkmjpgte0a47lkcmn0yszsjz3anx`, from
`~/.config/sops/age/keys.txt`). To rotate it:

```sh
sudo agenix -e secrets/windy-api-key.age -i /home/doppler/.config/sops/age/keys.txt
sudo nixos-rebuild switch --flake .#thinkpad
```

`WINDY_API_KEY_FILE` points the script at a different file and `WINDY_API_KEY`
overrides the file entirely (both useful when testing by hand).

## Install

With the DMS NixOS module:

```nix
programs.dank-material-shell.plugins.WindyStation.src =
  ../../home/dms/plugins/WindyStation;
```

plus `inputs.agenix.nixosModules.default` in the host imports, the `age` block
from `hosts/thinkpad/default.nix`, and `secrets/windy-api-key.age` encrypted to
the host. Then enable the plugin under Settings → Plugins, and switch the
provider on under Settings → Date, time & region → Weather → Weather providers.
Drag it in that list to set its priority against Open-Meteo and MET Norway.

## Test

```sh
echo '{"latitude":30.37,"longitude":-97.13}' \
  | WINDY_API_KEY_FILE=/run/agenix/windy-api-key ./windy-station.js
```

A non-2xx API response exits non-zero with the reason on stderr; no readings at
all prints nothing and exits 0, which DMS treats as "no forecast". If the secret
is missing or unreadable the script exits non-zero naming the path it tried.
