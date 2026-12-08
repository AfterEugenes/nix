{ pkgs, imports, ... }:
{
  programs.kitty = {
    enable = true;

    settings.enabled_layouts = "grid,stack";

    keybindings = {
      # Focus the neighboring pane
      "ctrl+shift+left" = "neighboring_window left";
      "ctrl+shift+down" = "neighboring_window down";
      "ctrl+shift+up" = "neighboring_window up";
      "ctrl+shift+right" = "neighboring_window right";

      # Move/rearrange the focused pane
      "ctrl+alt+left" = "move_window left";
      "ctrl+alt+down" = "move_window down";
      "ctrl+alt+up" = "move_window up";
      "ctrl+alt+right" = "move_window right";

      # Toggle the focused pane between normal and full-size
      # "ctrl+alt+f" = "toggle_layout stack";
    };
  };

}
