{ config, pkgs, ... }:

let
  makoConfig = pkgs.writeText "mako-config" ''
    default-timeout=5000
    ignore-timeout=1
  '';
in
{
  # Set your time zone.
  time.timeZone = "Europe/Paris";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "fr_FR.UTF-8";
    LC_IDENTIFICATION = "fr_FR.UTF-8";
    LC_MEASUREMENT = "fr_FR.UTF-8";
    LC_MONETARY = "fr_FR.UTF-8";
    LC_NAME = "fr_FR.UTF-8";
    LC_NUMERIC = "fr_FR.UTF-8";
    LC_PAPER = "fr_FR.UTF-8";
    LC_TELEPHONE = "fr_FR.UTF-8";
    LC_TIME = "fr_FR.UTF-8";
  };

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

  # DNS
  services.resolved.enable = false;
  networking.resolvconf.enable = true;

  # `git push` to GitHub over SSH.
  programs.ssh.hosts."github.com" = {
    order = 100;
    User = "git";
    IdentityFile = "/home/fihnn/.ssh/id_ed25519_git";
    IdentitiesOnly = true;
  };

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
