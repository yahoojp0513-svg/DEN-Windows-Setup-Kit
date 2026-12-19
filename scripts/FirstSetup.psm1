#requires -Version 5.1
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'FirstSetup.Options.ps1')

function Read-SetupBoolean {
    param([string]$Prompt, [bool]$Default)
    while ($true) {
        $answer = (Read-Host "$Prompt [True/False, Y/N, Enter=標準/Default: $Default]").Trim()
        if ($answer -eq '') { return $Default }
        if ($answer -match '^(true|t|yes|y|1)$') { return $true }
        if ($answer -match '^(false|f|no|n|0)$') { return $false }
        Write-Host 'True / False または Y / N を入力してください。 / Enter True/False or Y/N.' -ForegroundColor Yellow
    }
}

function Read-SetupChoices {
    param([object[]]$Options, [bool]$SameUser)
    Write-Host 'True=記載の処理を実行 / Apply the described setting. False=現状維持 / Leave unchanged (not the opposite setting).'
    do { $mode = Read-Host '1: 標準設定をまとめて採用 / Use defaults | 2: 1項目ずつ選択 / Choose individually | 0: 終了 / Exit [Enter=1]' } until ($mode -in @('', '0', '1', '2'))
    if ($mode -eq '0') { return $null }
    $choices = [ordered]@{}
    foreach ($option in $Options) {
        $value = $option.Default
        if ($mode -eq '2') {
            Write-Host ("`n{0}（標準 / Default: {1}）" -f $option.Title, $option.Default) -ForegroundColor Cyan
            Write-Host $option.Description
            if ($option.UserSetting -and -not $SameUser) { Write-Host '昇格前とユーザーが異なるため適用しません。 / Skipped: elevation changed the user.' }
            else { $value = Read-SetupBoolean '実行しますか？ / Apply this setting?' $option.Default }
        }
        if ($option.UserSetting -and -not $SameUser) { $value = $false }
        $choices[$option.Id] = [bool]$value
    }
    if (-not $choices.EnableNetworkDiscovery) { $choices.SetDiscoveryServicesAutomatic = $false }
    return $choices
}

