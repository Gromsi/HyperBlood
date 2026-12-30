#!/bin/bash
# store.sh <package folder> [kind: rel, dev, ios ...] : the folder in which Blood keeps what it has already built (BLOOD_DB), one for every package, version and kind. Use: export BLOOD_DB=${BLOOD_DB:-$(engine/toolchain/store.sh "$PWD/pkg" rel)}
# Blood 0.0.27 refuses the store of another package; 0.0.25 silently built the other package
H=$(cd "$(dirname "$0")" && pwd); P=$(cd "$1" 2>/dev/null && pwd || echo "$1"); V=${BLOOD_PIN:-$(cat "$H/VERSION")}; N=$(echo "$P" | awk -F/ '{print $(NF-1) "-" $NF}'); D="$HOME/Library/Caches/hyperblood/$V/$N-$(printf %s "$P" | md5 | cut -c1-6)-${2:-rel}"; mkdir -p "$D" && echo "$D"
