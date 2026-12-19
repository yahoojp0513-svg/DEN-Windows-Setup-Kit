# GitHubの入力場所と公開手順

[English](GITHUB-PUBLISH.en.md) | [プロジェクト概要](../README.md) | [紹介文のコピー用](GITHUB-DESCRIPTION.md)

この文書は入力手順です。リポジトリ作成・アップロード・公開は自動実行していません。

## 1. リポジトリを作る

GitHubへログインし、右上の「+」→「New repository」、または [作成画面](https://github.com/new) を開きます。既にリポジトリがある場合は次の節へ進んでください。

| 入力欄 | このプロジェクトで入れる内容 |
|---|---|
| Owner | 自分のアカウント、または管理しているOrganization |
| Repository name | 例: `PC-Setup-Toolkit`。この名前ならDEN表記は入りません |
| Description | 下の短い日英併記文を貼り付ける |
| Choose visibility | 誰でも閲覧できる状態にするならPublic。公開前に配置を確認したい場合はPrivate |
| Add README | 今回はOff。用意済みのREADME.mdを後でアップロードする |
| Add .gitignore | テンプレートは選ばない。用意済みの.gitignoreをアップロードする |
| Add license | 未決定のままなら選ばない。現在このプロジェクトにはLICENSEファイルがない |

Descriptionへ貼る文（この欄は短い紹介だけにします）:

```text
Windows 11初期設定・WinGetアプリ導入・個人用台帳編集 / PowerShell toolkit for Windows 11 setup, WinGet apps and personal catalogs, with JA/EN prompts and settings backup/restore.
```

入力内容を確認して「Create repository」を押します。各作成欄は [GitHubのリポジトリ作成手順](https://docs.github.com/en/repositories/creating-and-managing-repositories/creating-a-new-repository) を参照してください。

## 2. ファイルを置く

まずブラウザーで配置する場合の手順です。空のリポジトリでは「uploading an existing file」、ファイルがある場合は「Code」タブの「Add file」→「Upload files」を使います。

アップロード対象は次の構成にします。**プロジェクトフォルダーそのものではなく、その中身をリポジトリ直下へ配置**してください。

```text
.gitignore
README.md
README.en.md
Run-Setup.cmd
Run-FirstSetup.cmd
Run-InstallApps.cmd
Run-RestoreFirstSetup.cmd
Run-EditCatalog.cmd
scripts/    ← フォルダーごと
docs/       ← フォルダーごと
tests/      ← フォルダーごと
archive/    ← 保管資料としてフォルダーごと
config/
  PC-Setup-Applications.catalog.json
```

フォルダーをドラッグして階層を保ちます。`config/` を丸ごとアップロードする場合は、先に公開用コピーから `profiles/` の個人用JSONと `backups/` を除いてください。元の作業用データを削除する必要はありません。
`.gitignore` はGitでの新規追跡を除外するもので、ブラウザーへの手動アップロードを止めるものではありません。既に追跡済みのファイルも自動で非公開にはなりません。

アップロード画面の入力例:

| 欄 | 入力例 |
|---|---|
| Commit message（短いタイトル） | `Add PC setup toolkit and catalog editor` |
| Extended description（任意） | `初期設定・アプリ導入・個人用台帳編集と日英ガイドを追加。 / Add setup, app installation, personal catalog editing and bilingual guides.` |

初回は対象ブランチとファイル一覧を確認して確定します。既存リポジトリの更新なら、新しいブランチへ変更を提案してPull requestで確認する方法も使えます。ボタンは選んだ方法によって「Commit changes」または「Propose changes」などになります。アップロード方法は [GitHubのファイル追加手順](https://docs.github.com/en/repositories/working-with-files/managing-files/adding-a-file-to-a-repository) を参照してください。

会議記録、個人用台帳、編集バックアップ、実行ログはこの公開用一覧に含めません。`archive/` は現在の処理からは読み込まない保管資料です。

## 3. 右側のAboutを設定する

リポジトリの「Code」画面右側にある「About」の歯車から設定します。

| 欄 | 入力内容 |
|---|---|
| Description | 上記の日英併記文。または [紹介文ファイル](GITHUB-DESCRIPTION.md) の日本語版・英語版 |
| Website | 専用サイトがなければ空欄 |
| Topics | 下の候補を1つずつ入力・確定 |

Topicsの候補:

```text
windows-11
powershell
winget
windows-setup
application-management
```

最後に「Save changes」を押します。Topicsの入力場所は [GitHubの公式手順](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/classifying-your-repository-with-topics) で確認できます。

## 4. 長い説明はREADMEに置く

トップページの本文はルートの `README.md` です。既に日本語の概要・操作・検証状況を記載してあり、冒頭の「English」から `README.en.md` へ移動できます。紹介文の全文をDescription欄へ貼り付ける必要はありません。

操作説明は `docs/` の各ガイド、台帳編集は `CATALOG-README.md` / `.en.md` にあります。これらはREADMEのリンクから開けます。READMEの表示については [GitHubのREADME説明](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-readmes) を参照してください。

最後に、GitHub上で「English」と操作ガイドのリンクが開けること、`scripts/` と `config/` がルート直下にあることを確認します。PCからアプリを吸い出す機能はまだ未実装なので、公開説明にも実装済みとは記載しません。
