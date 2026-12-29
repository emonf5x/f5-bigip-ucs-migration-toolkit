# F5 BIGIP UCS Backup and Restore

Scripts for backing up a BIG-IP UCS and restoring it on another platform, with a focus on
**iSeries (or other older hardware) to rSeries (F5OS) tenant** migrations using
`platform-migrate`.

> Not an official F5 tool and not supported by F5. Test in a lab
> first, and always follow F5's own documentation (K000152853, K82540512, K000132494).

## STEP-1# HOW To Take a Master Key Backup and Restore to New Device

- Take a master key from old F5 BIGIP by `f5mku -K` command.    
  - Output: oruIVCHfmVBnwGaSR/+MAA==
- Install the master key to new device by `f5mku -r <key_value>`
  - Example: f5mku -r oruIVCHfmVBnwGaSR/+MAA==

## STEP-2# HOW To take a UCS Backup

- Take a Backup with  **Include Private Keys** by cli `tmsh save sys ucs i5800_backup.ucs` or GUI as wish

***Without `Include Private Keys` option the TLS certificate will be missing.***

## STEP-3# HOW To import UCS Backup and Clean Before Load

1. Import the UCS file on BIGIP. **System › Archives › Import**
  - Imported file will be store `/var/local/ucs/` location by default
2. Create directory/Folder: `mkdir /var/tmp/ucs_edit && cd /var/tmp/ucs_edit` & unzip ucs file `tar -xzf /var/local/ucs/i5800_backup.ucs`
3. Download file `f5_backup_cleaning_script.py`  and upload to `/var/tmp/ucs_edit`
4. Run the script in BIGIP cli `python3 f5_backup_cleaning_script.py`
5. After successfull execution, remove the file by `rm f5_backup_cleaning_script.py`

***Validation (Optional): The two brace counts must be equal and the grep should print nothing.***
```bash
grep -nE '^net trunk|^\s+[0-9]+\.[0-9]+ \{|^\s+(trunks|interfaces) \{' config/bigip_base.conf
```


6. Repack the file `tar -czf /var/local/ucs/i5800_backup_edited.ucs *`

***Note: In full process don't change directory, the command will only work if you stay /var/tmp/ucs_edit***
***The management IP and management route will remain unchanged during this process. The new device will not use the management IP and management route of the old device***

## STEP-4# Restore Backup

- Run command to restore `tmsh load sys ucs /var/local/ucs/i5800_backup_edited.ucs platform-migrate no-license`



## Security: read this first

A UCS contains **private keys, certificates and passwords**, and the master key unlocks them. don't share UCS file to outside organization.

### [STEP-3# Explaination] - What the strip script changes 

Inside the extracted UCS it edits only `config/bigip_base.conf`:

- removes every `net trunk ... { }` and `net interface ... { }` object,
- removes `interfaces { }` and `trunks { }` blocks inside every `net vlan` and `net stp` object,
- removes empty blocks left behind,
- checks that braces still balance (quote-aware) and refuses to write the file if they do not.

## Limitations

- The strip script handles the objects listed above. Other platform-specific settings (for
  example VLAN-group or tunnel settings that reference ports) may still need manual review.
- `` exists only on TMOS 21.1 and later.
- After migrating an HA pair you must rebuild device trust, the device group and ConfigSync
  between the new tenants.
- Tested on a 17.1.3 iSeries to rSeries tenant migration. Other versions may behave differently.

## Contributing

Issues and pull requests are welcome. Run the tests before sending a change:
```bash
cd tests && python3 -m unittest -v
```
Do not include real configs, keys of your organization

## License

MIT, see `LICENSE`.
