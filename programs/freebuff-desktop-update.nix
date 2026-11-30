{ pkgs, lib, ... }:

let
  moduleFile = ../packages/freebuff-desktop-appimage.nix;

  # Read the pinned version straight out of the package module, so the check
  # always compares against what the system actually installs.
  currentVersion =
    let
      parsed = map (line: builtins.match "[[:space:]]*version = \"([^\"]+)\";" line) (
        lib.splitString "\n" (builtins.readFile moduleFile)
      );
      found = builtins.filter (match: match != null) parsed;
    in
    if found == [ ] then
      throw "freebuff-desktop-update: no version = \"…\"; found in ${toString moduleFile}"
    else
      builtins.head (builtins.head found);

  check = pkgs.writeShellApplication {
    name = "freebuff-desktop-update-check";
    runtimeInputs = with pkgs; [
      coreutils
      gawk
      git
      gnused
      libnotify
    ];
    text = builtins.readFile ../scripts/freebuff-desktop-update-check.sh;
  };
in
{
  # Also runnable by hand: freebuff-desktop-update-check
  home.packages = [ check ];

  systemd.user.services.freebuff-desktop-update = {
    Unit.Description = "Check for a newer Freebuff Desktop release";
    Service = {
      Type = "oneshot";
      ExecStart = "${check}/bin/freebuff-desktop-update-check ${currentVersion}";
    };
  };

  systemd.user.timers.freebuff-desktop-update = {
    Unit.Description = "Daily check for a newer Freebuff Desktop release";
    Timer = {
      Unit = "freebuff-desktop-update.service";
      OnCalendar = "daily";
      RandomizedDelaySec = "1h";
      Persistent = true;
    };
    Install.WantedBy = [ "timers.target" ];
  };
}
