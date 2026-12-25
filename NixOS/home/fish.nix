{ lib, pkgs, ... }:
{
  # Fish shell configuration
  programs.fish = {
    enable = true;
    interactiveShellInit = lib.mkAfter ''
      set -g fish_color_autosuggestion brblack
      set -U fish_greeting ""
    '';
    functions = {
      kitty-theme = ''
        for socket in /tmp/kitty-*
          kitty @ --to unix:$socket set-colors ~/.config/kitty/themes/Matugen.conf
        end
      '';
      region = ''
        set -l country (${pkgs.curl}/bin/curl \
          --connect-timeout 3 \
          --max-time 8 \
          --silent \
          --show-error \
          --fail \
          https://www.cloudflare.com/cdn-cgi/trace \
          | ${pkgs.gnugrep}/bin/grep '^loc=' \
          | ${pkgs.coreutils}/bin/cut -d= -f2)

        if test -z "$country"
          echo 'Не удалось определить страну внешнего IP.' >&2
          return 1
        end

        echo $country
      '';
      codex = ''
        # The request follows the system route, so it reflects the active VPN exit.
        set -l country (region)
        if test -z "$country"
          return 1
        end

        if test "$country" = RU
          echo 'Codex не запущен: внешний IP определяется как RU. Включи VPN в Throne.' >&2
          return 1
        end

        command codex $argv
      '';
      nfu = ''
        set -l flake_dir "$HOME/Hyprland-Dotfiles/NixOS"
        set -l selected
        if test (count $argv) -eq 0
          set selected nixpkgs nixpkgs-unstable home-manager prism-cracked quickshell-overview qs-vpets matugen
        else
          for item in $argv
            switch $item
              case all
                if test (count $argv) -ne 1
                  echo 'Используй nfu all отдельно.' >&2; return 2
                end
                command nix flake update --flake "$flake_dir"; return $status
              case heavy
                set -a selected nixpkgs-heavy nixpkgs-ollama
              case rpcs3 whisper-cpp
                set -a selected nixpkgs-heavy
              case stable
                set -a selected nixpkgs home-manager
              case unstable
                set -a selected nixpkgs-unstable
              case nixpkgs nixpkgs-unstable nixpkgs-heavy nixpkgs-ollama home-manager prism-cracked quickshell-overview qs-vpets matugen
                set -a selected $item
              case '*'
                echo "Неизвестная группа или flake input: $item" >&2
                echo 'Доступны: stable, unstable, heavy, all, rpcs3, whisper-cpp и имена flake inputs.' >&2
                return 2
            end
          end
        end
        command nix flake update --flake "$flake_dir" (string join \n $selected | sort -u)
      '';
    };
    shellAliases = {
      adb = "~/ProgrammingSoftware/Android/Sdk/platform-tools/adb";
      nrs = "sudo nixos-rebuild switch --flake ~/Hyprland-Dotfiles/NixOS#nix-btw";
      nrb = "sudo nixos-rebuild boot --flake ~/Hyprland-Dotfiles/NixOS#nix-btw";
      nce = "vim ~/Hyprland-Dotfiles/NixOS/configuration.nix";
      nhe = "vim ~/Hyprland-Dotfiles/NixOS/home.nix";
      nfe = "vim ~/Hyprland-Dotfiles/NixOS/flake.nix";
      try = "nix-shell -p";
      ncg = "sudo nix-collect-garbage -d";
      cff = "reset && nitch";
      ns = "nix-search-tv print | fzf --preview 'nix-search-tv preview {}' --scheme history";
      ls = "eza -la";
      dcuw = "docker compose -f ~/.config/windows-docker/compose.yaml up -d";
      dcdw = "docker compose -f ~/.config/windows-docker/compose.yaml down";
    };
  };

  # Starship prompt
  programs.starship = {
    enable = true;
    enableFishIntegration = true;
  };
}
