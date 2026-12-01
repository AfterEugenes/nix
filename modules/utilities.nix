{ config, pkgs, ... }:

let
  makoConfig = pkgs.writeText "mako-config" ''
    default-timeout=5000
    ignore-timeout=1
  '';
in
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

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # If you want to use JACK applications, uncomment this
    # jack.enable = true;
  };

  # Enable networking
  networking.networkmanager.enable = true;

  # DNS: keep the resolvconf-based setup (NetworkManager -> /etc/resolv.conf).
  # services.mullvad-vpn enables systemd-resolved by default, which makes NixOS
  # drop resolvconf; that breaks the Ensimag VPN's `update-resolv-conf` DNS hook
  # (and the VPN would connect without working name resolution). Mullvad works
  # fine through resolvconf as well.
  services.resolved.enable = false;
  networking.resolvconf.enable = true;

  # Mullvad VPN (daemon + GUI app)
  # Notification daemon (mako).

  # Mako
  systemd.user.tmpfiles = {
    enable = true;
    rules = [
      "d %h/.config/mako - - - -"
      "L+ %h/.config/mako/config - - - - ${makoConfig}"
    ];
  };
  services.printing.enable = true;

}
