{ pkgs, ... }:

{
  hardware = {
    enableRedistributableFirmware = true;

    graphics = {
      enable = true;
      extraPackages = [ pkgs.intel-media-driver ];
    };
  };

  fileSystems = {
    "/".options = [ "noatime" ];
    "/boot".options = [
      "nosuid"
      "nodev"
      "noexec"
    ];
  };

  zramSwap = {
    enable = true;
    memoryPercent = 100;
  };

  # Takas RAM icinde oldugu icin cekirdek takasi dosya onbellegine tercih eder.
  boot.kernel.sysctl = {
    "vm.swappiness" = 180;
    "vm.watermark_boost_factor" = 0;
    "vm.watermark_scale_factor" = 125;
    "vm.page-cluster" = 0;
  };

  systemd.oomd.enableUserSlices = true;
}
