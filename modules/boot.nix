{ config, pkgs, ... }:

{
  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Arch Linux dual-boot entries
  boot.loader.systemd-boot.extraEntries = {
    "arch.conf" = ''
      title   Arch Linux
      linux   /vmlinuz-linux
      initrd  /initramfs-linux.img
      options root=UUID=fc183827-42eb-45f0-b746-c24fc28b59a2 rw snd_intel_dspcfg.dsp_driver=1
    '';

    "arch-lts.conf" = ''
      title   Arch Linux LTS
      linux   /vmlinuz-linux-lts
      initrd  /initramfs-linux-lts.img
      options root=UUID=fc183827-42eb-45f0-b746-c24fc28b59a2 rw
    '';
  };
}
