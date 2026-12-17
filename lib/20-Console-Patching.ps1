# =====================================================================
#  20-Console-Patching.ps1  -  THE O/S PATCHING CONSOLE (tab 1)
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  Everything the version 1 window did, in its own file:
#    - the server grid with one column per patch file (Get-PatchVerdict)
#    - the patch list, PATCH IT!, Reboot, Test WinRM, credentials, log
#  plus, new in version 2:
#    - the Inventory collector: products from the Uninstall registry keys,
#      roles and features, .NET Framework and runtimes, SQL Server instances,
#      Exchange, services, processes and scheduled tasks (shared with Health)
#    - the Software grid: every product on every server with a currency
#      verdict (Current / Behind / Stale / Ageing / End of life / Unknown) from
#      data\known-apps.psd1 and from the fleet itself
#    - "Roles" and "Software behind" columns, and the Report button
# =====================================================================

# ---------------------------------------------------------------------
#  REVIEW RECORD  -  20-Console-Patching.ps1  (new file in version 2)
# ---------------------------------------------------------------------
#  Grid, verdict, install and reboot code moved from 07-Gui.ps1 unchanged.
#  New: RemoteInventoryScript, Get-ServerInventory, software currency, report.
#  Full code review of version 2.4, 2026-12-03 (CR21, see CODE-REVIEW.md).  Changed here: CR21-06 PATCH IT! and
#  Reboot (ticked) say what they changed when they give the update locks back; CR21-27 an update history the server
#  counts and hands back without titles is said as that on the server's page; with CR21-29 the Help row of "Blocked:
#  installing" asks for a reboot only where the first update needs one.
#  Version 2.5: one Accounts... button opens the Accounts window - the administrator's accounts with what each is
#  for, the group files with the accounts their servers are asked with and the servers that wait, and the Assign
#  window (group files, domains, servers by name - ticked, or typed: Resolve-AccountAssignServer - and every other
#  server).  An account is asked for in the account window of the toolkit (New-AccountPromptForm: in front of the
#  window that asked, the password never a text of PowerShell).  The toolbar ends at 1415 px.
#  2026-12-16 (CR44, see CODE-REVIEW.md): the line on top of the account window takes the height the label itself
#  wants for its text.
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : ________cf______________________   Date : __30-10-2026____________
#  Verdict    : [x] Approved   [ ] Approved with comments   [ ] Changes required
#  Comments   :
#    -
# =====================================================================

function Get-ShortOsName {
    # "Microsoft Windows Server 2022 Standard" -> "2022 Std"
    param([string]$Caption)
    if (-not $Caption) { return '' }
    $year = ''
    if ($Caption -match '(20\d\d)') { $year = $Matches[1] }
    $edition = ''
    if ($Caption -match 'Datacenter') { $edition = 'DC' } elseif ($Caption -match 'Standard') { $edition = 'Std' }
    return ("$year $edition").Trim()
}

function Get-PatchCellText {
    # What to show in a KB column for one server.  The decision is Get-PatchVerdict (04-Patches.ps1),
    # the SAME function the install plan uses, so the grid can never promise what the plan refuses.
    param($Status, $Patch, [string]$Server = '')
    return (Get-PatchVerdict -Status $Status -Patch $Patch -Server $Server).Cell
}

function Get-CheckedServers {
    return @(Get-GridChecked -Grid $script:Gui['ServerList'])
}

function Get-CheckedPatches {
    $list = $script:Gui['PatchList']
    $picked = @()
    for ($i = 0; $i -lt $list.Items.Count; $i++) {
        if ($list.GetItemChecked($i)) { $picked += $script:Patches[$i] }
    }
    return $picked
}

function Update-PatchList {
    $list = $script:Gui['PatchList']
    # ticks are kept by file path across repaints (any button repaints)
    $keep = @{}; $old = @($script:Gui['PatchListPaths'])
    for ($i = 0; $i -lt $list.Items.Count -and $i -lt $old.Count; $i++) { if ($list.GetItemChecked($i)) { $keep[[string]$old[$i]] = $true } }
    $list.Items.Clear()
    $paths = @()
    foreach ($p in $script:Patches) {
        # short and scannable: "KB5126655  Windows  584.6 MB  Server 2022"; the grid column and the details window carry the rest
        $line = '{0}  {1}  {2} MB' -f $p.KB, $p.PatchType, $p.SizeMB
        # a .NET rollup: ".NET 4.8  Server 2022" (the build read from inside its cab), or ".NET 4.8 (windows10.0 line)" when it was not
        if ($p.PSObject.Properties['DotNetLine'] -and $p.DotNetLine) { $line += '  .NET ' + $p.DotNetLine }
        if ($p.TargetBuild -gt 0 -or ($p.PSObject.Properties['TargetBuilds'] -and @($p.TargetBuilds).Count -gt 0)) { $line += '  ' + $p.TargetOs }
        elseif ($p.PSObject.Properties['OsFamily'] -and $p.OsFamily) { $line += ' (' + $p.OsFamily + ' line)' }
        elseif ($p.OsLine) { $line += '  ' + $p.OsLine + ' ?' } else { $line += '  OS unknown' }
        if ($p.Type -ne 'msu') { $line += '  (' + $p.Type + ')' }
        # what the package is, when the manifest inside said: the install order goes by it (servicing stack, cumulative, other)
        if ($p.PSObject.Properties['Kind'] -and $p.Kind -in 'cumulative', 'servicing stack') { $line += '  ' + $p.Kind }
        if ($p.PSObject.Properties['Kind'] -and $p.Kind -eq 'dynamic update') { $line += '  - DYNAMIC UPDATE, not for a running server' }
        if (-not $p.Installable) { $line += '  - by hand' }
        if ($p.Signature -ne 'Valid') { $line += '  - UNSIGNED / ' + $p.Signature }
        [void]$list.Items.Add($line, [bool]$keep[[string]$p.FullName]); $paths += [string]$p.FullName
    }
    $script:Gui['PatchListPaths'] = $paths
}

function Update-ServerList {
    # Rebuilds the grid from $script:Groups + $script:Patches + $script:ServerStatus (+ Inventory when present).
    $lv = $script:Gui['ServerList']
    $wasChecked = @(Get-CheckedServers)
    # the software verdicts first: if they throw, the grid has not been touched yet
    $groupRows = @(Get-GroupRows -Combo $script:Gui['GroupCombo'])
    $behindCount = @{}
    foreach ($row in @(Get-SoftwareRows -Servers @(Get-UniqueNames ($groupRows | ForEach-Object { $_.Server })))) { if ($row.Verdict -in 'Behind', 'Stale', 'Ageing', 'End of life') { $behindCount[$row.Server] = 1 + [int]$behindCount[$row.Server] } }
    $lv.BeginUpdate()
    $script:GridProgrammatic = $true; $script:Gui['PatchRebuilding'] = $true   # restored ticks are the tool's, not clicks
    try {
    $lv.Items.Clear()
    $lv.Columns.Clear()
    [void]$lv.Columns.Add('Server', 170)
    [void]$lv.Columns.Add('Group', 110)
    [void]$lv.Columns.Add('Last checked', 105)   # the date and time of the status this row paints; the cell coloured by its age (14-State.ps1)
    [void]$lv.Columns.Add('WinRM', 75)
    [void]$lv.Columns.Add('OS', 70)
    [void]$lv.Columns.Add('Build', 95)
    [void]$lv.Columns.Add('Pending reboot', 175)
    [void]$lv.Columns.Add('Up (d)', 55)
    [void]$lv.Columns.Add('Free C: GB', 75)
    $trellix = Test-TrellixInUse   # off (Settings tab, a site without Trellix): no Solidcore and Trellix Agent columns
    if ($trellix) {
        [void]$lv.Columns.Add('Solidcore', 150)   # Trellix Solidcore: the mode now and on reboot (empty when it is not on the server)
        [void]$lv.Columns.Add('Trellix Agent', 130)   # the two ePO agent services: Running (Auto), STOPPED (Disabled) in orange, MIXED (empty when not on the server)
    }
    $blankStatus = 9; if (-not $trellix) { $blankStatus = 7 }   # the status cells of a server not checked yet: WinRM to Newest hotfixes
    [void]$lv.Columns.Add('Newest hotfixes (same day)', 230)
    foreach ($p in $script:Patches) { [void]$lv.Columns.Add($p.KB, 125) }
    $rolesColumn = $lv.Columns.Add('Roles', 160); $rolesColumn.Tag = 'fill:160'   # takes the spare width on a wide window
    [void]$lv.Columns.Add('Software behind', 110)
    # who is updating the server (15-Sessions.ps1).  The LAST cell of every row, so that no other cell changes its
    # number - and shown third, after Group, where it is seen.  Only while this window shares its session.
    $lockColumn = $null
    if ($script:Session) { $lockColumn = $lv.Columns.Add('In use', 150); try { $lockColumn.DisplayIndex = 2 } catch { } }

    foreach ($gr in $groupRows) {
        $name = $gr.Server
        $s = $script:ServerStatus[$name]
        $flag = Get-InstallFlag -Server $name   # an OS patch run handed to the server and not recorded yet: cyan row, INSTALLING cells (purple = ended without a result)
        $inv = Get-CollectorResult -Name 'Inventory' -Server $name
        $offline = Test-RemoteDisabled -Name $name   # "winrm: no" in the group file: never called; what shows came from the server's own self-check
        $item = New-Object System.Windows.Forms.ListViewItem($name)
        [void]$item.SubItems.Add($gr.Group)
        if (-not $s) {
            [void]$item.SubItems.Add('')
            # a reboot sent from this window and not checked yet (06-Install.ps1): the check runs by itself when the server is back
            $restarting = (Test-RebootWatched -Server $name)
            [void]$item.SubItems.Add($(if ($offline) { 'self-check' } elseif ($restarting) { 'restarting' } else { '' }))
            foreach ($i in 2..$blankStatus) { [void]$item.SubItems.Add('') }
            foreach ($p in $script:Patches) { [void]$item.SubItems.Add((Get-PatchCellText -Status $null -Patch $p -Server $name)) }
            [void]$item.SubItems.Add(''); [void]$item.SubItems.Add('')
            $item.BackColor = 'White'
            if ($flag) { $item.BackColor = $(if ([string]$flag.State -eq 'unknown') { 'Thistle' } else { 'LightCyan' }) }
            if ($offline) { $item.ToolTipText = "marked 'winrm: no': run its copy of the toolkit, then Import results" }
            elseif ($restarting) { $item.ToolTipText = 'Restarting: checked by itself when WinRM answers again' }
        } elseif (-not $s.Reachable) {
            [void]$item.SubItems.Add((Format-LastChecked $s.Checked))
            [void]$item.SubItems.Add('FAILED')
            foreach ($i in 1..($blankStatus - 1)) { [void]$item.SubItems.Add('') }
            foreach ($p in $script:Patches) { [void]$item.SubItems.Add((Get-PatchCellText -Status $s -Patch $p -Server $name)) }
            [void]$item.SubItems.Add(''); [void]$item.SubItems.Add('')
            $item.BackColor = 'LightGray'
            if ($flag) { $item.BackColor = $(if ([string]$flag.State -eq 'unknown') { 'Thistle' } else { 'LightCyan' }) }
            Set-GridItemCellColour -Item $item -Index 2 -Colour (Get-ResultAgeColour $s.Checked)
            $item.ToolTipText = $s.Error
        } else {
            # the latest check failed: the row paints the last good status, the WinRM cell says FAILED in grey, the tip says when
            $failedNow = Get-ResultFailure $s
            [void]$item.SubItems.Add((Format-LastChecked $s.Checked))
            [void]$item.SubItems.Add($(if ($failedNow) { 'FAILED' } elseif ($offline) { 'self-check' } else { 'OK' }))
            [void]$item.SubItems.Add((Get-ShortOsName $s.Caption))
            [void]$item.SubItems.Add($s.Build)
            [void]$item.SubItems.Add((Get-PendingRebootText -Status $s))
            [void]$item.SubItems.Add([string]$s.UptimeDays)
            [void]$item.SubItems.Add([string]$s.FreeGB)
            $agent = Get-TrellixAgentInfo -Status $s
            if ($trellix) {
                [void]$item.SubItems.Add((Get-SolidcoreText -Status $s))
                [void]$item.SubItems.Add($agent.Text)
            }
            [void]$item.SubItems.Add($s.LastHotFix)
            # green = every file that applies to this server is installed - the same rule as the report: a file for another
            # Windows build ("Blocked: wrong OS"), a "By hand" type and a Dynamic Update (for no running server) do not apply,
            # and at least one file must apply
            $anyReady = $false; $allInstalled = $true; $applicable = 0
            foreach ($p in $script:Patches) {
                $cell = Get-PatchCellText -Status $s -Patch $p -Server $name
                [void]$item.SubItems.Add($cell)
                if ($cell -like 'READY*') { $anyReady = $true }
                if ($cell -in 'By hand', 'Blocked: wrong OS', 'Not applicable', 'Blocked: dynamic update') { continue }
                $applicable++
                if ($cell -notlike 'Installed*') { $allInstalled = $false }
            }
            if ($applicable -eq 0) { $allInstalled = $false }
            $roles = ''; $behind = ''
            if ($inv -and $inv.Reachable) {
                $roles = (Get-RoleSummary -Inventory $inv)
                $behind = [string][int]$behindCount[$name]
            }
            [void]$item.SubItems.Add($roles)
            [void]$item.SubItems.Add($behind)
            if ($flag) { $item.BackColor = $(if ([string]$flag.State -eq 'unknown') { 'Thistle' } else { 'LightCyan' }) }
            elseif ($s.PendingReboot) { $item.BackColor = 'MistyRose' }
            elseif ($anyReady)    { $item.BackColor = 'LemonChiffon' }
            elseif ($allInstalled) { $item.BackColor = 'Honeydew' }
            else { $item.BackColor = 'White' }
            # per-cell style (Set-GridItemCellColour keeps the row colour in every other cell): the Last checked cell by its age,
            # the WinRM cell grey when the latest check failed, orange for the agent services off, red text for a full disk
            Set-GridItemCellColour -Item $item -Index 2 -Colour (Get-ResultAgeColour $s.Checked)
            if ($failedNow) { Set-GridItemCellColour -Item $item -Index 3 -Colour 'LightGray' }
            $agentWarn = ($trellix -and $agent.State -in 'stopped', 'mixed', 'unknown')
            if ($s.FreeGB -lt $script:Config.WarnFreeGB) { Set-GridItemCellColour -Item $item -Index 8 -Colour $item.BackColor.Name; $item.SubItems[8].ForeColor = 'Red' }
            if ($agentWarn) { Set-GridItemCellColour -Item $item -Index 10 -Colour 'NavajoWhite' }   # orange = a warning: the agent services are off, ePO hears nothing from this server
            $item.ToolTipText = Get-LastCheckedTip -Result $s -Server $name
        }
        if ($lockColumn) { [void]$item.SubItems.Add((Get-ServerLockText -Server $name)) }
        if ($wasChecked -contains $name) { $item.Checked = $true }
        if ($offline) { Set-GridItemCellColour -Item $item -Index 0 -Colour 'LightGray' }   # never called over WinRM (winrm: no): the name cell grey, in every console
        [void]$lv.Items.Add($item)
    }
    Update-GridSort -Grid $lv   # sorted by a heading (Set-GridSort, 07-Gui.ps1): the new rows come back in that order
    } finally { $lv.EndUpdate(); $script:GridProgrammatic = $false; $script:Gui['PatchRebuilding'] = $false }
    Resize-GridFillColumn -Grid $lv
    $script:Gui['CountLabel'].Text = ('{0} server row(s) shown, {1} ticked' -f $lv.Items.Count, (Get-CheckedServers).Count)
}

function ConvertFrom-FixedWidthLines {
    # The status collector sends its hotfix and history lists as fixed-width text lines (two or more spaces
    # between columns).  This turns them into objects; the last column takes whatever is left (titles have spaces).
    param([string[]]$Lines, [string[]]$Columns)
    $rows = @()
    foreach ($line in @($Lines)) {
        if (-not $line) { continue }
        $f = @([string]$line -split '\s{2,}' | Where-Object { $_ -ne '' })
        $o = [ordered]@{}
        for ($i = 0; $i -lt $Columns.Count; $i++) {
            if ($i -eq $Columns.Count - 1) { $o[$Columns[$i]] = (@($f | Select-Object -Skip $i) -join ' ') } elseif ($i -lt $f.Count) { $o[$Columns[$i]] = $f[$i] } else { $o[$Columns[$i]] = '' }
        }
        $rows += [pscustomobject]$o
    }
    return $rows
}

