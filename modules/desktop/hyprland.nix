{ config, lib, pkgs, ...}:
{
  # config = lib.mkIf (config.desktop.compositor == "hyprland") {
    programs.hyprland.enable = true;
  # };
}
