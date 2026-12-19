# Where to enter information on GitHub

[日本語](GITHUB-PUBLISH.md) | [Project overview](../README.en.md) | [Copy-ready descriptions](GITHUB-DESCRIPTION.md)

These are instructions only. No repository has been created, uploaded or published automatically.

## 1. Create a repository

Sign in to GitHub, then choose the top-right **+ → New repository**, or open the [creation form](https://github.com/new). Skip this section if a repository already exists.

| Field | Suggested input |
|---|---|
| Owner | Your account or an organization you manage |
| Repository name | `PC-Setup-Toolkit`, for example; this name has no DEN prefix |
| Description | Paste the short bilingual description below |
| Choose visibility | Public for public access; Private if you want to review the layout before publishing |
| Add README | Off for this workflow; upload the existing README.md |
| Add .gitignore | Do not select a template; upload the supplied .gitignore |
| Add license | Leave unselected if undecided; this project currently has no LICENSE file |

Description:

```text
Windows 11初期設定・WinGetアプリ導入・個人用台帳編集 / PowerShell toolkit for Windows 11 setup, WinGet apps and personal catalogs, with JA/EN prompts and settings backup/restore.
```

Review the fields and select **Create repository**. See [GitHub's repository creation instructions](https://docs.github.com/en/repositories/creating-and-managing-repositories/creating-a-new-repository).

## 2. Upload the files

For a browser upload, use **uploading an existing file** in an empty repository, or **Code → Add file → Upload files** in an existing repository.

Place the following contents directly at the repository root, rather than inside an extra project directory:

```text
.gitignore
README.md
README.en.md
Run-Setup.cmd
Run-FirstSetup.cmd
Run-InstallApps.cmd
Run-RestoreFirstSetup.cmd
Run-EditCatalog.cmd
scripts/
docs/
tests/
archive/
config/
  PC-Setup-Applications.catalog.json
```

Drag folders to preserve their hierarchy. If uploading all of `config/`, first omit personal JSON files in `profiles/` and all `backups/` directories from a separate publication copy. Keep your working originals.
`.gitignore` excludes files from new Git tracking; it does not block manual browser uploads or unpublish files already tracked.

| Upload field | Example |
|---|---|
| Commit message | `Add PC setup toolkit and catalog editor` |
| Extended description, optional | `初期設定・アプリ導入・個人用台帳編集と日英ガイドを追加。 / Add setup, app installation, personal catalog editing and bilingual guides.` |

Review the destination branch and files before confirming. For an existing repository, you can propose updates on a new branch and review them through a pull request. Depending on the route, the button may say **Commit changes** or **Propose changes**. See [GitHub's file upload instructions](https://docs.github.com/en/repositories/working-with-files/managing-files/adding-a-file-to-a-repository).

Do not include the private meeting transcript, personal catalogs, editor backups or execution logs in this publication set. `archive/` contains retained reference files not used by the current runtime.

## 3. Fill in About

On the repository's **Code** page, use the gear beside **About** in the right-hand sidebar.

| Field | Input |
|---|---|
| Description | The bilingual line above, or the Japanese/English version in [the description file](GITHUB-DESCRIPTION.md) |
| Website | Leave blank if there is no dedicated website |
| Topics | Add the suggestions below individually |

```text
windows-11
powershell
winget
windows-setup
application-management
```

Select **Save changes**. See [GitHub's topic instructions](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/classifying-your-repository-with-topics).

## 4. Keep the long description in README

The root `README.md` provides the Japanese overview, usage and validation status. Its **English** link opens `README.en.md`. Do not paste the entire introduction into the short Description field.

Detailed guides live in `docs/`; catalog editing is covered by `CATALOG-README.md` and `.en.md`. They are linked from the main README. See [GitHub's README documentation](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-readmes).

Finally, check the language and guide links on GitHub and confirm that `scripts/` and `config/` are directly under the repository root. Installed-application extraction is not implemented yet and should not be advertised as available.
