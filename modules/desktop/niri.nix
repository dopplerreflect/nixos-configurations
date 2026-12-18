{ config, lib, pkgs, ...}:
{
  # config = lib.mkIf (config.desktop.compositor == "niri") {
    programs.niri.enable = true;
  # };
}
