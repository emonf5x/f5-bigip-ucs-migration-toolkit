#!/bin/bash
# Save a UCS and export the master key on a BIG-IP (run on the SOURCE device).
#
# Usage: ucs_backup.sh [-n name]
#   -n  base name for the files (default: <hostname>-<date>-<time>)
#
# Creates:
#   /var/local/ucs/<name>.ucs         the UCS (contains private keys)
#   /var/local/ucs/<name>.ucs.sha256  checksum
#   /var/tmp/<name>.masterkey         master key, mode 600
set -euo pipefail

NAME="$(hostname -s)-$(date +%Y%m%d-%H%M)"
while getopts "n:h" opt; do
  case $opt in
    n) NAME="$OPTARG" ;;
    *) sed -n '2,12p' "$0"; exit 1 ;;
  esac
done

UCS="/var/local/ucs/${NAME}.ucs"
KEYFILE="/var/tmp/${NAME}.masterkey"
umask 077

tmsh save sys config
tmsh save sys ucs "$UCS"
f5mku -K > "$KEYFILE"
chmod 600 "$KEYFILE"
sha256sum "$UCS" > "${UCS}.sha256"

echo
echo "UCS        : $UCS"
echo "Checksum   : ${UCS}.sha256"
echo "Master key : $KEYFILE   (not printed)"
echo
echo "Next: copy both files to the target over a secure channel, then delete the key file"
echo "from this device with:  shred -u $KEYFILE"
