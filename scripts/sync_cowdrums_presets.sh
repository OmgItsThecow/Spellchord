#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SPELLCHORD_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
COWDRUMS_PRESETS="${1:-$SPELLCHORD_ROOT/../CowDrums-Desktop/vst3/src/presets.json}"
DEST="$SPELLCHORD_ROOT/assets/presets.json"

if [[ ! -f "$COWDRUMS_PRESETS" ]]; then
  echo "Error: CowDrums presets.json not found at: $COWDRUMS_PRESETS" >&2
  echo "Usage: $0 [path/to/CowDrums-Desktop/vst3/src/presets.json]" >&2
  exit 1
fi

cp "$COWDRUMS_PRESETS" "$DEST"
echo "Synced CowDrums presets -> $DEST"
