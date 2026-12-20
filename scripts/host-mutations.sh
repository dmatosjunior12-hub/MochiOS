#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
for name in acl reply; do
  mkdir -p "$TMP/$name"; cp -R kernel tests scripts "$TMP/$name/"
  python3 - "$TMP/$name/kernel/mochi_core.adb" "$name" <<'PY'
import sys
p,name=sys.argv[1:];s=open(p).read()
old,new = (('0 => 0, 1 => 1, 2 => 1','0 => 0, 1 => 5, 2 => 1') if name == 'acl' else
           ('S.Tasks (Target).Peer /= S.Current','S.Tasks (Target).Peer = S.Current'))
assert s.count(old)==1
open(p,'w').write(s.replace(old,new))
PY
  if ( cd "$TMP/$name" && ./scripts/test-core-host.sh ) >"$TMP/$name/out" 2>&1; then
    echo "mutacao $name nao detectada" >&2; exit 1
  fi
  grep -q 'raised PROGRAM_ERROR' "$TMP/$name/out" || { cat "$TMP/$name/out"; exit 1; }
  echo "host: mutacao $name detectada por assercao"
done
