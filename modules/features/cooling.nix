{ config, lib, pkgs, ... }:

let
  cfg = config.khizar.features.cooling;
in
{
  options.khizar.features.cooling = {
    enable = lib.mkEnableOption ''
      fan control and thermal monitoring: CoolerControl (case/CPU fan curves),
      LACT (AMD GPU power limit and fan control), lm_sensors, nvme-cli, amdgpu_top
    '';

    msiNct6687 = lib.mkEnableOption ''
      the out-of-tree nct6687 driver for MSI boards with a Nuvoton NCT6687D
      Super I/O, so motherboard fan headers show up (and can be controlled)
      in sensors and CoolerControl. The in-tree nct6683 is read-only on these
      boards, so it is blacklisted to keep the two from fighting over the chip
    '';
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      programs.coolercontrol.enable = true;
      services.lact.enable = true;

      environment.systemPackages = with pkgs; [
        lm_sensors
        nvme-cli
        amdgpu_top
      ];
    }

    (lib.mkIf cfg.msiNct6687 {
      boot.extraModulePackages = [ config.boot.kernelPackages.nct6687d ];
      boot.kernelModules = [ "nct6687" ];
      boot.blacklistedKernelModules = [ "nct6683" ];
    })
  ]);
}
