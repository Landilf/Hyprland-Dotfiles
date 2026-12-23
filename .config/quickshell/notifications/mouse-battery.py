#!/usr/bin/env python3
"""Read the CompX receiver's battery report without changing mouse settings."""

import fcntl
import json
import os
from pathlib import Path
import select
import sys
import time

# CompX battery query, documented by ardor-mouse-battery-tray (MIT):
# https://github.com/KhromotozzDevOut/ardor-mouse-battery-tray
HID_ID = "0003:000025A7:0000FA7C"
HIDIOCSFEATURE_17 = 0xC0114806
PACKET = bytes([0x08, 0x04] + [0] * 14 + [0x49])


def receiver():
    for path in sorted(Path("/sys/class/hidraw").glob("hidraw*")):
        try:
            properties = dict(line.split("=", 1) for line in (path / "device/uevent").read_text().splitlines() if "=" in line)
            descriptor = (path / "device/report_descriptor").read_bytes()
        except OSError:
            continue
        if (properties.get("HID_ID") == HID_ID
                and properties.get("HID_PHYS", "").endswith("/input1")
                and b"\x85\x09" in descriptor and b"\x85\x08" in descriptor):
            return Path("/dev") / path.name
    return None


def read_battery(path):
    fd = os.open(path, os.O_RDWR | os.O_NONBLOCK | os.O_CLOEXEC)
    try:
        fcntl.ioctl(fd, HIDIOCSFEATURE_17, PACKET)
        deadline = time.monotonic() + 0.8
        while (remaining := deadline - time.monotonic()) > 0:
            if not select.select([fd], [], [], remaining)[0]:
                break
            report = os.read(fd, 64)
            if (len(report) == 17 and report[:2] == b"\x09\x04"
                    and sum(report) & 0xff == 0x55 and report[2] == 0
                    and report[6] <= 100):
                return report[6]
    finally:
        os.close(fd)
    return None


def main():
    path = receiver()
    if path is None:
        print(json.dumps({"present": False}))
        return
    try:
        percent = read_battery(path)
    except OSError as error:
        print(f"Mouse battery: {error}", file=sys.stderr)
        percent = None
    print(json.dumps({"present": True, "percent": percent}))


if __name__ == "__main__":
    main()
