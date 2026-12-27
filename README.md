# Phone and watch tools over wireless ADB

Scripts for checking and tuning a Galaxy Watch 4 Classic (LTE) and an Android phone from a Linux PC over wireless debugging.

> Addresses, serial numbers, passwords and keys were replaced with placeholders (for example `192.168.0.10`, `QUEST_SERIAL`, `AA:BB:CC:DD:EE:FF`). Put in your own before running anything.

## watch/

The LTE Watch 4 Classic has no USB port, a locked bootloader and no custom ROM, so everything goes through wireless ADB.

| File | What it does |
|---|---|
| `pair.sh` | Pairs the PC with the watch's wireless debugging. |
| `watch-check.sh` | Read-only report: software, battery history, drain per hour. |
| `tune.sh apply` / `undo` | Switches off the preinstalled apps listed in `tune/disable-list.txt` and halves the animations; `undo` reverses all of it. |
| `ui.py` | Reads the watch screen and taps elements by their text. |
| `mirror.sh` | Shows the watch screen on the PC. |
| `finish.sh` | Turns wireless debugging off again. |

## phone/

| File | What it does |
|---|---|
| `padb` | Runs `adb` against the phone on whatever wireless-debugging port it has right now. |
| `wait-phone.sh` | Waits for the phone to come back after a restart. |
