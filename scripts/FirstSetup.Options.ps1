# Data-only option definitions. Loaded by FirstSetup.psm1; no Windows settings are changed here.
function Get-SetupOptions {
    $rows = @(
        @('RestoreKnownFolders', '既知フォルダーをローカルへ戻す', 'Desktop・Documents等の参照先をユーザーフォルダーへ戻します。OneDriveの同期停止・ログアウトや実ファイルの移動はしません。先にOneDrive側のバックアップを停止してください。', $true, $true),
        @('UseClassicContextMenu', '従来の右クリックメニュー', 'Windows 11の右クリックメニューを従来形式にするレジストリを設定します。Windowsビルドにより効果が異なる場合があります。', $true, $true),
        @('ShowFileExtensions', '拡張子を表示', 'Explorerで.txtや.exeなどの拡張子を表示します。', $true, $true),
        @('ShowHiddenFiles', '隠しファイルを表示', '隠し属性のファイル・フォルダーをExplorerに表示します。', $true, $true),
        @('HideProtectedOperatingFiles', '保護されたOSファイルを非表示', '隠しファイルを表示していても、保護されたOSファイルは非表示にします。', $true, $true),
        @('OpenExplorerToThisPC', 'ExplorerをPCで開く', 'Explorer起動時の表示先をホームからPCへ設定します。', $true, $true),
        @('DisableSyncProviderNotifications', '同期プロバイダー通知を非表示', 'Explorer内の同期サービスに関する案内を抑制します。', $true, $true),
        @('DisableRecentFiles', '最近使ったファイルを非表示', 'Explorerホーム等の最近使ったファイル表示を抑制します。実ファイルは削除しません。', $true, $true),
        @('DisableFrequentFolders', '頻繁に使うフォルダーを非表示', 'Explorerホーム等の頻繁に使うフォルダー表示を抑制します。', $true, $true),
        @('DisableExplorerRecommendations', 'Explorerのおすすめを非表示', 'Explorerのおすすめ表示を抑制します。Windowsビルド依存の設定です。', $true, $true),
        @('SearchIconOnly', '検索をアイコンだけにする', 'タスクバーの検索表示を検索アイコンに設定します。', $true, $true),
        @('DisableTaskView', 'タスクビューボタンを非表示', 'タスクバーのタスクビューボタンを隠します。', $true, $true),
        @('DisableWidgets', 'ウィジェットボタンを非表示', 'タスクバーのウィジェットボタンを隠します。ウィジェット自体の削除ではありません。Windowsによって書き込みが拒否される場合は、設定 → 個人用設定 → タスクバー → ウィジェットから手動でオフにしてください。', $false, $true),
        @('ShowSecondsInClock', '時計に秒を表示', '対応するWindowsのタスクバー時計に秒を表示します。', $true, $true),
        @('DisableWindowsWelcomeExperience', 'Windowsのウェルカム案内を抑制', '更新後などに表示されるWindowsのウェルカム案内を抑制します。', $true, $true),
        @('DisableFinishSetupPrompt', 'セットアップ完了の催促を抑制', 'デバイスのセットアップを完了しましょう等の催促を抑制します。', $true, $true),
        @('DisableWindowsTips', 'Windowsのヒントを抑制', 'Windows利用時のヒント・提案を抑制します。', $true, $true),
        @('DisableFastStartup', '高速スタートアップを無効化', '高速スタートアップを無効にします。休止状態そのものは無効化しません。', $true, $false),
        @('EnableClipboardHistory', 'クリップボード履歴を有効化', 'Win+Vの履歴を有効にし、PC全体の履歴許可ポリシーも設定します。コピーした情報が履歴に残ります。', $true, $true),
        @('EnableLongPaths', 'Win32の長いパスを許可', '対応するアプリで長いパスを扱えるようにします。全アプリが対応するわけではありません。', $true, $false),
        @('SetActivePhysicalNetworksPrivate', '接続中の物理NICをPrivateへ', 'LAN/Wi-Fiの接続先を表示し、NICごとに追加確認します。信頼する宅内ネットワークだけを選んでください。ドメイン認証済みは変更しません。', $true, $false),
        @('EnableNetworkDiscovery', 'ネットワーク探索を許可', 'Private専用のローカルファイアウォールルールを有効にします。Public/Domainや複数プロファイル共用ルールは変更しません。', $true, $false),
        @('EnableFilePrinterSharing', 'ファイル・プリンター共有を許可', 'Private専用の共有ルールを有効にします。共有フォルダー自体は作りません。NASを利用するだけなら通常は不要です。', $true, $false),
        @('SetDiscoveryServicesAutomatic', '探索関連サービスを自動起動', 'ネットワーク探索も選んだ場合のみ、fdPHost・FDResPub・SSDPSRV・upnphostを自動起動にし、開始します。', $true, $false),
        @('DeliveryOptimizationLanOnly', '配信の最適化をLANモードへ', '既存スクリプトのConfigレジストリ方式でDODownloadMode=1を設定します。組織ポリシー等が優先される場合があります。', $true, $false),
        @('InstallWindowsTerminalViaWinget', '未導入のWindows Terminalを導入', '既定はFalse。Trueなら設定処理後に別途確認してWinGetで導入します。アプリの追加は設定バックアップの自動復元対象外です。', $false, $true),
        @('RestartExplorer', 'Explorerを再起動', '最後に現在のセッションのExplorerを再起動します。開いているウィンドウや作業状態は復元できません。', $true, $true)
    )
    $english = @{
        RestoreKnownFolders = @('Restore local known folders', 'Restore Desktop, Documents and other known-folder paths to the user profile. This does not stop OneDrive sync, sign out, or move files. Stop OneDrive folder backup first.')
        UseClassicContextMenu = @('Use the classic context menu', 'Set the registry entry for the classic Windows 11 context menu. Its effect may vary by Windows build.')
        ShowFileExtensions = @('Show file extensions', 'Show extensions such as .txt and .exe in File Explorer.')
        ShowHiddenFiles = @('Show hidden files', 'Show files and folders marked as hidden in File Explorer.')
        HideProtectedOperatingFiles = @('Hide protected OS files', 'Keep protected operating system files hidden even when ordinary hidden files are shown.')
        OpenExplorerToThisPC = @('Open File Explorer to This PC', 'Set the initial File Explorer view to This PC instead of Home.')
        DisableSyncProviderNotifications = @('Hide sync provider notifications', 'Suppress sync service notifications inside File Explorer.')
        DisableRecentFiles = @('Hide recent files', 'Hide recent-file listings in File Explorer. This does not delete files.')
        DisableFrequentFolders = @('Hide frequent folders', 'Hide frequently used folder listings in File Explorer.')
        DisableExplorerRecommendations = @('Hide Explorer recommendations', 'Suppress recommendations in File Explorer. This setting depends on the Windows build.')
        SearchIconOnly = @('Use the search icon only', 'Set taskbar search to display an icon instead of a search box.')
        DisableTaskView = @('Hide the Task View button', 'Hide the Task View button on the taskbar.')
        DisableWidgets = @('Hide the Widgets button', 'Hide the Widgets taskbar button. This does not uninstall Widgets. If Windows denies the write, turn it off manually in Settings > Personalization > Taskbar > Widgets.')
        ShowSecondsInClock = @('Show seconds in the clock', 'Show seconds in the taskbar clock on supported Windows builds.')
        DisableWindowsWelcomeExperience = @('Suppress the Windows welcome experience', 'Suppress welcome screens shown after updates and similar events.')
        DisableFinishSetupPrompt = @('Suppress finish-setup reminders', 'Suppress reminders to finish setting up this device.')
        DisableWindowsTips = @('Suppress Windows tips', 'Suppress tips and suggestions while using Windows.')
        DisableFastStartup = @('Disable Fast Startup', 'Disable Fast Startup without disabling hibernation itself.')
        EnableClipboardHistory = @('Enable clipboard history', 'Enable Win+V history and the machine-wide policy allowing it. Copied information may remain in history.')
        EnableLongPaths = @('Enable Win32 long paths', 'Allow long paths in compatible applications. Not every application supports this feature.')
        SetActivePhysicalNetworksPrivate = @('Set active physical networks to Private', 'Show each LAN/Wi-Fi connection and confirm it separately. Select only trusted home networks. Domain-authenticated connections are unchanged.')
        EnableNetworkDiscovery = @('Enable network discovery', 'Enable local firewall rules dedicated to the Private profile. Public, Domain and shared-profile rules remain unchanged.')
        EnableFilePrinterSharing = @('Enable file and printer sharing', 'Enable Private-only sharing rules. This does not create shared folders and is usually unnecessary just to access a NAS.')
        SetDiscoveryServicesAutomatic = @('Start discovery services automatically', 'Only when discovery is also selected, set fdPHost, FDResPub, SSDPSRV and upnphost to automatic startup and start them.')
        DeliveryOptimizationLanOnly = @('Set Delivery Optimization to LAN mode', 'Set DODownloadMode=1 using the existing Config registry method. Organization policies may take precedence.')
        InstallWindowsTerminalViaWinget = @('Install Windows Terminal if missing', 'Default: False. When True, separately confirm installation through WinGet after setup. Application installation is not automatically undone by settings restore.')
        RestartExplorer = @('Restart File Explorer', 'Restart Explorer in the current session at the end. Open windows and work in progress cannot be restored.')
    }
    foreach ($row in $rows) {
        [pscustomobject]@{ Id=$row[0]; Title=($row[1] + ' / ' + $english[$row[0]][0]); Description=($row[2] + "`n" + $english[$row[0]][1]); Default=[bool]$row[3]; UserSetting=[bool]$row[4] }
    }
}

