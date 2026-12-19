#requires -Version 5.1
Set-StrictMode -Version Latest
Import-Module (Join-Path $PSScriptRoot 'AppInstaller.psm1')

function Get-CatalogFiles {
    param([string]$Directory = (Join-Path $PSScriptRoot '..\config'))
    $standard = Join-Path $Directory 'PC-Setup-Applications.catalog.json'
    if (Test-Path -LiteralPath $standard -PathType Leaf) { Get-Item -LiteralPath $standard }
    Get-ChildItem -LiteralPath $Directory -Filter '*.json' -File -ErrorAction Stop |
        Where-Object Name -ne 'PC-Setup-Applications.catalog.json' | Sort-Object Name
    $profiles = Join-Path $Directory 'profiles'
    if (Test-Path -LiteralPath $profiles -PathType Container) {
        Get-ChildItem -LiteralPath $profiles -Filter '*.json' -File | Sort-Object Name
    }
}

function Read-CatalogNumber {
    param([string]$Prompt, [int]$Maximum, [int]$Default = -1)
    while ($true) {
        $answer = (Read-Host $Prompt).Trim()
        if ($answer -eq '' -and $Default -ge 0) { return $Default }
        $number = 0
        if ([int]::TryParse($answer, [ref]$number) -and $number -ge 0 -and $number -le $Maximum) { return $number }
        Write-Host "0～$Maximum を入力 / Enter 0 through $Maximum" -ForegroundColor Yellow
    }
}

function Select-AppCatalogPath {
    param([string]$Directory = (Join-Path $PSScriptRoot '..\config'))
    $files = @(Get-CatalogFiles $Directory)
    if ($files.Count -eq 0) { throw '台帳がありません。 / No catalogs found.' }
    Write-Host "`n台帳を選択 / Select a catalog (0: 戻る / Back)" -ForegroundColor Cyan
    for ($i = 0; $i -lt $files.Count; $i++) { Write-Host ("{0}. {1}" -f ($i + 1), $files[$i].FullName) }
    $number = Read-CatalogNumber '番号（Enter: 1） / Number (Enter: 1)' $files.Count 1
    if ($number -eq 0) { return $null }
    return $files[$number - 1].FullName
}

function Get-ProfileCatalogPath {
    param([Parameter(Mandatory)][string]$Name, [string]$Directory = (Join-Path $PSScriptRoot '..\config\profiles'))
    $nameOnly = $Name.Trim()
    if ($nameOnly.EndsWith('.json', [StringComparison]::OrdinalIgnoreCase)) { $nameOnly = $nameOnly.Substring(0, $nameOnly.Length - 5) }
    # A filename only, not a path; reject Windows device names and ambiguous endings.
    if ($nameOnly -notmatch '^[\p{L}\p{N}_-][\p{L}\p{N} _.-]*$' -or
        $nameOnly -match '[. ]$' -or $nameOnly.Length -gt 100 -or
        $nameOnly -match '^(CON|PRN|AUX|NUL|COM[0-9¹²³]|LPT[0-9¹²³])(?:\.|$)') {
        throw 'ファイル名には文字・数字・空白・_・-・.を使用し、パスや予約名は指定しないでください。 / Use a filename, not a path or reserved device name.'
    }
    return Join-Path $Directory ($nameOnly + '.json')
}

