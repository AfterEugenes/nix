{ config, pkgs, ... }:

{
  # Enable the KDE Plasma Display Manager.
  # services.displayManager.sddm.enable = true;
  # services.displayManager.sddm.wayland.enable = true;
  services.greetd = {
    enable = true;
    settings = {
      default_session = {
        command = "${pkgs.sway}/bin/sway"
      }
    }
  }

  # Enable Sway.
  services.gnome.gnome-keyring.enable = true;
  programs.sway = {
    enable = true;
    wrapperFeatures.gtk = true;
  };

  # Sway's keyboard
  environment.etc."sway/config.d/keyboard.conf".text = ''
    input * xkb_layout "fr"
  '';

  # Sets the system-wide XKB layout for SDDM, Wayland, and XWayland
  services.xserver.xkb = {
    layout = "fr";
    variant = "";
  };

  # Applies the same keyboard layout to your TTY text consoles
  console.useXkbConfig = true;
}
