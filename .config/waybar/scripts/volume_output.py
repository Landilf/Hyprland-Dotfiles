#!/usr/bin/env python3
"""Keep Waybar's native slider mapped to the current EasyEffects output."""

import fcntl
import json
import os
import selectors
import subprocess
import sys
import tempfile
import time
from pathlib import Path

RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}"))
CONFIG = RUNTIME / "waybar-volume.json"
LOCK = RUNTIME / "waybar-volume-monitor.lock"
EASY = "easyeffects_sink"


def output_from_graph(graph):
    nodes = {item["id"]: item.get("info", {}).get("props", {}) for item in graph
             if item.get("type") == "PipeWire:Interface:Node" and "id" in item}
    default = next((entry.get("value", {}).get("name")
                    for item in graph
                    if item.get("type") == "PipeWire:Interface:Metadata"
                    and item.get("props", {}).get("metadata.name") == "default"
                    for entry in item.get("metadata", [])
                    if entry.get("subject") == 0 and entry.get("key") == "default.audio.sink"
                    and isinstance(entry.get("value"), dict)), None)
    if not default:
        return None
    if default != EASY:
        return (default, default)

    connected = set()
    for item in graph:
        if item.get("type") != "PipeWire:Interface:Link":
            continue
        props = item.get("info", {}).get("props", {})
        source = nodes.get(props.get("link.output.node"), {})
        sink_id = props.get("link.input.node")
        sink = nodes.get(sink_id, {})
        if (source.get("node.group") == "ee_sink_group"
                and sink.get("media.class") == "Audio/Sink"
                and sink.get("node.virtual") is not True
                and sink.get("node.name")):
            connected.add(sink_id)
    if not connected:
        return None
    return (default, nodes[min(connected)]["node.name"])


def config_for_output(output):
    if output is None:
        return {"group/volume": {"modules": ["custom/volume-disconnected"]}}
    default, target = output
    config = {"group/volume": {"modules": ["pulseaudio", "pulseaudio/slider"]}}
    if default == EASY:
        mapping = {default: target}
        config["pulseaudio"] = {"sink-mapping": mapping}
        config["pulseaudio/slider"] = {"sink-mapping": mapping}
    return config


def update_config(notify):
    try:
        result = subprocess.run(["pw-dump"], capture_output=True, text=True, timeout=5, check=True)
        output = output_from_graph(json.loads(result.stdout))
        content = json.dumps(config_for_output(output), ensure_ascii=False, sort_keys=True) + "\n"
    except (OSError, subprocess.SubprocessError, ValueError, TypeError, KeyError) as error:
        print(f"waybar-volume: cannot read PipeWire graph: {error}", file=sys.stderr)
        if CONFIG.exists():
            return
        content = json.dumps(config_for_output(None)) + "\n"
    try:
        if CONFIG.exists() and CONFIG.read_text() == content:
            return
        with tempfile.NamedTemporaryFile(mode="w", dir=RUNTIME, prefix="waybar-volume-", delete=False) as file:
            file.write(content)
            name = file.name
        os.replace(name, CONFIG)
        if notify:
            # Waybar reads mappings only when it loads its configuration.
            for process in ("waybar", ".waybar-wrapped"):
                subprocess.run(["pkill", "-SIGUSR2", "-x", process], stdout=subprocess.DEVNULL,
                               stderr=subprocess.DEVNULL, check=False)
    except OSError as error:
        print(f"waybar-volume: cannot update configuration: {error}", file=sys.stderr)


def watch():
    with LOCK.open("w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return
        while True:
            try:
                monitor = subprocess.Popen(["stdbuf", "-oL", "pw-mon", "-N", "-o", "-a", "-p"],
                                           stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
                try:
                    with selectors.DefaultSelector() as selector:
                        selector.register(monitor.stdout, selectors.EVENT_READ)
                        buffer = b""
                        event_type, event_id = None, None
                        types = {}
                        pending = time.monotonic() + 0.3
                        fallback = time.monotonic() + 15
                        while monitor.poll() is None:
                            now = time.monotonic()
                            timeout = max(0, min(pending or fallback, fallback) - now)
                            for key, _ in selector.select(timeout):
                                chunk = os.read(key.fd, 65536)
                                if not chunk:
                                    break
                                buffer += chunk
                                while b"\n" in buffer:
                                    line, buffer = buffer.split(b"\n", 1)
                                    line = line.strip().decode("utf-8", "replace")
                                    if line in ("added:", "removed:", "changed:"):
                                        event_type, event_id = line[:-1], None
                                    elif event_type and line.startswith("id:"):
                                        event_id = line[3:].strip()
                                        if event_type == "removed" and types.pop(event_id, "") in ("Node", "Link", "Metadata"):
                                            pending = time.monotonic() + 0.3
                                    elif event_type and line.startswith("type: PipeWire:Interface:"):
                                        kind = line.split("Interface:", 1)[1].split()[0]
                                        if event_id is not None:
                                            types[event_id] = kind
                                        if kind in ("Link", "Metadata") or (kind == "Node" and event_type == "added"):
                                            pending = time.monotonic() + 0.3
                            now = time.monotonic()
                            if (pending and now >= pending) or now >= fallback:
                                update_config(True)
                                pending = None
                                fallback = now + 15
                finally:
                    monitor.terminate()
                    monitor.wait(timeout=2)
            except (OSError, subprocess.SubprocessError) as error:
                print(f"waybar-volume: monitor stopped: {error}", file=sys.stderr)
            time.sleep(2)
            update_config(True)


if __name__ == "__main__":
    if sys.argv[1:] == ["--once"]:
        update_config(False)
    elif sys.argv[1:] == ["--watch"]:
        watch()
    else:
        sys.exit("usage: volume_output.py --once | --watch")