function Save-AppCatalog {
    param(
        [Parameter(Mandatory)]$Catalog,
        [Parameter(Mandatory)][string]$Path,
        [string]$ExpectedHash
    )
    $destination = [IO.Path]::GetFullPath($Path)
    if ([IO.Path]::GetExtension($destination) -ine '.json') { throw 'JSONファイルを指定してください。 / Use a JSON file.' }
    $directory = [IO.Path]::GetDirectoryName($destination)
    [IO.Directory]::CreateDirectory($directory) | Out-Null
    $temporary = Join-Path $directory ('.catalog-' + [guid]::NewGuid().ToString('N') + '.tmp')
    $backup = $null
    try {
        # Serialize the whole document, including metadata and unknown fields.
        $document = ConvertFrom-Json (ConvertTo-Json -InputObject $Catalog -Depth 100 -ErrorAction Stop)
        $document | Add-Member -NotePropertyName UpdatedDate -NotePropertyValue (Get-Date -Format 'yyyy-MM-dd') -Force
        $json = ConvertTo-Json -InputObject $document -Depth 100 -ErrorAction Stop
        [IO.File]::WriteAllText($temporary, $json + [Environment]::NewLine, [Text.UTF8Encoding]::new($true))
        $null = @(Read-AppCatalog $temporary)
        if (Test-Path -LiteralPath $destination) {
            if ([string]::IsNullOrWhiteSpace($ExpectedHash) -or
                (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash -ne $ExpectedHash) {
                throw '保存先が既存または変更されています。再読み込みしてから上書きしてください。 / Destination exists or changed; reload before overwriting.'
            }
            $backupDirectory = Join-Path $directory 'backups'
            [IO.Directory]::CreateDirectory($backupDirectory) | Out-Null
            $backup = Join-Path $backupDirectory ([IO.Path]::GetFileName($destination) + '.' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.' + [guid]::NewGuid().ToString('N') + '.bak')
            # Replace atomically with the original bytes retained as a backup.
            # No delete-and-write fallback if the filesystem cannot do this safely.
            [IO.File]::Replace($temporary, $destination, $backup)
        }
        else {
            if (-not [string]::IsNullOrWhiteSpace($ExpectedHash)) { throw '元のファイルがありません。 / Original file no longer exists.' }
            [IO.File]::Move($temporary, $destination)
        }
        return [pscustomobject]@{ Path=$destination; Backup=$backup; Hash=(Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash }
    }
    finally {
        if ([IO.File]::Exists($temporary)) { [IO.File]::Delete($temporary) }
    }
}

function Read-CatalogText {
    param([string]$Prompt, [string]$Current, [string]$Pattern = '.+')
    while ($true) {
        $value = (Read-Host ("{0} [{1}] (Enter: 維持 / Keep)" -f $Prompt, $Current)).Trim()
        if ($value -eq '') { $value = $Current }
        if (-not [string]::IsNullOrWhiteSpace($value) -and $value -match $Pattern) { return $value }
        Write-Host '入力が空または不正です。 / Empty or invalid value.' -ForegroundColor Yellow
    }
}

function Read-CatalogEntry {
    param($App, [object[]]$Apps)
    if ($null -eq $App) {
        $name = (Read-Host '表示名（空で追加取消） / Name (empty: cancel addition)').Trim()
        if ($name -eq '') { return $null }
        $entry = [pscustomobject]@{ Name=$name; Category=''; Source='winget'; Id=''; IncludeInBulk=$false; Notes=@() }
    }
    else {
        $entry = ConvertFrom-Json (ConvertTo-Json -InputObject $App -Depth 100)
        $entry.Name = Read-CatalogText '表示名 / Name' $entry.Name
    }
    $categories = @(Get-AppCategories $Apps)
    Write-Host ("分類 / Category: {0}" -f $entry.Category)
    Write-Host '0. 新しいカテゴリを入力 / Enter a new category'
    for ($i=0; $i -lt $categories.Count; $i++) { Write-Host ("{0}. {1}" -f ($i+1), $categories[$i]) }
    $defaultCategory = [array]::IndexOf($categories, $entry.Category) + 1
    $choice = Read-CatalogNumber '分類番号（Enter: 現在の分類、新規時は0） / Category number (Enter: current or 0)' $categories.Count $defaultCategory
    if ($choice -eq 0) { $entry.Category = Read-CatalogText '分類名 / Category name' $entry.Category }
    else { $entry.Category = $categories[$choice-1] }
    Write-Host '1. winget   2. msstore'
    $defaultSource = if ($entry.Source -eq 'msstore') { 2 } else { 1 }
    do { $source = Read-CatalogNumber 'ソース（Enter: 現在値） / Source (Enter: current)' 2 $defaultSource } while ($source -eq 0)
    $entry.Source = if ($source -eq 1) { 'winget' } else { 'msstore' }
    $entry.Id = Read-CatalogText 'パッケージID / Package ID' $entry.Id '^[A-Za-z0-9][A-Za-z0-9._+-]*$'
    while ($true) {
        $bulk = (Read-Host "一括対象（現在: $($entry.IncludeInBulk)、Y/N、Enter: 維持） / Include in bulk (Y/N, Enter: keep)").Trim()
        if ($bulk -eq '') { break }
        if ($bulk -match '^(y|yes|true|1)$') { $entry.IncludeInBulk = $true; break }
        if ($bulk -match '^(n|no|false|0)$') { $entry.IncludeInBulk = $false; break }
    }
    Write-Host '注意事項 / Notes:'
    foreach ($note in $entry.Notes) { Write-Host "  $note" }
    $notesChoice = Read-CatalogNumber '注意事項: 1 維持 / Keep, 2 入れ替え / Replace, 3 消去 / Clear (Enter: 1)' 3 1
    if ($notesChoice -eq 2) {
        $notes = @()
        while ($true) {
            $note = Read-Host '注意事項を1行入力（空で終了） / One note per line (empty: finish)'
            if ($note -eq '') { break }
            $notes += $note
        }
        $entry.Notes = @($notes)
    }
    elseif ($notesChoice -eq 3) { $entry.Notes = @() }
    return $entry
}

function Start-CatalogEditor {
    param([string]$Path, [string]$ProfilesDirectory = (Join-Path $PSScriptRoot '..\config\profiles'))
    $null = @(Read-AppCatalog $Path)
    $hash = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
    $catalog = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    $dirty = $false
    while ($true) {
        Write-Host "`n編集中 / Editing: $Path (未保存 / Unsaved: $dirty)" -ForegroundColor Cyan
        for ($i=0; $i -lt $catalog.Applications.Count; $i++) {
            $app = $catalog.Applications[$i]
            Write-Host ("{0}. [{1}] {2} ({3}: {4})" -f ($i+1), $app.Category, $app.Name, $app.Source, $app.Id)
        }
        Write-Host '1. 追加 / Add   2. 編集 / Edit   3. 削除 / Remove'
        Write-Host '4. 個人用に別名保存（既定） / Save as profile (default)   5. 現在の台帳を上書き / Overwrite current   0. 戻る / Back'
        $action = Read-CatalogNumber '操作（Enter: 4） / Action (Enter: 4)' 5 4
        try {
            if ($action -eq 0) {
                if (-not $dirty -or (Read-Host '未保存の変更を破棄？ Y/N（Enter: N） / Discard unsaved changes?') -match '^(y|yes)$') { return }
                continue
            }
            if ($action -in 1,2,3) {
                $index = -1
                if ($action -ne 1) {
                    $number = Read-CatalogNumber 'アプリ番号（0: 取消） / App number (0: cancel)' $catalog.Applications.Count
                    if ($number -eq 0) { continue }
                    $index = $number - 1
                }
                if ($action -eq 3) {
                    if ((Read-Host "削除 / Remove '$($catalog.Applications[$index].Name)'? Y/N (Enter: N)") -notmatch '^(y|yes)$') { continue }
                    $catalog.Applications = @(for ($i=0; $i -lt $catalog.Applications.Count; $i++) { if ($i -ne $index) { $catalog.Applications[$i] } })
                }
                else {
                    $existing = if ($index -ge 0) { $catalog.Applications[$index] } else { $null }
                    $entry = Read-CatalogEntry $existing $catalog.Applications
                    if ($null -eq $entry) { continue }
                    for ($i=0; $i -lt $catalog.Applications.Count; $i++) {
                        if ($i -ne $index -and $catalog.Applications[$i].Source -eq $entry.Source -and $catalog.Applications[$i].Id -eq $entry.Id) {
                            throw "項目 $($i+1) とソース・IDが重複しています。 / Duplicate source and ID."
                        }
                    }
                    if ($index -lt 0) { $catalog.Applications = @($catalog.Applications) + @($entry) }
                    else { $catalog.Applications[$index] = $entry }
                }
                $dirty = $true
                continue
            }
            $destination = $Path
            $expectedHash = $hash
            if ($action -eq 4) {
                $name = Read-Host '個人用ファイル名（例: sochan-desktop、空で取消） / Profile filename (empty: cancel)'
                if ([string]::IsNullOrWhiteSpace($name)) { continue }
                $destination = Get-ProfileCatalogPath $name $ProfilesDirectory
                $expectedHash = $null
                if (Test-Path -LiteralPath $destination) { throw '同名の台帳があります。別名を選ぶか、その台帳を開いて編集してください。 / Filename exists; choose another name or open that catalog.' }
            }
            elseif ((Read-Host "上書き前にバックアップを保存します。上書き / Back up and overwrite '$Path'? Y/N (Enter: N)") -notmatch '^(y|yes)$') { continue }
            $saved = Save-AppCatalog -Catalog $catalog -Path $destination -ExpectedHash $expectedHash
            $Path = $saved.Path
            $hash = $saved.Hash
            $dirty = $false
            Write-Host "保存済み / Saved: $Path" -ForegroundColor Green
            if ($saved.Backup) { Write-Host "バックアップ / Backup: $($saved.Backup)" }
        }
        catch { Write-Host $_.Exception.Message -ForegroundColor Yellow }
    }
}

Export-ModuleMember -Function Get-CatalogFiles, Select-AppCatalogPath, Get-ProfileCatalogPath, Save-AppCatalog, Start-CatalogEditor
