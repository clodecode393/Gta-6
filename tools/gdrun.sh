#!/bin/bash
# Run a Godot test script headlessly with a timeout; print script errors clearly.
# usage: tools/gdrun.sh <res://script.gd> [timeout_sec] [extra args...]
cd "$(dirname "$0")/../game"
S=$1; T=${2:-120}; shift; shift
timeout $T godot --headless --path . -s "$S" "$@" > /tmp/gdrun.log 2>&1
code=$?
grep -E "SCRIPT ERROR|Parse Error|Compile Error|ERROR:|at: " /tmp/gdrun.log | grep -v "audio" | head -30
grep -vE "^(Godot Engine|$)|SCRIPT ERROR|at: |ERROR:|WARNING:" /tmp/gdrun.log | tail -40
echo "[exit $code]"
