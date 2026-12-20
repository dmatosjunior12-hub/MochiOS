#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
command -v gnatprove >/dev/null || { echo 'GNATprove nao encontrado; nenhuma prova foi executada.' >&2; exit 1; }
mkdir -p build/proof
gnatprove --version
gnatprove -P proof/mochi_core.gpr -u mochi_core.adb --mode=flow
gnatprove -P proof/mochi_core.gpr -u mochi_core.adb --mode=prove --level=2
