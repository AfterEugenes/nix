{
  imports = [
    ./games-packages.nix
  ];

  # udev rules + uinput so Steam Input can access controller hidraw devices
  # (DualShock 4 etc.). Without this, pads fall back to "lizard mode":
  # only the trackpad works as a mouse and buttons do nothing.
  hardware.steam-hardware.enable = true;
}