function Get-SetupRegistryTargets {
    $root = 'Software\Microsoft\Windows\CurrentVersion\Explorer'
    $rows = @(
        @('UseClassicContextMenu','HKCU','Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32','','String',''),
        @('ShowFileExtensions','HKCU',"$root\Advanced",'HideFileExt','DWord',0),
        @('ShowHiddenFiles','HKCU',"$root\Advanced",'Hidden','DWord',1),
        @('HideProtectedOperatingFiles','HKCU',"$root\Advanced",'ShowSuperHidden','DWord',0),
        @('OpenExplorerToThisPC','HKCU',"$root\Advanced",'LaunchTo','DWord',1),
        @('DisableSyncProviderNotifications','HKCU',"$root\Advanced",'ShowSyncProviderNotifications','DWord',0),
        @('DisableRecentFiles','HKCU',$root,'ShowRecent','DWord',0),
        @('DisableFrequentFolders','HKCU',$root,'ShowFrequent','DWord',0),
        @('DisableExplorerRecommendations','HKCU',$root,'ShowRecommendations','DWord',0),
        @('SearchIconOnly','HKCU','Software\Microsoft\Windows\CurrentVersion\Search','SearchboxTaskbarMode','DWord',1),
        @('DisableTaskView','HKCU',"$root\Advanced",'ShowTaskViewButton','DWord',0),
        @('DisableWidgets','HKCU',"$root\Advanced",'TaskbarDa','DWord',0),
        @('ShowSecondsInClock','HKCU',"$root\Advanced",'ShowSecondsInSystemClock','DWord',1),
        @('DisableWindowsWelcomeExperience','HKCU','Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager','SubscribedContent-310093Enabled','DWord',0),
        @('DisableFinishSetupPrompt','HKCU','Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement','ScoobeSystemSettingEnabled','DWord',0),
        @('DisableWindowsTips','HKCU','Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager','SubscribedContent-338389Enabled','DWord',0),
        @('DisableFastStartup','HKLM','SYSTEM\CurrentControlSet\Control\Session Manager\Power','HiberbootEnabled','DWord',0),
        @('EnableClipboardHistory','HKCU','Software\Microsoft\Clipboard','EnableClipboardHistory','DWord',1),
        @('EnableClipboardHistory','HKLM','SOFTWARE\Policies\Microsoft\Windows\System','AllowClipboardHistory','DWord',1),
        @('EnableLongPaths','HKLM','SYSTEM\CurrentControlSet\Control\FileSystem','LongPathsEnabled','DWord',1),
        @('DeliveryOptimizationLanOnly','HKLM','SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config','DODownloadMode','DWord',1)
    )
    $folders = [ordered]@{ Desktop='Desktop'; Personal='Documents'; 'My Pictures'='Pictures'; 'My Music'='Music'; 'My Video'='Videos'; Favorites='Favorites'; '{374DE290-123F-4565-9164-39C4925E467B}'='Downloads' }
    foreach ($entry in $folders.GetEnumerator()) {
        $rows += ,@('RestoreKnownFolders','HKCU',"$root\User Shell Folders",$entry.Key,'ExpandString',('%USERPROFILE%\' + $entry.Value))
    }
    foreach ($row in $rows) {
        [pscustomobject]@{ Option=$row[0]; Hive=$row[1]; Path=$row[2]; Name=$row[3]; Kind=$row[4]; Value=$row[5]; Key=($row[1..3] -join '|') }
    }
}
