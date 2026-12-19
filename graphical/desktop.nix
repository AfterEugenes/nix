{
  pkgs,
  ...
}:

let
  swayConfig = pkgs.writeText "greetd-sway-config" ''
    # The greeter runs sway with `--config`, so it never sees /etc/sway/config.d/*.
    # Set the keyboard layout here too, otherwise passwords are typed in US layout.
    input * xkb_layout "fr"
    input * xkb_options "caps:swapescape"

    # `-l` activates layer-shell mode. Notice that `swaymsg exit` will run after gtkgreet.
    exec "${pkgs.gtkgreet}/bin/gtkgreet -l; swaymsg exit"
    bindsym Mod4+shift+e exec swaynag \
      -t warning \
      -m 'What do you want to do?' \
      -b 'Poweroff' 'systemctl poweroff' \
      -b 'Reboot' 'systemctl reboot'
  '';

  # Pick a random image from ~/Pictures/Wallpapers (avoiding immediate repeats)
  # and apply it via Sway IPC. Exits cleanly if no Sway session or wallpapers
  # exist, so devices without the folder keep Sway's default wallpaper.
  swayWallpaper = pkgs.writeShellScript "sway-wallpaper" ''
    set -eu

    pictures_dir="$(${pkgs.xdg-user-dirs}/bin/xdg-user-dir PICTURES 2>/dev/null || true)"
    pictures_dir="''${pictures_dir:-$HOME/Pictures}"
    wallpaper_dir="$pictures_dir/Wallpapers"

    [ -d "$wallpaper_dir" ] || exit 0

    sock="''${SWAYSOCK:-}"
    if [ -z "$sock" ] || [ ! -S "$sock" ]; then
      runtime_dir="''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}"
      sock=""
      for candidate in "$runtime_dir"/sway-ipc.*.sock; do
        if [ -S "$candidate" ]; then
          sock="$candidate"
          break
        fi
      done
    fi
    [ -n "$sock" ] && [ -S "$sock" ] || exit 0

    state_file="''${XDG_RUNTIME_DIR:-/tmp}/sway-wallpaper.current"
    prev=""
    if [ -f "$state_file" ]; then
      prev="$(${pkgs.coreutils}/bin/cat "$state_file" 2>/dev/null || true)"
    fi

    mapfile -d "" -t images < <(
      ${pkgs.findutils}/bin/find -L "$wallpaper_dir" -maxdepth 1 -type f \
        \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) \
        -print0
    )

    count="''${#images[@]}"
    [ "$count" -gt 0 ] || exit 0

    if [ "$count" -gt 1 ] && [ -n "$prev" ]; then
      filtered=()
      for img in "''${images[@]}"; do
        [ "$img" = "$prev" ] || filtered+=("$img")
      done
      if [ "''${#filtered[@]}" -gt 0 ]; then
        images=("''${filtered[@]}")
      fi
    fi

    idx="$(${pkgs.coreutils}/bin/shuf -i "0-$((''${#images[@]} - 1))" -n 1)"
    chosen="''${images[$idx]}"

    escaped="''${chosen//\\/\\\\}"
    escaped="''${escaped//\"/\\\"}"

    if SWAYSOCK="$sock" ${pkgs.sway}/bin/swaymsg "output * bg \"$escaped\" fill" >/dev/null; then
      printf '%s' "$chosen" > "$state_file"
    fi
  '';
in

{
  environment.systemPackages = with pkgs; [
    mako # Notification utility.
    # kdePackages.plasma-vault # Encrypted vaults (KDE)
    gocryptfs # Backend used by plasma-vault to mount .enc vaults (must be in PATH)
  ];

  # Display Manager.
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
    options = "caps:swapescape";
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
    input * xkb_options "caps:swapescape"
  '';

  # Screenshot key.
  environment.etc."sway/config.d/screenshot.conf".text = ''
    unbindsym Print
    bindsym Print exec flameshot full
  '';

  # Lock the screen with Win + Caps Lock (physical Caps Lock key). The
  # Esc/Caps Lock swap (keyboard.conf) exchanges the two keysyms, so the
  # physical Caps Lock key sends Escape and bindsym matches keysyms:
  # Mod4+Escape below IS the physical Win+Caps Lock chord. The physical Esc
  # key sends Caps_Lock after the swap and is deliberately left unbound here.
  environment.etc."sway/config.d/lock.conf".text = ''
    bindsym Mod4+Escape exec ${pkgs.swaylock}/bin/swaylock -c 0a0a0a
  '';

  # The scratchpad keys live on Ctrl, not Win. On the fr (AZERTY) layout the
  # "6" and "minus" keysyms share one physical key, so Win+6 (switch to
  # workspace 6) is physically Win+Shift+<minus key>. The stock config binds
  # `$mod+Shift+minus` to "move scratchpad", so every time you switched to
  # workspace 6 it also banished the focused window to the scratchpad. Unbind
  # the stock Win combos and rebind the scratchpad to Ctrl so it can never
  # collide with the Win+<number> workspace keys again.
  environment.etc."sway/config.d/scratchpad.conf".text = ''
    unbindsym Mod4+Shift+minus
    unbindsym Mod4+minus
    bindsym Ctrl+minus scratchpad show
    bindsym Ctrl+Shift+minus move scratchpad
  '';

  # Wallpaper carousel: picks a random image from ~/Pictures/Wallpapers on Sway
  # startup and every 15 minutes via a passive user timer (zero idle daemon).
  systemd.user.services.sway-wallpaper = {
    description = "Set random Sway wallpaper from ~/Pictures/Wallpapers";
    wantedBy = [ "sway-session.target" ];
    unitConfig.ConditionUser = "!@system";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${swayWallpaper}";
    };
  };

  systemd.user.timers.sway-wallpaper = {
    description = "Cycle Sway wallpaper every 15 minutes";
    partOf = [ "sway-session.target" ];
    wantedBy = [ "sway-session.target" ];
    unitConfig.ConditionUser = "!@system";
    timerConfig = {
      OnUnitActiveSec = "15min";
      AccuracySec = "1min";
    };
  };

  # Applies the same keyboard layout to your TTY text consoles
  console.useXkbConfig = true;
}
