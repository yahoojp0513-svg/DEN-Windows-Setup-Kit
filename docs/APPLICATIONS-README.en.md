# Install applications individually from the catalog

[日本語](APPLICATIONS-README.md) | [Project overview](../README.en.md)

Menus, confirmations and result messages display Japanese and English together.
Application names, categories and notes entered in the JSON catalog are displayed as written, without translation.
WinGet and installer output follows the language settings of those tools or the operating system.

Double-click `Run-InstallApps.cmd` with normal user privileges.
Choose a catalog, then a category and an application number. Review its name, publisher and notes in the WinGet output, then enter `y` to install.
At catalog selection, Enter chooses the standard catalog and `0` exits. See the [catalog editing guide](CATALOG-README.en.md) to create or edit personal catalogs.
Pressing Enter at the confirmation cancels installation. Enter `0` in the application list to return to categories, or `0` in the category list to exit.
After each installation, the list is shown again so you can select the next application.

This tool is independent of `Run-FirstSetup.cmd`, which changes Windows settings.
The installer requests elevation through UAC only when needed. License agreements are not automatically accepted.
`--no-upgrade` prevents upgrading an existing installation. Silent installation and automatic reboot are not requested.

## Files to copy to a USB drive

Copy these five files while preserving the relative paths below. For personal catalogs, also copy the desired JSON files under `config/profiles/`. Paths are constructed to support directory names containing spaces or Japanese characters.

- `Run-InstallApps.cmd`
- `scripts/Install-Apps.ps1`
- `scripts/AppInstaller.psm1`
- `scripts/CatalogManager.psm1`
- `config/PC-Setup-Applications.catalog.json`

Windows PowerShell 5.1, WinGet and an internet connection are required.
Results are recorded as JSON Lines in `%LOCALAPPDATA%\DEN-PC-Setup-Toolkit\Logs`.
Each selection has a start record and a result record. If execution is interrupted, only the start record may remain.
These logs do not contain the complete WinGet console output.
CMD exit codes are `0` for no failures or cancellations, `1` for a failure, and `2` for a cancellation. Failures take precedence.

## Add applications and categories

Add an entry to the `Applications` array in the management catalog using the existing structure:

```json
{
  "Name": "Display name",
  "Category": "New category",
  "Source": "winget",
  "Id": "Publisher.Package",
  "IncludeInBulk": false,
  "Notes": ["Add any relevant notes here"]
}
```

Categories are generated automatically from the catalog; no code changes are required to register a category.
Use consistent spelling for entries in the same category. Restart the tool after editing to load the changes.
`Source` must be `winget` or `msstore`. Enter the ID without spaces or quotation marks.
Entries with `IncludeInBulk=false` remain available in the individual-selection menu, with a notice before installation.
The original standard WinGet import JSON and text list are not read by this tool.

To validate the catalog without launching WinGet or installing anything, run the following in PowerShell from the project root (the directory containing Run-Setup.cmd) with normal user privileges:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Install-Apps.ps1 -ValidateOnly
```

Validation checks the catalog structure, empty IDs, invalid characters, unsupported sources, and duplicate source/ID pairs.
Whether a package ID exists is checked using `winget show` when it is selected. Installation does not proceed if package details cannot be retrieved.
Some packages or environments require manual interaction or a reboot. Review the final WinGet output as well.

WinGet writes directly to the shared console so progress bars and spinners can update in place.
Neither standalone launch nor the unified menu converts its output into lines of PowerShell text.
Rendering also depends on the terminal environment; visual verification on a real installation is still pending.

Specification references: [install](https://learn.microsoft.com/en-us/windows/package-manager/winget/install) and [show](https://learn.microsoft.com/en-us/windows/package-manager/winget/show).
