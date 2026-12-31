#!/usr/bin/env bash
# Installs an APK on a running emulator, starts it from the launcher, enters the arena and shoots.
# Passes only if the game reports each scene AND the screenshots really show a picture.
set -u
APK=$1; P=com.vinebit.game; fails=0
mkdir -p device; pip install --quiet --break-system-packages pillow 2>/dev/null || pip install --quiet pillow
ok() { echo "PASS  $1"; }
bad() { echo "FAIL  $1"; fails=$((fails + 1)); }
shot() {
  adb exec-out screencap -p > "device/$1.png"
  python3 - "device/$1.png" "$1" <<'PY' && return 0 || { fails=$((fails + 1)); return 0; }
import sys
from PIL import Image, ImageStat
im = Image.open(sys.argv[1]).convert("RGB").resize((390, 180))
sd = sum(ImageStat.Stat(im).stddev) / 3; colors = len(im.getcolors(80000) or [])
good = sd > 6 and colors > 200
print(("PASS" if good else "FAIL") + f"  picture on screen: {sys.argv[2]} (contrast {sd:.1f}, {colors} colours)")
sys.exit(0 if good else 1)
PY
}
scene() { # name, seconds
  for i in $(seq 1 "$2"); do adb logcat -d -s godot | grep -q "scene ready: $1" && { ok "$1 ready after about ${i}s"; return; }; sleep 1; done; bad "$1 did not open within $2 s"; }
adb shell wm size 720x1560; adb shell wm density 280
adb shell settings put global window_animation_scale 0; adb shell settings put secure immersive_mode_confirmations confirmed
adb logcat -G 4M; adb logcat -c
adb install -r "$APK" || exit 1
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1 || exit 1
sleep 9; shot 1_startup
scene Lobby 150; sleep 4; shot 2_lobby
adb logcat -c
adb shell input tap 1375 650      # PLAY
scene VineArena 240; sleep 4; shot 3_arena
adb shell input swipe 196 540 196 440 5000   # move forward
shot 4_moved
adb shell input swipe 1370 545 1372 545 6000 # hold attack
shot 5_attacked
adb shell pidof $P > /dev/null && ok "app still running" || bad "app stopped"
adb logcat -d > device/logcat.txt
grep -E " godot " device/logcat.txt | cut -c1-200 | sort -u -k6 | head -40
grep -qE "SCRIPT ERROR|FATAL EXCEPTION|Fatal signal" device/logcat.txt && bad "errors in the log"
echo "DEVICE RESULT  $fails failed"; exit $((fails > 0))
