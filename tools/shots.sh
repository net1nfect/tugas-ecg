#!/usr/bin/env bash
# ambil screenshot tiap tab (headless Xvfb :77)
cd "$(dirname "$0")/.."
for i in 0 1 2 3 4 5; do
  pkill -f ECGAnalyzer >/dev/null 2>&1
  sleep 1
  ( env -u WAYLAND_DISPLAY DISPLAY=:77 GDK_BACKEND=x11 ./src/ECGAnalyzer data/ecg_90bpm_30s.csv tab=$i >/tmp/app_$i.log 2>&1 & )
  sleep 4
  DISPLAY=:77 scrot -o /tmp/tab$i.png
  echo "tab$i -> $(stat -c%s /tmp/tab$i.png) bytes"
done
pkill -f ECGAnalyzer >/dev/null 2>&1
