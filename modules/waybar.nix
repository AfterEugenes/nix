# Waybar status bar for Sway.
# Shows workspaces, window, tray, network, VPN status, audio, battery and clock.
# Interactive: click the network module for a Wi-Fi menu (connect/disconnect and
# enable/disable the wifi radio), click the VPN module for a VPN menu (Mullvad
# and the Ensimag OpenVPN service).
#
# Exactly one bar runs: waybar is started as a systemd user service when the
# sway session starts (programs.waybar.enable), and the stock sway
# `bar { ... }` block (which would start a second, plain swaybar) is stripped
# from /etc/sway/config below.
{ config, lib, pkgs, ... }:

let
  mullvadCli = "${pkgs.mullvad}/bin/mullvad";

  vpnStatus = pkgs.writeShellScript "waybar-vpn-status" ''
    # Reports VPN status as JSON for a waybar custom module.
    # Detects active NetworkManager VPN/wireguard connections (by name),
    # the Ensimag openvpn systemd service and the Mullvad tunnel.
    export PATH=${lib.makeBinPath [ pkgs.networkmanager pkgs.systemd pkgs.mullvad ]}:''${PATH:+:$PATH}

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

    if [ -n "$vpn_name" ]; then
      printf '{"text": "%s", "tooltip": "%s", "class": "connected"}\n' "$vpn_name" "$tooltip"
    else
      printf '{"text": "", "tooltip": "%s", "class": "disconnected"}\n' "$tooltip"
    fi
  '';

  wifiMenu = pkgs.writeShellScript "waybar-wifi-menu" ''
    # Wi-Fi picker: click on the waybar network module.
    # Also offers enabling/disabling the wifi radio explicitly: a radio that is
    # off used to be indistinguishable from "no networks" in the bar.
    export PATH=${lib.makeBinPath [ pkgs.networkmanager pkgs.wofi pkgs.libnotify ]}:''${PATH:+:$PATH}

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
    export PATH=${lib.makeBinPath [ pkgs.networkmanager pkgs.systemd pkgs.wofi pkgs.libnotify pkgs.mullvad ]}:''${PATH:+:$PATH}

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

    # VPN indicator: shows the connection name when a VPN is up,
    # nothing when down. Click opens a connect/disconnect menu for
    # Mullvad, the openvpn-ensimag service and NM-imported profiles.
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

  # The stock sway config shipped with sway ends in a `bar { ... }` block that
  # starts a plain swaybar next to waybar (and, with a sway-side waybar block,
  # results in three bars on screen). Keep everything before that block and
  # re-add the config.d include that used to follow it.
  swayConfig =
    builtins.head (builtins.split "bar[[:space:]]*[{]" (builtins.readFile "${config.programs.sway.package}/etc/sway/config"))
    + "\ninclude /etc/sway/config.d/*\n";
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

      #network.disabled,
      #network.disconnected {
        color: #f38ba8;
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

    # One bar only: this config has no `bar { ... }` block, so sway starts no
    # swaybar and waybar (systemd user service) is the single bar on screen.
    "sway/config".source = pkgs.writeText "sway-config" swayConfig;
  };
}
