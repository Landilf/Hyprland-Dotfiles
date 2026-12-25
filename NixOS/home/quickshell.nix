{ pkgs, inputs, ... }:
let
  qsVpets = pkgs.callPackage ../pkgs/qs-vpets.nix { qsVpetsInput = inputs.qs-vpets; };

  quickshellOverviewConfig = pkgs.writeText "quickshell-overview-config.json" (
    builtins.toJSON {
      appearance = {
        colorSource = "matugen";
        font.family = {
          main = "JetBrains Mono Nerd Font";
          title = "JetBrains Mono Nerd Font";
          expressive = "JetBrains Mono Nerd Font";
        };
      };
      overview = {
        rows = 2;
        columns = 5;
        hideEmptyRows = true;
        previewsEnabled = true;
        previewMode = "live";
        includeInactiveMonitorPreviews = true;
        showSpecialWorkspaces = true;
        scrolling.enable = false;
      };
    }
  );

  # Include the config in the same source tree: a separate nested home.file
  # entry loses to the recursive overview link during Home Manager activation.
  # Guard empty colors during QML startup and avoid requesting the missing
  # fallback icon when an application icon is unavailable.
  quickshellOverview = pkgs.runCommand "quickshell-overview-patched" { } ''
    cp -R ${inputs.quickshell-overview}/. "$out"
    chmod u+w "$out"
    cp --remove-destination ${quickshellOverviewConfig} "$out/config.json"
    substituteInPlace "$out/common/functions/ColorUtils.qml" \
      --replace-fail 'function applyAlpha(color, alpha) {' 'function applyAlpha(color, alpha) { if (!color) return "transparent";'
    substituteInPlace "$out/modules/overview/OverviewWindow.qml" \
      --replace-fail 'property var iconPath: iconName.length > 0 ? Quickshell.iconPath(iconName, "image-missing") : ""' 'property var iconPath: iconName.length > 0 ? Quickshell.iconPath(iconName) : ""'
  '';
in
{

  programs.qs-vpets = {
    enable = true;
    package = qsVpets;
  };

  # Keep the overview module and its config pinned through flake.lock.
  home.file.".config/quickshell/overview" = {
    source = quickshellOverview;
    recursive = true;
  };
}
