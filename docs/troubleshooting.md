# Troubleshooting

## `Symmetric Unit Key decrypt failure` (010713d0)
The tenant's master key does not match the one that encrypted the UCS.
- Take the key from the unit that saved the UCS: `f5mku -K`.
- Transfer it as a file, never retype it (a stray space or missing `==` is a common cause):
  `f5mku -r "$(cat keyfile)"`, then confirm `f5mku -K` prints exactly the same string.
- If the UCS was saved with a passphrase, supply the same passphrase when loading.
- `ucs_restore.sh` does this check for you and stops on a mismatch.

## `Syntax Error ... bigip_base.conf ... "sflow" unexpected argument`
A hand edit left a brace unbalanced. Do not repair by hand: re-extract the original UCS and use
`ucs_strip_platform_config.py`, which removes whole blocks and verifies balance.

## `one or more configuration identifiers must be provided`
An empty `trunks { }` or `interfaces { }` block remained after editing. The strip script
removes these automatically.

## `Cannot create trunk ... maximum limit reached` / `LACP was disabled on trunk`
Trunks must not be in a UCS loaded on an rSeries tenant. Run `ucs_prep.sh`. LAGs are created in F5OS.

## `Could not import table DCC.... ASM configuration load aborted`
Failure in the ASM database import, after the network config already loaded. Check, in order:
```bash
df -h /var /shared ; df -i /var
bigstart status | grep -v running
tail -50 /var/log/asm
tar -tzf <file>.ucs > /dev/null && echo archive OK
```
If the tenant's ASM looks stuck, re-initialise it (the load rebuilds it from the UCS):
`tmsh modify sys provision asm level none`, then back to `nominal`, wait for services, retry.
If it persists with a fresh UCS, open an F5 support case with a qkview.

## State `INOPERATIVE`, `cfg-sync Disconnected`
Disconnected sync is expected until you rebuild trust with the new peer. INOPERATIVE means a core
service is not up yet: check `bigstart status | grep -v running`, that VLANs are assigned to the
tenant in F5OS, that the license is active, then give ASM a few minutes to finish loading.

## `botd DOWN`
`botd` needs ASM/Advanced WAF provisioned and a license that includes bot defense. A load with
`no-license` keeps the target's own license, so confirm it covers the same modules as the source.
Then check memory (`free -m`) and restart: `bigstart restart datasyncd asm botd`.

## Management IP changed after the load
Use `keep-current-management-ip` (the default in `ucs_restore.sh`). That option does not restore
management routes, so check `tmsh list sys management-route` and add the default route if missing.
If you lost access, use the tenant console from F5OS.

## Two units show the same master key
Normal for an In Sync HA pair. Use the same key on both target tenants, but load each unit's own
UCS on its matching tenant.
