# NixOS Configurations

One flake that builds every machine. `flake.nix` declares the inputs and one
`nixosConfigurations` output per machine. `hosts/common.nix` holds what all
machines share: DNS and NetworkManager, the America/Chicago time zone, ssh,
unfree packages and the nix-community substituters.

## Hosts

| Output | Machine | Summary |
| --- | --- | --- |
| `thinkpad` | main laptop, Intel CPU | niri and DMS, Home Manager for `doppler`, agenix secrets, daily borg backup to a removable disk, AppImage packages from `packages/` |
| `pi` | Raspberry Pi 4 | wifi hotspot for the weather station (`create_ap`), tailscale, an `ecowitt` systemd service, Home Manager for `doppler` |
| `nixos` | mom's laptop | niri and DMS, auto-login as `gail`, a scanner module, no Home Manager |
| `iso` | installer CD | minimal image with borgbackup, git, helix and disko, dvorak console |

`hosts/nixos-qemu/` has a config for a test VM, but no flake output builds it.

## Layout

| Path | Contents |
| --- | --- |
| `flake.nix` | inputs and host outputs |
| `hosts/` | one directory per machine, plus the shared `common.nix` |
| `programs/` | program modules: zsh, helix, neovim, tmux, git, jujutsu, kitty, ghostty, nh. The thinkpad loads them through Home Manager; the pi imports `nh.nix` directly |
| `packages/` | package definitions and overrides, mostly AppImages: Bambu Studio, FreeCAD, Orca Slicer, dux-icons |
| `services/` | system services: the borg backup job, and an OctoPrint module that no host imports |
| `home/` | dotfiles for niri, DMS and matugen |
| `secrets/` | encrypted secrets, with the recipients in `agenix-rules.nix` |

The `dotfiles` option comes from the `dots` input. Home Manager links the files
in `home/` into `~/.config/` with `mutable = true`, so a live config is a
symlink to the file in this checkout (`dotfiles.path` is
`~/.config/nixos-configurations/home`). An edit on either side writes the same
file.

The `dms` input points at a local checkout of dux-shell
(`git+file:///home/doppler/Code/dux-shell`), so a build uses whatever is checked
out there. The `dgop` input supplies the Go helper, and `llm-agents` supplies the
freebuff CLI.

## Rebuild

`programs/nh.nix` sets the flake path to this directory, so `nh` works from any
directory:

```sh
nh os build   # build only
nh os test    # build, then activate until the next boot
nh os switch  # build, then make it the boot default
```

Use `build` to check the config. Use `test` to try it, and remember that the
change is gone after a reboot. Name another host with an attribute path, for
example `nh os build ~/.config/nixos-configurations#pi`.

`nh os switch` changes the running system and the boot default. Prefer `build`
and `test`, and treat `switch` as the last step.

## Secrets

Secrets are encrypted with [agenix](https://github.com/ryantm/agenix) and land in
`/run/agenix/` at activation. `agenix-rules.nix` lists the recipients, and
[`secrets/README.md`](secrets/README.md) shows how to add, read and rotate a
secret.
