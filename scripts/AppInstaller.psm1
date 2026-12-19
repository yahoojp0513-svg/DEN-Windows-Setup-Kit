#requires -Version 5.1
Set-StrictMode -Version Latest

function Read-AppCatalog {
    param([Parameter(Mandatory)][string]$Path)
    $catalog = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    if ($null -eq $catalog -or $null -eq $catalog.PSObject.Properties['SchemaVersion'] -or $catalog.SchemaVersion -ne 1) {
        throw '台帳のSchemaVersionは1が必要です。 / Catalog SchemaVersion must be 1.'
    }
    if ($null -eq $catalog.PSObject.Properties['Applications'] -or $catalog.Applications -isnot [array] -or $catalog.Applications.Count -eq 0) {
        throw 'Applicationsには1件以上の配列が必要です。 / Applications must be a nonempty array.'
    }
    $issues = New-Object 'System.Collections.Generic.List[string]'
    $seen = @{}
    $row = 0
    foreach ($app in $catalog.Applications) {
        $row++
        if ($null -eq $app) { $issues.Add("Applications[$row]: 空の項目です。 / Empty entry."); continue }
        foreach ($field in @('Name', 'Category', 'Source', 'Id')) {
            $property = $app.PSObject.Properties[$field]
            if ($null -eq $property -or $property.Value -isnot [string] -or [string]::IsNullOrWhiteSpace($property.Value)) {
                $issues.Add("Applications[$row]: $field は空でない文字列が必要です。 / A nonempty string is required.")
            }
        }
        if ($null -eq $app.PSObject.Properties['IncludeInBulk'] -or $app.IncludeInBulk -isnot [bool]) {
            $issues.Add("Applications[$row]: IncludeInBulkはtrue/falseが必要です。 / IncludeInBulk must be a boolean.")
        }
        if ($null -eq $app.PSObject.Properties['Notes'] -or $app.Notes -isnot [array]) {
            $issues.Add("Applications[$row]: Notesは文字列の配列が必要です。 / Notes must be an array of strings.")
        }
        elseif (@($app.Notes | Where-Object { $_ -isnot [string] }).Count -gt 0) {
            $issues.Add("Applications[$row]: Notesには文字列のみ指定できます。 / Notes may contain strings only.")
        }
        if ($null -ne $app.PSObject.Properties['Source'] -and $null -ne $app.PSObject.Properties['Id']) {
            if ($app.Source -cnotin @('winget', 'msstore')) { $issues.Add("Applications[$row]: 未対応ソース / Unsupported source '$($app.Source)'") }
            # IDs are data, never executable command strings. Reject options/quotes/whitespace.
            if ($app.Id -isnot [string] -or $app.Id -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._+-]*$') {
                $issues.Add("Applications[$row]: 不正なID / Invalid ID '$($app.Id)'")
            }
            $key = '{0}|{1}' -f $app.Source, $app.Id
            if ($seen.ContainsKey($key)) { $issues.Add("Applications[$row]: $key は項目$($seen[$key])と重複しています。 / Duplicate source and ID.") }
            else { $seen[$key] = $row }
        }
    }
    if ($issues.Count -gt 0) { throw ("台帳を修正してください（番号は1始まりの項目順）。 / Fix the catalog before installation (entry numbers start at 1).`n" + ($issues -join "`n")) }
    $catalog.Applications
}

function Get-AppCategories {
    param([object[]]$Apps)
    $Apps | Select-Object -ExpandProperty Category -Unique
}

function Read-MenuNumber {
    param([string]$Prompt, [int]$Maximum)
    while ($true) {
        $answer = Read-Host $Prompt
        $number = 0
        if ([int]::TryParse($answer, [ref]$number) -and $number -ge 0 -and $number -le $Maximum) { return $number }
        Write-Host "0～$Maximum の番号を入力してください。 / Enter a number from 0 to $Maximum." -ForegroundColor Yellow
    }
}

