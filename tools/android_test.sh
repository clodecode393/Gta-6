#!/bin/bash
# Installs the test build on the running Android emulator and lets the game test itself, one mode after the other; pictures and logs
# go to out/, small ones into this log. x_phone needs a second game: the one of the computer, started here beside the emulator.
P=io.github.clodecode393.sanmirado; bad=0
mkdir -p out
which convert > /dev/null || (sudo apt-get update -qq; sudo apt-get install -y -qq imagemagick) > /dev/null 2>&1
adb install -r -g SanMirado-x86_64.apk || exit 1
adb shell wm size; adb shell wm density; adb shell getprop ro.product.model
sleep 25      # (an emulator that has only just started is still busy with itself)
# the note of Android about the full screen lies over the game and takes the "back" button
adb shell settings put secure immersive_mode_confirmations confirmed
A=$(adb shell cmd package resolve-activity --brief -c android.intent.category.LAUNCHER $P | tail -1)

run() {
  local m=$1 seen=0 again="" t=$SECONDS n s
  echo "######## $m"
  adb shell am force-stop $P
  adb shell "run-as $P sh -c 'mkdir -p files && echo $m > files/autotest'"
  rm -f out/.heat out/.cool out/.home out/.turn out/.mem out/.off out/.on
  adb logcat -G 8M
  # the log of the test before has to be gone, or its last line would end this one at once
  for i in 1 2 3 4 5 6; do adb logcat -c; sleep 1; adb logcat -d -s godot:V | grep -q "==== .* passed" || break; done
  if [ $m = x_phone ]; then (~/godot-pc/godot --headless --path game -- --autotest=x_pc > out/pc.log 2>&1 &); sleep 20; fi
  adb shell am start -W -n "$A"
  while [ $((SECONDS-t)) -lt 2700 ]; do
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
    if grep -q "WANT back" out/$m.log && ! grep -q "android_back_button" out/$m.log && [ $((SECONDS%6)) -eq 0 ]; then adb shell input keyevent KEYCODE_BACK; fi
    if grep -q "WANT turn" out/$m.log && [ ! -e out/.turn ]; then touch out/.turn; adb shell settings put system accelerometer_rotation 0; adb shell settings put system user_rotation 0; fi
    if grep -q "WANT memory" out/$m.log && [ ! -e out/.mem ]; then touch out/.mem; adb shell am send-trim-memory $P RUNNING_CRITICAL; fi
    if grep -q "WANT heat" out/$m.log && [ ! -e out/.heat ]; then touch out/.heat; adb shell cmd thermalservice override-status 3; fi
    if grep -q "WANT cool" out/$m.log && [ ! -e out/.cool ]; then touch out/.cool; adb shell cmd thermalservice override-status 0; fi
    if grep -q "WANT netoff" out/$m.log && [ ! -e out/.off ]; then touch out/.off; echo "network off $(date +%T)"; adb shell cmd connectivity airplane-mode enable; adb shell "svc wifi disable; svc data disable"; echo "done $(date +%T)"; fi
    if grep -q "WANT neton" out/$m.log && [ ! -e out/.on ]; then touch out/.on; echo "network on $(date +%T)"; adb shell cmd connectivity airplane-mode disable; adb shell "svc wifi enable; svc data enable"; echo "done $(date +%T)"; fi
    grep -q "==== .* passed" out/$m.log && break
    if ! adb shell pidof $P > /dev/null; then
      # gone within the first seconds: once more, and it is said in the log
      if [ -z "$again" ] && [ $((SECONDS-t)) -lt 60 ]; then again=1; echo "the game closed at once, started a second time"; adb logcat -d | tail -400 > out/first.log; grep -E "godot|ActivityManager|ActivityTaskManager" out/first.log | tail -25 | cut -c1-220; adb shell am start -W -n "$A"; continue; fi
      echo "the game is not running any more"; break
    fi
  done
  [ -e out/.off ] && adb shell "cmd connectivity airplane-mode disable; svc wifi enable; svc data enable"
  adb shell dumpsys meminfo $P > out/mem_$m.txt; grep -E "TOTAL|Native Heap|GL mtrack|Graphics" out/mem_$m.txt | head -8
  adb logcat -d > out/all_$m.log
  grep -E "PASS|FAIL|====|LINE" out/$m.log | cut -c1-260 | tail -90
  # what the engine complained about, every kind once, with the lines after it (the message of the driver when a shader fails)
  echo "--- errors of $m"; sed 's/^[0-9-]* [0-9:.]* *[0-9]* *[0-9]* //' out/$m.log | grep -E "^E |^W " | awk '!a[$0]++' | cut -c1-420 | head -90
  grep -E "FATAL|F DEBUG|libc    : Fatal|lowmemorykiller: Kill" out/all_$m.log | head -20
  grep -q "==== [0-9]* passed, 0 failed ====" out/$m.log || { echo "Test $m failed"; bad=1; }
  # a test that broke off in the middle has not passed, whatever its last line says
  grep -q "SCRIPT ERROR" out/$m.log && { echo "Test $m: errors in scripts"; bad=1; }
  if [ $m = mob_dev ] && ! grep -q "PASS\] alive" out/$m.log; then echo "Test $m did not get to its end"; bad=1; fi
  if [ $m = x_phone ]; then
    for i in $(seq 200); do grep -q "==== .* passed" out/pc.log && break; sleep 1; done
    echo "--- the computer"; grep -E "PASS|FAIL|====|SCRIPT ERROR|PC " out/pc.log | cut -c1-240
    grep -q "==== [0-9]* passed, 0 failed ====" out/pc.log || { echo "Test x_pc failed"; bad=1; }
  fi
}
for m in $1; do run $m; done
exit $bad
