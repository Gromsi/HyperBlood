#!/bin/bash
# build.sh <package folder> <out.wasm> [opt | dev] : one WebAssembly file, all of the game. dev: quick to build, slow to run
cd "$(dirname "$0")"; TC=${TC:-$PWD/../../toolchain/blood}; export BLOOD_DB=${BLOOD_DB:-$HOME/Library/Caches/hyperblood/db}; mkdir -p "$BLOOD_DB"; O=$(cd "$(dirname "$2")" && pwd)/$(basename "$2"); M=${3:-2}
if [ "$M" = dev ]; then A=(--dev); else A=(--release --opt "$M" --lto "${LTO:-full}" ${SYMBOLS:+--symbols}); fi
rm -f "$O"; cd "$1" && T=$(date +%s) && HYPERBLOOD_WASM_ALLOW_UNDEFINED=1 nice -n ${NICE:-5} "$TC" build game --target wasm32-unknown-unknown --emit cdylib "${A[@]}" -o "$O" > "$O.log" 2>&1; head -${SHOW:-30} "$O.log" | cut -c1-300; if grep -q "belongs to workspace" "$O.log"; then rm -f "$O"; echo "REFUSED: this BLOOD_DB belongs to another package, Blood would build that one and not yours. Give BLOOD_DB a folder of its own"; exit 1; fi; echo "$(stat -f %z "$O") bytes, $(($(date +%s) - T)) s"
