#!/usr/bin/env bash
# screenshot tiap tab setelah semua proses dijalankan (mode demo)
cd "$(dirname "$0")/.."
OUT=docs/screenshot_kali
mkdir -p "$OUT"
for i in 0 1 2 3 4 5; do
  env -u WAYLAND_DISPLAY DISPLAY=:77 GDK_BACKEND=x11 ./src/ECGAnalyzer data/ecg_90bpm_30s.csv demo tab=$i >/tmp/app_t$i.log 2>&1 &
  PID=$!
  sleep 6
  DISPLAY=:77 scrot -o /tmp/shot_$i.png
  kill "$PID" 2>/dev/null
  wait "$PID" 2>/dev/null
  python3 - "$i" "$OUT" <<'PY'
import sys
from PIL import Image
i, out = sys.argv[1], sys.argv[2]
im = Image.open(f"/tmp/shot_{i}.png").convert("RGB")
im.crop((60, 40, 60+1500, 40+900)).save(f"{out}/tab{i}.png")
print("tab", i, "->", im.size)
PY
done
