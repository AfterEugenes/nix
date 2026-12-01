# Waybar status bar for Sway.
# Left side: workspaces (plus the next free one), CPU speed, bandwidth, disk
# space and power draw. Center: the focused window. Right side: tray, network
# status, VPN, audio, battery level, a lock button, the date and the time.
# Interactive: click the network module for a Wi-Fi menu (connect/disconnect and
# enable/disable the wifi radio), click the VPN module for a VPN menu (Mullvad
# and the Ensimag OpenVPN service).
#
# Look: a dark bar where every right-side module is its own dark grey square
# tile (a "button") with white text, spaces in between, and the workspaces are
# square outline buttons. Attention states (muted, wifi off, vpn off, low
# battery) turn the tile red. Inspired by
# https://github.com/GaetanLepage/nix-config
# (modules/home/desktop/waybar).
#
# Exactly one bar runs: waybar is started as a systemd user service when the
# sway session starts (programs.waybar.enable), and the stock sway
# `bar { ... }` block (which would start a second, plain swaybar) is stripped
# from /etc/sway/config below.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  mullvadCli = "${pkgs.mullvad}/bin/mullvad";

  vpnStatus = pkgs.writeShellScript "waybar-vpn-status" ''
    # Reports VPN status as JSON for a waybar custom module.
    # Detects active NetworkManager VPN/wireguard connections (by name),
    # the Ensimag openvpn systemd service and the Mullvad tunnel.
    # Always reports a visible label: the tile must be there whether the
    # VPN is up or not (up: name, down: "off" on red).
    export PATH=${
      lib.makeBinPath [
        pkgs.networkmanager
        pkgs.systemd
        pkgs.mullvad
      ]
    }:''${PATH:+:$PATH}

    vpn_name=""
    tooltip="No VPN connected"

    active="$(nmcli -t -f TYPE,NAME,STATE connection show --active 2>/dev/null || true)"
    while IFS=: read -r type name state; do
      case "$type" in
        vpn|wireguard)
          vpn_name="$name"
          tooltip="VPN connected: $name"
          break
          ;;
      esac
    done <<EOF
    $active
    EOF

    if [ -z "$vpn_name" ] && systemctl is-active --quiet openvpn-ensimag; then
      vpn_name="Ensimag VPN"
      tooltip="Ensimag VPN (openvpn-ensimag) connected"
    fi

    if [ -z "$vpn_name" ]; then
      # "Connected" only ever appears with a capital C while the tunnel is up
      # ("Disconnected"/"Offline" do not match).
      mullvad_status="$(${mullvadCli} status 2>/dev/null || true)"
      case "$mullvad_status" in
        *Connected*)
          vpn_name="Mullvad"
          tooltip="Mullvad VPN connected"
          ;;
      esac
    fi

    # The newline inside the JSON string must stay a literal \n escape: printf
    # would otherwise emit a real newline there and the output would not be
    # valid JSON (waybar then dropped the module entirely).
    # Keep the name JSON-safe (a stray quote would break parsing again).
    vpn_name="$(printf '%s' "$vpn_name" | tr -d '"\\')"

    if [ -n "$vpn_name" ]; then
      printf '{"text": "󰒃 %s", "tooltip": "%s\\nclick: VPN menu", "class": "connected"}\n' "$vpn_name" "$tooltip"
    else
      printf '{"text": "󰒃 off", "tooltip": "%s\\nclick: VPN menu", "class": "disconnected"}\n' "$tooltip"
    fi
  '';

  wifiMenu = pkgs.writeShellScript "waybar-wifi-menu" ''
    # Wi-Fi picker: click on the waybar network module.
    # Also offers enabling/disabling the wifi radio explicitly: a radio that is
    # off used to be indistinguishable from "no networks" in the bar.
    export PATH=${
      lib.makeBinPath [
        pkgs.networkmanager
        pkgs.wofi
        pkgs.libnotify
      ]
    }:''${PATH:+:$PATH}

    entries=""

    if [ "$(nmcli radio wifi)" = "enabled" ]; then
      # Active wifi profile (to offer disconnecting from it).
      active_profile=""
      while IFS= read -r line; do
        type="''${line%%:*}"; rest="''${line#*:}"
        name="''${rest%:*}"; state="''${rest##*:}"
        if [ "$type" = "802-11-wireless" ] && [ "$state" = "activated" ]; then
          active_profile="$name"
        fi
      done < <(nmcli -t -f TYPE,NAME,STATE connection show --active 2>/dev/null)

      [ -n "$active_profile" ] && entries+="disconnect: $active_profile"$'\n'

      # Scanned networks: SSID<TAB>info (tab lets us recover the SSID exactly).
      while IFS= read -r line; do
        ssid="''${line%%:*}"; rest="''${line#*:}"
        inuse="''${rest%%:*}"; rest="''${rest#*:}"
        signal="''${rest%%:*}"; security="''${rest##*:}"
        [ -n "$ssid" ] || continue
        label="$ssid	(''${signal}%)"
        [ "$inuse" = "*" ] && label+="  ●"
        [ -n "$security" ] && [ "$security" != "--" ] && label+="  🔒"
        entries+="$ssid	$label"$'\n'
      done < <(nmcli -g SSID,IN-USE,SIGNAL,SECURITY device wifi list --rescan auto 2>/dev/null)

      entries+="wifi: turn the radio off"$'\n'
    else
      entries+="wifi: turn the radio on"$'\n'
    fi

    choice="$(printf '%b' "$entries" | ${pkgs.wofi}/bin/wofi --show dmenu --prompt wifi --width 35% --height 45%)" || exit 0

    case "$choice" in
      "wifi: turn the radio on")
        nmcli radio wifi on && notify-send "Wi-Fi" "Wi-Fi radio enabled" \
          || notify-send -u critical "Wi-Fi" "Could not enable the Wi-Fi radio"
        ;;
      "wifi: turn the radio off")
        nmcli radio wifi off && notify-send "Wi-Fi" "Wi-Fi radio disabled (click the bar icon to turn it back on)" \
          || notify-send -u critical "Wi-Fi" "Could not disable the Wi-Fi radio"
        ;;
      "disconnect: "*)
        profile="''${choice#disconnect: }"
        if nmcli connection down "$profile"; then
          notify-send "Wi-Fi" "Disconnected from $profile"
        else
          notify-send -u critical "Wi-Fi" "Failed to disconnect from $profile"
        fi
        ;;
      *)
        ssid="$(printf '%s' "$choice" | cut -f1)"
        [ -n "$ssid" ] || exit 0
        # A saved profile connects directly (needed for e.g. eduroam).
        if nmcli -g NAME connection show 2>/dev/null | grep -Fxq "$ssid"; then
          if nmcli connection up "$ssid"; then
            notify-send "Wi-Fi" "Connected to $ssid"
          else
            notify-send -u critical "Wi-Fi" "Failed to connect to $ssid"
          fi
        else
          pw="$(${pkgs.wofi}/bin/wofi --show dmenu --password -L 1 --prompt "password for $ssid (empty if open)")" || exit 0
          if [ -n "$pw" ]; then
            nmcli device wifi connect "$ssid" password "$pw" && notify-send "Wi-Fi" "Connected to $ssid" \
              || notify-send -u critical "Wi-Fi" "Failed to connect to $ssid"
          else
            nmcli device wifi connect "$ssid" && notify-send "Wi-Fi" "Connected to $ssid" \
              || notify-send -u critical "Wi-Fi" "Failed to connect to $ssid"
          fi
        fi
        ;;
    esac
  '';

  vpnMenu = pkgs.writeShellScript "waybar-vpn-menu" ''
    # VPN connect/disconnect picker: click on the waybar VPN module.
    export PATH=${
      lib.makeBinPath [
        pkgs.networkmanager
        pkgs.systemd
        pkgs.wofi
        pkgs.libnotify
        pkgs.mullvad
      ]
    }:''${PATH:+:$PATH}

    entries=""

    # Mullvad (managed by its daemon, not by NetworkManager).
    if ${mullvadCli} status >/dev/null 2>&1; then
      case "$(${mullvadCli} status 2>/dev/null || true)" in
        *Connected*) entries+="disconnect: Mullvad"$'\n' ;;
        *)           entries+="connect: Mullvad"$'\n' ;;
      esac
    fi

    # Ensimag OpenVPN systemd service.
    if systemctl cat openvpn-ensimag.service >/dev/null 2>&1; then
      if systemctl is-active --quiet openvpn-ensimag.service; then
        entries+="disconnect: openvpn-ensimag"$'\n'
      else
        entries+="connect: openvpn-ensimag"$'\n'
      fi
    fi

    # VPN/wireguard connections known to NetworkManager.
    while IFS= read -r line; do
      type="''${line%%:*}"
      name="''${line#*:}"
      [ -n "$name" ] || continue
      state="$(nmcli -g GENERAL.STATE connection show "$name" 2>/dev/null || true)"
      case "$state" in
        *activated*) entries+="disconnect: $name"$'\n' ;;
        *)           entries+="connect: $name"$'\n' ;;
      esac
    done < <(nmcli -g TYPE,NAME connection show 2>/dev/null | grep -E '^(vpn|wireguard):')

    [ -n "$entries" ] || { notify-send "VPN" "No VPN connections configured"; exit 0; }

    choice="$(printf '%b' "$entries" | ${pkgs.wofi}/bin/wofi --show dmenu --prompt vpn --width 35% --height 30%)" || exit 0

    action="''${choice%%: *}"
    target="''${choice#*: }"

    case "$action" in
      connect)
        case "$target" in
          Mullvad)
            ${mullvadCli} connect && notify-send "VPN" "Mullvad connected" \
              || notify-send -u critical "VPN" "Failed to connect Mullvad"
            ;;
          openvpn-ensimag)
            systemctl start openvpn-ensimag.service \
              && notify-send "VPN" "Ensimag VPN connected" \
              || notify-send -u critical "VPN" "Failed to start Ensimag VPN"
            ;;
          *)
            nmcli connection up "$target" \
              && notify-send "VPN" "$target connected" \
              || notify-send -u critical "VPN" "Failed to connect $target"
            ;;
        esac
        ;;
      disconnect)
        case "$target" in
          Mullvad)
            ${mullvadCli} disconnect && notify-send "VPN" "Mullvad disconnected" \
              || notify-send -u critical "VPN" "Failed to disconnect Mullvad"
            ;;
          openvpn-ensimag)
            systemctl stop openvpn-ensimag.service \
              && notify-send "VPN" "Ensimag VPN disconnected" \
              || notify-send -u critical "VPN" "Failed to stop Ensimag VPN"
            ;;
          *)
            nmcli connection down "$target" \
              && notify-send "VPN" "$target disconnected" \
              || notify-send -u critical "VPN" "Failed to disconnect $target"
            ;;
        esac
        ;;
    esac
  '';

  nextWorkspace = pkgs.writeShellScript "waybar-next-workspace" ''
    # Companion to sway/workspaces: shows the number of the next unused
    # workspace (highest numeric one in use + 1) and opens it on click. Waybar
    # can only show "existing" or "all persistent" workspaces, so the single
    # "+1" placeholder lives here. Cost: one swaymsg + jq query per interval.
    export PATH=${
      lib.makeBinPath [
        pkgs.sway
        pkgs.jq
        pkgs.procps
      ]
    }:''${PATH:+:$PATH}

    next="$(swaymsg -t get_workspaces | jq '([.[].num | select(. > 0)] | max // 0) + 1')"

    case "''${1:-show}" in
      open)
        swaymsg "workspace number $next" >/dev/null
        # Refresh this chip right away instead of waiting for the interval.
        # The bar runs as `.waybar-wrapped` (NixOS wrapper script), so match
        # that too: a plain `pkill -x waybar` would silently miss it.
        pkill -RTMIN+8 -x waybar 2>/dev/null || true
        pkill -RTMIN+8 -x .waybar-wrapped 2>/dev/null || true
        ;;
      *)
        printf '{"text": "%s", "tooltip": "Open workspace %s"}\n' "$next" "$next"
        ;;
    esac
  '';

  waybarConfig = {
    layer = "top";
    position = "top";
    height = 32;

    modules-left = [
      "sway/workspaces"
      "custom/next-workspace"
      "sway/mode"
      "cpu"
      "network#speed"
      "disk"
      "battery#power"
    ];
    modules-center = [ "sway/window" ];
    modules-right = [
      "tray"
      "network"
      "custom/vpn"
      "pulseaudio"
      "battery"
      "custom/lock"
      "clock#date"
      "clock"
    ];

    # Only the workspaces actually in use are shown (no persistent 1-10 row);
    # the custom/next-workspace chip next to them is the "next free" button.
    "sway/workspaces" = {
      disable-scroll = true;
    };

    # The next unused workspace (highest in use + 1); clicking opens it.
    "custom/next-workspace" = {
      exec = "${nextWorkspace}";
      interval = 2;
      signal = 8;
      return-type = "json";
      format = "{text}";
      on-click = "${nextWorkspace} open";
    };

    "sway/window" = {
      max-length = 60;
    };

    # CPU speed: average core frequency in GHz (waybar reads the cpufreq sysfs
    # files each interval; no processes spawned, no scanning).
    cpu = {
      interval = 5;
      format = "󰻠  {avg_frequency:.2f} GHz";
      tooltip-format = "CPU usage: {usage}%";
    };

    # Clicking opens the Wi-Fi menu (right-click does the same: no hidden
    # radio toggle that can silently switch wifi off).
    network = {
      format-wifi = "󰤨  {essid}";
      format-ethernet = "󰈀  wired";
      format-disconnected = "󰤭  no network";
      format-disabled = "󰤮  wifi off";
      format = "󰤭  no network";
      tooltip-format-wifi = "{essid} ({signalStrength}%)\nclick: Wi-Fi menu";
      tooltip-format-ethernet = "{ifname}: {ipaddr}\nclick: Wi-Fi menu";
      tooltip-format-disconnected = "Not connected\nclick: Wi-Fi menu";
      tooltip-format-disabled = "Wi-Fi radio is off\nclick: Wi-Fi menu to turn it back on";
      on-click = "${wifiMenu}";
      on-click-right = "${wifiMenu}";
    };

    # Bandwidth only (down/up speed): split out of the network tile and placed
    # on the left. Reads the same interface counters, so no extra cost.
    "network#speed" = {
      interval = 2;
      format = "󰇚 {bandwidthDownBytes} 󰕒 {bandwidthUpBytes}";
      format-wifi = "󰇚 {bandwidthDownBytes} 󰕒 {bandwidthUpBytes}";
      format-ethernet = "󰇚 {bandwidthDownBytes} 󰕒 {bandwidthUpBytes}";
      format-disconnected = "󰇚 0 B/s 󰕒 0 B/s";
      format-disabled = "󰇚 0 B/s 󰕒 0 B/s";
      tooltip = false;
    };

    # VPN indicator: always visible as a tile. Shows the connection name when
    # a VPN is up, "off" when down. Click opens a connect/disconnect menu for
    # Mullvad, the openvpn-ensimag service and NM-imported profiles.
    "custom/vpn" = {
      exec = "${vpnStatus}";
      interval = 2;
      return-type = "json";
      format = "{text}";
      on-click = "${vpnMenu}";
    };

    pulseaudio = {
      format = "{icon}  {volume}";
      format-muted = "󰖁  muted";
      format-icons = {
        default = [
          "󰕿"
          "󰖀"
          "󰕾"
        ];
      };
      scroll-step = 5;
      on-click = "${pkgs.pulseaudio}/bin/pactl set-sink-mute @DEFAULT_SINK@ toggle";
    };

    battery = {
      states = {
        warning = 30;
        critical = 15;
      };
      format = "{icon}  {capacity}%";
      format-charging = "󰂄  {capacity}%";
      format-icons = [
        "󰁺"
        "󰁼"
        "󰁾"
        "󰂀"
        "󰁹"
      ];
    };

    # Power draw only (watts): split out of the battery tile and placed on the
    # left. Reads the same power_supply files, so no extra cost.
    "battery#power" = {
      format = "󰉁  {power:.1f} W";
      format-charging = "󰉁  {power:.1f} W";
      format-plugged = "󰉁  {power:.1f} W";
      format-full = "󰉁  {power:.1f} W";
      tooltip = false;
    };

    # Disk space on the root filesystem. Waybar reads the filesystem counters
    # with statvfs (the single call `df` uses), so nothing is ever scanned.
    disk = {
      interval = 60;
      path = "/";
      format = "󰋊  {free} free";
      tooltip-format = "{used} used out of {total} on {path} ({percentage_used}%)";
    };

    # Lock button: click locks the screen with swaylock (dark screen, forks
    # into the background once locked).
    "custom/lock" = {
      format = "󰌾  lock";
      tooltip-format = "Lock the screen";
      on-click = "${pkgs.swaylock}/bin/swaylock -f -c 0a0a0a";
    };

    # Date chip; its tooltip shows a full month calendar.
    "clock#date" = {
      format = "󰃭  {:%a %d %b}";
      tooltip-format = "<big>{:%A %d %B %Y}</big>\n<tt><small>{calendar}</small></tt>";
    };

    clock = {
      format = "󰥔  {:%H:%M}";
      tooltip-format = "<big>{:%A %d %B %Y}</big>\n<tt><small>{calendar}</small></tt>";
    };

    tray = {
      icon-size = 18;
      spacing = 4;
    };
  };

  # The stock sway config shipped with sway ends in a `bar { ... }` block that
  # starts a plain swaybar next to waybar (and, with a sway-side waybar block,
  # results in three bars on screen). Keep everything before that block and
  # re-add the config.d include that used to follow it.
  swayConfig =
    builtins.head (
      builtins.split "bar[[:space:]]*[{]" (
        builtins.readFile "${config.programs.sway.package}/etc/sway/config"
      )
    )
    + "\ninclude /etc/sway/config.d/*\n";
