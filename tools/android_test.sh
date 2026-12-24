#!/bin/bash
# Installs the game on the running Android emulator and lets it test itself; pictures and logs go to out/, small ones into this log
P=io.github.clodecode393.sanmirado; m=$1
mkdir -p out
which convert > /dev/null || (sudo apt-get update -qq; sudo apt-get install -y -qq imagemagick) > /dev/null 2>&1
adb install -r -g SanMirado-x86_64.apk || exit 1
adb shell wm size; adb shell wm density; adb shell getprop ro.product.model
sleep 25      # (an emulator that has only just started is still busy with itself)
# the note of Android about the full screen lies over the game and takes the "back" button
adb shell settings put secure immersive_mode_confirmations confirmed
adb logcat -c
A=$(adb shell cmd package resolve-activity --brief -c android.intent.category.LAUNCHER $P | tail -1)
echo "activity $A"; adb shell am start -W -n "$A"
seen=0; t=$SECONDS
while [ $((SECONDS-t)) -lt 1500 ]; do
  sleep 1
  adb logcat -d -s godot:V > out/$m.log
  n=$(grep -c "SHOT " out/$m.log)
  while [ $seen -lt $n ]; do
    seen=$((seen+1)); s=$(grep "SHOT " out/$m.log | sed -n ${seen}p | sed 's/.*SHOT //' | tr -d '\r')
    adb exec-out screencap -p > out/$s.png
    convert out/$s.png -resize 900x900 -quality 45 out/$s.jpg && echo "PIC $s $(base64 -w0 out/$s.jpg)"
  done
  # what a telephone does to a game: home, back again; the test waits for it
  if grep -q "WANT home" out/$m.log && [ ! -e out/.home ]; then touch out/.home; adb shell input keyevent KEYCODE_HOME; sleep 6; adb shell am start -n "$A" > /dev/null; fi
  # (the first press may only close the note of Android about the full screen)
  if grep -q "WANT back" out/$m.log && ! grep -q "android_back_button" out/$m.log && [ $((SECONDS%6)) -eq 0 ]; then adb shell input keyevent KEYCODE_BACK; fi
  if grep -q "WANT turn" out/$m.log && [ ! -e out/.turn ]; then touch out/.turn; adb shell settings put system accelerometer_rotation 0; adb shell settings put system user_rotation 0; fi
  if grep -q "WANT memory" out/$m.log && [ ! -e out/.mem ]; then touch out/.mem; adb shell am send-trim-memory $P RUNNING_CRITICAL; fi
  grep -q "==== .* passed" out/$m.log && break
  if ! adb shell pidof $P > /dev/null; then
    # gone within the first seconds: once more, and it is said in the log
    if [ -z "$again" ] && [ $((SECONDS-t)) -lt 60 ]; then again=1; echo "the game closed at once, started a second time"; adb logcat -d | tail -400 > out/first.log; grep -E "godot|ActivityManager|ActivityTaskManager" out/first.log | tail -25 | cut -c1-220; adb shell am start -W -n "$A"; continue; fi
    echo "the game is not running any more"; break
  fi
done
adb shell dumpsys meminfo $P > out/mem.txt; grep -E "TOTAL|Native Heap|GL mtrack|Graphics" out/mem.txt | head -8
adb logcat -d > out/all.log
grep -E "PASS|FAIL|====|LINE" out/$m.log | cut -c1-260 | tail -90
# what the engine complained about, every kind once, with the lines after it (the message of the driver when a shader fails)
echo "--- errors"; sed 's/^[0-9-]* [0-9:.]* *[0-9]* *[0-9]* //' out/$m.log | grep -E "^E |^W " | awk '!a[$0]++' | cut -c1-420 | head -90
grep -E "FATAL|F DEBUG|libc    : Fatal|lowmemorykiller" out/all.log | head -20
grep -q "==== [0-9]* passed, 0 failed ====" out/$m.log || { echo "Test $m failed"; tail -40 out/$m.log | cut -c1-240; exit 1; }
