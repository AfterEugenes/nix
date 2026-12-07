{ pkgs, ... }:

{
  # Power saving for the ThinkPad (i7-1270P, MX550 on nouveau).
  #
  # TLP is the classic ThinkPad power manager. It switches policy between AC
  # and battery: CPU energy preference, PCIe link power saving, Wi-Fi and
  # audio power save, USB autosuspend. It manages power alone (it conflicts
  # with power-profiles-daemon, which is not enabled here).
  services.tlp = {
    enable = true;
    settings = {
      # CPU: frugal on battery, responsive on AC. On battery the cores stay
      # in deep C-states and turbo is off.
      CPU_ENERGY_PERF_POLICY_ON_BAT = "power";
      CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
      CPU_BOOST_ON_BAT = 0;
      CPU_BOOST_ON_AC = 1;

      # PCIe links (NVMe, Wi-Fi, ...) use ASPM and runtime suspend on battery.
      PCIE_ASPM_ON_BAT = "powersupersave";

      # Wi-Fi power save and audio codec power save on battery only.
      WIFI_PWR_ON_BAT = "on";
      SOUND_POWER_SAVE_ON_BAT = 1;

      # Battery care: stop charging at 80% to slow down wear. Delete these two
      # lines (then rebuild) or run `sudo tlp setcharge 75 100 BAT0` when you
      # need a full charge before travelling.
      START_CHARGE_THRESH_BAT0 = 75;
      STOP_CHARGE_THRESH_BAT0 = 80;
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

  # Disable the NVIDIA MX550 completely. Every display output is wired to the
  # Intel iGPU (verified: card2-eDP-1, DP-*, HDMI-A-1), and the card's only
  # use would be CUDA - which needs the proprietary driver anyway (it runs on
  # nouveau today). Removing its PCI functions (the GPU and its HD-audio
  # function) powers the chip off instead of leaving it idling. Runs at boot
  # and again right after `nixos-rebuild switch`, so no reboot needed.
  # To get the GPU back: delete this block, rebuild, reboot. The BIOS option
  # "Discrete Graphics: Integrated" does the same thing even more thoroughly.
  systemd.services.disable-nvidia-dgpu = {
    description = "Power off the unused NVIDIA dGPU (MX550)";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      for dev in /sys/bus/pci/devices/*; do
        if [ "$(${pkgs.coreutils}/bin/cat "$dev/vendor" 2>/dev/null)" = "0x10de" ]; then
          echo 1 > "$dev/remove" || true
        fi
      done
    '';
  };

  # Bluetooth radio soft-blocked at boot (no BT devices in use). When it is
  # needed once: `sudo rfkill unblock bluetooth` (reverts at next boot).
  systemd.services.disable-bluetooth = {
    description = "Keep the Bluetooth radio off at boot";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      ${pkgs.util-linux}/bin/rfkill block bluetooth
    '';
  };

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
