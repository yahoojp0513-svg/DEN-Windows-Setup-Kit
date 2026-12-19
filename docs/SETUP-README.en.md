# Unified menu

[日本語](SETUP-README.md) | [Project overview](../README.en.md)

Menu entries and confirmation messages display Japanese and English together.

Double-click `Run-Setup.cmd` with normal user privileges.

| Option | Action |
|---|---|
| 1 | Windows initial setup. Launches the same script as `Run-FirstSetup.cmd`. |
| 2 | Select applications from the catalog. Launches the same script as `Run-InstallApps.cmd`. |
| 3 | After successful initial setup, continue directly to app installation without another confirmation, unless known-folder paths changed. |
| 4 | Edit catalogs and save personal profiles. Launches the same script as `Run-EditCatalog.cmd`. |
| 0 | Exit. |

The menu returns after each task. If initial setup fails or is cancelled, the sequential workflow does not start application installation.
Option `3` normally proceeds automatically from initial setup to app installation and displays the restart recommendation after the app installer exits.
If a known-folder path actually changed, including a newly created path value, the sequence stops before app installation. Restart Windows, then choose option `2`.
Selecting the option alone does not stop the sequence if paths remain unchanged. Environment-variable expansion, letter case and trailing separators alone are not treated as path changes.
The menu does not restart Windows automatically or resume automatically after sign-in.

Initial setup requests administrator privileges itself; the menu does not elevate itself. There is no need to launch the whole menu using “Run as administrator.”
Exit code `0` indicates that the menu exited normally. Individual task results appear on screen and in their own logs.

For USB use, copy the runtime files and catalog while preserving the project directory structure.
The individual CMD launchers remain available. Use `Run-RestoreFirstSetup.cmd` for restoration.

- Initial setup, backup and restore: [FIRSTSETUP-README.en.md](FIRSTSETUP-README.en.md)
- Application installation: [APPLICATIONS-README.en.md](APPLICATIONS-README.en.md)
- Catalog editing and personal profiles: [CATALOG-README.en.md](CATALOG-README.en.md)