function Invoke-AppWinget {
    param([string]$Executable, [string[]]$Arguments)
    # Inherit the console directly: piping native output decodes text and breaks
    # carriage-return/VT progress updates. WinGet also owns agreement prompts.
    # Start-Process joins ArgumentList; quote each Windows argv value explicitly.
    $quotedArguments = foreach ($argument in $Arguments) {
        '"' + (($argument -replace '(\\*)"', '$1$1\"') -replace '(\\+)$', '$1$1') + '"'
    }
    $process = Start-Process -FilePath $Executable -ArgumentList $quotedArguments -NoNewWindow -Wait -PassThru -ErrorAction Stop
    return [int]$process.ExitCode
}

function Get-AppExitStatus {
    param([int]$Code)
    $hex = '{0:X8}' -f ([long]$Code -band 4294967295L)
    switch ($hex) {
        '00000000' { return '成功' }
        '8A150061' { return '導入済み・スキップ' }
        '8A15002B' { return '変更なし・スキップ' }
        '800704C7' { return 'キャンセル' }
        '80004004' { return 'キャンセル' }
        '8A150005' { return 'キャンセル' }
        '8A150077' { return 'キャンセル' }
        '8A150041' { return '規約未同意・キャンセル' }
        '8A150046' { return '規約未同意・キャンセル' }
        default { return '失敗' }
    }
}

function Get-AppStatusLabel {
    param([string]$Status)
    # Translate display labels only; preserve recorded codes and status values.
    $labels = @{
        '成功'='成功 / Success'; '失敗'='失敗 / Failed'; 'キャンセル'='キャンセル / Cancelled'
        '導入済み・スキップ'='導入済み・スキップ / Already installed; skipped'
        '変更なし・スキップ'='変更なし・スキップ / No change; skipped'
        '規約未同意・キャンセル'='規約未同意・キャンセル / Agreements declined; cancelled'
    }
    if ($labels.ContainsKey($Status)) { return $labels[$Status] }
    return $Status
}

function Invoke-SelectedApp {
    param([object]$App, [string]$Executable)
    $result = [ordered]@{
        Time = (Get-Date).ToString('o'); Name = $App.Name; Source = $App.Source
        Id = $App.Id; Stage = '確認'; Status = 'キャンセル'; ExitCode = $null
    }
    Write-Host ("`n{0} [{1}] {2}" -f $App.Name, $App.Source, $App.Id) -ForegroundColor Cyan
    foreach ($note in $App.Notes) { Write-Host "注意 / Note: $note" -ForegroundColor Yellow }
    if (-not $App.IncludeInBulk) { Write-Host '一括対象外の候補です。今回の個別選択では導入できます。 / Excluded from bulk installs, but available for this individual selection.' -ForegroundColor Yellow }
    Write-Host 'WinGetの詳細情報を表示します。発行元・製品名も確認してください。 / Review WinGet package details, including publisher and product name.'
    $arguments = @('show', '--id', $App.Id, '--exact', '--source', $App.Source)
    $code = Invoke-AppWinget -Executable $Executable -Arguments $arguments
    if ($code -ne 0) {
        $result.Stage = '詳細取得'; $result.ExitCode = $code
        $result.Status = Get-AppExitStatus $code
        # Skip-only codes cannot establish that show succeeded.
        if ($result.Status -like '*スキップ*') { $result.Status = '失敗' }
        return [pscustomobject]$result
    }
    $answer = Read-Host 'このアプリをインストールしますか？ / Install this app? [y/N]'
    if ($answer.Trim() -notmatch '^(?i:y|yes)$') { return [pscustomobject]$result }
    $result.Stage = 'インストール'
    $arguments = @('install', '--id', $App.Id, '--exact', '--source', $App.Source, '--no-upgrade')
    $code = Invoke-AppWinget -Executable $Executable -Arguments $arguments
    $result.ExitCode = $code
    $result.Status = Get-AppExitStatus $code
    return [pscustomobject]$result
}

