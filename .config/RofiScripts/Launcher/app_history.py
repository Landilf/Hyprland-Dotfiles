#!/usr/bin/env python3
"""Keep launcher ranking independently, importing the old Rofi counts once."""
import json
import fcntl
import os
from pathlib import Path
import sys
import tempfile

home = Path.home()
state_dir = Path(os.environ.get('XDG_STATE_HOME') or home / '.local/state') / 'quickshell-menu'
state_file = state_dir / 'app-history.json'

def load():
    if state_file.exists():
        try:
            data = json.loads(state_file.read_text())
            return {key: value for key, value in data.items() if isinstance(key, str) and isinstance(value, int) and value >= 0}
        except (OSError, ValueError, AttributeError):
            return {}
    result = {}
    try:
        cache_dir = Path(os.environ.get('XDG_CACHE_HOME') or home / '.cache')
        for line in (cache_dir / 'rofi3.druncache').read_text().splitlines():
            count, name = line.split(' ', 1)
            if name.endswith('.desktop') and count.isdecimal():
                result[name[:-8]] = int(count)
    except (OSError, ValueError):
        pass
    return result

def save(data):
    state_dir.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode='w', encoding='utf-8', dir=state_dir, delete=False) as handle:
        json.dump(data, handle, ensure_ascii=False)
        temporary = handle.name
    os.replace(temporary, state_file)

state_dir.mkdir(parents=True, exist_ok=True)
with (state_dir / 'app-history.lock').open('w') as lock:
    fcntl.flock(lock, fcntl.LOCK_EX)
    counts = load()
    if len(sys.argv) == 3 and sys.argv[1] == 'record':
        app_id = sys.argv[2]
        counts[app_id] = counts.get(app_id, 0) + 1
        save(counts)
    elif sys.argv[1:] == ['load']:
        if not state_file.exists():
            save(counts)
    else:
        sys.exit(2)
print(json.dumps(counts, ensure_ascii=False))
