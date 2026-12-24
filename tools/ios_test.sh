#!/bin/bash
# Builds the game for the iPhone and iPad simulators and lets it test itself; pictures and logs go to out/, small ones into this log
B=io.github.clodecode393.sanmirado; m=${1%% *}
ROOT=$PWD; mkdir -p out; cd build/ios
xcodebuild -project SanMirado.xcodeproj -scheme SanMirado -configuration Release -sdk iphonesimulator -arch $(uname -m) -derivedDataPath ds CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="" build > $ROOT/out/xcode_sim.log 2>&1 || { grep -E "error:|ld: " $ROOT/out/xcode_sim.log | head -20; tail -30 $ROOT/out/xcode_sim.log; exit 1; }
APP=$(find ds/Build/Products -name "*.app" -maxdepth 3 | head -1); cd $ROOT
bad=0
for kind in iPhone iPad; do
  ID=$(xcrun simctl list devices available | grep "$kind" | head -1 | grep -oE "[0-9A-F-]{36}")
  [ -z "$ID" ] && { echo "no $kind simulator"; continue; }
  xcrun simctl list devices available | grep $ID
  xcrun simctl boot $ID; xcrun simctl bootstatus $ID -b > /dev/null
  xcrun simctl install $ID "build/ios/$APP"
  L=out/ios_$kind.log; : > $L
  ( xcrun simctl launch --console-pty $ID $B -- --autotest=$m > $L 2>&1 ) &
  seen=0; t=$SECONDS; h=0
  while [ $((SECONDS-t)) -lt 900 ]; do
    sleep 1
    n=$(grep -c "SHOT " $L)
    while [ $seen -lt $n ]; do
      seen=$((seen+1)); s=$(grep "SHOT " $L | sed -n ${seen}p | sed 's/.*SHOT //' | tr -d '\r')
      xcrun simctl io $ID screenshot out/ios_${kind}_$s.png > /dev/null 2>&1
      sips -Z 900 -s format jpeg -s formatOptions 45 out/ios_${kind}_$s.png --out out/ios_${kind}_$s.jpg > /dev/null 2>&1 && echo "PIC ${kind}_$s $(base64 -i out/ios_${kind}_$s.jpg | tr -d '\n')"
    done
    if grep -q "WANT home" $L && [ $h -eq 0 ]; then h=1; xcrun simctl launch $ID com.apple.Preferences > /dev/null; sleep 6; xcrun simctl launch $ID $B > /dev/null; fi
    grep -q "==== .* passed" $L && break
    [ $((SECONDS-t)) -gt 60 ] && ! xcrun simctl spawn $ID launchctl list | grep -q $B && { echo "the game is not running any more"; break; }
  done
  grep -E "PASS|FAIL|====|LINE|SCRIPT ERROR|USER ERROR|at: " $L | cut -c1-260 | tail -80
  grep -q "==== [0-9]* passed, 0 failed ====" $L || { echo "Test $m on $kind failed"; bad=1; tail -40 $L | cut -c1-240; }
  xcrun simctl terminate $ID $B 2>/dev/null; xcrun simctl shutdown $ID
done
exit $bad
