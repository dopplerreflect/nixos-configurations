{ pkgs, lib, ... }:

let
  pname = "bambu-studio";

  # Releases are tagged v<version>, but the Linux assets also carry a build
  # timestamp, so a bump has to update version, buildStamp and hash together.
  # The hash is the published asset's sha256 as
  # `nix hash convert --hash-algo sha256 --to sri <asset sha256>`
  # (the GitHub releases API reports it as `digest`).
  version = "02.09.02.62";
  buildStamp = "20261124164959";

  src = pkgs.fetchurl {
    url =
      "https://github.com/bambulab/BambuStudio/releases/download/v${version}/"
      + "BambuStudio_ubu24-v${version}-${buildStamp}.AppImage";

    hash = "sha256-AanSUXnfZJXss9QCYoIysxoQz/H4mR8FKYg4Ot9oDuo=";
  };

  appimageContents = pkgs.appimageTools.extract { inherit pname version src; };

  # Locale data for the app's UI language switching, built against the same
  # glibc the FHS sandbox uses.
  locales = pkgs.glibcLocales;

  # wrapType2 runs the AppImage's AppRun inside an FHS environment. Current
  # nixpkgs no longer forwards `extraInstallCommands` to it, so the launcher
  # files are installed by the runCommandLocal below instead.
  wrapped = pkgs.appimageTools.wrapType2 {
    inherit pname version src;

    # The slicing core is self-contained, but the account login web view is
    # linked against webkit2gtk (with its libsoup3 dependency).
    extraPkgs = pkgs: [
      pkgs.webkitgtk_4_1
      pkgs.libsoup_3
    ];

    meta = {
      description = "Bambu Lab's slicing software for its FDM printers, packaged from its AppImage";
      homepage = "https://github.com/bambulab/BambuStudio";
      mainProgram = pname;
      platforms = [ "x86_64-linux" ];
    };
  };

  desktopItem = pkgs.makeDesktopItem {
    name = pname;
    desktopName = "Bambu Studio";
    genericName = "3D Printing Slicer";
    comment = "A cutting-edge, feature-rich slicing software.";
    exec = "${pname} %U";
    icon = pname;
    terminal = false;
    categories = [
      "Graphics"
      "3DGraphics"
      "Engineering"
    ];
    startupNotify = false;
    mimeTypes = [
      "model/stl"
      "model/3mf"
      "application/vnd.ms-3mfdocument"
      "application/prs.wavefront-obj"
      "application/x-amf"
      "x-scheme-handler/bambustudio"
      "x-scheme-handler/bambustudioopen"
    ];
    # Matches upstream's entry so the compositor associates the window with it.
    extraConfig.StartupWMClass = "bambu-studio";
  };
in
pkgs.runCommandLocal "${pname}-${version}"
  {
    nativeBuildInputs = [ pkgs.makeWrapper ];
    meta = wrapped.meta;
  }
  ''
    mkdir -p $out/bin

    # Upstream's AppRun already forces LC_ALL=C as a segfault workaround, but the
    # UI still calls setlocale for its language setting (en -> en_GB), and the
    # FHS sandbox ships no locale data, so that switch fails with a "missing the
    # corresponding locale" dialog. Give glibc a locale archive to read instead.
    # NixOS's glibc prefers the versioned variable, so set both names.
    makeWrapper ${wrapped}/bin/${pname} $out/bin/${pname} \
      --set LOCALE_ARCHIVE ${locales}/lib/locale/locale-archive \
      --set LOCALE_ARCHIVE_2_27 ${locales}/lib/locale/locale-archive

    install -Dm444 ${desktopItem}/share/applications/${pname}.desktop \
      "$out/share/applications/${pname}.desktop"

    # Ship every icon size the AppImage provides, renamed to the icon name the
    # desktop entry points at.
    for icon in ${appimageContents}/usr/share/icons/hicolor/*/apps/BambuStudio.png
    do
      size="$(basename "$(dirname "$(dirname "$icon")")")"
      install -Dm444 "$icon" "$out/share/icons/hicolor/$size/apps/${pname}.png"
    done
  ''
