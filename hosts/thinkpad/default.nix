{ pkgs, pkgs-unstable, inputs, config, lib, ... }:
{
  boot = {
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
      efi.efiSysMountPoint = "/boot/efi";
    };
    kernel = {
      sysctl = {
        "net.ipv4.ip_default_ttl" = 66;
        "net.ipv6.conf.wlp0s20f3.hop_limit" = 66;
        "net.ipv6.conf.all.hop_limit" = 66;
        "net.ipv6.conf.default.hop_limit" = 66;
      };
    };
    kernelPackages = pkgs.linuxKernel.packages.linux_zen;
    blacklistedKernelModules = [ "i2c_i801" ];
  };

  networking = {
    hostName = "thinkpad";
    nameservers = [ "9.9.9.9" ];
    dhcpcd.extraConfig = "nohook resolv.conf";
    firewall.enable = false;
    usePredictableInterfaceNames = true;
  };

  location = {
    latitude = 30.367999;
    longitude = -97.128106;
  };

  # Decrypted at activation from the encrypted files in secrets/, which are
  # encrypted to this host's SSH host key and the user's age key. The plugin reads
  # them at request time, so the keys never reach the nix store.
  age = {
    identityPaths = [
      "/etc/ssh/ssh_host_ed25519_key"
      "/home/doppler/.config/sops/age/keys.txt"
    ];
    secrets.ecowitt-credentials = {
      file = ../../secrets/ecowitt-credentials.age;
      owner = "doppler";
      mode = "0400";
    };
  };
  services = {
    avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };
    cockpit = {
      enable = true;
      # Cockpit serves plain HTTP to localhost instead of redirecting, so https
      # links are unnecessary (and trip Firefox's untrusted-certificate page).
      # The WebSocket still has its Origin checked against this list.
      allowed-origins = [ "http://localhost:9090" ];
      plugins = [ pkgs.cockpit-machines ];
    };
    devmon.enable = true;
    displayManager = {
      dux-greeter = {
        enable = true;
        compositor = {
          name = "niri";
          };
        configHome = "/home/doppler";
      };
    };
    flatpak.enable = true;
    fprintd.enable = true;
    fwupd.enable = true;
    geoclue2 = {
      enable = true;
      enableStatic = true;
      staticAltitude = 158;
      staticAccuracy = 100;
      enableWifi = false;
      whitelistedAgents = [ "firefox" ];
    };
    gnome.gnome-keyring.enable = true;
    gvfs.enable = true;
    # home-assistant = {
    #   enable = true;
    #   extraComponents = [
    #     "analytics"
    #     "default_config"
    #     "ecowitt"
    #     "isal"
    #   ];
    # };
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };
    power-profiles-daemon.enable = true;
    printing = {
      enable = true;
      listenAddresses = [ "*:631" ];
      allowFrom = [ "all" ];
      browsing = true;
      defaultShared = true;
      openFirewall = true;
      drivers = with pkgs; [
        cups-filters
        cups-browsed
        hplip
      ];
    };
    tailscale.enable = true;
    udisks2 = {
      enable = true;
      mountOnMedia = true;
    };
    upower.enable = true;
    xserver = {
      enable = true;
      autorun = false;
      xkb = {
        layout = "us";
        variant = "dvorak";
        options = "ctrl:nocaps";
      };
      excludePackages = with pkgs; [ xterm ];
    };
  };

  environment = {
    pathsToLink = [ "/share/zsh" "/share/applications" "/share/xdg-desktop-portal" ];
    sessionVariables = {
      ELECTRON_OZONE_PLATFORM_HINT = "wayland";
      PATH = [ "$HOME/.local/bin" "$HOME/.yarn/bin" ];
    };
  };
  imports = [
    inputs.agenix.nixosModules.default
    inputs.dms.nixosModules.dank-material-shell
    ./environment.systemPackages.nix
    # ./environment.systemPackages-from-nixpkgs-unstable.nix
    # ../../services/octoprint.nix
    ../../services/borg-backup.nix
    ../../services/wallpaper-manager.nix
    ../../packages/3mf-thumbnailer.nix
  ];

  security = {
    pam.services = {
      greetd.enableGnomeKeyring = true;
      login.fprintAuth = false;
      greetd.fprintAuth = false;
    };
    polkit = {
      enable = true;
      # libvirt-dbus runs as the "libvirtdbus" user and opens libvirtd's socket,
      # which authenticates via polkit; that context has no agent to prompt, so
      # authorize this one action for it explicitly.
      extraConfig = ''
        polkit.addRule(function(action, subject) {
          if (action.id == "org.libvirt.unix.manage" && subject.user == "libvirtdbus") {
            return polkit.Result.YES;
          }
        });
      '';
    };
    rtkit.enable = true;
  };

  hardware = {
    rtl-sdr.enable = true;
    graphics = {
      enable = true;
      extraPackages = with pkgs;
        [ intel-media-driver vpl-gpu-rt ];
    };
  };

  virtualisation = {
    libvirtd = {
      enable = true;
      # cockpit-machines hides its manifest unless this unit exists, and it talks
      # to libvirt over D-Bus (org.libvirt) rather than the legacy socket.
      dbus.enable = true;
    };
  };

  programs = {
    appimage = {
      enable = true;
      binfmt = true;
      package = pkgs.appimage-run.override {
        extraPkgs = pkgs: [ pkgs.webkitgtk_4_1 pkgs.libsoup_3 ];
      };
    };
    dconf.enable = true;
    dank-material-shell= {
      enable = true;
      systemd = {
        enable = true;
        restartIfChanged = true;
      };
      plugins.EcowittStation.src = ../../home/dms/plugins/EcowittStation;
    };
    # dsearch = {
    #   enable = true;
    # };
    # hyprland = {
    #   package = pkgs-unstable.hyprland;
    #   enable = true;
    #   withUWSM = true;
    # };
    niri.enable = true;
    xwayland.enable = true;
  };

  # Home Manager activation runs as a boot-time system unit (before
  # systemd-user-sessions.service, so before logind creates /run/user/1000) and
  # therefore has no XDG_RUNTIME_DIR. Its dconf step starts a private D-Bus
  # session which dbus-activates gvfsd, and gvfsd-fuse then falls back to the
  # legacy $HOME/.gvfs path. That session dies immediately, leaving a stale FUSE
  # mount that only uid 1000 may access, so the root-run borg job fails with
  # EACCES. Keep GIO off the gvfs daemon for this unit only.
  systemd.services."home-manager-doppler".environment.GIO_USE_VFS = "local";

  users = {
    mutableUsers = false;
    users.doppler = {
      isNormalUser = true;
      hashedPassword = "$y$j9T$L4WXXG1W0rCNHzFrg8Q3D0$l7NOkrjD5B/VKUrHAjmfile5hDECM1yr6SJno71/xg1";
      description = "doppler";
      extraGroups = [
        "adbusers"
        "input"
        "libvirtd"
        "networkmanager"
        "plugdev"
        "render"
        "video"
        "wheel"
      ];
      shell = pkgs.zsh;
      ignoreShellProgramCheck = true;
    };
  };

  fonts.packages = with pkgs; [
    inputs.astigmo.packages.${pkgs.stdenv.hostPlatform.system}.default
    dejavu_fonts
    font-awesome
    nerd-fonts.fira-code
  ];

  nix = {
    settings = {
      auto-optimise-store = true;
      experimental-features = ["nix-command" "flakes"];
    };
  };

  system.stateVersion = "22.05";
}
