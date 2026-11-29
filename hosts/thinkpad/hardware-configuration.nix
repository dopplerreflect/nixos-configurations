{
  config,
  lib,
  modulesPath,
  ...
}:
let
  # Set to true only when reinstalling on top of the disko layout in
  # ./disk.nix (boot the installer ISO, then `disko --mode destroy,format,mount
  # --flake <repo>#thinkpad`). While false, this file keeps the current
  # UUID-based fileSystems/swapDevices, so the running system stays
  # rebuildable and bootable.
  useDisko = false;
in
{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ]
  ++ lib.optionals useDisko [ ./disk.nix ];

  boot = {
    initrd.availableKernelModules = [
      "xhci_pci"
      "nvme"
      "usb_storage"
      "uas"
      "sd_mod"
    ];
    initrd.kernelModules = [ ];
    kernelModules = [ "kvm-intel" ];
    extraModulePackages = [ ];
  };

  # Superseded by ./disk.nix when useDisko is true.
  fileSystems = lib.mkIf (!useDisko) {
    "/" = {
      device = "/dev/disk/by-uuid/9afe5102-c564-4518-9656-08c729a09e49";
      fsType = "ext4";
    };

    "/boot/efi" = {
      device = "/dev/disk/by-uuid/0751-9365";
      fsType = "vfat";
    };
  };

  swapDevices = lib.mkIf (!useDisko) [
    { device = "/dev/disk/by-uuid/5fa5df39-5d67-4036-90b3-df0bb0cb3fd3"; }
  ];

  networking.useDHCP = lib.mkDefault true;

  powerManagement.cpuFreqGovernor = lib.mkDefault "powersave";
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
