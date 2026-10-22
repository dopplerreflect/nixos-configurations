{ config, pkgs, ... }:

let
  brotherAds2200Driver = pkgs.stdenv.mkDerivation rec {
    pname = "brother-ads2200-driver";
    version = "0.1.15-1";

    src = pkgs.fetchurl {
      url = "https://download.brother.com/welcome/dlf103483/brscanads2200ads2700w-0.1.15-1.x86_64.rpm";
      sha256 = "sha256-uHIoRaXPEF4sCCIx96an6NyQzOjCS9tyeGljZIFKa/E=";
    };

    nativeBuildInputs = [ pkgs.rpmextract pkgs.autoPatchelfHook ];
    
    buildInputs = [ 
      pkgs.libusb1 
      pkgs.libusb-compat-0_1 
      pkgs.libjpeg 
      pkgs.stdenv.cc.cc.lib 
    ];

    unpackPhase = "rpmextract $src";

    installPhase = ''
      mkdir -p $out/lib/sane $out/etc/sane.d
      
      # Copy the library binary out of the extracted directory tree
      cp usr/lib64/sane/libsane-BrotherADS2200.so.1.0.25 $out/lib/sane/
      
      # Build all standard symlinks SANE looks for
      ln -s libsane-BrotherADS2200.so.1.0.25 $out/lib/sane/libsane-BrotherADS2200.so.1
      ln -s libsane-BrotherADS2200.so.1.0.25 $out/lib/sane/libsane-BrotherADS2200.so
      ln -s libsane-BrotherADS2200.so.1.0.25 $out/lib/sane/libsane-brotherads2200.so.1
      ln -s libsane-BrotherADS2200.so.1.0.25 $out/lib/sane/libsane-brotherads2200.so
      
      # Populate the hardware configuration maps
      echo "usb" > $out/etc/sane.d/BrotherADS2200.conf
      echo "usb" > $out/etc/sane.d/brotherads2200.conf

      # Create a custom local dll.conf map inside the store directory
      echo "BrotherADS2200" > $out/etc/sane.d/dll.conf
      echo "brotherads2200" >> $out/etc/sane.d/dll.conf
    '';
  };
in
{
  hardware.sane = {
    enable = true;
    extraBackends = [ brotherAds2200Driver ];
  };

  # Force the custom path definitions over the system defaults
  environment.variables = {
    SANE_BACKENDS_PFX = "${brotherAds2200Driver}";
    SANE_CONFIG_DIR = pkgs.lib.mkForce "${brotherAds2200Driver}/etc/sane.d";
  };

  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="04f9", ATTR{idProduct}=="03fb", MODE="0664", GROUP="scanner", ENV{libsane_matched}="yes"
  '';

  users.users.gail.extraGroups = [ "scanner" "lp" ];

  environment.systemPackages = [ pkgs.simple-scan ];
}
