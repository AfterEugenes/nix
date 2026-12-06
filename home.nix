{ pkgs, ... }:

{
  home.stateVersion = "26.11"; # Match your NixOS release; don't change it later.

  services.flameshot = {
    enable = true;
    settings.General = {
      savePath = "/Persistent/Pictures/Screenshots";
      # Without this Flameshot always pops the "Save screenshot" dialog
      # (prefilled, but you can navigate anywhere) and re-points savePath to
      # whatever folder you last saved in. With it, the Save action writes
      # straight into savePath using the auto-generated filename.
      savePathFixed = true;
    };
  };

  # Flameshot validates savePath with an "existing directory" check: if the
  # folder is missing (or not writable) it *silently* falls back to ~/Pictures
  # and the setting looks like it does nothing. Make sure it always exists.
  systemd.user.tmpfiles.rules = [
    "d /Persistent/Pictures/Screenshots 0755 - - -"
  ];
}
