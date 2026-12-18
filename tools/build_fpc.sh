#!/usr/bin/env bash
# Build aplikasi ECG di Linux memakai FPC + LCL (gtk3) tanpa perlu root.
# Pakai: ./tools/build_fpc.sh            -> bikin src/ECGAnalyzer
set -euo pipefail
SDK="${PASCAL_SDK:-$HOME/pascal-sdk/root}"
P="$SDK/usr/lib/x86_64-linux-gnu/fpc/3.2.2"
LZ="$SDK/usr/lib/lazarus/4.8"
U="$P/units/x86_64-linux"

FU=""
for d in "$U"/*/; do FU="$FU -Fu$d"; done
FU="$FU -Fu$LZ/lcl/units/x86_64-linux -Fu$LZ/lcl/units/x86_64-linux/gtk3"
FU="$FU -Fu$LZ/components/lazutils/lib/x86_64-linux -Fu$LZ/packager/units/x86_64-linux"

cd "$(dirname "$0")/../src"
"$P/ppcx64" -n -dLCL -dLCLgtk3 $FU -Fl/usr/lib/x86_64-linux-gnu -oECGAnalyzer ecg.lpr
echo "OK -> src/ECGAnalyzer"
