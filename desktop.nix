{
  config,
  lib,
  pkgs,
  ...
}:

let
  swayConfig = pkgs.writeText "greetd-sway-config" ''
    # The greeter runs sway with `--config`, so it never sees /etc/sway/config.d/*.
    # Set the keyboard layout here too, otherwise passwords are typed in US layout.
    input * xkb_layout "fr"

    # `-l` activates layer-shell mode. Notice that `swaymsg exit` will run after gtkgreet.
    exec "${pkgs.gtkgreet}/bin/gtkgreet -l; swaymsg exit"
    bindsym Mod4+shift+e exec swaynag \
      -t warning \
      -m 'What do you want to do?' \
      -b 'Poweroff' 'systemctl poweroff' \
      -b 'Reboot' 'systemctl reboot'
  '';
in

{
  environment.systemPackages = with pkgs; [
    mako # Notification utility.
  ];

  # Enable the KDE Plasma Display Manager.
  # services.displayManager.sddm.enable = true;
  # services.displayManager.sddm.wayland.enable = true;
  services.greetd = {
    enable = true;
    settings = {
      default_session = {
        command = "${pkgs.sway}/bin/sway --config ${swayConfig}";
        user = "greeter";
      };
    };
  };

  environment.etc."greetd/environments".text = ''
    sway
    bash
  '';

  # Sets the system-wide XKB layout for SDDM, Wayland, and XWayland
  services.xserver.xkb = {
    layout = "fr";
    variant = "";
  };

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

  # Applies the same keyboard layout to your TTY text consoles
  console.useXkbConfig = true;
}
