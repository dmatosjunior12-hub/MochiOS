#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
for target in 0x80014000 0x10000000; do
  mkdir -p "$TMP/$target"; cp -R arch kernel user Makefile "$TMP/$target/"
  python3 - "$TMP/$target/user/demo.S" "$target" <<'PY'
import sys
p,target=sys.argv[1:];s=open(p).read();old='li t0, 0x80000000\n    lw t1, 0(t0)';assert s.count(old)==1
open(p,'w').write(s.replace(old,'li t0, '+target+'\n    lw t1, 0(t0)'))
PY
  make -s -C "$TMP/$target" all CC="${CC:-riscv64-linux-gnu-gcc}"
  timeout 20 "${QEMU:-qemu-system-riscv32}" -machine virt -m 16M -smp 1 -nographic -bios none \
    -kernel "$TMP/$target/build/mochi.elf" -d int -D "$TMP/$target/trace.txt" > "$TMP/$target/out.txt"
  grep -F "tval:$target, desc=fault_load" "$TMP/$target/trace.txt" >/dev/null
  grep -Fx '[mochi] supervisor: fim ok' "$TMP/$target/out.txt" >/dev/null
  echo "QEMU: PMP negou leitura por task 1 de $target"
done
