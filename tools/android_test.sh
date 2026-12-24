#!/bin/bash
# Installs the game on the running Android emulator and lets it test itself; pictures and logs go to out/
P=io.github.clodecode393.sanmirado
mkdir -p out
adb install -r -g SanMirado-x86_64.apk || exit 1
adb shell wm size; adb shell getprop ro.product.model
bad=0
for m in $1; do
  adb logcat -c
  adb shell am force-stop $P
  adb shell am start -W -n $P/com.godot.game.GodotApp --esa command_line_params "--,--autotest=$m" || adb shell monkey -p $P -c android.intent.category.LAUNCHER 1
  t=0
  while [ $t -lt 600 ]; do
    sleep 10; t=$((t+10))
    adb exec-out screencap -p > out/${m}_$(printf %03d $t).png 2>/dev/null
    adb logcat -d -s godot:V > out/$m.log
    grep -q "==== .* passed" out/$m.log && break
    adb shell pidof $P > /dev/null || { echo "the game is not running any more"; adb logcat -d > out/${m}_all.log; break; }
  done
  adb shell dumpsys meminfo $P > out/${m}_mem.txt
  adb logcat -d > out/${m}_all.log
  grep -E "PASS|FAIL|====|LINE|SCRIPT ERROR" out/$m.log | tail -60
  grep -q "==== [0-9]* passed, 0 failed ====" out/$m.log || { echo "Test $m failed"; bad=1; }
done
exit $bad
