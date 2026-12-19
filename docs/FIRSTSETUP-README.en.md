# Windows initial setup (v3.0)

[日本語](FIRSTSETUP-README.md) | [Project overview](../README.en.md)

Option names, confirmations and results display Japanese and English together. Each option's English description follows its Japanese description on the next line.
Status values stored in backups remain unchanged to preserve compatibility with existing backups.
Errors returned by Windows or external commands may be shown in their original language.

## Workflow

1. Double-click `Run-FirstSetup.cmd` with normal user privileges. UAC requests elevation when needed, and the CMD launcher waits for the elevated process to finish.
2. Review the backup scope and target user. Press Enter to create a backup.
3. Selection begins only after the backup has been saved and read back successfully. If this fails, Windows settings are not changed.
4. Enter `1` or press Enter to select all defaults, enter `2` to choose options individually with explanations, or enter `0` to exit.
5. Individual prompts accept `True/False`, `Y/N` or `1/0`. Pressing Enter selects that option's default.
6. To change a connected physical NIC to Private, review its adapter name, connection and current profile. At this additional prompt, Enter leaves the connection unchanged. Already-Private and domain-authenticated connections are skipped.
7. Review the complete selection, then enter `Y` at the final confirmation to apply it. Pressing Enter at the final confirmation cancels.
8. Review counts of successful, skipped and failed operations, along with failure details. Restart Windows as needed.

True means “perform the described operation”; False means “leave the current setting unchanged.”
For example, setting “Disable Fast Startup” to False does not enable Fast Startup.
Of the 27 options, hiding the Widgets button and installing Terminal default to False; the other 25 options default to True.
Discovery services are configured only if network discovery is also selected.
Defaults include enabling network discovery and sharing, so review the selection before applying it.
Private sharing rules apply to the whole Private profile, not just a selected NIC.

## Backup and restore

Backups are saved under `%USERPROFILE%\SetupBackup\FirstSetup-v3-<timestamp>-<identifier>\`.

- `state.clixml`: original values, types and existence flags; the journal written before changes; selections and results.
- `setup.log`: the setup console transcript.
- `restore-<timestamp>.log` and `.log.clixml`: the restore transcript and per-item results.

Launch `Run-RestoreFirstSetup.cmd` and enter the full path to the backup directory.
Restoration requires an explicit confirmation and matching PC, user and profile information.
Keep the backup directory intact; do not edit its contents.
The restore launcher does not accept REG backups from the older v2.5 script.

| Target | What is saved and restored |
|---|---|
| Registry | The 28 configured values this tool may change, including original values, types and existence. Originally absent values are removed. Newly created keys are removed only if empty. |
| Known folders | Folder-path values and whether the local folders existed. Newly created folders are removed only if empty and ordinary directories. |
| Networks | Connected physical NIC identifiers, connection names and Public/Private categories. A connection is restored only when the original NIC and connection name can be identified. |
| Firewall | Enabled states of local Private-only rules in the discovery and sharing groups. Public, Domain and shared-profile rules are not changed. |
| Services | Startup types, delayed-start values and running states of discovery services, plus running states of their dependencies. Unrelated services are not forcibly stopped to complete restoration. |

This backup is intended to **undo settings changed by this tool**. It is not a system image that restores the entire Windows installation.
File contents, OneDrive cloud state, and Explorer windows or work in progress are not saved.
Windows Terminal installation is an external action performed through the application installer; automatic restoration does not uninstall it.
If Terminal installation is enabled, this limitation is confirmed again before proceeding.

Items that cannot be restored, such as a disconnected NIC, a folder containing data or a service that cannot be stopped, are reported as “Not restored.”
If one item fails, restoration of other items is still attempted. Review the results and restart Windows afterward.
Later manual changes to the same settings are also overwritten by the backed-up values.
If setup is interrupted, the journal saved before each change can be used to attempt restoration.

## Requirements and implementation changes

- Targets Windows 11 and Windows PowerShell 5.1. On a 64-bit OS, launch 64-bit PowerShell.
- If elevation changes the user, user settings, known folders, Terminal installation and Explorer restart are skipped.
- If information required for the backup cannot be read, setup stops.
- Delivery Optimization uses the existing Config registry method to keep the change scope explicit. `Set-DODownloadMode` is not called. UI and runtime behavior depend on the Windows build and applicable policies.
- Recent-file and frequent-folder values are written directly under `Explorer`, correcting the earlier `Explorer\Advanced` location.
- Instead of changing existing firewall rules to the Private profile, only local rules already dedicated to Private are enabled.
- CMD exit codes: `0` = no failures; `1` = failure, interruption or unrestored items; `2` = UAC or overall confirmation cancelled; `3` = restore includes actions outside automatic restore scope. Cancelling an individual application installation is recorded as skipped in setup results.
- In unified menu option `3`, known-folder paths are compared before and after setup. Changed paths return exit code `4` (setup completed; restart before installing apps). Optional Terminal installation is also deferred in this case; select it in the app installer after restarting. When known-folder paths are unchanged, the restart recommendation appears after app installation ends. Standalone setup retains its restart recommendation.

Keep `Run-FirstSetup.cmd` and `Run-RestoreFirstSetup.cmd` in the project root, with `PC-FirstSetup.ps1`, `FirstSetup.psm1` and `FirstSetup.Options.ps1` in its `scripts/` subdirectory.
The optional Terminal installation also requires `scripts/AppInstaller.psm1`. Preserve this directory structure when copying to USB.

## Preview descriptions without making changes

Run this command in PowerShell from the project directory with normal user privileges. It does not request UAC, create a backup or change settings.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\PC-FirstSetup.ps1 -Preview
```

## Validation

### When writes to TaskbarDa are denied

`TaskbarDa` controls Widgets button visibility. Windows build behavior, protection or policy can prevent direct writes even when elevated.
The tool keeps this item marked as failed and continues with other settings. It does not change registry ownership, permissions or protection services to bypass the refusal.
To hide the button, turn off **Settings > Personalization > Taskbar > Widgets** manually.
If other items fail, do not assume the same cause. Check their target names and errors in the backup directory's `setup.log`, together with the OS build.
Failure details are displayed vertically per item rather than in a narrow table column beside long registry paths.

References: [Microsoft taskbar instructions](https://support.microsoft.com/en-us/windows/experience/personalization/customize-the-taskbar-in-windows) and [Microsoft Q&A about protected TaskbarDa writes](https://learn.microsoft.com/en-ca/answers/questions/5638954/protected-registry-keys).

### Tests

Tests mock Windows settings operations. Only test backup files and directories are created in Pester's temporary area.
The repository tests currently target Windows PowerShell 5.1 with Pester 3.4.0.

```powershell
Import-Module Pester -RequiredVersion 3.4.0
Invoke-Pester -Script .\tests\FirstSetup.Tests.ps1
```

Actual UAC interaction, Windows settings behavior and restoration across a reboot still require validation in a Windows 11 VMware VM.
For the first VM run, take a snapshot, then test all-False selections, a small number of display settings, networks and services, and restoration in that order.
Restore tests should include originally absent registry values, delayed automatic startup, disconnected NICs, and files added to newly created folders.