function Get-ServerDetailsHtml {
    # The double-click page for one server: status, every patch file's verdict, the cumulative updates known for its
    # build, both update lists, inventory.
    param([string]$Name)
    $s = $script:ServerStatus[$Name]
    $facts = @(, @('Last checked', ($s.Checked.ToString('yyyy-MM-dd HH:mm:ss') + ' (' + (Get-ResultAgeText $s.Checked) + ' ago)')))   # the comma keeps the pair as ONE element (@(@(a, b)) would flatten it)
    # the account the server is asked with (ACCOUNTS, 05-WinRM.ps1) - not for one that is never called over WinRM
    $remoteOff = Test-RemoteDisabled -Name $Name
    if (-not $remoteOff) { $facts += , @('Connects as', (Get-ServerAccountWords -ComputerName $Name)) }
    if (-not $s.Reachable) { return (New-DetailsHtml -Title "Server: $Name" -Console 'Patching' -Subtitle ('unreachable: ' + $s.Error) -Facts $facts) }
    if (Get-ResultFailure $s) { $facts += , @('Latest attempt', ((Format-LastChecked $s.LastAttempt) + ' FAILED: ' + (Get-ResultFailure $s) + ' - this page shows the result of the check above')) }
    if ($remoteOff) { $facts += , @('Source', "the server's own self-check (marked 'winrm: no' in the group file: never called over WinRM)") }
    $facts += @(
        @('OS', [string]$s.Caption), @('Build', [string]$s.Build), @('Last boot', [string]$s.LastBoot), @('Up', "$($s.UptimeDays) d"), @('Free on C', "$($s.FreeGB) GB"),
        @('Pending reboot', (Get-PendingRebootText -Status $s)),
        @('Servicing active', $(if ($s.ServicingActive) { 'YES - ' + $s.ServicingReasons } else { 'no' })))
    if (Test-TrellixInUse) {
        $facts += @(
            @('Trellix Solidcore', $(if ($s.PSObject.Properties['SolidcorePresent'] -and $s.SolidcorePresent) { Get-SolidcoreText -Status $s } else { 'not on this server' })),
            @('Trellix Agent', $(if ((Get-TrellixAgentInfo -Status $s).Present) { (Get-TrellixAgentText -Status $s) + ' (masvc, macmnsvc)' } else { 'not on this server' })))
    }
    $facts += @(@('Newest hotfixes', [string]$s.LastHotFix), @('PowerShell', [string]$s.PSVersion), @('Answered as', [string]$s.Computer))
    $verdicts = @()
    foreach ($p in $script:Patches) {
        $v = Get-PatchVerdict -Status $s -Patch $p -Server $Name
        $light = 'Grey'; if ($v.Cell -like 'READY*') { $light = 'Amber' } elseif ($v.Cell -like 'Installed*') { $light = 'Green' } elseif ($v.Cell -like 'Blocked*') { $light = 'Red' }
        $verdicts += [pscustomobject]@{ Light = $light; KB = $p.KB; Type = $p.PatchType; Verdict = $v.Cell; Reason = $v.Reason; File = $p.Name }
    }
    $software = @(Get-SoftwareRows -Servers @($Name) | ForEach-Object { [pscustomobject]@{ Light = $(switch ($_.Verdict) { 'Behind' { 'Amber' } 'Stale' { 'Amber' } 'Ageing' { 'Amber' } 'End of life' { 'Red' } 'Current' { 'Green' } default { 'Grey' } }); Verdict = $_.Verdict; Product = $_.Product; Version = $_.Version; Publisher = $_.Publisher; Installed = $_.Installed; Reason = $_.Reason } })
    $sections = @(
        @{ Heading = 'How to read this page'; Lines = @(
            'Build is the real patch level: the number after the dot (the UBR) changes with every cumulative update and only moves AFTER the reboot that finishes the install. The Microsoft update-history page lists it next to each KB, e.g. "KB5122882 (OS Build 20348.5622)".',
            'Newest hotfixes = every Get-HotFix entry from the most recent install date; the cumulative update and the .NET cumulative update normally land on the same day, so several KBs share that date.',
            'Pending reboot is YES only for the hard signs (CBS RebootPending, PackagesPending and RebootInProgress; WU RebootRequired and PostRebootReporting; UpdateExeVolatile; a pending computer rename). PendingFileRenameOperations alone is a weak sign and is not counted unless TreatPendingFileRenameAsReboot is set in lib\01-Config.ps1. "software: ..." = a Software console install or removal since the last boot ended with exit 3010 (reboot suppressed): the reboot is due, but it does not block patches - install them first and one reboot finishes both.',
            'Servicing active = dism.exe or wusa.exe running, TiWorker.exe actually using CPU, or the Windows Update agent installing. It blocks installs and reboots and usually clears within a few minutes - check again.') },
        @{ Heading = 'Patch files in patches\ against this server'; Rows = $verdicts; Columns = @('Light', 'KB', 'Type', 'Verdict', 'Reason', 'File'); Note = 'The same verdict the grid shows; READY means the file would be installed by PATCH IT!, "By hand" means the tool only reports that patch type.' },
        @{ Heading = 'Pending file rename operations'; Lines = @($s.PfroEntries); Note = ('{0} entries, the first {1} shown. Files Windows will rename or delete at the next boot because they were locked. Installers and anti-virus products add to this list constantly, so on its own it is a weak sign: temp or AV files = ignore; Windows\WinSxS or servicing files = reboot.' -f $s.PfroCount, @($s.PfroEntries).Count) },
        @{ Heading = 'Installed hotfixes (Get-HotFix)'; Rows = (ConvertFrom-FixedWidthLines -Lines $s.HotFixLines -Columns @('KB', 'Installed', 'Type', 'Installed by')); Columns = @('KB', 'Installed', 'Type', 'Installed by'); Note = 'Only CBS packages still present on the box. Each cumulative update supersedes the previous one, which then drops off this list, so a well patched server shows only a handful. This is the primary "is KB x installed?" source because it reflects what is on disk now.' },
        @{ Heading = ('Windows Update history, newest first{0}' -f $(if (@($s.HistoryLines).Count -gt 0 -and [int]$s.HistoryCount -gt @($s.HistoryLines).Count) { ' - the latest of {0}' -f $s.HistoryCount } else { '' })); Rows = (ConvertFrom-FixedWidthLines -Lines $s.HistoryLines -Columns @('Date', 'Operation', 'Result', 'KB', 'Title')); Columns = @('Date', 'Operation', 'Result', 'KB', 'Title'); Note = $(if ($s.HistoryError) { 'COULD NOT READ THE HISTORY: ' + $s.HistoryError } elseif ([int]$s.HistoryCount -eq 0) { 'Read, and empty: the Windows Update agent has installed nothing on this server, or its history was cleared. Updates installed with DISM or wusa - as this tool does - are not recorded here; Get-HotFix above lists them.' } elseif (@($s.HistoryLines).Count -eq 0) { ('Nothing to list: the Windows Update agent counts {0} entries, and none of the newest it handed back carries a title. Get-HotFix above is the list to go by.' -f $s.HistoryCount) } else { 'The same list as Settings > Update history: every install attempt, including superseded updates, Defender definitions and failures. A KB whose newest entry is a successful Install counts as "Installed (history)" in the grid even when Get-HotFix no longer lists it.' }) })
    # every cumulative update known for the server's build, under the patch files: what the vendor says of each, and
    # what the status checks on record read (Get-KnownUpdateRows, 40-Console-Security.ps1)
    $known = @(Get-KnownUpdateRows -Status $s)
    if ($known.Count -gt 0) {
        $updates = @{ Heading = ('Cumulative updates known for build {0}' -f (([string]$s.Build) -split '\.')[0]); Rows = $known; Columns = @('Light', 'On this server', 'KB', 'Released', 'Brings', 'Vulnerabilities fixed', 'Rated critical', 'Reported exploited', 'Rating read', 'First read in effect', 'Last read missing', 'Known from'); Note = (Get-KnownUpdatesSourceText) }
        $sections = @($sections[0], $sections[1], $updates) + @($sections[2..($sections.Count - 1)])
    }
    $inv = Get-CollectorResult -Name 'Inventory' -Server $Name
    if ($inv -and $inv.Reachable) {
        # each line in parentheses: a comma binds tighter than +, so 'a' + 'b', 'c' + 'd' would be ONE string (field finding 2026-10-29)
        $sections += @{ Heading = ('Inventory (collected {0})' -f $inv.Checked.ToString('HH:mm:ss')); Lines = @(
            ('.NET Framework: ' + $inv.NetFramework + ' (release ' + $inv.NetRelease + ')'),
            ('.NET runtimes: ' + $(if (@($inv.NetRuntimes).Count -gt 0) { @($inv.NetRuntimes) -join ', ' } else { 'none' })),
            ('SQL Server: ' + $(if (@($inv.SqlInstances).Count -gt 0) { @($inv.SqlInstances) -join ' ; ' } else { 'none' })),
            ('Exchange: ' + $(if ($inv.Exchange) { $inv.Exchange } else { 'none' })),
            ('Roles and features: ' + (Get-RoleSummary -Inventory $inv -Full))) }
        $sections += @{ Heading = 'Software'; Rows = $software; Columns = @('Light', 'Verdict', 'Product', 'Version', 'Publisher', 'Installed', 'Reason'); Note = ('Verdicts against data\known-apps.psd1 and the rest of the fleet: Current; Behind (a newer version is known or runs elsewhere); Stale (nothing newer and older than the release cadence, or a product the catalogue does not know installed over {0} months ago - updates are likely waiting); Ageing (an unknown product installed over {1} months ago - updates probably waiting, or no longer maintained: a cessation risk); End of life; Unknown (not in the catalogue, installed less than {0} months ago).' -f $script:Config.UnknownStaleMonths, $script:Config.UnknownAgeingMonths) }
    } else {
        $sections += @{ Heading = 'Inventory'; Lines = @(); Note = 'not collected yet - check status (the inventory rides along)' }
    }
    $sections += Get-ChangeLogSection -Server $Name
    return (New-DetailsHtml -Title "Server: $Name" -Subtitle 'status, patch verdicts, both update lists, the inventory and the change log' -Console 'Patching' -Facts $facts -Sections $sections)
}

# ---------------------------------------------------------------------
#  THE ACCOUNTS WINDOW (the "Accounts..." button; ACCOUNTS, 05-WinRM.ps1)
# ---------------------------------------------------------------------
function New-AccountsForm {
    # The operator's accounts, one row each in the order of the list (Get-AccountRows), and last the current login while
    # no account is for every other server; under them the group files (Get-AccountGroupRows) - no server is listed by
    # name.  Add account..., Assign..., Enter password..., Remove and Forget passwords act at once; the window stays open.
    # Returns its state: Form, Message, Split, Accounts, Groups, Status, Add, Assign, Password, Remove, Forget, Close,
    # Buttons, Busy, Select (the key of the account to select at the next fill).
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Accounts'
    $dlg.Size = New-Object System.Drawing.Size(1120, 640); $dlg.StartPosition = 'CenterParent'; $dlg.MinimizeBox = $false
    $dlg.MinimumSize = New-Object System.Drawing.Size(820, 440)
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $msg = New-Object System.Windows.Forms.Label
    $msg.Dock = 'Top'; $msg.Height = 30; $msg.Padding = New-Object System.Windows.Forms.Padding(8, 9, 8, 0)
    $msg.Text = 'Passwords are kept in memory only and never written to disk: closing the toolkit forgets them. The account names and what they are for are saved for you, without passwords.'
    $dlg.Controls.Add($msg)
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(
        @{ Text = 'Add account...'; Width = 120; Tip = 'An account to add: its name and its password' },
        @{ Text = 'Assign...'; Width = 90; Tip = 'The group files, domains and servers the selected account is for' },
        @{ Text = 'Enter password...'; Width = 130; Tip = 'The password of the selected account, kept in memory' },
        @{ Text = 'Remove'; Width = 80; Tip = 'Takes the selected account out of the list' },
        @{ Text = 'Forget passwords'; Width = 130; Tip = 'Forgets every password held; the names stay' },
        @{ Text = 'Close'; Result = 'Cancel'; Width = 90 })
    $status = New-Object System.Windows.Forms.Label
    $status.AutoSize = $false; $status.AutoEllipsis = $true; $status.ForeColor = 'DimGray'
    $status.Location = New-Object System.Drawing.Point(10, 13); $status.Size = New-Object System.Drawing.Size([Math]::Max(60, $bar.Buttons[0].Left - 20), 20); $status.Anchor = 'Top, Left, Right'
    $bar.Panel.Controls.Add($status)
    $split = New-Object System.Windows.Forms.SplitContainer
    $split.Dock = 'Fill'; $split.Orientation = 'Horizontal'
    $lists = @()
    foreach ($spec in @(
            @{ Title = 'ACCOUNTS'; Panel = $split.Panel1; Columns = @(@('Account', 230), @('For', 420), @('Servers', 70), @('Password', 90), @('First logon', 250)); Fill = 1 },
            @{ Title = 'GROUP FILES'; Panel = $split.Panel2; Columns = @(@('Group', 190), @('Servers', 60), @('Connect as', 300), @('Waiting', 520)); Fill = 3 })) {
        $view = New-Object System.Windows.Forms.ListView
        $view.View = 'Details'; $view.FullRowSelect = $true; $view.GridLines = $true; $view.HideSelection = $false; $view.MultiSelect = $false; $view.Dock = 'Fill'
        foreach ($c in @($spec.Columns)) { [void]$view.Columns.Add([string]$c[0], [int]$c[1]) }
        $view.Columns[[int]$spec.Fill].Tag = 'fill:300'   # takes the spare width of a wider window (Resize-GridFillColumn, 07-Gui.ps1)
        $view.Add_Resize({ Resize-GridFillColumn -Grid $this })
        $head = New-Object System.Windows.Forms.Label
        $head.Dock = 'Top'; $head.Height = 24; $head.Text = [string]$spec.Title; $head.Padding = New-Object System.Windows.Forms.Padding(4, 6, 0, 0)
        $head.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
        $spec.Panel.Controls.Add($view); $spec.Panel.Controls.Add($head); $view.BringToFront()
        $lists += $view
    }
    $dlg.Controls.Add($split)
    $split.BringToFront()   # the lists fill what the message and the button bar leave
    try { $split.SplitterDistance = 220 } catch { }
    $dlg.CancelButton = $bar.Buttons[5]
    $state = @{ Form = $dlg; Message = $msg; Split = $split; Accounts = $lists[0]; Groups = $lists[1]; Status = $status
                Add = $bar.Buttons[0]; Assign = $bar.Buttons[1]; Password = $bar.Buttons[2]; Remove = $bar.Buttons[3]; Forget = $bar.Buttons[4]; Close = $bar.Buttons[5]
                Buttons = @($bar.Buttons[0..4]); Busy = $false; Select = '' }
    $dlg.Tag = $state
    $dlg.Add_FormClosing({ if ($this.Tag.Busy) { $_.Cancel = $true } })   # a first logon being tried finishes first
    $lists[0].Add_SelectedIndexChanged({ Update-AccountsButtons -State $this.FindForm().Tag })
    $lists[0].Add_DoubleClick({ $st = $this.FindForm().Tag; if ($st.Assign.Enabled) { Invoke-AccountsWindowAction -State $st -Action 'Assign' } })
    $bar.Buttons[0].Add_Click({ Invoke-AccountsWindowAction -State $this.FindForm().Tag -Action 'Add' })
    $bar.Buttons[1].Add_Click({ Invoke-AccountsWindowAction -State $this.FindForm().Tag -Action 'Assign' })
    $bar.Buttons[2].Add_Click({ Invoke-AccountsWindowAction -State $this.FindForm().Tag -Action 'Password' })
    $bar.Buttons[3].Add_Click({ Invoke-AccountsWindowAction -State $this.FindForm().Tag -Action 'Remove' })
    $bar.Buttons[4].Add_Click({ Invoke-AccountsWindowAction -State $this.FindForm().Tag -Action 'Forget' })
    Update-AccountsWindow -State $state
    return $state
}

function Update-AccountsWindow {
    # Fills both lists of the Accounts window.  A refused first logon and a group file whose servers wait are the cells in
    # colour: something to act on.  The account that was selected stays selected.
    param($State)
    $acc = $State.Accounts
    $keep = [string]$State.Select
    if (-not $keep -and $acc.SelectedItems.Count -gt 0) { $keep = [string]$acc.SelectedItems[0].Tag }
    $State.Select = ''
    $acc.BeginUpdate()
    try {
        $acc.Items.Clear()
        foreach ($r in @(Get-AccountRows)) {
            $it = New-Object System.Windows.Forms.ListViewItem([string]$r.Account)
            foreach ($v in @([string]$r.For, [string]$r.Servers, [string]$r.Password, [string]$r.Logon)) { [void]$it.SubItems.Add($v) }
            $it.Tag = [string]$r.Key
            if ([string]$r.Logon -like 'REFUSED*') { $it.UseItemStyleForSubItems = $false; $it.SubItems[4].BackColor = [System.Drawing.Color]::Khaki }
            [void]$acc.Items.Add($it)
            if ($keep -and [string]$r.Key -eq $keep) { $it.Selected = $true }
        }
    } finally { $acc.EndUpdate() }
    $grp = $State.Groups
    $grp.BeginUpdate()
    try {
        $grp.Items.Clear()
        foreach ($r in @(Get-AccountGroupRows)) {
            $it = New-Object System.Windows.Forms.ListViewItem([string]$r.Group)
            foreach ($v in @([string]$r.Servers, [string]$r.'Connect as', [string]$r.Waiting)) { [void]$it.SubItems.Add($v) }
            if ([string]$r.Waiting) { $it.UseItemStyleForSubItems = $false; $it.SubItems[3].BackColor = [System.Drawing.Color]::Khaki }
            [void]$grp.Items.Add($it)
        }
    } finally { $grp.EndUpdate() }
    Update-AccountsButtons -State $State
}

function Update-AccountsButtons {
    # Assign..., Enter password... and Remove act on the account selected - not on the current login's row; Forget
    # passwords while a password is held
    param($State)
    if ($State.Busy) { return }
    $picked = [bool]($State.Accounts.SelectedItems.Count -gt 0 -and [string]$State.Accounts.SelectedItems[0].Tag)
    foreach ($b in @($State.Assign, $State.Password, $State.Remove)) { $b.Enabled = $picked }
    $State.Add.Enabled = $true
    $State.Forget.Enabled = [bool](Test-AccountsHeld)
}

function Get-AccountsWindowSelection {
    # The account selected in the Accounts window - its record in the list - or $null (also for the current login's row)
    param($State)
    if ($State.Accounts.SelectedItems.Count -eq 0) { return $null }
    $key = [string]$State.Accounts.SelectedItems[0].Tag
    if (-not $key.StartsWith('acct:')) { return $null }
    return (Get-SavedAccount -Name $key.Substring(5))
}

function Invoke-AccountsWindowAction {
    # One press in the Accounts window.  Its buttons wait meanwhile - a first logon tried at once keeps the window painted,
    # and a second press must not start inside it - then both lists are filled again.
    param($State, [ValidateSet('Add', 'Assign', 'Password', 'Remove', 'Forget')][string]$Action)
    if ($State.Busy) { return }
    $State.Busy = $true
    foreach ($b in @($State.Buttons)) { $b.Enabled = $false }
    $State.Status.Text = ''
    try {
        $picked = Get-AccountsWindowSelection -State $State
        switch ($Action) {
            'Add' {
                $added = Get-PatcherCredential -Reason 'an account to add to your list'
                if ($added) {
                    $State.Select = [string]$added.Id
                    $null = Show-AccountAssignDialog -Account $added -Owner $State.Form
                    Invoke-AccountsFirstLogonNow -State $State -Name $added.Name
                }
            }
            'Assign' { if ($picked -and (Show-AccountAssignDialog -Account $picked -Owner $State.Form)) { $State.Select = [string]$picked.Id; Invoke-AccountsFirstLogonNow -State $State -Name $picked.Name } }
            'Password' {
                if ($picked) {
                    $State.Select = [string]$picked.Id
                    if (Get-PatcherCredential -Account $picked.Name -Reason ('the password of {0}' -f $picked.Name)) { Invoke-AccountsFirstLogonNow -State $State -Name $picked.Name }
                }
            }
            'Remove' { if ($picked) { $null = Remove-SavedAccount -Name $picked.Name } }
            'Forget' { Clear-PatcherCredential }
        }
    } catch { Write-PatchLog ("Accounts: {0}" -f (Get-ShortError $_)) 'ERROR' }
    finally {
        $State.Busy = $false
        if (-not $State.Form.IsDisposed) { Update-AccountsWindow -State $State }
    }
}

function Invoke-AccountsFirstLogonNow {
    # The first logon of an account at once, from the Accounts window (Invoke-AccountFirstLogon, 05-WinRM.ps1): the window
    # says what it waits for; then the First logon column says how it went, and a server that gave no answer is named
    param($State, [string]$Name)
    $a = Get-SavedAccount -Name $Name
    if (-not $a -or -not $a.Credential -or (Get-AccountTried -Key $a.Id)) { return }
    $State.Status.Text = ('Trying the first logon of {0} ...' -f $a.Name); $State.Status.Refresh()
    $t = Invoke-AccountFirstLogon -Name $a.Name
    $State.Status.Text = $(if ($t -and $t.Outcome -eq 'no answer') { ('{0} gave no answer ({1}): the next check tries the first logon of {2} again' -f $t.Server, $t.Reason, $a.Name) } else { '' })
}

