{ pkgs, lib, ... }:

let
  jobName = "borgbackup-job-media-backup";
  repo = "/media/Backup/borg/thinkpad";
in
{
  services.borgbackup.jobs.media-backup = {
    inherit repo;
    encryption.mode = "none";
    compression = "auto,zstd";

    paths = [
      "/home/doppler"
      "/etc"
    ];

    exclude = [
      "/home/doppler/.cache"
      "/home/doppler/.config/mozilla/firefox/firefox-mpris"
      "/home/doppler/.config/VSCodium"
      "/home/doppler/.gvfs"
      "/home/doppler/.local/share/Trash"
      "/home/doppler/.mozilla/firefox/*/storage"
      "/home/doppler/.ollama"
      "/home/doppler/.thunderbird"
      "*.iso"
      "*.img"
      "*.qcow2"
      "*/node_modules"
      "*/.direnv"
      "*/.venv"
      "*/__pycache__"
    ];

    # The repo lives on a removable disk; don't have systemd-tmpfiles create a
    # stub of it on the root filesystem at boot when the disk is not plugged in.
    removableDevice = true;

    # Fire the timer immediately after a missed run instead of skipping it.
    persistentTimer = true;

    startAt = "daily";

    prune.keep = {
      daily = 7;
      weekly = 4;
      monthly = 6;
    };

    preHook = ''
      ${pkgs.util-linux}/bin/mountpoint -q /media/Backup || {
        echo "/media/Backup is not mounted, skipping backup" >&2
        exit 1
      }
      # borg init needs the parent directory of the repo to exist.
      ${pkgs.coreutils}/bin/mkdir -p /media/Backup/borg
    '';
  };

  # The borg module always adds the repo path to ReadWritePaths, and systemd
  # refuses to start a unit whose ReadWritePaths entries do not exist yet (the
  # namespace setup fails with 226/NAMESPACE before the script runs, so preHook
  # never gets a chance to complain). Grant write access to the mount point
  # instead: borg then creates the repo below it, and when the disk is absent
  # the preHook reports it properly.
  systemd.services.${jobName}.serviceConfig.ReadWritePaths = lib.mkForce [
    "/root/.config/borg"
    "/root/.cache/borg"
    "/media"
  ];
}
