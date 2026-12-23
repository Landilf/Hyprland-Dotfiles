#!/usr/bin/env python3
import json
import pathlib
import subprocess
import sys

home = pathlib.Path.home()
scripts = home / '.config/hypr/scripts'
actions = {'touchpad': ('toggle_touchpad_typing.sh', None), 'profile': ('asus_power_profile.sh', '--toggle'), 'refresh': ('power_refresh.sh', '--toggle'), 'resolution': ('screen_resolution.sh', '--toggle')}

def run(name, arg):
    command = ['bash', str(scripts / name)]
    if arg:
        command.append(arg)
    return subprocess.run(command, capture_output=True, text=True, check=False)

if len(sys.argv) > 1:
    name, arg = actions[sys.argv[1]]
    result = run(name, arg)
    if result.returncode:
        subprocess.run(['notify-send', 'Settings', 'Failed to change setting'], check=False)

config = (home / '.config/hypr/lua/input.lua').read_text()
profile = run('asus_power_profile.sh', '--status').stdout.strip().split(maxsplit=1)
refresh = run('power_refresh.sh', '--status').stdout.strip().split(maxsplit=1)
resolution = run('screen_resolution.sh', '--status').stdout.strip()
print(json.dumps({'touchpad': 'Touchpad while typing: ' + ('Off' if 'disable_while_typing = true' in config else 'On'), 'profile': 'Power mode: ' + (profile[1] if len(profile) > 1 else 'Unknown'), 'refresh': 'Refresh rate: ' + (refresh[1] if len(refresh) > 1 else '?Hz'), 'resolution': 'Resolution: ' + (resolution or '?')}))
