#!/bin/bash
# Exports the Windows build and packages it as Release/SanMirado_Windows_x64.zip
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/game"
rm -rf "$ROOT/build"
mkdir -p "$ROOT/build/Game"
python3 "$ROOT/tools/manifest.py" --base "$ROOT/game"
godot --headless --path . --import > /dev/null 2>&1 || true
godot --headless --path . --export-release "Windows Desktop" ../build/Game/SanMirado.exe > "$ROOT/build/export.log" 2>&1
G="$ROOT/build/Game"
cp "$ROOT/dist/README.txt" "$G/"
mkdir -p "$G/saves" "$G/config" "$G/assets/music" "$G/data"
cp "$ROOT/game/data/"*.json "$G/data/"
cp "$ROOT/game/assets/fonts/"OFL-*.txt "$G/data/"
printf 'Положите сюда свои MP3/OGG/WAV — они будут играть на радиостанции «Своё радио».\r\n' > "$G/assets/music/README.txt"
printf 'Здесь хранятся сохранения игры (save_0.json — автосохранение).\r\n' > "$G/saves/README.txt"
printf 'Тексты диалогов и реплик (для справки и модов). Игровые данные упакованы в SanMirado.pck.\r\n' > "$G/data/README.txt"
# pre-generated terrain cache -> faster first start
CACHE="$HOME/.local/share/godot/app_userdata/SanMirado/config/terrain_cache.bin"
[ -f "$CACHE" ] || CACHE="$HOME/.local/share/SanMirado/config/terrain_cache.bin"
[ -f "$CACHE" ] && cp "$CACHE" "$G/config/terrain_cache.bin" && cp "${CACHE%.bin}_isles.bin" "$G/config/" 2>/dev/null || true
python3 "$ROOT/tools/manifest.py" "$G" && rm "$G/files.lst"
mkdir -p "$ROOT/Release"
rm -f "$ROOT/Release/SanMirado_Windows_x64.zip"
cd "$ROOT/build" && zip -q -9 -r "$ROOT/Release/SanMirado_Windows_x64.zip" Game
ls -la "$G" "$ROOT/Release"