function New-AccountAssignForm {
    # What an account is for (Assign... in the Accounts window): the group files and the domains - ticked when assigned to
    # it, each with how many servers it has and the account that has it now - the servers assigned to it by name, and
    # every other server.  A server is added by name - typed into the Server box, a part of the name is enough while one
    # server has it (Resolve-AccountAssignServer) - or with the servers ticked on the O/S Patching tab.  Each of these
    # belongs to one account at most: OK takes what is ticked here from the account that had it (Save-AccountAssignForm).
    # Returns its state: Form, Account, GroupList, GroupKeys, DomainList, DomainKeys, ServerList, Pick, AddOne, PickSays,
    # Listed, Holders, AddTicked, RemoveServers, Every, Ticked, OK.
    param([Parameter(Mandatory = $true)]$Account, [string[]]$Ticked = @())
    Sync-SavedAccounts
    $idx = Get-AccountIndex
    $mine = [string]$Account.Id
    $nowText = { param($Has) if ($Has -and [string]$Has.Id -ne $mine) { ' - now ' + [string]$Has.Name } else { '' } }
    $dlg = New-ToolkitDialogForm
    $dlg.Text = ('Assign: {0}' -f $Account.Name)
    $dlg.Size = New-Object System.Drawing.Size(790, 560); $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $heads = @()
    foreach ($h in @(@('Group files', 16, 12), @('Domains', 16, 256), @('Servers assigned by name', 396, 12))) {
        $l = New-Object System.Windows.Forms.Label; $l.Text = [string]$h[0]; $l.Location = New-Object System.Drawing.Point([int]$h[1], [int]$h[2]); $l.AutoSize = $true
        $l.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold); $heads += $l
    }
    $groups = New-Object System.Windows.Forms.CheckedListBox
    $groups.Location = New-Object System.Drawing.Point(16, 34); $groups.Size = New-Object System.Drawing.Size(360, 210); $groups.CheckOnClick = $true; $groups.IntegralHeight = $false
    $groupKeys = @()
    foreach ($g in @($script:Groups)) {
        if (-not $g -or -not [string]$g.File) { continue }
        $holder = $idx.Groups[([string]$g.Name).Trim().ToLowerInvariant()]
        $i = $groups.Items.Add(('{0}  ({1} servers){2}' -f $g.Name, @($g.Servers).Count, (& $nowText $holder)))
        if ($holder -and [string]$holder.Id -eq $mine) { $groups.SetItemChecked($i, $true) }
        $groupKeys += [string]$g.Name
    }
    # the domains of the servers of the group files, and any assigned to an account
    $count = @{}
    foreach ($s in @(Get-AccountListedServers)) { $d = Get-ServerDnsDomain -ComputerName $s; if ($d) { $count[$d] = 1 + [int]$count[$d] } }
    foreach ($other in @($script:Accounts)) { if ($other) { foreach ($d in @($other.Domains)) { if ($d -and -not $count.ContainsKey([string]$d)) { $count[[string]$d] = 0 } } } }
    $domainKeys = @($count.Keys | Sort-Object)
    $domains = New-Object System.Windows.Forms.CheckedListBox
    $domains.Location = New-Object System.Drawing.Point(16, 278); $domains.Size = New-Object System.Drawing.Size(360, 150); $domains.CheckOnClick = $true; $domains.IntegralHeight = $false
    foreach ($d in $domainKeys) {
        $holder = $idx.Domains[[string]$d]
        $i = $domains.Items.Add(('{0}  ({1} servers){2}' -f $d, $count[$d], (& $nowText $holder)))
        if ($holder -and [string]$holder.Id -eq $mine) { $domains.SetItemChecked($i, $true) }
    }
    $every = New-Object System.Windows.Forms.CheckBox
    $every.Location = New-Object System.Drawing.Point(18, 440); $every.AutoSize = $true
    $every.Text = 'Every other server' + (& $nowText $idx.Every)
    $every.Checked = [bool]($idx.Every -and [string]$idx.Every.Id -eq $mine)
    $servers = New-Object System.Windows.Forms.ListBox
    $servers.Location = New-Object System.Drawing.Point(396, 34); $servers.Size = New-Object System.Drawing.Size(360, 318); $servers.SelectionMode = 'MultiExtended'; $servers.IntegralHeight = $false
    foreach ($s in @($Account.Servers)) { [void]$servers.Items.Add([string]$s) }
    # a server by its name: the box offers the servers of the group files as their names are typed, so a server need
    # not be ticked on the tab first
    $listed = @(Get-UniqueNames @(foreach ($g in @($script:Groups)) { if ($g) { $g.Servers } }) | Where-Object { $_ -and -not (Test-ThisComputer -Name $_) })
    $pickLabel = New-Object System.Windows.Forms.Label
    $pickLabel.Text = 'Server'; $pickLabel.Location = New-Object System.Drawing.Point(396, 365); $pickLabel.AutoSize = $true
    $pick = New-Object System.Windows.Forms.TextBox
    $pick.Location = New-Object System.Drawing.Point(446, 361); $pick.Size = New-Object System.Drawing.Size(206, 23); $pick.MaxLength = 253
    $pick.AutoCompleteMode = 'SuggestAppend'; $pick.AutoCompleteSource = 'CustomSource'
    if ($listed.Count -gt 0) { $pick.AutoCompleteCustomSource.AddRange([string[]]$listed) }
    $addOne = New-Object System.Windows.Forms.Button
    $addOne.Text = 'Add server'; $addOne.Location = New-Object System.Drawing.Point(660, 359); $addOne.Size = New-Object System.Drawing.Size(96, 28)
    Set-ButtonFace -Button $addOne
    $add = New-Object System.Windows.Forms.Button
    $add.Text = 'Add servers (ticked)'; $add.Location = New-Object System.Drawing.Point(396, 396); $add.Size = New-Object System.Drawing.Size(170, 28)
    Set-ButtonFace -Button $add
    $add.Enabled = (@($Ticked | Where-Object { $_ }).Count -gt 0)
    $drop = New-Object System.Windows.Forms.Button
    $drop.Text = 'Remove selected'; $drop.Location = New-Object System.Drawing.Point(576, 396); $drop.Size = New-Object System.Drawing.Size(140, 28)
    Set-ButtonFace -Button $drop
    $pickSays = New-Object System.Windows.Forms.Label
    $pickSays.Location = New-Object System.Drawing.Point(396, 432); $pickSays.Size = New-Object System.Drawing.Size(360, 34)
    if ($script:Gui -and $script:Gui['Tips']) {
        $script:Gui['Tips'].SetToolTip($add, 'The servers ticked on the O/S Patching tab')
        $script:Gui['Tips'].SetToolTip($pick, 'A server of the group files: its name, or a part of it')
    }
    $dlg.Controls.AddRange(@($heads + @($groups, $domains, $every, $servers, $pickLabel, $pick, $addOne, $add, $drop, $pickSays)))
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'OK'; Result = 'OK'; Width = 90; Colour = 'LightGreen' }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $dlg.AcceptButton = $bar.Buttons[0]; $dlg.CancelButton = $bar.Buttons[1]
    # the servers another account has by name: said when one of them is added here
    $holders = @{}
    foreach ($k in @($idx.Servers.Keys)) { $held = $idx.Servers[$k]; if ($held -and [string]$held.Id -ne $mine) { $holders[[string]$k] = [string]$held.Name } }
    $state = @{ Form = $dlg; Account = $Account; GroupList = $groups; GroupKeys = $groupKeys; DomainList = $domains; DomainKeys = $domainKeys; ServerList = $servers
                Pick = $pick; AddOne = $addOne; PickSays = $pickSays; Listed = $listed; Holders = $holders
                AddTicked = $add; RemoveServers = $drop; Every = $every; Ticked = @($Ticked | Where-Object { $_ }); OK = $bar.Buttons[0] }
    $dlg.Tag = $state
    $addOne.Add_Click({
        $st = $this.FindForm().Tag
        $null = Add-AccountAssignServer -State $st
        $null = $st.Pick.Focus()
    })
    # OK with a name still in the Server box: that server is added first, so a name typed is never dropped unsaid.  The
    # window stays where the name is unclear - and once where another account has the server, so that is read before OK
    # takes it from that account
    $dlg.Add_FormClosing({
        $st = $this.Tag
        if (-not $st -or $this.DialogResult -ne [System.Windows.Forms.DialogResult]::OK -or -not ([string]$st.Pick.Text).Trim()) { return }
        if (-not (Add-AccountAssignServer -State $st) -or $st.PickSays.Text) { $_.Cancel = $true; $null = $st.Pick.Focus() }
    })
    $pick.Add_TextChanged({ $f = $this.FindForm(); if ($f -and $f.Tag -and $this.TextLength -gt 0) { $f.Tag.PickSays.Text = '' } })
    # Enter in the Server box adds the server; anywhere else it is OK
    $pick.Add_Enter({ $f = $this.FindForm(); if ($f -and $f.Tag) { $f.AcceptButton = $f.Tag.AddOne } })
    $pick.Add_Leave({ $f = $this.FindForm(); if ($f -and $f.Tag) { $f.AcceptButton = $f.Tag.OK } })
    $add.Add_Click({
        $st = $this.FindForm().Tag
        foreach ($n in @($st.Ticked)) { if (@($st.ServerList.Items | Where-Object { [string]$_ -eq $n }).Count -eq 0) { [void]$st.ServerList.Items.Add([string]$n) } }
    })
    $drop.Add_Click({
        $st = $this.FindForm().Tag
        foreach ($item in @($st.ServerList.SelectedItems)) { $st.ServerList.Items.Remove($item) }
    })
    return $state
}

function Add-AccountAssignServer {
    # The server typed into the Server box of the Assign window joins "Servers assigned by name", and the box is emptied;
    # where another account has the server, the window says so.  $true when the server is in the list now; $false when
    # the text stands for no one server - the window says why, and the text stays in the box.
    param($State)
    $hit = Resolve-AccountAssignServer -Text $State.Pick.Text -Listed $State.Listed
    $State.PickSays.ForeColor = 'Firebrick'; $State.PickSays.Text = [string]$hit.Problem
    if (-not $hit.Server) { return $false }
    if (@($State.ServerList.Items | Where-Object { [string]$_ -eq $hit.Server }).Count -eq 0) { [void]$State.ServerList.Items.Add([string]$hit.Server) }
    $holder = [string]$State.Holders[(Get-AccountServerKey -Name $hit.Server)]
    if ($holder) { $State.PickSays.ForeColor = 'DimGray'; $State.PickSays.Text = ('{0} is assigned to {1} now: OK takes it from that account.' -f $hit.Server, $holder) }
    $State.Pick.Text = ''
    return $true
}

function Resolve-AccountAssignServer {
    # The server of the group files that a text typed into the Server box of the Assign window stands for: its name, its
    # short name, or the one server that has the text in its name.  Returns @{ Server; Problem }: the server, or why
    # there is none.
    param([string]$Text = '', [string[]]$Listed = @())
    $t = ([string]$Text).Trim().TrimEnd('.')
    if (-not $t) { return @{ Server = ''; Problem = 'Type the name of a server of the group files.' } }
    $hits = @($Listed | Where-Object { [string]$_ -eq $t })      # -eq on two strings: any capitals are the same name
    if ($hits.Count -eq 0) { $hits = @($Listed | Where-Object { ([string]$_).Split('.')[0] -eq $t }) }
    if ($hits.Count -eq 0) { $hits = @($Listed | Where-Object { ([string]$_).IndexOf($t, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 }) }
    if ($hits.Count -eq 1) { return @{ Server = [string]$hits[0]; Problem = '' } }
    if ($hits.Count -gt 1) { return @{ Server = ''; Problem = ('{0} servers of the group files have "{1}" in their name: type more of it.' -f $hits.Count, $t) } }
    return @{ Server = ''; Problem = ('"{0}" is no server of the group files.' -f $t) }
}

function Save-AccountAssignForm {
    # OK in the Assign window: the account's group files, domains, servers and every other server become what the window
    # holds - taken from the account that had them - and the list is saved.  The log says what it is for now.
    param($State)
    Sync-SavedAccounts
    $rec = Get-SavedAccount -Name $State.Account.Name
    if (-not $rec) { $rec = New-AccountRecord -Name $State.Account.Name; $rec.Credential = $State.Account.Credential; $script:Accounts = @(@($script:Accounts | Where-Object { $_ }) + @($rec)) }
    $groups = @(for ($i = 0; $i -lt $State.GroupList.Items.Count; $i++) { if ($State.GroupList.GetItemChecked($i)) { $State.GroupKeys[$i] } })
    $domains = @(for ($i = 0; $i -lt $State.DomainList.Items.Count; $i++) { if ($State.DomainList.GetItemChecked($i)) { $State.DomainKeys[$i] } })
    $servers = @($State.ServerList.Items | ForEach-Object { [string]$_ })
    $taken = @(Set-AccountTargets -Account $rec -Groups $groups -Domains $domains -Servers $servers -Every:([bool]$State.Every.Checked) -Replace)
    $saved = Save-AccountsList
    $for = Get-AccountTargetText -Account $rec -Max 12
    Write-PatchLog ("Account {0} assigned by {1}: {2}{3}{4}" -f $rec.Name, "$env:USERDOMAIN\$env:USERNAME", $(if ($for) { $for } else { 'nothing' }), $(if ($taken.Count -gt 0) { ' - taken from another account: ' + ($taken -join '; ') } else { '' }), $(if ($saved) { '' } else { ' (kept in this window only: the list could not be saved)' })) 'INFO'
    return $true
}

function Show-AccountAssignDialog {
    # $true when OK saved what the account is for
    param($Account, $Owner = $null)
    $ticked = @(); try { $ticked = @(Get-CheckedServers) } catch { }
    $st = New-AccountAssignForm -Account $Account -Ticked $ticked
    try {
        $answer = $(if ($Owner) { $st.Form.ShowDialog($Owner) } else { $st.Form.ShowDialog() })
        if ($answer -ne 'OK') { return $false }
        return (Save-AccountAssignForm -State $st)
    } finally { $st.Form.Dispose() }
}

function Show-AccountsWindow {
    $st = New-AccountsForm
    try { [void]$st.Form.ShowDialog($script:Gui['Form']) } finally { $st.Form.Dispose() }
}

# ---------------------------------------------------------------------
#  THE ACCOUNT WINDOW - an account and its password, asked in a window of the toolkit
# ---------------------------------------------------------------------
#  An account is asked for in a window of the toolkit, not with the credential dialog of Windows (Get-Credential).
#  That dialog is no window of the toolkit: it can open behind the window that asked (finding R-24).  The toolkit's
#  own window stands in front of the window that asked, that window waits for it, and it cannot be taken for the
#  prompt of another program.
#  The password goes from its box into protected memory (a SecureString) by way of memory of Windows that is wiped
#  afterwards; it is never a text of PowerShell, and the box is emptied before the window goes.
$script:AccountPromptCalls = $null     # SendMessageW of Windows, as a type made in memory (Get-AccountPromptCalls)
$script:AccountPromptNoCalls = ''      # why it cannot be made on this computer, once that is known

function Get-AccountPromptCalls {
    # SendMessageW of Windows (user32.dll) as a type made in memory - no compiler runs and no file is written.  With it
    # the password box is read and emptied without its content becoming a text of PowerShell.  $null when the type
    # cannot be made on this computer - said once in the log; the box is then read as text.
    if ($script:AccountPromptCalls) { return $script:AccountPromptCalls }
    if ($script:AccountPromptNoCalls) { return $null }
    try {
        $made = [AppDomain]::CurrentDomain.DefineDynamicAssembly((New-Object System.Reflection.AssemblyName('ToolkitWindowCalls')), [System.Reflection.Emit.AssemblyBuilderAccess]::Run)
        $type = $made.DefineDynamicModule('ToolkitWindowCalls').DefineType('ToolkitWindowCalls', [System.Reflection.TypeAttributes]'Public, Class, Sealed, Abstract')
        $import = [System.Runtime.InteropServices.DllImportAttribute]
        $fields = [System.Reflection.FieldInfo[]]@($import.GetField('CharSet'), $import.GetField('ExactSpelling'))
        $values = [object[]]@([System.Runtime.InteropServices.CharSet]::Unicode, $true)
        $method = $type.DefineMethod('SendMessageW', [System.Reflection.MethodAttributes]'Public, Static, PinvokeImpl', [IntPtr], [type[]]@([IntPtr], [uint32], [IntPtr], [IntPtr]))
        $method.SetCustomAttribute((New-Object System.Reflection.Emit.CustomAttributeBuilder($import.GetConstructor([type[]]@([string])), [object[]]@('user32.dll'), $fields, $values)))
        $script:AccountPromptCalls = $type.CreateType()
    } catch {
        $script:AccountPromptNoCalls = Get-ShortError $_
        Write-PatchLog ("The account window reads its password box as text on this computer: the call of Windows for it cannot be had ({0})" -f $script:AccountPromptNoCalls) 'WARN'
        return $null
    }
    return $script:AccountPromptCalls
}

function Clear-AccountPromptBox {
    # Empties the password box without its content being read
    param($Box)
    if (-not $Box -or $Box.IsDisposed) { return }
    $calls = Get-AccountPromptCalls
    if ($calls -and $Box.IsHandleCreated) {
        $empty = [System.Runtime.InteropServices.Marshal]::StringToHGlobalUni('')
        try { $null = $calls::SendMessageW($Box.Handle, [uint32]0x000C, [IntPtr]::Zero, $empty) }   # WM_SETTEXT
        finally { [System.Runtime.InteropServices.Marshal]::FreeHGlobal($empty) }
    } else { $Box.Text = '' }
}

function Read-AccountPromptPassword {
    # What is typed in the password box, as a SecureString - and the box emptied.  Windows copies the characters into
    # memory of its own, the SecureString is made from that memory, and the memory is wiped: the password is at no
    # time a text of PowerShell.  $null when the box is empty.
    param($Box)
    $secure = $null
    $calls = Get-AccountPromptCalls
    if ($calls -and $Box.IsHandleCreated) {
        $marshal = [System.Runtime.InteropServices.Marshal]
        $n = [int]$calls::SendMessageW($Box.Handle, [uint32]0x000E, [IntPtr]::Zero, [IntPtr]::Zero)          # WM_GETTEXTLENGTH
        if ($n -gt 0) {
            $size = ($n + 1) * 2
            $buf = $marshal::AllocHGlobal($size)
            try {
                for ($i = 0; $i -lt $size; $i += 2) { $marshal::WriteInt16($buf, $i, [int16]0) }
                $got = [int]$calls::SendMessageW($Box.Handle, [uint32]0x000D, [IntPtr]($n + 1), $buf)        # WM_GETTEXT
                if ($got -gt 0) { $secure = [System.Security.SecureString].GetConstructor([type[]]@([char].MakePointerType(), [int])).Invoke([object[]]@($buf, $got)) }
            } finally {
                for ($i = 0; $i -lt $size; $i += 2) { $marshal::WriteInt16($buf, $i, [int16]0) }
                $marshal::FreeHGlobal($buf)
            }
        }
    } else {
        # the call of Windows cannot be had here (said in the log), or the box has no window yet
        $typed = [string]$Box.Text
        if ($typed.Length -gt 0) { $secure = New-Object System.Security.SecureString; foreach ($ch in $typed.ToCharArray()) { $secure.AppendChar($ch) } }
    }
    Clear-AccountPromptBox -Box $Box
    if ($secure) { $secure.MakeReadOnly() }
    return $secure
}

function Get-AccountPromptProblem {
    # Why OK cannot take what the account window holds - '' when it can.  A name is needed: the domain offered, left
    # as it was ("CORP\"), is no account.
    param([string]$Name = '', [bool]$HasPassword = $false)
    $n = ([string]$Name).Trim()
    if (-not $n -or $n -match '^[\\@]' -or $n -match '[\\@]$') { return 'Give the account by its name: DOMAIN\name or name@domain.' }
    if (-not $HasPassword) { return 'Type the password.' }
    return ''
}

function New-AccountPromptForm {
    # The account window.  -Reason: what the account is asked for, said on top.  -UserName: what the Account box starts
    # with ("CORP\").  -Fixed: the name is given and cannot be changed (the password of an account of the list).
    # OK takes a name and a password, or says what is missing.  Returns its state: Form, What, Name, Password, Problem,
    # OK, Cancel, Credential (a PSCredential once OK took it).
    param([string]$Reason = '', [string]$UserName = '', [switch]$Fixed)
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Account and password'
    $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false; $dlg.ShowInTaskbar = $false
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $wide = 508
    $what = New-Object System.Windows.Forms.Label
    $said = ([string]$Reason).Trim(); if ($said) { $said = $said.Substring(0, 1).ToUpperInvariant() + $said.Substring(1) }
    $what.Text = $said; $what.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $what.Location = New-Object System.Drawing.Point(16, 14)
    # as high as the label itself wants for its text: it measures the way it draws
    $what.Size = New-Object System.Drawing.Size($wide, ([Math]::Max(18, $what.GetPreferredSize((New-Object System.Drawing.Size($wide, 0))).Height)))
    $y = $what.Bottom + 12
    $labels = @()
    foreach ($row in @(@('Account', $y), @('Password', ($y + 34)))) {
        $l = New-Object System.Windows.Forms.Label; $l.Text = [string]$row[0]; $l.Location = New-Object System.Drawing.Point(16, ([int]$row[1] + 3)); $l.AutoSize = $true; $labels += $l
    }
    $name = New-Object System.Windows.Forms.TextBox
    $name.Location = New-Object System.Drawing.Point(110, $y); $name.Size = New-Object System.Drawing.Size(($wide - 94), 23); $name.MaxLength = 513; $name.TabIndex = 0
    $name.Text = [string]$UserName
    if ($Fixed) { $name.ReadOnly = $true; $name.TabStop = $false }
    $pass = New-Object System.Windows.Forms.TextBox
    $pass.Location = New-Object System.Drawing.Point(110, ($y + 34)); $pass.Size = New-Object System.Drawing.Size(($wide - 94), 23); $pass.MaxLength = 256; $pass.TabIndex = 1
    $pass.UseSystemPasswordChar = $true
    $note = New-Object System.Windows.Forms.Label
    $note.Text = 'Kept in memory only and never written to disk: closing the toolkit forgets it.'
    $note.Location = New-Object System.Drawing.Point(16, ($y + 72)); $note.AutoSize = $true; $note.ForeColor = 'DimGray'
    $problem = New-Object System.Windows.Forms.Label
    $problem.Location = New-Object System.Drawing.Point(16, ($y + 96)); $problem.Size = New-Object System.Drawing.Size($wide, 18); $problem.ForeColor = 'Firebrick'
    $dlg.ClientSize = New-Object System.Drawing.Size(($wide + 32), ($y + 96 + 26 + 44))
    $dlg.Controls.AddRange(@(@($what) + $labels + @($name, $pass, $note, $problem)))
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'OK'; Width = 90; Colour = 'LightGreen' }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $dlg.AcceptButton = $bar.Buttons[0]; $dlg.CancelButton = $bar.Buttons[1]
    $state = @{ Form = $dlg; What = $what; Name = $name; Password = $pass; Problem = $problem; OK = $bar.Buttons[0]; Cancel = $bar.Buttons[1]; Credential = $null }
    $dlg.Tag = $state
    $bar.Buttons[0].Add_Click({
        $st = $this.FindForm().Tag
        $st.Problem.Text = Get-AccountPromptProblem -Name $st.Name.Text -HasPassword ($st.Password.TextLength -gt 0)
        if ($st.Problem.Text) { if ($st.Problem.Text -like '*password*') { $null = $st.Password.Focus() } else { $null = $st.Name.Focus() }; return }
        $secure = Read-AccountPromptPassword -Box $st.Password
        if (-not $secure) { $st.Problem.Text = Get-AccountPromptProblem -Name $st.Name.Text; return }
        $st.Credential = New-Object System.Management.Automation.PSCredential(([string]$st.Name.Text).Trim(), $secure)
        $st.Form.DialogResult = [System.Windows.Forms.DialogResult]::OK
    })
    $dlg.Add_Shown({
        $st = $this.Tag
        if ($st.Name.ReadOnly) { $null = $st.Password.Focus() } else { $null = $st.Name.Focus(); $st.Name.SelectionStart = $st.Name.TextLength; $st.Name.SelectionLength = 0 }
        $this.Activate()
    })
    # what OK said is taken back as soon as something is typed (the handlers do not read what)
    $name.Add_TextChanged({ $f = $this.FindForm(); if ($f -and $f.Tag) { $f.Tag.Problem.Text = '' } })
    $pass.Add_TextChanged({ $f = $this.FindForm(); if ($f -and $f.Tag) { $f.Tag.Problem.Text = '' } })
    # closed without OK: what was typed goes with the window, unread
    $dlg.Add_FormClosing({ $st = $this.Tag; if ($st) { Clear-AccountPromptBox -Box $st.Password } })
    return $state
}

