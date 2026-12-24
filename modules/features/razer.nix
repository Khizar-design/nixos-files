{ config, lib, pkgs, ... }:

# Razer DeathAdder V4 Pro (1532:00bf over the HyperSpeed dongle, 1532:00be wired).
# openrazer has supported it since 3.12; libratbag/Piper does not. The daemon
# exposes DPI, DPI stages, polling rate (125–8000 Hz), battery, idle sleep and
# the low-battery threshold. The mouse has no RGB, so there is no lighting to set.
# Polychromatic is the GUI; `polychromatic-cli` does the same from a shell.
#
# DPI and polling rate set through openrazer live in the mouse's RAM, so a power
# cycle drops them. The daemon re-sends its saved copy once at startup, but that
# happens ~10 s into boot, often before the mouse has linked to the dongle, and it
# keys the save by a serial the dongle only reports when the mouse is awake. So the
# wanted values are declared here and razer-apply re-applies them over D-Bus at
# login and every couple of minutes, writing only when the mouse disagrees.
let
  cfg = config.khizar.features.razer;

  razerApply = pkgs.writeShellApplication {
    name = "razer-apply";
    runtimeInputs = [ pkgs.systemd pkgs.jq ];
    text = ''
      want_dpi=${toString cfg.dpi}
      want_poll=${toString cfg.pollRate}

      call() { busctl --user --json=short call org.razer "$@"; }

      # The daemon is D-Bus activated, so this also starts it if needed.
      serials=$(call /org/razer razer.devices getDevices | jq -r '.data[0][]') || exit 0

      for serial in $serials; do
        path="/org/razer/device/$serial"

        # Only the DeathAdder V4 Pro: 0x1532 = 5426, 0x00be = 190, 0x00bf = 191.
        vidpid=$(call "$path" razer.device.misc getVidPid | jq -r '.data[0] | map(tostring) | join(":")') || continue
        case "$vidpid" in
          5426:190|5426:191) ;;
          *) continue ;;
        esac

        # A read fails while the mouse is asleep or unlinked; try again next run.
        dpi=$(call "$path" razer.device.dpi getDPI | jq -r '.data[0] | map(tostring) | join(" ")') || continue
        if [ "$dpi" != "$want_dpi $want_dpi" ]; then
          echo "$serial: DPI $dpi -> $want_dpi"
          call "$path" razer.device.dpi setDPI qq "$want_dpi" "$want_dpi" >/dev/null || true
        fi

        poll=$(call "$path" razer.device.misc getPollRate | jq -r '.data[0]') || continue
        if [ "$poll" != "$want_poll" ]; then
          echo "$serial: poll rate $poll -> $want_poll"
          call "$path" razer.device.misc setPollRate q "$want_poll" >/dev/null || true
        fi
      done
    '';
  };
in
{
  options.khizar.features.razer = {
    enable = lib.mkEnableOption "Razer peripheral support (openrazer + Polychromatic)";

    dpi = lib.mkOption {
      type = lib.types.ints.between 100 45000;
      default = 800;
      description = "DPI (same on X and Y) that razer-apply keeps the DeathAdder V4 Pro at.";
    };

    pollRate = lib.mkOption {
      type = lib.types.enum [ 125 500 1000 2000 4000 8000 ];
      default = 8000;
      description = "Polling rate in Hz that razer-apply keeps the DeathAdder V4 Pro at.";
    };
  };

  config = lib.mkIf cfg.enable {
    hardware.openrazer = {
      enable = true;
      # Adds khizar to the openrazer group so the user daemon can reach the driver.
      users = [ "khizar" ];
    };

    environment.systemPackages = [ pkgs.polychromatic razerApply ];

    systemd.user.services.razer-apply = {
      description = "Re-apply Razer mouse DPI and polling rate";
      wants = [ "openrazer-daemon.service" ];
      after = [ "openrazer-daemon.service" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = lib.getExe razerApply;
      };
    };

    # 15 s after login gives the mouse time to link; the repeat catches a power
    # cycle or a reconnect. Note it also undoes a DPI-button change within ~2 min.
    systemd.user.timers.razer-apply = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnStartupSec = "15s";
        OnUnitActiveSec = "2min";
        AccuracySec = "10s";
      };
    };
  };
}
