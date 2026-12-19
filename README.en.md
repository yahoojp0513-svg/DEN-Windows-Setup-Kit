# PC Setup Toolkit

[日本語](README.md) | English

A PowerShell toolkit for interactive Windows 11 initial setup and application installation through WinGet.
Originally developed for PC setup in DEN-HOME LAB, it brings settings selection, pre-change backups and result reporting together in one menu.

**This project is under development and validation.** Syntax checks and mocked tests have been performed, but actual settings changes, application installation and restoration across a reboot still require VMware validation.
Backups are intended to undo settings changed by this tool. They are not system images and do not restore the entire Windows installation or file contents.

## Features

- **Unified menu:** choose Windows initial setup, application installation, or setup followed by application installation. Return to the menu after each task.
- **27 explained options:** accept the defaults together or choose True/False for each option. Enter selects the option's default.
- **Pre-change backups:** save registry values, network profiles, sharing rules, services and related state. Do not proceed if capture or read-back verification fails.
- **Settings restore:** use the change journal to restore affected settings and report unrestored or out-of-scope items.
- **Per-network confirmation:** review each physical NIC and its connection before selecting Private. Choose network discovery and file sharing independently.
- **Individual application installation:** select from a catalog using WinGet's `winget` or `msstore` source, then review package details before installing.
- **External JSON catalog:** add applications and categories by editing the catalog. Categories are discovered automatically.
- **Catalog editor:** add, edit and remove entries, save personal copies, validate before saving and back up files before overwriting.
- **Japanese and English UI:** tool prompts appear in both languages. Catalog names, categories and notes are displayed exactly as entered.

## Getting started

The target environment is Windows 11 with Windows PowerShell 5.1. Use 64-bit PowerShell on a 64-bit OS.
Application installation requires WinGet and an internet connection.

1. Copy the runtime files to the PC or a USB drive, preserving the project directory structure.
2. **Double-click `Run-Setup.cmd` with normal user privileges.**
3. Choose a task and review the explanations and selections before proceeding.

| Option | Action |
|---|---|
| 1 | Windows initial setup |
| 2 | Select and install applications from the catalog |
| 3 | Initial setup, then automatic app installation; restart first if known-folder paths changed |
| 4 | Edit catalogs and save personal profiles |
| 0 | Exit |

Initial setup requests UAC elevation when needed. You do not need to run the whole menu as administrator.
Option `3` normally proceeds to app installation without another confirmation and recommends restarting at the end. It stops early only if known-folder paths actually changed; restart Windows, then choose option `2` to resume.

### Individual launchers

| File | Purpose |
|---|---|
| `Run-Setup.cmd` | Unified menu |
| `Run-FirstSetup.cmd` | Initial setup only |
| `Run-InstallApps.cmd` | Application installation only |
| `Run-EditCatalog.cmd` | Catalog editing and personal profiles |
| `Run-RestoreFirstSetup.cmd` | Restore settings from a saved backup |
| `config/PC-Setup-Applications.catalog.json` | Authoritative application catalog |

## Directory layout

CMD launchers and the main README files stay in the project root.

| Directory | Contents |
|---|---|
| `scripts/` | PowerShell implementation and setup option definitions |
| `config/` | Standard application catalog |
| `config/profiles/` | Personal or task-specific catalogs selectable before installation |
| `docs/` | Japanese and English guides and GitHub description text |
| `archive/applications/` | Original standard import JSON and text list; not read by the current tool |
| `archive/registry/` | Retained REG files; never run automatically |
| `tests/` | Tests with settings operations and external processes mocked |

For USB use, copy the root CMD launchers together with `scripts/` and `config/`, preserving their structure.
Backups and execution logs remain in each PC's user profile as before.

## Selection and restore scope

True means “perform the described operation”; False means “leave unchanged.” False does not apply the opposite setting.
Defaults include enabling network discovery and sharing. Setting a NIC to Private requires an additional confirmation, where Enter leaves it unchanged. Enter also cancels the final apply confirmation.

The OneDrive-related operation restores known-folder paths; it does not stop synchronization, sign out or move files.
Settings restore does not undo application installation, restore file contents or reopen Explorer work sessions. Newly created folders containing data are kept.

## Application catalog

Edit `Applications` in `config/PC-Setup-Applications.catalog.json`. Entries contain a display name, category, source, package ID, bulk-selection flag and notes.
Instead of editing JSON directly, use `Run-EditCatalog.cmd` or unified menu option `4`. Personal catalogs are saved as independent JSON files under `config/profiles/` and can be selected before installation. Standard-catalog updates do not automatically merge into personal files.
The current catalog contains 57 candidates: 44 from winget and 13 from msstore. This does not mean every publisher, package's availability or installation behavior has been verified.

**Application installation currently uses individual catalog selection.** `IncludeInBulk` is retained for a future bulk-install mode; entries set to False are still selectable.
Direct installation by ID, catalog-based bulk installation, extraction of installed applications, and automatic generation of standard import JSON or TXT files are not implemented yet.
The management catalog is not a standard WinGet import file and cannot be passed directly to `winget import`.

## Documentation

| Topic | 日本語 | English |
|---|---|---|
| Unified menu | [使い方](docs/SETUP-README.md) | [Guide](docs/SETUP-README.en.md) |
| Initial setup, backup and restore | [使い方](docs/FIRSTSETUP-README.md) | [Guide](docs/FIRSTSETUP-README.en.md) |
| Application installation and catalog editing | [使い方](docs/APPLICATIONS-README.md) | [Guide](docs/APPLICATIONS-README.en.md) |
| Catalog editor and personal profiles | [使い方](docs/CATALOG-README.md) | [Guide](docs/CATALOG-README.en.md) |
| GitHub fields and publication steps | [手順](docs/GITHUB-PUBLISH.md) | [Guide](docs/GITHUB-PUBLISH.en.md) |

## Validation status

During development, syntax checks, description previews and catalog validation were performed using Windows PowerShell 5.1, and all 72 mocked tests passed with Pester 3.4.0.
This does not guarantee real Windows settings or installation behavior. Applying settings, rerunning setup, restoring in VMware, and validating every package remain future work.

To run tests, open Windows PowerShell in the project directory with normal user privileges. Pester 3.4.0 is required.

```powershell
Import-Module Pester -RequiredVersion 3.4.0
Invoke-Pester -Script .\tests
```

Windows settings calls are mocked. Test files are created in a temporary area.
