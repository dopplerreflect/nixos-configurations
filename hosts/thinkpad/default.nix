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

  # systemd.network.links = {
  #   "10-internet" = {
  #     matchConfig.PermanentMACAddress = "a0:ce:c8:de:a0:43";
  #     linkConfig.Name = "eth0";
  #   };
  #   "11-internet" = {
  #     matchConfig.PermanentMACAddress = "54:05:db:a6:f2:9c";
  #     linkConfig.Name = "eth1";
  #   };
  #   "12-internet" = {
  #     matchConfig.PermanentMACAddress = "3c:9c:0f:fc:0c:51";
  #     linkConfig.Name = "wifi";
  #   };
  # };

  location = {
    latitude = 30.367999;
    longitude = -97.128106;
  };
  services = {
    avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };
    devmon.enable = true;
    displayManager = {
      dms-greeter = {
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
    # so niri does not enable it:
    gnome.gnome-keyring.enable = lib.mkForce false;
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
    inputs.dms.nixosModules.dank-material-shell
    ./environment.systemPackages.nix
    ./environment.systemPackages-from-nixpkgs-unstable.nix
    ../../services/octoprint.nix
    ../../programs/orcaslicer
  ];

  security = {
    # pam.services.greetd.enableGnomeKeyring = true;
    polkit.enable = true;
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
    libvirtd.enable = true;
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
    dejavu_fonts
    font-awesome
    nerd-fonts.fira-code
  ];

  # nixpkgs.config.allowInsecurePredicate = pkg: builtins.elem (lib.getName pkg) [ "googleearth-pro" ];

  nix = {
    settings = {
      auto-optimise-store = true;
      experimental-features = "nix-command flakes";
    };
  };

  system.stateVersion = "22.05";
}
