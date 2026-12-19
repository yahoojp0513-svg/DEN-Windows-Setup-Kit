#requires -Version 5.1
# The menu stays unelevated. Only FirstSetup or an installer requests UAC.
function Invoke-SetupMenuTask {
    param([ValidateSet('FirstSetup','Apps','Catalog')][string]$Task, [switch]$Sequence)
    $file = switch ($Task) { 'FirstSetup' { 'PC-FirstSetup.ps1' } 'Apps' { 'Install-Apps.ps1' } 'Catalog' { 'Edit-AppCatalog.ps1' } }
    $path = Join-Path $PSScriptRoot $file
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        Write-Host "必要なファイルがありません / Required file missing: $path" -ForegroundColor Red
        return 1
    }
    # A child PowerShell isolates exit statements and keeps application installs
    # in the original user's context after the elevated FirstSetup child exits.
    # Share console handles so native progress output is never decoded or split
    # into lines by the parent PowerShell. Quote the script path for spaces.
    $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $path + '"'))
    if ($Task -eq 'FirstSetup' -and $Sequence) { $arguments += '-Sequence' }
    $process = Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -ArgumentList $arguments -NoNewWindow -Wait -PassThru -ErrorAction Stop
    $code = [int]$process.ExitCode
    switch ($code) {
        0 { Write-Host '処理が終了しました。 / Task finished.' -ForegroundColor Green }
        2 { Write-Host 'キャンセルがありました。結果は各処理のログを確認してください。 / A task was cancelled. Check its log.' -ForegroundColor Yellow }
        4 { Write-Host '初期設定は完了しました。アプリ導入前に再起動が必要です。 / Setup completed; restart before installing apps.' -ForegroundColor Yellow }
        default { Write-Host "失敗または確認が必要な結果があります（終了コード: $code）。ログを確認してください。 / Task failed or needs attention; check its log (exit code: $code)." -ForegroundColor Yellow }
    }
    return $code
}

function Invoke-SetupMenuSequence {
    $code = Invoke-SetupMenuTask -Task FirstSetup -Sequence
    if ($code -eq 4) {
        Write-Host '既知フォルダーの参照先が変更されました。Windowsを再起動してから「2」でアプリ導入を再開してください。 / Known-folder paths changed. Restart Windows, then choose option 2 to install apps.' -ForegroundColor Yellow
        return
    }
    if ($code -ne 0) {
        Write-Host '初期設定が正常終了しなかったため、アプリ導入には進みません。 / Initial setup did not finish successfully; app installation will not start.'
        return
    }
    Write-Host '続けてアプリ導入へ進みます。 / Continuing to application installation.' -ForegroundColor Cyan
    $null = Invoke-SetupMenuTask -Task Apps
    Write-Host '作業終了後にWindowsを再起動し、設定を確認してください。 / After finishing, restart Windows and verify your settings.' -ForegroundColor Yellow
}

function Start-SetupMenu {
    while ($true) {
        Write-Host "`n=== PC Setup Toolkit ===" -ForegroundColor Cyan
        Write-Host '1. Windows初期設定 / Windows initial setup'
        Write-Host '2. 台帳からアプリを選んで導入 / Select apps from the catalog'
        Write-Host '3. Windows初期設定 → アプリ導入 / Initial setup, then app installation'
        Write-Host '4. アプリ台帳の編集・個人用に保存 / Edit catalogs and save profiles'
        Write-Host '0. 終了 / Exit'
        $selection = Read-Host '番号を選択 / Select a number'
        switch ($selection.Trim()) {
            '0' { return }
            '1' { $null = Invoke-SetupMenuTask -Task FirstSetup }
            '2' { $null = Invoke-SetupMenuTask -Task Apps }
            '3' { Invoke-SetupMenuSequence }
            '4' { $null = Invoke-SetupMenuTask -Task Catalog }
            default { Write-Host '0～4の番号を入力してください。 / Enter a number from 0 to 4.' -ForegroundColor Yellow }
        }
    }
}

# Dot-sourcing defines functions only, allowing tests with child processes mocked.
if ($MyInvocation.InvocationName -ne '.') {
    try {
        Start-SetupMenu
        exit 0
    }
    catch {
        Write-Host ("メニューを続行できません / Cannot continue the menu: {0}" -f $_.Exception.Message) -ForegroundColor Red
        exit 1
    }
}
