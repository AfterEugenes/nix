{
  lib,
  pkgs,
  buildFHSEnv,
  fetchurl,
  jdk,
  makeDesktopItem,
  unzip,
  # Path to the Burp loader jar used as the java agent.
  # Drop it next to this file as `loader.jar`, or pass `loaderJar = ./my/loader.jar;`
  # to callPackage. Note: the file must be tracked by git (`git add`) so the flake
  # can see it.
  loaderJar ? (
    if builtins.pathExists ./loader.jar then
      ./loader.jar
    else
      throw "modules/burpsuite: loader.jar is missing. Place it at modules/burpsuite/loader.jar (and `git add` it), or pass `loaderJar = /path/to/loader.jar;` to callPackage."
  ),
}:
let
  version = "2025.1.1";

  productName = "pro";
  productDesktop = "BurpSuite Professional";
  burpHash = "sha256-17COQ9deYkzmaXBbg1arD3BQY7l3WZ9FakLXzTxgmr8=";

  burpSrc = fetchurl {
    name = "burpsuite.jar";
    urls = [
      "https://portswigger.net/burp/releases/download?product=${productName}&version=${version}&type=Jar"
      "https://web.archive.org/web/https://portswigger.net/burp/releases/download?product=${productName}&version=${version}&type=Jar"
    ];
    hash = burpHash;
  };

  pname = "burpsuitepro";

  description = "An integrated platform for performing security testing of web applications";
  desktopItem = makeDesktopItem {
    name = "burpsuitepro";
    exec = pname;
    icon = pname;
    desktopName = productDesktop;
    comment = description;
    categories = [
      "Development"
      "Security"
      "System"
    ];
  };
in
buildFHSEnv {
  inherit pname version;

  # The bubblewrap sandbox of buildFHSEnv mounts a tmpfs over /etc (only a few
  # selected entries are bound back), so anything below /etc — e.g. this very
  # config directory — is invisible inside the sandbox. buildFHSEnv would pass
  # `--chdir "$(pwd)"`, making bwrap abort with "Can't chdir to ..." when Burp
  # is launched from there. Do the chdir ourselves and fall back to $HOME for
  # such launch directories.
  chdirToPwd = false;
  extraBwrapArgs = [
    ''--chdir "$(case "$(pwd)" in /etc|/etc/*) echo "''${HOME:-/}" ;; *) pwd ;; esac)"''
  ];

  runScript = "${jdk}/bin/java --add-opens=java.desktop/javax.swing=ALL-UNNAMED --add-opens=java.base/java.lang=ALL-UNNAMED --add-opens=java.base/jdk.internal.org.objectweb.asm=ALL-UNNAMED --add-opens=java.base/jdk.internal.org.objectweb.asm.tree=ALL-UNNAMED -javaagent:${loaderJar} -noverify -jar ${burpSrc}";

  targetPkgs =
    pkgs: with pkgs; [
      alsa-lib
      at-spi2-core
      cairo
      cups
      dbus
      expat
      glib
      gtk3
      gtk3-x11
      jython
      libcanberra-gtk3
      libdrm
      udev
      libxkbcommon
      libgbm
      nspr
      nss
      pango
      libx11
      libxcb
      libxcomposite
      libxdamage
      libxext
      libxfixes
      libxrandr
    ];

  extraInstallCommands = ''
    mkdir -p $out/share/pixmaps
    mkdir -p $out/share

    ${lib.getBin unzip}/bin/unzip -p ${burpSrc} resources/Media/icon64${productName}.png > $out/share/pixmaps/burpsuitepro.png

    cp ${burpSrc} $out/share/burpsuite_pro_v${version}.jar
    cp ${loaderJar} $out/share/loader.jar

    # Create loader executable
    mkdir -p $out/bin
    echo "#!${pkgs.bash}/bin/bash" > $out/bin/loader
    echo "exec \"${jdk}/bin/java\" -jar \"$out/share/loader.jar\" \"\$@\"" >> $out/bin/loader
    chmod +x $out/bin/loader

    cp -r ${desktopItem}/share/applications $out/share
  '';

  meta = with lib; {
    inherit description;
    longDescription = ''
      Burp Suite is an integrated platform for performing security testing of web applications.
      Its various tools work seamlessly together to support the entire testing process, from
      initial mapping and analysis of an application's attack surface, through to finding and
      exploiting security vulnerabilities.
    '';
    homepage = "https://github.com/sammhansen/Burpsuite-Professional.git";
    changelog =
      "https://portswigger.net/burp/releases/professional-community-"
      + replaceStrings [ "." ] [ "-" ] version;
    sourceProvenance = with sourceTypes; [ binaryBytecode ];
    license = licenses.unfree;
    platforms = jdk.meta.platforms;
    hydraPlatforms = [ ];
    maintainers = with maintainers; [
      bennofs
      fab
    ];
    mainProgram = pname;
  };
}
