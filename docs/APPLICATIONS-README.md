# 台帳からアプリを1本ずつ導入する

[English](APPLICATIONS-README.en.md) | [プロジェクト概要](../README.md)

メニュー・確認・結果表示は日本語 / Englishの併記です。
台帳JSONに入力したアプリ名・カテゴリ・注意事項は翻訳せず、そのまま表示します。
WinGetやインストーラー自身の表示言語は、そのツールやOSの設定に従います。

`Run-InstallApps.cmd` を通常権限でダブルクリックします。
台帳番号 → カテゴリ番号 → アプリ番号 → WinGetの製品名・発行元・注意事項の確認 → `y` の順に操作します。
台帳選択のEnterは標準台帳、0は終了です。個人用台帳の作成・編集は [台帳編集ガイド](CATALOG-README.md) を参照してください。
確認時のEnterはキャンセルです。アプリ一覧の `0` はカテゴリに戻り、カテゴリ一覧の `0` は終了します。
導入後も一覧に戻るので、次の1本を選べます。

Windows初期設定を行う `Run-FirstSetup.cmd` とは独立しています。
必要な場合だけインストーラー側でUACが表示されます。規約は自動承諾しません。
既存アプリは `--no-upgrade` で更新を抑えます。サイレント導入・自動再起動は指定しません。

## USBへ持ち出すファイル

次の5ファイルを、以下の相対パスを維持してコピーしてください。個人用台帳を使う場合は `config/profiles/` 内の対象JSONもコピーします。フォルダー名に空白や日本語があっても利用できる構成です。

- Run-InstallApps.cmd
- scripts/Install-Apps.ps1
- scripts/AppInstaller.psm1
- scripts/CatalogManager.psm1
- config/PC-Setup-Applications.catalog.json

Windows PowerShell 5.1、WinGet、インターネット接続が必要です。
結果は `%LOCALAPPDATA%\DEN-PC-Setup-Toolkit\Logs` にJSON Lines形式で記録します。
開始と結果を記録するため、強制終了時は開始だけ残る場合があります。
WinGetの画面出力全文はこのログには入りません。
CMD終了コードは0=失敗・キャンセルなし、1=失敗あり、2=キャンセルありです（失敗を優先）。

## アプリ・カテゴリを増やす

`config/PC-Setup-Applications.catalog.json` の `Applications` 配列へ既存項目と同じ形で追加します。

```json
{
  "Name": "表示名",
  "Category": "新しいカテゴリ名",
  "Source": "winget",
  "Id": "Publisher.Package",
  "IncludeInBulk": false,
  "Notes": ["必要なら注意事項を書く"]
}
```

カテゴリは台帳から自動生成します。コードへのカテゴリ登録は不要です。
同じカテゴリは表記を揃えてください。編集後はツールを起動し直すと反映されます。
`Source` は `winget` / `msstore`。IDは空白や引用符を含めず入力します。
`IncludeInBulk=false` の候補も今回の選択一覧には表示し、導入前に注意を表示します。
元の標準インポートJSONとTXTは今回のツールからは参照しません。

台帳だけ検証する場合は、プロジェクトルート（Run-Setup.cmdのあるフォルダー）のPowerShellで通常権限で以下を実行します。
WinGetの起動やインストールは行いません。

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Install-Apps.ps1 -ValidateOnly
```

台帳の構造、空ID、不正な文字、未対応ソース、ソース＋IDの重複を検証します。
実在するIDかどうかは選択時の `winget show` で確認し、詳細取得に失敗したら導入しません。
パッケージ・環境によって手動操作や再起動が必要です。WinGetの最終表示も確認してください。

WinGetは同じコンソールへ直接出力し、進捗バーと回転表示をその場で更新します。
単独起動・統合メニューのどちらでも、出力をPowerShellで行単位の文字列に変換しません。
実際の表示は端末環境にも依存します。実機での表示確認は未実施です。

仕様参照: [install](https://learn.microsoft.com/en-us/windows/package-manager/winget/install)、[show](https://learn.microsoft.com/en-us/windows/package-manager/winget/show)。
