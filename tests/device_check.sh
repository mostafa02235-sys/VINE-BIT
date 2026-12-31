#!/usr/bin/env bash
# Installs the APK on a running emulator, starts it from the launcher, enters the arena and shoots.
set -u
mkdir -p device
P=com.vinebit.game
shot() { adb exec-out screencap -p > "device/$1.png"; }
alive() { adb shell pidof $P > /dev/null || { echo "FAIL  app is not running after: $1"; adb logcat -d > device/logcat.txt; tail -60 device/logcat.txt; exit 1; }; echo "PASS  running after: $1"; }
adb shell wm size 720x1560; adb shell wm density 280
adb logcat -G 4M; adb logcat -c
adb install -r emulator-test.apk || exit 1
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1 || exit 1
sleep 12; alive "launch"; shot 1_startup
for i in $(seq 1 24); do adb logcat -d -s godot | grep -q "Vulkan\|OpenGL" && break; sleep 5; done
sleep 50; alive "lobby"; shot 2_lobby
adb shell input tap 1375 650      # PLAY
sleep 75; alive "entering the arena"; shot 3_arena
adb shell input swipe 196 540 196 440 4000   # move forward
shot 4_moved
adb shell input swipe 1370 545 1372 545 5000 # hold attack
shot 5_attacked
alive "moving and attacking"
adb logcat -d > device/logcat.txt
grep -E " godot " device/logcat.txt | cut -c1-220 | head -60
if grep -E "SCRIPT ERROR|FATAL EXCEPTION|Fatal signal" device/logcat.txt; then echo "FAIL  errors in the log"; exit 1; fi
echo "PASS  no crashes or script errors"
