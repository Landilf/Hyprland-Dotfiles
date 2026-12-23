#! /bin/sh

killall .nwg-dock-hyprland-wrapped
sleep 0.3s
nwg-dock-hyprland -l overlay -mb 10 -lp 'start' -w 10 -c "$HOME/.config/RofiScripts/Launcher/Launcher.sh --applications" -i 48 -iw '-98' -o eDP-1 -d -hd 20 -ico "/home/$USER/.config/nwg-dock-hyprland/logo2.png"
