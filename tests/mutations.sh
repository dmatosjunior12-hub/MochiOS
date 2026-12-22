#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
ROOT=$(pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
mkcopy() { mkdir "$TMP/$1"; cp -R arch kernel user Makefile "$TMP/$1/"; }
mkcopy pmp
python3 - "$TMP/pmp/user/demo.S" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read(); old='li t0, 0x80000000\n    lw t1, 0(t0)'; new='li t0, 0x80012000\n    lw t1, 0(t0)'
assert s.count(old)==1;open(p,'w').write(s.replace(old,new))
PY
make -s -C "$TMP/pmp" all CC="${CC:-riscv64-elf-gcc}"
set +e
timeout 10 "${QEMU:-qemu-system-riscv32}" -machine virt -m 16M -smp 1 -nographic -bios none -kernel "$TMP/pmp/build/mochi.elf" > "$TMP/pmp/out.txt" 2>&1
status=$?
set -e
[ "$status" -ne 0 ] && [ "$status" -ne 124 ] || { echo 'mutacao de fault nao detectada' >&2; exit 1; }
grep -Fx '[mochi] falha no kernel ou supervisor' "$TMP/pmp/out.txt" >/dev/null
printf 'mutacao: acesso permitido no lugar da falta PMP -> supervisor detecta falha (qemu exit %s)\n' "$status"
mkcopy scrub
python3 - "$TMP/scrub/arch/riscv32/boot.S" <<'PY'
import sys
p=sys.argv[1];s=open(p).read();old='    sw zero, 0(t4)';assert s.count(old)==1
open(p,'w').write(s.replace(old,'    sw t2, 0(t4)'))
PY
make -s -C "$TMP/scrub" all CC="${CC:-riscv64-elf-gcc}"
set +e
timeout 10 "${QEMU:-qemu-system-riscv32}" -machine virt -m 16M -smp 1 -nographic -bios none -kernel "$TMP/scrub/build/mochi.elf" > "$TMP/scrub/out.txt" 2>&1
status=$?
set -e
[ "$status" -eq 1 ] || { cat "$TMP/scrub/out.txt"; echo "mutacao do scrub: esperado exit 1, obtido $status" >&2; exit 1; }
! grep -F 'supervisor: fim ok' "$TMP/scrub/out.txt" >/dev/null
printf 'mutacao: pagina de usuario nao zerada -> boot falha fechado (qemu exit %s)\n' "$status"
mkcopy timer
python3 - "$TMP/timer/arch/riscv32/qemu_bsp.adb" <<'PY'
import sys
p=sys.argv[1];s=open(p).read();old='Asm ("csrs mie, %0"';assert s.count(old)==1;open(p,'w').write(s.replace(old,'Asm ("csrc mie, %0"'))
PY
make -s -C "$TMP/timer" all CC="${CC:-riscv64-elf-gcc}"
set +e
timeout 3 "${QEMU:-qemu-system-riscv32}" -machine virt -m 16M -smp 1 -nographic -bios none -kernel "$TMP/timer/build/mochi.elf" > "$TMP/timer/out.txt" 2>&1
status=$?
set -e
[ "$status" -eq 124 ] || { echo "mutacao do timer: esperado timeout, recebido $status" >&2; exit 1; }
! grep -F 'supervisor: fim ok' "$TMP/timer/out.txt" >/dev/null
printf 'mutacao: timer mascarado -> timeout detectado sem falso sucesso\n'
