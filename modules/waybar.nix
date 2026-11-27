# Waybar status bar for Sway.
# Shows workspaces, window, tray, network, VPN status, audio, battery and clock.
# Interactive: click the network module for a Wi-Fi menu, the VPN module for a
# VPN connect/disconnect menu.
{ config, lib, pkgs, ... }:

let
  vpnStatus = pkgs.writeShellScript "waybar-vpn-status" ''
    # Reports VPN status as JSON for a waybar custom module.
    # Detects active NetworkManager VPN/wireguard connections (by name)
    # and the Ensimag openvpn systemd service.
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

    if [ -n "$vpn_name" ]; then
      printf '{"text": "%s", "tooltip": "%s", "class": "connected"}\n' "$vpn_name" "$tooltip"
    else
      printf '{"text": "", "tooltip": "%s", "class": "disconnected"}\n' "$tooltip"
    fi
  '';

  wifiMenu = pkgs.writeShellScript "waybar-wifi-menu" ''
    # Wi-Fi picker: left-click on the waybar network module.
    export PATH=${lib.makeBinPath [ pkgs.networkmanager pkgs.wofi pkgs.libnotify ]}:''${PATH:+:$PATH}

    # Active wifi profile (to offer disconnecting from it).
    active_profile=""
    while IFS= read -r line; do
      type="''${line%%:*}"; rest="''${line#*:}"
      name="''${rest%:*}"; state="''${rest##*:}"
      if [ "$type" = "802-11-wireless" ] && [ "$state" = "activated" ]; then
        active_profile="$name"
      fi
    done < <(nmcli -t -f TYPE,NAME,STATE connection show --active 2>/dev/null)

    entries=""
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

    [ -n "$entries" ] || { notify-send "Wi-Fi" "No networks found"; exit 0; }

    choice="$(printf '%b' "$entries" | ${pkgs.wofi}/bin/wofi --show dmenu --prompt wifi --width 35% --height 45%)" || exit 0

    case "$choice" in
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

  wifiToggle = pkgs.writeShellScript "waybar-wifi-toggle" ''
    # Right-click on the network module toggles the wifi radio.
    export PATH=${lib.makeBinPath [ pkgs.networkmanager pkgs.libnotify ]}:''${PATH:+:$PATH}
    if [ "$(nmcli radio wifi)" = "enabled" ]; then
      nmcli radio wifi off && notify-send "Wi-Fi" "Wi-Fi disabled"
    else
      nmcli radio wifi on && notify-send "Wi-Fi" "Wi-Fi enabled"
    fi
  '';

  vpnMenu = pkgs.writeShellScript "waybar-vpn-menu" ''
    # VPN connect/disconnect picker: left-click on the waybar VPN module.
    export PATH=${lib.makeBinPath [ pkgs.networkmanager pkgs.systemd pkgs.wofi pkgs.libnotify ]}:''${PATH:+:$PATH}

    entries=""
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

    if systemctl cat openvpn-ensimag.service >/dev/null 2>&1; then
      if systemctl is-active --quiet openvpn-ensimag.service; then
        entries+="disconnect: openvpn-ensimag"$'\n'
      else
        entries+="connect: openvpn-ensimag"$'\n'
      fi
    fi

    [ -n "$entries" ] || { notify-send "VPN" "No VPN connections configured"; exit 0; }

    choice="$(printf '%b' "$entries" | ${pkgs.wofi}/bin/wofi --show dmenu --prompt vpn --width 35% --height 30%)" || exit 0

    action="''${choice%%: *}"
    target="''${choice#*: }"

    case "$action" in
      connect)
        if [ "$target" = "openvpn-ensimag" ]; then
          systemctl start openvpn-ensimag.service \
            && notify-send "VPN" "Ensimag VPN connected" \
            || notify-send -u critical "VPN" "Failed to start Ensimag VPN"
        else
          nmcli connection up "$target" \
            && notify-send "VPN" "$target connected" \
            || notify-send -u critical "VPN" "Failed to connect $target"
        fi
        ;;
      disconnect)
        if [ "$target" = "openvpn-ensimag" ]; then
          systemctl stop openvpn-ensimag.service \
            && notify-send "VPN" "Ensimag VPN disconnected" \
            || notify-send -u critical "VPN" "Failed to stop Ensimag VPN"
        else
          nmcli connection down "$target" \
            && notify-send "VPN" "$target disconnected" \
            || notify-send -u critical "VPN" "Failed to disconnect $target"
        fi
        ;;
    esac
  '';

  waybarConfig = {
    layer = "top";
    position = "top";
    height = 30;

    modules-left = [ "sway/workspaces" "sway/mode" ];
    modules-center = [ "sway/window" ];
    modules-right = [
      "tray"
      "network"
      "custom/vpn"
      "pulseaudio"
      "battery"
      "clock"
    ];

    "sway/workspaces" = {
      disable-scroll = true;
    };

    "sway/window" = {
      max-length = 60;
    };

    network = {
      format-wifi = "󰤨  {essid}";
      format-ethernet = "󰈀  wired";
      format-disconnected = "󰤭";
      tooltip-format-wifi = "{essid} ({signalStrength}%)\nleft-click: choose network\nright-click: toggle wifi";
      tooltip-format-ethernet = "{ifname}: {ipaddr}\nleft-click: choose network";
      on-click = "${wifiMenu}";
      on-click-right = "${wifiToggle}";
    };

    # VPN indicator: shows the connection name when a VPN is up,
    # nothing when down. Click opens a connect/disconnect menu for
    # NM-imported .ovpn profiles and the openvpn-ensimag service.
    "custom/vpn" = {
      exec = "${vpnStatus}";
      interval = 2;
      return-type = "json";
      format = " {text}";
      tooltip = false;
      on-click = "${vpnMenu}";
    };

    pulseaudio = {
      format = "{icon}  {volume}";
      format-muted = "  muted";
      format-icons = {
        default = [ "" "" "" ];
      };
    };

    battery = {
      states = {
        warning = 30;
        critical = 15;
      };
      format = "{icon}  {capacity}%";
      format-icons = [ "" "" "" "" "" ];
    };

    clock = {
      format = "  {:%H:%M}";
      tooltip-format = "<big>{:%A %d %B %Y}</big>";
    };
  };
in
{
  programs.waybar.enable = true;

  environment.etc = {
    "xdg/waybar/config".text = builtins.toJSON waybarConfig;

    "xdg/waybar/style.css".text = ''
      * {
        border: none;
        border-radius: 0;
        min-height: 0;
      }

      window#waybar {
        background: #1e1e2e;
        color: #cdd6f4;
      }

      #workspaces button {
        padding: 0 6px;
        color: #6c7086;
      }

      #workspaces button.focused {
        color: #cdd6f4;
      }

      #custom-vpn.connected {
        color: #a6e3a1;
      }

      #battery.warning {
        color: #f9e2af;
      }

      #battery.critical {
        color: #f38ba8;
      }
    '';

    # Make sway use waybar as its status bar.
    "sway/config.d/waybar.conf".text = ''
      bar {
        swaybar_command ${pkgs.waybar}/bin/waybar
      }
    '';
  };
}
