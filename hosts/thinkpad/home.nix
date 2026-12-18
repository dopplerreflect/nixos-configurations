{ pkgs, config, inputs, ... }:
{
  home = {
    username = "doppler";
    homeDirectory = "/home/doppler";
    file = {
      "./.local/share/applications" = {
        source = ./.local/share/applications;
        recursive = true;
      };
    };
    stateVersion = "26.05";
  };

  imports = [
    inputs.dsearch.homeModules.default
    # ../../programs/hyprland
    ../../programs/freebuff-desktop-update.nix
    ../../programs/fzf.nix
    ../../programs/ghostty.nix
    ../../programs/helix.nix
    ../../programs/jujutsu.nix
    ../../programs/kitty
    ../../programs/nh.nix
    ../../programs/tmux.nix
    ../../programs/zsh.nix
  ];

  programs = {
    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
    dsearch = {
      enable = true;
    };
    firefox = {
      enable = true;
      policies = {
        PasswordManagerEnabled = false;
        OfferToSaveLogins = false;
        AutofillCreditCardEnabled = false;
        AutofillAddressEnabled = false;
        ExtensionSettings = {
          # Bitwarden Password Manager
          "{446900e4-71c2-419f-a6a7-df9c091e268b}" = {
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/bitwarden-password-manager/latest.xpi";
            installation_mode = "force_installed";
          };

          # uBlock Origin
          "uBlock0@raymondhill.net" = {
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi";
            installation_mode = "force_installed";
          };
        };
      };
    };
    google-chrome = {
      enable = true;
      commandLineArgs = [
        "--password-store=basic"
      ];
    };
  };

  dotfiles = {
    mutable = true;
    path = "${config.home.homeDirectory}/.config/nixos-configurations/home";
    sourceRoot = ../../home;
  };

  xdg.configFile = {
    # Tracked so DMS's matugen pass regenerates the dux-icons theme.
    "matugen/config.toml".source = config.dotfiles.make ../../home/matugen/config.toml;
    "matugen/dux-icons.txt".source = config.dotfiles.make ../../home/matugen/dux-icons.txt;
    niri = {
      source = config.dotfiles.make ../../home/niri;
      recursive = true;
    };
    hypr = {
      source = config.dotfiles.make ../../home/hypr;
      recursive = true;
    };
  };

  gtk = {
    enable = true;
    cursorTheme = {
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Ice";
    };
  };
}
