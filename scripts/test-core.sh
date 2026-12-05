#!/usr/bin/env sh
# Spustí testy (expect) ve všech modulech jádra v Roc.
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
for module in "$ROOT"/core/*.roc; do
  # main.roc je aplikace pro platformu, testy jsou v modulech
  [ "$(basename "$module")" = "main.roc" ] && continue
  echo "== $(basename "$module")"
  roc test "$module"
done
