#!/usr/bin/env python3
"""Drive the watch UI over ADB: list what is on screen, tap an item by its text, scroll.

  ui.py dump                 list visible texts with their state
  ui.py tap "Text"           tap the item whose text/description equals (or contains) Text; scrolls to find it
  ui.py scroll down|up       one swipe
  ui.py key back|home        press a key
"""
import os, re, subprocess, sys, time
import xml.etree.ElementTree as ET

ADB = os.environ.get("ADB", os.path.expanduser("~/android-platform-tools/platform-tools/adb"))


def serial():
    s = os.environ.get("SERIAL")
    if s:
        return s
    # Pick the watch by model, never "the first device": a headset or phone may also be attached.
    model = os.environ.get("WATCH_MODEL", "SM_R895F")
    out = subprocess.run([ADB, "devices", "-l"], capture_output=True, text=True).stdout.splitlines()[1:]
    for line in out:
        p = line.split()
        if len(p) >= 2 and p[1] == "device" and f"model:{model}" in line:
            return p[0]
    sys.exit("no connected watch")


S = serial()


def sh(*args, timeout=40):
    return subprocess.run([ADB, "-s", S, "shell", *args], capture_output=True, text=True, timeout=timeout).stdout


def nodes():
    for _ in range(3):
        sh("uiautomator", "dump", "/sdcard/ui_dump.xml")
        xml = sh("cat", "/sdcard/ui_dump.xml")
        if xml.strip().startswith("<?xml"):
            break
        time.sleep(1)
    else:
        return []
    res = []
    for n in ET.fromstring(xml).iter("node"):
        a = n.attrib
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds", ""))
        if not m:
            continue
        x1, y1, x2, y2 = map(int, m.groups())
        res.append(dict(text=a.get("text", ""), desc=a.get("content-desc", ""), cls=a.get("class", "").split(".")[-1],
                        rid=a.get("resource-id", "").split("/")[-1], clickable=a.get("clickable") == "true",
                        checked=a.get("checked") == "true", checkable=a.get("checkable") == "true",
                        selected=a.get("selected") == "true", box=(x1, y1, x2, y2), pkg=a.get("package", "")))
    return res


def dump():
    ns = nodes()
    pk = {n["pkg"] for n in ns}
    print("package:", ", ".join(sorted(pk)))
    for n in ns:
        label = n["text"] or n["desc"]
        if not label and not n["checkable"]:
            continue
        flags = "".join([" [clickable]" if n["clickable"] else "", " [CHECKED]" if n["checked"] else "",
                         " [checkable]" if n["checkable"] and not n["checked"] else "", " [selected]" if n["selected"] else ""])
        print(f"  {label!r:48} {n['cls']:14} {n['rid']:28} {n['box']}{flags}")


def find(label):
    ns = nodes()
    low = label.lower()
    exact = [n for n in ns if n["text"].lower() == low or n["desc"].lower() == low]
    part = [n for n in ns if low in n["text"].lower() or low in n["desc"].lower()]
    cands = exact or part
    # keep only items whose centre is on the 450x450 screen
    cands = [n for n in cands if 0 <= (n["box"][1] + n["box"][3]) // 2 <= 450 and n["box"][3] > n["box"][1]]
    return cands[0] if cands else None


def swipe(direction):
    if direction == "down":   # reveal content further down
        sh("input", "swipe", "225", "320", "225", "130", "250")
    else:
        sh("input", "swipe", "225", "130", "225", "320", "250")
    time.sleep(0.8)


def tap(label, max_scrolls=12):
    for i in range(max_scrolls + 1):
        n = find(label)
        if n:
            x1, y1, x2, y2 = n["box"]
            cx, cy = (x1 + x2) // 2, (y1 + y2) // 2
            if 40 <= cy <= 410:
                sh("input", "tap", str(cx), str(cy))
                print(f"tapped {label!r} at {cx},{cy}")
                time.sleep(1.2)
                return True
        swipe("down")
    print(f"NOT FOUND: {label!r}")
    return False


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "dump"
    if cmd == "dump":
        dump()
    elif cmd == "tap":
        sys.exit(0 if tap(sys.argv[2]) else 1)
    elif cmd == "scroll":
        swipe(sys.argv[2])
    elif cmd == "key":
        sh("input", "keyevent", {"back": "4", "home": "3"}[sys.argv[2]])
    else:
        sys.exit(__doc__)
