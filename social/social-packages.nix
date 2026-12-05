{ pkgs, ... }:

let
  # ---------------------------------------------------------------------------
  # Discord module-loading fix (discord >= 1.0.171)
  #
  # Since 1.0.171 Discord resolves its host modules (discord_desktop_core,
  # discord_voice, ...) exclusively through Node's global module paths. Those
  # are only registered by either
  #   * Discord's own native updater (expects an `app-<version>/` install tree
  #     plus `updater.node`, neither of which exists in the Nix package), or
  #   * `disableUpdater` + `localModulesRoot` in resources/build_info.json.
  #
  # Without this, the packaged build dies on startup with:
  #   fatal: Error: Cannot find module 'discord_desktop_core'
  #
  # Patch 1 (build_info.json) points the module search path at the modules
  # bundled in the store and disables the (non-functional) updater.
  #
  # Patch 2 (app.asar, same byte length so the asar index stays valid) keeps
  # the per-user module *data* directory (~/.config/discord/module_data) for
  # crash logs, voice state and voice message recordings. Without it, those
  # writes would go to the read-only module root in the store.
  # ---------------------------------------------------------------------------
  discordModuleFix = pkgs.writeText "discord-module-fix.py" ''
    import json
    import os
    import sys

    out = sys.argv[1]
    resources = os.path.join(out, "opt", "Discord", "resources")

    # Patch 1: register the bundled modules, don't run the self-updater.
    build_info = os.path.join(resources, "build_info.json")
    os.chmod(build_info, 0o644)
    with open(build_info) as f:
        info = json.load(f)
    info["disableUpdater"] = True
    info["localModulesRoot"] = os.path.join(out, "opt", "Discord", "modules")
    with open(build_info, "w") as f:
        json.dump(info, f, indent=2)
        f.write("\n")

    # Patch 2: module data stays in the writable per-user directory.
    # Rewrites:  moduleDataPath = null != localModulesRoot ? localModulesRoot : ...
    # Into:      moduleDataPath = 1 ? join(userDataPath, "module_data") /* ... */ : ...
    # (identical byte length, so the asar offset index remains valid)
    asar = os.path.join(resources, "app.asar")
    pattern = (
        b'null!=buildInfo.localModulesRoot?buildInfo.localModulesRoot:'
        b'buildInfo.standaloneModules?path_1.default.join(resourcesPath,'
        b'"standalone_modules"):'
    )
    core = b'1?path_1.default.join(userDataPath,"module_data")'
    replacement = core + b'/*' + b'x' * (len(pattern) - len(core) - 5) + b'*/:'
    assert len(replacement) == len(pattern)

    os.chmod(asar, 0o644)
    with open(asar, "rb") as f:
        data = f.read()
    if data.count(pattern) == 1:
        with open(asar, "wb") as f:
            f.write(data.replace(pattern, replacement))
    else:
        print("warning: discord app.asar patch did not apply "
              "(module data directory will point at the store)", file=sys.stderr)
  '';

  discord-unwrapped-fixed = pkgs.discord.unwrappedDiscord.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      ${pkgs.python3}/bin/python3 ${discordModuleFix} "$out"
    '';
  });

  discord-fixed = pkgs.discord.override {
    unwrappedDiscord = discord-unwrapped-fixed;
  };
in

{
  environment.systemPackages = [
    # chat
    discord-fixed
    pkgs.signal-desktop
    pkgs.mullvad-browser
  ];
}
