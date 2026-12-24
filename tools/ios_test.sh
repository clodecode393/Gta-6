#!/bin/bash
# Builds the game for the iPhone and iPad simulators and lets it test itself; pictures and logs go to out/
B=io.github.clodecode393.sanmirado
ROOT=$PWD; mkdir -p out; cd build/ios
xcodebuild -project SanMirado.xcodeproj -scheme SanMirado -configuration Release -sdk iphonesimulator -arch arm64 -derivedDataPath ds CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="" build > $ROOT/out/xcode_sim.log 2>&1 || { tail -60 $ROOT/out/xcode_sim.log; exit 1; }
APP=$(find ds/Build/Products -name "*.app" -maxdepth 3 | head -1)
cd $ROOT
bad=0
for kind in iPhone iPad; do
  ID=$(xcrun simctl list devices available | grep "$kind" | head -1 | grep -oE "[0-9A-F-]{36}")
  [ -z "$ID" ] && { echo "no $kind simulator"; continue; }
  xcrun simctl boot $ID; xcrun simctl bootstatus $ID -b > /dev/null
  xcrun simctl install $ID "build/ios/$APP"
  for m in $1; do
    L=out/ios_${kind}_$m.log
    ( xcrun simctl launch --console-pty $ID $B -- --autotest=$m > $L 2>&1 ) &
    t=0
    while [ $t -lt 600 ]; do
      sleep 10; t=$((t+10))
      xcrun simctl io $ID screenshot out/ios_${kind}_${m}_$(printf %03d $t).png > /dev/null 2>&1
      grep -q "==== .* passed" $L && break
      [ $t -ge 40 ] && ! xcrun simctl spawn $ID launchctl list | grep -q $B && { echo "the game is not running any more"; break; }
    done
    grep -E "PASS|FAIL|====|LINE|SCRIPT ERROR|ERROR" $L | tail -60
    grep -q "==== [0-9]* passed, 0 failed ====" $L || { echo "Test $m on $kind failed"; bad=1; tail -30 $L; }
    xcrun simctl terminate $ID $B 2>/dev/null
  done
  xcrun simctl shutdown $ID
done
exit $bad
