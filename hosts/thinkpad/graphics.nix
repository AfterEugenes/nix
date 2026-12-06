{ pkgs, config, ... }:

# All ThinkPad-specific GPU support (this machine: Intel i7-1270P "Alder Lake",
# Xe iGPU on 00:02.0, driven by the i915/xe kernel driver). The generic graphics
# stack (Mesa etc.) is pulled in by programs.sway via hardware.graphics - only
# hardware-specific drivers belong here.
{
  hardware.graphics.enable = true;

  # VA-API (libva) driver for the Intel iGPU. hardware.graphics ships Mesa's
  # Gallium VA drivers (radeonsi, nouveau, r600, ...) but Intel's iHD driver is
  # a separate, non-Mesa package. Without it libva finds no driver for this GPU
  # and every VA-API client fails to initialize and silently falls back to
  # software - e.g. VLC playing an x265 movie logs:
  #   libva info: Trying to open /run/opengl-driver/lib/dri/iHD_drv_video.so
  #   libva info: va_openDriver() returns -1
  #   glconv_vaapi_x11 gl error: vaInitialize: unknown libva error
  # which is very painful for 10-bit HEVC (software decoded, heavy CPU).
  # After `nixos-rebuild switch` verify with:
  #   ls /run/opengl-driver/lib/dri/iHD_drv_video.so
  hardware.graphics.extraPackages = with pkgs; [
    intel-media-driver
  ];
}
