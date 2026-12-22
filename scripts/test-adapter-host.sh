#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
command -v gnatmake >/dev/null || { echo 'GNAT host (gnatmake) nao encontrado.' >&2; exit 1; }
mkdir -p build/host
cd build/host
gnatmake -q -gnat2012 -gnatwa -gnatwe -gnata -gnato -I../../kernel ../../tests/adapter_host.adb -o adapter_host
./adapter_host
