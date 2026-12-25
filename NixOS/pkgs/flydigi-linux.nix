{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  makeWrapper,
  python3,
  gtk4,
  libusb1,
  gobject-introspection,
  glib,
  pango,
  gdk-pixbuf,
  graphene,
  harfbuzz,
}:

let
  python = python3.withPackages (
    ps: with ps; [
      pygobject3
      pycairo
      evdev
    ]
  );
in
stdenvNoCC.mkDerivation {
  pname = "flydigi-linux";
  version = "0-2026-12-04";
  src = fetchFromGitHub {
    owner = "AksharLeo";
    repo = "Flydigi-Linux";
    rev = "dacbc100cc761bf47fce3c76fe341e9bb933889d";
    hash = "sha256-oQ6kqkIOyfbNa2XIvSZuZ1Eb5HTGJ986RAViSrpmfMg=";
  };
  nativeBuildInputs = [ makeWrapper ];
  dontBuild = true;
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share/flydigi-linux" "$out/share/applications" "$out/bin"
    cp -r direwolf flydigi_linux "$out/share/flydigi-linux/"
    makeWrapper ${python}/bin/python "$out/bin/flydigi-linux" \
      --add-flags "-m flydigi_linux" \
      --prefix PYTHONPATH : "$out/share/flydigi-linux" \
      --prefix GI_TYPELIB_PATH : "${
        lib.concatMapStringsSep ":" (pkg: "${lib.getLib pkg}/lib/girepository-1.0") [
          gtk4
          gobject-introspection
          glib
          pango
          gdk-pixbuf
          graphene
          harfbuzz
        ]
      }" \
      --prefix LD_LIBRARY_PATH : "${
        lib.makeLibraryPath [
          gtk4
          libusb1
        ]
      }"
    cat > "$out/share/applications/flydigi-linux.desktop" <<EOF
    [Desktop Entry]
    Name=Flydigi Linux
    Comment=Configure Flydigi Direwolf 4
    Exec=$out/bin/flydigi-linux
    Icon=input-gaming
    Terminal=false
    Type=Application
    Categories=Settings;HardwareSettings;
    EOF
    runHook postInstall
  '';
  meta = {
    description = "Linux configuration utility for Flydigi Direwolf 4";
    homepage = "https://github.com/AksharLeo/Flydigi-Linux";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
    mainProgram = "flydigi-linux";
  };
}
