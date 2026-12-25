{
  lib,
  callPackage,
  qsVpetsInput,
}:

let
  base = callPackage (qsVpetsInput + "/nix") { };
  # qmllint cannot resolve Quickshell's screen list type on this Qt version.
  patchedSource = base.shellSrc.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
        substituteInPlace components/SanctuaryWindow.qml \
          --replace-fail '    function _prepareHyprlandPlacement(): void {' '    function _activeToplevel(): var { return ToplevelManager.activeToplevel; }
      function _prepareHyprlandPlacement(): void {' \
          --replace-fail 'const activeTl = ToplevelManager.activeToplevel;' 'const activeTl = root._activeToplevel();'
    '';
  });
in
base.overrideAttrs (old: {
  installPhase =
    builtins.appendContext
      (lib.replaceStrings
        [ (builtins.unsafeDiscardStringContext "${base.shellSrc}") ]
        [ "${patchedSource}" ]
        (builtins.unsafeDiscardStringContext old.installPhase)
      )
      (
        builtins.removeAttrs (builtins.getContext old.installPhase) [
          (builtins.unsafeDiscardStringContext base.shellSrc.drvPath)
        ]
      );
})
