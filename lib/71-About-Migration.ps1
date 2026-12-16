# =====================================================================
#  71-About-Migration.ps1  -  THE ABOUT CONSOLE: DATA FROM A PREVIOUS VERSION'S FOLDER
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  A new version arrives as a folder of its own.  What a site built up in the folder of the version before - its
#  server lists, the patch library, the software library, the security profile and tailoring, the SOE standards,
#  the settings, the applications and the links the team keeps, the saved results, the change log - is brought
#  across here: "Migrate from a previous version..." on the About tab.
#    * The previous folder is only READ.  Nothing in it is changed, moved or deleted: going back stays possible.
#    * Nothing of it is run.  Its version comes from the TEXT of its lib\01-Config.ps1 (parsed), its data files are
#      read as data.  No script and no file of lib\ is ever copied.
#    * Step by step, one kind of data at a time.  Each item is compared with what this folder holds - not here yet,
#      same, differs - and carries a tick.  A file that differs is replaced only when ticked, and what it replaces
#      is kept in state\migration\<time>\replaced\.
#    * What this version does with such data it does again, on the copy: patch files and installers are vetted by
#      THIS version (the previous version's vetting is not taken over), lists, settings, tailoring and SOE standards
#      go through this version's own readers, saved results through its own merge.  The report says what that found.
#    * One step goes to the servers, and only after a Yes and a change record: where the previous version kept
#      another folder on them (C:\PatchStaging before 2.5), Remove-OldToolkitFolder - the command of the Commands
#      tab - moves its records into the folder of this version and deletes it (Invoke-MigrationServerFolder).
#      Nothing else calls a server.  What else needs the servers - checking those whose results an older version
#      collected - is listed at the end, for the administrator to start from the consoles.
# ---------------------------------------------------------------------
#  REVIEW RECORD  -  71-About-Migration.ps1
#  New 2026-12-03 (version 2.4).
#  Full code review of version 2.4, 2026-12-03 (CR21, see CODE-REVIEW.md).  Changed here: CR21-18 the change log is
#  merged under one handle and never loses a row another window writes meanwhile; CR21-19 logs and reports of the
#  same name that differ here are named, never called "all here"; CR21-20 product names the previous catalogue
#  protects from UNINSTALL are named; CR21-21 and CR21-23 a file this version cannot read as JSON, as a server list
#  or as a change log takes no tick; CR21-22 an open run is noted only where none is noted; CR21-24 a read-only mark
#  is not carried over; CR21-25 the report is written whatever breaks off after the copy; CR21-26 no script in any
#  walk, package entries compared by case, a stale vetting note removed first; CR21-30 a folder whose version cannot
#  be read, or is no version number, is refused - it was taken for an older one.
#  Version 2.5: each administrator's list of accounts (settings\accounts\, names only) comes across as files, and so
#  do the settings of the tasks of Task Scheduler (settings\tasks.json).
#  2026-12-15 (CR38): the folder on the servers has another name from 2.5 on.  After the copy, a Yes and a change
#  record, Remove-OldToolkitFolder runs on the servers of the lists; the report says what became of the folder, by
#  outcome.  The value itself is no longer a line of "Left for the administrator".
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : ___cf___________________________   Date : ______4-12-26________
#  Verdict    : [ ] Approved   [x] Approved with comments   [ ] Changes required
#  Comments   : Updated to cover new version migration only - blocking new to old logic.
#    -
# =====================================================================

function Test-MigrationOffered {
    # Not on a copy for a server: it works from the hub's folders and keeps no lists or library of its own
    return (-not $script:SpokeMode)
}

function Get-MigrationTarget {
    # Where each kind of data lives in THIS copy - one table, so the comparison and the copy cannot disagree
    $stateRoot = Split-Path -Path (Get-StateFolder) -Parent
    return @{
        Root      = [string]$script:RootFolder
        Lists     = [string]$script:RootFolder
        Patches   = [string]$script:Config.PatchFolder
        Software  = [string]$script:Config.SoftwareFolder
        Catalogue = (Join-Path $script:Config.DataFolder 'software-packages.psd1')
        Security  = [string]$script:Config.SecurityFolder
        Soe       = [string]$script:Config.SoeFolder
        Settings  = (Split-Path -Path $script:Config.SettingsFile -Parent)
        Results   = (Get-StateFolder)
        Changes   = [string]$script:Config.ChangeLogFolder
        Logs      = [string]$script:Config.LogFolder
        Reports   = [string]$script:Config.ReportFolder
        Signing   = (Join-Path $script:RootFolder 'signing')
        Kept      = (Join-Path $stateRoot 'migration')
    }
}

function Get-MigrationSourcePaths {
    # The same kinds of data in a previous version's folder: where every version so far has kept them
    param([string]$Root)
    return @{
        Root = $Root; Lists = $Root
        Patches = (Join-Path $Root 'patches'); Software = (Join-Path $Root 'software'); Catalogue = (Join-Path $Root 'data\software-packages.psd1')
        Security = (Join-Path $Root 'security'); Soe = (Join-Path $Root 'soe'); Settings = (Join-Path $Root 'settings')
        Results = (Join-Path $Root 'state\servers'); Changes = (Join-Path $Root 'changes'); Logs = (Join-Path $Root 'logs')
        Reports = (Join-Path $Root 'reports'); Signing = (Join-Path $Root 'signing')
    }
}

function ConvertTo-ToolkitVersion {
    # '2.3' -> version 2.3, '1' -> 1.0; $null when the text is not a version
    param([string]$Text)
    $t = ([string]$Text).Trim()
    if ($t -match '^\d+$') { $t += '.0' }
    $v = $null
    if ([version]::TryParse($t, [ref]$v)) { return $v }
    return $null
}

function Read-ToolkitConfigText {
    # The plain values of the $script:Config table of a lib\01-Config.ps1, from its TEXT: the file is parsed, never run.
    # Only constants come back - text, numbers, $true and $false; a value that is computed is left out.
    param([string]$Path)
    $values = @{}
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $values }
    $tokens = $null; $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tokens, [ref]$errors)
    $config = $null
    foreach ($table in @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.HashtableAst] }, $true))) {
        if (@($table.KeyValuePairs | Where-Object { ([string]$_.Item1.Extent.Text).Trim("'", '"') -in 'ToolName', 'PatchFolder' }).Count -gt 0) { $config = $table; break }
    }
    if (-not $config) { return $values }
    foreach ($pair in $config.KeyValuePairs) {
        $key = ([string]$pair.Item1.Extent.Text).Trim("'", '"')
        $expr = $null
        $st = $pair.Item2
        if ($st -is [System.Management.Automation.Language.PipelineAst] -and $st.PipelineElements.Count -eq 1 -and $st.PipelineElements[0] -is [System.Management.Automation.Language.CommandExpressionAst]) { $expr = $st.PipelineElements[0].Expression }
        if ($expr -is [System.Management.Automation.Language.StringConstantExpressionAst]) { $values[$key] = [string]$expr.Value }
        elseif ($expr -is [System.Management.Automation.Language.ConstantExpressionAst]) { $values[$key] = $expr.Value }
        elseif ($expr -is [System.Management.Automation.Language.VariableExpressionAst] -and [string]$expr.VariablePath.UserPath -in 'true', 'false') { $values[$key] = ([string]$expr.VariablePath.UserPath -eq 'true') }
    }
    return $values
}

function Read-MigrationJson {
    # A JSON file of the previous folder as an object; $null when it is not there or is not JSON.  Quiet: what it means
    # is said where it is used
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    try { return ([System.IO.File]::ReadAllText($Path) | ConvertFrom-Json -ErrorAction Stop) } catch { return $null }
}

