# Waybar status bar for Sway.
# Left side: media player, workspaces (plus the next free one), disk space and
# power draw (details on hover). Center: the focused window. Right side: tray,
# network status (speeds on hover), VPN, audio, brightness, battery level,
# the date and the time.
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
    done <<<"$active"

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
      # The tile shows only the first 5 characters of the name: the tile stays
      # small, the full name is on hover. Padded to 5 columns so the tile width
      # never changes (right-aligned: leading spaces render fine).
      vpn_short="$(printf '%5s' "''${vpn_name:0:5}")"
      # Green icon while the tunnel is up. Custom module text is rendered as
      # pango markup (escape is off by default); single quotes in the span
      # keep the JSON string valid.
      icon="<span foreground='#4caf50'>󰒃</span>"
      printf '{"text": "%s %s", "tooltip": "%s\\nclick: VPN menu", "class": "connected"}\n' "$icon" "$vpn_short" "$tooltip"
    else
      printf '{"text": "󰒃 %5s", "tooltip": "%s\\nclick: VPN menu", "class": "disconnected"}\n' "off" "$tooltip"
    fi
  '';

  # Shared look for the waybar menus (Wi-Fi, VPN): dark, rounded, same font and
  # colors as the bar itself.
  wofiMenuStyle = pkgs.writeText "wofi-menu-style" ''
    * {
      font-family: "UbuntuMono Nerd Font", "Noto Sans Mono", monospace;
      font-size: 15px;
    }
    window {
      background: #0a0a0a;
      border: 2px solid #2b2b2b;
      border-radius: 8px;
    }
    #input {
      background: #2b2b2b;
      color: #ffffff;
      border-radius: 4px;
      margin: 8px;
      padding: 6px 8px;
    }
    #inner-box { margin: 4px; }
    #scroll { margin: 2px; }
    #text {
      color: #ffffff;
      margin: 3px 8px;
    }
    #entry {
      border-radius: 4px;
      padding: 3px 6px;
    }
    #entry:selected { background: #2b2b2b; }
  '';

  wifiMenu = pkgs.writeShellScript "waybar-wifi-menu" ''
    # Wi-Fi picker: click on the waybar network tile.
    # Rows are "target<TAB>label": the label (padded name column + icons, pango
    # markup) is what wofi shows, the target is what the handler acts on (the
    # exact SSID, or "Wi-Fi" for the radio rows). Also offers enabling/
    # disabling the wifi radio explicitly: a radio that is off used to be
    # indistinguishable from "no networks" in the bar.
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.gnugrep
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

      if [ -n "$active_profile" ]; then
        entries+="$(printf '%-24s\t%s' "$active_profile" "<span foreground='#d64530'>󰅖</span>  disconnect")"$'\n'
      fi

      # Scanned networks as "signal<TAB>ssid<TAB>info" so the list can be
      # sorted, strongest first. --rescan no opens the menu instantly from the
      # cache (waiting for a scan took seconds); a scan is kicked off in the
      # background so the list is fresh the next time the menu opens.
      rows=""
      while IFS= read -r line; do
        ssid="''${line%%:*}"; rest="''${line#*:}"
        inuse="''${rest%%:*}"; rest="''${rest#*:}"
        signal="''${rest%%:*}"; security="''${rest##*:}"
        [ -n "$ssid" ] || continue
        [ -n "$signal" ] || signal=0
        if [ "$signal" -lt 20 ]; then
          icon="󰤯"
        elif [ "$signal" -lt 40 ]; then
          icon="󰤟"
        elif [ "$signal" -lt 60 ]; then
          icon="󰤢"
        elif [ "$signal" -lt 80 ]; then
          icon="󰤥"
        else
          icon="󰤨"
        fi
        info="<span foreground='#7a7a7a'>$icon</span>  $signal%"
        [ "$inuse" = "*" ] && info+="   <span foreground='#4caf50'>●</span>"
        [ -n "$security" ] && [ "$security" != "--" ] && info+="   <span foreground='#7a7a7a'>󰌾</span>"
        # In-use rows sort first (and win the dedupe below), then by signal.
        sortkey="$signal"
        [ "$inuse" = "*" ] && sortkey=$((signal + 1000))
        rows+="$sortkey"$'\t'"$ssid"$'\t'"$info"$'\n'
      done < <(nmcli -g SSID,IN-USE,SIGNAL,SECURITY device wifi list --rescan no 2>/dev/null)
      nmcli device wifi list --rescan yes >/dev/null 2>&1 &

      # One row per SSID: the same network is often visible on several access
      # points (the scan lists one row per BSSID).
      seen="|"
      while IFS= read -r row; do
        [ -n "$row" ] || continue
        rest="''${row#*$'\t'}"
        ssid="''${rest%%$'\t'*}"
        info="''${rest#*$'\t'}"
        case "$seen" in
          *"|$ssid|"*) continue ;;
        esac
        seen="$seen$ssid|"
        entries+="$(printf '%-24s\t%s' "$ssid" "$info")"$'\n'
      done < <(printf '%s' "$rows" | sort -rn)

      entries+="$(printf '%-24s\t%s' "Wi-Fi" "<span foreground='#c9741a'>󰤮</span>  turn the radio off")"$'\n'
    else
      entries+="$(printf '%-24s\t%s' "Wi-Fi" "<span foreground='#4caf50'>󰤨</span>  turn the radio on")"$'\n'
    fi

    choice="$(printf '%s' "$entries" | ${pkgs.wofi}/bin/wofi --show dmenu --prompt "wifi" --insensitive \
      --allow-markup --style ${wofiMenuStyle} --width 40% --height 50%)" || exit 0

    target="''${choice%%$'\t'*}"
    info="''${choice#*$'\t'}"
    target="$(printf '%s' "$target" | sed 's/ *$//')"
    [ -n "$target" ] || exit 0

    case "$info" in
      *"turn the radio on")
        nmcli radio wifi on && notify-send "Wi-Fi" "Wi-Fi radio enabled" \
          || notify-send -u critical "Wi-Fi" "Could not enable the Wi-Fi radio"
        ;;
      *"turn the radio off")
        nmcli radio wifi off && notify-send "Wi-Fi" "Wi-Fi radio disabled (click the bar icon to turn it back on)" \
          || notify-send -u critical "Wi-Fi" "Could not disable the Wi-Fi radio"
        ;;
      *disconnect*)
        if nmcli connection down "$target"; then
          notify-send "Wi-Fi" "Disconnected from $target"
        else
          notify-send -u critical "Wi-Fi" "Failed to disconnect from $target"
        fi
        ;;
      *)
        # A saved profile connects directly (needed for e.g. eduroam).
        if nmcli -g NAME connection show 2>/dev/null | grep -Fxq "$target"; then
          if nmcli connection up "$target"; then
            notify-send "Wi-Fi" "Connected to $target"
          else
            notify-send -u critical "Wi-Fi" "Failed to connect to $target"
          fi
        else
          pw="$(${pkgs.wofi}/bin/wofi --show dmenu --password -L 1 --prompt "password for $target (empty if open)" \
            --style ${wofiMenuStyle})" || exit 0
          if [ -n "$pw" ]; then
            nmcli device wifi connect "$target" password "$pw" && notify-send "Wi-Fi" "Connected to $target" \
              || notify-send -u critical "Wi-Fi" "Failed to connect to $target"
          else
            nmcli device wifi connect "$target" && notify-send "Wi-Fi" "Connected to $target" \
              || notify-send -u critical "Wi-Fi" "Failed to connect to $target"
          fi
        fi
        ;;
    esac
  '';

  vpnMenu = pkgs.writeShellScript "waybar-vpn-menu" ''
    # VPN connect/disconnect picker: click on the waybar VPN tile.
    # Same "target<TAB>label" layout as the Wi-Fi menu: the label (icons, pango
    # markup) is what wofi shows, the target is the connection the handler acts
    # on. Green play icon means the entry connects, red cross means it drops.
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.gnugrep
        pkgs.networkmanager
        pkgs.systemd
        pkgs.wofi
        pkgs.libnotify
        pkgs.mullvad
      ]
    }:''${PATH:+:$PATH}

    entries=""
    connected_label="<span foreground='#d64530'>󰅖</span>  disconnect"
    idle_label="<span foreground='#4caf50'>󰐊</span>  connect"

    # Mullvad (managed by its daemon, not by NetworkManager).
    if ${mullvadCli} status >/dev/null 2>&1; then
      case "$(${mullvadCli} status 2>/dev/null || true)" in
        *Connected*) entries+="$(printf '%-24s\t%s' "Mullvad" "$connected_label")"$'\n' ;;
        *)           entries+="$(printf '%-24s\t%s' "Mullvad" "$idle_label")"$'\n' ;;
      esac
    fi

    # Ensimag OpenVPN systemd service.
    if systemctl cat openvpn-ensimag.service >/dev/null 2>&1; then
      if systemctl is-active --quiet openvpn-ensimag.service; then
        entries+="$(printf '%-24s\t%s' "Ensimag VPN" "$connected_label")"$'\n'
      else
        entries+="$(printf '%-24s\t%s' "Ensimag VPN" "$idle_label")"$'\n'
      fi
    fi

    # VPN/wireguard connections known to NetworkManager.
    while IFS= read -r line; do
      name="''${line#*:}"
      [ -n "$name" ] || continue
      state="$(nmcli -g GENERAL.STATE connection show "$name" 2>/dev/null || true)"
      case "$state" in
        *activated*) entries+="$(printf '%-24s\t%s' "$name" "$connected_label")"$'\n' ;;
        *)           entries+="$(printf '%-24s\t%s' "$name" "$idle_label")"$'\n' ;;
      esac
    done < <(nmcli -g TYPE,NAME connection show 2>/dev/null | grep -E '^(vpn|wireguard):')

    [ -n "$entries" ] || { notify-send "VPN" "No VPN connections configured"; exit 0; }

    choice="$(printf '%s' "$entries" | ${pkgs.wofi}/bin/wofi --show dmenu --prompt "vpn" --insensitive \
      --allow-markup --style ${wofiMenuStyle} --width 35% --height 40%)" || exit 0

    target="''${choice%%$'\t'*}"
    info="''${choice#*$'\t'}"
    target="$(printf '%s' "$target" | sed 's/ *$//')"
    [ -n "$target" ] || exit 0

    case "$info" in
      *disconnect*)
        case "$target" in
          Mullvad)
            ${mullvadCli} disconnect && notify-send "VPN" "Mullvad disconnected" \
              || notify-send -u critical "VPN" "Failed to disconnect Mullvad"
            ;;
          "Ensimag VPN")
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
      *)
        case "$target" in
          Mullvad)
            ${mullvadCli} connect && notify-send "VPN" "Mullvad connected" \
              || notify-send -u critical "VPN" "Failed to connect Mullvad"
            ;;
          "Ensimag VPN")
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

  powerInfo = pkgs.writeShellScript "waybar-power-info" ''
    # Wattage tile with details on hover: watts on the tile, and the tooltip
    # shows the power-consumption numbers (draw, voltage, battery energy and
    # time left) with the CPU speed under them (the old cpu tile now lives
    # here). A handful of /sys reads per interval: the same power_supply files
    # the battery module reads plus the cpufreq files the cpu module read.
    # On AC with a full battery the gauge reports 0, so the tile falls back to
    # the RAPL platform counter - a real measurement of what the machine draws.
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
      ]
    }:''${PATH:+:$PATH}

    bat=/sys/class/power_supply/BAT0
    power=$(cat "$bat/power_now" 2>/dev/null || echo 0)     # µW
    voltage=$(cat "$bat/voltage_now" 2>/dev/null || echo 0) # µV
    energy=$(cat "$bat/energy_now" 2>/dev/null || echo 0)   # µWh
    capacity=$(cat "$bat/capacity" 2>/dev/null || echo 0)
    status=$(cat "$bat/status" 2>/dev/null || echo Unknown)

    # W / V / Wh with one decimal: round to tenth units first, then split.
    w10=$(((power + 50000) / 100000))
    watts="$((w10 / 10)).$((w10 % 10))"
    v10=$(((voltage + 50000) / 100000))
    volt="$((v10 / 10)).$((v10 % 10))"
    e10=$(((energy + 50000) / 100000))
    wh="$((e10 / 10)).$((e10 % 10))"

    case "$status" in
      Discharging)
        time=""
        if [ "$power" -gt 0 ]; then
          mins=$((energy * 60 / power))
          time=" ($((mins / 60))h $((mins % 60))m left)"
        fi
        batt="$capacity% - $wh Wh$time"
        ;;
      Charging)
        time=""
        full=$(cat "$bat/energy_full" 2>/dev/null || echo 0)
        if [ "$power" -gt 0 ] && [ "$full" -gt "$energy" ]; then
          mins=$(((full - energy) * 60 / power))
          time=" ($((mins / 60))h $((mins % 60))m to full)"
        fi
        batt="$capacity% - charging$time"
        ;;
      Full | "Not charging")
        batt="$capacity% - full (on AC)"
        ;;
      *)
        batt="$capacity% - $wh Wh"
        ;;
    esac

    # Average core frequency in GHz (same number the old cpu tile showed).
    sum=0
    n=0
    for f in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq; do
      [ -r "$f" ] || continue
      sum=$((sum + $(cat "$f")))
      n=$((n + 1))
    done
    ghz="0.00"
    if [ "$n" -gt 0 ]; then
      avg=$((sum / n)) # kHz
      ghz="$((avg / 1000000)).$(printf '%02d' $(((avg / 10000) % 100)))"
    fi

    # RAPL energy counters (made readable by the tmpfiles rule in this
    # module): consumed energy in µJ per domain. The difference between two
    # samples gives real watts even on AC. psys = the whole platform (CPU +
    # GPU + memory controller), package = the CPU alone. The counters wrap
    # every now and then (small range), so a wrapped delta is corrected with
    # max_energy_range_uj.
    now=$(date +%s)
    rapl_state="''${XDG_RUNTIME_DIR:-/tmp}/waybar-power-rapl.state"
    pkg_e=""
    pkg_max=""
    psys_e=""
    psys_max=""
    for d in /sys/class/powercap/intel-rapl*/; do
      [ -r "$d/energy_uj" ] || continue
      e=$(cat "$d/energy_uj" 2>/dev/null)
      m=$(cat "$d/max_energy_range_uj" 2>/dev/null || echo 0)
      case "$(cat "$d/name" 2>/dev/null)" in
        psys)
          psys_e="$e"
          psys_max="$m"
          ;;
        package*)
          pkg_e="$e"
          pkg_max="$m"
          ;;
      esac
    done

    # Tenth-watts from one domain: (current, previous, wrap max). Prints
    # nothing when the data is missing (first run, or RAPL not readable).
    tenth_w() {
      if [ -n "$1" ] && [ -n "$2" ] && [ "$rapl_dt" -gt 0 ]; then
        delta=$(($1 - $2))
        if [ "$delta" -lt 0 ]; then
          delta=$((delta + $3))
        fi
        if [ "$delta" -ge 0 ]; then
          # µJ/s = µW; tenth-watts = µW / 1e5.
          echo "$((delta / rapl_dt / 100000))"
        fi
      fi
    }

    rapl_dt=0
    prev_rapl="$(cat "$rapl_state" 2>/dev/null)"
    if [ -n "$prev_rapl" ]; then
      prev_pkg="''${prev_rapl%% *}"
      rest="''${prev_rapl#* }"
      prev_psys="''${rest%% *}"
      prev_t="''${rest##* }"
      rapl_dt=$((now - prev_t))
    fi
    printf '%s %s %s\n' "$pkg_e" "$psys_e" "$now" > "$rapl_state"
    pkg_w10="$(tenth_w "$pkg_e" "$prev_pkg" "$pkg_max")"
    psys_w10="$(tenth_w "$psys_e" "$prev_psys" "$psys_max")"

    # Same thresholds the battery tile uses: 30% orange, 15% red.
    if [ "$capacity" -lt 15 ]; then
      class="critical"
    elif [ "$capacity" -lt 30 ]; then
      class="warning"
    else
      class=""
    fi

    # On AC with a full battery the gauge has nothing to measure (power_now =
    # 0): use the RAPL platform measurement for the tile there instead.
    if [ "$power" -eq 0 ] && [ -n "$psys_w10" ]; then
      w10=$psys_w10
      watts="$((w10 / 10)).$((w10 % 10))"
    fi

    tips="Power draw: $watts W"
    if [ -n "$pkg_w10" ]; then
      tips="$tips\\nCPU package: $((pkg_w10 / 10)).$((pkg_w10 % 10)) W"
    fi
    if [ -n "$psys_w10" ]; then
      tips="$tips\\nPlatform: $((psys_w10 / 10)).$((psys_w10 % 10)) W"
    fi
    tips="$tips\\nVoltage: $volt V\\nBattery: $batt\\nCPU speed: $ghz GHz"

    printf '{"text": "󰉁  %s W", "tooltip": "%s", "class": "%s"}\n' "$watts" "$tips" "$class"
  '';

  netStatus = pkgs.writeShellScript "waybar-net-status" ''
    # Compact network tile: icon + the FIRST 5 characters of the network name,
    # padded so the tile width never changes. The hover shows the full name,
    # the signal and the download/
    # upload speeds; clicking opens the Wi-Fi menu. JSON output keeps the red
    # "disconnected"/"disabled" states the old network module had.
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.networkmanager
      ]
    }:''${PATH:+:$PATH}

    # Integer speed units, rounded to whole numbers (12.5 KiB/s -> 13 KiB/s).
    human_rate() {
      if [ "$1" -lt 1024 ]; then
        echo "$1 B/s"
      elif [ "$1" -lt 1048576 ]; then
        echo "$(((($1 + 512) / 1024))) KiB/s"
      elif [ "$1" -lt 1073741824 ]; then
        echo "$(((($1 + 524288) / 1048576))) MiB/s"
      else
        echo "$(((($1 + 536870912) / 1073741824))) GiB/s"
      fi
    }

    # --- which connection is up? (wired wins: it carries the default route) ---
    kind="none"
    name=""
    dev=""
    while IFS=: read -r ctype cname cdev; do
      case "$ctype" in
        802-3-ethernet)
          kind="wired"
          name="$cname"
          dev="$cdev"
          break
          ;;
        802-11-wireless)
          if [ "$kind" = none ]; then
            kind="wifi"
            name="$cname"
            dev="$cdev"
          fi
          ;;
      esac
    done <<<"$(nmcli -t -f TYPE,NAME,DEVICE connection show --active 2>/dev/null)"

    if [ "$kind" = none ] && [ "$(nmcli radio wifi 2>/dev/null)" = disabled ]; then
      kind="radio-off"
    fi

    # --- signal quality (wifi only), from the wireless core stats ---
    signal=""
    if [ "$kind" = wifi ] && [ -r /proc/net/wireless ]; then
      while read -r ifname rest; do
        case "$ifname" in
          "$dev:"*)
            set -- $rest
            quality="''${2%.}"
            signal="$((quality * 100 / 70))%"
            break
            ;;
        esac
      done < /proc/net/wireless
    fi

    # --- download/upload since the last run (for the tooltip) ---
    state="''${XDG_RUNTIME_DIR:-/tmp}/waybar-net-status.state"
    now=$(date +%s)
    rx=0
    tx=0
    for f in /sys/class/net/*/statistics/rx_bytes; do
      ndev="''${f%/statistics/rx_bytes}"
      ndev="''${ndev##*/}"
      [ "$ndev" = lo ] && continue
      rx=$((rx + $(cat "$f")))
      tx=$((tx + $(cat "/sys/class/net/$ndev/statistics/tx_bytes")))
    done
    prev="$(cat "$state" 2>/dev/null)"
    printf '%s %s %s\n' "$rx" "$tx" "$now" > "$state"
    down="0 B/s"
    up="0 B/s"
    if [ -n "$prev" ]; then
      prev_rx="''${prev%% *}"
      rest="''${prev#* }"
      prev_tx="''${rest%% *}"
      prev_t="''${rest##* }"
      dt=$((now - prev_t))
      if [ "$dt" -gt 0 ] && [ "$rx" -ge "$prev_rx" ] && [ "$tx" -ge "$prev_tx" ]; then
        down="$(human_rate $(((rx - prev_rx) / dt)))"
        up="$(human_rate $(((tx - prev_tx) / dt)))"
      fi
    fi

    # --- tile + hover + state ---
    # Values are made JSON-safe first (a stray quote or backslash would break
    # parsing); the newline escapes live in the printf formats below (\\n), so
    # the filter cannot eat them.
    name="$(printf '%s' "$name" | tr -d '"\\')"
    case "$kind" in
      wifi)
        text="󰤨  $(printf '%5s' "''${name:0:5}")"
        tip="$(printf '%s (%s)\\n󰇚 %s  󰕒 %s\\nclick: Wi-Fi menu' "$name" "$signal" "$down" "$up")"
        class=""
        ;;
      wired)
        text="󰈀  wired"
        tip="$(printf '%s\\n󰇚 %s  󰕒 %s\\nclick: Wi-Fi menu' "$name" "$down" "$up")"
        class=""
        ;;
      radio-off)
        text="󰤮  wifi off"
        tip="$(printf 'Wi-Fi radio is off\\nclick: Wi-Fi menu to turn it back on')"
        class="disabled"
        ;;
      *)
        text="󰤭  no network"
        tip="$(printf 'Not connected\\nclick: Wi-Fi menu')"
        class="disconnected"
        ;;
    esac

    printf '{"text": "%s", "tooltip": "%s", "class": "%s"}\n' "$text" "$tip" "$class"
  '';

  waybarConfig = {
    layer = "top";
    position = "top";
    height = 32;

    modules-left = [
      "mpris"
      "sway/workspaces"
      "custom/next-workspace"
      "sway/mode"
      "disk"
      "custom/power"
    ];
    modules-center = [ "sway/window" ];
    modules-right = [
      "tray"
      "custom/wifi"
      "custom/vpn"
      "pulseaudio"
      "backlight"
      "battery"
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
      interval = 10;
      signal = 8;
      return-type = "json";
      format = "{text}";
      on-click = "${nextWorkspace} open";
    };

    "sway/window" = {
      max-length = 60;
    };

    # Clicking opens the Wi-Fi menu (right-click does the same: no hidden
    # radio toggle that can silently switch wifi off). The tile is compact:
    # icon + the tail of the network name, full details on hover (see the
    # netStatus script).
    "custom/wifi" = {
      exec = "${netStatus}";
      interval = 10;
      return-type = "json";
      format = "{text}";
      on-click = "${wifiMenu}";
      on-click-right = "${wifiMenu}";
    };

    # VPN indicator: always visible as a tile. Shows the connection name when
    # a VPN is up, "off" when down. Click opens a connect/disconnect menu for
    # Mullvad, the openvpn-ensimag service and NM-imported profiles.
    "custom/vpn" = {
      exec = "${vpnStatus}";
      interval = 10;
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

    # Screen brightness tile: scroll to change it in 5% steps (same gesture as
    # the volume tile next to it). Writable thanks to the udev uaccess rule
    # below - without it the sysfs brightness file is root-only.
    backlight = {
      format = "{icon}  {percent}%";
      format-icons = [
        "󰃞"
        "󰃟"
        "󰃠"
      ];
      scroll-step = 5;
      tooltip-format = "Screen brightness: {percent}% (scroll to adjust)";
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

    # Power draw (watts) on the tile; hovering shows the power-consumption
    # details with the CPU speed under them (see the powerInfo script). Also
    # turns orange/red on low battery like the battery tile does.
    "custom/power" = {
      exec = "${powerInfo}";
      interval = 5;
      return-type = "json";
      format = "{text}";
    };

    # Media player control (MPRIS) at the far left, before the workspaces:
    # shows what is
    # playing and hides itself when no player is active. Left click:
    # play/pause, middle click: previous track, right click: next track (the
    # module defaults, no extra wiring needed).
    # interval is essential: with the default 0 the module only reacts to
    # player events, so the title freezes on the first track and the playtime
    # ([{position}/{length}] in the hover text) never moves - MPRIS never emits
    # position updates, they must be polled. 5s keeps updates live with fewer wakeups.
    mpris = {
      interval = 5;
      format = "{player_icon} {title} - {artist}";
      format-paused = "{status_icon} {title} - {artist}";
      player-icons = {
        default = "󰐊";
      };
      status-icons = {
        paused = "󰏤";
      };
      title-len = 30;
    };

    # Disk space on the root filesystem. Waybar reads the filesystem counters
    # with statvfs (the single call `df` uses), so nothing is ever scanned.
    disk = {
      interval = 60;
      path = "/";
      format = "󰋊  {free}";
      tooltip-format = "{used} used out of {total} on {path} ({percentage_used}%)";
    };

    # Date chip; its tooltip shows a full month calendar.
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

  # RAPL energy counters are root-only by default (0400). The wattage tile
  # measures real power draw from them when the battery gauge has nothing to
  # report (on AC). Widening the mode is harmless - the files only contain
  # energy numbers. systemd-tmpfiles supports the glob.
  systemd.tmpfiles.rules = [
    "z /sys/class/powercap/intel-rapl*/energy_uj 0444 root root"
  ];

  # The waybar brightness tile (and `brightnessctl`, used by the sway
  # brightness keys) write /sys/class/backlight/*/brightness, which is
  # root-only by default. Tag it for uaccess so the logged-in seat user gets
  # read/write access - same mechanism udev uses for sound and input devices.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="backlight", TAG+="uaccess"
  '';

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
      #custom-wifi,
      #custom-vpn,
      #pulseaudio,
      #backlight,
      #battery,
      #custom-power,
      #mpris,
      #disk,
      #clock {
        padding: 0 10px;
        margin: 3px 3px;
        background: #2b2b2b;
        color: #ffffff;
      }

      /* ---- attention states: the tile turns red ---- */
      #custom-wifi.disabled,
      #custom-wifi.disconnected,
      #custom-vpn.disconnected,
      #pulseaudio.muted,
      #battery.critical,
      #custom-power.critical {
        background: #d64530;
        color: #ffffff;
      }

      #battery.warning,
      #custom-power.warning {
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
