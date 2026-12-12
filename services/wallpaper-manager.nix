{
  config,
  pkgs,
  ...
}:

let
  # The GitHub repository is private. Fetch it over ssh: the ssh key gives
  # access without a username or token, and https would make git ask for one.
  # Update `rev` after pushing changes to the app.
  src = fetchGit {
    url = "git+ssh://git@github.com/dopplerreflect/wallpaper-manager.git";
    rev = "5efe78f82882501f9491c8d9f585e8a9b9e25512";
  };

  wallpaper-manager = pkgs.stdenv.mkDerivation {
    pname = "wallpaper-manager";
    version = src.shortRev;

    inherit src;

    nativeBuildInputs = [
      pkgs.nodejs_22
      pkgs.yarnConfigHook
      pkgs.yarnBuildHook
    ];

    yarnOfflineCache = pkgs.fetchYarnDeps {
      yarnLock = "${src}/yarn.lock";
      # hash = lib.fakeHash;
      hash = "sha256-vr1SmoBniQeIcGlbeLFzeGpdEx7aJ83qMHEUlocTLnI=";
    };

    installPhase = ''
      runHook preInstall
      mkdir -p $out/lib/wallpaper-manager
      cp -r build/. $out/lib/wallpaper-manager/
      runHook postInstall
    '';
  };

  # `uid` is null unless the host sets it explicitly; the normal user gets
  # uid 1000 at activation.
  uid = config.users.users.doppler.uid;
  runtimeDir = "/run/user/${if uid == null then "1000" else toString uid}";
in
{
  systemd.services.wallpaper-manager = {
    description = "Wallpaper Manager";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];
    path = [ pkgs.nodejs pkgs.imagemagick ];

    serviceConfig = {
      Type = "simple";
      User = "doppler";
      WorkingDirectory = "${wallpaper-manager}/lib/wallpaper-manager";
      ExecStart = "${pkgs.nodejs_22}/bin/node ${wallpaper-manager}/lib/wallpaper-manager/index.js";

      # 7391 is not a common web development port. The app manages local files
      # without authentication, so it listens on loopback only.
      Environment = [
        "HOST=127.0.0.1"
        "PORT=7391"
        "NODE_ENV=production"
        "WALLPAPER_MANAGER_VERSION=${src.shortRev}"
        # The app runs `dms ipc call wallpaper set`, which is installed in the
        # system profile and needs the desktop session's bus.
        "PATH=/run/current-system/sw/bin:${pkgs.nodejs_22}/bin"
        "XDG_RUNTIME_DIR=${runtimeDir}"
        "DBUS_SESSION_BUS_ADDRESS=unix:path=${runtimeDir}/bus"
      ];

      Restart = "on-failure";
      RestartSec = "5s";
      PrivateTmp = true;
    };
  };
}