function Show-AccountPrompt {
    # The account window, in front of the window that asked (-Owner), which waits for it.  Returns a PSCredential, or
    # $null when the window was closed without OK.
    param([string]$Reason = '', [string]$UserName = '', [switch]$Fixed, $Owner = $null)
    $st = New-AccountPromptForm -Reason $Reason -UserName $UserName -Fixed:$Fixed
    try {
        $answer = $(if ($Owner) { $st.Form.ShowDialog($Owner) } else { $st.Form.ShowDialog() })
        if ($answer -ne 'OK') { return $null }
        return $st.Credential
    } finally { $st.Form.Dispose() }
}

function Import-ResultsFilesDialog {
    # The Import results button: pick one or more results files (a self-check carried over from a server the hub cannot
    # reach), lay them over every console's table (14-State.ps1), say what was taken per file.
    if (-not (Test-GuiDialogAllowed -What 'Import results')) { return }
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = 'Import results - the results file(s) written by a self-check (state\servers\<computer>.xml on the server)'
    $dlg.Filter = 'Results files (*.xml)|*.xml|All files (*.*)|*.*'; $dlg.Multiselect = $true; $dlg.CheckFileExists = $true
    $start = Get-StateFolder; if (Test-Path -LiteralPath $start) { $dlg.InitialDirectory = $start }
    $answer = $dlg.ShowDialog($script:Gui['Form'])
    $paths = @($dlg.FileNames); $dlg.Dispose()
    if ($answer -ne 'OK' -or $paths.Count -eq 0) { Write-PatchLog 'Import results: no file chosen' 'INFO'; return }
    $rows = @(Import-ResultsFile -Path $paths)
    Invoke-ConsoleRefresh -All   # every console paints the imported results, not only the one on screen
    $lines = @(foreach ($r in $rows) { ('{0}  ->  {1}: {2}{3}{4}' -f $r.File, $(if ($r.Server) { $r.Server } else { '?' }), $(if ($r.Loaded) { 'loaded ' + $r.Loaded } else { 'nothing loaded' }), $(if ($r.Skipped) { '; skipped ' + $r.Skipped } else { '' }), $(if ($r.Note) { ' (' + $r.Note + ')' } else { '' })) })
    $null = Show-PatcherMessage -Title 'Import results' -Text (("{0} file(s) read. Every console now shows what was taken; the Last checked cell says how old it is.`n`n" -f $rows.Count) + ($lines -join "`n")) -Wrap
}

function New-ServerCopyDialog {
    # The "Copy for a server" button: the hub folder and the results folder as the server will see them (this toolkit's
    # folders through this PC's administrative share, \\<this PC>\<drive>$\..., offered as the answers; a share of the
    # operator's own instead when the server may not reach this PC), the self-check script in or out, then New-ServerCopy
    # makes one folder per server, state\server-copies\<server>-local-winrm\, afresh (New-ServerCopies) and Explorer opens on
    # the parent.  The paths are not checked here: they are the server's.
    if (-not (Test-GuiDialogAllowed -What 'Copy for a server')) { return }
    # the ticked servers among those marked "winrm: no"; nothing ticked = every marked server
    $ticked = @(Get-CheckedServers)
    $servers = @(Get-RemoteDisabledServers)
    if ($ticked.Count -gt 0) {
        $servers = @(Get-RemoteDisabledServers -Names $ticked)
        if ($servers.Count -eq 0) { $null = Show-PatcherMessage -Text ("None of the {0} ticked server(s) is marked 'winrm: no'. Mark them first (Mark winrm: no, ticked), or untick everything for a copy per marked server." -f $ticked.Count) -Icon 'Warning'; return }
    }
    $forList = 'a server marked winrm: no (none is marked yet: Mark winrm: no, ticked)'; if ($servers.Count -gt 0) { $forList = ($servers -join ', ') }
    $d = New-ToolkitDialogForm
    $d.Text = 'Copy for a server'
    $d.ClientSize = New-Object System.Drawing.Size(740, 262); $d.FormBorderStyle = 'FixedDialog'; $d.StartPosition = 'CenterParent'; $d.MaximizeBox = $false; $d.MinimizeBox = $false
    $d.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $wide = New-Object System.Drawing.Size(716, 0)   # an AutoSize label wraps at this width and measures its own height (display scaling)
    $intro = New-Object System.Windows.Forms.Label; $intro.AutoSize = $true; $intro.MaximumSize = $wide
    $intro.Text = ('One copy of this toolkit per server, for {0}, each in state\server-copies\<server>-local-winrm: no patches, installers, server lists or results. On the server, Start-WinRMToolkit.ps1 starts as the spoke by itself (the window for that computer); Run-SelfCheck.ps1 is the scheduled check.' -f $forList)
    $l1 = New-Object System.Windows.Forms.Label; $l1.AutoSize = $true; $l1.MaximumSize = $wide; $l1.Text = 'Hub folder, as the server sees it (this toolkit''s patches\ and software\):'
    $hubBox = New-Object System.Windows.Forms.TextBox; $hubBox.Size = New-Object System.Drawing.Size(716, 24); $hubBox.Text = (Get-ToolkitUncPath -Path $script:RootFolder)
    $l2 = New-Object System.Windows.Forms.Label; $l2.AutoSize = $true; $l2.MaximumSize = $wide; $l2.Text = 'Results folder, as the server sees it (empty = kept in the copy, carried back by hand):'
    $resBox = New-Object System.Windows.Forms.TextBox; $resBox.Size = New-Object System.Drawing.Size(716, 24); $resBox.Text = (Get-ToolkitUncPath -Path (Get-StateFolder))
    $chk = New-Object System.Windows.Forms.CheckBox; $chk.AutoSize = $true; $chk.Checked = $true; $chk.Text = 'Include Run-SelfCheck.ps1'
    $d.Controls.AddRange([System.Windows.Forms.Control[]]@($intro, $l1, $hubBox, $l2, $resBox, $chk))
    # top to bottom from the measured heights, then the dialog takes the height it needs plus the button bar
    $y = 12
    $intro.Location = New-Object System.Drawing.Point(12, $y); $y = $intro.Bottom + 12
    $l1.Location = New-Object System.Drawing.Point(12, $y); $y = $l1.Bottom + 4
    $hubBox.Location = New-Object System.Drawing.Point(12, $y); $y = $hubBox.Bottom + 12
    $l2.Location = New-Object System.Drawing.Point(12, $y); $y = $l2.Bottom + 4
    $resBox.Location = New-Object System.Drawing.Point(12, $y); $y = $resBox.Bottom + 12
    $chk.Location = New-Object System.Drawing.Point(12, $y); $y = $chk.Bottom + 12
    $d.ClientSize = New-Object System.Drawing.Size(740, ($y + 44))
    $bar = New-DialogButtonBar -Dialog $d -Buttons @(@{ Text = 'Write the copy'; Result = 'OK'; Width = 120 }, @{ Text = 'Cancel'; Result = 'Cancel' })
    $d.AcceptButton = $bar.Buttons[0]; $d.CancelButton = $bar.Buttons[1]
    $answer = $d.ShowDialog($script:Gui['Form'])
    $hub = $hubBox.Text.Trim(); $res = $resBox.Text.Trim(); $withScript = $chk.Checked
    $d.Dispose()
    if ($answer -ne 'OK') { Write-PatchLog 'Copy for a server: cancelled' 'INFO'; return }
    $set = New-ServerCopies -HubFolder $hub -ResultsFolder $res -IncludeSelfCheck:$withScript -Servers $servers
    $folders = @(foreach ($c in @($set.Copies)) { ('  {0}  ({1} files, {2:n1} MB)' -f (Split-Path -Path $c.Folder -Leaf), $c.Files, ($c.Bytes / 1MB)) })
    $lines = @(
        ('Written under {0}:' -f $set.Folder)
    ) + $folders + @(
        '',
        'Carry each folder, whole, to its server and keep it together on a local disk there.',
        '',
        'On the server (INSTRUCTIONS.txt in the folder has the steps):',
        '  Start-WinRMToolkit.ps1 - the window for that computer; it starts as the spoke by itself and offers',
        ('    hub folder: {0}' -f $hub),
        ('    results folder: {0}' -f $(if ($res) { $res } else { "the copy's own state\servers, carried back by hand" })),
        ('  Run-SelfCheck.ps1 - {0}' -f $(if ($withScript) { 'every check without a window, one results file (a scheduled-task line is in the instructions)' } else { 'not included (tick the box to add it)' })),
        '',
        'The copy must read the hub folder and write to the results folder. If the server cannot reach this PC, copy',
        'patches\ and software\ into the folder and carry the results file back (Import results).'
    )
    $text = ($lines -join "`r`n")
    $null = Show-PatcherMessage -Title 'Copy for a server' -Text $text -Wrap
    try { Start-Process -FilePath 'explorer.exe' -ArgumentList ('"{0}"' -f $set.Folder) } catch { }
}

function Set-RemoteDisabledMarkDialog {
    # The "Mark winrm: no (ticked)" button: "; winrm: no" goes on the line of every ticked server in its group file, and
    # from then on no console or action calls it over WinRM (Invoke-Collector skips it, every action takes it out) - its
    # results come from its own self-check.  When every ticked server already carries the mark, the button offers the
    # reverse.  One question with the names, then Set-RemoteDisabledMark writes the files and reads them again.
    if (-not (Test-GuiDialogAllowed -What 'Mark winrm: no')) { return }
    $servers = @(Get-CheckedServers)
    if ($servers.Count -eq 0) { $null = Show-PatcherMessage -Text 'Tick at least one server first.' -Icon 'Warning'; return }
    $marked = @($servers | Where-Object { Test-RemoteDisabled -Name $_ })
    $clear = ($marked.Count -eq $servers.Count)
    if ($clear) {
        $text = "Take the 'winrm: no' mark off {0} server(s) in their group file? The toolkit calls them over WinRM again from the next check.`n`n{1}" -f $servers.Count, ($servers -join "`n")
    } else {
        $todo = @($servers | Where-Object { $marked -notcontains $_ })
        $text = "Write '; winrm: no' on the line of {0} server(s) in their group file?`n`nNo console or action calls them over WinRM from then on: every check skips them, and their results come from the copy of the toolkit run on the server itself (Copy for a server, then Import results).`n`n{1}" -f $todo.Count, ($todo -join "`n")
        if ($marked.Count -gt 0) { $text += "`n`nAlready marked, left as they are: " + ($marked -join ', ') }
    }
    $a = Show-PatcherMessage -Title 'Mark winrm: no' -Buttons 'YesNo' -Icon 'Question' -Default 'Button2' -Text $text
    if ($a -ne 'Yes') { Write-PatchLog 'Mark winrm: no: nothing written' 'INFO'; return }
    $r = Set-RemoteDisabledMark -Servers $servers -Clear:$clear
    Invoke-ConsoleRefresh -All   # every console shows the mark: the WinRM cell, "not checked - marked 'winrm: no'"
    $lines = @()
    if (@($r.Changed).Count -gt 0) { $lines += ('{0}: {1}' -f $(if ($clear) { 'Mark taken off' } else { "Marked 'winrm: no'" }), (@($r.Changed) -join ', ')) }
    if (@($r.Skipped).Count -gt 0) { $lines += ('Left as they were: ' + (@($r.Skipped) -join ', ')) }
    if (@($r.Errors).Count -gt 0) { $lines += ('Not written: ' + (@($r.Errors) -join '; ')) }
    if (-not $clear -and @($r.Changed).Count -gt 0) { $lines += ''; $lines += 'Next: Copy for a server writes the copy of the toolkit those servers run themselves; Import results takes their results file in (or let the copy write into this toolkit''s state\servers share and press Reload).' }
    $null = Show-PatcherMessage -Title 'Mark winrm: no' -Text ($lines -join "`n") -Icon $(if (@($r.Errors).Count -gt 0) { 'Warning' } else { 'Information' }) -Wrap
}

function Clear-ServerResultsDialog {
    # The "Clear saved data (ticked)" button: one question, then Remove-ServerResults (14-State.ps1) forgets every collector's
    # result for the ticked servers and deletes their results files; every console repaints them as not checked.
    if (-not (Test-GuiDialogAllowed -What 'Clear saved data')) { return }
    $servers = @(Get-CheckedServers)
    if ($servers.Count -eq 0) { $null = Show-PatcherMessage -Text 'Tick at least one server first.' -Icon 'Warning'; return }
    $a = Show-PatcherMessage -Title 'Clear saved data' -Buttons 'YesNo' -Icon 'Question' -Default 'Button2' -Text ("Forget everything held on this PC for {0} server(s): every console's results and the state\servers file? The servers are not touched; the next check fills the rows again.`n`n{1}" -f $servers.Count, ($servers -join "`n"))
    if ($a -ne 'Yes') { Write-PatchLog 'Clear saved data: nothing cleared' 'INFO'; return }
    $r = Remove-ServerResults -Servers $servers
    Invoke-ConsoleRefresh -All
    $null = Show-PatcherMessage -Title 'Clear saved data' -Text ("Cleared for {0} server(s); {1} results file(s) deleted. The rows say not checked until the next check." -f @($r.Servers).Count, $r.Files)
}

