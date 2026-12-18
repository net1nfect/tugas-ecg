#!/usr/bin/env bash
# Build aplikasi ECG di Linux dengan FPC + LCL (gtk3).
# Pakai: ./tools/build_fpc.sh   -> menghasilkan src/ECGAnalyzer
set -euo pipefail
LZ="${LAZARUS_DIR:-/usr/lib/lazarus/4.8}"
cd "$(dirname "$0")/../src"
fpc -dLCL -dLCLgtk3 \
  -Fu"$LZ/lcl/units/x86_64-linux" \
  -Fu"$LZ/lcl/units/x86_64-linux/gtk3" \
  -Fu"$LZ/components/lazutils/lib/x86_64-linux" \
  -Fu"$LZ/packager/units/x86_64-linux" \
  -Fl/usr/lib/x86_64-linux-gnu \
  -oECGAnalyzer ecg.lpr
echo "OK -> src/ECGAnalyzer"
