# F5 BIGIP UCS Backup and Restore

Scripts for backing up a BIG-IP UCS and restoring it on another platform, with a focus on
**iSeries (or other older hardware) to rSeries (F5OS) tenant** migrations using
`platform-migrate`. They also collect a configuration baseline on the old and new device,
so you can prove the migration is accurate.

> Not an official F5 tool and not supported by F5. Test in a lab or on a standby unit
> first, and always follow F5's own documentation (K000152853, K82540512, K000132494).

## What is inside

| File | Run on | What it does |
|---|---|---|
| `scripts/ucs_backup.sh` | source device | Saves a UCS, exports the master key to a mode-600 file, writes a checksum |
| `scripts/ucs_strip_platform_config.py` | anywhere with Python 3 | Removes trunks and physical interface references from an extracted UCS |
| `scripts/ucs_prep.sh` | target tenant | Extracts a UCS, runs the strip script, repacks a clean copy (original untouched) |
| `scripts/ucs_restore.sh` | target tenant | Sets the master key, checks it matches, loads the UCS with `platform-migrate` |
| `scripts/f5_config_check.sh` | both devices | Collects a CLI baseline (VLANs, virtuals, pools, profiles, certs, WAF, ...) |
| `scripts/f5_config_compare.sh` | target tenant | Compares the old and new baselines and prints MATCH / DIFF per item |
| `docs/troubleshooting.md` | | Errors seen in real migrations and how to fix them |
| `tests/test_strip.py` | | Unit tests for the strip tool |

## Security: read this first

A UCS contains **private keys, certificates and passwords**, and the master key unlocks them.

- Never commit a `.ucs`, a master key file, a `qkview` or any real config to a repository.
  The included `.gitignore` blocks the common ones, but check before every push.
- Move UCS and key files between devices over a secure channel and delete the key file
  afterwards (`shred -u <file>`).
- Do not paste master keys into tickets, chats or screenshots. If one was exposed, rotate it
  once the migration is stable.
- Remove customer names, hostnames and IPs from anything you add to this repository.

## Requirements

- BIG-IP TMOS with `tmsh`, `f5mku` and `python3` (the strip script needs Python 3.6 or later).
- Same TMOS version on source and target tenant is the safest path. Upgrade in a separate change.
- On the target, F5OS already has the VLANs created with the **same names and tags** as the
  source, assigned to the tenant. The tenant is licensed and provisioned with the same modules
  (LTM, ASM and so on, bot defense included if you use it).

## Quick start

**1. On the source device**
```bash
bash scripts/ucs_backup.sh -n myunit-premig
```
Copy `/var/local/ucs/myunit-premig.ucs` and `/var/tmp/myunit-premig.masterkey` to the target tenant.
Also run the baseline:
```bash
bash scripts/f5_config_check.sh old
```

**2. On the target tenant**
```bash
bash scripts/ucs_prep.sh /var/local/ucs/myunit-premig.ucs        # only needed if the source has trunks/ports
bash scripts/ucs_restore.sh -u /var/local/ucs/myunit-premig-platform-clean.ucs -k /var/tmp/myunit-premig.masterkey -r
```
Keep the tenant **forced offline** and its data ports shut until cutover: the UCS carries the
source device's self IPs and virtual server IPs.

**3. Verify**
```bash
bash scripts/f5_config_check.sh new
scp -r root@<source>:/var/tmp/check_old /var/tmp/
bash scripts/f5_config_compare.sh /var/tmp/check_old /var/tmp/check_new
```
Review every `DIFF`. Expected differences are hardware interfaces, trunks, management routes,
timestamps and re-encrypted strings. Anything else (missing object, changed IP or port, different
certificate checksum, different WAF blocking mode) needs investigation.

## What the strip script changes

Inside the extracted UCS it edits only `config/bigip_base.conf`:

- removes every `net trunk ... { }` and `net interface ... { }` object,
- removes `interfaces { }` and `trunks { }` blocks inside every `net vlan` and `net stp` object,
- removes empty blocks left behind,
- checks that braces still balance (quote-aware) and refuses to write the file if they do not.

VLAN names, tags and all other objects are untouched. Use `--dry-run` to see counts without writing.

## Known harmless load warnings

On TMOS 17.1.3 you may see these after a successful `platform-migrate` load:

- `Traffic Matching Criteria's inline source address has been set to any4 from any6 ...`
  (source `::/0` changed to `0.0.0.0/0` for IPv4 virtual servers),
- `Compliance '...' is deprecated and removed from '/Common/protocol_inspection'`.

## Limitations

- The strip script handles the objects listed above. Other platform-specific settings (for
  example VLAN-group or tunnel settings that reference ports) may still need manual review.
- `validate` in `ucs_restore.sh -v` exists only on TMOS 21.1 and later.
- After migrating an HA pair you must rebuild device trust, the device group and ConfigSync
  between the new tenants.
- Tested on a 17.1.3 iSeries to rSeries tenant migration. Other versions may behave differently.

## Contributing

Issues and pull requests are welcome. Run the tests before sending a change:
```bash
cd tests && python3 -m unittest -v
```
Do not include real configs, keys or customer data in issues or pull requests.

## License

MIT, see `LICENSE`.