function Get-PatchingHelpHtml {
    # The Help button of the O/S Patching console: every row colour, column, KB cell, patch-list line and button,
    # each next to an example drawn the way the window draws it.  Pure text in, HTML out (no WinRM).
    $kb = 'KB5126655'
    if ($script:Patches.Count -gt 0) { $kb = [string]$script:Patches[0].KB }
    $sections = @()

    # ---- 1. the grid, one example row per colour ----
    $mock = New-MockGrid -TrellixColumns -Headers @('Server', 'Group', 'Last checked', 'WinRM', 'OS', 'Build', 'Pending reboot', 'Up (d)', 'Free C: GB', 'Solidcore', 'Trellix Agent', 'Newest hotfixes (same day)', $kb, 'Roles', 'Software behind') -Rows @(
        @{ Colour = 'white';        Cells = @('server-a', 'Group-1', '', '', '', '', '', '', '', '', '', '', 'not checked', '', '') },
        @{ Colour = 'lightgray';    CellColours = @{ 2 = 'palegreen' }; Cells = @('server-b', 'Group-1', '2026-11-05 09:31', 'FAILED', '', '', '', '', '', '', '', '', '?', '', '') },
        @{ Colour = 'mistyrose';    CellColours = @{ 2 = 'palegreen'; 10 = 'navajowhite' }; Cells = @('server-c', 'Group-2', '2026-11-05 09:31', 'OK', '2022 Std', '20348.5499', 'YES: CBS:RebootPending', '68.2', '51.7', 'Update now, Update on reboot', 'STOPPED (Disabled)', 'KB5127687 (2026-10-13)', 'Blocked: reboot', 'SQL, .NET 4.8.1', '1') },
        @{ Colour = 'lemonchiffon'; CellColours = @{ 2 = 'khaki'; 3 = 'lightgray' }; Cells = @('server-d', 'Group-2', '2026-11-03 17:02', 'FAILED', '2022 Std', '20348.5499', 'no', '12.0', '41.3', '', 'Running (Auto)', 'KB5127687 (2026-10-13)', 'READY', 'IIS, .NET 4.8.1', '0') },
        @{ Colour = 'honeydew';     CellColours = @{ 2 = 'lightcoral' }; Cells = @('server-e', 'Group-3', '2026-10-29 08:10', 'self-check', '2022 Std', '20348.5761', 'no (PFRO only, ignored)', '4.9', '58.4', '', 'Running (Auto)', 'KB5126655 (2026-10-14)', 'Installed', 'FS', '2') })
    $rows = New-HelpTable -TrellixRows -Headers @('Row colour', 'It means', 'Next step') -Rows @(
        @((Get-HelpSwatch 'white' 'White'), 'Not asked yet in this session - or checked, with nothing READY and not every KB installed: the KB cells say why (blocked, by hand, not applicable).', 'Not asked yet: tick it and press "Check status (ticked)", or press "Check status (all shown)". Checked: read the KB cells.'),
        @((Get-HelpSwatch 'lightgray' 'Grey'), 'WinRM gave no answer or refused the login. Hover the row for the reason; it is in the log too.', 'Press "Test WinRM port (ticked)". No answer = network, firewall or the WinRM service. Answers but "Access is denied" = enter an administrator''s account at the prompt that follows (Accounts... assigns one too). Kerberos errors = use the FQDN in the group file; a server of another forest asks for an account of its own domain.'),
        @((Get-HelpSwatch 'mistyrose' 'Pink'), 'A reboot is pending, so every KB shows "Blocked: reboot": an install on top of a pending reboot fails with 0x800F0922.', 'Reboot the server in a change window ("Reboot (ticked)"), then check status again.'),
        @((Get-HelpSwatch 'lemonchiffon' 'Yellow'), 'At least one patch file is READY: not installed yet and nothing blocks it.', 'Tick the server and the file(s) in the patch list, press PATCH IT!.'),
        @((Get-HelpSwatch 'honeydew' 'Green'), 'Every file the tool can install is already on this server.', 'Nothing. The Build column confirms the level.'),
        @((Get-HelpSwatch 'lightcyan' 'Cyan'), 'An OS patch run the tool handed to this server (a SYSTEM task) is still going, or has not been read yet: the KB cell says INSTALLING with the minutes. The note survives a restart of the tool (settings\patch-runs.json).', 'Leave Auto-check ticked and wait, or come back later and press "Check status (ticked)": it reads the result from the server and records it.'),
        @((Get-HelpSwatch 'thistle' 'Purple'), 'The run ended without a result (the task is gone, the server rebooted mid-way, the script was stopped): the KB cell says RUN UNKNOWN.', 'Press "Analyse a failure (ticked)" - it reads the server''s own logs and clears the note.'),
        @((Get-HelpSwatch 'navajowhite' 'Orange cell'), 'The Trellix Agent cell only, in any row: the two ePO agent services are stopped or disabled (set so by PATCH IT! or INSTALL / UPDATE with the box ticked, or by hand). ePO hears nothing from the server meanwhile; a scan warns about it.', 'When the patching and the reboot are done, tick the server and press "Start Trellix Agent (ticked)".'))
    $sections += @{ Heading = 'The grid: one example row per colour'; Note = 'The row colour is the summary; the KB cells say why. Double-click a row for the full page (hotfixes, update history, inventory, software). Tick only with the checkbox - clicking the text selects without ticking.'; Html = ($mock + $rows) }

    # ---- 2. the columns ----
    $sections += @{ Heading = 'The columns'; Html = (New-HelpTable -TrellixRows -Headers @('Example cell', 'What it shows') -Rows @(
        @((Get-HelpCell '2026-11-05 09:31' 'palegreen'), ('Last checked: the date and time of the status this row paints, kept in state\servers\ and shown again at the next start. The cell is green up to {0} day(s) old, amber up to {1}, red beyond (Settings tab). Hover the row for the age and, when the latest check failed, the error.' -f $script:Config.ResultFreshDays, $script:Config.ResultStaleDays)),
        @((Get-HelpCell 'OK'), ('WinRM: OK = the server answered on TCP {0} as the current login or the stored credentials. FAILED on a grey row = no answer and nothing known (see above). FAILED in a grey cell on a coloured row = the latest check failed, the row paints the last good status (its date in Last checked) and nothing is acted on until a check succeeds. self-check = the server is marked "winrm: no" in its group file: never called over WinRM; its results come from the copy of the toolkit it runs itself (Copy for a server, Import results).' -f (Get-WinRMPortText))),
        @((Get-HelpCell '2022 Std'), 'OS: the Windows edition reported by the server (2016 / 2019 / 2022 / 2025, Std or DC).'),
        @((Get-HelpCell '20348.5761'), 'Build: the real patch level. 20348 = Server 2022. The number after the dot (the UBR) rises with every cumulative update and only moves after the reboot that finishes the install. The Microsoft update-history page prints it next to each KB, e.g. "KB5122882 (OS Build 20348.5622)".'),
        @((Get-HelpCell 'YES: CBS:RebootPending'), 'Pending reboot: the hard signs only - CBS:RebootPending, CBS:PackagesPending, CBS:RebootInProgress, WU:RebootRequired, WU:PostRebootReporting, UpdateExeVolatile, ComputerRename. Any of them colours the row pink.'),
        @((Get-HelpCell 'YES: software: VMware Tools 12.5.4 (Update) (exit 3010)'),'Pending reboot after a Software console install or removal since the last boot that ended with exit 3010 (the reboot suppressed). The row is not pink and the patches are not blocked: install them, then one reboot ("Reboot (ticked)" counts it as pending) finishes both.'),
        @((Get-HelpCell 'advised: removed Example Scanner 3.0'), 'Not required: software was removed since the last boot (exit 0). A reboot finishes what an uninstaller leaves for the next start - a service marked for deletion, files that were in use. Nothing is blocked; "Reboot (ticked)" asks about these servers separately, with No as the default. Clears itself at the next boot.'),
        @((Get-HelpCell 'no (PFRO only, ignored)'), 'Only PendingFileRenameOperations is set. Installers and anti-virus leave that behind all the time, so it is shown but not counted (TreatPendingFileRenameAsReboot in lib\01-Config.ps1 turns it into a real block).'),
        @((Get-HelpCell '68.2'), 'Up (d): days since the last boot.'),
        @((Get-HelpCell '51.7'), 'Free C: GB: free space on the system drive. Red text = below WarnFreeGB; below MinFreeGB the install is refused ("Blocked: disk").'),
        @((Get-HelpCell 'Update now, Update on reboot'), 'Solidcore: what "sadmin status" on the server says - the Trellix Solidcore (Application Control) mode now and the mode on reboot. Empty = not on the server. "ENFORCING" or "could not be read" = every KB shows "Blocked: Solidcore" and the reboot button asks separately: an update applied while the Solidifier is Enabled at the boot is rolled back (poqexec.exe is denied). The tool reads the mode, never changes it - the Update Mode task in ePO does.'),
        @((Get-HelpCell 'STOPPED (Disabled)' 'navajowhite'), 'Trellix Agent: the two ePO agent services, masvc "Trellix Agent Service" and macmnsvc "Trellix Agent Common Services". "Running (Auto)" is the normal state. "STOPPED (Disabled)" in orange is what the tool sets before an install where the box above PATCH IT! is ticked (the field test saw installs fail and roll back with the agent running) and what a scan warns about: ePO hears nothing from the server until "Start Trellix Agent (ticked)" sets them to Automatic and starts them again. "MIXED: ..." names each service and its state. Empty = not on the server.'),
        @((Get-HelpCell 'KB5126655 + KB5126654 (2026-10-14)'), 'Newest hotfixes (same day): every Get-HotFix entry from the most recent install date. The cumulative update and the .NET cumulative update usually land on the same day, so two KBs here is normal.'),
        @((Get-HelpCell 'READY' 'lemonchiffon'), ('One column per file in the patches folder (here {0}): the verdict for that file on that server - every value is in the next table.' -f $kb)),
        @((Get-HelpCell 'IIS, SQL, .NET 4.8.1'), 'Roles: filled by every status check (the inventory rides along) - the roles and features that matter for patching plus the .NET Framework line.'),
        @((Get-HelpCell '2'), ('Software behind: how many products on this server are Behind, Stale, Ageing or End of life in the software grid underneath (also needs Inventory). A product the catalogue does not know counts as Stale after {0} months and Ageing after {1}.' -f $script:Config.UnknownStaleMonths, $script:Config.UnknownAgeingMonths)))) }

    # ---- 3. every KB cell value ----
    $sections += @{ Heading = ('KB columns: every cell value (one column per patch file, here {0})' -f $kb); Note = 'The grid cell and the PATCH IT! pre-flight come from the same function (Get-PatchVerdict in lib\04-Patches.ps1), so the grid never promises what the install refuses.'; Html = (New-HelpTable -Headers @('Cell', 'It means', 'Next step') -Rows @(
        @((Get-HelpCell 'not checked'), 'No status yet.', 'Check status.'),
        @((Get-HelpCell '?' 'lightgray'), 'The server could not be reached, so nothing is known.', 'Fix the WinRM problem (grey row).'),
        @((Get-HelpCell 'Installed' 'honeydew'), 'Get-HotFix lists this KB: the package is on the server now.', 'Nothing.'),
        @((Get-HelpCell 'Installed (build)' 'honeydew'), 'The server''s build is at or above the build this update brings (read from inside the file; data\product-patches.psd1 for a file that does not give it): a later cumulative update already contains it.', 'Nothing.'),
        @((Get-HelpCell 'Installed (history)' 'honeydew'), 'Get-HotFix no longer lists it (a newer cumulative update replaced it) but the Windows Update history records a successful install.', 'Nothing - the Build column shows the current level.'),
        @((Get-HelpCell 'By hand' 'whitesmoke'), 'The file sits in patches\SQL, \Exchange or \Other. The tool reports those patch types but never installs them; the current level is on the server''s details page.', 'Apply with the vendor''s own installer in a change window.'),
        @((Get-HelpCell 'Not applicable' 'whitesmoke'), 'A .NET Framework update is for one .NET line (4.8.1, 4.8 ...), read from the file; this server runs another line (the inventory says which). The Windows build of such a file is read from the update.mum inside its cab (its outer files name only "Windows 10.0"), so a file for another build shows Blocked: wrong OS. DISM would not refuse it: it takes a .NET rollup for the wrong build as an empty wrapper (exit 0, nothing installed), which the install checks for afterwards.', 'Download the update for the .NET line the server runs, or leave it: nothing is blocked.'),
        @((Get-HelpCell 'Blocked: reboot' 'mistyrose'), 'A reboot is pending (pink row).', 'Reboot, then check status again.'),
        @((Get-HelpCell 'Blocked: servicing'), 'Something is servicing the server right now: TiWorker busy, or the Windows Update agent installing.', 'Wait a few minutes and check status again.'),
        @((Get-HelpCell 'Blocked: Solidcore'), 'Trellix Solidcore on the server is enforcing now or on reboot (or its mode could not be read): the update would be rolled back at the boot.', ('Run the Solidcore Update Mode task (ePO), check status again. ' + $(if (Test-TrellixInUse) { 'The Solidcore column shows what the server says; the' } else { 'The' }) + ' Settings tab can switch the guard off.')),
        @((Get-HelpCell 'Blocked: disk'), 'Free space on C: is below MinFreeGB.', 'Free space (cleanmgr, old logs, DISM /StartComponentCleanup), then check status again.'),
        @((Get-HelpCell 'Blocked: signature'), 'The file is not signed by Microsoft, or the signature could not be read.', 'Download it again from the Microsoft Update Catalog; see "Where do I get patches?".'),
        @((Get-HelpCell 'Blocked: OS unknown'), 'The target build could not be read from inside the file, so the tool will not guess.', 'Check the file (patches\_info and the log); AllowUnknownTargetBuild in lib\01-Config.ps1 overrides this, at your own risk.'),
        @((Get-HelpCell 'Blocked: wrong OS'), 'The file is built for a different Windows build than the server runs (for example a 2025 update against a 2022 server).', 'Nothing for this server; download the file for its build.'),
        @((Get-HelpCell 'Blocked: dynamic update'), 'The file is a Dynamic Update - a Safe OS package for installation media and the recovery environment (WinRE), which the catalogue lists next to the month''s cumulative update. It is not an update for a running server: installed on one it stages, and the reboot undoes it. It blocks nothing else.', 'Delete the file or move it to patches\Other; the cumulative update carries what the server needs.'),
        @((Get-HelpCell 'INSTALLING (12 min)' 'lightcyan'), 'PATCH IT! handed this KB to the server as a one-shot SYSTEM task and the result has not been read yet (cyan row). The install carries on whatever happens to this window.', 'Wait with Auto-check ticked, or press "Check status" later - today or tomorrow.'),
        @((Get-HelpCell 'Blocked: installing' 'lightcyan'), 'Another KB is installing on this server right now (the run above).', 'Wait for the result, reboot if it needs one, then this one.'),
        @((Get-HelpCell 'RUN UNKNOWN' 'thistle'), 'The run ended without a result on the server (purple row): the task is gone, the server rebooted mid-way, the script was stopped, or the launch lost its answer. A later status check that finds the run still going turns it back to INSTALLING.', 'Press "Analyse a failure (ticked)": the page says what the server''s logs hold, and the note is cleared.'),
        @((Get-HelpCell 'Blocked: run unknown' 'thistle'), 'Another KB of this server''s last run ended without a result (the run above): nothing else is installed until that is looked at.', 'Press "Analyse a failure (ticked)" first.'),
        @((Get-HelpCell 'READY' 'lemonchiffon'), 'Not installed and nothing blocks it: signed, built for this server, no pending reboot, nothing servicing, enough disk.', 'Tick server and file, PATCH IT!.'),
        @((Get-HelpCell 'READY (staged)' 'lemonchiffon'), 'READY, and a copy of the file is already on the server (STAGE ONLY, or kept by an earlier run) - PATCH IT! checks its hash and skips the copy.', 'Tick server and file, PATCH IT!: the window holds the install only.'))) }

    # ---- 4. the patch list ----
    $sections += @{ Heading = 'The patch list (right-hand panel)'; Lines = @(
        'One line per file found under the patches folder, in the form  KB5126655  Windows  584.6 MB  Server 2022  - KB number, patch type (= sub-folder), size, the Windows build the file is for.',
        '"(cab)" = a .cab instead of an .msu; both install the same way.',
        '"cumulative" or "servicing stack" = what the manifest inside the file says it is; with several Windows files ticked the order is a separate servicing stack update first, the cumulative update next, other Windows files after it, then .NET - never the smallest file first.',
        '"- DYNAMIC UPDATE, not for a running server" = a Safe OS package for installation media and WinRE; the KB column shows "Blocked: dynamic update" and the file is never installed.',
        '"windows10.0 ?" or "OS unknown" = the target build could not be read from inside the file; the KB column shows "Blocked: OS unknown" until that is sorted.',
        '"- by hand" = a SQL, Exchange or Other file: listed and reported, never installed by the tool.',
        '"- UNSIGNED / <state>" = the signature check failed; the KB column shows "Blocked: signature".',
        'Tick the files to install; PATCH IT! takes the ticked files to the ticked servers, and the pre-flight repeats every verdict above before anything runs.') }

    # ---- 5. the buttons ----
    $sections += @{ Heading = 'The buttons'; Note = ('Blue asks the servers (read-only). {0} change a server; STAGE ONLY (steel blue) copies files onto the servers without installing; green saves on this PC; grey works on this PC only.' -f $(if (Test-TrellixInUse) { 'Red, khaki and the two wheat-coloured Trellix Agent buttons' } else { 'Red and khaki' })); Html = (New-HelpTable -TrellixRows -Headers @('Button', 'What it does', 'During an install') -Rows @(
        @((Get-HelpButton 'Reload lists + patches'), 'Re-reads the group files (*.txt) and the patches folders; the columns follow.', 'locked'),
        @((Get-HelpButton 'Check status (ticked)' 'lightskyblue'), 'Asks the ticked servers over WinRM for build, reboot flags, hotfixes, free disk and servicing state, then fills their rows - and the inventory with them.', 'works'),
        @((Get-HelpButton 'Check status (all shown)' 'lightskyblue'), 'The same for every row in the list.', 'works'),
        @((Get-HelpButton 'Clear saved data (ticked)'), 'Forgets everything held on this PC for the ticked servers: every console''s results and the state\servers\<server>.xml file. The servers themselves are not touched; the next check fills the rows again. (Every status check also reads products, roles, features, .NET, SQL, Exchange, services and tasks: the Roles and Software behind columns and the software grid underneath.)', 'locked'),
        @((Get-HelpButton 'Accounts...'), 'The accounts the servers are asked with instead of your login - a list of your own. Add account... asks for one, with its password, in a window of its own; Assign... gives it group files, domains, servers by name - typed into its Server box, or the ones ticked on this tab - or every other server. Each of these belongs to one account, and a server takes the most particular: the account assigned to it, to its domain, to its group file, to every other server, else your login. An account logs on to one of its servers first: refused there - a wrong password, or not an administrator on it - it is used no more until its password is entered again, so a mistyped password cannot lock it out. A server that refuses your login is offered a prompt for itself alone. The list keeps the names; the passwords stay in memory, and closing the toolkit forgets them.', 'locked'),
        @((Get-HelpButton 'STAGE ONLY  (ticked)' 'lightsteelblue'), 'Before the window: copies the ticked patch files to C:\WinRMToolkit on the ticked servers (one at a time, in slices, SHA256 verified) and nothing else. Skips servers where the file is installed, cannot apply or would not fit; copies where only a reboot, servicing or the Solidcore mode blocks the install for now. Recorded per the Settings tab (''OS patch stage'': not recorded by default). The cells then say READY (staged).', 'locked'),
        @((Get-HelpButton 'PATCH IT!  (ticked KBs, ticked servers)' 'tomato'), ('Pre-flight (the verdicts above), the plan, the change record (ticket or change number, approver, window), the pre-action confirmations of the Settings tab ' + $(if (Test-TrellixInUse) { '(VMware snapshot, Trellix ...)' } else { '(VMware snapshot ...)' }) + ', then the copy to one server at a time; each server installs (DISM /Add-Package) as a SYSTEM task the moment its copy is verified, so the installs overlap.'), 'locked (one run at a time)'),
        @((Get-HelpCell 'Auto-check status every 45 s'), 'The box and the seconds field above PATCH IT!. Ticked: after the launch the tool asks the installing servers at that interval (change it any time) and records each result as it lands; the status bar shows "Let the servers go" to stop watching. Unticked, now or later: the servers install on their own as SYSTEM tasks, their rows turn cyan and say INSTALLING, and "Check status" records the results whenever you come back - also after restarting the tool. Ticked again: the servers still INSTALLING are watched again (after the action running now, if one is). A failed or unknown result offers "Analyse a failure" at once.', 'works'),
        @(('<span class="btn">&#9745; Stop the Trellix Agent services first</span>'), 'A tick box above PATCH IT!, off by default (StopTrellixAgentForInstall on the Settings tab; tick it where the agent blocks installs). Ticked: right after the second status check, PATCH IT! sets the two Trellix Agent services (masvc, macmnsvc) to Disabled and stops them on each server, under the install''s change record, before anything is copied - the field test (October 2026) saw the install fail and roll back with the agent running. A server where that fails is not installed (the result says why); untick the box to install with the agent running. The Trellix Agent column then shows STOPPED (Disabled) in orange until the agent is started again.', 'locked'),
        @(((Get-HelpButton 'Start Trellix Agent (ticked)' 'wheat') + ' ' + (Get-HelpButton 'Stop Trellix Agent (ticked)' 'wheat')), 'The two agent services on the ticked servers by hand: Start = Automatic and running (after the patching and the reboot - the agent reports to ePO again), Stop = Disabled and stopped. Fresh status first; servers without the agent or already in that state are skipped; one Yes/No naming the servers (No is the default); the change record of ''Trellix Agent services'' (a change record or a maintenance activity by default, Settings tab); then a fresh status. Start is refused while an OS patch run is still open on the server. Each server keeps its own record (Application event 940, C:\WinRMToolkit\change-log.txt).', 'locked'),
        @((Get-HelpButton 'Reboot (ticked)' 'khaki'),('Asks, records the change, then restarts the ticked servers. Use it for pink rows and after an install that asks for it - one reboot also finishes a software update from the Software tab. Afterwards the row says "restarting": the tool looks for WinRM on the server from 20 s on and runs the status check itself when it is back; the log says what the restart left. After the change record the servers are asked who is logged on (quser, read-only): nobody = on with the reboot; otherwise a window lists the console and Remote Desktop sessions with three buttons - Message, reboot in 60 s (the message, offered with the change in it, goes to every session on those servers and their restart begins 60 s later; a server nobody is on restarts as always), Reboot now (as always, no message) and Abort (no reboot; the change log says so).' + $(if (Test-TrellixInUse) { ' A server whose Trellix Agent services are disabled is named in the log: start them when it is back.' } else { '' })), 'locked'),
        @((Get-HelpButton 'Change log'), 'changes\change-log.csv: one row per server per action (approved, aborted, each result) with the change reference. Each server keeps the same record in its Application log and C:\WinRMToolkit\change-log.txt.', 'works'),
        @((Get-HelpButton 'Test WinRM port (ticked)' 'lightskyblue'), ('A WinRM call to port {0} without credentials - separates network, firewall and certificate problems from login problems.' -f (Get-WinRMPortText)), 'works'),
        @((Get-HelpButton 'Analyse a failure (ticked)' 'lightskyblue'), ('After a failed or rolled-back install: reads the last {0} hours of the server''s own evidence (the tool''s result files and DISM logs, CBS.log, the Setup event log, the Windows Update history, the boot events, the Solidcore log and security-product events) and opens a page that says what the evidence points at, with a timeline. Read-only; the page is also saved in reports\.' -f $script:Config.AnalysisHoursBack), 'works'),
        @((Get-HelpButton 'Where do I get patches?'), 'The two companion tools for the internet-side PC and the picture of the two sides, with Open companion folder; then the download by hand: update-history page, KB number, Microsoft Update Catalog, sub-folder.', 'works'),
        @(((Get-HelpButton 'Open patches folder') + ' ' + (Get-HelpButton 'Today''s log')), 'Opens the patches folder in Explorer / today''s log in Notepad.', 'works'),
        @(((Get-HelpButton 'Report (HTML + CSV)') + ' ' + (Get-HelpButton 'Open reports folder')), 'Writes reports\Patching-<date>.html and .csv for the rows shown / opens the folder.', 'works'),
        @((Get-HelpButton 'Mark winrm: no (ticked)' 'lightgreen'), 'The small green block at the right end of the toolbar is for servers the toolkit cannot reach over WinRM (a hardened server that refuses remote PowerShell while RDP works). This one writes "; winrm: no" on the ticked servers'' lines in their group files, so every check and action skips them from then on; the WinRM cell says self-check. Ticked servers that all carry the mark already: the mark is taken off.', 'locked'),
        @(((Get-HelpButton 'Copy for a server' 'lightgreen') + ' ' + (Get-HelpButton 'Import results' 'lightgreen')), 'Copy for a server writes one ready-to-carry copy of this toolkit per ticked server marked "winrm: no" (nothing ticked: every marked server), each in state\server-copies\<server>-local-winrm\ (scripts, catalogues, standards, settings; no patches, installers, server lists or results) with the hub folder and the results folder filled in as the server sees them (this PC''s folders through its administrative share), INSTRUCTIONS.txt and, when asked, Run-SelfCheck.ps1 for a scheduled check. On the server, Start-WinRMToolkit.ps1 starts as the spoke by itself: the window for that computer alone. Import results takes the results file such a copy wrote: every console shows it, Last checked says how old it is.', 'locked'),
        @((Get-HelpButton 'Help'), 'This page: every row colour, column, cell and button, each with an example.', 'works'))) }

    $sections += @{ Heading = 'While an install runs'; Lines = @(
        'Every read-only button in every console keeps working: status checks, Health checks, Security audits and reports. Details pages (double-click) open again when the run finishes.',
        'PATCH IT!, Reboot, Reload and the account buttons stay locked until the run finishes.',
        'A pop-up that a read-only action would open is not shown while the run is watched (a line in the log says so instead), because a pop-up would pause the watch: press the button again afterwards.',
        'While the run is watched, the servers being installed are skipped by the other checks, and their rows keep the run''s state. Reboot (ticked) never reboots a server whose row says INSTALLING.') }

    return (New-DetailsHtml -Title 'O/S Patching console: what the rows, cells and buttons mean' -Subtitle 'every example is drawn the way the window draws it' -Console 'Patching' -Facts @(@('Patch files', $script:Patches.Count), @('Decision function', 'Get-PatchVerdict (lib\04-Patches.ps1)'), @('More', 'Code Tour part B (Patching)')) -Sections $sections)
}
function Show-ServerDetails {
    param([string]$Name)
    $s = $script:ServerStatus[$Name]
    if (-not $s) { Show-GuiNotice "$Name has not been checked yet. Tick it and press 'Check status'."; return }
    Show-DetailsWindow -Title "Server: $Name" -Html (Get-ServerDetailsHtml -Name $Name)
}