function Get-MigrationSource {
    # The folder of a previous version, looked at: is it one, which version does it hold, what stands in the way.
    # Returns Ok, Reason (when not), Root, Version, Launcher, Config (its plain config values), Findings (lines).
    param([string]$Path)
    $out = [ordered]@{ Ok = $false; Reason = ''; Root = ''; Version = ''; Launcher = ''; Config = @{}; Findings = @() }
    $p = ([string]$Path).Trim().Trim('"')
    if (-not $p) { $out.Reason = 'no folder was chosen'; return [pscustomobject]$out }
    try { $p = [System.IO.Path]::GetFullPath($p).TrimEnd('\') } catch { $out.Reason = 'not a usable path'; return [pscustomobject]$out }
    $out.Root = $p
    if (-not (Test-Path -LiteralPath $p -PathType Container)) { $out.Reason = 'the folder does not exist'; return [pscustomobject]$out }
    $mine = [System.IO.Path]::GetFullPath([string]$script:RootFolder).TrimEnd('\')
    if ($p -ieq $mine) { $out.Reason = 'this is the folder of this copy - choose the folder of the version before it'; return [pscustomobject]$out }
    if (($p + '\').StartsWith($mine + '\', [System.StringComparison]::OrdinalIgnoreCase) -or ($mine + '\').StartsWith($p + '\', [System.StringComparison]::OrdinalIgnoreCase)) { $out.Reason = 'the folder lies inside this copy, or this copy inside it - a previous version has a folder of its own'; return [pscustomobject]$out }
    foreach ($name in 'Start-WinRMToolkit.ps1', 'Start-OfflinePatcher.ps1') { if (Test-Path -LiteralPath (Join-Path $p $name) -PathType Leaf) { $out.Launcher = $name; break } }
    if (-not $out.Launcher -or -not (Test-Path -LiteralPath (Join-Path $p 'lib\01-Config.ps1') -PathType Leaf)) { $out.Reason = 'not a folder of the toolkit: no Start-WinRMToolkit.ps1 with its lib\01-Config.ps1 in it'; return [pscustomobject]$out }
    $spoke = Read-MigrationJson -Path (Join-Path $p 'settings\spoke.json')
    if ($spoke -and $spoke.PSObject.Properties['ServerCopy'] -and $spoke.ServerCopy) { $out.Reason = 'a copy for a server: it keeps no lists or library of its own - choose the folder it was written from'; return [pscustomobject]$out }
    try { $out.Config = Read-ToolkitConfigText -Path (Join-Path $p 'lib\01-Config.ps1') } catch { $out.Config = @{} }
    $out.Version = [string]$out.Config['ToolVersion']
    if (-not $out.Version -and $out.Launcher -eq 'Start-OfflinePatcher.ps1') { $out.Version = '1' }
    $theirs = ConvertTo-ToolkitVersion -Text $out.Version
    $ours = ConvertTo-ToolkitVersion -Text ([string]$script:Config.ToolVersion)
    # Data goes from an older version to a newer one, never back - and the folder has to show that it is the older one.
    # Every version since 2.0 states its version as plain text in lib\01-Config.ps1, and version 1 is known by its
    # launcher: a folder whose version is not there, or is no version number, is none of them - a later version that
    # states it another way, most likely - and taken "for an older one" its data would go into an older tool.
    if (-not $out.Version) { $out.Reason = ('its version could not be read from lib\01-Config.ps1, so it cannot be told from a version newer than this copy ({0}): data goes from an older version to a newer one' -f $script:Config.ToolVersion); return [pscustomobject]$out }
    if (-not $theirs -or -not $ours) { $out.Reason = ('its version reads "{0}", which cannot be compared with the version of this copy ({1}): data goes from an older version to a newer one' -f $out.Version, $script:Config.ToolVersion); return [pscustomobject]$out }
    if ($theirs -gt $ours) { $out.Reason = ('it holds version {0}, newer than this copy ({1}): data goes from an older version to a newer one' -f $out.Version, $script:Config.ToolVersion); return [pscustomobject]$out }
    if ($theirs -eq $ours) { $out.Findings += ('it holds the same version as this copy ({0})' -f $out.Version) }
    # windows that are open now: here they read lists, settings and tailoring at their start; there they may still change things
    $se = $script:Session
    if ($se) { $others = @($se.Others | Where-Object { [string]$_.Id -ne [string]$se.Id }).Count; if ($others -gt 0) { $out.Findings += ('{0} other window(s) have this copy open: they read lists and settings at their start' -f $others) } }
    $live = @(Get-ChildItem -LiteralPath (Join-Path $p 'state\sessions') -Filter '*.json' -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTimeUtc -gt [datetime]::UtcNow.AddSeconds(-60) }).Count
    if ($live -gt 0) { $out.Findings += ('{0} window(s) of the previous version look open: what they change from now on is not brought across' -f $live) }
    $out.Ok = $true
    return [pscustomobject]$out
}

# ---------------------------------------------------------------------
#  THE COMPARISON: one item per thing that can be brought across
# ---------------------------------------------------------------------
function Format-MigrationSize {
    param([long]$Bytes)
    if ($Bytes -ge 1GB) { return ('{0:N1} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 10MB) { return ('{0:N0} MB' -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1MB) { return ('{0:N1} MB' -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB) { return ('{0:N0} KB' -f ($Bytes / 1KB)) }
    return ('{0} bytes' -f $Bytes)
}

function Format-MigrationFile {
    # "2026-11-20 14:02, 12 KB"
    param($File)
    if (-not $File) { return '' }
    return ('{0}, {1}' -f $File.LastWriteTime.ToString('yyyy-MM-dd HH:mm'), (Format-MigrationSize -Bytes $File.Length))
}

function Test-MigrationSameBytes {
    # Two small files, byte for byte
    param([string]$Left, [string]$Right)
    $a = [System.IO.File]::ReadAllBytes($Left); $b = [System.IO.File]::ReadAllBytes($Right)
    if ($a.Length -ne $b.Length) { return $false }
    return [System.Linq.Enumerable]::SequenceEqual([byte[]]$a, [byte[]]$b)
}

function Test-MigrationSameFile {
    # Two files of one name (a log of the day both versions wrote, a report): the same when they are as long as each
    # other and - up to 64 MB - hold the same bytes; above that the length decides, as it does for the libraries
    param($Left, $Right)
    if ([long]$Left.Length -ne [long]$Right.Length) { return $false }
    if ([long]$Left.Length -gt 64MB) { return $true }
    return (Test-MigrationSameBytes -Left $Left.FullName -Right $Right.FullName)
}

function Test-MigrationScriptName {
    # A file that is a script by its name.  The walks through the libraries and the history folders leave such a file
    # where it is: no script is ever copied, wherever it lies in the previous folder.
    param([string]$Name)
    return ([System.IO.Path]::GetExtension([string]$Name) -in '.ps1', '.psm1', '.psd1', '.ps1xml', '.cmd', '.bat', '.vbs', '.vbe', '.js', '.jse', '.wsf', '.wsh', '.hta')
}

function New-MigrationItem {
    # One row of a step.  State: New (not here yet), Same, Differs.  The first five properties are the columns of the
    # window; Cells colours the Compared cell alone - green for what is in place already, khaki for a choice to make.
    param([string]$Step, [string]$Item, [string]$State, [string]$Previous = '', [string]$Here = '', [string]$Differs = '', [bool]$Tick = $false, [string]$Kind = 'file', [string]$From = '', [string]$To = '', [long]$Bytes = 0, $Data = $null)
    $word = 'Not here yet'; $cells = @{}
    if ($State -eq 'Same') { $word = 'Same'; $cells['Compared'] = 'LightGreen'; $Tick = $false }
    elseif ($State -eq 'Differs') { $word = 'Differs'; $cells['Compared'] = 'Khaki' }
    return [pscustomobject]@{ Compared = $word; Item = $Item; 'Previous version' = $Previous; 'This copy' = $Here; 'What differs' = $Differs
                              Step = $Step; State = $State; Tick = $Tick; Kind = $Kind; From = $From; To = $To; Bytes = $Bytes; Data = $Data; Cells = $cells }
}

function Get-MigrationFileItem {
    # One file against the file of the same name here.  Small files are compared byte for byte; -BySize is for the
    # libraries, where a file of the same name and length is the same download.  Of two that differ the newer is
    # the one offered: ticked when it is the previous version's.
    param([string]$Step, [string]$From, [string]$To, [string]$Item = '', [switch]$BySize)
    $prev = Get-Item -LiteralPath $From
    if (-not $Item) { $Item = $prev.Name }
    $state = 'New'; $hereText = ''; $what = ''; $tick = $true
    if (Test-Path -LiteralPath $To -PathType Leaf) {
        $here = Get-Item -LiteralPath $To
        $hereText = Format-MigrationFile -File $here
        $same = $false; $unread = ''
        # a file that cannot be read this moment (another program has it open) is one row that says so, without a tick -
        # the comparison of everything else goes on
        try { if ($BySize) { $same = ($prev.Length -eq $here.Length) } else { $same = Test-MigrationSameBytes -Left $From -Right $To } } catch { $unread = Get-ShortError $_ }
        if ($unread) { $state = 'Differs'; $tick = $false; $what = 'could not be compared: ' + $unread }
        elseif ($same) { $state = 'Same'; $tick = $false; if ($BySize) { $what = 'same name and size' } }
        else {
            $state = 'Differs'
            $tick = ($prev.LastWriteTimeUtc -gt $here.LastWriteTimeUtc)
            $what = $(if ($tick) { 'the previous one is newer' } else { 'this one is newer' })
        }
    }
    return (New-MigrationItem -Step $Step -Item $Item -State $state -Previous (Format-MigrationFile -File $prev) -Here $hereText -Differs $what -Tick $tick -Kind 'file' -From $From -To $To -Bytes $prev.Length)
}

function Get-MigrationListNames {
    # The server names a list file holds, taken the way a list is read - for counting; nothing is logged
    param([string]$Path)
    $names = @{}
    foreach ($line in @(Get-Content -LiteralPath $Path -ErrorAction SilentlyContinue)) {
        $name = ((([string]$line -split '#', 2)[0]) -split ';', 2)[0].Trim()
        if ($name -and (Test-LooksLikeHostname $name)) { $names[$name.ToLower()] = $true }
    }
    return @($names.Keys)
}

function Get-MigrationListItems {
    param($Paths, $Target)
    $items = @()
    foreach ($f in @(Get-ChildItem -LiteralPath $Paths.Lists -Filter '*.txt' -File -ErrorAction SilentlyContinue | Where-Object { Test-GroupFileName -Name $_.Name } | Sort-Object Name)) {
        $it = Get-MigrationFileItem -Step 'Lists' -From $f.FullName -To (Join-Path $Target.Lists $f.Name)
        $theirs = @(Get-MigrationListNames -Path $f.FullName)
        # the reader's own rule (Read-GroupFile): a file with more lines that are no server names than lines that are is
        # not a server list - a note left in the previous root, the all-in-one text of version 1.  Offered without a tick.
        $odd = 0; if ($it.State -ne 'Same' -and $theirs.Count -gt 0) { $odd = Get-MigrationListOddLines -Path $f.FullName }
        if ($theirs.Count -eq 0) { if ($it.State -ne 'Same') { $it.'What differs' = 'no server name in it'; $it.Tick = $false } }
        elseif ($odd -gt $theirs.Count) { $it.'What differs' = ('not a server list for this version: {0} line(s) are not server names, {1} are' -f $odd, $theirs.Count); $it.Tick = $false }
        elseif ($it.State -eq 'New') { $it.'What differs' = ('{0} server(s)' -f $theirs.Count) }
        elseif ($it.State -eq 'Differs' -and [string]$it.'What differs' -notlike 'could not be compared*') {
            $ours = @(Get-MigrationListNames -Path $it.To)
            if ($ours.Count -eq 0) { $it.Tick = $true; $it.'What differs' = ('{0} server(s); the list here names none' -f $theirs.Count) }
            else { $it.'What differs' = ('{0}: {1} server(s) there, {2} here; {3} only there, {4} only here' -f $it.'What differs', $theirs.Count, $ours.Count, @($theirs | Where-Object { $ours -notcontains $_ }).Count, @($ours | Where-Object { $theirs -notcontains $_ }).Count) }
        }
        $items += $it
    }
    return $items
}

function Get-MigrationLibraryFiles {
    # The files of a library folder (patches\ or software\) with their path under it: not a vetting cache, not a
    # manual, not a download in progress or its lists, and never a script (Test-MigrationScriptName)
    param([string]$Folder)
    if (-not (Test-Path -LiteralPath $Folder -PathType Container)) { return @() }
    $base = $Folder.TrimEnd('\') + '\'
    return @(Get-ChildItem -LiteralPath $Folder -Recurse -File -ErrorAction SilentlyContinue | Sort-Object FullName | ForEach-Object {
        $rel = $_.FullName.Substring($base.Length)
        if (('\' + $rel) -notmatch '\\(_info|_incoming)\\' -and $_.Extension -notin '.part', '.migrating' -and $_.Name -notin 'README.txt', 'CHECKSUMS.txt', 'library-manifest.json', 'library-manifest.json.lock' -and -not (Test-MigrationScriptName -Name $_.Name)) { [pscustomobject]@{ File = $_; Relative = $rel } }
    })
}

function Read-MigrationPatchNote {
    # What the previous version recorded about a patch file, for as long as the record still fits the file (its size
    # and time): the SHA-256 it worked out - the copy made here is compared with it - and a few words for the list
    param([string]$InfoFolder, $File)
    $out = @{ Hash = ''; Text = '' }
    $cache = Join-Path $InfoFolder ($File.Name + '.txt')
    if (-not (Test-Path -LiteralPath $cache -PathType Leaf)) { return $out }
    $h = @{}
    foreach ($line in @(Get-Content -LiteralPath $cache -ErrorAction SilentlyContinue)) { if ([string]$line -match '^([A-Za-z]+)=(.*)$') { $h[$Matches[1]] = $Matches[2] } }
    if ([string]$h['Stamp'] -ne ('{0}|{1}' -f $File.Length, $File.LastWriteTimeUtc.Ticks)) { return $out }
    $out.Hash = [string]$h['Hash']
    $out.Text = (@([string]$h['TargetOs'], [string]$h['Kind']) | Where-Object { $_ }) -join ', '
    return $out
}

function Get-MigrationPatchItems {
    param($Paths, $Target)
    $items = @()
    foreach ($e in @(Get-MigrationLibraryFiles -Folder $Paths.Patches)) {
        $it = Get-MigrationFileItem -Step 'Patches' -From $e.File.FullName -To (Join-Path $Target.Patches $e.Relative) -Item $e.Relative -BySize
        $note = Read-MigrationPatchNote -InfoFolder (Join-Path $Paths.Patches '_info') -File $e.File
        $it.Data = @{ Hash = $note.Hash }
        if ($it.State -eq 'New' -and $note.Text) { $it.'What differs' = $note.Text }
        $items += $it
    }
    return $items
}

function Read-MigrationCatalogue {
    # A software catalogue as data ($null when it is not there or cannot be read as data): never run
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    try { return (Import-PowerShellDataFile -LiteralPath $Path -ErrorAction Stop) } catch { }
    try { return (Import-DataFileSafely -Path $Path) } catch { return $null }
}

function ConvertTo-MigrationText {
    # A catalogue value as one text, so two entries can be compared field by field
    param($Value)
    if ($null -eq $Value) { return '' }
    if ($Value -is [System.Collections.IDictionary]) { return ((@($Value.Keys | Sort-Object) | ForEach-Object { '{0}={1}' -f $_, (ConvertTo-MigrationText -Value $Value[$_]) }) -join ';') }
    if ($Value -is [array]) { return ((@($Value) | ForEach-Object { ConvertTo-MigrationText -Value $_ }) -join ',') }
    return [string]$Value
}

function Get-MigrationSoftwareItems {
    # The packages the previous catalogue registers (an entry this catalogue lacks is offered; one that differs keeps
    # this version's unless ticked - a new version may ship a corrected entry), then the installer files
    param($Paths, $Target)
    $items = @()
    $theirs = Read-MigrationCatalogue -Path $Paths.Catalogue
    $ours = Read-MigrationCatalogue -Path $Target.Catalogue
    if ($theirs) {
        foreach ($p in @($theirs.Packages)) {
            if (-not $p) { continue }
            $id = ([string]$p.Id).Trim()
            if (-not $id) { continue }
            $mine = @(@($(if ($ours) { $ours.Packages })) | Where-Object { $_ -and ([string]$_.Id).Trim() -ieq $id })
            $label = 'Package ' + $id
            if ($mine.Count -eq 0) { $items += New-MigrationItem -Step 'Software' -Item $label -State 'New' -Previous 'in its catalogue' -Differs ('registered there: {0}' -f [string]$p.Name) -Tick $true -Kind 'package' -Data @{ Entry = $p; Id = $id; Replace = $false } }
            else {
                $names = @(@($p.Keys) + @($mine[0].Keys) | Select-Object -Unique | Sort-Object)
                # by the letter: /S and /s are two switches to an installer.  An entry without a Folder has its Id for one
                # (the catalogue's own rule; the writer of an entry always writes the field)
                $diff = @($names | Where-Object {
                    $there = ConvertTo-MigrationText -Value $p[$_]; $here = ConvertTo-MigrationText -Value $mine[0][$_]
                    if ($_ -eq 'Folder') { if (-not $there) { $there = [string]$p.Id }; if (-not $here) { $here = [string]$mine[0].Id } }
                    $there -cne $here
                })
                if ($diff.Count -eq 0) { $items += New-MigrationItem -Step 'Software' -Item $label -State 'Same' -Previous 'in its catalogue' -Here 'in this catalogue' -Kind 'package' }
                else { $items += New-MigrationItem -Step 'Software' -Item $label -State 'Differs' -Previous 'in its catalogue' -Here 'in this catalogue' -Differs ('differs in {0} - this version''s entry stays unless ticked' -f ($diff -join ', ')) -Tick $false -Kind 'package' -Data @{ Entry = $p; Id = $id; Replace = $true; Mine = $mine[0]; Fields = $diff } }
            }
        }
    }
    foreach ($e in @(Get-MigrationLibraryFiles -Folder $Paths.Software)) { $items += Get-MigrationFileItem -Step 'Software' -From $e.File.FullName -To (Join-Path $Target.Software $e.Relative) -Item $e.Relative -BySize }
    return $items
}

function Get-MigrationSecurityItems {
    param($Paths, $Target)
    $items = @()
    foreach ($name in 'profile.json', 'tailoring.json', 'essentials-ratings.json') {
        $from = Join-Path $Paths.Security $name
        if (-not (Test-Path -LiteralPath $from -PathType Leaf)) { continue }
        $it = Get-MigrationFileItem -Step 'Security' -From $from -To (Join-Path $Target.Security $name)
        if ($it.State -ne 'Same') {
            # a file that is not JSON is offered without a tick: this version would read its own defaults in its place,
            # and a good file here must not be replaced by it unasked
            $doc = Read-MigrationJson -Path $from
            $note = ''
            if (-not $doc) { $note = 'not readable as JSON - this version would use its defaults in its place'; $it.Tick = $false }
            elseif ($name -eq 'tailoring.json') {
                $rules = @($doc.rules | Where-Object { $_ })
                $known = @{}; foreach ($c in @($script:Checks)) { $known[[string]$c.Id] = $true }
                $unknown = @($rules | Where-Object { -not $known.ContainsKey([string]$_.check) }).Count
                $note = ('{0} rule(s)' -f $rules.Count)
                if ($unknown -gt 0) { $note += ('; {0} name a check this version does not have' -f $unknown) }
            }
            elseif ($name -eq 'essentials-ratings.json') { $note = ('{0} rating(s)' -f @($doc.ratings | Where-Object { $_ }).Count) }
            $it.'What differs' = (@([string]$it.'What differs', $note) | Where-Object { $_ }) -join ': '
        }
        $items += $it
    }
    return $items
}

function Get-MigrationSoeItems {
    param($Paths, $Target)
    $items = @()
    foreach ($f in @(Get-ChildItem -LiteralPath $Paths.Soe -Filter '*.json' -File -ErrorAction SilentlyContinue | Sort-Object Name)) {
        $it = Get-MigrationFileItem -Step 'Soe' -From $f.FullName -To (Join-Path $Target.Soe $f.Name)
        if ($it.State -ne 'Same') {
            $doc = Read-MigrationJson -Path $f.FullName
            $note = $(if ($doc) { '{0} item(s)' -f @($doc.items | Where-Object { $_ }).Count } else { 'not readable as JSON' })
            if (-not $doc) { $it.Tick = $false }   # this version cannot read it either: offered, never ticked for the administrator
            $it.'What differs' = (@([string]$it.'What differs', $note) | Where-Object { $_ }) -join ': '
        }
        $items += $it
    }
    return $items
}

function Get-MigrationSettingsPlan {
    # What taking the settings.json of the previous version means here: each of its values through this version's own
    # rule for that setting (ConvertTo-SettingValue), laid over this version's defaults - as a start of this version with
    # that file would read it.  Values = what Save-ToolkitSettings is given; Unknown and Unfit = what this version does
    # not take; Changes, Weaker and Notes = held against the settings in use here (Get-SettingsPreview).
    param([string]$Path)
    $plan = [pscustomobject]@{ Readable = $false; Saved = 0; Values = @{}; Unknown = @(); Unfit = @(); Changes = @(); Weaker = @(); Notes = @() }
    $doc = Read-MigrationJson -Path $Path
    if (-not $doc -or -not ($doc -is [psobject]) -or -not $doc.PSObject.Properties['Settings']) { return $plan }
    $plan.Readable = $true
    $defaults = Get-SettingsDefaults
    foreach ($k in @($defaults.Keys)) { $plan.Values[$k] = $defaults[$k] }
    if ($doc.Settings) {
        foreach ($p in @($doc.Settings.PSObject.Properties)) {
            $plan.Saved++
            $spec = Get-SettingSpec $p.Name
            if (-not $spec) { $plan.Unknown += [string]$p.Name; continue }
            try { $plan.Values[$spec.Key] = ConvertTo-SettingValue -Spec $spec -Value $p.Value } catch { $plan.Unfit += ('{0}: {1}' -f $p.Name, $_.Exception.Message) }
        }
    }
    try {
        $preview = Get-SettingsPreview -Values $plan.Values
        $plan.Changes = @($preview.Changes); $plan.Weaker = @($preview.Weaker); $plan.Notes = @($preview.Notes)
    } catch { $plan.Unfit += [string]$_.Exception.Message }
    return $plan
}

function Get-MigrationSettingsItems {
    # The settings (taken through this version's own rules and writer - Get-MigrationSettingsPlan - not as a file), the
    # list of packages the Software console shows, what the team keeps on the Networks and Shared Links tabs, and the
    # install runs the previous version still notes as open: a status check here records how they ended.  Never
    # spoke.json: that file makes a copy a copy for a server.
    param($Paths, $Target)
    $items = @()
    $from = Join-Path $Paths.Settings 'settings.json'
    if (Test-Path -LiteralPath $from -PathType Leaf) {
        $file = Get-Item -LiteralPath $from
        $to = Join-Path $Target.Settings (Split-Path -Path $script:Config.SettingsFile -Leaf)
        $hereText = 'the defaults'; $newer = $true; $state = 'New'
        if (Test-Path -LiteralPath $to -PathType Leaf) { $mine = Get-Item -LiteralPath $to; $hereText = Format-MigrationFile -File $mine; $newer = ($file.LastWriteTimeUtc -gt $mine.LastWriteTimeUtc); $state = 'Differs' }
        $plan = Get-MigrationSettingsPlan -Path $from
        if (-not $plan.Readable) { $items += New-MigrationItem -Step 'Settings' -Item 'settings.json' -State 'Differs' -Previous (Format-MigrationFile -File $file) -Here $hereText -Differs 'not readable as a settings file of the toolkit' -Tick $false -Kind 'settings' -From $from -To $to }
        elseif (@($plan.Changes).Count -eq 0) { $items += New-MigrationItem -Step 'Settings' -Item 'settings.json' -State 'Same' -Previous (Format-MigrationFile -File $file) -Here $hereText -Differs 'the same settings are in use here' -Kind 'settings' }
        else {
            $note = ('{0} setting(s) change here' -f @($plan.Changes).Count)
            if ($state -eq 'Differs') { $note = $(if ($newer) { 'the previous one is newer: ' } else { 'this one is newer: ' }) + $note }
            if (@($plan.Unknown).Count -gt 0) { $note += ('; not a setting of this version: {0}' -f (@($plan.Unknown) -join ', ')) }
            if (@($plan.Unfit).Count -gt 0) { $note += ('; {0} value(s) this version does not take' -f @($plan.Unfit).Count) }
            if (@($plan.Weaker).Count -gt 0) { $note += ('; {0} weaken a safeguard' -f @($plan.Weaker).Count) }
            $items += New-MigrationItem -Step 'Settings' -Item 'settings.json' -State $state -Previous (Format-MigrationFile -File $file) -Here $hereText -Differs $note -Tick $newer -Kind 'settings' -From $from -To $to
        }
    }
    $shown = Join-Path $Paths.Settings 'software-shown.json'
    if (Test-Path -LiteralPath $shown -PathType Leaf) { $items += Get-MigrationFileItem -Step 'Settings' -From $shown -To (Join-Path $Target.Settings 'software-shown.json') }
    # what the team keeps on the Networks and Shared Links tabs and in Task Scheduler, to where this copy keeps it.  A
    # file that is not JSON is offered without a tick: this version would show it as empty, and a good file here is not
    # replaced by it unasked
    foreach ($kind in 'Applications', 'Portals', 'Tasks') {
        $name = $kind.ToLowerInvariant() + '.json'
        $team = Join-Path $Paths.Settings $name
        if (-not (Test-Path -LiteralPath $team -PathType Leaf)) { continue }
        $it = Get-MigrationFileItem -Step 'Settings' -From $team -To (Get-TeamFilePath -Kind $kind) -Item $name
        if ($it.State -ne 'Same') {
            $doc = Read-MigrationJson -Path $team
            $said = ''
            if (-not $doc) { $said = 'not readable as JSON - this version would show it as empty'; $it.Tick = $false }
            elseif ($kind -eq 'Applications') { $said = ('{0} application(s)' -f @($doc.Applications | Where-Object { $_ }).Count) }
            elseif ($kind -eq 'Tasks') {
                # a task that ships with the toolkit has its settings under its own name; the tasks made with "Add task..." are a list under Custom
                $taskCount = 0
                if ($doc.Tasks) {
                    $taskCount = @($doc.Tasks.PSObject.Properties | Where-Object { $_.Name -ne 'Custom' }).Count
                    if ($doc.Tasks.PSObject.Properties['Custom'] -and $doc.Tasks.Custom) { $taskCount += @($doc.Tasks.Custom.List | Where-Object { $_ }).Count }
                }
                $said = ('the settings of {0} task(s)' -f $taskCount)
            }
            else { $said = ('{0} link(s)' -f @($doc.Portals | Where-Object { $_ }).Count) }
            $it.'What differs' = (@([string]$it.'What differs', $said) | Where-Object { $_ }) -join ': '
        }
        $items += $it
    }
    # each administrator's list of accounts (05-WinRM.ps1): a file each, names only - never a password.  One that is not
    # JSON is offered without a tick, as above
    foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $Paths.Settings 'accounts') -Filter '*.json' -File -ErrorAction SilentlyContinue | Sort-Object Name)) {
        $it = Get-MigrationFileItem -Step 'Settings' -From $f.FullName -To (Join-Path (Join-Path $Target.Settings 'accounts') $f.Name) -Item ('accounts\' + $f.Name)
        if ($it.State -ne 'Same') {
            $doc = Read-MigrationJson -Path $f.FullName
            $said = $(if ($doc) { '{0} account(s)' -f @($doc.Accounts | Where-Object { $_ }).Count } else { 'not readable as JSON - this version would show the list as empty' })
            if (-not $doc) { $it.Tick = $false }
            $it.'What differs' = (@([string]$it.'What differs', $said) | Where-Object { $_ }) -join ': '
        }
        $items += $it
    }
    # the scripts of the tasks made with "Add task..." in Task Scheduler (82-Commands-TimedTasks.ps1): tasks.json names
    # them, and a task whose script is not here cannot be deployed
    if ($Paths.Root) {
        foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $Paths.Root 'tasks\custom') -Filter '*.ps1' -File -ErrorAction SilentlyContinue | Sort-Object Name)) {
            $items += Get-MigrationFileItem -Step 'Settings' -From $f.FullName -To (Join-Path (Get-CustomTasksFolder) $f.Name) -Item ('tasks\custom\' + $f.Name)
        }
    }
    $runs =Read-MigrationJson -Path (Join-Path $Paths.Settings 'patch-runs.json')
    if ($runs) {
        $open = @($runs.PSObject.Properties | Where-Object { $_.Value -and $_.Value.PSObject.Properties['Server'] -and $_.Value.Server })
        if ($open.Count -gt 0) {
            $flags = Get-InstallFlags
            $missing = @($open | Where-Object { -not $flags.ContainsKey(([string]$_.Value.Server).ToLower()) })
            $names = (@($open | ForEach-Object { [string]$_.Value.Server }) -join ', ')
            if ($missing.Count -eq 0) { $items += New-MigrationItem -Step 'Settings' -Item 'Open install runs' -State 'Same' -Previous ('{0} run(s)' -f $open.Count) -Here 'noted here too' -Kind 'runs' }
            else { $items += New-MigrationItem -Step 'Settings' -Item 'Open install runs' -State 'New' -Previous ('{0} run(s): {1}' -f $open.Count, $names) -Differs ('{0} not noted here: a status check records how they ended' -f $missing.Count) -Tick $true -Kind 'runs' -Data @{ Runs = $missing } }
        }
    }
    return $items
}

function Read-MigrationResultsVersion {
    # The version that wrote a results file, from the first lines of its text ('' when it does not say): the file is
    # taken in later by this version's own reader
    param([string]$Path)
    $head = ''
    try {
        $reader = New-Object System.IO.StreamReader($Path)
        try { $buffer = New-Object char[] 2000; $got = $reader.Read($buffer, 0, $buffer.Length); if ($got -gt 0) { $head = New-Object string ($buffer, 0, $got) } } finally { $reader.Dispose() }
    } catch { return '' }
    if ($head -match '<S N="Tool">[^<]*</S>\s*<S N="Version">([^<]*)</S>') { return [string]$Matches[1] }
    return ''
}

function Get-MigrationResultsNewer {
    # The checks whose result in a results file of the previous folder is newer than the one in the file here, or is
    # not here at all ('?' when a file cannot be read as data).  Both files are read as data: Import-Clixml runs nothing.
    param([string]$From, [string]$To)
    $theirs = $null; $mine = $null
    try { $theirs = Import-Clixml -LiteralPath $From -ErrorAction Stop; $mine = Import-Clixml -LiteralPath $To -ErrorAction Stop } catch { return @('?') }
    if (-not $theirs -or -not $theirs.PSObject.Properties['Results'] -or -not ($theirs.Results -is [System.Collections.IDictionary])) { return @('?') }
    $have = @{}
    if ($mine -and $mine.PSObject.Properties['Results'] -and ($mine.Results -is [System.Collections.IDictionary])) { $have = $mine.Results }
    $newer = @()
    foreach ($k in @($theirs.Results.Keys | Sort-Object)) {
        $there = $theirs.Results[$k]; $here = $have[$k]
        $thereAt = $null; if ($there -and $there.PSObject.Properties['Checked']) { $thereAt = $there.Checked }
        $hereAt = $null; if ($here -and $here.PSObject.Properties['Checked']) { $hereAt = $here.Checked }
        if (-not $here -or (($thereAt -is [datetime]) -and ($hereAt -is [datetime]) -and $thereAt -gt $hereAt)) { $newer += [string]$k }
    }
    return $newer
}

function Get-MigrationResultsItems {
    # The saved results, one file per server.  They are never copied over what is here: this version's reader takes
    # each file in and keeps, check by check, the newer result - so nothing here is lost by a tick.  A server that
    # has a file here is held against it check by check (Get-MigrationResultsNewer).
    param($Paths, $Target)
    $items = @()
    foreach ($f in @(Get-ChildItem -LiteralPath $Paths.Results -Filter '*.xml' -File -ErrorAction SilentlyContinue | Sort-Object Name)) {
        $to = Join-Path $Target.Results $f.Name
        $version = Read-MigrationResultsVersion -Path $f.FullName
        $by = $(if ($version) { 'written by version ' + $version } else { '' })
        if (-not (Test-Path -LiteralPath $to -PathType Leaf)) { $items += New-MigrationItem -Step 'Results' -Item $f.BaseName -State 'New' -Previous (Format-MigrationFile -File $f) -Differs $by -Tick $true -Kind 'results' -From $f.FullName -To $to -Data @{ Version = $version } }
        else {
            $mine = Get-Item -LiteralPath $to
            $newer = @(Get-MigrationResultsNewer -From $f.FullName -To $to)
            if ($newer.Count -eq 0) { $items += New-MigrationItem -Step 'Results' -Item $f.BaseName -State 'Same' -Previous (Format-MigrationFile -File $f) -Here (Format-MigrationFile -File $mine) -Differs 'no result there is newer than the one here' -Kind 'results' }
            else {
                $what = 'newer there: ' + ($newer -join ', ')
                if ($newer -contains '?') { $what = 'not readable as saved results' }
                $items += New-MigrationItem -Step 'Results' -Item $f.BaseName -State 'Differs' -Previous (Format-MigrationFile -File $f) -Here (Format-MigrationFile -File $mine) -Differs ((@($what, $by) | Where-Object { $_ }) -join '; ') -Tick ($newer -notcontains '?') -Kind 'results' -From $f.FullName -To $to -Data @{ Version = $version }
            }
        }
    }
    return $items
}

function Get-MigrationChangeRows {
    # The change records of a change-log.csv, each with the text that tells two records apart.  THROWS when the file
    # cannot be read, or is not a change log as the toolkit writes it: a heading without Time and Server - a file some
    # other program saved with another separator - would give records with nothing in them, and "cannot be read" must
    # never pass for "holds no records".
    param([string]$Path)
    $rows = @(Import-Csv -LiteralPath $Path -ErrorAction Stop)
    if ($rows.Count -gt 0) {
        $columns = @($rows[0].PSObject.Properties | ForEach-Object { [string]$_.Name })
        if ($columns -notcontains 'Time' -or $columns -notcontains 'Server') { throw 'its heading has no Time and Server column: not a change log as the toolkit writes it (saved by another program, with another separator?)' }
    }
    # by this version's columns, so a file an older version wrote with fewer of them gives the same text for the same record
    return @(foreach ($row in $rows) { [pscustomobject]@{ Row = $row; Key = ((@($script:ChangeLogColumns | ForEach-Object { [string]$row.$_ })) -join [string][char]31) } })
}

function Get-MigrationHistoryItems {
    # The change log (records of the previous version that are not here are added - nothing here is removed), then
    # the log files, the reports and the signing requests: offered, not ticked, and a file that is here is never replaced
    param($Paths, $Target)
    $items = @()
    $from = Join-Path $Paths.Changes 'change-log.csv'
    if (Test-Path -LiteralPath $from -PathType Leaf) {
        $to = Join-Path $Target.Changes 'change-log.csv'
        $file = Get-Item -LiteralPath $from
        $isHere = Test-Path -LiteralPath $to -PathType Leaf
        $hereText = ''; if ($isHere) { $hereText = Format-MigrationFile -File (Get-Item -LiteralPath $to) }
        # a file that cannot be read as a change log - there or here - is a row that says so, without a tick: nothing is
        # merged from it or into it (Get-MigrationChangeRows)
        $theirs = @(); $mine = @(); $unread = ''
        try { $theirs = @(Get-MigrationChangeRows -Path $from) } catch { $unread = 'the previous one cannot be read as a change log: ' + (Get-ShortError $_) }
        if (-not $unread -and $isHere) { try { $mine = @(Get-MigrationChangeRows -Path $to) } catch { $unread = 'the one here cannot be read as a change log: ' + (Get-ShortError $_) } }
        if ($unread) { $items += New-MigrationItem -Step 'History' -Item 'Change log' -State $(if ($isHere) { 'Differs' } else { 'New' }) -Previous (Format-MigrationFile -File $file) -Here $hereText -Differs ($unread + ' - not brought across') -Tick $false -Kind 'changelog' -From $from -To $to }
        elseif (-not $isHere) { if ($theirs.Count -gt 0) { $items += New-MigrationItem -Step 'History' -Item 'Change log' -State 'New' -Previous (Format-MigrationFile -File $file) -Differs ('{0} change record(s)' -f $theirs.Count) -Tick $true -Kind 'changelog' -From $from -To $to } }
        else {
            $have = @{}; foreach ($r in $mine) { $have[$r.Key] = $true }
            $missing = @($theirs | Where-Object { -not $have.ContainsKey($_.Key) }).Count
            if ($missing -eq 0) { $items += New-MigrationItem -Step 'History' -Item 'Change log' -State 'Same' -Previous (Format-MigrationFile -File $file) -Here $hereText -Differs 'every record there is here' -Kind 'changelog' }
            else { $items += New-MigrationItem -Step 'History' -Item 'Change log' -State 'Differs' -Previous (Format-MigrationFile -File $file) -Here $hereText -Differs ('{0} change record(s) not here yet: added in order of time, nothing here is removed' -f $missing) -Tick $true -Kind 'changelog' -From $from -To $to }
        }
    }
    foreach ($h in @(@('Logs', 'Log files'), @('Reports', 'Reports'), @('Signing', 'Signing requests'))) {
        $src = [string]$Paths[$h[0]]
        if (-not (Test-Path -LiteralPath $src -PathType Container)) { continue }
        $base = $src.TrimEnd('\') + '\'
        $all = @(Get-ChildItem -LiteralPath $src -Recurse -File -ErrorAction SilentlyContinue | Where-Object { -not (Test-MigrationScriptName -Name $_.Name) })
        if ($all.Count -eq 0) { continue }
        $dest = [string]$Target[$h[0]]
        # A file of the same name here is not always the same file: the log of a day on which both versions were used
        # is Patcher-<date>.log in both folders.  Such a file is never replaced and never passes for "here" - it is
        # counted and named, and the report lists it for the administrator: the previous folder has the only copy.
        $missing = @(); $differ = @()
        foreach ($f in $all) {
            $rel = $f.FullName.Substring($base.Length)
            $mineAt = Join-Path $dest $rel
            if (-not (Test-Path -LiteralPath $mineAt -PathType Leaf)) { $missing += $f; continue }
            $same = $false
            try { $same = Test-MigrationSameFile -Left $f -Right (Get-Item -LiteralPath $mineAt) } catch { $same = $false }
            if (-not $same) { $differ += $rel }
        }
        $bytes = [long](($missing | Measure-Object -Property Length -Sum).Sum)
        $differText = ''
        if ($differ.Count -gt 0) { $differText = ('{0} file(s) of the same name differ here and stay as they are ({1}): the previous folder has the only copy of its own' -f $differ.Count, (Format-MigrationNames -Names $differ -Max 3)) }
        $extra = @{ Files = $missing; Base = $base; To = $dest; Differ = $differ; What = $h[1] }
        if ($missing.Count -eq 0 -and $differ.Count -eq 0) { $items += New-MigrationItem -Step 'History' -Item $h[1] -State 'Same' -Previous ('{0} file(s)' -f $all.Count) -Here 'all here' -Kind 'folder' }
        elseif ($missing.Count -eq 0) { $items += New-MigrationItem -Step 'History' -Item $h[1] -State 'Differs' -Previous ('{0} file(s)' -f $all.Count) -Here 'all names here' -Differs $differText -Tick $false -Kind 'folder' -Data $extra }
        else { $items += New-MigrationItem -Step 'History' -Item $h[1] -State 'New' -Previous ('{0} file(s)' -f $all.Count) -Differs ((@(('{0} file(s) not here ({1}); a file that is here is never replaced' -f $missing.Count, (Format-MigrationSize -Bytes $bytes)), $differText) | Where-Object { $_ }) -join '; ') -Tick $false -Kind 'folder' -Bytes $bytes -Data $extra }
    }
    return $items
}

function Get-MigrationPlan {
    # Every step that has something to show for this previous folder, in the order they are walked through
    param($Source)
    $paths = Get-MigrationSourcePaths -Root $Source.Root
    $target = Get-MigrationTarget
    $steps = @(
        @{ Key = 'Lists'; Title = 'Server lists'; Items = @(Get-MigrationListItems -Paths $paths -Target $target) }
        @{ Key = 'Patches'; Title = 'Patch library'; Items = @(Get-MigrationPatchItems -Paths $paths -Target $target) }
        @{ Key = 'Software'; Title = 'Software library'; Items = @(Get-MigrationSoftwareItems -Paths $paths -Target $target) }
        @{ Key = 'Security'; Title = 'Security profile, tailoring and ratings'; Items = @(Get-MigrationSecurityItems -Paths $paths -Target $target) }
        @{ Key = 'Soe'; Title = 'SOE standards'; Items = @(Get-MigrationSoeItems -Paths $paths -Target $target) }
        @{ Key = 'Settings'; Title = 'Settings and open install runs'; Items = @(Get-MigrationSettingsItems -Paths $paths -Target $target) }
        @{ Key = 'Results'; Title = 'Saved results'; Items = @(Get-MigrationResultsItems -Paths $paths -Target $target) }
        @{ Key = 'History'; Title = 'Change log, logs and reports'; Items = @(Get-MigrationHistoryItems -Paths $paths -Target $target) }
    )
    return @($steps | Where-Object { @($_.Items).Count -gt 0 } | ForEach-Object { [pscustomobject]$_ })
}

function Get-MigrationTicked {
    # What a press of Copy brings across: the ticked items, never one that is the same here
    param([object[]]$Steps)
    return @(foreach ($s in @($Steps)) { foreach ($i in @($s.Items)) { if ($i.Tick -and $i.State -ne 'Same') { $i } } })
}

function Get-MigrationFreeBytes {
    # Free space on a disk ('D:\'); -1 when it cannot be told (a network path)
    param([string]$Disk)
    try { if ($Disk -match '^[A-Za-z]:\\$') { return [long](New-Object System.IO.DriveInfo $Disk).AvailableFreeSpace } } catch { }
    return [long]-1
}

function Get-MigrationRoom {
    # The room a set of items needs, disk by disk, against what is free there: "14.2 GB to copy; 80.0 GB free on D:\".
    # Fits = $false when a disk has less free than is to be copied onto it; free space that cannot be told counts as enough.
    param([object[]]$Items)
    $need = @{}; $total = [long]0
    foreach ($t in @($Items)) {
        if (-not $t -or [long]$t.Bytes -le 0) { continue }
        $dest = [string]$t.To
        if (-not $dest -and $t.Data -is [hashtable] -and $t.Data.ContainsKey('To')) { $dest = [string]$t.Data['To'] }
        $disk = ''
        try { if ($dest) { $disk = [System.IO.Path]::GetPathRoot([System.IO.Path]::GetFullPath($dest)) } } catch { $disk = '' }
        $need[$disk] = [long]$need[$disk] + [long]$t.Bytes
        $total += [long]$t.Bytes
    }
    $fits = $true
    $text = 'no file to copy'
    if ($total -gt 0) {
        $text = ('{0} to copy' -f (Format-MigrationSize -Bytes $total))
        foreach ($disk in @($need.Keys | Sort-Object)) {
            $free = Get-MigrationFreeBytes -Disk $disk
            if ($free -lt 0) { continue }
            $text += ('; {0} free on {1}' -f (Format-MigrationSize -Bytes $free), $disk)
            if ([long]$need[$disk] -gt $free) { $fits = $false; $text += ' - not enough room' }
        }
    }
    return [pscustomobject]@{ Bytes = $total; Fits = $fits; Text = $text }
}

function Get-MigrationSummary {
    # The last step before the copy: per step what is ticked, how much it is and what it replaces here; then the room
    # all of it needs (Get-MigrationRoom).  Fits = $false refuses the copy.
    param([object[]]$Steps)
    $rows = @()
    foreach ($s in @($Steps)) {
        $ticked = @($s.Items | Where-Object { $_.Tick -and $_.State -ne 'Same' })
        $bytes = [long](($ticked | Measure-Object -Property Bytes -Sum).Sum)
        $replaced = @($ticked | Where-Object { $_.State -eq 'Differs' -and $_.Kind -in 'file', 'package', 'settings' }).Count
        $rows += [pscustomobject]@{ Step = $s.Title; Ticked = ('{0} of {1}' -f $ticked.Count, @($s.Items).Count); 'To copy' = $(if ($bytes -gt 0) { Format-MigrationSize -Bytes $bytes } else { '' })
                                    'Replaced here' = $(if ($replaced -gt 0) { '{0} - kept in state\migration first' -f $replaced } else { '' }); Count = $ticked.Count }
    }
    $room = Get-MigrationRoom -Items @(Get-MigrationTicked -Steps $Steps)
    return [pscustomobject]@{ Rows = $rows; Count = [int](($rows | Measure-Object -Property Count -Sum).Sum); Bytes = $room.Bytes; Fits = $room.Fits; Room = $room.Text }
}

# ---------------------------------------------------------------------
#  THE COPY: only what is ticked; what a copy replaces is kept first
# ---------------------------------------------------------------------
function Get-MigrationKeptPath {
    # Where the file a copy replaces is kept: state\migration\<time>\replaced\<its path under this copy's folder>
    param([string]$Kept, [string]$Root, [string]$To)
    $base = $Root.TrimEnd('\') + '\'
    $rel = Join-Path '_outside' (Split-Path -Path $To -Leaf)
    if ($To.StartsWith($base, [System.StringComparison]::OrdinalIgnoreCase)) { $rel = $To.Substring($base.Length) }
    return (Join-Path (Join-Path $Kept 'replaced') $rel)
}

function Save-MigrationKeptCopy {
    # A copy of a file of this folder that is about to be rewritten in place (the settings, the catalogue, the change
    # log), in the kept folder of this run.  Returns where it is.
    param($Run, [string]$Path)
    $keptAs = Get-MigrationKeptPath -Kept $Run.Kept -Root $Run.Target.Root -To $Path
    $folder = Split-Path -Path $keptAs -Parent
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    [System.IO.File]::Copy($Path, $keptAs, $true)
    return $keptAs
}

function Copy-MigrationBytes {
    # The bytes of one file into a new file.  A big one goes in pieces with a call to $Tick { param($Done, $Length) }
    # between them, so the window keeps painting; the copy keeps the time of the file it was made from.
    param([string]$From, [string]$To, [scriptblock]$Tick)
    $length = (Get-Item -LiteralPath $From).Length
    if ($length -lt 16MB -or -not $Tick) { [System.IO.File]::Copy($From, $To, $true); return }
    $reader = [System.IO.File]::Open($From, 'Open', 'Read', 'Read')
    try {
        $writer = [System.IO.File]::Open($To, 'Create', 'Write', 'None')
        try {
            $buffer = New-Object byte[] (4MB)
            $done = [long]0
            while ($true) {
                $got = $reader.Read($buffer, 0, $buffer.Length)
                if ($got -le 0) { break }
                $writer.Write($buffer, 0, $got)
                $done += $got
                & $Tick $done $length
            }
        } finally { $writer.Dispose() }
    } finally { $reader.Dispose() }
    [System.IO.File]::SetLastWriteTimeUtc($To, [System.IO.File]::GetLastWriteTimeUtc($From))
}

function Copy-MigrationFile {
    # One file into place.  It is copied beside its place first and its length checked; only then does the file that is
    # here (if any) move to the kept folder and the new one take its name - a copy that breaks off leaves this folder as
    # it was.  Returns $true when a file was replaced.
    param([string]$From, [string]$To, [string]$KeptAs = '', [scriptblock]$Tick)
    if (-not (Test-Path -LiteralPath $From -PathType Leaf)) { throw 'the file is not in the previous folder any more' }
    $folder = Split-Path -Path $To -Parent
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    $part = $To + '.migrating'
    try {
        Copy-MigrationBytes -From $From -To $part -Tick $Tick
        $made = Get-Item -LiteralPath $part -Force
        if ($made.Length -ne (Get-Item -LiteralPath $From -Force).Length) { throw 'the copy is not as long as the file it was made from' }
        # a file marked read-only in the previous folder (kept safe by hand, or copied from a disc) would be a list,
        # a profile or a results file this version cannot write to afterwards: the mark does not come across
        if ($made.IsReadOnly) { $made.IsReadOnly = $false }
    } catch { Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue; throw }
    $replaced = $false
    if (Test-Path -LiteralPath $To -PathType Leaf) {
        if (-not $KeptAs) { Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue; throw 'a file of that name is here and no place was given to keep it' }
        $keptFolder = Split-Path -Path $KeptAs -Parent
        if (-not (Test-Path -LiteralPath $keptFolder)) { New-Item -ItemType Directory -Path $keptFolder -Force | Out-Null }
        try { [System.IO.File]::Move($To, $KeptAs) } catch { Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue; throw }
        $replaced = $true
    }
    try { [System.IO.File]::Move($part, $To) }
    catch {
        $why = Get-ShortError $_
        $back = $true
        if ($replaced) { try { [System.IO.File]::Move($KeptAs, $To) } catch { $back = $false } }   # back as it was
        Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
        # neither the new file nor the one that was here is in place: say where the one that was here is now
        if (-not $back) { throw ('the copy could not take its place ({0}) and the file that was here could not be put back: it is now {1} - move it back by hand' -f $why, $KeptAs) }
        throw
    }
    return $replaced
}

function Merge-MigrationChangeLog {
    # The change records of the previous version that are not here yet, into changes\change-log.csv in order of time.
    # No record that is here is removed or changed.  Every window on this folder appends its rows to the same file, so
    # the merged text is worked out first and then written through ONE handle that shares the file with nobody - and
    # only when the file is still as long as it was when it was read.  A row another window added meanwhile makes it
    # longer: then it is read and merged again, so that row is never written over.  (The caller keeps a copy of the
    # file as it was before this is called.)  Returns how many records came (0: every record was here already);
    # THROWS when the file kept growing through five rounds and nothing could be written.
    param([string]$From, [string]$To)
    $theirs = @(Get-MigrationChangeRows -Path $From)
    $enc = New-Object System.Text.UTF8Encoding $true
    $mark = $enc.GetPreamble()
    for ($round = 1; $round -le 5; $round++) {
        $lengthRead = (New-Object System.IO.FileInfo($To)).Length
        $mine = @(Get-MigrationChangeRows -Path $To)
        $have = @{}; foreach ($r in $mine) { $have[$r.Key] = $true }
        $new = @($theirs | Where-Object { -not $have.ContainsKey($_.Key) })
        if ($new.Count -eq 0) { return 0 }
        $order = 0
        $all = @(foreach ($r in @($mine + $new)) { $order++; [pscustomobject]@{ Row = $r.Row; Time = [string]$r.Row.Time; Order = $order } })
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.AppendLine((($script:ChangeLogColumns | ForEach-Object { '"' + $_ + '"' }) -join ','))
        foreach ($e in @($all | Sort-Object Time, Order)) {
            $row = $e.Row
            [void]$sb.AppendLine((($script:ChangeLogColumns | ForEach-Object { ConvertTo-CsvField ([string]$row.$_) }) -join ','))
        }
        $body = $enc.GetBytes($sb.ToString())
        $fs = $null
        for ($try = 1; -not $fs; $try++) {
            try { $fs = New-Object System.IO.FileStream($To, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None) }
            catch [System.IO.IOException] { if ($try -ge 8) { throw }; Start-Sleep -Milliseconds (20 * $try) }   # another window is writing its row this instant
        }
        $written = $false
        try {
            if ($fs.Length -eq $lengthRead) {
                $fs.Position = 0; $fs.Write($mark, 0, $mark.Length); $fs.Write($body, 0, $body.Length); $fs.SetLength($mark.Length + $body.Length); $fs.Flush()
                $written = $true
            }
        } finally { $fs.Dispose() }
        if ($written) { return $new.Count }
    }
    throw 'rows kept being written to the change log here while it was merged - nothing was merged; bring it across again when the other windows are quiet'
}

function Add-MigrationPackage {
    # One package entry of the previous catalogue into this one: through this version's own rules for an entry
    # (Test-SoftwarePackageDraft) and its own writer, so the rest of the catalogue stays as it is.  -Replace: over the
    # entry of the same Id.  An entry this version does not take is refused with its reasons.
    param($Package, [string]$Id, [switch]$Replace, [string]$Catalogue, [string]$From)
    $draft = ConvertTo-SoftwarePackageDraft -Package $Package
    $nothing = [pscustomobject]@{ Folder = [string]$draft.Folder; File = ''; FullName = ''; Length = 0; SizeMB = 0; Extension = ''; Reason = 'migration' }
    $original = ''; if ($Replace) { $original = $Id }
    $check = Test-SoftwarePackageDraft -Draft $draft -Detected $nothing -Facts $null -OriginalId $original
    if (@($check.Problems).Count -gt 0) { throw ('this version does not take the entry: ' + (@($check.Problems) -join '; ')) }
    $remark = 'brought across from {0} on {1}' -f $From, (Get-Date -Format 'yyyy-MM-dd')
    if ($Replace) { Update-SoftwarePackage -Draft $draft -OriginalId $Id -Path $Catalogue -Remark $remark }
    else { Add-SoftwarePackage -Draft $draft -Path $Catalogue -Remark $remark }
}

function Invoke-MigrationItem {
    # One ticked item brought across, by its kind; $Row - its line in the report - gets the outcome and a note
    param($Run, $Entry, $Row, [scriptblock]$Progress)
    $target = $Run.Target
    switch ([string]$Entry.Kind) {
        'file' {
            $label = [string]$Entry.Item
            $tick = $null
            if ($Progress) { $tick = { param($Done, $Length) & $Progress ('Copying {0}: {1} of {2}' -f $label, (Format-MigrationSize -Bytes $Done), (Format-MigrationSize -Bytes $Length)) } }
            $keptAs = Get-MigrationKeptPath -Kept $Run.Kept -Root $target.Root -To $Entry.To
            if (Copy-MigrationFile -From $Entry.From -To $Entry.To -KeptAs $keptAs -Tick $tick) { $Row.Outcome = 'Replaced'; $Row.Note = 'what was here is kept: ' + $keptAs; $Run.Replaced++ }
            if ($Entry.Step -eq 'Security') { Clear-JsonCache }
            if ((Split-Path -Path $Entry.To -Leaf) -ieq 'software-shown.json') { $script:SoftwareShown = $null }
            if ($script:TeamFiles) { $script:TeamFiles.Remove([string]$Entry.To) }   # a team file is read again from the bytes that came
        }
        'package' {
            # the catalogue as it was, once, before the first entry goes in
            if (-not $Run.CatalogueKept -and (Test-Path -LiteralPath $target.Catalogue -PathType Leaf)) { $Run.CatalogueKept = (Save-MigrationKeptCopy -Run $Run -Path $target.Catalogue) }
            $from = 'version ' + [string]$Run.Source.Version
            if (-not $Run.Source.Version) { $from = 'a previous version' }
            Add-MigrationPackage -Package $Entry.Data.Entry -Id ([string]$Entry.Data.Id) -Replace:([bool]$Entry.Data.Replace) -Catalogue $target.Catalogue -From $from
            $Row.Outcome = 'Registered'
            if ($Entry.Data.Replace) { $Row.Outcome = 'Replaced'; $Run.Replaced++ }
            if ($Run.CatalogueKept) { $Row.Note = 'the catalogue as it was is kept: ' + $Run.CatalogueKept }
        }
        'settings' {
            $plan = Get-MigrationSettingsPlan -Path $Entry.From
            if (-not $plan.Readable) { throw 'not readable as a settings file of the toolkit' }
            # what is here is kept first; the row says Applied or Replaced only once this version's own writer has
            # written - checked, applied and logged value by value (it throws when the file cannot be written)
            $keptAs = ''
            if (Test-Path -LiteralPath $Entry.To -PathType Leaf) { $keptAs = Save-MigrationKeptCopy -Run $Run -Path $Entry.To }
            $null = Save-ToolkitSettings -Values $plan.Values
            $Row.Outcome = 'Applied'
            $Row.Note = ('{0} setting(s) changed here' -f @($plan.Changes).Count)
            if ($keptAs) { $Row.Outcome = 'Replaced'; $Row.Note += '; what was here is kept: ' + $keptAs; $Run.Replaced++ }
            Clear-CheckRowCache
            $Run.Settings = $plan
        }
        'runs' {
            # noted under the one handle the windows write the file through, and only where no run is noted for the
            # server at that moment: a run a window started while this dialog was open is never written over
            $wanted = @($Entry.Data.Runs | ForEach-Object { $_.Value } | Where-Object { $_ -and $_.Server })
            if ($wanted.Count -gt 0) { Save-InstallFlags -AddMissing $wanted }
            $flags = Get-InstallFlags
            $added = @(); $busy = @()
            foreach ($w in $wanted) {
                $now = $flags[([string]$w.Server).ToLower()]
                if ($now -and [string]$now.Stamp -eq [string]$w.Stamp) { $added += [string]$w.Server } else { $busy += [string]$w.Server }
            }
            $Run.OpenRuns = @($added)
            $Row.Outcome = 'Noted'; $Row.Note = ($added -join ', ')
            if ($busy.Count -gt 0) { $Row.Note = (@($Row.Note, ('not noted - a run of this copy is open there: {0}' -f ($busy -join ', '))) | Where-Object { $_ }) -join '; ' }
            if ($added.Count -eq 0) { $Row.Outcome = 'Nothing noted'; $Row.Light = 'Grey' }
        }
        'changelog' {
            # read first: only a file this version reads as a change log is brought across (it throws when it is not one)
            $records = @(Get-MigrationChangeRows -Path $Entry.From)
            if (-not (Test-Path -LiteralPath $Entry.To -PathType Leaf)) { $null = Copy-MigrationFile -From $Entry.From -To $Entry.To; $Row.Note = ('{0} change record(s)' -f $records.Count) }
            else {
                $keptAs = Save-MigrationKeptCopy -Run $Run -Path $Entry.To
                $came = Merge-MigrationChangeLog -From $Entry.From -To $Entry.To
                $Row.Outcome = 'Merged'; $Row.Note = ('{0} change record(s) added; the file as it was is kept: {1}' -f $came, $keptAs)
            }
        }
        'folder' {
            $copied = 0
            $files = @($Entry.Data.Files | Where-Object { $_ })
            foreach ($f in $files) {
                $dest = Join-Path ([string]$Entry.Data.To) $f.FullName.Substring(([string]$Entry.Data.Base).Length)
                if (Test-Path -LiteralPath $dest -PathType Leaf) { continue }   # never over a file that is here
                # a copy that fails says how far the folder got: what was copied before it stays
                try { $null = Copy-MigrationFile -From $f.FullName -To $dest }
                catch { throw ('{0} of {1} file(s) were copied, then {2} failed: {3}' -f $copied, $files.Count, $f.Name, (Get-ShortError $_)) }
                $copied++
            }
            $Row.Note = ('{0} file(s)' -f $copied)
            $differ = @($Entry.Data.Differ | Where-Object { $_ })
            if ($differ.Count -gt 0) { $Row.Note += ('; {0} of the same name differ here and were left as they are' -f $differ.Count) }
            if ($copied -eq 0) { $Row.Outcome = 'Nothing copied'; $Row.Light = 'Grey' }
        }
        default { throw ('not a kind of item this version brings across: ' + [string]$Entry.Kind) }
    }
}

function Invoke-Migration {
    # Brings the ticked items of $Steps across, has this version read what came (Invoke-MigrationRerun), lists what is
    # left for the administrator (Get-MigrationTodo) and writes the report.  An item that fails is reported and the rest
    # goes on.  $Progress { param($Text) } is called before each piece of work.  Returns the run: Rows (what was brought
    # across), Findings, Todo, Left (what was not ticked), Replaced, Failed, Kept (the folder of what was replaced),
    # Html and Report (the page and where it was saved).
    param($Source, [object[]]$Steps, [scriptblock]$Progress)
    $summary = Get-MigrationSummary -Steps $Steps
    if (-not $summary.Fits) { throw $summary.Room }
    $target = Get-MigrationTarget
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $run = [pscustomobject]@{ Source = $Source; Target = $target; Stamp = $stamp; Started = (Get-Date); Kept = (Join-Path $target.Kept $stamp)
                              Rows = @(); Done = @(); Findings = @(); Todo = @(); Left = @(); Replaced = 0; Failed = 0
                              Settings = $null; OpenRuns = @(); CatalogueKept = ''; ServerFolder = $null; Html = ''; Report = '' }
    $ticked = @(Get-MigrationTicked -Steps $Steps)
    $titles = @{}; foreach ($s in @($Steps)) { $titles[[string]$s.Key] = [string]$s.Title }
    $version = [string]$Source.Version; if (-not $version) { $version = 'not readable' }
    Write-PatchLog ("MIGRATION by {0}: {1} item(s) from {2} (version {3}) into {4} - {5}" -f (Get-OperatorIdentity), $ticked.Count, $Source.Root, $version, $target.Root, $summary.Room) 'OK'
    $later = @()   # the saved results: taken in once the lists that came are read
    $n = 0
    foreach ($item in $ticked) {
        $n++
        if ($item.Kind -eq 'results') { $later += $item; continue }
        if ($Progress) { & $Progress ('Copying {0} of {1}: {2}' -f $n, $ticked.Count, $item.Item) }
        $row = [pscustomobject]@{ Outcome = 'Copied'; Step = $titles[[string]$item.Step]; Item = $item.Item; Note = ''; Light = 'Green' }
        try { Invoke-MigrationItem -Run $run -Entry $item -Row $row -Progress $Progress; $run.Done += $item }
        catch {
            $row.Outcome = 'Failed'; $row.Light = 'Red'; $row.Note = (Get-ShortError $_); $run.Failed++
            Write-PatchLog ("MIGRATION: {0} '{1}' not brought across: {2}" -f $row.Step, $item.Item, $row.Note) 'ERROR'
        }
        $run.Rows += $row
    }
    # From here on the copy is done and what follows reads what came.  A fault in that reading must never cost the
    # administrator the record of what was copied and replaced: it becomes a line of the report, and the run is returned.
    $faults = @()
    if ($later.Count -gt 0 -or @($run.Done | Where-Object { $_.Step -eq 'Lists' }).Count -gt 0) {
        if ($Progress) { & $Progress 'Reading the server lists ...' }
        try { $null = Get-PatchGroups }
        catch {
            $faults += New-MigrationFinding -Result 'Not read' -Area 'Server lists' -Item 'the lists' -Detail ('the lists could not be read again: {0} - Reload lists + patches reads them' -f (Get-ShortError $_)) -Light 'Red'
            Write-PatchLog ("MIGRATION: the server lists could not be read again: {0}" -f (Get-ShortError $_)) 'WARN'
        }
    }
    $m = 0
    foreach ($item in $later) {
        $m++
        if ($Progress) { & $Progress ('Taking in the saved results {0} of {1}: {2}' -f $m, $later.Count, $item.Item) }
        $row = [pscustomobject]@{ Outcome = 'Merged'; Step = $titles[[string]$item.Step]; Item = $item.Item; Note = ''; Light = 'Green' }
        if ($item.State -eq 'New') { $row.Outcome = 'Taken in' }
        try {
            # this version's own reader and merge (the Import results button): check by check the newer result is kept
            $got = @(Import-ResultsFile -Path @([string]$item.From))[0]
            if ($got.Loaded) {
                $row.Note = ('{0}: {1}' -f $got.Server, $got.Loaded)
                if ($got.Skipped) { $row.Note += '; as new or newer here: ' + $got.Skipped } elseif ($got.Note) { $row.Note += '; ' + $got.Note }
                $run.Done += $item
            } elseif ($got.Server) {
                $row.Outcome = 'Nothing newer'; $row.Light = 'Grey'
                $row.Note = $(if ($got.Skipped) { 'what is here is as new or newer' } else { [string]$got.Note })
            } else {
                $row.Outcome = 'Not read'; $row.Light = 'Red'; $row.Note = [string]$got.Note; $run.Failed++
            }
        } catch {
            $row.Outcome = 'Failed'; $row.Light = 'Red'; $row.Note = (Get-ShortError $_); $run.Failed++
            Write-PatchLog ("MIGRATION: saved results '{0}' not taken in: {1}" -f $item.Item, $row.Note) 'ERROR'
        }
        $run.Rows += $row
    }
    $found = @()
    try { $found = @(Invoke-MigrationRerun -Run $run -Progress $Progress) }
    catch {
        $faults += New-MigrationFinding -Result 'Not read' -Area 'This version' -Item 'reading what came' -Detail ('broke off: {0} - what was brought across is listed below; the consoles show how this version reads it' -f (Get-ShortError $_)) -Light 'Red'
        Write-PatchLog ("MIGRATION: reading what came broke off: {0}" -f (Get-ShortError $_)) 'WARN'
    }
    $run.Findings = @($faults) + @($found)
    try { $run.Todo = @(Get-MigrationTodo -Run $run) }
    catch {
        $run.Todo = @(('what is left for the administrator could not be worked out ({0}): compare lib\01-Config.ps1 and data\ of the two folders by hand' -f (Get-ShortError $_)))
        Write-PatchLog ("MIGRATION: what is left for the administrator could not be worked out: {0}" -f (Get-ShortError $_)) 'WARN'
    }
    $run.Left = @(foreach ($s in @($Steps)) { foreach ($i in @($s.Items)) { if (-not $i.Tick -and $i.State -ne 'Same') { [pscustomobject]@{ Compared = $i.Compared; Step = $s.Title; Item = $i.Item; 'What differs' = $i.'What differs' } } } })
    $level = 'OK'; if ($run.Failed -gt 0) { $level = 'WARN' }
    Write-PatchLog ("MIGRATION done: {0} item(s) brought across, {1} replaced here (kept in {2}), {3} failed; {4} point(s) left for the administrator" -f @($run.Done).Count, $run.Replaced, $run.Kept, $run.Failed, @($run.Todo).Count) $level
    foreach ($t in @($run.Todo)) { Write-PatchLog ('   to do: ' + $t) 'INFO' }
    try {
        $run.Html = New-MigrationReportHtml -Run $run
        $run.Report = Save-MigrationReport -Run $run
    } catch { Write-PatchLog ("The migration report could not be written: {0}" -f (Get-ShortError $_)) 'WARN' }
    return $run
}

# ---------------------------------------------------------------------
#  AGAIN BY THIS VERSION: what it does with such data, done on what came
# ---------------------------------------------------------------------
function New-MigrationFinding {
    param([string]$Result, [string]$Area, [string]$Item, [string]$Detail = '', [string]$Light = 'Green')
    return [pscustomobject]@{ Result = $Result; Area = $Area; Item = $Item; Detail = $Detail; Light = $Light }
}

function Format-MigrationNames {
    # "a, b, c and 7 more"
    param([string[]]$Names, [int]$Max = 12)
    $list = @($Names | Where-Object { $_ })
    if ($list.Count -le $Max) { return ($list -join ', ') }
    return ('{0} and {1} more' -f (@($list | Select-Object -First $Max) -join ', '), ($list.Count - $Max))
}

function Get-MigrationPatchVetting {
    # One patch file read by THIS version - target build, kind, signature, SHA-256 - and kept in its cache: the reading
    # the O/S Patching console works from.  What the previous version had read is not taken over.
    param([string]$Path)
    return (Get-PatchFileInfo -Path $Path)
}

function Get-MigrationListOddLines {
    # How many lines of a list file this version does not take as a server name
    param([string]$Path)
    $odd = 0
    foreach ($line in @(Get-Content -LiteralPath $Path -ErrorAction SilentlyContinue)) {
        $name = ((([string]$line -split '#', 2)[0]) -split ';', 2)[0].Trim()
        if ($name -and -not (Test-LooksLikeHostname $name)) { $odd++ }
    }
    return $odd
}

function Invoke-MigrationRerun {
    # The second half of a migration, on this PC only: every kind of data that came is read by this version's own
    # reader or vetting, and what that found is returned as rows (Result, Area, Item, Detail, Light).  No server is called.
    param($Run, [scriptblock]$Progress)
    $rows = @()
    $done = @($Run.Done)

    # server lists: Get-PatchGroups has read them (Invoke-Migration)
    foreach ($i in @($done | Where-Object { $_.Step -eq 'Lists' })) {
        $leaf = Split-Path -Path $i.To -Leaf
        $group = @(@($script:Groups) | Where-Object { $_ -and $_.File -and (Split-Path -Path ([string]$_.File) -Leaf) -ieq $leaf })[0]
        $odd = Get-MigrationListOddLines -Path $i.To
        if (-not $group) { $rows += New-MigrationFinding -Result 'Not a list' -Area 'Server lists' -Item $leaf -Detail 'this version does not take the file as a server list (the log says why)' -Light 'Red' }
        elseif ($odd -gt 0) { $rows += New-MigrationFinding -Result 'Read in part' -Area 'Server lists' -Item $leaf -Detail ('{0} server(s); {1} line(s) are not server names for this version (the log names them)' -f @($group.Servers).Count, $odd) -Light 'Amber' }
        else { $rows += New-MigrationFinding -Result 'Read' -Area 'Server lists' -Item $leaf -Detail ('{0} server(s)' -f @($group.Servers).Count) }
    }

    # patch files: vetted by this version, and the SHA-256 held against what the previous version had recorded
    $patches = @($done | Where-Object { $_.Step -eq 'Patches' -and [System.IO.Path]::GetExtension([string]$_.To) -in '.msu', '.cab' })
    $n = 0
    foreach ($i in $patches) {
        $n++
        if ($Progress) { & $Progress ('Vetting patch file {0} of {1}: {2}' -f $n, $patches.Count, $i.Item) }
        try {
            # from the bytes that came: a reading this copy still had for a file of that name is not taken for it
            Remove-Item -LiteralPath (Join-Path ([string]$script:Config.PatchInfoFolder) ((Split-Path -Path $i.To -Leaf) + '.txt')) -Force -ErrorAction SilentlyContinue
            $info = Get-MigrationPatchVetting -Path $i.To
            $meant = 'target not readable from the file'
            if ([int]$info.TargetBuild -gt 0) { $meant = 'for ' + (Get-OsNameForBuild -Build ([int]$info.TargetBuild)) }
            elseif (@($info.Builds).Count -gt 0) { $meant = 'for ' + ((@($info.Builds) | ForEach-Object { Get-OsNameForBuild -Build ([int]$_) }) -join ' / ') }
            elseif ($info.DotNet) { $meant = 'a .NET Framework ' + [string]$info.DotNet + ' rollup' }
            $was = ''; if ($i.Data -and $i.Data.Hash) { $was = [string]$i.Data.Hash }
            $detail = ('{0}; signature {1}; SHA-256 {2}' -f $meant, $info.Signature, [string]$info.Hash)
            if ($was -and $was -ine [string]$info.Hash) { $rows += New-MigrationFinding -Result 'Hash differs' -Area 'Patch library' -Item $i.Item -Detail ($detail + ' - the previous version had recorded ' + $was + ': the file changed since, or the copy is not sound') -Light 'Red' }
            elseif ([string]$info.Signature -ne 'Valid') { $rows += New-MigrationFinding -Result 'Not trusted' -Area 'Patch library' -Item $i.Item -Detail $detail -Light 'Amber' }
            else { $rows += New-MigrationFinding -Result 'Vetted' -Area 'Patch library' -Item $i.Item -Detail ($detail + $(if ($was) { ' - as the previous version had recorded it' } else { '' })) }
        } catch { $rows += New-MigrationFinding -Result 'Not read' -Area 'Patch library' -Item $i.Item -Detail (Get-ShortError $_) -Light 'Red' }
    }

    # the software library: this version's scan vets every installer and says which package offers it
    $soft = @($done | Where-Object { $_.Step -eq 'Software' })
    if ($soft.Count -gt 0) {
        if ($Progress) { & $Progress 'Vetting the software library ...' }
        try {
            $null = Get-SoftwarePackageFiles
            foreach ($i in $soft) {
                if ($i.Kind -eq 'package') {
                    $id = [string]$i.Data.Id
                    $files = @(@($script:SoftwareFiles) | Where-Object { $_ -and [string]$_.Id -ieq $id })
                    if ($files.Count -gt 0) { $rows += New-MigrationFinding -Result 'Registered' -Area 'Software library' -Item ('Package ' + $id) -Detail ('{0} installer file(s) offered' -f $files.Count) }
                    else { $rows += New-MigrationFinding -Result 'Registered' -Area 'Software library' -Item ('Package ' + $id) -Detail 'no installer file in software\ matches it' -Light 'Grey' }
                    continue
                }
                if ([System.IO.Path]::GetExtension([string]$i.To) -notin '.msi', '.exe') { continue }
                $hit = @(@($script:SoftwareFiles) | Where-Object { $_ -and [string]$_.FullName -ieq [string]$i.To })[0]
                if ($hit -and -not $hit.Blocked) { $rows += New-MigrationFinding -Result 'Offered' -Area 'Software library' -Item $i.Item -Detail ('package {0}, version {1}; signature {2}' -f $hit.Id, $hit.Version, $hit.Signature) }
                elseif ($hit) { $rows += New-MigrationFinding -Result 'Blocked' -Area 'Software library' -Item $i.Item -Detail ('package {0}: {1}' -f $hit.Id, $hit.Blocked) -Light 'Amber' }
                elseif (@(@($script:SoftwareDetected) | Where-Object { $_ -and [string]$_.FullName -ieq [string]$i.To }).Count -gt 0) { $rows += New-MigrationFinding -Result 'No package' -Area 'Software library' -Item $i.Item -Detail 'no package of this catalogue claims it: Register it on the Software tab' -Light 'Amber' }
                else {
                    $leafName = Split-Path -Path $i.To -Leaf   # by its letters: a name with [ ] in it is no pattern
                    $why = @(@($script:SoftwareNotOffered) | Where-Object { ([string]$_).IndexOf($leafName, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 })[0]
                    $rows += New-MigrationFinding -Result 'Not offered' -Area 'Software library' -Item $i.Item -Detail $(if ($why) { [string]$why } else { 'an older file of its package, or not an installer this version offers' }) -Light 'Grey'
                }
            }
        } catch { $rows += New-MigrationFinding -Result 'Not read' -Area 'Software library' -Item 'software\' -Detail (Get-ShortError $_) -Light 'Red' }
    }

    # security: the profile, the tailoring and the ASD Essentials ratings as this version reads them
    foreach ($i in @($done | Where-Object { $_.Step -eq 'Security' })) {
        $leaf = Split-Path -Path $i.To -Leaf
        Clear-JsonCache
        try {
            # a file that is not JSON is not "read": this version's readers put their defaults in its place without a word
            if (-not (Read-MigrationJson -Path $i.To)) { $rows += New-MigrationFinding -Result 'Not read' -Area 'Security' -Item $leaf -Detail 'this version cannot read the file as JSON: its own defaults are in use in its place' -Light 'Red'; continue }
            if ($leaf -ieq 'profile.json') {
                $p = Get-SecurityProfile
                $rows += New-MigrationFinding -Result 'Read' -Area 'Security' -Item $leaf -Detail ('classification {0}, framework {1}, Essential Eight target {2}' -f $p.classification, $script:SecurityFrameworks[(Get-SecurityFramework -SecurityProfile $p)], $p.maturityTarget)
                continue
            }
            if ($leaf -ieq 'essentials-ratings.json') {
                # a rating for a domain or an action this version's ASD Essentials data does not have is not taken
                $inFile = @((Read-MigrationJson -Path $i.To).ratings | Where-Object { $_ }).Count
                $taken = @((Get-EssentialsRatings).Keys).Count
                $rows += New-MigrationFinding -Result 'Read' -Area 'Security' -Item $leaf -Detail ('{0} rating(s) of ASD Essentials actions' -f $taken)
                if ($inFile -gt $taken) { $rows += New-MigrationFinding -Result 'Not taken' -Area 'Security' -Item $leaf -Detail ('{0} rating(s) name a domain, an action or a rating this version does not have' -f ($inFile - $taken)) -Light 'Amber' }
                continue
            }
            $rules = @((Get-SecurityTailoring).rules | Where-Object { $_ })
            $known = @{}; foreach ($c in @($script:Checks)) { $known[[string]$c.Id] = $true }
            $groups = @(@($script:Groups) | ForEach-Object { [string]$_.Name })
            $servers = @(foreach ($g in @($script:Groups)) { @($g.Servers) })
            $unknown = @($rules | Where-Object { -not $known.ContainsKey([string]$_.check) } | ForEach-Object { [string]$_.check } | Select-Object -Unique)
            $noScope = @($rules | Where-Object { ([string]$_.scope -match '^group:(.+)$' -and $groups -notcontains $Matches[1]) -or ([string]$_.scope -match '^server:(.+)$' -and $servers -notcontains $Matches[1]) } | ForEach-Object { [string]$_.scope } | Select-Object -Unique)
            $overdue = @($rules | Where-Object { Test-TailoringOverdue -Rule $_ }).Count
            $rows += New-MigrationFinding -Result 'Read' -Area 'Security' -Item $leaf -Detail ('{0} rule(s)' -f $rules.Count)
            if ($unknown.Count -gt 0) { $rows += New-MigrationFinding -Result 'No such check' -Area 'Security' -Item $leaf -Detail ('rules name {0} check(s) this version does not have, and change nothing: {1}' -f $unknown.Count, (Format-MigrationNames -Names $unknown)) -Light 'Amber' }
            if ($noScope.Count -gt 0) { $rows += New-MigrationFinding -Result 'No such scope' -Area 'Security' -Item $leaf -Detail ('rules are for a group or server that no list here names: {0}' -f (Format-MigrationNames -Names $noScope)) -Light 'Amber' }
            if ($overdue -gt 0) { $rows += New-MigrationFinding -Result 'Review due' -Area 'Security' -Item $leaf -Detail ('{0} rule(s) are past their review date, or have none' -f $overdue) -Light 'Amber' }
        } catch { $rows += New-MigrationFinding -Result 'Not read' -Area 'Security' -Item $leaf -Detail (Get-ShortError $_) -Light 'Red' }
    }

    # SOE standards through this version's reader; an item of a type it does not know is never checked
    foreach ($i in @($done | Where-Object { $_.Step -eq 'Soe' })) {
        $name = [System.IO.Path]::GetFileNameWithoutExtension([string]$i.To)
        try {
            $std = Read-SoeStandard -Name $name
            if (-not $std) { $rows += New-MigrationFinding -Result 'Not read' -Area 'SOE standards' -Item $name -Detail 'this version cannot read the file (the log says why)' -Light 'Red'; continue }
            $types = @(@($std.items) | Where-Object { $_ -and [string]$_.type -notin $script:SoeItemTypes } | ForEach-Object { [string]$_.type } | Select-Object -Unique)
            if ($types.Count -gt 0) { $rows += New-MigrationFinding -Result 'Read in part' -Area 'SOE standards' -Item $name -Detail ('{0} item(s); of a type this version does not know, so not checked: {1}' -f @($std.items).Count, ($types -join ', ')) -Light 'Amber' }
            else { $rows += New-MigrationFinding -Result 'Read' -Area 'SOE standards' -Item $name -Detail ('{0} item(s)' -f @($std.items).Count) }
        } catch { $rows += New-MigrationFinding -Result 'Not read' -Area 'SOE standards' -Item $name -Detail (Get-ShortError $_) -Light 'Red' }
    }

    # the settings went through this version's own rules when they were applied (Get-MigrationSettingsPlan)
    $plan = $Run.Settings
    if ($plan) {
        $rows += New-MigrationFinding -Result 'Applied' -Area 'Settings' -Item 'settings.json' -Detail ('{0} setting(s) in the file; {1} changed here' -f $plan.Saved, @($plan.Changes).Count)
        if (@($plan.Unknown).Count -gt 0) { $rows += New-MigrationFinding -Result 'Not taken' -Area 'Settings' -Item 'settings.json' -Detail ('not a setting of this version: {0}' -f (@($plan.Unknown) -join ', ')) -Light 'Amber' }
        foreach ($u in @($plan.Unfit)) { $rows += New-MigrationFinding -Result 'Not taken' -Area 'Settings' -Item 'settings.json' -Detail ('{0} - the default stays' -f $u) -Light 'Amber' }
        foreach ($w in @($plan.Weaker)) { $rows += New-MigrationFinding -Result 'Weaker' -Area 'Settings' -Item 'settings.json' -Detail ('against what was in use here: {0}' -f $w) -Light 'Amber' }
        foreach ($x in @($plan.Notes)) { $rows += New-MigrationFinding -Result 'Worth knowing' -Area 'Settings' -Item 'settings.json' -Detail ([string]$x) -Light 'Amber' }
    }

    # the team's files as this version reads them: the applications of the Networks tab, the links of the Shared Links
    # tab, the settings of the tasks of Task Scheduler
    foreach ($kind in 'Applications', 'Portals', 'Tasks') {
        $path = Get-TeamFilePath -Kind $kind
        $i = @($done | Where-Object { $_.Kind -eq 'file' -and [string]$_.To -ieq $path })[0]
        if (-not $i) { continue }
        $leaf = Split-Path -Path $path -Leaf
        try {
            if (-not (Read-MigrationJson -Path $path)) {
                $rows += New-MigrationFinding -Result 'Not read' -Area 'Settings' -Item $leaf -Light 'Red' -Detail $(if ($kind -eq 'Tasks') { 'this version cannot read the file as JSON: Task Scheduler shows its defaults' } else { 'this version cannot read the file as JSON: the tab shows nothing from it' })
                continue
            }
            if ($kind -eq 'Applications') {
                $apps = @(Get-SavedApplications)
                $servers = @(foreach ($g in @($script:Groups)) { @($g.Servers) })
                $gone = @(Get-UniqueNames @(foreach ($a in $apps) { @($a.Servers | Where-Object { $servers -notcontains $_ }) }))
                $rows += New-MigrationFinding -Result 'Read' -Area 'Settings' -Item $leaf -Detail ('{0} application(s)' -f $apps.Count)
                if ($gone.Count -gt 0) { $rows += New-MigrationFinding -Result 'No such server' -Area 'Settings' -Item $leaf -Detail ('applications name {0} server(s) that no list here names: {1}' -f $gone.Count, (Format-MigrationNames -Names $gone)) -Light 'Amber' }
            } elseif ($kind -eq 'Tasks') {
                $told = @(foreach ($oneTask in @(Get-TaskCatalogue)) {
                    if (Test-TimedTask -Task $oneTask) { '{0}: runs {1}' -f $oneTask.Name, (Get-TaskSchedule -Task $oneTask).Text } else { '{0}: sends to {1}' -f $oneTask.Name, (Get-TaskSendsToText -TaskId $oneTask.Id) } })
                $unfound = @(Get-TaskCatalogue | Where-Object { [string]$_.Kind -eq 'Custom' -and -not (Get-CustomTaskScript -Task $_).Found } | ForEach-Object { [string]$_.Name })
                if ($unfound.Count -gt 0) { $rows += New-MigrationFinding -Result 'No script' -Area 'Settings' -Item $leaf -Detail ('{0} task(s) have no script in tasks\custom here and cannot be deployed: {1}' -f $unfound.Count, (Format-MigrationNames -Names $unfound)) -Light 'Amber' }
                $rows += New-MigrationFinding -Result 'Read' -Area 'Settings' -Item $leaf -Detail ($told -join '; ')
            } else {
                $links = @(Get-SavedPortals)
                $unfit = @($links | Where-Object { Test-PortalAddress -Address $_.Url } | ForEach-Object { [string]$_.Name })
                $rows += New-MigrationFinding -Result 'Read' -Area 'Settings' -Item $leaf -Detail ('{0} link(s)' -f $links.Count)
                if ($unfit.Count -gt 0) { $rows += New-MigrationFinding -Result 'Not opened' -Area 'Settings' -Item $leaf -Detail ('{0} link(s) hold no web address this version opens: {1}' -f $unfit.Count, (Format-MigrationNames -Names $unfit)) -Light 'Amber' }
            }
        } catch { $rows += New-MigrationFinding -Result 'Not read' -Area 'Settings' -Item $leaf -Detail (Get-ShortError $_) -Light 'Red' }
    }

    if (@($done | Where-Object { $_.Kind -eq 'results' }).Count -gt 0 -and -not $script:Config.KeepResults) {
        $rows += New-MigrationFinding -Result 'This window only' -Area 'Saved results' -Item 'state\servers' -Detail 'keeping the results is switched off on the Settings tab: what was taken in is gone when this window closes' -Light 'Amber'
    }
    return $rows
}

function Get-MigrationTodo {
    # What is left for the administrator: everything that needs the servers, or a hand.  Lines for the report and the
    # log - nothing of it is started from here.
    param($Run)
    $todo = @()
    $ours = ConvertTo-ToolkitVersion -Text ([string]$script:Config.ToolVersion)

    $old = @($Run.Done | Where-Object { $_.Kind -eq 'results' } | Where-Object { $v = ConvertTo-ToolkitVersion -Text ([string]$_.Data.Version); (-not $v) -or ($ours -and $v -lt $ours) })
    if ($old.Count -gt 0) {
        $todo += ('{0} server(s) carry results an older version collected ({1}): check them again with this version - O/S Patching: Check status (ticked); Software: Check software (ticked); Health: Check health (ticked or all); Security: AUDIT (ticked or all)' -f $old.Count, (Format-MigrationNames -Names @($old | ForEach-Object { [string]$_.Item })))
    }
    if (@($Run.OpenRuns).Count -gt 0) { $todo += ('{0} install run(s) the previous version had open are noted here ({1}): O/S Patching: Check status (ticked) on those servers records how each ended' -f @($Run.OpenRuns).Count, (Format-MigrationNames -Names @($Run.OpenRuns))) }
    if ($Run.Settings -and @($Run.Settings.Changes).Count -gt 0) { $todo += ('{0} setting(s) changed here: those the servers are asked with (the look-back windows, the pending-reboot rule) apply from the next check' -f @($Run.Settings.Changes).Count) }

    # lib\01-Config.ps1: the values the Settings tab does not hold, text against text - nothing of either file is run
    $there = $Run.Source.Config
    $here = @{}
    try { $here = Read-ToolkitConfigText -Path (Join-Path $Run.Target.Root 'lib\01-Config.ps1') } catch { $here = @{} }
    # RemoteStaging: the folder on the servers has a step of its own (Invoke-MigrationServerFolder)
    $skip = @('ToolVersion', 'ToolName', 'RemoteStaging') + @($script:SettingSpecs | ForEach-Object { [string]$_.Key })
    $changed = @(foreach ($k in @(@($there.Keys) | Sort-Object)) { if ($skip -notcontains $k -and $here.ContainsKey($k) -and [string]$there[$k] -cne [string]$here[$k]) { '{0} (there {1}, here {2})' -f $k, $there[$k], $here[$k] } })
    if ($changed.Count -gt 0) { $todo += ('lib\01-Config.ps1 differs from the previous version''s in {0} value(s) the Settings tab does not hold: {1} - a change made by hand there has to be made here again; a default this version changed needs nothing' -f $changed.Count, ($changed -join '; ')) }

    # the data files: this version's are in use, never the previous ones (a file that cannot be read this moment counts
    # as one that differs - better looked at once too often)
    $myData = Split-Path -Path $Run.Target.Catalogue -Parent
    $differ = @()
    foreach ($d in @(Get-ChildItem -LiteralPath (Join-Path $Run.Source.Root 'data') -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin 'software-packages.psd1', 'README.txt' })) {
        $mineAt = Join-Path $myData $d.Name
        if (-not (Test-Path -LiteralPath $mineAt -PathType Leaf)) { continue }
        $same = $false
        try { $same = Test-MigrationSameBytes -Left $d.FullName -Right $mineAt } catch { $same = $false }
        if (-not $same) { $differ += [string]$d.Name }
    }
    if ($differ.Count -gt 0) { $todo += ('{0} file(s) of data\ differ from the previous version''s ({1}): this version''s are in use - a change made by hand there has to be made here again' -f $differ.Count, ($differ -join ', ')) }

    # the products UNINSTALL never touches: the packages of the previous catalogue are offered one by one, its
    # ProtectedProducts list is not - a name protected there by hand and not here would be removable here, unsaid
    $catThere = Read-MigrationCatalogue -Path (Join-Path $Run.Source.Root 'data\software-packages.psd1')
    $catHere = Read-MigrationCatalogue -Path $Run.Target.Catalogue
    if ($catThere -and $catHere) {
        $kept = @(@($catHere.ProtectedProducts) | Where-Object { $_ } | ForEach-Object { ([string]$_).Trim() })
        $only = @(@($catThere.ProtectedProducts) | Where-Object { $_ } | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ -and $kept -notcontains $_ } | Select-Object -Unique)
        if ($only.Count -gt 0) { $todo += ('the previous catalogue protects {0} product name(s) from UNINSTALL that this one does not ({1}): where they were added by hand there, add them to ProtectedProducts in data\software-packages.psd1 here - a name this version dropped needs nothing' -f $only.Count, (Format-MigrationNames -Names $only)) }
    } elseif ($catThere -and -not $catHere) { $todo += 'the software catalogue of this copy (data\software-packages.psd1) cannot be read as data: its ProtectedProducts could not be held against the previous one' }

    # log files and reports of the same name that are not the same file: never replaced, so the previous folder has the
    # only copy of its own
    foreach ($i in @($Run.Done | Where-Object { $_.Kind -eq 'folder' -and $_.Data })) {
        $names = @($i.Data.Differ | Where-Object { $_ })
        if ($names.Count -gt 0) { $todo += ('{0}: {1} file(s) of the same name differ here and were not replaced ({2}) - the previous folder has the only copy of its own: keep that folder, or copy them here by hand under another name' -f $i.Item, $names.Count, (Format-MigrationNames -Names $names)) }
    }

    # signed there, not signed here: an execution policy or application control that asks for signed scripts meets this copy next
    try {
        $theirs = [string](Get-AuthenticodeSignature -LiteralPath (Join-Path $Run.Source.Root $Run.Source.Launcher) -ErrorAction Stop).Status
        $mine = [string](Get-AuthenticodeSignature -LiteralPath (Join-Path $Run.Target.Root 'Start-WinRMToolkit.ps1') -ErrorAction Stop).Status
        if ($theirs -ne 'NotSigned' -and $mine -eq 'NotSigned') { $todo += 'the scripts of the previous version carry a code signature, those of this copy do not: sign this copy (About tab) where signed scripts are asked for' }
    } catch { }

    $copies = @(Get-ChildItem -LiteralPath (Join-Path $Run.Source.Root 'state\server-copies') -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.Name -replace '-local-winrm$', '' })
    if ($copies.Count -gt 0) { $todo += ('{0} copy(ies) for a server were written from the previous folder ({1}): each works from that folder and reports to it - write them again from this version (O/S Patching: Copy for a server)' -f $copies.Count, (Format-MigrationNames -Names $copies)) }

    $se = $script:Session
    if ($se) {
        $others = @($se.Others | Where-Object { [string]$_.Id -ne [string]$se.Id }).Count
        if ($others -gt 0) { $todo += ('{0} other window(s) have this copy open: press Reload lists + patches there, or start them again - lists and settings are read at the start' -f $others) }
    }
    return $todo
}

# ---------------------------------------------------------------------
#  THE SERVERS: the folder a version before this one kept there
# ---------------------------------------------------------------------
function Get-MigrationServerFolder {
    # The toolkit's folder on the servers, there and here, from the two lib\01-Config.ps1 (the previous one as text).
    # Returns There, Here, Known (the folder Remove-OldToolkitFolder gives up) and Offer: the previous version kept
    # the folder that command knows, and this copy keeps another.
    param($Source)
    $there = ''; if ($Source -and $Source.Config) { $there = ([string]$Source.Config['RemoteStaging']).Trim().TrimEnd('\') }
    $here = ([string]$script:Config.RemoteStaging).Trim().TrimEnd('\')
    $known = ([string]$script:Config.RemoteStagingBefore).Trim().TrimEnd('\')
    return [pscustomobject]@{ There = $there; Here = $here; Known = $known; Offer = [bool]($there -and $known -and $there -ieq $known -and $there -ine $here) }
}

function Get-MigrationFolderOutcome {
    # What one server answered to Remove-OldToolkitFolder: Kind (the outcome in a word or two), Detail (why, where it
    # was not done), Light, and Task - a task of Task Scheduler there still starts from the old folder.
    # -Marked: the server is marked "winrm: no", so nothing was sent to it.
    param($Result, [switch]$Marked)
    $o = [ordered]@{ Kind = 'Failed'; Detail = ''; Light = 'Red'; Task = $false }
    if (-not $Result) {
        $o.Kind = 'Not called'; $o.Light = 'Amber'
        $o.Detail = $(if ($Marked) { 'marked "winrm: no" in its list: nothing is sent to it from here' } else { 'nothing was sent to it' })
        return [pscustomobject]$o
    }
    if ($Result.PSObject.Properties['MayHaveRun'] -and $Result.MayHaveRun) { $o.Kind = 'No answer in time'; $o.Detail = ('the command may have run there, partly or wholly: {0}' -f $Result.Error); return [pscustomobject]$o }
    if (-not $Result.Reachable) { $o.Kind = 'No answer'; $o.Light = 'Amber'; $o.Detail = [string]$Result.Error; return [pscustomobject]$o }
    $said = [string]$Result.Output; $failed = [string]$Result.Failed
    $o.Task = ($said -match '(?m)^WARNING: the task \\WinRMToolkitTasks\\')
    if ($failed -match '(?s)^not done - .+? is in use: (.+)$') { $o.Kind = 'In use'; $o.Light = 'Amber'; $o.Detail = $Matches[1].Trim() }
    elseif ($failed -match '(?s)^not done - (.+)$') { $o.Kind = 'Not done'; $o.Light = 'Amber'; $o.Detail = $Matches[1].Trim() }
    elseif ($failed) { $o.Detail = $failed }
    elseif ($said -match '^Nothing to do:') { $o.Kind = 'No old folder'; $o.Light = 'Grey' }
    elseif ($said -match '^Left in part:') {
        $o.Kind = 'Left in part'; $o.Light = 'Amber'
        $o.Detail = [string](@($said -split "`r?`n" | Where-Object { $_ -match '^ERROR: ' } | Select-Object -First 1) -replace '^ERROR: ', '')
    }
    elseif ($said -match '^Removed:') { $o.Kind = 'Removed'; $o.Light = 'Green' }
    else { $o.Detail = [string]$Result.Result }
    return [pscustomobject]$o
}

function Get-MigrationFolderRows {
    # The answers of the servers by outcome - one row for each outcome, however many servers gave it: how many, which
    # (the first twelve by name) and, where it was not done, what the first of them said.
    # $Answers: Server, Outcome (Get-MigrationFolderOutcome).
    param([object[]]$Answers)
    $rows = @()
    foreach ($kind in 'Removed', 'No old folder', 'In use', 'Not done', 'Left in part', 'Failed', 'No answer in time', 'No answer', 'Not called') {
        $of = @($Answers | Where-Object { $_.Outcome.Kind -eq $kind })
        if ($of.Count -eq 0) { continue }
        $note = ''
        $first = @($of | Where-Object { $_.Outcome.Detail } | Select-Object -First 1)
        if ($first.Count -gt 0) { $note = [string]$first[0].Outcome.Detail; if ($of.Count -gt 1) { $note = '{0}: {1}' -f $first[0].Server, $note } }
        $rows += [pscustomobject]@{ Outcome = $kind; Servers = $of.Count; Which = (Format-MigrationNames -Names @($of | ForEach-Object { [string]$_.Server })); Note = $note; Light = [string]$of[0].Outcome.Light }
    }
    return $rows
}

function Invoke-MigrationServerFolder {
    # The one step of a migration that goes to the servers, and only after a Yes and a change record.  Where the
    # previous version kept the folder Remove-OldToolkitFolder knows and this copy keeps another, that command is run
    # on every server of the lists, the way the Commands tab runs it: recorded on each server, one row per server in
    # the change log, every answer in the output pane of the Commands tab.  The run gets ServerFolder - the answers by
    # outcome, for the report - and a line of "Left for the administrator" for whatever is not done: answered No, no
    # change record, a server that was busy or did not answer, a task of Task Scheduler that starts from the old
    # folder.
    param($Run)
    $f = Get-MigrationServerFolder -Source $Run.Source
    $text = 'Remove-OldToolkitFolder'
    $where = 'Commands tab, cheat sheet, "The folder of a version before 2.5"'
    $state = [pscustomobject]@{ There = $f.There; Here = $f.Here; Servers = 0; Ran = $false; Change = ''; Rows = @(); Note = '' }
    $todo = @()
    if (-not $f.There) {
        $todo += ('the folder the previous version kept on the servers could not be read from its lib\01-Config.ps1: where it was {0}, {1} moves its records into {2} and deletes it ({3})' -f $f.Known, $text, $f.Here, $where)
    } elseif ($f.There -ieq $f.Here) {
        return
    } elseif (-not $f.Offer) {
        $todo += ('the previous version kept its folder on the servers at {0} (RemoteStaging in its lib\01-Config.ps1); this copy keeps {1}, and {2} knows {3} only: what is in {0} on the servers stays there' -f $f.There, $f.Here, $text, $f.Known)
    } else {
        $groups = @($script:Groups | Where-Object { @($_.Servers).Count -gt 0 })
        $servers = @(Get-UniqueNames @(foreach ($g in $groups) { @($g.Servers) }))
        $state.Servers = $servers.Count
        if ($servers.Count -eq 0) {
            $todo += ('the previous version kept its folder on the servers at {0}, and the lists of this copy name no server: {1} moves its records into {2} and deletes it ({3})' -f $f.There, $text, $f.Here, $where)
        } else {
            $stays = ('{0} stays on the servers of the lists ({1}): {2} moves its records into {3} and deletes it ({4})' -f $f.There, $servers.Count, $text, $f.Here, $where)
            $shown = @($groups | Select-Object -First 12 | ForEach-Object { '    {0}  ({1})' -f $_.Name, @($_.Servers).Count })
            if ($groups.Count -gt 12) { $shown += ('    and {0} more list(s)' -f ($groups.Count - 12)) }
            $ask = "The previous version kept its folder on the servers at {0}.  This version keeps {1}.`n`n{2} moves the records of the old folder - the change log, run and result files, logs - into the new one, and deletes the old folder with what was staged in it.  It is not done on a server where a run of the toolkit is going.`n`n{3} server(s) in {4} list(s):`n{5}`n`nRun it on them now?  A change record is asked for next.`n`nNo: nothing is sent to a server, and the command stays in the cheat sheet of the Commands tab." -f $f.There, $f.Here, $text, $servers.Count, $groups.Count, ($shown -join "`n")
            Set-GuiStatus ('The folder of the previous version on the servers: {0} ...' -f $f.There)
            $answer = Show-PatcherMessage -Title 'Migrate from a previous version - the folder on the servers' -Buttons 'YesNo' -Icon 'Warning' -Default 'Button2' -Text $ask
            $action = 'Command (may change)'
            $rec = $null
            if ($answer -ne 'Yes') {
                Write-PatchLog ('MIGRATION: {0} not run on the servers - {1} answered {2}' -f $text, (Get-OperatorIdentity), $answer) 'WARN'
                $todo += $stays
            } else {
                $rec = Request-ChangeRecord -Action $action -Servers $servers -Items $text
                if (-not $rec) {
                    Write-PatchLog ('MIGRATION: {0} not run on the servers - no change record was given' -f $text) 'WARN'
                    $todo += $stays
                } elseif ($script:Config.CommandAskSafety -and -not (Confirm-SafetyChecks -Servers $servers -Activity 'The command')) {
                    Write-ChangeLog -Record $rec -Server $servers -Action $action -Item $text -Result 'aborted at the safety checks'
                    $todo += $stays
                    $rec = $null
                }
            }
            if ($rec) {
                Write-ChangeLog -Record $rec -Server $servers -Action $action -Item $text -Result 'approved - starting'
                $marked = @(Get-RemoteDisabledServers -Names $servers)
                $rows = @(Invoke-ServerCommand -Text $text -Servers $servers -Change $rec)
                $answers = @(foreach ($r in $rows) {
                    $o = Get-MigrationFolderOutcome -Result $r.Result -Marked:($marked -contains [string]$r.Server)
                    $told = $(if ($r.Result) { Get-CommandResultText -Result $r.Result } else { 'not called - ' + $o.Detail })
                    Write-ChangeLog -Record $rec -Server $r.Server -Action $action -Item $text -Result $told
                    [pscustomobject]@{ Server = [string]$r.Server; Outcome = $o }
                })
                $state.Ran = $true
                $state.Change = [string](Format-ChangeText $rec)
                $state.Rows = @(Get-MigrationFolderRows -Answers $answers)
                $state.Note = ('{0}, change {1}: the records go to {2}.  One row for each server is in the change log.' -f $text, $state.Change, $f.Here)
                $left = @($answers | Where-Object { $_.Outcome.Kind -notin 'Removed', 'No old folder' })
                $tasks = @($answers | Where-Object { $_.Outcome.Task })
                $level = 'OK'; if ($left.Count -gt 0) { $level = 'WARN' }
                Write-PatchLog ('MIGRATION: {0} on {1} server(s): {2}' -f $text, $servers.Count, (@($state.Rows | ForEach-Object { '{0} {1}' -f $_.Servers, $_.Outcome }) -join ', ')) $level
                if ($left.Count -gt 0) { $todo += ('{0} is still on {1} server(s), or may be ({2}): run {3} on them from the Commands tab - where a run of the toolkit was going, when it is over' -f $f.There, $left.Count, (Format-MigrationNames -Names @($left | ForEach-Object { [string]$_.Server })), $text) }
                if ($tasks.Count -gt 0) { $todo += ('{0} server(s) have a task of Task Scheduler that starts from {1} ({2}): it does not run until it is deployed again - Commands tab, Task Scheduler: Deploy and start' -f $tasks.Count, $f.There, (Format-MigrationNames -Names @($tasks | ForEach-Object { [string]$_.Server }))) }
                try { Show-CommandRun -Text $text -Rows $rows -Risk (Get-CommandRisk -Text $text) -Change $rec }
                catch { Write-PatchLog ('The answers of the servers were not shown on the Commands tab: {0}' -f (Get-ShortError $_)) 'WARN' }
            }
        }
    }
    $Run | Add-Member -NotePropertyName ServerFolder -NotePropertyValue $state -Force
    foreach ($t in $todo) { Write-PatchLog ('   to do: ' + $t) 'INFO' }
    $Run.Todo = @($Run.Todo) + @($todo)
    # the report again, with this step in it: the same file as before
    try {
        $Run.Html = New-MigrationReportHtml -Run $Run
        $Run.Report = Save-MigrationReport -Run $Run
    } catch { Write-PatchLog ("The migration report could not be written again: {0}" -f (Get-ShortError $_)) 'WARN' }
}

# ---------------------------------------------------------------------
#  THE REPORT
# ---------------------------------------------------------------------
function New-MigrationReportHtml {
    param($Run)
    $version = [string]$Run.Source.Version; if (-not $version) { $version = 'not readable' }
    $facts = @()
    $facts += , @('Previous version', $version)
    $facts += , @('From', [string]$Run.Source.Root)
    $facts += , @('Into', [string]$Run.Target.Root)
    $facts += , @('Brought across', ('{0} item(s)' -f @($Run.Done).Count))
    if ($Run.Replaced -gt 0) { $facts += , @('Replaced here, kept in', [string]$Run.Kept) }
    if ($Run.Failed -gt 0) { $facts += , @('Failed', [string]$Run.Failed) }
    $sections = @()
    $sections += @{ Heading = 'Left for the administrator'; Lines = @($Run.Todo) }
    $onServers = $null; if ($Run.PSObject.Properties['ServerFolder']) { $onServers = $Run.ServerFolder }
    if ($onServers -and @($onServers.Rows).Count -gt 0) { $sections += @{ Heading = 'The previous folder on the servers, by outcome'; Note = [string]$onServers.Note; Rows = @($onServers.Rows); Columns = @('Outcome', 'Servers', 'Which', 'Note'); NoWrap = @('Outcome', 'Servers'); SoftBreak = @('Which', 'Note') } }
    if (@($Run.Findings).Count -gt 0) { $sections += @{ Heading = 'Read again by this version'; Rows = @($Run.Findings); Columns = @('Result', 'Area', 'Item', 'Detail'); NoWrap = @('Result', 'Area'); SoftBreak = @('Item', 'Detail') } }
    $sections += @{ Heading = 'Brought across'; Rows = @($Run.Rows); Columns = @('Outcome', 'Step', 'Item', 'Note'); NoWrap = @('Outcome', 'Step'); SoftBreak = @('Item', 'Note') }
    if (@($Run.Left).Count -gt 0) { $sections += @{ Heading = 'Not ticked: as it is here'; Rows = @($Run.Left); Columns = @('Compared', 'Step', 'Item', 'What differs'); NoWrap = @('Compared', 'Step'); SoftBreak = @('Item') } }
    return (New-DetailsHtml -Title 'Migration from a previous version' -Subtitle ('{0} {1}' -f $script:Config.ToolName, $script:Config.ToolVersion) -Console 'About' -Facts $facts -Sections $sections)
}

function Save-MigrationReport {
    # The page into reports\ as Migration-<time>.html; returns the path
    param($Run)
    $folder = [string]$Run.Target.Reports
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    $path = Join-Path $folder ('Migration-{0}.html' -f $Run.Stamp)
    [System.IO.File]::WriteAllText($path, [string]$Run.Html, (New-Object System.Text.UTF8Encoding($true)))
    Write-PatchLog "Saved: $path" 'OK'
    return $path
}

# ---------------------------------------------------------------------
#  THE WINDOW: a folder, then one step per kind of data, then the copy
# ---------------------------------------------------------------------
function Get-MigrationSuggestion {
    # A folder to start from: the toolkit folder beside this one that holds the newest version older than this copy's
    # ('' when there is none).  It only fills the box - nothing is compared until Compare is pressed.
    $mine = [System.IO.Path]::GetFullPath([string]$script:RootFolder).TrimEnd('\')
    $parent = Split-Path -Path $mine -Parent
    if (-not $parent) { return '' }
    $ours = ConvertTo-ToolkitVersion -Text ([string]$script:Config.ToolVersion)
    $best = ''; $bestVersion = $null
    foreach ($d in @(Get-ChildItem -LiteralPath $parent -Directory -ErrorAction SilentlyContinue)) {
        if ($d.FullName.TrimEnd('\') -ieq $mine) { continue }
        $config = Join-Path $d.FullName 'lib\01-Config.ps1'
        if (-not (Test-Path -LiteralPath $config -PathType Leaf)) { continue }
        $v = $null
        try { $v = ConvertTo-ToolkitVersion -Text ([string](Read-ToolkitConfigText -Path $config)['ToolVersion']) } catch { $v = $null }
        if (-not $v -and (Test-Path -LiteralPath (Join-Path $d.FullName 'Start-OfflinePatcher.ps1') -PathType Leaf)) { $v = [version]'1.0' }
        if (-not $v -or ($ours -and $v -ge $ours)) { continue }
        $spoke = Read-MigrationJson -Path (Join-Path $d.FullName 'settings\spoke.json')
        if ($spoke -and $spoke.PSObject.Properties['ServerCopy'] -and $spoke.ServerCopy) { continue }   # a copy for a server holds no data of its own
        if (-not $bestVersion -or $v -gt $bestVersion) { $best = $d.FullName; $bestVersion = $v }
    }
    return $best
}

function New-MigrationWindow {
    # The window, built and wired; Show-MigrationWindow shows it.  Its parts and where it stands are in
    # $script:Gui['Migration']: Source (Get-MigrationSource), Steps (Get-MigrationPlan), Index (the step on screen;
    # one past the last = the summary before the copy), Run (the result of the copy).
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Migrate from a previous version'
    $dlg.Size = New-Object System.Drawing.Size(1120, 680); $dlg.MinimumSize = New-Object System.Drawing.Size(940, 460)
    $dlg.StartPosition = 'CenterParent'; $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9); $dlg.MinimizeBox = $false; $dlg.ShowInTaskbar = $false
    $grid = New-ConsoleGrid -Columns @(@{ Name = 'Compared'; Width = 110 }, @{ Name = 'Item'; Width = 300 }, @{ Name = 'Previous version'; Width = 170 }, @{ Name = 'This copy'; Width = 170 }, @{ Name = 'What differs'; Width = 300; Fill = $true })
    $sum = New-ConsoleGrid -NoCheckBoxes -Columns @(@{ Name = 'Step'; Width = 280 }, @{ Name = 'Ticked'; Width = 110 }, @{ Name = 'To copy'; Width = 120 }, @{ Name = 'Replaced here'; Width = 300; Fill = $true })
    $sum.Visible = $false
    # a row that is the same here never takes a tick
    $grid.Add_ItemCheck({ $r = $this.Items[$_.Index].Tag; if ($r -and $r.State -eq 'Same' -and [string]$_.NewValue -eq 'Checked') { $_.NewValue = [System.Windows.Forms.CheckState]::Unchecked } })
    $grid.Add_ItemChecked({ if (-not $script:GridProgrammatic) { Update-MigrationHeading } })
    $grid.Add_DoubleClick({ Show-MigrationItemDetails })   # the row in full: which settings change, which fields differ
    $dlg.Controls.Add($grid); $dlg.Controls.Add($sum)
    $top = New-Object System.Windows.Forms.Panel
    $top.Dock = 'Top'; $top.Height = 106; $top.Width = $dlg.ClientSize.Width
    $caption = New-Object System.Windows.Forms.Label
    $caption.Text = 'Folder of the previous version'; $caption.AutoSize = $true; $caption.Location = New-Object System.Drawing.Point(10, 14)
    $box = New-Object System.Windows.Forms.TextBox
    $box.Location = New-Object System.Drawing.Point(196, 11); $box.Size = New-Object System.Drawing.Size(($top.Width - 196 - 226), 23); $box.Anchor = 'Top,Left,Right'
    $box.Text = Get-MigrationSuggestion
    $box.Add_KeyDown({ if ($_.KeyCode -eq 'Enter') { $_.SuppressKeyPress = $true; Set-MigrationFolder -Path $this.Text } })
    $browse = New-Object System.Windows.Forms.Button
    $browse.Text = 'Browse...'; $browse.Size = New-Object System.Drawing.Size(100, 26); $browse.Location = New-Object System.Drawing.Point(($top.Width - 218), 9); $browse.Anchor = 'Top,Right'
    Set-ButtonFace -Button $browse
    $browse.Add_Click({ Select-MigrationFolder })
    $compare = New-Object System.Windows.Forms.Button
    $compare.Text = 'Compare'; $compare.Size = New-Object System.Drawing.Size(100, 26); $compare.Location = New-Object System.Drawing.Point(($top.Width - 110), 9); $compare.Anchor = 'Top,Right'
    Set-ButtonFace -Button $compare
    $compare.Add_Click({ $m = $script:Gui['Migration']; if ($m) { Set-MigrationFolder -Path $m.Box.Text } })
    $status = New-Object System.Windows.Forms.Label
    $status.AutoSize = $false; $status.AutoEllipsis = $true; $status.Location = New-Object System.Drawing.Point(10, 44); $status.Size = New-Object System.Drawing.Size(($top.Width - 20), 34); $status.Anchor = 'Top,Left,Right'
    $heading = New-Object System.Windows.Forms.Label
    $heading.AutoSize = $false; $heading.AutoEllipsis = $true; $heading.Font = New-Object System.Drawing.Font('Segoe UI', 9.75, [System.Drawing.FontStyle]::Bold)
    $heading.Location = New-Object System.Drawing.Point(10, 82); $heading.Size = New-Object System.Drawing.Size(($top.Width - 20), 20); $heading.Anchor = 'Top,Left,Right'
    $top.Controls.AddRange([System.Windows.Forms.Control[]]@($caption, $box, $browse, $compare, $status, $heading))
    $dlg.Controls.Add($top)
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(
        @{ Text = 'Tick all'; Width = 90 }, @{ Text = 'Untick all'; Width = 90 }, @{ Text = 'Back'; Width = 90 }, @{ Text = 'Next'; Width = 90 }
        @{ Text = 'Copy the ticked items'; Width = 180; Colour = 'LightGreen'; Tip = 'Copies what is ticked in every step into this copy' }
        @{ Text = 'Close'; Width = 90; Result = 'Cancel' })
    $b = $bar.Buttons
    $b[0].Add_Click({ Set-MigrationTicks -Checked $true })
    $b[1].Add_Click({ Set-MigrationTicks -Checked $false })
    $b[2].Add_Click({ Move-MigrationStep -By -1 })
    $b[3].Add_Click({ Move-MigrationStep -By 1 })
    $b[4].Add_Click({ Start-MigrationCopy })
    $dlg.CancelButton = $b[5]
    # no way out while the copy runs: a half-made copy must end by itself (it puts back what it could not finish)
    $dlg.Add_FormClosing({ $m = $script:Gui['Migration']; if ($m -and $m.Working) { $_.Cancel = $true } })
    $script:Gui['Migration'] = @{ Form = $dlg; Box = $box; Browse = $browse; Compare = $compare; Status = $status; Heading = $heading; Grid = $grid; Summary = $sum
                                  TickAll = $b[0]; UntickAll = $b[1]; Back = $b[2]; Next = $b[3]; Copy = $b[4]; Close = $b[5]
                                  Source = $null; Steps = @(); Index = 0; Run = $null; Working = $false }
    Show-MigrationStep
    return $dlg
}

function Select-MigrationFolder {
    # Browse...: a folder picked in Windows' own dialog is compared at once
    $w = $script:Gui['Migration']; if (-not $w) { return }
    $pick = New-Object System.Windows.Forms.FolderBrowserDialog
    try {
        $pick.Description = 'The folder of the previous version - the one that holds its Start-WinRMToolkit.ps1'
        $pick.ShowNewFolderButton = $false
        $start = ([string]$w.Box.Text).Trim()
        if (-not $start -or -not (Test-Path -LiteralPath $start -PathType Container)) { $start = Split-Path -Path ([string]$script:RootFolder) -Parent }
        if ($start) { $pick.SelectedPath = $start }
        if ($pick.ShowDialog($w.Form) -ne 'OK') { return }
        Set-MigrationFolder -Path $pick.SelectedPath
    } finally { $pick.Dispose() }
}

function Set-MigrationFolder {
    # Compare: the folder is looked at (Get-MigrationSource) and held against this copy (Get-MigrationPlan); the window
    # then stands on the first step that has something to show
    param([string]$Path)
    $w = $script:Gui['Migration']; if (-not $w) { return }
    $w.Steps = @(); $w.Index = 0; $w.Source = $null; $w.Run = $null
    $src = Get-MigrationSource -Path $Path
    if (-not $src.Ok) { $w.Status.Text = ('Not a folder to migrate from: {0}' -f $src.Reason); Show-MigrationStep; return }
    $w.Box.Text = $src.Root
    $w.Status.Text = 'Comparing ...'
    if ($w.Form.Visible) { $w.Form.UseWaitCursor = $true; $w.Form.Refresh() }
    try {
        $w.Steps = @(Get-MigrationPlan -Source $src)
        $w.Source = $src
        $version = [string]$src.Version; if (-not $version) { $version = 'not readable' }
        $line = ('Version {0}' -f $version)
        if (@($w.Steps).Count -eq 0) { $line += ' - nothing in it to bring across' }
        if (@($src.Findings).Count -gt 0) { $line += [Environment]::NewLine + (@($src.Findings) -join '; ') }
        $w.Status.Text = $line
    } catch {
        $w.Steps = @()
        $w.Status.Text = ('The comparison stopped: {0}' -f (Get-ShortError $_))
        Write-PatchLog ("Migration: comparing with {0} stopped: {1}" -f $src.Root, (Get-ShortError $_)) 'ERROR'
    } finally { $w.Form.UseWaitCursor = $false }
    Show-MigrationStep
}

function Save-MigrationTicks {
    # The ticks of the step on screen, kept on its items
    $w = $script:Gui['Migration']; if (-not $w) { return }
    if ($w.Index -ge @($w.Steps).Count) { return }
    foreach ($li in $w.Grid.Items) { $r = $li.Tag; if ($r) { $r.Tick = ([bool]$li.Checked -and $r.State -ne 'Same') } }
}

function Set-MigrationTicks {
    # Tick all / Untick all: every row of the step on screen that can carry a tick
    param([bool]$Checked)
    $w = $script:Gui['Migration']; if (-not $w) { return }
    if ($w.Index -ge @($w.Steps).Count) { return }
    $script:GridProgrammatic = $true
    try { foreach ($li in $w.Grid.Items) { $li.Checked = ($Checked -and $li.Tag.State -ne 'Same') } } finally { $script:GridProgrammatic = $false }
    Update-MigrationHeading
}

function Move-MigrationStep {
    # Back / Next: the ticks of the step are kept, then the window stands on the step before or after
    param([int]$By)
    $w = $script:Gui['Migration']; if (-not $w) { return }
    Save-MigrationTicks
    $w.Index = [Math]::Max(0, [Math]::Min(@($w.Steps).Count, ([int]$w.Index + $By)))
    Show-MigrationStep
}

function Show-MigrationStep {
    # Paints the step the window stands on - or, past the last one, what is ticked in each and the room it needs
    $w = $script:Gui['Migration']; if (-not $w) { return }
    $steps = @($w.Steps)
    $atEnd = ($steps.Count -gt 0 -and $w.Index -ge $steps.Count)
    $w.Grid.Visible = (-not $atEnd); $w.Summary.Visible = $atEnd
    $w.Back.Enabled = ($w.Index -gt 0)
    $w.Next.Enabled = ($steps.Count -gt 0 -and -not $atEnd)
    $w.TickAll.Enabled = $w.Next.Enabled; $w.UntickAll.Enabled = $w.Next.Enabled
    $w.Copy.Enabled = $false
    if ($steps.Count -eq 0) { $w.Heading.Text = ''; Set-GridRows -Grid $w.Grid -Rows @() -NoKeepChecks; return }
    if ($atEnd) {
        $total = Get-MigrationSummary -Steps $steps
        Set-GridRows -Grid $w.Summary -Rows @($total.Rows) -NoKeepChecks
        $w.Heading.Text = ('Step {0} of {0}: {1} item(s) ticked - {2}' -f ($steps.Count + 1), $total.Count, $total.Room)
        $w.Copy.Enabled = ($total.Count -gt 0 -and $total.Fits)
        return
    }
    Set-GridRows -Grid $w.Grid -Rows @($steps[$w.Index].Items) -NoKeepChecks -CellColourProperty 'Cells'
    $script:GridProgrammatic = $true
    try { foreach ($li in $w.Grid.Items) { $li.Checked = [bool]$li.Tag.Tick } } finally { $script:GridProgrammatic = $false }
    Update-MigrationHeading
}

function Update-MigrationHeading {
    # The heading of the step on screen: where the window stands, what the comparison found, and what is ticked now with
    # the room it needs on the disk it goes to - before anything is copied
    $w = $script:Gui['Migration']; if (-not $w) { return }
    $steps = @($w.Steps)
    if ($w.Index -ge $steps.Count) { return }
    $step = $steps[$w.Index]
    $items = @($step.Items)
    $ticked = @(foreach ($li in $w.Grid.Items) { if ($li.Checked -and $li.Tag -and $li.Tag.State -ne 'Same') { $li.Tag } })
    $room = Get-MigrationRoom -Items $ticked
    $differ = @($items | Where-Object { $_.State -eq 'Differs' }).Count
    $verb = 'differ'; if ($differ -eq 1) { $verb = 'differs' }
    $w.Heading.Text = ('Step {0} of {1}: {2} - {3} not here yet, {4} {5}, {6} the same. Ticked: {7} ({8})' -f ($w.Index + 1), ($steps.Count + 1), $step.Title,
        @($items | Where-Object { $_.State -eq 'New' }).Count, $differ, $verb, @($items | Where-Object { $_.State -eq 'Same' }).Count, $ticked.Count, $room.Text)
}

function Get-MigrationItemDetails {
    # One row in full, for the page a double-click opens: what the row can only count is spelled out - the settings
    # that change here, the fields of a package entry that differ, the servers only one of two lists names.  Reads only.
    # Returns @{ Facts; Sections } for New-DetailsHtml.
    param($Entry)
    $facts = @()
    $facts += , @('Compared', [string]$Entry.Compared)
    if ([string]$Entry.'Previous version') { $facts += , @('Previous version', [string]$Entry.'Previous version') }
    if ([string]$Entry.'This copy') { $facts += , @('This copy', [string]$Entry.'This copy') }
    if ([string]$Entry.From) { $facts += , @('From', [string]$Entry.From) }
    if ([string]$Entry.To) { $facts += , @('Into', [string]$Entry.To) }
    $sections = @()
    if ([string]$Entry.'What differs') { $sections += @{ Heading = 'What differs'; Lines = @([string]$Entry.'What differs') } }
    $leaf = ''; if ([string]$Entry.To) { $leaf = Split-Path -Path ([string]$Entry.To) -Leaf }
    if ($Entry.Kind -eq 'settings' -and [string]$Entry.From) {
        $plan = Get-MigrationSettingsPlan -Path ([string]$Entry.From)
        if ($plan.Readable) {
            $sections += @{ Heading = 'Settings that change here'; Lines = @($plan.Changes) }
            if (@($plan.Weaker).Count -gt 0) { $sections += @{ Heading = 'Weaker than what is in use here'; Lines = @($plan.Weaker) } }
            if (@($plan.Notes).Count -gt 0) { $sections += @{ Heading = 'Worth knowing'; Lines = @($plan.Notes) } }
            $not = @(@($plan.Unknown | ForEach-Object { '{0}: not a setting of this version' -f $_ }) + @($plan.Unfit | ForEach-Object { '{0} - the default stays' -f $_ }))
            if ($not.Count -gt 0) { $sections += @{ Heading = 'Not taken by this version'; Lines = $not } }
        }
    }
    elseif ($Entry.Kind -eq 'package' -and $Entry.Data -and $Entry.Data.Entry) {
        $theirs = $Entry.Data.Entry; $mine = $Entry.Data['Mine']
        $names = @($theirs.Keys | Sort-Object)
        if ($mine) { $names = @($Entry.Data['Fields']) }
        $rows = @(foreach ($n in $names) { [pscustomobject]@{ Field = [string]$n; 'Previous version' = (ConvertTo-MigrationText -Value $theirs[$n]); 'This copy' = $(if ($mine) { ConvertTo-MigrationText -Value $mine[$n] } else { '' }) } })
        $cols = @('Field', 'Previous version'); if ($mine) { $cols += 'This copy' }
        $sections += @{ Heading = $(if ($mine) { 'Fields that differ' } else { 'The entry' }); Rows = $rows; Columns = $cols; NoWrap = @('Field'); SoftBreak = @('Previous version', 'This copy') }
    }
    elseif ($Entry.Kind -eq 'runs' -and $Entry.Data -and $Entry.Data.Runs) {
        $sections += @{ Heading = 'Install runs not noted here'; Lines = @($Entry.Data.Runs | ForEach-Object { '{0}: started {1} by {2}, {3}' -f $_.Value.Server, $_.Value.Started, $_.Value.Operator, ((@($_.Value.KBs) | Where-Object { $_ }) -join ', ') }) }
    }
    elseif ($Entry.Kind -eq 'folder' -and $Entry.Data) {
        $absent = @($Entry.Data.Files | Where-Object { $_ } | ForEach-Object { $_.FullName.Substring(([string]$Entry.Data.Base).Length) })
        $unlike = @($Entry.Data.Differ | Where-Object { $_ })
        if ($absent.Count -gt 0) { $sections += @{ Heading = 'Files that are not here'; Lines = @(Format-MigrationNames -Names $absent -Max 60) } }
        if ($unlike.Count -gt 0) { $sections += @{ Heading = 'Files of the same name that differ here (never replaced)'; Lines = @(Format-MigrationNames -Names $unlike -Max 60) } }
    }
    elseif ($Entry.Step -eq 'Lists' -and $Entry.State -ne 'Same') {
        $theirs = @(Get-MigrationListNames -Path ([string]$Entry.From) | Sort-Object)
        $ours = @(); if ($Entry.State -eq 'Differs') { $ours = @(Get-MigrationListNames -Path ([string]$Entry.To) | Sort-Object) }
        $sections += @{ Heading = $(if ($Entry.State -eq 'Differs') { 'Servers only the previous list names' } else { 'Servers the list names' }); Lines = @($theirs | Where-Object { $ours -notcontains $_ }) }
        if ($Entry.State -eq 'Differs') { $sections += @{ Heading = 'Servers only the list here names'; Lines = @($ours | Where-Object { $theirs -notcontains $_ }) } }
    }
    elseif ($Entry.Step -eq 'Security' -and $leaf -ieq 'tailoring.json' -and $Entry.State -ne 'Same') {
        $doc = Read-MigrationJson -Path ([string]$Entry.From)
        if ($doc) {
            $known = @{}; foreach ($c in @($script:Checks)) { $known[[string]$c.Id] = $true }
            $rows = @(@($doc.rules | Where-Object { $_ }) | ForEach-Object { [pscustomobject]@{ Check = [string]$_.check; Scope = [string]$_.scope; Action = [string]$_.action; Review = [string]$_.review; 'In this version' = $(if ($known.ContainsKey([string]$_.check)) { 'a check of this version' } else { 'no such check: the rule changes nothing' }); Light = $(if ($known.ContainsKey([string]$_.check)) { '' } else { 'Amber' }) } })
            $sections += @{ Heading = 'The rules of the previous version'; Rows = $rows; Columns = @('Check', 'Scope', 'Action', 'Review', 'In this version'); NoWrap = @('Check', 'Review') }
        }
    }
    elseif ($Entry.Step -eq 'Settings' -and [string]$Entry.Item -in 'applications.json', 'portals.json' -and $Entry.State -ne 'Same') {
        $doc = Read-MigrationJson -Path ([string]$Entry.From)
        if ($doc -and [string]$Entry.Item -eq 'applications.json') {
            $rows = @(@($doc.Applications | Where-Object { $_ }) | ForEach-Object { [pscustomobject]@{ Application = [string]$_.Name; Servers = ((@($_.Servers) | Where-Object { $_ }) -join ', '); Changed = [string]$_.Changed; By = [string]$_.ChangedBy } })
            $sections += @{ Heading = 'The applications of the previous version'; Rows = $rows; Columns = @('Application', 'Servers', 'Changed', 'By'); NoWrap = @('Changed') }
        }
        elseif ($doc) {
            $rows = @(@($doc.Portals | Where-Object { $_ }) | ForEach-Object { [pscustomobject]@{ Link = [string]$_.Name; Category = [string]$_.Category; Address = [string]$_.Url; Changed = [string]$_.Changed; By = [string]$_.ChangedBy } })
            $sections += @{ Heading = 'The links of the previous version'; Rows = $rows; Columns = @('Link', 'Category', 'Address', 'Changed', 'By'); NoWrap = @('Changed'); SoftBreak = @('Address') }
        }
    }
    elseif ($Entry.Step -eq 'Settings' -and [string]$Entry.Item -eq 'tasks.json' -and $Entry.State -ne 'Same') {
        $doc = Read-MigrationJson -Path ([string]$Entry.From)
        if ($doc -and $doc.Tasks) {
            # a file of version 2.5 holds one syslog server for a task; a later one a list of destinations, each with
            # who sends to it - and, under DailyCheck and Custom, the tasks that run at a time (82-Commands-TimedTasks.ps1)
            $rows = @(); $listed = $false
            foreach ($oneTask in @($doc.Tasks.PSObject.Properties)) {
                if (-not $oneTask.Value -or [string]$oneTask.Name -in 'DailyCheck', 'Custom') { continue }
                if ($oneTask.Value.PSObject.Properties['Destinations']) { $listed = $true }
                $all = @(ConvertTo-TaskDestinationList -Saved $oneTask.Value)
                foreach ($d in $all) {
                    $ticks = 'as the data file has them'
                    if ($null -ne $d.Categories) { $ticks = ('{0} ticked' -f @($d.Categories).Count) }
                    $rows += [pscustomobject]@{ Task = [string]$oneTask.Name; Destination = (Get-TaskDestinationName -Destination $d); 'Sends to' = (Get-TaskTargetText -Settings $d); Categories = $ticks
                        For = (Get-TaskAssignmentText -Destination $d -Alone:($all.Count -eq 1)); Saved = [string]$doc.Saved; By = [string]$doc.SavedBy }
                }
            }
            $columns = @('Task', 'Sends to', 'Categories', 'Saved', 'By')
            if ($listed) { $columns = @('Task', 'Destination', 'Sends to', 'Categories', 'For', 'Saved', 'By') }
            $sections += @{ Heading = 'The task settings of the previous version'; Rows = $rows; Columns = $columns; NoWrap = @('Saved') }
            $timedRows = @()
            if ($doc.Tasks.PSObject.Properties['DailyCheck'] -and $doc.Tasks.DailyCheck) {
                $timedRows += [pscustomobject]@{ Task = 'Daily check'; Runs = ('every day at {0}' -f [string]$doc.Tasks.DailyCheck.At); 'What it is for' = ''; Added = ''; By = '' }
            }
            if ($doc.Tasks.PSObject.Properties['Custom'] -and $doc.Tasks.Custom) {
                foreach ($ownTask in @($doc.Tasks.Custom.List | Where-Object { $_ })) {
                    $ownRecord = ConvertTo-CustomTask -Saved $ownTask
                    $timedRows += [pscustomobject]@{ Task = [string]$ownRecord.Id; Runs = (Get-TaskSchedule -Task ([pscustomobject]@{ Kind = 'Custom'; Record = $ownRecord })).Text; 'What it is for' = [string]$ownRecord.About
                        Added = [string]$ownRecord.AddedAt; By = [string]$ownRecord.AddedBy }
                }
            }
            if ($timedRows.Count -gt 0) { $sections += @{ Heading = 'The tasks that run at a time, in the previous version'; Rows = $timedRows; Columns = @('Task', 'Runs', 'What it is for', 'Added', 'By'); NoWrap = @('Added') } }
        }
    }
    return @{ Facts = $facts; Sections = $sections }
}

function Show-MigrationItemDetails {
    # A double-click on a row: the item in full (Get-MigrationItemDetails), in the details window.  -Entry: that item
    # instead of the row selected in the window.
    param($Entry = $null)
    $w = $script:Gui['Migration']; if (-not $w -or $w.Working) { return }
    if (-not $Entry) { $sel = @($w.Grid.SelectedItems)[0]; if ($sel) { $Entry = $sel.Tag } }
    if (-not $Entry) { return }
    $title = ''; foreach ($s in @($w.Steps)) { if ([string]$s.Key -eq [string]$Entry.Step) { $title = [string]$s.Title } }
    $d = Get-MigrationItemDetails -Entry $Entry
    Show-DetailsWindow -Title ('Migration: ' + [string]$Entry.Item) -Html (New-DetailsHtml -Title ([string]$Entry.Item) -Subtitle ('Migrate from a previous version - ' + $title) -Console 'About' -Facts $d.Facts -Sections $d.Sections)
}

function Start-MigrationCopy {
    # Copy the ticked items: asked once, then the copy and this version's own reading of what came (Invoke-Migration),
    # the window locked and its heading saying what is being done.  The window closes when it is over.
    $w = $script:Gui['Migration']; if (-not $w -or $w.Working -or -not $w.Source) { return }
    Save-MigrationTicks
    $total = Get-MigrationSummary -Steps $w.Steps
    if ($total.Count -eq 0 -or -not $total.Fits) { Show-MigrationStep; return }
    $replaced = @(Get-MigrationTicked -Steps $w.Steps | Where-Object { $_.State -eq 'Differs' -and $_.Kind -in 'file', 'package', 'settings' }).Count
    $ask = "Bring {0} item(s) across?`n`nFrom:  {1}`nInto:  {2}`n`n{3}`n`nNothing in the previous folder is changed." -f $total.Count, $w.Source.Root, (Get-MigrationTarget).Root, $total.Room
    if ($replaced -gt 0) { $ask += ("`n{0} of them replace what is here; each replaced file is kept in state\migration first." -f $replaced) }
    if ((Show-PatcherMessage -Title 'Migrate from a previous version' -Buttons 'YesNo' -Icon 'Question' -Text $ask) -ne 'Yes') { return }
    $parts = @($w.Box, $w.Browse, $w.Compare, $w.TickAll, $w.UntickAll, $w.Back, $w.Next, $w.Copy, $w.Close)
    $w.Working = $true
    foreach ($c in $parts) { $c.Enabled = $false }
    $w.Form.UseWaitCursor = $true
    try {
        $w.Run = Invoke-Migration -Source $w.Source -Steps $w.Steps -Progress {
            param([string]$Text)
            $m = $script:Gui['Migration']
            if ($m) { $m.Heading.Text = $Text }
            [System.Windows.Forms.Application]::DoEvents()
        }
    } catch {
        $w.Run = $null
        $w.Status.Text = ('Stopped, nothing more is copied: {0}' -f (Get-ShortError $_))
        Write-PatchLog ("MIGRATION stopped: {0}" -f (Get-ShortError $_)) 'ERROR'
    } finally {
        $w.Working = $false
        $w.Form.UseWaitCursor = $false
        foreach ($c in $parts) { $c.Enabled = $true }
    }
    if ($w.Run) { $w.Form.DialogResult = [System.Windows.Forms.DialogResult]::OK; $w.Form.Close() } else { Show-MigrationStep }
}

function Complete-MigrationInWindow {
    # After a copy: the lists, the libraries and the saved results are read again the way Reload reads them, the
    # Settings page shows what is in use now, every console judges again when it is next shown, the folder a version
    # before this one kept on the servers is dealt with (asked first) - and the report opens
    param($Run)
    Set-GuiStatus 'Reading the lists, the libraries and the saved results again ...'
    if ($Run.Settings) {
        try { Set-SettingsForm -Values (Get-SettingsLive); Update-TrellixShown }
        catch { Write-PatchLog ("The Settings page was not filled again: {0}" -f (Get-ShortError $_)) 'WARN' }
    }
    Clear-CheckRowCache
    if ($script:Gui['Stale'] -and $script:Gui['RefreshByConsole']) { foreach ($k in @($script:Gui['RefreshByConsole'].Keys)) { $script:Gui['Stale'][$k] = $true } }
    # the report opens whatever the reading says: what was brought across is on disk either way
    try { Initialize-ToolkitData }
    catch { Write-PatchLog ("After the migration the lists and libraries were not read again: {0} - press Reload lists + patches" -f (Get-ShortError $_)) 'ERROR' }
    try { Invoke-MigrationServerFolder -Run $Run }
    catch { Write-PatchLog ("The folder of the previous version on the servers was not dealt with: {0} - Remove-OldToolkitFolder is in the cheat sheet of the Commands tab" -f (Get-ShortError $_)) 'ERROR' }
    if ($Run.Html) { Show-DetailsWindow -Title 'Migration from a previous version' -Html ([string]$Run.Html) }
}

function Show-MigrationWindow {
    # The About tab's "Migrate from a previous version..." button
    if (-not (Test-MigrationOffered)) { return }
    $dlg = New-MigrationWindow
    $run = $null
    try {
        [void]$dlg.ShowDialog($script:Gui['Form'])
        if ($script:Gui['Migration']) { $run = $script:Gui['Migration'].Run }
    } finally { $script:Gui.Remove('Migration'); $dlg.Dispose() }
    if ($run) { Complete-MigrationInWindow -Run $run }
}
