# Migration checklist: iSeries to rSeries tenant

Before the window
- [ ] Source and target on the same (or closest supported) TMOS version
- [ ] F5OS: LAGs, VLANs (same names and tags) created and assigned to the tenant
- [ ] Tenant deployed, licensed, provisioned with the same modules
- [ ] Tenant management IP chosen (new IP, so old and new can be managed at the same time)
- [ ] `ucs_backup.sh` run on each source unit; UCS, checksum and key copied off the box
- [ ] WAF policies exported as XML as a fallback
- [ ] `f5_config_check.sh old` run on each source unit

Load (target forced offline, data ports shut)
- [ ] `ucs_prep.sh` if the source has trunks or port references
- [ ] `ucs_restore.sh -r` with the matching master key
- [ ] `tmsh show sys mcp-state` = running, `tmsh load sys config verify` passes
- [ ] No `decrypt` / `err` lines in `/var/log/ltm` and `/var/log/asm`
- [ ] Management IP and route correct
- [ ] `platform_migrate_ignored_objects` reviewed
- [ ] `f5_config_check.sh new` and `f5_config_compare.sh` reviewed, all DIFF explained
- [ ] Certificates: `tmsh run sys crypto check-cert`
- [ ] WAF: enforcement mode, staging, signature, bot and DoS profiles match; signatures updated

Cutover
- [ ] Source standby forced offline and ports shut; target ports up, still offline
- [ ] Source active forced offline; target released from offline
- [ ] Virtual server and pool status compared; applications tested; WAF events reach logs and SIEM
- [ ] Second unit migrated; device trust, device group and ConfigSync rebuilt

Rollback
- [ ] Force target offline, shut its ports, re-enable source ports and release source from offline
- [ ] Keep sources untouched until the new pair has been stable for the agreed period

Afterwards
- [ ] Delete key files (`shred -u`) on every device, rotate the master key if it was exposed