function Request-PatchWatch {
    # The Auto-check box ticked by the operator.  A watch still running carries on (it reads the box on every pass);
    # otherwise the runs still INSTALLING are watched again - at once, or as soon as the action running now has finished.
    if ($script:Gui['StopOwner'] -eq 'install watch') { return }
    if (@(Get-OpenInstallServers).Count -eq 0) { return }
    if (-not $script:Gui['Busy']) { Start-PatchWatchAction; return }
    Write-PatchLog ("Auto-check: the servers still installing are watched again once '{0}' has finished" -f $script:Gui['BusyName']) 'INFO'
    if (-not $script:Gui['AutoCheckTimer']) {
        $t = New-Object System.Windows.Forms.Timer; $t.Interval = 1000
        $t.Add_Tick({
            $box = $script:Gui['AutoCheckBox']
            if (-not $box -or -not $box.Checked -or $script:Gui['StopOwner'] -eq 'install watch') { $this.Stop(); return }
            if ($script:Gui['Busy'] -or $script:Gui['Loading']) { return }   # a loading box works between its items: the watch would hold it up
            $this.Stop()
            if (@(Get-OpenInstallServers).Count -gt 0) { Start-PatchWatchAction }
        })
        $script:Gui['AutoCheckTimer'] = $t
    }
    $script:Gui['AutoCheckTimer'].Start()
}

function Start-PatchWatchAction {
    Invoke-GuiAction -Name 'Auto-check' -Action {
        $results = @(Resume-PatchWatch | Where-Object { $_ -is [psobject] -and $_.PSObject.Properties['Success'] })
        if ($results.Count -gt 0) { Show-InstallOutcome -Results $results }
    }
}

# ---------------------------------------------------------------------
#  INVENTORY - runs ON the server.  Everything is returned as text lines
#  ("a|b|c") because remoting flattens nested objects.
# ---------------------------------------------------------------------
$script:RemoteInventoryScript = {
    param([int]$MaxProducts)
    $ErrorActionPreference = 'Continue'
    # Products: both Uninstall hives, hidden system components and OS updates left out
    $products = @()
    $keys = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')
    # NO RESTART FROM A REMOVAL: the switches that keep a product's own uninstaller from restarting the server (or from
    # waiting on a message box nobody can answer).  The same block is in RemoteSoftwareRunScript, which adds the switches;
    # the two must stay the same.  Kind '' = an uninstaller with no known no-restart switch.
    $noRestart = {
        param([string]$UninstallExe, [string]$UninstallArgs)
        $leaf = [System.IO.Path]::GetFileName($UninstallExe)
        if ($leaf -match '(?i)^msiexec(\.exe)?$') { return @{ Kind = 'msiexec'; Add = @('/norestart', 'REBOOT=ReallySuppress') } }
        if ($leaf -match '(?i)^unins\d{3}\.exe$') { return @{ Kind = 'Inno Setup'; Add = @('/NORESTART', '/SUPPRESSMSGBOXES') } }
        if ($UninstallExe -match '(?i)\\Package Cache\\' -and $UninstallArgs -match '(?i)(^|\s)[/-]uninstall(\s|$)') { return @{ Kind = 'WiX bundle'; Add = @('/norestart') } }
        return @{ Kind = ''; Add = @() }
    }
    foreach ($k in (Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue)) {
        if (-not $k.DisplayName) { continue }
        if ($k.SystemComponent -eq 1) { continue }
        if ($k.DisplayName -match '^(Update for|Security Update for|Hotfix for|Service Pack)') { continue }
        $installed = ''
        if ([string]$k.InstallDate -match '^(\d{4})(\d{2})(\d{2})$') { $installed = '{0}-{1}-{2}' -f $Matches[1], $Matches[2], $Matches[3] }
        # the quiet uninstall: '0' none; else the kind of uninstaller whose no-restart switches the tool knows
        # ('msiexec', 'Inno Setup', 'WiX bundle'), or '1' = one that could restart the server by itself (UNINSTALL never runs it)
        $quiet = '0'
        if ($k.QuietUninstallString) {
            $qs = [string]$k.QuietUninstallString; $qe = ''; $qa = ''
            if ($qs -match '^\s*"([^"]+)"\s*(.*)$') { $qe = $Matches[1]; $qa = $Matches[2] } elseif ($qs -match '^\s*(.+?\.exe)(\s+(.*))?$') { $qe = $Matches[1]; $qa = [string]$Matches[3] }
            $quiet = '1'
            $kind = [string](& $noRestart $qe $qa).Kind
            if ($kind) { $quiet = $kind }
        }
        # fields 6-9 serve the Software console's UNINSTALL: the Uninstall key's name (the MSI product code for an MSI), MSI or not, the quiet
        # uninstall, and the hive it is in ('64', or '32' = WOW6432Node: one key name can be in both - 7-Zip x64 and x86 both use "7-Zip")
        $hive = '64'; if ([string]$k.PSPath -match '\\WOW6432Node\\') { $hive = '32' }
        $products += '{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}|{8}' -f ($k.DisplayName.Trim() -replace '\|', '/'), ([string]$k.DisplayVersion -replace '\|', '/'), ([string]$k.Publisher -replace '\|', '/'), $installed, ([string]$k.InstallLocation -replace '\|', '/'), ([string]$k.PSChildName -replace '\|', '/'), [int]($k.WindowsInstaller -eq 1), $quiet, $hive
    }
    $allProducts = @($products | Sort-Object -Unique)
    $productsTruncated = ($allProducts.Count -gt $MaxProducts)   # said, so "absent" is never read from a cut list (R6-D12)
    $products = @($allProducts | Select-Object -First $MaxProducts)

    # Roles and features (ServerManager is present on every Windows Server)
    $features = @()
    try {
        Import-Module ServerManager -ErrorAction Stop
        $features = @(Get-WindowsFeature | Where-Object { $_.Installed } | ForEach-Object { '{0}|{1}|{2}' -f $_.Name, $_.DisplayName, $_.FeatureType })
    } catch { $features = @('ERROR|' + $_.Exception.Message + '|') }

    # .NET Framework 4.x from the registry release number
    $ndp = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' -ErrorAction SilentlyContinue
    $netRelease = 0; $netName = 'none'
    if ($ndp) {
        $netRelease = [int]$ndp.Release
        if ($netRelease -ge 533320) { $netName = '4.8.1' } elseif ($netRelease -ge 528040) { $netName = '4.8' } elseif ($netRelease -ge 461808) { $netName = '4.7.2' }
        elseif ($netRelease -ge 461308) { $netName = '4.7.1' } elseif ($netRelease -ge 460798) { $netName = '4.7' } elseif ($netRelease -ge 394802) { $netName = '4.6.2' } else { $netName = "4.x (release $netRelease)" }
    }
    # .NET runtimes (6 / 8 / 9) from the shared folder
    $runtimes = @()
    $shared = Join-Path $env:ProgramFiles 'dotnet\shared'
    if (Test-Path -LiteralPath $shared) {
        foreach ($fam in (Get-ChildItem -LiteralPath $shared -Directory)) { foreach ($v in (Get-ChildItem -LiteralPath $fam.FullName -Directory)) { $runtimes += '{0} {1}' -f $fam.Name, $v.Name } }
    }
    # SQL Server instances
    $sql = @()
    $inst = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL' -ErrorAction SilentlyContinue
    if ($inst) {
        foreach ($p in $inst.PSObject.Properties) {
            if (@('PSPath', 'PSParentPath', 'PSChildName', 'PSDrive', 'PSProvider') -contains $p.Name) { continue }   # the five PowerShell adds, by name: an instance may be called PS-something
            $setup = Get-ItemProperty -Path ("HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\{0}\Setup" -f $p.Value) -ErrorAction SilentlyContinue
            $sql += '{0}|{1}|{2}|{3}' -f $p.Name, $setup.Version, $setup.PatchLevel, $setup.Edition
        }
    }
    # Exchange
    $exchange = ''
    $ex = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\ExchangeServer\v15\Setup' -ErrorAction SilentlyContinue
    if ($ex) {
        $fv = ''
        $exe = Join-Path ([string]$ex.MsiInstallPath) 'bin\ExSetup.exe'
        if (Test-Path -LiteralPath $exe) { $fv = (Get-Item -LiteralPath $exe).VersionInfo.ProductVersion }
        $exchange = '{0}.{1}.{2}.{3}|{4}' -f $ex.MsiProductMajor, $ex.MsiProductMinor, $ex.MsiBuildMajor, $ex.MsiBuildMinor, $fv
    }
    # Services, processes and scheduled tasks (used by the dormant-software and health checks)
    $services = @()
    foreach ($svc in (Get-CimInstance -ClassName Win32_Service -ErrorAction SilentlyContinue)) {
        $services += '{0}|{1}|{2}|{3}|{4}|{5}' -f $svc.Name, ($svc.DisplayName -replace '\|', '/'), $svc.StartMode, $svc.State, ($svc.StartName -replace '\|', '/'), ($svc.PathName -replace '\|', '/')
    }
    $processes = @(Get-Process -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Path } catch { '' } } | Where-Object { $_ } | Sort-Object -Unique | Select-Object -First 300)
    $tasks = @()
    try {
        foreach ($t in (Get-ScheduledTask -ErrorAction Stop)) {
            $info = $null
            try { $info = $t | Get-ScheduledTaskInfo -ErrorAction Stop } catch { }
            $action = ''
            if ($t.Actions -and $t.Actions[0].Execute) { $action = $t.Actions[0].Execute }
            $last = ''; $result = ''
            if ($info) { if ($info.LastRunTime) { $last = $info.LastRunTime.ToString('yyyy-MM-dd HH:mm') }; $result = [string]$info.LastTaskResult }
            $tasks += '{0}|{1}|{2}|{3}|{4}|{5}' -f $t.TaskPath, $t.TaskName, $t.State, $result, $last, ($action -replace '\|', '/')
        }
    } catch { $tasks = @('ERROR|' + $_.Exception.Message + '||||') }
    $tasks = @($tasks | Select-Object -First 400)

    [pscustomobject]@{
        Computer = $env:COMPUTERNAME; Products = $products; ProductCount = $products.Count; ProductsTruncated = $productsTruncated; ProductsTotal = $allProducts.Count; Features = $features
        NetFramework = $netName; NetRelease = $netRelease; NetRuntimes = $runtimes; SqlInstances = $sql; Exchange = $exchange
        Services = $services; Processes = $processes; Tasks = $tasks
    }
}

function Get-ServerInventory {
    param([Parameter(Mandatory = $true)][string[]]$ComputerName)
    $summary = { param($r) ('{0} products, {1} features, .NET {2}, SQL: {3}, Exchange: {4}' -f $r.ProductCount, @($r.Features).Count, $r.NetFramework, (@($r.SqlInstances).Count), ([bool]$r.Exchange)) }
    return (Invoke-Collector -Name 'Inventory' -ScriptBlock $script:RemoteInventoryScript -ComputerName $ComputerName -ArgumentList @($script:Config.MaxProducts) -Summary $summary)
}

function Get-RoleSummary {
    # The roles that matter for patching, short: "IIS, SQL, .NET 4.8.1"
    param($Inventory, [switch]$Full)
    $names = @($Inventory.Features | ForEach-Object { ($_ -split '\|')[0] })
    if ($Full) { return ($names -join ', ') }
    $tags = @()
    $map = [ordered]@{ 'AD-Domain-Services' = 'AD DS'; 'ADCS-Cert-Authority' = 'AD CS'; 'DNS' = 'DNS'; 'DHCP' = 'DHCP'; 'Web-Server' = 'IIS'; 'Hyper-V' = 'Hyper-V'; 'RDS-RD-Server' = 'RDS'; 'UpdateServices' = 'WSUS'; 'Print-Server' = 'Print'; 'FS-FileServer' = 'File'; 'Remote-Desktop-Services' = 'RDS' }
    foreach ($k in $map.Keys) { if ($names -contains $k) { $tags += $map[$k] } }
    if (@($Inventory.SqlInstances).Count -gt 0) { $tags += 'SQL' }
    if ($Inventory.Exchange) { $tags += 'Exchange' }
    if ($Inventory.NetFramework -and $Inventory.NetFramework -ne 'none') { $tags += ".NET $($Inventory.NetFramework)" }
    return ($tags -join ', ')
}

# ---------------------------------------------------------------------
#  Software currency: data\known-apps.psd1 + the fleet itself as a baseline.
# ---------------------------------------------------------------------
function Get-KnownApps {
    # Import-ToolData parses once and re-reads only when the file changes, so this is cheap to call often.
    $d = Import-ToolData -Name 'known-apps.psd1'
    if ($d) { return $d }
    return @{ AsOf = 'n/a'; Apps = @() }
}

function Get-ProductRows {
    # One row per product per server from the Inventory results.  A List, not += (14,000 rows on a big fleet).
    param([string[]]$Servers)
    $rows = New-Object System.Collections.Generic.List[object]
    foreach ($s in $Servers) {
        $inv = Get-CollectorResult -Name 'Inventory' -Server $s
        if (-not $inv -or -not $inv.Reachable) { continue }
        foreach ($line in @($inv.Products)) {
            $f = $line -split '\|'
            if ($f.Count -lt 2) { continue }
            $rows.Add([pscustomobject]@{ Server = $s; Product = $f[0]; Version = $f[1]; Publisher = $f[2]; Installed = $f[3]; Location = $f[4]; KeyName = $f[5]; Msi = $f[6]; Quiet = $f[7]; Hive = [string]$f[8] })
        }
    }
    return @($rows.ToArray())
}
function Get-SoftwareRows {
    # Currency verdict per product per server:
    #   Current / Behind (known latest or a newer version seen in the fleet) / Stale (old install, nothing newer anywhere;
    #   an unknown product after UnknownStaleMonths) / Ageing (an unknown product after UnknownAgeingMonths: probably
    #   unmaintained) / End of life / Unknown (not in known-apps.psd1 and recent).  Each row also carries its Light.
    # The software library is a reference too (Get-SoftwareLibraryReference, 50-Console-Software.ps1): a product a
    # registered package covers is Behind when the library holds a newer installer, and Current when it does not -
    # registering a package is enough, known-apps.psd1 need not name the product.
    # The whole fleet's verdicts are computed once and cached (the fleet comparison needs every server anyway); the
    # cache is dropped with the check-row cache whenever a collector stores new results, so a 500-server refresh costs
    # a filter, not a recomputation.  Inside the computation the rule lookup and every version comparison are
    # memoised: a fleet repeats the same products and versions hundreds of times.
    param([string[]]$Servers)
    $invKeys = @()
    if ($script:Results.ContainsKey('Inventory')) { $invKeys = @($script:Results['Inventory'].Keys | Sort-Object) }
    # the stamp: every inventory's time, the catalogue (a re-read one is a new object) and the two age thresholds of the Settings
    # tab, which the verdicts below bake in - a saved change re-judges at the next repaint instead of waiting for a new inventory
    # ... and the library: a package registered, edited, or a newer installer dropped in re-judges as well
    $library = Get-SoftwareLibraryReference
    $stamp = (($invKeys | ForEach-Object { $_ + '=' + [string]$script:Results['Inventory'][$_].Checked.Ticks }) -join ';') + '|' + [string](Get-KnownApps).AsOf + '|' + [System.Runtime.CompilerServices.RuntimeHelpers]::GetHashCode((Get-KnownApps)) + '|' + [string]$script:Config.UnknownStaleMonths + '|' + [string]$script:Config.UnknownAgeingMonths + '|' + [string]$library.Stamp
    if (-not $script:SoftwareRowCache -or $script:SoftwareRowCache.Stamp -ne $stamp) {
        $known = Get-KnownApps
        $libPackages = @($library.Packages)
        $packageFor = @{}
        $all = @(Get-ProductRows -Servers $invKeys)
        $cmpCache = @{}
        $cmp = { param($a, $r) $k = "$a|$r"; if (-not $cmpCache.ContainsKey($k)) { $cmpCache[$k] = Compare-VersionRule -Actual $a -Rule $r }; $cmpCache[$k] }
        # newest version of each product name seen anywhere in the fleet
        $fleet = @{}
        $isVersion = @{}
        foreach ($r in $all) {
            # an empty or non-numeric version never seeds the fleet best (it would make every later compare Unknown)
            $ver = [string]$r.Version
            if (-not $isVersion.ContainsKey($ver)) { $isVersion[$ver] = ($null -ne (ConvertTo-VersionObject $ver)) }
            if (-not $isVersion[$ver]) { continue }
            $key = $r.Product.ToLower()
            if (-not $fleet.ContainsKey($key)) { $fleet[$key] = $r.Version; continue }
            if ($fleet[$key] -eq $r.Version) { continue }
            if ((& $cmp $r.Version ('>= ' + $fleet[$key])) -eq 'Compliant') { $fleet[$key] = $r.Version }
        }
        $ruleFor = @{}
        $out = New-Object System.Collections.Generic.List[object]
        $now = Get-Date
        foreach ($r in $all) {
            # the install date strictly as yyyy-MM-dd: an installer that wrote yyyyddMM or 00000000 must not throw
            $instDate = [datetime]::MinValue
            $hasDate = [datetime]::TryParseExact([string]$r.Installed, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$instDate)
            if (-not $ruleFor.ContainsKey($r.Product)) {
                $found = $null
                foreach ($k in @($known.Apps)) { if ($r.Product -like $k.Match) { $found = $k; break } }
                $ruleFor[$r.Product] = $found
            }
            $rule = $ruleFor[$r.Product]
            # the library's package for this product: its Match covers the name, or its .msi names this very Uninstall key
            # as the copy of another installer - the package's version is at hand either way.  Held = this copy holds the
            # server back (Get-SoftwareVerdict reads 'Remove x first' there): 'refused' where the .msi names it and does
            # not run over it, 'beside' where the .msi lists the product under its own entry and Windows Installer did
            # not register this copy - the .msi would go in beside it.
            $pk = $null
            if ($libPackages.Count -gt 0) {
                $pkKey = $r.Product + '|' + $r.KeyName + '|' + $r.Hive + '|' + $r.Msi
                if (-not $packageFor.ContainsKey($pkKey)) {
                    $hit = $null
                    foreach ($lp in $libPackages) {
                        $named = $false
                        if ($r.KeyName) { foreach ($rk in @($lp.Keys)) { if ([string]$r.KeyName -ieq [string]$rk.Key -and (-not $r.Hive -or -not $rk.Hive -or [string]$r.Hive -eq [string]$rk.Hive)) { $named = $true; break } } }
                        if ($named -or ($lp.Match -and $r.Product -like $lp.Match)) {
                            $held = ''
                            if ($named) { $held = 'refused' } elseif ($lp.OwnEntry -and $r.KeyName -and [string]$r.Msi -ne '1') { $held = 'beside' }
                            $hit = @{ Package = $lp; Held = $held }; break
                        }
                    }
                    $packageFor[$pkKey] = $hit
                }
                $pk = $packageFor[$pkKey]
            }
            # compared only where the installed version is a version number: "build 7" against 12.1 is not "behind", it cannot
            # be compared - the rule the Software console's own verdict keeps (Get-SoftwareVerdict)
            $libState = ''; if ($pk -and [string]$r.Version -match '^\s*[vV]?\d') { $libState = [string](& $cmp $r.Version ('>= ' + $pk.Package.Version)) }
            $libBehind = ''
            if ($libState -eq 'Below') { $libBehind = ("the software library holds {0} (package '{1}'){2}" -f $pk.Package.Version, $pk.Package.Id, $(if ($pk.Held -eq 'refused') { ' - its .msi does not run over this copy: remove it first, then install' } elseif ($pk.Held -eq 'beside') { ' - its .msi would go in beside this copy, not over it: remove it first, then install' } else { '' })) }
            $verdict = 'Unknown'; $reason = 'not in data\known-apps.psd1'
            $fleetBest = $fleet[$r.Product.ToLower()]
            $behindFleet = ($fleetBest -and $fleetBest -ne $r.Version -and (& $cmp $r.Version ('>= ' + $fleetBest)) -eq 'Below')
            if ($rule) {
                if ($rule.EOL) { $verdict = 'End of life'; $reason = "marked end of life in known-apps.psd1 ($($rule.Note))" }
                # behind both references: the reason names the newer one (the installer at hand, unless the catalogue knows a later version)
                elseif ($libBehind -and (-not $rule.Latest -or (& $cmp $pk.Package.Version ('>= ' + $rule.Latest)) -eq 'Compliant')) { $verdict = 'Behind'; $reason = $libBehind }
                elseif ($rule.Latest -and (& $cmp $r.Version ('>= ' + $rule.Latest)) -eq 'Below') { $verdict = 'Behind'; $reason = "latest known $($rule.Latest) (as of $($known.AsOf))" }
                elseif ($libBehind) { $verdict = 'Behind'; $reason = $libBehind }
                elseif ($behindFleet) { $verdict = 'Behind'; $reason = "a newer version ($fleetBest) is installed elsewhere in the fleet" }
                else {
                    $verdict = 'Current'; $reason = $(if ($rule.Latest) { 'at or above the latest known version' } elseif ($libState -eq 'Compliant') { "at or above the software library's version ($($pk.Package.Version), package '$($pk.Package.Id)')" } else { 'no reference version in known-apps.psd1; nothing newer in the fleet' })
                    if ($rule.CadenceMonths -and $hasDate) {
                        $age = ($now - $instDate).TotalDays / 30.4
                        if ($age -gt $rule.CadenceMonths -and -not $rule.Latest -and $libState -ne 'Compliant') { $verdict = 'Stale'; $reason = ('installed {0:N0} months ago, product updates about every {1} months, no reference version to compare' -f $age, $rule.CadenceMonths) }
                    }
                }
            } elseif ($libBehind) {
                $verdict = 'Behind'; $reason = $libBehind
            } elseif ($behindFleet) {
                $verdict = 'Behind'; $reason = "a newer version ($fleetBest) is installed elsewhere in the fleet"
            } elseif ($libState -eq 'Compliant') {
                $verdict = 'Current'; $reason = "at or above the software library's version ($($pk.Package.Version), package '$($pk.Package.Id)')"
            } elseif ($hasDate) {
                # the blanket rule for products the catalogue does not know: age alone says whether updates are likely waiting
                $age = ($now - $instDate).TotalDays / 30.4
                if ($age -ge $script:Config.UnknownAgeingMonths) { $verdict = 'Ageing'; $reason = ('not in known-apps.psd1, installed {0:N0} months ago, nothing newer in the fleet - updates are probably waiting, or the product is no longer maintained (a cessation risk): confirm a patch source exists or plan its removal, then add it to the catalogue' -f $age) }
                elseif ($age -ge $script:Config.UnknownStaleMonths) { $verdict = 'Stale'; $reason = ('not in known-apps.psd1, installed {0:N0} months ago, nothing newer in the fleet - updates are likely available: check the vendor page and add it to the catalogue' -f $age) }
            }
            $light = switch ($verdict) { 'Behind' { 'Amber' } 'Stale' { 'Amber' } 'Ageing' { 'Amber' } 'End of life' { 'Red' } 'Current' { 'Green' } default { 'Grey' } }
            $out.Add([pscustomobject]@{ Server = $r.Server; Product = $r.Product; Version = $r.Version; Publisher = $r.Publisher; Installed = $r.Installed; Verdict = $verdict; Reason = $reason; Location = $r.Location; Light = $light; KeyName = $r.KeyName; Msi = $r.Msi; Quiet = $r.Quiet; Hive = $r.Hive })
        }
        $byServer = @{}
        foreach ($row in $out) { $k = $row.Server.ToLower(); if (-not $byServer.ContainsKey($k)) { $byServer[$k] = New-Object System.Collections.Generic.List[object] }; $byServer[$k].Add($row) }
        $script:SoftwareRowCache = @{ Stamp = $stamp; Rows = @($out.ToArray()); ByServer = $byServer }
    }
    # an index by server: no Where-Object over the whole fleet's rows on every call
    $picked = New-Object System.Collections.Generic.List[object]; $seen = @{}
    foreach ($s in @($Servers)) { if (-not $s) { continue }; $k = $s.ToLower(); if ($seen.ContainsKey($k)) { continue }; $seen[$k] = $true; $list = $script:SoftwareRowCache.ByServer[$k]; if ($list) { $picked.AddRange($list) } }
    return @($picked.ToArray())
}

