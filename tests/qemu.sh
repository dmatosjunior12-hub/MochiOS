#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
QEMU=${QEMU:-qemu-system-riscv32}
NM=${NM:-${CROSS:-riscv64-linux-gnu-}nm}
command -v "$QEMU" >/dev/null
command -v "$NM" >/dev/null
mkdir -p build/test
for n in 1 2; do
  timeout 20 "$QEMU" -machine virt -m 16M -smp 1 -nographic -bios none \
    -kernel build/mochi.elf -d int -D "build/test/trace$n.txt" > "build/test/run$n.txt"
done
cmp build/test/run1.txt build/test/run2.txt
cat > build/test/expected.txt <<'EXPECTED'
[mochi] boot rv32; 3 dominios U-mode
[mochi] ipc cliente: call/reply ok
[mochi] task 1: fault isolado
[mochi] timer: task 2 preemptada
[mochi] worker: ipc e registradores ok
[mochi] task 2: terminou
[mochi] supervisor: fim ok
EXPECTED
cmp build/test/expected.txt build/test/run1.txt
"$NM" -n build/mochi.elf > build/test/nm.txt
python3 - <<'PY'
import re
syms = {}
for line in open('build/test/nm.txt'):
    fields = line.split()
    if len(fields) == 3:
        syms[fields[2]] = int(fields[0], 16)
assert syms['worker_hot_start'] < syms['worker_hot_end']
for n in (1,2):
    trace = open(f'build/test/trace{n}.txt').read().splitlines()
    timers = [x for x in trace if 'desc=m_timer' in x]
    assert len(timers) == 1, f'run {n}: timer count {len(timers)}'
    assert 'async:1' in timers[0], timers[0]
    epc = int(re.search(r'epc:0x([0-9a-fA-F]+)', timers[0])[1], 16)
    assert syms['worker_hot_start'] <= epc < syms['worker_hot_end'], (hex(epc), syms)
    faults = [x for x in trace if 'desc=fault_load' in x]
    assert len(faults) == 1 and 'tval:0x80000000' in faults[0], faults
    assert len(trace) == 13, trace
print('QEMU: duas execucoes; timer preemptou worker no loop, 1 fault e 11 ecalls')
PY
