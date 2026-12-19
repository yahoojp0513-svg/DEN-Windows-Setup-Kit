# GitHub用の紹介文 / GitHub descriptions

入力場所とアップロード手順: [日本語](GITHUB-PUBLISH.md) / [English](GITHUB-PUBLISH.en.md)

## Description欄：日本語

Windows 11の初期設定とWinGetアプリ導入を支援するPowerShellツール。日英併記の対話メニュー、設定バックアップ・復元、JSON台帳の編集・個人用保存に対応。

## Description field: English

PowerShell toolkit for Windows 11 setup and WinGet apps, with JA/EN prompts, settings backup/restore, JSON catalog editing and personal profiles.

## Description欄：日英を一緒に載せる短縮版 / Compact bilingual version

Windows 11初期設定・WinGetアプリ導入・個人用台帳編集 / PowerShell toolkit for Windows 11 setup, WinGet apps and personal catalogs, with JA/EN prompts and settings backup/restore.

## 日本語の紹介文

PC Setup Toolkitは、Windows 11の初期設定とアプリ導入を対話形式で進めるPowerShell製ツールです。
DEN-HOME LABでのPCセットアップをもとに、27項目の説明付き設定選択、変更前のバックアップ、設定の復元、WinGetによるアプリの個別導入をまとめています。

アプリは外部JSON台帳で管理し、`winget`と`msstore`の両ソースに対応。カテゴリは台帳から自動生成されるため、アプリやカテゴリの追加にスクリプトの編集は不要です。
操作案内は日本語と英語の併記で、初期設定とアプリ導入を個別にも連続でも進められます。
台帳編集ツールで候補を追加・編集・削除し、標準台帳を残したまま個人用JSONを保存できます。上書き前のバックアップと保存前の検証に対応しています。PCのインストール済みアプリの吸い出しは未実装です。

現在は開発・検証段階です。モックテストは実施していますが、実際のWindows環境での設定適用・復元および全アプリの導入検証は今後の課題です。
バックアップは本ツールによる設定変更の復元用で、OS全体やファイル内容のバックアップではありません。

## English introduction

PC Setup Toolkit is a PowerShell tool for interactive Windows 11 initial setup and application installation.
Built around PC setup workflows in DEN-HOME LAB, it combines 27 explained setup options, pre-change backups, settings restoration and individual application installation through WinGet.

Applications are managed in an external JSON catalog supporting both the `winget` and `msstore` sources. Categories are generated from the catalog, so adding applications or categories does not require editing the scripts.
Prompts appear in Japanese and English, and users can run initial setup and application installation separately or in sequence.
The catalog editor adds, edits and removes entries and saves personal JSON profiles while retaining the standard catalog. It validates before saving and backs up files before overwriting. Extraction of installed applications is not implemented yet.

The project is under development and validation. Mocked tests have been performed, but real Windows settings changes, restoration and installation testing for every application remain future work.
Backups restore settings changed by this tool; they are not backups of the entire OS or file contents.

## 掲載ファイル / Documentation files

- `README.md`: 日本語のトップページ / Japanese project overview.
- `README.en.md`: 英語のトップページ / English project overview.
- `*-README.en.md`: 各操作ガイドの英語版 / English operation guides.
- `事前会議内容.md`: 公開READMEには含めない私的な会議記録。公開対象から分けて管理してください。 / Private meeting transcript, not included in the public-facing README. Keep it separate from publication contents.

会議記録やローカルのバックアップ・ログを公開対象に含めないこと、公開時のライセンスを決めることは、別途確認が必要です。現時点でLICENSEファイルはありません。
Before publication, review the inclusion of private meeting records, local backups and logs, and decide the project license. There is currently no LICENSE file.
