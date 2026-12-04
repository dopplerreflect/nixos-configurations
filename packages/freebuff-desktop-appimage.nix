{ pkgs, lib, ... }:

let
  pname = "freebuff-desktop";
  version = "0.0.209";

  src = pkgs.fetchurl {
    url =
      "https://github.com/CodebuffAI/codebuff-community/releases/download/"
      + "freebuff-desktop-v${version}/Freebuff-${version}-linux-x86_64.AppImage";

    # sha256 of the published asset, as reported by
    # `nix hash convert --hash-algo sha256 --to sri <asset sha256>`.
    hash = "sha256-Y7zLT0lVkpU06RkqdDX7N/EB58PXEZHccu7aL8HaPJ8=";
  };

  appimageContents = pkgs.appimageTools.extract { inherit pname version src; };

  # wrapType2 runs the AppImage's own AppRun inside an FHS environment. Note
  # that current nixpkgs no longer forwards `extraInstallCommands` to it, so
  # the launcher files are installed by the runCommandLocal below instead.
  wrapped = pkgs.appimageTools.wrapType2 {
    inherit pname version src;

    meta = {
      description = "Freebuff Desktop coding agent, packaged from its AppImage";
      homepage = "https://github.com/CodebuffAI/codebuff-community";
      mainProgram = pname;
      platforms = [ "x86_64-linux" ];
    };
  };

  desktopItem = pkgs.makeDesktopItem {
    name = pname;
    desktopName = "Freebuff";
    genericName = "Coding Agent";
    comment = "Freebuff Desktop";
    exec = "${pname} %U";
    icon = pname;
    terminal = false;
    categories = [ "Development" ];
    startupNotify = true;
    mimeTypes = [ "x-scheme-handler/freebuff" ];
    extraConfig.StartupWMClass = "Freebuff";
  };
in
pkgs.runCommandLocal "${pname}-${version}"
  {
    nativeBuildInputs = [ pkgs.makeWrapper ];
    meta = wrapped.meta;
  }
  ''
    mkdir -p $out/bin

    # Upstream's .desktop launches with --no-sandbox (a setuid sandbox helper is
    # impossible from the read-only store), so keep those default flags.
    makeWrapper ${wrapped}/bin/${pname} $out/bin/${pname} \
      --add-flags "--no-sandbox --ozone-platform-hint=auto"

    install -Dm444 ${desktopItem}/share/applications/${pname}.desktop \
      "$out/share/applications/${pname}.desktop"

    install -Dm444 \
      ${appimageContents}/usr/share/icons/hicolor/512x512/apps/freebuff.png \
      "$out/share/icons/hicolor/512x512/apps/${pname}.png"
  ''
