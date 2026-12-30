#!/bin/bash
# build.sh <project> [dev|3] : scripts of the project -> Blood -> one WebAssembly module, packed for the page. HYPERBLOOD_SCENES is the folder in which the project lies. Started by `hyperblood build`
cd "$(dirname "$0")" || exit 1; KIT=$PWD; DEMO=${1:?which project}; M=${2:-3}; OUT=$HYPERBLOOD_SCENES/$DEMO/.build; mkdir -p "$OUT/$M" || exit 1
KIND=rel; [ "$M" = dev ] && KIND=dev; export BLOOD_DB=${BLOOD_DB:-$("$KIT/../toolchain/store.sh" "$OUT/pkg" $KIND)}
node gather.mjs "$DEMO" || exit 1
node --stack-size=60000 compiler/main.mjs "$OUT/src" "$OUT/pkg" name=demo || exit 1
export BLOOD_CC=$KIT/tools/clang-21 BLOOD_WASM_LD=$KIT/tools/wasm-ld BLOOD_JOBS=${BLOOD_JOBS:-6}; [ "$M" != dev ] && export LTO=${LTO:-thin}
rm -f "$OUT/$M/demo.wasm"; compiler/build.sh "$OUT/pkg" "$OUT/$M/demo.wasm" "$M" || exit 1
[ -s "$OUT/$M/demo.wasm" ] || { echo "no module was made, see $OUT/$M/demo.wasm.log"; exit 1; }
node pack.mjs "$DEMO" "$M"
