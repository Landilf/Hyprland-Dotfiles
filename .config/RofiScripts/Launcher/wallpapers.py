#!/usr/bin/env python3
import json
from pathlib import Path
import subprocess
import sys

scripts = Path.home() / '.config/RofiScripts'
selector = (scripts / 'WallpaperChanger/wall.sh').resolve()
mode = 'light' if selector == (scripts / 'Walls-light/wall.sh').resolve() else 'dark'
if len(sys.argv) == 4 and sys.argv[1] == '--apply':
    mode = sys.argv[2]
    if mode not in ('dark', 'light'):
        sys.exit('Invalid color mode')
folder = scripts / ('Walls-light' if mode == 'light' else 'Walls')
directory = folder / 'Walls'

if len(sys.argv) == 1:
    try:
        files = sorted((p.name for p in directory.iterdir() if p.is_file()), key=str.casefold)
        print(json.dumps({'mode': mode, 'directory': str(directory), 'files': files}, ensure_ascii=False))
    except OSError as error:
        print(json.dumps({'error': str(error), 'files': []}))
        sys.exit(1)
elif len(sys.argv) == 4 and sys.argv[1] == '--apply':
    name = sys.argv[3]
    if name != Path(name).name or not (directory / name).is_file():
        sys.exit('Invalid wallpaper')
    image = directory / name
    subprocess.run(['matugen', 'image', str(image), '-m', mode, '-t', 'scheme-fidelity', '--fallback-color', 'grey'], check=False)
    for link in (folder / 'Wall', scripts / 'WallpaperChanger/Wall'):
        link.unlink(missing_ok=True)
        link.symlink_to(image)
    subprocess.run([str(Path.home() / '.config/hypr/scripts/kbd_adaptive_apply.sh')], check=False)
    subprocess.run([str(Path.home() / '.config/nwg-dock-hyprland/launch.sh')], check=False)
else:
    sys.exit(2)
