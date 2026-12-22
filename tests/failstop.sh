#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
ROOT=$(pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
for probe in early late hook-data hook-assert canary bad-task bad-reg uart postcondition; do
  mkdir -p "$TMP/$probe"; cp -R arch kernel user Makefile "$TMP/$probe/"
  python3 - "$TMP/$probe" "$probe" <<'PY'
import pathlib, sys
root=pathlib.Path(sys.argv[1]); probe=sys.argv[2]
boot=root/'arch/riscv32/boot.S'; b=boot.read_text()
if probe=='early':
    b=b.replace('    csrw mtvec, t0\n','    csrw mtvec, t0\n    ebreak\n',1)
elif probe=='late':
    b=b.replace('    csrw mscratch, t1\n','    csrw mscratch, t1\n    ebreak\n',1)
elif probe in ('hook-data','hook-assert'):
    sym={'hook-data':'__gnat_rcheck_CE_Invalid_Data','hook-assert':'system__assertions__raise_assert_failure'}[probe]
    b=b.replace('    call mochi_init\n','    call mochi_init\n    call '+sym+'\n',1)
elif probe=='canary':
    b=b.replace('    call mochi_init\n','    call mochi_init\n    la t0, __kernel_canary\n    sw zero, 0(t0)\n',1)
elif probe in ('bad-task','bad-reg'):
    a='    li a0, 3\n    li a1, 10\n' if probe=='bad-task' else '    li a0, 0\n    li a1, 32\n'
    b=b.replace('    call mochi_init\n','    call mochi_init\n'+a+'    call arch_arg\n',1)
elif probe=='uart':
    # LSR mapeado no THR: pronto nunca observado -> timeout -> falha fechada.
    p=root/'arch/riscv32/qemu_bsp.adb';s=p.read_text();assert s.count('16#1000_0005#')==1;p.write_text(s.replace('16#1000_0005#','16#1000_0000#'))
elif probe=='postcondition':
    p=root/'kernel/mochi_core.adb';s=p.read_text();assert s.count('D.Next := T;')==1;p.write_text(s.replace('D.Next := T;','D.Next := 2;'))
    p=root/'arch/riscv32/gnat_fail.S';s=p.read_text();needle='system__assertions__raise_assert_failure:\n';assert s.count(needle)==1;p.write_text(s.replace(needle,needle+'    li t0, 0x10000000\n    li t1, 64\n    sb t1, 0(t0)\n'))
boot.write_text(b)
PY
  make -s -C "$TMP/$probe" all CC="${CC:-riscv64-elf-gcc}"
  set +e
  timeout 10 "${QEMU:-qemu-system-riscv32}" -machine virt -m 16M -smp 1 -nographic -bios none \
      -kernel "$TMP/$probe/build/mochi.elf" -d int -D "$TMP/$probe/trace" > "$TMP/$probe/out" 2>&1
  status=$?
  set -e
  [ "$status" -eq 1 ] || { cat "$TMP/$probe/out"; echo "$probe: esperado exit 1, obtido $status" >&2; exit 1; }
  case "$probe" in
    early|late) grep -q 'desc=breakpoint' "$TMP/$probe/trace" ;;
    postcondition) grep -q '@' "$TMP/$probe/out" ;;
  esac
  echo "QEMU: fail-stop $probe passou"
done
