{ pkgs, ... }:

let
  # VLC with the "Preferred decoders list" forced to "spudec,avcodec".
  #
  # Why: stock VLC prefers the "spdif" S/PDIF pass-through decoder (it has the
  # highest "audio decoder" priority) for A52/EAC3/DTS/TrueHD tracks and tries
  # to bitstream them. On outputs that are plain analog speakers (our PipeWire
  # sink) that pass-through probe always fails at the start of playback:
  #   vlcpulse audio output error: digital pass-through stream connection failure: No such entity
  #   main audio output error: module not functional
  #   main decoder error: failed to create audio output
  #   main audio output error: too low audio sample frequency (0)
  # and only then falls back to normal PCM decoding. `--codec` is VLC's
  # preferred *module* list (see `vlc -H`): listing avcodec first decodes audio
  # straight to PCM so the doomed probe never runs; listing spudec first keeps
  # DVD/VobSub subtitles on their native decoder (avcodec refuses them).
  # Side effect: no bitstreaming over S/PDIF/HDMI - multichannel PCM is sent
  # instead. Deliberately done with symlinkJoin + makeWrapper (no rebuild of
  # VLC itself); the desktop entries and cvlc/qvlc/... helpers hardcode the
  # unwrapped store path, so they are repointed at the wrapper as well.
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
    gui.enable = true;
  };

}