function Start-SoftwareGridRefresh {
    # Ticks change the software grid's scope; a one-shot 300 ms timer turns "Tick all" (hundreds of events) into one rebuild.
    if (-not $script:Gui['SoftwareTimer']) {
        $t = New-Object System.Windows.Forms.Timer; $t.Interval = 300
        $t.Add_Tick({ $this.Stop(); Update-SoftwareGrid })
        $script:Gui['SoftwareTimer'] = $t
    }
    $script:Gui['SoftwareTimer'].Stop(); $script:Gui['SoftwareTimer'].Start()
}

function Update-SoftwareGrid {
    # Scoped for big fleets: the ticked servers (else every server shown) and, unless "Show all verdicts" is ticked,
    # only the rows that need attention (Behind / Stale / Ageing / End of life); never more than MaxSoftwareGridRows.
    # Sorting and counting avoid the pipeline (Sort-Object over 15,000 rows costs seconds in PowerShell 5.1).
    $grid = $script:Gui['SoftwareGrid']
    if (-not $grid) { return }
    $servers = @(Get-CheckedServers); $scope = ('{0} ticked server(s)' -f $servers.Count)
    if ($servers.Count -eq 0) { $servers = @(Get-GridAllKeys -Grid $script:Gui['ServerList']); $scope = ('all {0} server(s) shown' -f $servers.Count) }
    $all = @(Get-SoftwareRows -Servers $servers)
    $showAll = ($script:Gui['SoftwareShowAll'] -and $script:Gui['SoftwareShowAll'].Checked)
    $counts = @{}; $pick = New-Object System.Collections.Generic.List[object]
    foreach ($r in $all) {
        $counts[$r.Verdict] = 1 + [int]$counts[$r.Verdict]
        if ($showAll -or $r.Verdict -in 'Behind', 'Stale', 'Ageing', 'End of life') { $pick.Add($r) }
    }
    $rows = @($pick.ToArray())
    if ($rows.Count -gt 1) {
        $keys = New-Object string[] $rows.Count
        $rank = @{ 'End of life' = '0'; 'Behind' = '1'; 'Stale' = '2'; 'Ageing' = '3'; 'Unknown' = '4'; 'Current' = '5' }   # worst first, so the row cap drops the mildest
        for ($i = 0; $i -lt $rows.Count; $i++) { $rk = $rank[[string]$rows[$i].Verdict]; if (-not $rk) { $rk = '9' }; $keys[$i] = $rk + '|' + $rows[$i].Server + '|' + $rows[$i].Product }
        [Array]::Sort($keys, $rows, [System.StringComparer]::OrdinalIgnoreCase)
    }
    $cap = [int]$script:Config.MaxSoftwareGridRows; $capped = $false
    if ($cap -gt 0 -and $rows.Count -gt $cap) { $rows = @($rows[0..($cap - 1)]); $capped = $true }
    $colour = { param($row) switch ($row.Verdict) { 'Behind' { 'LemonChiffon' } 'Stale' { 'LemonChiffon' } 'Ageing' { 'NavajoWhite' } 'End of life' { 'MistyRose' } 'Current' { 'Honeydew' } default { 'White' } } }
    Set-GridRows -Grid $grid -Rows $rows -RowColour $colour -ToolTipProperty 'Reason' -NoKeepChecks
    if ($all.Count -eq 0) { $script:Gui['SoftwareLabel'].Text = 'nothing collected yet - a status check lists every product and its currency'; return }
    $summary = ('{0} behind, {1} end of life, {2} stale, {3} ageing, {4} current, {5} unknown' -f [int]$counts['Behind'], [int]$counts['End of life'], [int]$counts['Stale'], [int]$counts['Ageing'], [int]$counts['Current'], [int]$counts['Unknown'])
    $label = ('{0} of {1} products on {2} ({3}): {4}.  Known-apps table as of {5}.' -f $rows.Count, $all.Count, $scope, $(if ($showAll) { 'all verdicts' } else { 'needing attention; "Show all verdicts" for the rest' }), $summary, (Get-KnownApps).AsOf)
    if ($capped) { $label = ('first {0} rows only - tick fewer servers, or open a server''s page for its full list.  ' -f $cap) + $label }
    $script:Gui['SoftwareLabel'].Text = $label
}

function Export-PatchingReport {
    $servers = @(Get-GridAllKeys -Grid $script:Gui['ServerList'])
    $kbRows = @()
    $summary = @()
    foreach ($name in $servers) {
        $s = $script:ServerStatus[$name]
        $inv = Get-CollectorResult -Name 'Inventory' -Server $name
        $light = 'Grey'; $state = 'not checked'
        if ($s -and -not $s.Reachable) { $state = 'unreachable: ' + $s.Error }
        elseif ($s) {
            $cells = @($script:Patches | ForEach-Object { Get-PatchCellText -Status $s -Patch $_ -Server $name })
            $blocked = @($cells | Where-Object { $_ -like 'Blocked*' -and $_ -notin 'Blocked: wrong OS', 'Blocked: dynamic update' } | Select-Object -Unique)
            $applicable = @($cells | Where-Object { $_ -notin 'By hand', 'Blocked: wrong OS', 'Not applicable', 'Blocked: dynamic update' })
            if ($s.PendingReboot) { $light = 'Amber'; $state = 'pending reboot' }
            elseif (@($cells | Where-Object { $_ -like 'READY*' }).Count -gt 0) { $light = 'Amber'; $state = 'updates ready to install' }
            elseif ($blocked.Count -gt 0) { $light = 'Red'; $state = 'blocked: ' + (($blocked | ForEach-Object { $_ -replace '^Blocked: ', '' }) -join ', ') }
            elseif ($applicable.Count -gt 0 -and @($applicable | Where-Object { $_ -notlike 'Installed*' }).Count -eq 0) { $light = 'Green'; $state = 'current for the patch files present' }
            elseif ($script:Patches.Count -eq 0) { $light = 'Grey'; $state = 'reachable (no patch files to compare)' }   # nothing is known to be in place: not green
            else { $light = 'Grey'; $state = 'no installable file applies (by hand or another Windows build)' }
            # a software install's 3010 does not block patches, but the reboot is still due
            if ($s.SoftwareRebootPending -and -not $s.PendingReboot) { $state += '; reboot due after software'; if ($light -eq 'Green') { $light = 'Amber' } }
            elseif ($s.RebootAdvised -and -not $s.PendingReboot) { $state += '; reboot advised after a software removal' }
            # the agent services off: not everything is in place on this server
            if ((Test-TrellixInUse) -and (Get-TrellixAgentInfo -Status $s).State -in 'stopped', 'mixed') { $state += '; Trellix Agent ' + (Get-TrellixAgentText -Status $s) + ' - start it after the reboot'; if ($light -eq 'Green') { $light = 'Amber' } }
        }
        $runFlag = Get-InstallFlag -Server $name
        if ($runFlag) { $light = 'Amber'; $state = $(if ([string]$runFlag.State -eq 'unknown') { ('install run {0} ended without a result - analyse' -f $runFlag.Stamp) } else { ('installing {0} since {1} (run {2})' -f (@($runFlag.KBs) -join ', '), $runFlag.Started, $runFlag.Stamp) }) }
        $roles = ''; if ($inv -and $inv.Reachable) { $roles = Get-RoleSummary -Inventory $inv }
        $summary += [pscustomobject]@{ Server = $name; Light = $light; State = $state; Build = $(if ($s) { $s.Build } else { '' }); PendingReboot = $(if ($s -and $s.Reachable) { Get-PendingRebootText -Status $s } else { '' }); FreeGB = $(if ($s) { $s.FreeGB } else { '' }); Roles = $roles; NewestHotfixes = $(if ($s) { $s.LastHotFix } else { '' }) }
        foreach ($p in $script:Patches) {
            $v = Get-PatchVerdict -Status $s -Patch $p -Server $name
            $l = 'Grey'; if ($v.Cell -like 'READY*') { $l = 'Amber' } elseif ($v.Cell -like 'Installed*') { $l = 'Green' } elseif ($v.Cell -like 'Blocked*') { $l = 'Red' }
            $kbRows += [pscustomobject]@{ Server = $name; KB = $p.KB; PatchType = $p.PatchType; File = $p.Name; Verdict = $v.Cell; Reason = $v.Reason; Light = $l }
        }
    }
    $software = @(Get-SoftwareRows -Servers $servers)   # rows carry their Light already
    if ($software.Count -gt 1) { $swKeys = New-Object string[] $software.Count; for ($i = 0; $i -lt $software.Count; $i++) { $swKeys[$i] = $software[$i].Server + '|' + $software[$i].Product }; [Array]::Sort($swKeys, $software, [System.StringComparer]::OrdinalIgnoreCase) }
    $notes = @(("Patch files: " + (@($script:Patches | ForEach-Object { "$($_.KB) [$($_.PatchType)]" }) -join ', ')), ("Known-apps table as of " + (Get-KnownApps).AsOf))
    foreach ($row in $summary) {
        $st = $script:ServerStatus[$row.Server]
        $row | Add-Member -NotePropertyName Solidcore -NotePropertyValue $(if ($st -and $st.Reachable) { Get-SolidcoreText -Status $st } else { '' })
        $row | Add-Member -NotePropertyName TrellixAgent -NotePropertyValue $(if ($st -and $st.Reachable) { Get-TrellixAgentText -Status $st } else { '' })
    }
    $summaryColumns = @('Server', 'Light', 'State', 'Build', 'PendingReboot', 'Solidcore', 'TrellixAgent', 'FreeGB', 'Roles', 'NewestHotfixes')
    if (-not (Test-TrellixInUse)) { $summaryColumns = @($summaryColumns | Where-Object { $_ -notin 'Solidcore', 'TrellixAgent' }) }   # Settings tab: Trellix not used here
    return (Export-ConsoleReport -Console 'Patching' -Title 'Patching report' -Summary $summary -SummaryColumns $summaryColumns -Notes $notes -Sections @(
        @{ Name = 'Patch verdicts'; Rows = $kbRows; Columns = @('Server', 'KB', 'PatchType', 'Verdict', 'Reason', 'File', 'Light') },
        @{ Name = 'Software'; Rows = $software; Columns = @('Server', 'Product', 'Version', 'Publisher', 'Installed', 'Verdict', 'Reason', 'Light') }))
}

