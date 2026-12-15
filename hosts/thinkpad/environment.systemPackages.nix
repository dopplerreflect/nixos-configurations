{ pkgs, inputs,... }:

{
  nixpkgs.overlays = [
    (self: super: {
      bambu-studio = super.callPackage ../../packages/bambu-studio-appimage.nix { };
      dux-icons = super.callPackage ../../packages/dux-icons.nix { };
      freebuff-desktop = super.callPackage ../../packages/freebuff-desktop-appimage.nix { };
      freecad = super.callPackage ../../packages/freecad-appimage.nix { };
      orca-slicer = super.callPackage ../../packages/orca-slicer-appimage.nix { };
      # because youtubeSupport requires deno, which was like 1.6G
      mpv = super.mpv.override { youtubeSupport = false; };
    })
  ];
  
  environment.systemPackages = with pkgs; [
    inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
    android-tools
    apostrophe
    authenticator
    bambu-studio
    bitwarden-desktop
    blender
    btop
    bun
    inputs.dgop.packages.${pkgs.stdenv.hostPlatform.system}.default
    dux-icons
    ffmpegthumbnailer
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.freebuff
    freebuff-desktop
    freecad
    gimp3
    imv
    inkscape
    librsvg
    inputs.mdview.packages.${pkgs.stdenv.hostPlatform.system}.default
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