function Start-AppSelection {
    param([object[]]$Apps)
    $winget = Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue
    if ($null -eq $winget) { throw 'WinGetが見つかりません。Microsoft Storeの「アプリ インストーラー」を確認してください。 / WinGet not found. Check App Installer in Microsoft Store.' }
    # Logs go to this user's local profile so read-only USB media can also be used.
    $logDir = Join-Path $env:LOCALAPPDATA 'DEN-PC-Setup-Toolkit\Logs'
    New-Item -ItemType Directory -Path $logDir -Force -ErrorAction Stop | Out-Null
    $logPath = Join-Path $logDir ('Apps-{0}-{1}.jsonl' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), ([guid]::NewGuid().ToString('N').Substring(0,8)))
    $results = New-Object 'System.Collections.Generic.List[object]'
    $categories = @(Get-AppCategories $Apps)
    Write-Host '=== DEN-PC Setup Toolkit / アプリ選択導入 / Select apps to install ===' -ForegroundColor Cyan
    Write-Host "結果ログ / Results log: $logPath"
    Write-Host '規約の同意・認証・必要な管理者権限はWinGetやインストーラーの画面に従ってください。 / Follow WinGet or installer prompts for agreements, sign-in and administrator privileges.'
    while ($true) {
        Write-Host "`nカテゴリ / Categories（0: 終了 / Exit）"
        for ($i = 0; $i -lt $categories.Count; $i++) { Write-Host ('{0}. {1}' -f ($i + 1), $categories[$i]) }
        $categoryNumber = Read-MenuNumber 'カテゴリ番号 / Category number' $categories.Count
        if ($categoryNumber -eq 0) { break }
        $selectedCategory = $categories[$categoryNumber - 1]
        $choices = @($Apps | Where-Object { $_.Category -eq $selectedCategory })
        while ($true) {
            Write-Host "`n$selectedCategory （0: カテゴリに戻る / Back to categories）"
            for ($i = 0; $i -lt $choices.Count; $i++) {
                Write-Host ('{0}. {1} [{2}]' -f ($i + 1), $choices[$i].Name, $choices[$i].Source)
            }
            $appNumber = Read-MenuNumber 'アプリ番号 / App number' $choices.Count
            if ($appNumber -eq 0) { break }
            $app = $choices[$appNumber - 1]
            # Write intent before invoking WinGet, preserving evidence even if interrupted.
            [pscustomobject]@{ Time=(Get-Date).ToString('o'); Name=$app.Name; Source=$app.Source; Id=$app.Id; Stage='開始'; Status='選択'; ExitCode=$null } |
                ConvertTo-Json -Compress | Add-Content -LiteralPath $logPath -Encoding UTF8 -ErrorAction Stop
            try { $result = Invoke-SelectedApp -App $app -Executable $winget.Source }
            catch {
                $result = [pscustomobject]@{ Time=(Get-Date).ToString('o'); Name=$app.Name; Source=$app.Source; Id=$app.Id; Stage='実行'; Status='失敗'; ExitCode=$null; Error=$_.Exception.Message }
                Write-Warning $_.Exception.Message
            }
            $results.Add($result)
            $result | ConvertTo-Json -Compress | Add-Content -LiteralPath $logPath -Encoding UTF8 -ErrorAction Stop
            Write-Host ('結果 / Result: {0} | 終了コード / Exit code: {1}' -f (Get-AppStatusLabel $result.Status), $result.ExitCode)
        }
    }
    if ($results.Count -gt 0) {
        $results | Select-Object @{Name='アプリ / App';Expression={$_.Name}}, @{Name='ソース / Source';Expression={$_.Source}}, @{Name='結果 / Result';Expression={Get-AppStatusLabel $_.Status}}, @{Name='終了コード / Exit code';Expression={$_.ExitCode}} | Format-Table -Wrap -AutoSize | Out-Host
        Write-Host "結果ログ / Results log: $logPath"
    }
    else { Write-Host 'インストール対象は選択されませんでした。 / No application was selected.' }
    if (@($results | Where-Object Status -eq '失敗').Count -gt 0) { return 1 }
    if (@($results | Where-Object { $_.Status -like '*キャンセル*' }).Count -gt 0) { return 2 }
    return 0
}

Export-ModuleMember -Function Read-AppCatalog, Get-AppCategories, Start-AppSelection
