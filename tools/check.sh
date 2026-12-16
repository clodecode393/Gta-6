#!/bin/bash
# Re-scan class names and report script errors.
cd "$(dirname "$0")/../game"
timeout 120 godot --headless --path . --import > /tmp/import.log 2>&1
timeout 120 godot --headless --path . res://tests/check_all.tscn > /tmp/check.log 2>&1
grep -E "SCRIPT ERROR|Parse Error|Compile Error|BROKEN|broken=|at: .*\.gd" /tmp/check.log | grep -v "^$" | head -${1:-40}
