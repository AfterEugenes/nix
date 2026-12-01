{ pkgs, config, ... }:

# All ThinkPad-specific audio (this machine: Intel Tiger Lake HDA controller
# 8086:51c8, Realtek ALC257 on HDA, plus a 2-mic digital array described in the
# NHLT tables). The generic PipeWire stack stays in modules/audio.nix.
{
  # ---------------- Speakers / headphone jack ----------------
  # Without this the machine has NO sound card at all ("no soundcards"): the
  # audio DSP never boots its Sound Open Firmware -
  #   sof-audio-pci-intel-tgl: cl_dsp_init: timeout with rom_status_reg read
  #   sof-audio-pci-intel-tgl: 0x06000021: state: CSE_IPC_RESET_PHASE_1, waiting for: CSE_CSR
  #   sof-audio-pci-intel-tgl: error: failed to boot DSP firmware -110
  # The firmware itself is fine (sof-tgl.ri is in the store), the DSP <-> CSE
  # (Intel ME) handshake is what hangs. The ALC257 is HDA-attached ("hda codecs
  # found, mask 5"), so drive it with the legacy driver and skip the DSP.
  #
  # dsp_driver values, straight from `modinfo snd_intel_dspcfg`:
  #   0 = auto (picks SOF on this machine - "Digital mics found on Skylake+
  #        platform, using SOF driver" is snd-intel-dspcfg's auto logic),
  #   1 = legacy HDA  <- the only value that gives a working card today
  #   2 = SST, 3 = SOF, 4 = AVS   (older notes wrongly said "2 = SOF, 3 = AVS")
  # The same quirk is passed to the Arch entry in modules/boot.nix (same
  # hardware, same broken DSP).
  boot.kernelParams = [ "snd-intel-dspcfg.dsp_driver=1" ];

  # ---------------- Microphones ----------------
  # * Internal mic array: 2 DMICs ("DMICs detected in NHLT tables: 2"). Only
  #   the SOF DSP can serve them (dsp_driver 0 or 3), and SOF firmware auth
  #   hangs in the CSE (see above), so the array stays silent as long as the
  #   DSP cannot boot. There is no kernel-side workaround: every snd_sof
  #   module parameter was checked and none can skip firmware authentication.
  #   What may fix the DSP itself:
  #     - full power-drain shutdown (power off, unplug, wait 30 s) - sometimes
  #       unsticks the CSE/CSME handshake;
  #     - a BIOS newer than N3BET71W (1.49) from Lenovo.
  #   To test such a fix WITHOUT rebuilding: press `e` in the systemd-boot menu
  #   and change dsp_driver=1 to dsp_driver=3 for a single boot. Keep it only
  #   if `journalctl -k | grep -i sof` shows a clean firmware boot and
  #   /proc/asound/cards lists the SOF card with the DMICs. Otherwise just
  #   reboot - the working value 1 stays the default.
  #
  # * Headset mic (3.5 mm TRRS jack): fully served by the legacy path (ALC257
  #   pin 0x19, "Mic Boost Volume", unmuted in the capture mixer 0x23) - plug a
  #   TRRS headset and it shows up as the default source automatically.
  #   Note: while no mic port is available, WirePlumber exposes no default
  #   source at all and capture reads digital silence - that is expected, not
  #   a bug. (Default source, once set, persists in
  #   ~/.local/state/wireplumber.)
}
