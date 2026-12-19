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

  # NVIDIA MX550 (PCI:3:0:0, Ampere GA107) via PRIME Render Offload + RTD3
  # fine-grained power management: the dGPU stays powered off (D3cold) during
  # normal work and wakes only for processes launched with `nvidia-offload`.
  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.nvidia = {
    modesetting.enable = true;
    open = true;
    powerManagement = {
      enable = true;
      finegrained = true;
    };
    prime = {
      offload = {
        enable = true;
        enableOffloadCmd = true;
      };
      intelBusId = "PCI:0:2:0";
      nvidiaBusId = "PCI:3:0:0";
    };
  };

  # Keep Sway on the Intel iGPU so the compositor never opens the NVIDIA DRM
  # device and prevents the dGPU from entering D3cold.
  # Resolve the by-path symlink first: wlroots splits WLR_DRM_DEVICES on ':',
  # so a path containing a PCI address (pci-0000:00:02.0-card) gets split into
  # bogus entries and Sway exits with "Unable to create backend".
  programs.sway.extraSessionCommands = ''
    if intel_card=$(${pkgs.coreutils}/bin/readlink -f /dev/dri/by-path/pci-0000:00:02.0-card 2>/dev/null) && [ -c "$intel_card" ]; then
      export WLR_DRM_DEVICES="$intel_card"
    fi
  '';
}
