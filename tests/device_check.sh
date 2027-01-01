#!/usr/bin/env bash
# Installs the emulator build, starts it from the launcher, opens PLAY VS BOTS, plays in a 5v5 match, moves and shoots.
# Judged on what the game reports and on frames it rendered on Android (see systems/device_probe.gd).
set -u
APK=$1; P=com.vinebit.game; fails=0
mkdir -p device; pip install --quiet --break-system-packages pillow 2>/dev/null || pip install --quiet pillow
ok() { echo "PASS  $1"; }
bad() { echo "FAIL  $1"; fails=$((fails + 1)); }
log() { adb logcat -d -s godot; }
scene() { for i in $(seq 1 "$2"); do log | grep -q "scene ready: $1" && { ok "$1 ready after about ${i}s"; return; }; sleep 1; done; bad "$1 did not open within $2 s"; trace; }
# native stack of a stuck game: shows what every thread is waiting for
trace() { adb root >/dev/null; sleep 3; adb shell debuggerd -b "\$(pidof $P)" > "device/stack_$(date +%s).txt" 2>&1; }
adb shell wm size 720x1560; adb shell wm density 280
adb shell settings put secure immersive_mode_confirmations confirmed
sleep 20 # a late screen-size change restarts the activity and kills the engine while it starts
adb logcat -G 4M; adb logcat -c
adb install -r "$APK" || exit 1
sleep 40
# A freshly booted emulator can restart the activity once more; Godot then quits. Start again and say so.
for try in 1 2 3; do
  adb shell monkey -p $P -c android.intent.category.LAUNCHER 1 || exit 1
  for i in $(seq 1 60); do sleep 2; log | grep -q "scene ready: Lobby" && break 2; adb shell pidof $P > /dev/null || break; done
  echo "NOTE  start $try did not reach the lobby"
done
scene Lobby 60; sleep 12
adb shell input tap 1375 650                 # PLAY opens the match options
sleep 6; adb shell input tap 1400 46         # CHOOSE HERO
sleep 6; adb shell input tap 1400 46         # START MATCH, the team introduction follows
scene VineArena 420
for i in $(seq 1 90); do log | grep -q "phase 2" && break; sleep 2; done # the countdown runs in slow motion here
adb shell input swipe 196 540 196 440 15000   # move forward
sleep 6
adb shell input swipe 1370 545 1372 545 12000 # hold attack
sleep 8
adb shell input tap 330 510                  # team commands
sleep 4; adb shell input tap 800 360          # mark the spot
sleep 45                                     # let the match run: memory and bots over time
adb shell pidof $P > /dev/null && ok "app still running" || bad "app stopped"
adb logcat -d > device/logcat.txt
grep "\[vinebit\]" device/logcat.txt | cut -c32-
for i in $(seq -w 1 60); do adb exec-out run-as $P cat files/frame_$i.png > device/frame_$i.png 2>/dev/null; done
find device -name 'frame_*.png' -size -3k -delete
python3 - <<'PY' || fails=$((fails + 1))
import glob, re, sys
from PIL import Image, ImageStat
good = 0
for f in sorted(glob.glob("device/frame_*.png")):
    try: im = Image.open(f).convert("RGB")
    except Exception: continue
    s = im.resize((390, 180)); sd = sum(ImageStat.Stat(s).stddev) / 3
    good += sd > 6 and len(s.getcolors(80000) or []) > 200
print(("PASS" if good >= 4 else "FAIL") + f"  {good} real pictures rendered on Android")
log = open("device/logcat.txt", errors="ignore").read()
arena = re.findall(r"scene VineArena .*?pos \((.*?)\) ammo (\d+)", log)
z = [float(p.split(",")[2]) for p, _ in arena]; ammo = [int(a) for _, a in arena]
moved = bool(z) and max(z) - min(z) > 1; shot = bool(ammo) and min(ammo) < 10
bots = re.findall(r"bots (\d+) moving (\d+) score (\d+):(\d+) phase (\d) .*?rss (\d+)", log)
met = bool(bots) and any(int(b[0]) == 9 and int(b[1]) >= 3 and b[4] == "2" for b in bots)
print(("PASS" if met else "FAIL") + "  nine bots play on Android")
if bots: print("memory MB over time:", [round(int(b[5]) / 1024) for b in bots][:: max(1, len(bots) // 10)], "last score %s:%s" % bots[-1][2:4])
print(("PASS" if moved else "FAIL") + "  touch joystick moves the hero"); print(("PASS" if shot else "FAIL") + "  touch attack button fires")
sys.exit(0 if good >= 4 and moved and shot and met else 1)
PY
grep -qE "SCRIPT ERROR|FATAL EXCEPTION|Fatal signal" device/logcat.txt && bad "errors in the log"
echo "DEVICE RESULT  $fails failed"; exit $((fails > 0))
