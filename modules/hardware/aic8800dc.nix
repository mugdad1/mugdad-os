# AIC8800DC USB Wi-Fi (Tenda W311MI v6.0 and similar).
#
# The stick enumerates first as a USB mass-storage "driver CD" (a69c:5721) that
# holds a Windows Setup.exe; udev ejects it, it re-enumerates as 2604:0013, and
# the out-of-tree aic8800_fdrv module binds. The in-tree kernel has no aic8800
# support, so the module is built against the running kernel.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.hardware.aic8800dc;

  driver = pkgs.callPackage ../../pkgs/aic8800dc.nix {
    kernel = config.boot.kernelPackages.kernel;
  };

  # Every mass-storage product ID the upstream driver knows about.
  massStorageIds = [
    "5721"
    "5722"
    "5723"
    "5724"
    "5725"
    "5726"
    "5727"
    "572a"
    "572c"
    "572f"
  ];
in {
  options.hardware.aic8800dc.enable = lib.mkEnableOption "the AIC8800DC USB Wi-Fi driver";

  config = lib.mkIf cfg.enable {
    boot.extraModulePackages = [driver];

    # aic8800_fdrv depends on helpers exported by aic_load_fw, so modprobe
    # pulls both in; only fdrv ever binds to the Wi-Fi interface.
    boot.kernelModules = ["aic8800_fdrv"];

    # fdrv reads firmware with filp_open() from a hardcoded /lib/firmware,
    # which does not exist on NixOS and would be zstd-compressed anyway. Point
    # the driver at the package's uncompressed blobs directly.
    boot.extraModprobeConfig = "options aic_load_fw aic_fw_path=${driver}/lib/firmware";

    services.udev.extraRules =
      lib.concatMapStringsSep "\n" (id: ''
        ACTION=="add", SUBSYSTEM=="block", ENV{DEVTYPE}=="disk", KERNEL=="sd*", ATTRS{idVendor}=="a69c", ATTRS{idProduct}=="${id}", SYMLINK+="aicudisk", RUN+="${lib.getBin pkgs.util-linux}/bin/eject /dev/%k"
      '')
      massStorageIds;
  };
}
