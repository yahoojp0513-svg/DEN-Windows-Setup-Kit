#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$OriginalSid,
    [switch]$Restore,
    [switch]$Preview,
    [switch]$Sequence
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'FirstSetup.psm1') -Force

# Preview is deliberately before identity checks, UAC and any backup/mutation.
if ($Preview) {
    Get-SetupOptions | Select-Object @{Name='項目 / Setting';Expression={$_.Title}}, @{Name='標準 / Default';Expression={$_.Default}}, @{Name='説明 / Description';Expression={$_.Description}} | Format-List
    exit 0
}

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if ([string]::IsNullOrWhiteSpace($OriginalSid)) { $OriginalSid = $identity.User.Value }
if ($OriginalSid -notmatch '^S-1-[0-9-]+$') { Write-Error 'Invalid original SID'; exit 1 }
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"{0}"' -f $PSCommandPath), '-OriginalSid', $OriginalSid)
    if ($Restore) { $arguments += '-Restore' }
    if ($Sequence) { $arguments += '-Sequence' }
    try {
        $process = Start-Process powershell.exe -Verb RunAs -ArgumentList $arguments -Wait -PassThru
        exit $process.ExitCode
    }
    catch {
        $errorNode = $_.Exception
        $cancelled = $false
        while ($null -ne $errorNode) {
            if ($errorNode -is [ComponentModel.Win32Exception] -and $errorNode.NativeErrorCode -eq 1223) { $cancelled = $true }
            $errorNode = $errorNode.InnerException
        }
        if ($cancelled) {
            Write-Host '管理者権限の確認がキャンセルされました。 / Administrator elevation was cancelled.'
            exit 2
        }
        Write-Host $_.Exception.Message -ForegroundColor Red
        exit 1
    }
}
$transcriptStarted = $false
$exitCode = 0
try {
    if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) { throw '64bit版Windows PowerShellから起動してください。 / Use 64-bit Windows PowerShell.' }
    $current = Get-SetupIdentity
    $sameUser = $OriginalSid -eq $current.Sid
    if ($Restore) {
        if (-not $sameUser) { throw '復元はバックアップを取ったユーザー自身の管理者権限で実行してください。 / Restore as the original backup user with administrator privileges.' }
        $directory = (Read-Host '復元するバックアップフォルダーのフルパス（空欄で終了） / Full backup folder path (blank to exit)').Trim().Trim('"')
        if ($directory -eq '') { exit 2 }
        $statePath = Join-Path $directory 'state.clixml'
        $state = Import-Clixml -LiteralPath $statePath -ErrorAction Stop
        Assert-SetupBackup $state
        if ($state.SchemaVersion -ne 1 -or $state.Complete -ne $true) { throw 'このバージョンで復元可能な完了済みバックアップではありません。 / Incomplete or unsupported backup.' }
        if ($state.Identity.MachineGuid -ne $current.MachineGuid -or $state.Identity.Sid -ne $current.Sid -or $state.Identity.Profile -ne $current.Profile) {
            throw 'バックアップのPC・ユーザー・プロファイルが一致しません。 / Backup PC, user or profile does not match.'
        }
        Write-Host ("取得日時 / Created: {0} | ユーザー / User: {1} | 対象履歴 / Recorded changes: {2}" -f $state.Created, $state.Identity.User, @($state.Touched).Count)
        Write-Host 'このツールが変更した設定を取得時点へ戻します。その後の同じ設定への変更も上書きされます。 / Restore settings to their backup state, overwriting later changes to the same settings.'
        Write-Host 'アプリ・ファイル内容・Explorerの作業状態は戻りません。データがある新規フォルダーは保持します。 / Apps, file contents and Explorer sessions are not restored. Nonempty new folders are kept.'
        if (-not (Read-SetupBoolean 'このバックアップから復元しますか？ / Restore this backup?' $false)) { exit 2 }
        $restoreLog = Join-Path $directory ('restore-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
        Start-Transcript -Path $restoreLog -ErrorAction Stop | Out-Null
        $transcriptStarted = $true
        $results = @(Restore-SetupState $state)
        $results | Export-Clixml -LiteralPath ($restoreLog + '.clixml') -Depth 10 -Encoding UTF8
        Show-SetupSummary $results
        if (@($results | Where-Object Status -eq '未復元').Count -gt 0) { $exitCode = 1 }
        elseif (@($results | Where-Object Status -eq '対象外').Count -gt 0) { $exitCode = 3 }
        if (Read-SetupBoolean '復元した表示設定の反映のためExplorerを再起動しますか？ / Restart Explorer to apply restored display settings?' $false) { Restart-SetupExplorer }
        Write-Host '復元結果を確認し、Windowsを再起動してください。 / Review restore results and restart Windows.'
    }
    else {
        Write-Host '=== PC First Setup 3.0 ===' -ForegroundColor Cyan
        Write-Host ("変更対象 / Target user: {0} / {1}" -f $current.User, $current.Profile)
        if (-not $sameUser) { Write-Warning '昇格前後のユーザーが異なります。ユーザー設定・既知フォルダー・Explorer再起動はスキップします。 / Elevation changed the user; user settings, known folders and Explorer restart will be skipped.' }
        Write-Host '最初に、変更対象のレジストリ値・ネットワーク・共有ルール・サービス・フォルダー存在状態を保存します。 / First, back up affected registry values, networks, sharing rules, services and folder existence.'
        Write-Host 'Windows全体のイメージや実ファイルのバックアップではありません。Terminal導入とExplorer作業状態は自動復元対象外です。 / This is not a system image or file backup. Terminal installation and Explorer sessions cannot be automatically restored.'
        if (-not (Read-SetupBoolean 'バックアップを取得して設定選択へ進みますか？ / Create a backup and choose settings?' $true)) { exit 2 }
        $baseDirectory = Join-Path $env:USERPROFILE 'SetupBackup'
        New-Item -ItemType Directory -Path $baseDirectory -Force -ErrorAction Stop | Out-Null
        $directory = Join-Path $baseDirectory ('FirstSetup-v3-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8))
        $state = New-SetupBackup -Directory $directory -SameUser $sameUser
        $statePath = Join-Path $directory 'state.clixml'
        Start-Transcript -Path (Join-Path $directory 'setup.log') -ErrorAction Stop | Out-Null
        $transcriptStarted = $true
        Write-Host "バックアップ完了・読み戻し確認済み / Backup saved and verified: $directory" -ForegroundColor Green
        $options = @(Get-SetupOptions)
        $choices = Read-SetupChoices -Options $options -SameUser $sameUser
        if ($null -eq $choices) { exit 2 }
        $networkKeys = @()
        if ($choices.SetActivePhysicalNetworksPrivate) {
            foreach ($network in $state.Networks) {
                Write-Host ("NIC: {0} | 接続先 / Connection: {1} | 現在 / Current: {2}" -f $network.Adapter, $network.Name, $network.Category)
                if ($network.Category -in @('Private','DomainAuthenticated')) { Write-Host '変更不要・対象外のためスキップ / Skipped: already configured or not applicable'; continue }
                if (Read-SetupBoolean 'この接続先をPrivateにしますか？（信頼する接続先のみ） / Set this trusted connection to Private?' $false) { $networkKeys += $network.Key }
            }
        }
        if ($choices.RestoreKnownFolders) {
            Write-Host ("既知フォルダー変更対象ユーザー / Known-folder target user: {0}" -f $current.User) -ForegroundColor Yellow
            foreach ($before in $state.Registry | Where-Object { $_.Key -like 'HKCU|*User Shell Folders|*' }) {
                $target = & (Get-Module FirstSetup) { param($key) Get-SetupRegistryTargets | Where-Object Key -eq $key } $before.Key
                $oldPath = if ($before.Exists) { [string]$before.Value } else { '(値なし / Not set)' }
                Write-Host ("{0}: {1} -> {2}" -f $target.Name, $oldPath, $target.Value)
            }
        }
        Write-Host "`n=== 適用前の選択一覧 / Review selected settings ===" -ForegroundColor Cyan
        $options | ForEach-Object { [pscustomobject]@{ '項目 / Setting'=$_.Title; '実行 / Apply'=$choices[$_.Id] } } | Format-Table -Wrap -AutoSize
        Write-Host ("Private化対象NIC / NICs selected for Private: {0}" -f $networkKeys.Count)
        Write-Host '共有・探索の有効化はPrivateプロファイルに作用します。選択したNICだけに限定する設定ではありません。 / Sharing and discovery apply to the Private profile, not just the selected NIC.'
        if (-not (Read-SetupBoolean '上の選択内容で設定を変更しますか？ / Apply the selected settings?' $false)) { exit 2 }
        $state.Choices = $choices
        Save-SetupState $state $statePath
        Invoke-SetupApply -State $state -Path $statePath -Choices $choices -NetworkKeys $networkKeys
        $knownFoldersChanged = Test-SetupKnownFolderChange -State $state
        Invoke-SetupExternalActions -State $state -Path $statePath -Choices $choices -DeferTerminal:($Sequence -and $knownFoldersChanged)
        Show-SetupSummary $state.Results
        if (@($state.Results | Where-Object Status -eq '失敗').Count -gt 0) { $exitCode = 1 }
        elseif ($Sequence -and $knownFoldersChanged) { $exitCode = 4 }
        Write-Host "バックアップ・結果 / Backup and results: $directory"
        Write-Host '復元はRun-RestoreFirstSetup.cmdからこのフォルダーを指定します。 / To restore, run Run-RestoreFirstSetup.cmd and enter this folder.'
        if (-not $Sequence -or $knownFoldersChanged -or $exitCode -ne 0) {
            Write-Host 'Windowsを再起動して表示・ネットワーク設定を確認してください。 / Restart Windows and verify display and network settings.'
        }
        Write-Host 'OneDriveの実ファイル確認、既定のTerminal指定、USB省電力・アプリ別トレイ表示等は別途行ってください。 / Check OneDrive files, the default terminal, USB power settings and app tray icons separately.'
    }
}
catch {
    Write-Host ("中断 / Stopped: {0}" -f $_.Exception.Message) -ForegroundColor Red
    Write-Host '既に変更済みの項目がある場合は、バックアップのstate.clixmlとRun-RestoreFirstSetup.cmdで復元してください。 / If changes were already made, restore using state.clixml and Run-RestoreFirstSetup.cmd.'
    $exitCode = 1
}
finally {
    if ($transcriptStarted) { Stop-Transcript | Out-Null }
}
exit $exitCode
