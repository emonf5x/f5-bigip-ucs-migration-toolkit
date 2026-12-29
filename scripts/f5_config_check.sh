#!/bin/bash
# Collect a configuration baseline. Run on BOTH the old and the new device.
#
# Usage: f5_config_check.sh <label> [output_dir]
#   label       e.g. old or new
#   output_dir  default /var/tmp/check_<label>
set -u
LABEL="${1:-}"
[ -n "$LABEL" ] || { echo "Usage: $0 <label> [output_dir]"; exit 1; }
OUT="${2:-/var/tmp/check_$LABEL}"
mkdir -p "$OUT"

run() { tmsh -q -c "cd /; $2" > "$OUT/$1.txt" 2>&1; }

run version     "show sys version"
run provision   "list sys provision one-line"
run partition   "list auth partition one-line"
run users       "list auth user one-line"
run vlan        "list net vlan all tag"
run self        "list net self recursive one-line"
run routes      "list net route recursive one-line"
run rtdomain    "list net route-domain recursive one-line"
run virtual     "list ltm virtual recursive one-line"
run vaddress    "list ltm virtual-address recursive one-line"
run pool        "list ltm pool recursive one-line"
run node        "list ltm node recursive one-line"
run monitor     "list ltm monitor recursive one-line"
run profile     "list ltm profile recursive one-line"
run persistence "list ltm persistence recursive one-line"
run snatpool    "list ltm snatpool recursive one-line"
run irule       "list ltm rule recursive"
run ltmpolicy   "list ltm policy recursive one-line"
run datagroup   "list ltm data-group internal recursive one-line"
run cert        "list sys file ssl-cert recursive checksum expiration-string one-line"
run key         "list sys file ssl-key recursive one-line"
run asmpolicy   "list asm policy recursive one-line"
run botprofile  "list security bot-defense profile recursive one-line"
run dosprofile  "list security dos profile recursive one-line"
run logprofile  "list security log profile recursive one-line"
run ntp         "list sys ntp"
run dns         "list sys dns"
run snmp        "list sys snmp"
run syslog      "list sys syslog"
run vs_status   "show ltm virtual recursive"
run pool_status "show ltm pool recursive members"

{
  for f in virtual pool node monitor profile cert key asmpolicy botprofile dosprofile logprofile; do
    echo "$f: $(wc -l < "$OUT/$f.txt")"
  done
  echo "irule: $(grep -c '^ltm rule ' "$OUT/irule.txt")"
} | tee "$OUT/counts.txt"

echo "Saved in $OUT"
