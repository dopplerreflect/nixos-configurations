{ pkgs, inputs,... }:

{
  nixpkgs.overlays = [
    (self: super: {
      freecad = super.callPackage ../../programs/freecad-appimage.nix { };
      orca-slicer = super.callPackage ../../programs/orca-slicer-appimage.nix { };
      # because youtubeSupport requires deno, which was like 1.6G
      mpv = super.mpv.override { youtubeSupport = false; };
    })
  ];
  
  environment.systemPackages = with pkgs; [
    android-tools
    authenticator
    bitwarden-desktop
    blender
    btop
    bun
    inputs.dgop.packages.${pkgs.stdenv.hostPlatform.system}.default
    ffmpegthumbnailer
    freecad
    gimp3
    imv
    inkscape
    librsvg
    mpv
    nautilus
    nixd
    nixfmt
    nodejs
    openscad-unstable
    openscad-lsp
    orca-slicer
    ripgrep
    scrcpy
    stellarium
    unzip
    virt-manager
    virt-viewer
    wf-recorder
    wl-clipboard
    xwayland-satellite
    yarn    
  ];
}