function Get-SetupIdentity {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    [pscustomobject]@{
        Sid=$identity.User.Value; User=$identity.Name; Profile=$env:USERPROFILE
        MachineGuid=(Get-ItemPropertyValue -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Cryptography' -Name MachineGuid)
        Computer=$env:COMPUTERNAME
    }
}

function Open-SetupHive {
    param([string]$Hive)
    if ($Hive -eq 'HKCU') { return [Microsoft.Win32.Registry]::CurrentUser }
    if ($Hive -eq 'HKLM') { return [Microsoft.Win32.Registry]::LocalMachine }
    throw "不明なレジストリハイブ / Unknown registry hive: $Hive"
}

function Get-SetupRegistryValue {
    param([object]$Target)
    $base = Open-SetupHive $Target.Hive
    $missing = @()
    $parts = $Target.Path.Split('\')
    for ($i=1; $i -le $parts.Count; $i++) {
        $path = $parts[0..($i-1)] -join '\'
        $probe = $base.OpenSubKey($path, $false)
        if ($null -eq $probe) { $missing += $path } else { $probe.Dispose() }
    }
    $key = $base.OpenSubKey($Target.Path, $false)
    try {
        $exists = $null -ne $key -and $Target.Name -in @($key.GetValueNames())
        $kind = $null; $value = $null
        if ($exists) {
            $kind = $key.GetValueKind($Target.Name).ToString()
            $value = $key.GetValue($Target.Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        }
        return [pscustomobject]@{ Key=$Target.Key; Exists=$exists; Kind=$kind; Value=$value; MissingKeys=$missing }
    }
    finally { if ($null -ne $key) { $key.Dispose() } }
}

function Set-SetupRegistryValue {
    param([object]$Target, [object]$Value, [string]$Kind)
    $key = $null
    try {
        $key = (Open-SetupHive $Target.Hive).CreateSubKey($Target.Path)
        switch ($Kind) {
            'DWord' { $Value = [int]$Value }
            'QWord' { $Value = [long]$Value }
            'Binary' { $Value = [byte[]]$Value }
            'None' { $Value = [byte[]]$Value }
            'MultiString' { $Value = [string[]]$Value }
            default { $Value = [string]$Value }
        }
        $key.SetValue($Target.Name, $Value, [Microsoft.Win32.RegistryValueKind]::$Kind)
    }
    catch {
        $cause = $_.Exception
        $denied = $false
        while ($null -ne $cause) {
            if ($cause -is [UnauthorizedAccessException] -or $cause -is [Security.SecurityException]) { $denied = $true }
            $cause = $cause.InnerException
        }
        if ($denied) {
            $message = 'レジストリへの書き込みを拒否されました。OSの保護・ポリシー・権限が原因の可能性があります。 / Registry write denied; OS protection, policy or permissions may be responsible.'
            if ($Target.Hive -eq 'HKCU' -and $Target.Path -eq 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -and $Target.Name -eq 'TaskbarDa') {
                $message += ' TaskbarDa（ウィジェットボタン）はWindowsによって直接変更が保護される場合があります。「設定 → 個人用設定 → タスクバー → ウィジェット」で表示を手動変更してください。 / Direct TaskbarDa writes may be protected. Change Widgets visibility manually in Settings > Personalization > Taskbar > Widgets.'
            }
            throw [UnauthorizedAccessException]::new($message, $_.Exception)
        }
        throw
    }
    finally { if ($null -ne $key) { $key.Dispose() } }
}

function Restore-SetupRegistryValue {
    param([object]$Target, [object]$Before)
    if ($Before.Exists) { Set-SetupRegistryValue $Target $Before.Value $Before.Kind }
    else {
        $base = Open-SetupHive $Target.Hive
        $key = $base.OpenSubKey($Target.Path, $true)
        if ($null -ne $key) {
            try { $key.DeleteValue($Target.Name, $false) } finally { $key.Dispose() }
        }
        # Delete only empty keys which were absent before. Never delete a subtree.
        $missing = @($Before.MissingKeys)
        [array]::Reverse($missing)
        foreach ($path in $missing) {
            if ($Target.Path -ne $path -and -not $Target.Path.StartsWith($path + '\', [StringComparison]::OrdinalIgnoreCase)) { throw '復元キーの範囲が不正です。 / Invalid registry restore scope.' }
            $probe = $base.OpenSubKey($path, $false)
            $empty = $false
            if ($null -ne $probe) {
                try { $empty = $probe.ValueCount -eq 0 -and $probe.SubKeyCount -eq 0 } finally { $probe.Dispose() }
            }
            if ($empty) { $base.DeleteSubKey($path, $false) }
        }
    }
    $actual = Get-SetupRegistryValue $Target
    if (-not (Test-SetupRegistryEqual $actual $Before)) { throw 'レジストリ復元後の検証に失敗しました。 / Registry restore verification failed.' }
}

function Test-SetupRegistryEqual {
    param([object]$Left, [object]$Right)
    if ($Left.Exists -ne $Right.Exists) { return $false }
    if (-not $Left.Exists) { return $true }
    return $Left.Kind -eq $Right.Kind -and (ConvertTo-Json -InputObject $Left.Value -Compress) -ceq (ConvertTo-Json -InputObject $Right.Value -Compress)
}

function Get-SetupNetworks {
    foreach ($adapter in @(Get-NetAdapter -Physical -ErrorAction Stop | Where-Object Status -eq 'Up')) {
        foreach ($connection in @(Get-NetConnectionProfile -ErrorAction Stop | Where-Object InterfaceIndex -eq $adapter.ifIndex)) {
            [pscustomobject]@{ Key=([string]$adapter.InterfaceGuid + '|' + $connection.Name); Guid=[string]$adapter.InterfaceGuid; Index=[int]$adapter.ifIndex; Adapter=$adapter.Name; Name=$connection.Name; Category=[string]$connection.NetworkCategory }
        }
    }
}

function Get-SetupFirewall {
    $groups = @{'@FirewallAPI.dll,-32752'='EnableNetworkDiscovery'; '@FirewallAPI.dll,-28502'='EnableFilePrinterSharing'}
    # Enumerate once: an absent group is distinct from a failed provider query.
    foreach ($rule in @(Get-NetFirewallRule -PolicyStore PersistentStore -ErrorAction Stop)) {
        if ($groups.ContainsKey([string]$rule.Group) -and [string]$rule.Profile -eq 'Private') {
            [pscustomobject]@{ Name=$rule.Name; Option=$groups[[string]$rule.Group]; Group=[string]$rule.Group; Profile=[string]$rule.Profile; Enabled=[string]$rule.Enabled }
        }
    }
}

function Get-SetupServiceTargets {
    $ordered = New-Object 'System.Collections.Generic.List[string]'
    $visited = @{}
    function Add-ServiceDependency {
        param([string]$ServiceName)
        if ($visited.ContainsKey($ServiceName)) { return }
        $visited[$ServiceName] = $true
        $service = Get-Service -Name $ServiceName -ErrorAction Stop
        foreach ($dependency in $service.ServicesDependedOn) { Add-ServiceDependency $dependency.Name }
        $ordered.Add($ServiceName)
    }
    foreach ($name in @('fdPHost','FDResPub','SSDPSRV','upnphost')) { Add-ServiceDependency $name }
    foreach ($name in $ordered) {
        $service = Get-Service -Name $name -ErrorAction Stop
        if ([string]$service.Status -notin @('Running','Stopped')) { throw "サービス $name が遷移中/一時停止中です。安定してから再実行してください。 / Service is transitioning or paused; retry when stable." }
        $start = [pscustomobject]@{ Hive='HKLM'; Path="SYSTEM\CurrentControlSet\Services\$name"; Name='Start'; Key="ServiceStart|$name" }
        $delay = [pscustomobject]@{ Hive='HKLM'; Path=$start.Path; Name='DelayedAutoStart'; Key="ServiceDelay|$name" }
        [pscustomobject]@{ Name=$name; Status=[string]$service.Status; Start=(Get-SetupRegistryValue $start); Delay=(Get-SetupRegistryValue $delay); Direct=($name -in @('fdPHost','FDResPub','SSDPSRV','upnphost')) }
    }
}

function Save-SetupState {
    param([object]$State, [string]$Path)
    # Same-directory temp + replace keeps the previous durable journal on a failed write.
    $temporary = $Path + '.tmp'
    $State | Export-Clixml -LiteralPath $temporary -Depth 20 -Encoding UTF8 -ErrorAction Stop
    $verify = Import-Clixml -LiteralPath $temporary -ErrorAction Stop
    if ($verify.SchemaVersion -ne 1 -or $verify.Complete -ne $true) { throw 'バックアップの読み戻し確認に失敗しました。 / Backup read-back verification failed.' }
    if (Test-Path -LiteralPath $Path) { [IO.File]::Replace($temporary, $Path, [NullString]::Value) }
    else { [IO.File]::Move($temporary, $Path) }
}

function New-SetupBackup {
    param([string]$Directory, [bool]$SameUser)
    $identity = Get-SetupIdentity
    $registry = @()
    foreach ($target in @(Get-SetupRegistryTargets)) {
        if (-not $SameUser -and $target.Option -in @('RestoreKnownFolders','EnableClipboardHistory')) { continue }
        if ($target.Hive -eq 'HKCU' -and -not $SameUser) { continue }
        $registry += Get-SetupRegistryValue $target
    }
    $folders = @()
    if ($SameUser) {
        foreach ($name in @('Desktop','Documents','Downloads','Pictures','Music','Videos','Favorites')) {
            $path = Join-Path $identity.Profile $name
            if ((Test-Path -LiteralPath $path) -and -not (Test-Path -LiteralPath $path -PathType Container)) { throw "$path はフォルダーではありません。 / This path is not a directory." }
            $folders += [pscustomobject]@{ Name=$name; Exists=(Test-Path -LiteralPath $path -PathType Container) }
        }
    }
    $state = [pscustomobject]@{
        SchemaVersion=1; Complete=$true; Created=(Get-Date).ToString('o'); Identity=$identity; SameUser=$SameUser
        Registry=$registry; Networks=@(Get-SetupNetworks); Firewall=@(Get-SetupFirewall)
        Services=@(Get-SetupServiceTargets); Folders=$folders
        Touched=@(); Results=@(); Choices=@{}; ExternalActions=@()
    }
    New-Item -ItemType Directory -Path $Directory -ErrorAction Stop | Out-Null
    Save-SetupState $state (Join-Path $Directory 'state.clixml')
    return $state
}

function Add-SetupTouch {
    param([object]$State, [string]$Path, [string]$Type, [string]$Key)
    if (@($State.Touched | Where-Object { $_.Type -eq $Type -and $_.Key -eq $Key }).Count -eq 0) {
        $State.Touched += [pscustomobject]@{ Type=$Type; Key=$Key }
        try { Save-SetupState $State $Path }
        catch { throw [IO.IOException]::new('変更前の履歴保存に失敗しました。ここで停止します。 / Could not save the pre-change journal; stopping.', $_.Exception) }
    }
}

function Add-SetupResult {
    param([object]$State, [string]$Path, [string]$Item, [string]$Status, [string]$Detail)
    $State.Results += [pscustomobject]@{ Time=(Get-Date).ToString('o'); Item=$Item; Status=$Status; Detail=$Detail }
    Write-Host ("[{0}] {1}: {2}" -f (Get-SetupStatusLabel $Status), $Item, $Detail)
    try { Save-SetupState $State $Path }
    catch { throw [IO.IOException]::new('結果保存に失敗しました。以降の変更を停止します。 / Could not save results; stopping further changes.', $_.Exception) }
}

function Invoke-SetupStep {
    param([object]$State, [string]$Path, [string]$Item, [scriptblock]$Action)
    try {
        $detail = & $Action
        Add-SetupResult $State $Path $Item '成功' ([string]$detail)
    }
    catch {
        if ($_.Exception -is [IO.IOException]) { throw }
        Add-SetupResult $State $Path $Item '失敗' $_.Exception.Message
    }
}

function Set-SetupNetwork {
    param([object]$Before, [string]$Category)
    $live = @(Get-SetupNetworks | Where-Object { $_.Guid -eq $Before.Guid -and $_.Name -eq $Before.Name })
    if ($live.Count -ne 1 -or $live[0].Category -eq 'DomainAuthenticated') { throw '元のNIC・接続先を特定できないか、ドメイン接続に変わりました。変更しません。 / Original connection not found or now domain-authenticated; no change.' }
    Set-NetConnectionProfile -InterfaceIndex $live[0].Index -NetworkCategory $Category -ErrorAction Stop
    $verify = @(Get-SetupNetworks | Where-Object { $_.Guid -eq $Before.Guid -and $_.Name -eq $Before.Name })
    if ($verify.Count -ne 1 -or $verify[0].Category -ne $Category) { throw 'ネットワーク変更後の検証に失敗しました。 / Network change verification failed.' }
}

function Set-SetupFirewallEnabled {
    param([object]$Before, [string]$Enabled)
    $rules = @(Get-NetFirewallRule -PolicyStore PersistentStore -ErrorAction Stop | Where-Object Name -eq $Before.Name)
    if ($rules.Count -ne 1 -or [string]$rules[0].Profile -ne 'Private' -or [string]$rules[0].Group -ne $Before.Group) { throw '元のPrivate専用ルールを特定できません。 / Original Private-only firewall rule not found.' }
    $rules[0] | Set-NetFirewallRule -Enabled $Enabled -ErrorAction Stop
    $verify = @(Get-NetFirewallRule -PolicyStore PersistentStore -ErrorAction Stop | Where-Object Name -eq $Before.Name)
    if ($verify.Count -ne 1 -or [string]$verify[0].Enabled -ne $Enabled) { throw '共有ルール変更後の検証に失敗しました。 / Sharing rule verification failed.' }
}

function Invoke-SetupApply {
    param([object]$State, [string]$Path, [System.Collections.IDictionary]$Choices, [string[]]$NetworkKeys)
    foreach ($option in @(Get-SetupOptions)) {
        if (-not $Choices[$option.Id]) {
            $reason = 'False: 現状維持 / Leave unchanged'
            if ($option.UserSetting -and -not $State.SameUser) { $reason = '昇格前後のユーザーが異なるためユーザー設定を適用しない / User settings skipped: elevation changed the user' }
            elseif ($option.Id -eq 'SetDiscoveryServicesAutomatic' -and -not $Choices.EnableNetworkDiscovery) { $reason = 'ネットワーク探索を選択していないため変更しない / Unchanged: discovery was not selected' }
            Add-SetupResult $State $Path $option.Title 'スキップ' $reason
        }
    }
    foreach ($target in @(Get-SetupRegistryTargets)) {
        if (-not $Choices[$target.Option]) { continue }
        Invoke-SetupStep $State $Path $target.Key {
            $before = @($State.Registry | Where-Object Key -eq $target.Key)
            if ($before.Count -ne 1) { throw '対応するバックアップがありません。 / No matching backup found.' }
            $live = Get-SetupRegistryValue $target
            if (-not (Test-SetupRegistryEqual $live $before[0])) { throw 'バックアップ取得後に値が変わったため変更しません。 / Value changed since backup; no change applied.' }
            Add-SetupTouch $State $Path 'Registry' $target.Key
            Set-SetupRegistryValue $target $target.Value $target.Kind
            $actual = Get-SetupRegistryValue $target
            if (-not (Test-SetupRegistryEqual $actual ([pscustomobject]@{ Exists=$true; Kind=$target.Kind; Value=$target.Value }))) { throw '書き込み後の検証に失敗しました。 / Write verification failed.' }
            '設定値の読み戻し確認済み（UI反映は再起動後に確認） / Value verified; check the UI after restarting'
        }
    }
    if ($Choices.RestoreKnownFolders) {
        foreach ($folder in $State.Folders) {
            if ($folder.Exists) { continue }
            Invoke-SetupStep $State $Path ('フォルダー作成 / Create folder: ' + $folder.Name) {
                $folderPath = Join-Path $State.Identity.Profile $folder.Name
                if (Test-Path -LiteralPath $folderPath) { throw 'バックアップ取得後に同名の項目が作られたため変更しません。 / An item appeared at this path after backup; no change.' }
                Add-SetupTouch $State $Path 'Folder' $folder.Name
                New-Item -ItemType Directory -Path $folderPath -ErrorAction Stop | Out-Null
                $folderPath
            }
        }
    }
    if ($Choices.SetActivePhysicalNetworksPrivate) {
        foreach ($network in $State.Networks) {
            if ($network.Key -notin $NetworkKeys) { Add-SetupResult $State $Path $network.Adapter 'スキップ' '既にPrivate・ドメイン認証済み・未選択のいずれか / Already Private, domain-authenticated or not selected'; continue }
            Invoke-SetupStep $State $Path ('NIC: ' + $network.Adapter) {
                $live = @(Get-SetupNetworks | Where-Object Key -eq $network.Key)
                if ($live.Count -ne 1 -or $live[0].Category -ne $network.Category) { throw 'バックアップ後に接続状態が変わりました。 / Connection changed since backup.' }
                Add-SetupTouch $State $Path 'Network' $network.Key
                Set-SetupNetwork $network 'Private'
                'Private'
            }
        }
    }
    foreach ($optionId in @('EnableNetworkDiscovery','EnableFilePrinterSharing')) {
        if (-not $Choices[$optionId]) { continue }
        $rules = @($State.Firewall | Where-Object Option -eq $optionId)
        if ($rules.Count -eq 0) { Add-SetupResult $State $Path $optionId 'スキップ' 'Private専用ローカルルールなし。共用・Public・Domainルールは変更しない / No Private-only local rules; other profiles unchanged' }
        foreach ($rule in $rules) {
            Invoke-SetupStep $State $Path ('Firewall: ' + $rule.Name) {
                Add-SetupTouch $State $Path 'Firewall' $rule.Name
                Set-SetupFirewallEnabled $rule 'True'
                'Private専用ルールを有効化 / Enabled Private-only rule'
            }
        }
    }
    if ($Choices.SetDiscoveryServicesAutomatic -and $Choices.EnableNetworkDiscovery) {
        # Journal the complete dependency closure before starting any service.
        foreach ($service in $State.Services) { Add-SetupTouch $State $Path 'Service' $service.Name }
        foreach ($service in @($State.Services | Where-Object Direct)) {
            Invoke-SetupStep $State $Path ('Service: ' + $service.Name) {
                Set-Service -Name $service.Name -StartupType Automatic -ErrorAction Stop
                Start-Service -Name $service.Name -ErrorAction Stop
                $actual = Get-Service -Name $service.Name -ErrorAction Stop
                if ([string]$actual.Status -ne 'Running' -or [string]$actual.StartType -ne 'Automatic') { throw 'サービス変更後の検証に失敗しました。 / Service change verification failed.' }
                'Automatic / Running'
            }
        }
    }
}

function Restart-SetupExplorer {
    $session = (Get-Process -Id $PID).SessionId
    Get-Process -Name explorer -ErrorAction SilentlyContinue | Where-Object SessionId -eq $session | Stop-Process -Force -ErrorAction Stop
    Start-Sleep -Milliseconds 1000
    if (@(Get-Process -Name explorer -ErrorAction SilentlyContinue | Where-Object SessionId -eq $session).Count -eq 0) { Start-Process explorer.exe }
}

function Test-SetupKnownFolderChange {
    param([object]$State)
    foreach ($target in @(Get-SetupRegistryTargets | Where-Object Option -eq 'RestoreKnownFolders')) {
        # A selected option alone is not a change. Compare only attempted values
        # with the original snapshot, using the actual value read after setup.
        if (@($State.Touched | Where-Object { $_.Type -eq 'Registry' -and $_.Key -eq $target.Key }).Count -eq 0) { continue }
        $before = @($State.Registry | Where-Object Key -eq $target.Key)
        if ($before.Count -ne 1) { throw '既知フォルダーの変更前情報がありません。 / Missing known-folder backup.' }
        $after = Get-SetupRegistryValue $target
        if ($before[0].Exists -ne $after.Exists) { return $true }
        if (-not $after.Exists) { continue }
        # Ignore representation-only differences (expanded variables, casing,
        # trailing separators). If a previous path cannot be interpreted, stop.
        $oldPath = [IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables([string]$before[0].Value)).TrimEnd('\','/')
        $newPath = [IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables([string]$after.Value)).TrimEnd('\','/')
        if (-not [string]::Equals($oldPath, $newPath, [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Invoke-SetupExternalActions {
    param([object]$State, [string]$Path, [System.Collections.IDictionary]$Choices, [switch]$DeferTerminal)
    $terminal = Get-Command wt.exe -ErrorAction SilentlyContinue
    Write-Host ('Windows Terminal: ' + $(if ($terminal) { '導入済み / Installed' } else { '未検出 / Not found' }))
    if ($Choices.InstallWindowsTerminalViaWinget -and $DeferTerminal -and -not $terminal) {
        Add-SetupResult $State $Path 'Windows Terminal導入 / Install Windows Terminal' 'スキップ' '既知フォルダー変更後のため、再起動後にアプリ導入から選択してください。 / Known folders changed; select Terminal in the app installer after restarting.'
    }
    elseif ($Choices.InstallWindowsTerminalViaWinget -and -not $terminal) {
        if (Read-SetupBoolean 'Terminalの導入は自動復元対象外です。別途導入しますか？ / Terminal installation cannot be automatically undone. Install separately?' $false) {
            $State.ExternalActions += 'Windows Terminal導入を要求（自動復元対象外・実際の結果はログを確認） / Terminal installation requested; not automatically restored. Check the log for the result.'
            Save-SetupState $State $Path
            try {
                Import-Module (Join-Path $PSScriptRoot 'AppInstaller.psm1') -Force
                $appModule = Get-Module AppInstaller
                $winget = Get-Command winget.exe -CommandType Application -ErrorAction Stop
                $result = & $appModule { param($exe) Invoke-SelectedApp -App ([pscustomobject]@{Name='Windows Terminal'; Source='winget'; Id='Microsoft.WindowsTerminal'; IncludeInBulk=$false; Notes=@('設定の復元ではアンインストールされません。 / Settings restore will not uninstall this app.')}) -Executable $exe } $winget.Source
                $status = if ($result.Status -eq '成功') { '成功' } elseif ($result.Status -eq '失敗') { '失敗' } else { 'スキップ' }
                Add-SetupResult $State $Path 'Windows Terminal導入 / Install Windows Terminal' $status ("{0} / WinGet終了コード / Exit code: {1}" -f $result.Status, $result.ExitCode)
            }
            catch {
                if ($_.Exception -is [IO.IOException]) { throw }
                Add-SetupResult $State $Path 'Windows Terminal導入 / Install Windows Terminal' '失敗' $_.Exception.Message
            }
        }
        else { Add-SetupResult $State $Path 'Windows Terminal導入 / Install Windows Terminal' 'スキップ' '個別確認でキャンセル / Cancelled at confirmation' }
    }
    elseif ($Choices.InstallWindowsTerminalViaWinget -and $terminal) {
        Add-SetupResult $State $Path 'Windows Terminal導入 / Install Windows Terminal' 'スキップ' '導入済み'
    }
    if ($Choices.RestartExplorer) {
        Invoke-SetupStep $State $Path 'Explorer再起動 / Restart Explorer' { Restart-SetupExplorer; '現在のセッションのみ再起動 / Restarted the current session only' }
    }
}

function Restore-SetupService {
    param([object]$Before)
    $name = $Before.Name
    $live = Get-Service -Name $name -ErrorAction Stop
    # No -Force: do not stop unrelated dependent services to force a rollback.
    if ($Before.Status -eq 'Stopped' -and [string]$live.Status -ne 'Stopped') { Stop-Service -Name $name -ErrorAction Stop }
    $startup = switch ([int]$Before.Start.Value) { 2 {'Automatic'} 3 {'Manual'} 4 {'Disabled'} default { $null } }
    if ($Before.Direct) {
        if ($null -eq $startup) { throw '未対応のサービス起動種類です。 / Unsupported service startup type.' }
        Set-Service -Name $name -StartupType $startup -ErrorAction Stop
        $target = [pscustomobject]@{Hive='HKLM'; Path="SYSTEM\CurrentControlSet\Services\$name"; Name='DelayedAutoStart'; Key="ServiceDelay|$name"}
        Restore-SetupRegistryValue $target $Before.Delay
    }
    if ($Before.Status -eq 'Running' -and [string]$live.Status -ne 'Running') { Start-Service -Name $name -ErrorAction Stop }
    if ([string](Get-Service -Name $name -ErrorAction Stop).Status -ne $Before.Status) { throw 'サービス状態の復元確認に失敗しました。 / Service restore verification failed.' }
}

function Restore-SetupState {
    param([object]$State)
    $targets = @(Get-SetupRegistryTargets)
    $touches = @($State.Touched)
    [array]::Reverse($touches)
    foreach ($touch in $touches) {
        $status = '成功'; $detail = '復元済み / Restored'
        try {
            switch ($touch.Type) {
                'Registry' {
                    $target = @($targets | Where-Object Key -eq $touch.Key)
                    $before = @($State.Registry | Where-Object Key -eq $touch.Key)
                    if ($target.Count -ne 1 -or $before.Count -ne 1) { throw '復元対象のレジストリを特定できません。 / Registry restore target not found.' }
                    Restore-SetupRegistryValue $target[0] $before[0]
                }
                'Network' {
                    $before = @($State.Networks | Where-Object Key -eq $touch.Key)
                    if ($before.Count -ne 1 -or $before[0].Category -notin @('Public','Private')) { throw '復元対象ネットワークが不正です。 / Invalid network restore target.' }
                    Set-SetupNetwork $before[0] $before[0].Category
                }
                'Firewall' {
                    $before = @($State.Firewall | Where-Object Name -eq $touch.Key)
                    if ($before.Count -ne 1 -or $before[0].Group -notin @('@FirewallAPI.dll,-32752','@FirewallAPI.dll,-28502')) { throw '復元対象ルールが不正です。 / Invalid firewall restore target.' }
                    Set-SetupFirewallEnabled $before[0] $before[0].Enabled
                }
                'Service' {
                    $before = @($State.Services | Where-Object Name -eq $touch.Key)
                    if ($before.Count -ne 1) { throw '復元対象サービスを特定できません。 / Service restore target not found.' }
                    Restore-SetupService $before[0]
                }
                'Folder' {
                    if ($touch.Key -notin @('Desktop','Documents','Downloads','Pictures','Music','Videos','Favorites')) { throw '復元対象フォルダーが不正です。 / Invalid folder restore target.' }
                    $before = @($State.Folders | Where-Object Name -eq $touch.Key)
                    if ($before.Count -ne 1 -or $before[0].Exists) { throw '元から存在するフォルダーは削除しません。 / Pre-existing folders will not be deleted.' }
                    $folderPath = Join-Path $State.Identity.Profile $touch.Key
                    if (Test-Path -LiteralPath $folderPath) {
                        $item = Get-Item -LiteralPath $folderPath -Force
                        if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw '通常のフォルダーではないため保持します。 / Not an ordinary directory; keeping it.' }
                        if (@(Get-ChildItem -LiteralPath $folderPath -Force).Count -gt 0) { throw 'データが入っているためフォルダーを保持します。 / Folder contains data; keeping it.' }
                        # Nonrecursive deletion only; no content is ever removed.
                        [IO.Directory]::Delete($folderPath, $false)
                    }
                }
                default { throw '未知の復元対象です。 / Unknown restore target.' }
            }
        }
        catch { $status = '未復元'; $detail = $_.Exception.Message }
        [pscustomobject]@{ Item=($touch.Type + ': ' + $touch.Key); Status=$status; Detail=$detail }
    }
    foreach ($action in $State.ExternalActions) { [pscustomobject]@{ Item='外部処理 / External action'; Status='対象外'; Detail=$action } }
}

function Assert-SetupBackup {
    param([object]$State)
    if ($State.SchemaVersion -ne 1 -or $State.Complete -ne $true) { throw '未完了または未対応のバックアップです。 / Incomplete or unsupported backup.' }
    $identity = Get-SetupIdentity
    if ($State.Identity.Sid -ne $identity.Sid -or $State.Identity.MachineGuid -ne $identity.MachineGuid -or $State.Identity.Profile -ne $identity.Profile) { throw 'バックアップのPC・ユーザーが一致しません。 / Backup belongs to a different PC or user.' }
    $registryKeys = @((Get-SetupRegistryTargets).Key)
    $serviceNames = @()
    if (@($State.Touched | Where-Object Type -eq 'Service').Count -gt 0) { $serviceNames = @((Get-SetupServiceTargets).Name) }
    foreach ($touch in $State.Touched) {
        switch ($touch.Type) {
            'Registry' {
                if ($touch.Key -notin $registryKeys -or @($State.Registry | Where-Object Key -eq $touch.Key).Count -ne 1) { throw '不正なレジストリ復元対象です。 / Invalid registry restore target.' }
            }
            'Service' {
                $entry = @($State.Services | Where-Object Name -eq $touch.Key)
                if ($entry.Count -ne 1 -or $touch.Key -notin $serviceNames) { throw '不正なサービス復元対象です。 / Invalid service restore target.' }
                if ($entry[0].Direct -ne ($touch.Key -in @('fdPHost','FDResPub','SSDPSRV','upnphost')) -or $entry[0].Status -notin @('Running','Stopped')) { throw 'サービス情報が不正です。 / Invalid service information.' }
            }
            'Network' {
                $entry = @($State.Networks | Where-Object Key -eq $touch.Key)
                if ($entry.Count -ne 1 -or $entry[0].Category -notin @('Public','Private')) { throw '不正なネットワーク復元対象です。 / Invalid network restore target.' }
            }
            'Firewall' {
                $entry = @($State.Firewall | Where-Object Name -eq $touch.Key)
                if ($entry.Count -ne 1 -or $entry[0].Group -notin @('@FirewallAPI.dll,-32752','@FirewallAPI.dll,-28502') -or $entry[0].Profile -ne 'Private' -or $entry[0].Enabled -notin @('True','False')) { throw '不正な共有ルール復元対象です。 / Invalid sharing-rule restore target.' }
            }
            'Folder' {
                if ($touch.Key -notin @('Desktop','Documents','Downloads','Pictures','Music','Videos','Favorites') -or @($State.Folders | Where-Object Name -eq $touch.Key).Count -ne 1) { throw '不正なフォルダー復元対象です。 / Invalid folder restore target.' }
            }
            default { throw '不明な復元対象があります。 / Unknown restore target.' }
        }
    }
}

function Show-SetupSummary {
    param([object[]]$Results)
    $Results | Group-Object Status | Select-Object @{Name='結果 / Result';Expression={Get-SetupStatusLabel $_.Name}}, @{Name='件数 / Count';Expression={$_.Count}} | Format-Table -Wrap -AutoSize | Out-Host
    $Results | Where-Object { $_.Status -in @('失敗','未復元','対象外') } | Select-Object @{Name='項目 / Item';Expression={$_.Item}}, @{Name='結果 / Result';Expression={Get-SetupStatusLabel $_.Status}}, @{Name='詳細 / Details';Expression={$_.Detail}} | Format-List | Out-Host
}

function Get-SetupStatusLabel {
    param([string]$Status)
    # Keep stored status values stable so existing backups remain compatible.
    $labels = @{'成功'='成功 / Success'; 'スキップ'='スキップ / Skipped'; '失敗'='失敗 / Failed'; '未復元'='未復元 / Not restored'; '対象外'='対象外 / Outside restore scope'}
    if ($labels.ContainsKey($Status)) { return $labels[$Status] }
    return $Status
}

Export-ModuleMember -Function Get-SetupOptions, Read-SetupBoolean, Read-SetupChoices, Get-SetupIdentity, New-SetupBackup, Save-SetupState, Invoke-SetupApply, Invoke-SetupExternalActions, Restore-SetupState, Show-SetupSummary, Restart-SetupExplorer, Assert-SetupBackup, Test-SetupKnownFolderChange
