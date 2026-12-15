{
  config,
  lib,
  pkgs,
  ...
}:

let
  # Helper to switch the Intel iGPU frequency cap between the power-saving
  # limit (600 MHz) and the full hardware maximum (gt_RP0_freq_mhz).
  igpuCap = pkgs.writeShellScript "igpu-cap" ''
    set -eu
    mode="''${1:-status}"
    for card in /sys/class/drm/card[0-9]*; do
      [ -f "$card/gt_RP0_freq_mhz" ] || continue
      [ -f "$card/gt_max_freq_mhz" ] || continue
      case "$mode" in
        full)
          rp0="$(${pkgs.coreutils}/bin/cat "$card/gt_RP0_freq_mhz")"
          printf '%s\n' "$rp0" > "$card/gt_boost_freq_mhz"
          printf '%s\n' "$rp0" > "$card/gt_max_freq_mhz"
          ;;
        cap)
          printf '600\n' > "$card/gt_max_freq_mhz"
          printf '600\n' > "$card/gt_boost_freq_mhz"
          ;;
        status)
          echo "$card: cur=$(${pkgs.coreutils}/bin/cat "$card/gt_cur_freq_mhz") min=$(${pkgs.coreutils}/bin/cat "$card/gt_min_freq_mhz") max=$(${pkgs.coreutils}/bin/cat "$card/gt_max_freq_mhz") boost=$(${pkgs.coreutils}/bin/cat "$card/gt_boost_freq_mhz") rp0=$(${pkgs.coreutils}/bin/cat "$card/gt_RP0_freq_mhz")"
          ;;
        *)
          echo "usage: igpu-cap {full|cap|status}" >&2
          exit 2
          ;;
      esac
    done
  '';

  igpuCapBin = pkgs.writeShellScriptBin "igpu-cap" ''
    set -eu
    case "''${1:-status}" in
      full | cap)
        exec /run/wrappers/bin/sudo -n ${igpuCap} "$1"
        ;;
      status)
        exec ${igpuCap} status
        ;;
      *)
        echo "usage: igpu-cap {full|cap|status}" >&2
        exit 2
        ;;
    esac
  '';
in
{
  # Power saving for the ThinkPad (i7-1270P, MX550).
  #
  # TLP is the classic ThinkPad power manager: CPU energy preference, PCIe link
  # power saving, Wi-Fi and audio power save, USB autosuspend. It manages power
  # alone (it conflicts with power-profiles-daemon, which is not enabled here).
  # Automatic AC/battery switching is disabled and the balanced (BAL / *_ON_BAT)
  # profile is used everywhere so plugging in does not switch to performance mode.
  services.tlp = {
    enable = true;
    settings = {
      TLP_AUTO_SWITCH = 0;
      TLP_PROFILE_DEFAULT = "BAL";
      TLP_PROFILE_AC = "BAL";

      # CPU: keep cores in deep C-states and turbo off (both on battery and AC).
      CPU_ENERGY_PERF_POLICY_ON_BAT = "power";
      CPU_BOOST_ON_BAT = 0;

      # Intel iGPU: cap desktop/normal work to 100-600 MHz (GameMode lifts this
      # to hardware max while a game is running, and restores 600 MHz on exit).
      INTEL_GPU_MIN_FREQ_ON_BAT = 100;
      INTEL_GPU_MAX_FREQ_ON_BAT = 600;
      INTEL_GPU_BOOST_FREQ_ON_BAT = 600;

      # PCIe links (NVMe, Wi-Fi, ...) use ASPM and runtime suspend.
      PCIE_ASPM_ON_BAT = "powersupersave";

      # Wi-Fi power save and audio codec power save.
      WIFI_PWR_ON_BAT = "on";
      SOUND_POWER_SAVE_ON_BAT = 1;

      # Keep Bluetooth radio off at startup.
      DEVICES_TO_DISABLE_ON_STARTUP = "bluetooth";

      # Battery care: stop charging at 80% to slow down wear. Delete these two
      # lines (then rebuild) or run `sudo tlp setcharge 75 100 BAT0` when you
      # need a full charge before travelling.
      START_CHARGE_THRESH_BAT0 = 75;
      STOP_CHARGE_THRESH_BAT0 = 80;
    };
  };

  environment.systemPackages = [ igpuCapBin ];

  # Allow wheel users (and GameMode hooks) to toggle the iGPU cap without a password.
  security.sudo.extraRules = [
    {
      groups = [ "wheel" ];
      commands = [
        {
          command = "${igpuCap}";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];

  # GameMode lets games automatically lift the Intel iGPU cap while leaving
  # the CPU governor policy untouched.
  programs.gamemode = {
    enable = true;
    settings = {
      general = {
        defaultgov = "powersave";
        desiredgov = "powersave";
      };
      custom = {
        start = "/run/wrappers/bin/sudo -n ${igpuCap} full";
        end = "/run/wrappers/bin/sudo -n ${igpuCap} cap";
      };
    };
  };

  # Intel thermal daemon: keeps the CPU out of pointless thermal throttling
  # and lets it run cooler at the same speed.
  services.thermald.enable = true;

  # Suspend instead of idling at ~11 W forever: after 30 minutes without any
  # input the machine suspends (video players etc. set idle inhibitors, so
  # they are not interrupted). Closing the lid already suspends by default.
  services.logind.settings.Login = {
    IdleAction = "suspend";
    IdleActionSec = "30min";
  };

  # Power off displays after 5 minutes of inactivity, lock after 10 minutes,
  # and lock before sleep (logind suspends at 30 minutes or on lid close).
  environment.etc."sway/config.d/idle.conf" = lib.mkIf config.programs.sway.enable {
    text = ''
      exec ${pkgs.swayidle}/bin/swayidle -w \
        timeout 300 '${pkgs.sway}/bin/swaymsg "output * power off"' \
          resume '${pkgs.sway}/bin/swaymsg "output * power on"' \
        timeout 600 '${pkgs.swaylock}/bin/swaylock -f -c 0a0a0a' \
        before-sleep '${pkgs.swaylock}/bin/swaylock -f -c 0a0a0a' \
        after-resume '${pkgs.sway}/bin/swaymsg "output * power on"'
    '';
  };

  # Soft-block Bluetooth rfkill devices whenever added (boot, USB probe, resume),
  # avoiding races with hci0 initialization. To use Bluetooth temporarily for a
  # session: `sudo rfkill unblock bluetooth`.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="rfkill", ATTR{type}=="bluetooth", RUN+="${pkgs.util-linux}/bin/rfkill block bluetooth"
  '';

  # nmi_watchdog off: one periodic interrupt less, and the hardlockup
  # detector is not useful on a laptop.
  boot.kernelParams = [
    "nmi_watchdog=0"
    # Let the Samsung PM9A1 enter its deepest idle power states: the kernel's
    # default 5.5 ms latency budget keeps APST out of them. 250 ms is far
    # below anything noticeable - the drive wakes in milliseconds.
    "nvme_core.default_ps_max_latency_us=250000"
  ];
}