# ---------------------------------------------------------------------
#  The tab
# ---------------------------------------------------------------------
function New-PatchingConsole {
    param($Tabs)
    $tab = Register-ConsoleTab -Tabs $Tabs -Console 'Patching' -Text (Get-ConsoleName 'Patching')

    # Fill control first, then the docked edges (WinForms docks the last-added control first).
    $split = New-Object System.Windows.Forms.SplitContainer
    $split.Dock = 'Fill'; $split.Orientation = 'Horizontal'
    $tab.Controls.Add($split)

    $lv = New-Object System.Windows.Forms.ListView
    $lv.View = 'Details'; $lv.CheckBoxes = $true; $lv.FullRowSelect = $true; $lv.GridLines = $true
    $lv.Dock = 'Fill'; $lv.HideSelection = $false; $lv.ShowItemToolTips = $true
    # $this = the control that raised the event; a local such as $lv is gone by the time the event fires
    $lv.Add_DoubleClick({
        if ($script:Gui['Busy']) { Show-BusyOffer 'Busy - the details window is available again when the current action finishes'; return }
        if ($this.SelectedItems.Count -gt 0) { Show-ServerDetails -Name $this.SelectedItems[0].Text }
    })
    # a rebuild re-ticks hundreds of rows: those events are skipped (PatchRebuilding); a click counts the ticked servers (Get-CheckedServers)
    $lv.Add_ItemChecked({ if ($script:Gui['PatchRebuilding'] -or $script:GridSorting) { return }; $script:Gui['CountLabel'].Text = ('{0} server row(s) shown, {1} ticked' -f $this.Items.Count, (Get-CheckedServers).Count); Start-SoftwareGridRefresh })   # servers, as the rebuild counts them: a server in two groups is two rows, one tick
    $lv.Add_Resize({ Resize-GridFillColumn -Grid $this })
    Enable-GridSort -Grid $lv   # a click on a heading sorts the rows by that column
    Set-GridTickOnBoxOnly -Grid $lv
    $serverHead = New-GridHeader -Heading 'SERVERS' -Detail '0 server row(s) shown, 0 ticked' -Tip 'Tick with the checkbox; double-click a row for its full page'
    $split.Panel1.Controls.Add($lv); $split.Panel1.Controls.Add($serverHead.Panel); $lv.BringToFront()   # the heading sits above the grid (a label on the toolbar is clipped at the default window width)
    $script:Gui['CountLabel'] = $serverHead.Info
    $script:Gui['ServerList'] = $lv

    # software grid underneath the server grid
    $softPanel = New-Object System.Windows.Forms.Panel; $softPanel.Dock = 'Fill'
    $softHead = New-GridHeader -Heading 'SOFTWARE ON THE SERVERS SHOWN' -Detail 'nothing collected yet - a status check lists every product and its currency' -Tip 'Currency verdicts against data\known-apps.psd1 and the fleet'
    # placed while the strip is still 200 px wide and anchored Right, so it keeps that distance from the right edge as the strip grows
    $showAll = New-Object System.Windows.Forms.CheckBox; $showAll.Text = 'Show all verdicts'; $showAll.AutoSize = $true; $showAll.Location = New-Object System.Drawing.Point(10, 4); $showAll.Anchor = 'Top, Right'
    $script:Gui['Tips'].SetToolTip($showAll, 'Unticked: only products needing attention')
    $showAll.Add_CheckedChanged({ Update-SoftwareGrid })
    $softHead.Panel.Controls.Add($showAll); $script:Gui['SoftwareShowAll'] = $showAll
    # the detail text stops short of the tick box (a long line ran under it) and ends in "..." when it is cut
    $softHead.Info.AutoSize = $false; $softHead.Info.AutoEllipsis = $true; $softHead.Info.Height = 18
    $softHead.Panel.Add_Resize({ $info = $script:Gui['SoftwareLabel']; $box = $script:Gui['SoftwareShowAll']; if ($info -and $box) { $info.Width = [Math]::Max(60, $box.Left - $info.Left - 8) } })
    $softGrid = New-ConsoleGrid -NoCheckBoxes -Columns @(@{ Name = 'Server'; Width = 160 }, @{ Name = 'Product'; Width = 300 }, @{ Name = 'Version'; Width = 110 }, @{ Name = 'Publisher'; Width = 160 }, @{ Name = 'Installed'; Width = 85 }, @{ Name = 'Verdict'; Width = 90 }, @{ Name = 'Reason'; Width = 420; Fill = $true })
    $softPanel.Controls.Add($softGrid); $softPanel.Controls.Add($softHead.Panel); $softGrid.BringToFront()
    $split.Panel2.Controls.Add($softPanel)
    $script:Gui['SoftwareGrid'] = $softGrid; $script:Gui['SoftwareLabel'] = $softHead.Info

    # ---- right panel: patches + the big buttons ----
    # 420 px wide so a patch line ("KB5126655  Windows  584.6 MB  Server 2022") fits; AutoScroll
    # so the lower buttons stay reachable on a small window.
    # A Splitter docked Right, added BEFORE the panel it resizes (WinForms docks the later-added control first,
    # so the panel takes the edge and the splitter sits on the panel's inner side): drag it to resize the panel.
    $divider = New-Object System.Windows.Forms.Splitter
    $divider.Dock = 'Right'; $divider.Width = 6; $divider.BackColor = 'Gainsboro'; $divider.MinSize = 320; $divider.MinExtra = 500
    $tab.Controls.Add($divider)
    $right = New-Object System.Windows.Forms.Panel
    $right.Dock = 'Right'; $right.Width = 420; $right.Padding = New-Object System.Windows.Forms.Padding(8); $right.AutoScroll = $true
    $tab.Controls.Add($right)
    $script:Gui['RightPanels'] += $right   # the window's first size shows every control of it (Get-ToolkitStartSize)

    $lblP = New-Object System.Windows.Forms.Label
    $lblP.Text = 'Patches found in \patches  (tick the ones to install):'; $lblP.Location = New-Object System.Drawing.Point(10, 8); $lblP.AutoSize = $true
    $right.Controls.Add($lblP)
    $patchList = New-Object System.Windows.Forms.CheckedListBox
    $patchList.Location = New-Object System.Drawing.Point(10, 30); $patchList.Size = New-Object System.Drawing.Size(395, 150); $patchList.CheckOnClick = $true; $patchList.HorizontalScrollbar = $true
    $right.Controls.Add($patchList)
    $script:Gui['PatchList'] = $patchList

    $right.Controls.Add((New-GuiButton -Text 'Open patches folder' -X 10 -Y 188 -W 130 -ReadOnly -Tip 'Opens the \patches folder in Explorer' -OnClick {
        Invoke-GuiAction -Name 'Open patches folder' -NoRepaint -ReadOnly -Action { Invoke-Item -LiteralPath $script:Config.PatchFolder } }))
    $right.Controls.Add((New-GuiButton -Text 'Today''s log' -X 145 -Y 188 -W 90 -ReadOnly -Tip 'Opens logs\Patcher-YYYYMMDD.log in Notepad' -OnClick {
        Invoke-GuiAction -Name 'Open log' -NoRepaint -ReadOnly -Action {
            if (-not (Test-Path -LiteralPath (Get-PatchLogPath))) { Write-PatchLog 'Log file created' 'INFO' }
            Start-Process notepad.exe -ArgumentList ('"{0}"' -f (Get-PatchLogPath)) } }))
    $right.Controls.Add((New-GuiButton -Text 'Where do I get patches?' -X 240 -Y 188 -W 165 -ReadOnly -Tip 'The companion tools, or by hand from the Microsoft Update Catalog' -OnClick {
        Invoke-GuiAction -Name 'Patch how-to' -ReadOnly -Action {
            if (-not (Test-GuiDialogAllowed 'The how-to window')) { return }
            $page = New-HowToHtml -Title 'Where do I get patches?' -Subtitle 'on a machine that has internet: the companion tools, or by hand - then the files are carried into the patches sub-folders' -Console 'Patching' -Notes $script:PatchHowTo
            Show-DetailsWindow -Title 'Finding and downloading patches' -Html $page -Actions @((Get-CompanionFolderAction)) } }))

    # after PATCH IT!: keep asking the servers (every N s, N changeable mid-run) or untick and come back later - the runs are
    # tasks on the servers.  The controls are placed after they are on the panel, so their widths (and the display scaling)
    # are known: a fixed position put the box over the text on a scaled screen.
    $auto = New-Object System.Windows.Forms.CheckBox; $auto.Text = 'Auto-check status every'; $auto.AutoSize = $true; $auto.Checked = [bool]$script:Config.AutoCheckInstalls
    $script:Gui['Tips'].SetToolTip($auto, 'Ticked: the tool keeps asking the installing servers for results')
    $auto.Add_Click({ if ($this.Checked) { Request-PatchWatch } })   # a click only: the Settings tab setting the box starts nothing
    $every = New-Object System.Windows.Forms.NumericUpDown; $every.Minimum = 10; $every.Maximum = 3600; $every.Value = [math]::Min(3600, [math]::Max(10, [int]$script:Config.ProgressEverySec)); $every.Width = 64
    $script:Gui['Tips'].SetToolTip($every, 'Seconds between checks; can be changed while watching')
    $everyUnit = New-Object System.Windows.Forms.Label; $everyUnit.Text = 'seconds'; $everyUnit.AutoSize = $true
    $right.Controls.AddRange(@($auto, $every, $everyUnit))   # the 'come back later' part is the tool tip and the Help page: the row has no room for it
    # the window's font first: the panel is not under the form yet while the console is built, and a width measured
    # with the default font is 10 px short of the real one (the box sat on the text)
    foreach ($ctl in @($auto, $every, $everyUnit)) { $ctl.Font = $script:Gui['Form'].Font }
    $auto.Location = New-Object System.Drawing.Point(10, 240)
    $every.Location = New-Object System.Drawing.Point(($auto.Left + $auto.PreferredSize.Width + 8), 237)
    $everyUnit.Location = New-Object System.Drawing.Point(($every.Left + $every.Width + 6), 240)
    $script:Gui['AutoCheckBox'] = $auto; $script:Gui['AutoCheckEvery'] = $every
    # the Trellix Agent (field test, October 2026): ticked, PATCH IT! sets the two ePO agent services to Disabled and stops
    # them on each server before the install; the two wheat buttons under the Reboot row start or stop them by hand
    $agentBox = New-Object System.Windows.Forms.CheckBox; $agentBox.Text = 'Stop the Trellix Agent services first'; $agentBox.AutoSize = $true; $agentBox.Checked = [bool]$script:Config.StopTrellixAgentForInstall
    $agentBox.Font = $script:Gui['Form'].Font; $agentBox.Location = New-Object System.Drawing.Point(10, 266)
    $script:Gui['Tips'].SetToolTip($agentBox, 'Ticked: the Trellix Agent services are stopped before the install')
    $right.Controls.Add($agentBox); $script:Gui['TrellixStopBoxPatching'] = $agentBox
    $btnPatch = New-GuiButton -Text 'PATCH IT!  (ticked KBs, ticked servers)' -X 10 -Y 294 -W 395 -H 50 -Colour 'Tomato' -Tip 'Pre-flight, the plan, the change record, then the confirmations' -OnClick {
        Invoke-GuiAction -Name 'Install' -Action {
            $servers = Get-CheckedServers; $patches = Get-CheckedPatches
            if ($servers.Count -eq 0) { $null = Show-PatcherMessage -Text 'Tick at least one server first.' -Icon 'Warning'; return }
            if ($patches.Count -eq 0) { $null = Show-PatcherMessage -Text 'Tick at least one patch first.' -Icon 'Warning'; return }
            # Only real result objects count (anything else in the output stream would be a leaked pop-up value).
            $servers = @(Confirm-ServerLocks -Servers $servers -Action 'PATCH IT!'); if ($servers.Count -eq 0) { return }   # the update lock of each server (15-Sessions.ps1)
            $results = @()
            # the lock stays where this run did something (a result, or a run noted), not on a server the plan left alone
            try { $results = @(Install-PatchOnServers -ComputerName $servers -Patches $patches | Where-Object { $_ -is [psobject] -and $_.PSObject.Properties['Success'] }) } finally { Complete-ServerLocks -Servers $servers -Changed @($results | ForEach-Object { [string]$_.Computer }) }
            Show-InstallOutcome -Results $results
        }
    }
    $btnPatch.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
    $right.Controls.Add($btnPatch)

    $right.Controls.Add((New-GuiButton -Text 'STAGE ONLY  (ticked)' -X 10 -Y 352 -W 195 -H 34 -Colour 'LightSteelBlue' -Tip 'Copies and verifies the ticked patches; nothing is installed' -OnClick {
        Invoke-GuiAction -Name 'Stage patches' -Action {
            $servers = Get-CheckedServers; $patches = Get-CheckedPatches
            if ($servers.Count -eq 0) { $null = Show-PatcherMessage -Text 'Tick at least one server first.' -Icon 'Warning'; return }
            if ($patches.Count -eq 0) { $null = Show-PatcherMessage -Text 'Tick at least one patch first.' -Icon 'Warning'; return }
            $servers = @(Confirm-ServerLocks -Servers $servers -Action 'STAGE ONLY'); if ($servers.Count -eq 0) { return }   # the update lock of each server (15-Sessions.ps1)
            try { $null = Copy-PatchToServers -ComputerName $servers -Patches $patches } finally { Complete-ServerLocks -Servers $servers -Release }
        }
    }))
    $right.Controls.Add((New-GuiButton -Text 'Reboot (ticked)' -X 210 -Y 352 -W 195 -H 34 -Colour 'Khaki' -Tip 'Fresh status first; only servers pending a reboot by default' -OnClick {
        Invoke-GuiAction -Name 'Reboot' -Action {
            $servers = Get-CheckedServers
            if ($servers.Count -eq 0) { $null = Show-PatcherMessage -Text 'Tick at least one server first.' -Icon 'Warning'; return }
            $servers = @(Confirm-ServerLocks -Servers $servers -Action 'Reboot'); if ($servers.Count -eq 0) { return }   # the update lock of each server (15-Sessions.ps1)
            try { Restart-PatchedServers -ComputerName $servers } finally { Complete-ServerLocks -Servers $servers -Release }   # a reboot opens nothing: where it was sent the lock goes with it, and a lock that was open before stays where it was not sent
        }
    }))
    $right.Controls.Add((New-GuiButton -Text 'Start Trellix Agent (ticked)' -X 10 -Y 392 -W 195 -H 30 -Colour 'Wheat' -Tip 'Sets masvc and macmnsvc to Automatic and starts them' -OnClick {
        Invoke-GuiAction -Name 'Trellix Agent start' -Action {
            $servers = Get-CheckedServers
            if ($servers.Count -eq 0) { $null = Show-PatcherMessage -Text 'Tick at least one server first.' -Icon 'Warning'; return }
            $servers = @(Confirm-ServerLocks -Servers $servers -Action 'Trellix Agent start'); if ($servers.Count -eq 0) { return }   # the update lock of each server (15-Sessions.ps1)
            try { $null = Set-TrellixAgentOnServers -ComputerName $servers -Mode start } finally { Complete-ServerLocks -Servers $servers -Release }
        }
    }))
    $right.Controls.Add((New-GuiButton -Text 'Stop Trellix Agent (ticked)' -X 210 -Y 392 -W 195 -H 30 -Colour 'Wheat' -Tip 'Sets masvc and macmnsvc to Disabled and stops them' -OnClick {
        Invoke-GuiAction -Name 'Trellix Agent stop' -Action {
            $servers = Get-CheckedServers
            if ($servers.Count -eq 0) { $null = Show-PatcherMessage -Text 'Tick at least one server first.' -Icon 'Warning'; return }
            $servers = @(Confirm-ServerLocks -Servers $servers -Action 'Trellix Agent stop'); if ($servers.Count -eq 0) { return }   # the update lock of each server (15-Sessions.ps1)
            try { $null = Set-TrellixAgentOnServers -ComputerName $servers -Mode stop } finally { Complete-ServerLocks -Servers $servers -Release }
        }
    }))
    $right.Controls.Add((New-GuiButton -Text 'Test WinRM port (ticked)' -X 10 -Y 428 -W 195 -H 30 -Colour 'LightSkyBlue' -ReadOnly -Tip ('Test-WSMan: is {0} answering? No credentials needed' -f (Get-WinRMPortText)) -OnClick {
        Invoke-GuiAction -Name 'WinRM test' -ReadOnly -Action {
            $servers = Get-CheckedServers
            if ($servers.Count -eq 0) { Show-GuiNotice 'Tick at least one server first.'; return }
            foreach ($s in $servers) { Test-ServerWinRM -ComputerName $s | Out-Null }
        }
    }))
    $right.Controls.Add((New-GuiButton -Text 'Analyse a failure (ticked)' -X 210 -Y 428 -W 195 -H 30 -Colour 'LightSkyBlue' -ReadOnly -Tip 'Reads the server''s own logs after a failed install (read-only)' -OnClick {
        Invoke-GuiAction -Name 'Failure analysis' -ReadOnly -Action {
            $servers = Get-CheckedServers
            if ($servers.Count -eq 0) { Show-GuiNotice 'Tick the server(s) whose install failed first.'; return }
            Show-FailureAnalysis -ComputerName $servers
        }
    }))
    $right.Controls.Add((New-GuiButton -Text 'Report (HTML + CSV)' -X 10 -Y 464 -W 195 -H 30 -ReadOnly -Tip 'Writes reports\Patching-<date>.html and .csv for the servers shown' -OnClick {
        Invoke-GuiAction -Name 'Patching report' -NoRepaint -ReadOnly -Action { Show-ReportDone -Report (Export-PatchingReport) }
    }))
    $right.Controls.Add((New-GuiButton -Text 'Open reports folder' -X 210 -Y 464 -W 195 -H 30 -ReadOnly -OnClick { Invoke-GuiAction -Name 'Open reports folder' -NoRepaint -ReadOnly -Action { Open-ReportFolder } }))

    $right.Controls.Add((New-GuiButton -Text 'Change log' -X 10 -Y 500 -W 195 -H 30 -ReadOnly -Tip 'Every install, removal and reboot with its change record' -OnClick {
        Invoke-GuiAction -Name 'Change log' -NoRepaint -ReadOnly -Action { Show-ChangeLogWindow } }))
    $right.Controls.Add((New-GuiButton -Text 'Help' -X 210 -Y 500 -W 195 -H 30 -ReadOnly -Tip 'A page with an example of every row colour, column, KB cell and button' -OnClick {
        Invoke-GuiAction -Name 'Patching help' -ReadOnly -Action { Show-ConsoleHelp -Console 'Patching' -Html (Get-PatchingHelpHtml) } }))

    # no colour key on the panel: the Help page has every colour with an example, the tool tips the rest
    # every full-width control follows the panel when the divider is dragged
    foreach ($c in $right.Controls) { if ($c.Width -ge 390) { $c.Anchor = 'Top, Left, Right' } }
    Register-PanelButtonRows -Panel $right -Name 'PatchingRight'   # the two- and three-button rows follow the width too
    # the Trellix box and buttons: a band each, taken away - the gap closed - while Trellix is not in use (Update-TrellixShown)
    Add-PanelBand -Panel $right -Controls @($script:Gui['TrellixStopBoxPatching']) -Height 28 -Kind 'Trellix'
    Add-PanelBand -Panel $right -Controls @($right.Controls | Where-Object { $_ -is [System.Windows.Forms.Button] -and $_.Text -like '*Trellix Agent (ticked)' }) -Height 36 -Kind 'Trellix'

    # ---- toolbar ----
    $toolbar = New-ConsoleToolbar -Tab $tab
    $combo = New-GroupPicker -Toolbar $toolbar -OnChange { Update-ServerList; Update-SoftwareGrid }
    $script:Gui['GroupCombo'] = $combo

    $toolbar.Controls.Add((New-GuiButton -Text 'Reload lists + patches' -X 235 -Y 8 -W 150 -Tip 'Re-reads the *.txt group files and the patches folders' -OnClick {
        Invoke-GuiAction -Name 'Reload' -Action { Initialize-ToolkitData }
    }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Check status (ticked)' -X 390 -Y 8 -W 150 -Colour 'LightSkyBlue' -ReadOnly -Tip 'WinRM status check of the ticked servers. Works during an install.' -OnClick {
        Invoke-GuiAction -Name 'Status check' -ReadOnly -Action {
            $servers = Get-CheckedServers
            if ($servers.Count -eq 0) { Show-GuiNotice 'Tick at least one server first (or use "Check status (all shown)").'; return }
            Get-ServerStatus -ComputerName $servers | Out-Null
            Get-ServerInventory -ComputerName $servers | Out-Null   # the inventory always rides along (roles, software, .NET, SQL, Exchange)
            Show-TrellixAgentWarning -Servers $servers   # the agent services off on a server: the warning the scan owes
        }
    }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Check status (all shown)' -X 545 -Y 8 -W 150 -Colour 'LightSkyBlue' -ReadOnly -Tip 'Works during an install.' -OnClick {
        Invoke-GuiAction -Name 'Status check' -ReadOnly -Action {
            $all = @(Get-GridAllKeys -Grid $script:Gui['ServerList'])
            if ($all.Count -eq 0) { Show-GuiNotice 'No servers in the list. Add names to a PatchGroup-*.txt file and reload.'; return }
            Get-ServerStatus -ComputerName $all | Out-Null
            Get-ServerInventory -ComputerName $all | Out-Null
            Show-TrellixAgentWarning -Servers $all
        }
    }))
    # the saved data of the ticked servers, wiped (Remove-ServerResults): every collector's result and the results file - the
    # consoles show them as not checked until the next check
    $toolbar.Controls.Add((New-GuiButton -Text 'Clear saved data (ticked)' -X 702 -Y 13 -W 170 -H 30 -Tip 'Forgets the saved results of the ticked servers' -OnClick {
        Invoke-GuiAction -Name 'Clear saved data' -Action { Clear-ServerResultsDialog } }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Tick all' -X 900 -Y 8 -W 70 -ReadOnly -OnClick { Set-GridChecks -Grid $script:Gui['ServerList'] -Checked $true }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Untick all' -X 975 -Y 8 -W 75 -ReadOnly -OnClick { Set-GridChecks -Grid $script:Gui['ServerList'] -Checked $false }))
    # the accounts the servers are asked with (ACCOUNTS, 05-WinRM.ps1): one window to add them, assign them to group files,
    # domains or servers, and enter their passwords
    $toolbar.Controls.Add((New-GuiButton -Text 'Accounts...' -X 1055 -Y 8 -W 95 -Tip 'Add accounts, assign them to groups or servers, enter passwords' -OnClick {
        Invoke-GuiAction -Name 'Accounts' -Action { Show-AccountsWindow } }))
    # servers the hub cannot reach over WinRM (winrm: no): a small block of their own at the end of the row, in the order
    # of the work - mark them, write the copy they run themselves, take their results in.  The row ends at 1415 px: it
    # fits a full-screen window at 125 % on a 1920 px screen
    $toolbar.Controls.Add((New-GuiButton -Text 'Mark winrm: no (ticked)' -X 1160 -Y 5 -W 255 -H 22 -Colour 'LightGreen' -Tip 'Writes "; winrm: no" on the ticked servers'' lines, or takes it off' -OnClick {
        Invoke-GuiAction -Name 'Mark winrm: no' -Action { Set-RemoteDisabledMarkDialog } }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Copy for a server' -X 1160 -Y 31 -W 150 -H 22 -Colour 'LightGreen' -Tip 'A ready-to-carry copy of the toolkit per marked server' -OnClick {
        Invoke-GuiAction -Name 'Copy for a server' -Action { New-ServerCopyDialog } }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Import results' -X 1315 -Y 31 -W 100 -H 22 -Colour 'LightGreen' -Tip 'Takes the results files such copies wrote into every console' -OnClick {
        Invoke-GuiAction -Name 'Import results' -Action { Import-ResultsFilesDialog } }))
    # the row count sits above the grid (see the Panel1 block): the toolbar clips it at the default window width

    # ---- banner ----
    $banner = New-ConsoleBanner -Tab $tab -Console 'Patching' -Title ("{0}'S PATCH PALACE" -f $script:Config.OperatorName.ToUpper()) -Subtitle (Get-RandomQuip)
    $banner.Title.Add_Click({ $script:Gui['QuipLabel'].Text = Get-RandomQuip })
    $script:Gui['QuipLabel'] = $banner.Subtitle
    $split.BringToFront()
    $script:Gui['PatchSplit'] = $split
    $tab.Add_Resize({ try { $s = $script:Gui['PatchSplit']; $s.SplitterDistance = [int]($s.Height * 0.62) } catch { } })

    Register-ConsoleRefresher -Console 'Patching' -Refresh { Update-PatchList; Update-ServerList; Update-SoftwareGrid }
}
