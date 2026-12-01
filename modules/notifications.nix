{ pkgs, ... }:

# Notification daemon (mako).
#
# mako's default is to keep every notification on screen until it is dismissed
# (default-timeout=0). Cap them at 5 seconds instead. ignore-timeout makes that
# cap apply even when the sending app asks for a longer expiry.
let
  makoConfig = pkgs.writeText "mako-config" ''
    default-timeout=5000
    ignore-timeout=1
  '';
in
{
  # mako only looks at $XDG_CONFIG_HOME/mako/config (it has no /etc/xdg
  # fallback), so link the generated config there instead of using
  # environment.etc.
  systemd.user.tmpfiles = {
    enable = true;
    rules = [
      "d %h/.config/mako - - - -"
      "L+ %h/.config/mako/config - - - - ${makoConfig}"
    ];
  };
}
