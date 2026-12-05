#!/usr/bin/env sh
# Sestaví jádro v Roc do WebAssembly (výstup: web/public/core.wasm).
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOST_DIR="$ROOT/platform/targets/wasm32"
OUT_DIR="$ROOT/web/public"

# Prázdný relokovatelný WASM objekt jako "hostitel" – vše ostatní dělá JS.
mkdir -p "$HOST_DIR" "$OUT_DIR"
printf '\0asm\1\0\0\0\0\011\007linking\002' > "$HOST_DIR/host.wasm"

roc build --opt=size --target=wasm32 --output="$OUT_DIR/core.wasm" "$ROOT/core/main.roc"
