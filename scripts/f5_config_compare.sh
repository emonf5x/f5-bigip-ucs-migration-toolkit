#!/bin/bash
# Compare two baselines made by f5_config_check.sh.
#
# Usage: f5_config_compare.sh <old_dir> <new_dir>
# Prints MATCH or DIFF per item (order-insensitive). *_status files are compared
# separately, only after the new device carries live traffic.
set -u
OLD="${1:-}"; NEW="${2:-}"
[ -d "$OLD" ] && [ -d "$NEW" ] || { echo "Usage: $0 <old_dir> <new_dir>"; exit 1; }

echo "== object counts =="
diff "$OLD/counts.txt" "$NEW/counts.txt" && echo "counts identical"

echo
echo "== per-item comparison =="
for f in "$OLD"/*.txt; do
  n=$(basename "$f")
  case $n in *_status.txt|counts.txt) continue ;; esac
  if [ ! -f "$NEW/$n" ]; then echo "MISSING $n"; continue; fi
  if diff -q <(sort "$f") <(sort "$NEW/$n") > /dev/null; then
    echo "MATCH  $n"
  else
    echo "DIFF   $n    (diff $OLD/$n $NEW/$n)"
  fi
done

echo
echo "== live status (only meaningful once data ports are up) =="
for s in vs_status pool_status; do
  if diff -q <(grep -E 'Ltm::|Pool Member|Availability|State' "$OLD/$s.txt") \
             <(grep -E 'Ltm::|Pool Member|Availability|State' "$NEW/$s.txt") > /dev/null; then
    echo "MATCH  $s"
  else
    echo "DIFF   $s"
  fi
done
