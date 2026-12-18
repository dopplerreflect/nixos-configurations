{config, lib, ...}:
{
  imports = [
    ./niri.nix
    ./hyprland.nix
  ];

  options.desktop.compositor = lib.mkOption {
    type = lib.types.enum [ "niri" "hyprland" ];
    default = "niri";
    description = "Wayland compositor module to enable";
  };

  
  config = {
    services.displayManager = {
      defaultSession = config.desktop.compositor;
      dux-greeter = {
        enable = true;
        compositor.name = config.desktop.compositor;
        configHome = "/home/doppler";
      };
    };
  };
}
