#!/bin/bash
# Load a UCS on an rSeries tenant using platform-migrate (run on the TARGET tenant).
#
# Usage: ucs_restore.sh -u <file.ucs> -k <masterkey file> [-r] [-v] [-M] [-y]
#   -u  UCS file (use a platform-clean copy from ucs_prep.sh if the source had trunks)
#   -k  file holding the source master key (output of `f5mku -K` on the source)
#   -r  reset the tenant first (tmsh load sys config default)
#   -v  run a validate pass first (TMOS 21.1 or later only)
#   -M  do NOT keep the tenant's current management IP (default is to keep it)
#   -y  do not ask for confirmation
set -euo pipefail

UCS=""; KEYFILE=""; RESET=0; VALIDATE=0; KEEPMGMT=1; YES=0
while getopts "u:k:rvMyh" opt; do
  case $opt in
    u) UCS="$OPTARG" ;;
    k) KEYFILE="$OPTARG" ;;
    r) RESET=1 ;;
    v) VALIDATE=1 ;;
    M) KEEPMGMT=0 ;;
    y) YES=1 ;;
    *) sed -n '2,12p' "$0"; exit 1 ;;
  esac
done

die() { echo "ERROR: $*" >&2; exit 1; }
[ -f "$UCS" ]     || die "UCS file not found: $UCS"
[ -r "$KEYFILE" ] || die "master key file not readable: $KEYFILE"
tar -tzf "$UCS" > /dev/null 2>&1 || die "UCS archive is damaged: $UCS"

echo "Target : $(hostname)"
echo "UCS    : $UCS"
echo "Reset  : $([ $RESET = 1 ] && echo yes || echo no)"
echo "Keep current management IP: $([ $KEEPMGMT = 1 ] && echo yes || echo no)"
echo
echo "This REPLACES the configuration of this tenant. Keep data ports shut or the unit"
echo "forced offline: the UCS carries the source device's self IPs and virtual server IPs."
if [ $YES = 0 ]; then
  read -r -p "Continue? (yes/no) " ans
  [ "$ans" = "yes" ] || die "aborted"
fi

if [ $RESET = 1 ]; then
  tmsh load sys config default
fi

f5mku -r "$(cat "$KEYFILE")"
[ "$(f5mku -K)" = "$(cat "$KEYFILE")" ] || die "master key on this tenant does not match the key file"
echo "Master key matches."

OPTS="platform-migrate no-license"
[ $KEEPMGMT = 1 ] && OPTS="$OPTS keep-current-management-ip"

if [ $VALIDATE = 1 ]; then
  echo "Validating ..."
  tmsh load sys ucs "$UCS" $OPTS validate
fi

echo "Loading ..."
tmsh load sys ucs "$UCS" $OPTS
tmsh save sys config

cat <<'MSG'

Load finished. Now check:
  tmsh show sys mcp-state
  tmsh load sys config verify
  tmsh list net vlan
  tmsh list sys management-ip ; tmsh list sys management-route
  cat /var/local/ucs/platform_migrate_ignored_objects
  grep -E 'err|emerg|decrypt' /var/log/ltm | tail -20
Then run f5_config_check.sh here and f5_config_compare.sh against the source baseline.
Delete the key file when done:  shred -u <keyfile>
MSG
