#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
ROOT=$(pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
cp -R arch kernel user Makefile "$TMP/"
cp tests/negative_demo.S "$TMP/user/demo.S"
make -s -C "$TMP" all CC="${CC:-riscv64-linux-gnu-gcc}"
timeout 20 "${QEMU:-qemu-system-riscv32}" -machine virt -m 16M -smp 1 -nographic \
  -bios none -kernel "$TMP/build/mochi.elf" > "$TMP/out.txt"
grep -Fx '[mochi] supervisor: fim ok' "$TMP/out.txt" >/dev/null
! grep -F 'falha' "$TMP/out.txt" >/dev/null
cp "$TMP/out.txt" "$ROOT/build/test/negative.txt"
echo 'QEMU: chamadas negadas, alvo invalido, reply forjado e shutdown negado passaram'
