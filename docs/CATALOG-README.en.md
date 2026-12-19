# Catalog editing and personal profiles

[日本語](CATALOG-README.md) | [Project overview](../README.en.md)

## Create a personal copy first

1. Launch the root `Run-EditCatalog.cmd` with normal user privileges, or select option `4` in `Run-Setup.cmd`.
2. Select the standard catalog. Enter selects item `1`; `0` returns.
3. Press Enter in the editor (action `4`) and enter a filename such as `sochan-desktop`.
4. The tool creates `config/profiles/sochan-desktop.json` and switches editing to that file.
5. Add, edit or remove entries, then use action `5` to save the personal catalog.

Creating a copy first keeps the standard catalog intact. Personal catalogs are independent documents, not overlays; later standard-catalog updates are not merged automatically.

## Editor actions

| Action | Behavior |
|---|---|
| 1 | Add an app; an empty name cancels addition |
| 2 | Edit an app by its number |
| 3 | Remove an app by its number; requires Y confirmation |
| 4 / Enter | Save as a personal profile; existing filenames are rejected |
| 5 | Overwrite the currently open catalog; requires Y confirmation |
| 0 | Return; confirm discarding any unsaved changes |

Editable fields are name, category, source, package ID, bulk-selection flag and notes.
Select an existing category number or enter `0` to type a new category. No code changes are needed.
Enter preserves existing values. Notes can be kept, replaced or cleared; replacement accepts one note per line until an empty line.
Japanese values are preserved without translation. New apps default to `IncludeInBulk=false`; bulk installation itself is not implemented yet.

## Saving and validation

- The standard catalog can also be explicitly opened and overwritten. Overwrite saves the original file as a `.bak` in a `backups/` directory beside the destination.
- Saving validates the nonempty application list, required fields, ID characters, supported sources and duplicates. Validation failures leave the editor open for correction.
- Overwriting a file changed externally is rejected. Reload it or save under another name.
- Saving updates `UpdatedDate` and retains other fields, including descriptions and provenance.
- Overwrite uses file replacement with a backup of the original. If the destination filesystem, such as a USB filesystem, does not support this operation, use Save as instead.

The editor does not verify package availability or publishers online. Review WinGet's product details before installation.
Structurally invalid JSON cannot be opened. Correct the reported entries or syntax in a text editor first.

## Install from a selected catalog

`Run-InstallApps.cmd` and the app phase of unified menu options `2` and `3` now start with catalog selection.
JSON files directly under `config/` and `config/profiles/` are listed, with the standard catalog first. Backups are excluded.

To validate a particular personal catalog without launching WinGet, run this from the project root in PowerShell with normal user privileges:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Install-Apps.ps1 -ValidateOnly -CatalogPath .\config\profiles\sochan-desktop.json
```

The editor needs no WinGet, administrator privileges or internet connection. Extracting installed applications from the PC is planned for the next stage.

## Sharing and USB use

Copy the root CMD launchers, `scripts/` and `config/` to USB while preserving their structure.
Personal catalogs can travel with the toolkit, but choose separately whether to publish them. `.gitignore` excludes personal JSON files and backups from new Git tracking.
When uploading through the browser, exclude these files manually.
