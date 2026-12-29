#!/bin/bash
# Make a platform-clean copy of a UCS (no trunks / physical interfaces) for
# loading on an rSeries tenant. The original UCS is never modified.
#
# Usage: ucs_prep.sh <source.ucs> [output.ucs]
set -euo pipefail

SRC="${1:-}"
[ -f "$SRC" ] || { echo "Usage: $0 <source.ucs> [output.ucs]"; exit 1; }
OUT="${2:-${SRC%.ucs}-platform-clean.ucs}"
[ -e "$OUT" ] && { echo "ERROR: $OUT already exists"; exit 1; }

HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="$(mktemp -d /var/tmp/ucs_prep.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

echo "Extracting $SRC ..."
tar -xzpf "$SRC" -C "$WORK"

echo "Stripping platform-specific config ..."
python3 "$HERE/ucs_strip_platform_config.py" "$WORK"

echo "VLAN names and tags kept:"
grep -A12 '^net vlan' "$WORK/config/bigip_base.conf" | grep -E 'net vlan|^\s+tag' || true

echo "Repacking to $OUT ..."
( cd "$WORK" && tar -czpf "$OUT" $(ls -A) )
tar -tzf "$OUT" > /dev/null && echo "Archive OK: $OUT"