in
{
  programs.waybar.enable = true;

  # The bar icons need a Nerd Font.
  fonts.packages = [ pkgs.nerd-fonts.ubuntu-mono ];

  environment.etc = {
    "xdg/waybar/config".text = builtins.toJSON waybarConfig;

    # Square button-tile look (inspired by github.com/GaetanLepage/nix-config):
    # a dark bar where every module is its own dark grey (near-black) square
    # tile with white text, spaced apart from its neighbours.
    # Tiles turn red on attention states (muted, no wifi, vpn off, low battery)
    # and workspaces are square outline buttons.
    "xdg/waybar/style.css".text = ''
      * {
        font-family: "UbuntuMono Nerd Font", "Noto Sans Mono", monospace;
        font-size: 15px;

        border: none;
        border-radius: 4px;
        min-height: 0;
      }

      window#waybar {
        background: #0a0a0a;
        color: #ffffff;
      }

      /* ---- square tiles, one per module, with spaces in between ---- */
      #cpu,
      #network,
      #network.speed,
      #custom-vpn,
      #pulseaudio,
      #battery,
      #battery.power,
      #disk,
      #custom-lock,
      #clock,
      #clock.date {
        padding: 0 10px;
        margin: 3px 3px;
        background: #2b2b2b;
        color: #ffffff;
      }

      /* ---- attention states: the tile turns red ---- */
      #network.disabled,
      #network.disconnected,
      #custom-vpn.disconnected,
      #pulseaudio.muted,
      #battery.critical {
        background: #d64530;
        color: #ffffff;
      }

      #battery.warning {
        background: #c9741a;
        color: #ffffff;
      }

      /* ---- workspaces: square outline buttons ---- */
      #workspaces button,
      #custom-next-workspace {
        padding: 0 8px;
        border: 1px solid #3f3f3f;
        margin: 0 4px 0 0;
        background: #0a0a0a;
        color: #ffffff;
      }

      #workspaces button.focused {
        color: #ffffff;
        background: #2b2b2b;
        border-color: #7a7a7a;
      }

      #workspaces button.urgent {
        background: #d64530;
        color: #ffffff;
      }

      /* Empty (persistent, unused) workspaces */
      #workspaces button.persistent {
        color: #5f5f5f;
      }
    '';

    # One bar only: this config has no `bar { ... }` block, so sway starts no
    # swaybar and waybar (systemd user service) is the single bar on screen.
    "sway/config".source = pkgs.writeText "sway-config" swayConfig;
  };
}
