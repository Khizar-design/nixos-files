{ config, lib, pkgs, ... }:

# Razer DeathAdder V4 Pro (1532:00bf over the HyperSpeed dongle, 1532:00be wired).
# openrazer has supported it since 3.12; libratbag/Piper does not. The daemon
# exposes DPI, DPI stages, polling rate (125–8000 Hz), battery, idle sleep and
# the low-battery threshold. The mouse has no RGB, so there is no lighting to set.
# Polychromatic is the GUI; `polychromatic-cli` does the same from a shell.
{
  options.khizar.features.razer.enable =
    lib.mkEnableOption "Razer peripheral support (openrazer + Polychromatic)";

  config = lib.mkIf config.khizar.features.razer.enable {
    hardware.openrazer = {
      enable = true;
      # Adds khizar to the openrazer group so the user daemon can reach the driver.
      users = [ "khizar" ];
    };

    environment.systemPackages = [ pkgs.polychromatic ];
  };
}
