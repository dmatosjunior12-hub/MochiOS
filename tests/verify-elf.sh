#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
NM=${NM:-${CROSS:-riscv64-linux-gnu-}nm}
READELF=${READELF:-${CROSS:-riscv64-linux-gnu-}readelf}
"$NM" build/mochi.o | grep -q ' U mochi_core__step$'
"$NM" build/mochi.elf | grep -q ' T mochi_core__step$'
[ -z "$("$NM" -u build/mochi.elf)" ] || { echo 'ELF com simbolos indefinidos' >&2; exit 1; }
"$READELF" -lW build/mochi.elf > build/elf-program-headers.txt
python3 - <<'PY'
lines = open('build/elf-program-headers.txt').read().splitlines()
load = [l.split() for l in lines if l.strip().startswith('LOAD')]
assert len(load) == 9, load
byaddr = {int(x[2],16): x for x in load}
for address, flags in [(0x80010000,'RE'),(0x80011000,'RW'),(0x80012000,'RE'),
                       (0x80013000,'RW'),(0x80014000,'RE'),(0x80015000,'RW')]:
    line = byaddr[address]
    actual = ''.join(line[6:-1])
    assert actual == flags, (hex(address), line, actual)
print('ELF: core compartilhado, sem indefinidos, 3 pares de segmentos RX/RW')
PY
