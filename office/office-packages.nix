{ pkgs, imports, ... }:

let
  # VLC with the "Preferred decoders list" forced to "spudec,avcodec".
  vlc = pkgs.symlinkJoin {
    name = "vlc";
    paths = [ pkgs.vlc ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      rm $out/bin/vlc
      makeWrapper ${pkgs.vlc}/bin/vlc $out/bin/vlc \
        --add-flags "--codec=spudec,avcodec"

      for f in $out/bin/cvlc $out/bin/nvlc $out/bin/qvlc $out/bin/rvlc $out/bin/svlc; do
        [ -e "$f" ] || continue
        rm "$f"
        substitute ${pkgs.vlc}/bin/$(basename "$f") "$f" \
          --replace-fail "${pkgs.vlc}/bin/vlc" "$out/bin/vlc"
      done

      for f in $out/share/applications/*.desktop; do
        name=$(basename "$f")
        rm "$f"
        substitute ${pkgs.vlc}/share/applications/"$name" "$f" \
          --replace-fail "${pkgs.vlc}/bin/vlc" "$out/bin/vlc"
      done
    '';
  };
in
{
  environment.systemPackages = with pkgs; [
    # extra utilities
    thunderbird
    kdePackages.dolphin
    kdePackages.qtsvg # dolphin svg icons
    vlc
    flameshot
  ];

  # fonts for thunderbird's modules
  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-color-emoji
    liberation_ttf
  ];

  # mullvad
  services.mullvad-vpn = {
    enable = true;
    # Power saving: no Electron GUI app (it was idling at ~14% CPU). The
    # daemon keeps the VPN up; the waybar VPN menu and the `mullvad` CLI
    # control it.
    gui.enable = false;
  };

  services.syncthing = {
    enable = true;
    user = "fihnn";
    group = "users";
    openDefaultPorts = true; # Open ports in the firewall for Syncthing. (NOTE: this will not open syncthing gui port)
  };

  # Ensure existing Syncthing state/config created under the default `syncthing`
  # user is owned by `fihnn:users` while preserving existing file permissions.
  systemd.tmpfiles.rules = [
    "Z /var/lib/syncthing - fihnn users -"
  ];

}
