{ pkgs, lib, ... }:

let
  pname = "freecad-appimage";
  version = "weekly-2026.11.26";

  src = pkgs.fetchurl {
    url = "https://github.com/FreeCAD/FreeCAD/releases/download/${version}/FreeCAD_${version}-Linux-x86_64.AppImage";
    hash = "sha256-40DdnRmu0rG49Y2/EuSc9HEDrIXmFqTQIGVov45KtcU=";
  };

  appimageContents = pkgs.appimageTools.extract { inherit pname version src; };

  # wrapType2 runs the AppImage's AppRun inside an FHS environment. Current
  # nixpkgs no longer forwards `extraInstallCommands` to it, so the launcher
  # files are installed by the runCommandLocal below instead.
  wrapped = pkgs.appimageTools.wrapType2 {
    inherit pname version src;

    # Add any extra libraries the AppImage expects from the host system
    extraPkgs =
      pkgs: with pkgs; [
        libGL
        libxkbcommon
        wayland
        mesa
        intel-media-driver
      ];

    meta = with lib; {
      description = "General purpose Open Source 3D CAD/MCAD/CAx/CAE/PLM modeler (AppImage)";
      homepage = "https://www.freecad.org/";
      license = licenses.lgpl2Plus;
      mainProgram = pname;
      platforms = [ "x86_64-linux" ];
    };
  };
in
pkgs.runCommandLocal "${pname}-${version}"
  {
    nativeBuildInputs = [ pkgs.makeWrapper ];
    meta = wrapped.meta;
  }
  ''
    mkdir -p $out/bin

    # Wrap the binary to handle Wayland/XWayland and Intel iGPU quirks cleanly
    # (APPIMAGE/APPDIR are set by the AppImage runtime inside the FHS wrapper,
    # so clearing them here had no effect).
    makeWrapper ${wrapped}/bin/${pname} $out/bin/${pname} \
      --set QT_QPA_PLATFORM "xcb"

    # Install the .desktop file and icons so your app launcher finds it
    install -Dm444 ${appimageContents}/org.freecad.FreeCAD.desktop \
      "$out/share/applications/org.freecad.FreeCAD.desktop"
    substituteInPlace "$out/share/applications/org.freecad.FreeCAD.desktop" \
      --replace-fail 'Exec=AppRun' "Exec=${pname}"

    # Only the hicolor theme carries FreeCAD's icons; Adwaita is a bundled
    # copy of the desktop theme and is not ours to ship.
    mkdir -p "$out/share/icons"
    cp -r ${appimageContents}/usr/share/icons/hicolor "$out/share/icons/"
  ''
