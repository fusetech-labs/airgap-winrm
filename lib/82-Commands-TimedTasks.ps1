# =====================================================================
#  82-Commands-TimedTasks.ps1  -  TASK SCHEDULER: THE DAILY CHECK AND THE TASKS OF ONE'S OWN
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  Two more kinds of task for the window of 81-Commands-Tasks.ps1.  Both
#  run at a time and end, where "Windows events to syslog" runs all the
#  time, and both are one scheduled task on a server, under their own
#  name, with no destinations:
#    Daily check      tasks\Run-DailyCheck.ps1 runs the checks of every
#                     console on the server itself, once a day, and
#                     keeps what they answered in a file beside itself.
#                     The checks are the script blocks the consoles send
#                     over WinRM, with the arguments the settings give
#                     them (Get-DailyCheckCollectors): they are handed to
#                     the script in its config.json, so no copy of the
#                     toolkit is put on a server.  The toolkit fetches
#                     the file over WinRM - with every Check of the
#                     window, and by itself after the toolkit starts,
#                     from the servers that have the task - and lays it
#                     over the table every console paints from: the
#                     newer result of each check wins.
#    A task of one's  "Add task..." takes a name, a schedule and a
#    own              PowerShell script that is written or pasted into
#                     its window, or inserted from a file.  The script
#                     is kept as tasks\custom\<name>.ps1, the rest in
#                     settings\tasks.json.  On a server it is run by
#                     tasks\Start-CustomTask.ps1, which keeps what it
#                     wrote and how it ended.  A script that is not valid
#                     PowerShell, or that restarts or shuts down a
#                     server, is refused - when it is saved and again
#                     before every deployment.
#  What a deployment leaves on a server, as for every task:
#    <staging>\tasks\<task>\   the script, config.json, deployed.txt,
#                              state.json and run.log; for the daily
#                              check results.xml, for a task of one's
#                              own its script and last-run.txt
#    \WinRMToolkitTasks\<task> the scheduled task, as SYSTEM
#  Deploy, Start, Stop and Remove are changes, with the change record
#  and the confirmation of the window; Check and the fetch only read.
# ---------------------------------------------------------------------
#  REVIEW RECORD  -  82-Commands-TimedTasks.ps1
#  New 2026-12-16 (CR46, see CODE-REVIEW.md).  RemoteDailyFetchScript runs
#  ON the servers and only reads.  Nothing here restarts a server, and no
#  account or password is kept: the tasks run as SYSTEM.
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : __________cf____________________   Date : _________16-12-2026_____________
#  Verdict    : [X] Approved   [ ] Approved with comments   [ ] Changes required
#  Checked    : [X] a deployment   [X] a fetch   [ ] a task of one's own   [X] a removal
#  Comments   : custom task not checked - for future development, but the code of Start-CustomTask.ps1 was reviewed and is in the toolkit.
#    -
# =====================================================================

$script:DailyCheckDefaults = [ordered]@{ At = '06:00'; SpreadMinutes = 30; LimitMinutes = 90; FetchAtStart = $true }
$script:CustomTaskDefaults = [ordered]@{ Id = ''; About = ''; Runs = 'Daily'; At = '06:00'; EveryMinutes = 60; LimitMinutes = 60; AddedBy = ''; AddedAt = ''; ChangedBy = ''; ChangedAt = '' }
# What a task of one's own may not be called: the names of the tasks that ship with the toolkit.
$script:CustomTaskReserved = '^(EventsToSyslog|DailyCheck)'
$script:CustomTaskMaxBytes = 256KB

# ---------------------------------------------------------------------
#  THE SETTINGS  (settings\tasks.json, beside those of the syslog task)
# ---------------------------------------------------------------------
function Test-TimedTask {
    # $true for a task that runs at a time and ends: the daily check, or a task of one's own.
    param($Task)
    return ([string]$Task.Kind -in 'DailyCheck', 'Custom')
}

function Get-TaskSettingsNode {
    # What settings\tasks.json holds under one name of its Tasks, or $null.
    param([string]$Key)
    $doc = $null
    try { $doc = Read-TeamFile -Kind 'Tasks' } catch { }
    if ($doc -and $doc.PSObject.Properties['Tasks'] -and $doc.Tasks -and $doc.Tasks.PSObject.Properties[$Key]) { return $doc.Tasks.$Key }
    return $null
}

function Save-TaskSettingsNode {
    # Writes one name of the Tasks of settings\tasks.json; what the file holds under the others stays.
    param([string]$Key, $Value)
    $doc = $null
    try { $doc = Read-TeamFile -Kind 'Tasks' } catch { }
    $all = [ordered]@{}
    if ($doc -and $doc.PSObject.Properties['Tasks'] -and $doc.Tasks) { foreach ($p in $doc.Tasks.PSObject.Properties) { $all[$p.Name] = $p.Value } }
    $all[$Key] = $Value
    Save-TeamFile -Kind 'Tasks' -Document ([ordered]@{ Version = 2; Saved = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); SavedBy = (Get-OperatorIdentity); Tasks = $all })
}

function Get-DailyCheckSettings {
    # When the daily check runs and whether its results are fetched when the toolkit starts: the defaults with what
    # settings\tasks.json holds laid over them.
    $out = [ordered]@{}
    foreach ($k in $script:DailyCheckDefaults.Keys) { $out[$k] = $script:DailyCheckDefaults[$k] }
    $saved = Get-TaskSettingsNode -Key 'DailyCheck'
    if (-not $saved) { return $out }
    foreach ($p in $saved.PSObject.Properties) {
        $name = [string]$p.Name; $value = $p.Value
        if (-not $out.Contains($name) -or $null -eq $value) { continue }
        if ($out[$name] -is [bool]) { $out[$name] = ($value -eq $true) }
        elseif ($out[$name] -is [int]) { $n = 0; if ([int]::TryParse([string]$value, [ref]$n)) { $out[$name] = $n } }
        else { $out[$name] = ([string]$value).Trim() }
    }
    return $out
}

function Get-TaskTimeProblem {
    # '' for a time of day as the windows take it (hours and minutes, 00:00 to 23:59), else what is wrong with it.
    param([string]$At)
    if ([string]$At -notmatch '^([01]\d|2[0-3]):[0-5]\d$') { return 'Time: hours and minutes, 00:00 to 23:59.' }
    return ''
}

function Get-DailyCheckSettingsProblem {
    # '' when the settings of the daily check can be saved, else what is wrong with them - in the words of its window.
    param($Settings)
    $wrong = Get-TaskTimeProblem -At ([string]$Settings.At)
    if ($wrong) { return $wrong }
    if ([int]$Settings.SpreadMinutes -lt 0 -or [int]$Settings.SpreadMinutes -gt 240) { return 'Spread the start over: 0 to 240 minutes.' }
    if ([int]$Settings.LimitMinutes -lt 10 -or [int]$Settings.LimitMinutes -gt 720) { return 'Stop a run after: 10 to 720 minutes.' }
    return ''
}

function Save-DailyCheckSettings {
    # The settings of the daily check into settings\tasks.json, with a line in the log.
    param($Settings)
    Save-TaskSettingsNode -Key 'DailyCheck' -Value ([ordered]@{ At = [string]$Settings.At; SpreadMinutes = [int]$Settings.SpreadMinutes; LimitMinutes = [int]$Settings.LimitMinutes; FetchAtStart = [bool]$Settings.FetchAtStart })
    Write-PatchLog ('Task Scheduler: settings of "Daily check" saved by {0} - every day at {1}, spread over {2} min, a run stopped after {3} min, results fetched when the toolkit starts: {4}' -f (Get-OperatorIdentity), $Settings.At, [int]$Settings.SpreadMinutes, [int]$Settings.LimitMinutes, $(if ($Settings.FetchAtStart) { 'yes' } else { 'no' })) 'INFO'
}

# ---------------------------------------------------------------------
#  THE TASKS OF ONE'S OWN
# ---------------------------------------------------------------------
function Get-CustomTasksFolder {
    # Where the scripts of the tasks of one's own are kept: the folder set in 01-Config.ps1, or - nothing set -
    # tasks\custom under the root folder.
    $set = [string]$script:Config.CustomTasksFolder
    if ($set) { return $set }
    return (Join-Path (Join-Path $script:RootFolder 'tasks') 'custom')
}

function Get-CustomTaskScriptLabel {
    # The script of a task of one's own as the lists name it: its path from the root folder (tasks\custom\<name>.ps1),
    # or the whole path where the scripts are kept elsewhere.
    param([string]$File)
    $root = ([string]$script:RootFolder).TrimEnd('\') + '\'
    if ($File.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) { return $File.Substring($root.Length) }
    return $File
}

function ConvertTo-CustomTask {
    # One task of one's own as the functions here hold it: the defaults with what -Saved holds laid over them.
    param($Saved)
    $out = [ordered]@{}
    foreach ($k in $script:CustomTaskDefaults.Keys) { $out[$k] = $script:CustomTaskDefaults[$k] }
    if (-not $Saved) { return $out }
    $pairs = @()
    if ($Saved -is [System.Collections.IDictionary]) { foreach ($k in @($Saved.Keys)) { $pairs += , @([string]$k, $Saved[$k]) } }
    else { foreach ($p in $Saved.PSObject.Properties) { $pairs += , @([string]$p.Name, $p.Value) } }
    foreach ($pair in $pairs) {
        $name = [string]$pair[0]; $value = $pair[1]
        if (-not $out.Contains($name) -or $null -eq $value) { continue }
        if ($out[$name] -is [int]) { $n = 0; if ([int]::TryParse([string]$value, [ref]$n)) { $out[$name] = $n } }
        else { $out[$name] = ([string]$value).Trim() }
    }
    if ([string]$out.Runs -notin 'Daily', 'Every', 'Start') { $out.Runs = 'Daily' }
    return $out
}

function Get-CustomTasks {
    # The tasks of one's own as settings\tasks.json holds them, in the order of the file.  One without a name that a
    # task may have, or with the name of an earlier one, is left out.
    $node = Get-TaskSettingsNode -Key 'Custom'
    $list = @(); $seen = @{}
    if (-not $node -or -not $node.PSObject.Properties['List']) { return $list }
    foreach ($saved in @($node.List)) {
        if (-not $saved) { continue }
        $one = ConvertTo-CustomTask -Saved $saved
        $key = ([string]$one.Id).ToLowerInvariant()
        if ((Get-CustomTaskNameProblem -Name ([string]$one.Id)) -or $seen.ContainsKey($key)) { continue }
        $seen[$key] = $true
        $list += , $one
    }
    return $list
}

function Get-CustomTaskEntries {
    # The tasks of one's own as the task list of the window holds a task (Get-TaskCatalogue): Id and Name (its name),
    # Kind 'Custom', Script (what runs it on a server), Payload (the path of its own script), About and Record.
    $folder = Get-CustomTasksFolder
    return @(Get-CustomTasks | ForEach-Object {
        [pscustomobject]@{ Id = [string]$_.Id; Kind = 'Custom'; Name = [string]$_.Id; Script = 'Start-CustomTask.ps1'; Payload = (Join-Path $folder ([string]$_.Id + '.ps1')); About = [string]$_.About; Record = $_ } })
}

function Get-CustomTaskNameProblem {
    # '' for a name a task of one's own may have, else what is wrong with it.  The name is the name of the scheduled
    # task and of its folder on a server, and of the script in tasks\custom.
    param([string]$Name)
    if ($Name -notmatch '^[A-Za-z][A-Za-z0-9_-]{2,39}$') { return 'Name: 3 to 40 letters, digits, - or _, beginning with a letter.' }
    if ($Name -match $script:CustomTaskReserved) { return 'Name: not one that begins like a task of the toolkit (EventsToSyslog, DailyCheck).' }
    if ($Name -match '-\d+$') { return 'Name: not one that ends with - and a number.' }
    return ''
}

function Get-CustomTaskProblem {
    # '' when a task of one's own can be saved, else what is wrong with it - in the words of its window: its name
    # (-New: held against the names of -Others too), when it runs, or its script (Get-CustomScriptProblem).
    # -Parsed: the script was read for restarts already (Get-TaskScriptFile), so only its length is looked at.
    param($Task, [string]$Text, [object[]]$Others = @(), [switch]$New, [switch]$Parsed)
    $wrong = Get-CustomTaskNameProblem -Name ([string]$Task.Id)
    if ($wrong) { return $wrong }
    if ($New) { foreach ($o in @($Others)) { if ($o -and [string]$o.Id -eq [string]$Task.Id) { return ('Name: another task is called "{0}".' -f $o.Id) } } }
    if (([string]$Task.About).Length -gt 120) { return 'What it is for: at most 120 characters.' }
    if ([string]$Task.Runs -eq 'Daily') { $wrong = Get-TaskTimeProblem -At ([string]$Task.At); if ($wrong) { return $wrong } }
    if ([string]$Task.Runs -eq 'Every' -and ([int]$Task.EveryMinutes -lt 5 -or [int]$Task.EveryMinutes -gt 1440)) { return 'Every: 5 to 1440 minutes.' }
    if ([int]$Task.LimitMinutes -lt 0 -or [int]$Task.LimitMinutes -gt 1440) { return 'Stop a run after: 0 (no limit) to 1440 minutes.' }
    if ($Parsed) { return (Get-CustomScriptSizeProblem -Text $Text) }
    return (Get-CustomScriptProblem -Text $Text)
}

function Get-CustomScriptSizeProblem {
    # '' for a script of a length a task of one's own may have, else what is wrong: nothing in it, or too long.
    param([string]$Text)
    if (-not ([string]$Text).Trim()) { return 'Script: write or paste one, or insert a file.' }
    if ([System.Text.Encoding]::UTF8.GetByteCount($Text) -gt $script:CustomTaskMaxBytes) { return ('Script: at most {0} KB.' -f [int]($script:CustomTaskMaxBytes / 1KB)) }
    return ''
}

function Get-CustomScriptProblem {
    # '' for a script a task of one's own may run, else the first thing that is wrong with it: nothing in it, too
    # long, not valid PowerShell, or something in it restarts or shuts down a server (Find-TaskRestartCommands).  The
    # script is read with the PowerShell parser and never run here.
    param([string]$Text)
    $wrong = Get-CustomScriptSizeProblem -Text $Text
    if ($wrong) { return $wrong }
    $found = @(Find-TaskRestartCommands -Text $Text)
    if ($found.Count -gt 0) { return ('Script: {0}.' -f $found[0]) }
    return ''
}

function Get-ScriptLineCount {
    # How many lines a script has.  The line ends after its last line do not make one more.
    param([string]$Text)
    $body = ([string]$Text) -replace '[\r\n]+$', ''
    if (-not $body.Trim()) { return 0 }
    return @($body -split "`n").Count
}

function Get-CustomTaskScript {
    # The script of a task of one's own as it is in tasks\custom (Get-TaskScriptFile): Path, Found, Text, Sha256,
    # Version, Signature and Problems.
    param($Task)
    return (Get-TaskScriptFile -File ([string]$Task.Payload))
}

function Get-CustomTaskVersion {
    # What tells one text of a task's script from another: the version the script gives itself ("$...Version = 'n'"),
    # else '#' and the first eight digits of its SHA256.
    param($Payload)
    if ([string]$Payload.Version) { return [string]$Payload.Version }
    if ([string]$Payload.Sha256) { return ('#' + ([string]$Payload.Sha256).Substring(0, 8).ToLowerInvariant()) }
    return ''
}

function Save-CustomTask {
    # A task of one's own, saved: its script as tasks\custom\<name>.ps1 and the rest in settings\tasks.json - over
    # the one of that name, or as a new one at the end of the list - with a line in the log.
    param($Task, [string]$Text)
    $mine = ConvertTo-CustomTask -Saved $Task
    $who = Get-OperatorIdentity; $now = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $list = @(Get-CustomTasks)
    $at = -1
    for ($i = 0; $i -lt $list.Count; $i++) { if ([string]$list[$i].Id -eq [string]$mine.Id) { $at = $i } }
    if ($at -ge 0) { $mine.AddedBy = [string]$list[$at].AddedBy; $mine.AddedAt = [string]$list[$at].AddedAt; $mine.ChangedBy = $who; $mine.ChangedAt = $now; $list[$at] = $mine }
    else { $mine.AddedBy = $who; $mine.AddedAt = $now; $mine.ChangedBy = ''; $mine.ChangedAt = ''; $list += , $mine }
    $folder = Get-CustomTasksFolder
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    $path = Join-Path $folder ([string]$mine.Id + '.ps1')
    # a byte order mark only where the text holds more than ASCII: Windows PowerShell reads such a file rightly with it
    $plain = -not ($Text -match '[^\x00-\x7F]')
    [System.IO.File]::WriteAllText($path, $Text, (New-Object System.Text.UTF8Encoding(-not $plain)))
    Save-TaskSettingsNode -Key 'Custom' -Value ([ordered]@{ List = @($list) })
    Write-PatchLog ('Task Scheduler: task "{0}" {1} by {2} - {3}, script {4} line(s), SHA256 {5}' -f $mine.Id, $(if ($at -ge 0) { 'changed' } else { 'added' }), $who, (Get-TaskSchedule -Task ([pscustomobject]@{ Kind = 'Custom'; Record = $mine })).Text,
            (Get-ScriptLineCount -Text $Text), (Get-TextSha256 -Text $Text)) 'INFO'
}

function Remove-CustomTask {
    # Takes a task of one's own out of settings\tasks.json.  Its script stays in tasks\custom, and nothing on a
    # server changes.  $true when the list held it.
    param([string]$Id)
    $list = @(Get-CustomTasks)
    $rest = @($list | Where-Object { [string]$_.Id -ne $Id })
    if ($rest.Count -eq $list.Count) { return $false }
    Save-TaskSettingsNode -Key 'Custom' -Value ([ordered]@{ List = @($rest) })
    Write-PatchLog ('Task Scheduler: task "{0}" taken out of the list by {1}; its script stays in tasks\custom' -f $Id, (Get-OperatorIdentity)) 'INFO'
    return $true
}

function Get-TaskServersHolding {
    # The servers of the group files on which the last check found a task or its files.
    param([string]$TaskId)
    $found = @()
    foreach ($g in @($script:Groups)) {
        if (-not $g) { continue }
        foreach ($s in @($g.Servers)) {
            if ($found -contains $s) { continue }
            $line = (Get-TaskResultFacts -Result (Get-CollectorResult -Name 'Tasks' -Server $s) -TaskId $TaskId).Line
            if ($line -and ($line.Present -eq '1' -or $line.HasFolder -eq '1')) { $found += $s }
        }
    }
    return $found
}

# ---------------------------------------------------------------------
#  WHEN A TASK RUNS, AND WHAT A DEPLOYMENT PUTS ON A SERVER
# ---------------------------------------------------------------------
function Get-TaskSchedule {
    # When a task runs: Runs ('Always' for the task that runs all the time, 'Daily', 'Every' or 'Start'), At,
    # EveryMinutes, SpreadMinutes, LimitMinutes, Text (for the lists) and Spec - what RemoteTaskDeployScript makes
    # the trigger of: 'daily <HH:mm> <spread> <limit>', 'every <minutes> <limit>', 'start <limit>', or '' for Always.
    param($Task)
    $out = [pscustomobject]@{ Runs = 'Always'; At = ''; EveryMinutes = 0; SpreadMinutes = 0; LimitMinutes = 0; Text = 'all the time'; Spec = '' }
    if ([string]$Task.Kind -eq 'DailyCheck') {
        $s = Get-DailyCheckSettings
        $out.Runs = 'Daily'; $out.At = [string]$s.At; $out.SpreadMinutes = [int]$s.SpreadMinutes; $out.LimitMinutes = [int]$s.LimitMinutes
    } elseif ([string]$Task.Kind -eq 'Custom') {
        $rec = $Task.Record
        $out.Runs = [string]$rec.Runs; $out.At = [string]$rec.At; $out.EveryMinutes = [int]$rec.EveryMinutes; $out.LimitMinutes = [int]$rec.LimitMinutes
    } else { return $out }
    switch ($out.Runs) {
        'Daily' { $out.Text = 'every day at ' + $out.At; $out.Spec = ('daily {0} {1} {2}' -f $out.At, $out.SpreadMinutes, $out.LimitMinutes) }
        'Every' {
            $n = [int]$out.EveryMinutes
            $out.Text = $(if ($n -ge 120 -and $n % 60 -eq 0) { 'every {0} hours' -f ($n / 60) } elseif ($n -eq 60) { 'every hour' } else { 'every {0} minutes' -f $n })
            $out.Spec = ('every {0} {1}' -f $n, $out.LimitMinutes)
        }
        default { $out.Runs = 'Start'; $out.Text = 'at every start of the server'; $out.Spec = ('start {0}' -f $out.LimitMinutes) }
    }
    return $out
}

function Get-DailyCheckCollectors {
    # The checks a daily check runs on a server - those of a self-check (Get-SelfCheckSteps, 14-State.ps1), each as
    # its console sends it over WinRM: Name, Block (the script block), Arguments, TimeoutSec (0 = the usual limit)
    # and Only ('DomainController' for the directory, which is read on a domain controller alone).  The configuration
    # points are left out while the SOE standard names none.
    $c = $script:Config
    $benign = Get-BenignData
    $rules = @((Get-SoeAgentRules).Agents | ForEach-Object { '{0}|{1}|{2}|{3}' -f $_.Name, $_.Services, $_.Exe, $_.Products })
    $probes = @(Get-SoeProbeList)
    $list = @(
        @{ Name = 'Status'; Block = $script:RemoteStatusScript; Arguments = @($c.TreatPendingFileRenameAsReboot, $c.RemoteStaging) }
        @{ Name = 'Inventory'; Block = $script:RemoteInventoryScript; Arguments = @($c.MaxProducts) }
        @{ Name = 'SoftwareState'; Block = $script:RemoteSoftwareStateScript; Arguments = @($c.RemoteStaging) }
        @{ Name = 'Health'; Block = $script:RemoteHealthScript; Arguments = @($c.LogonFailWindowHours, $c.MaxEvents, $c.TaskFailDays, $c.CertExpiryDays, [int[]]@($benign.TaskOkCodes), $c.EventWindowHours, $c.CpuSampleSeconds) }
        @{ Name = 'Agents'; Block = $script:RemoteAgentsScript; Arguments = @(, [string[]]$rules) }
        @{ Name = 'Settings'; Block = $script:RemoteSettingsScript; Arguments = @() }
        @{ Name = 'Probes'; Block = $script:RemoteProbeScript; Arguments = @(, [string[]]$probes); Skip = ($probes.Count -eq 0) }
        @{ Name = 'SecurityPolicy'; Block = $script:RemoteSecurityPolicyScript; Arguments = @() }
        @{ Name = 'Gpo'; Block = $script:RemoteGpoScript; Arguments = @([int]$c.EventWindowHours, [int]$c.MaxRsopSettings) }
        @{ Name = 'Licensing'; Block = $script:RemoteLicensingScript; Arguments = @() }
        @{ Name = 'Roles'; Block = $script:RemoteRolesScript; Arguments = @([int]$c.EventWindowHours, [int]$c.SqlBackupMaxDays) }
        @{ Name = 'Directory'; Block = $script:RemoteDirectoryScript; Arguments = @([int]$c.DirectoryMaxObjects, 40, 150, 240, [int]$c.DomainAccountInactiveDays, [int]$c.ComputerPasswordMaxAgeDays); TimeoutSec = 480; Only = 'DomainController' }
        @{ Name = 'Network'; Block = $script:RemoteNetworkScript; Arguments = @([int]$c.NetworksMaxRules, [int]$c.NetworksMaxPeers) }
    )
    return @($list | Where-Object { -not $_.Skip } | ForEach-Object {
        [pscustomobject]@{ Name = [string]$_.Name; Block = $_.Block; Arguments = @($_.Arguments); TimeoutSec = [int]$_.TimeoutSec; Only = [string]$_.Only } })
}

function Get-DailyCheckConfigJson {
    # The configuration the daily check gets on a server (config.json), as text: the toolkit it comes from, when it
    # runs, and every check as text - its script block, and its arguments as PowerShell serialises them.  The same
    # toolkit and settings always make the same text: its SHA256 says whether a server has them.
    param([object[]]$Collectors, [string]$Schedule = '')
    $list = @()
    foreach ($one in @($Collectors)) {
        $packed = ''
        if (@($one.Arguments).Count -gt 0) { $packed = [System.Management.Automation.PSSerializer]::Serialize(@($one.Arguments), 2) }
        $list += [ordered]@{ Name = [string]$one.Name; Only = [string]$one.Only; TimeoutSec = [int]$one.TimeoutSec; Arguments = $packed; Script = $one.Block.ToString() }
    }
    return (ConvertTo-Json -InputObject ([ordered]@{ Tool = [string]$script:Config.ToolName; ToolVersion = [string]$script:Config.ToolVersion; Schedule = $Schedule; Collectors = @($list) }) -Depth 4)
}

function Get-TimedTaskDeploy {
    # What a deployment of a timed task puts on a server now: ScriptName, ScriptText and Version (the script the
    # scheduled task starts), ConfigJson, ExtraNames and ExtraTexts (for a task of one's own: its script), Schedule
    # (Get-TaskSchedule), What (what it runs, for the question), ScriptSha and ConfigSha - what a verdict compares
    # with - and Problems: why it may not be deployed.  The configuration of a task of one's own names its script by
    # its SHA256, so another text of the script is other settings to a server.
    param($Task)
    $facts = Get-TaskScript -Task $Task
    $schedule = Get-TaskSchedule -Task $Task
    $out = [pscustomobject]@{ Task = $Task; Schedule = $schedule; ScriptName = [string]$Task.Script; ScriptText = [string]$facts.Text; ScriptSha = [string]$facts.Sha256; Version = [string]$facts.Version
        ConfigJson = ''; ConfigSha = ''; ExtraNames = @(); ExtraTexts = @(); Problems = @($facts.Problems); What = '' }
    if ([string]$Task.Kind -eq 'DailyCheck') {
        $list = @(Get-DailyCheckCollectors)
        $out.ConfigJson = Get-DailyCheckConfigJson -Collectors $list -Schedule $schedule.Spec
        $out.What = ('the checks of every console on the server itself ({0})' -f $list.Count)
        # the settings as the file holds them now: a time of day or a limit the window would not take goes to no server
        $wrong = Get-DailyCheckSettingsProblem -Settings (Get-DailyCheckSettings)
        if ($wrong) { $out.Problems = @($out.Problems) + @($wrong) }
    } else {
        $payload = Get-CustomTaskScript -Task $Task
        $file = [string]$Task.Id + '.ps1'
        $out.Problems = @($out.Problems) + @($payload.Problems)
        # the task as the two files hold it now, held to what its window holds it to: when it runs, and the length of
        # its script (a restart in the script is among the problems above)
        if ($payload.Found -and @($payload.Problems).Count -eq 0) {
            $wrong = Get-CustomTaskProblem -Task $Task.Record -Text ([string]$payload.Text) -Parsed
            if ($wrong) { $out.Problems = @($out.Problems) + @($wrong) }
        }
        $out.Version = Get-CustomTaskVersion -Payload $payload
        $out.ConfigJson = ConvertTo-Json -InputObject ([ordered]@{ Task = [string]$Task.Id; ScriptFile = $file; ScriptSha256 = [string]$payload.Sha256; LimitMinutes = [int]$schedule.LimitMinutes; Schedule = [string]$schedule.Spec })
        $out.ExtraNames = @($file); $out.ExtraTexts = @([string]$payload.Text)
        $out.What = ('{0}, {1} line(s)' -f (Get-CustomTaskScriptLabel -File ([string]$Task.Payload)), (Get-ScriptLineCount -Text ([string]$payload.Text)))
    }
    $out.ConfigSha = Get-TextSha256 -Text $out.ConfigJson
    return $out
}

function Get-TimedTaskRowFacts {
    # What the task list of the window says of a timed task: Version, Script, Signature, Runs, Detail and Problems.
    param($Task)
    $facts = Get-TaskScript -Task $Task
    $schedule = Get-TaskSchedule -Task $Task
    if ([string]$Task.Kind -eq 'DailyCheck') {
        $s = Get-DailyCheckSettings
        # at launch only the servers of the saved results are known to have the task: nothing saved, nothing fetched then
        $detail = ('the checks of every console; fetched {0}' -f $(if ($s.FetchAtStart -and $script:Config.KeepResults) { 'at launch and with Check' } else { 'with Check' }))
        return [pscustomobject]@{ Version = [string]$facts.Version; Script = ('tasks\' + [string]$Task.Script); Signature = [string]$facts.Signature; Runs = $schedule.Text; Detail = $detail; Problems = @($facts.Problems) }
    }
    $payload = Get-CustomTaskScript -Task $Task
    $detail = [string]$Task.About
    if (-not $detail) { $detail = ('added by {0}, {1}' -f $Task.Record.AddedBy, ([string]$Task.Record.AddedAt -replace ':\d\d$', '')) }
    return [pscustomobject]@{ Version = (Get-CustomTaskVersion -Payload $payload); Script = (Get-CustomTaskScriptLabel -File ([string]$Task.Payload)); Signature = [string]$payload.Signature; Runs = $schedule.Text; Detail = $detail
        Problems = @($facts.Problems) + @($payload.Problems) }
}

# ---------------------------------------------------------------------
#  WHERE A TIMED TASK STANDS ON A SERVER
# ---------------------------------------------------------------------
function ConvertTo-TaskTime {
    # A time as the scripts on a server write it (yyyy-MM-dd HH:mm:ss), or $null.
    param([string]$Text)
    $when = [datetime]::MinValue
    if ([datetime]::TryParseExact([string]$Text, 'yyyy-MM-dd HH:mm:ss', [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$when)) { return $when }
    return $null
}

function Complete-TimedTaskVerdict {
    # Where a timed task stands on a server whose answer names it, with the task and its files there as they were
    # deployed and the task not disabled (Get-TaskServerVerdict decides what comes before).  -Timed: Task, Schedule
    # and, for the daily check, Taken - the results file of the server this toolkit has taken in.  The first of these
    # that is true decides: the script of a task of one's own is not the one that was deployed; the last run did not
    # end, or ended with an error; no run when one was due; an older script; older settings; checks of the daily
    # check that gave no answer; no run yet.
    param($Verdict, $Result, $Timed, [string]$ScriptSha = '', [string]$ConfigSha = '')
    $v = $Verdict
    $line = $v.Facts.Line; $values = $v.Facts.Values
    $daily = ([string]$Timed.Task.Kind -eq 'DailyCheck')
    $schedule = $Timed.Schedule
    if ([string]$values['Payload'] -in 'changed', 'missing') {
        $v.State = 'Changed on the server'; $v.Kind = 'bad'
        $v.Detail = $(if ([string]$values['Payload'] -eq 'missing') { 'the script of the task is not on the server' } else { 'the script on the server is not the one that was deployed' })
        return $v
    }
    $going = ([string]$line.TaskState -eq 'Running')
    $started = [string]$values['Started']; $ended = [string]$values['Ended']
    if ([string]$values['Phase'] -eq 'running' -and -not $going) {
        $v.State = 'Failing'; $v.Kind = 'bad'
        $v.Detail = ('the run started {0} did not end: it was stopped at its limit, or ended by Windows{1}' -f $started, $(if ($line.LastResult -and $line.LastResult -ne '0') { ' (the task ended with ' + $line.LastResult + ')' } else { '' }))
        return $v
    }
    if ([string]$values['LastError']) {
        $v.State = 'Failing'; $v.Kind = 'bad'
        $v.Detail = ('the last run {0} ({1})' -f $(if ($daily) { 'did not end: ' + [string]$values['LastError'] } else { [string]$values['LastError'] }), [string]$values['LastErrorAt'])
        return $v
    }
    # a run that was due and did not come: by the clock of the server, at the time of the check
    $now = ConvertTo-TaskTime -Text ([string]$Result.Now); $last = ConvertTo-TaskTime -Text $started
    if ($now -and $last -and -not $going) {
        $late = 0
        if ($schedule.Runs -eq 'Daily') { $late = 1500 + [int]$schedule.SpreadMinutes + [int]$schedule.LimitMinutes }
        elseif ($schedule.Runs -eq 'Every') { $late = [math]::Max(3 * [int]$schedule.EveryMinutes, [int]$schedule.EveryMinutes + [int]$schedule.LimitMinutes + 10) }
        $since = ($now - $last).TotalMinutes
        if ($late -gt 0 -and $since -gt $late) {
            $v.State = 'Not running'; $v.Kind = 'bad'
            $v.Detail = ('the task is to run {0} and last ran {1}, {2} before the check' -f $schedule.Text, $started, $(if ($since -ge 2880) { '{0} days' -f [int]($since / 1440) } else { '{0} hours' -f [int]($since / 60) }))
            return $v
        }
    }
    if ($ScriptSha -and $line.ScriptSha -ne $ScriptSha) { $v.State = 'Outdated'; $v.Kind = 'act'; $v.Detail = ('the server has version {0} of the script, not the one in this toolkit: Deploy and start puts it there' -f $line.Version); return $v }
    if ($ConfigSha -and $line.ConfigSha -ne $ConfigSha) {
        $v.State = $(if ($daily) { 'Outdated' } else { 'Settings differ' }); $v.Kind = 'act'
        $v.Detail = $(if ($daily) { 'the server has the checks and settings of an earlier deployment: Deploy and start puts the present ones there' } else { 'the server has the script or the schedule of an earlier deployment: Deploy and start puts the present ones there' })
        return $v
    }
    if (-not $started) { $v.State = 'Not run yet'; $v.Kind = 'act'; $v.Detail = 'the task has not run on this server: Start runs it now'; return $v }
    if ($going -and -not $ended) { $v.State = 'In place'; $v.Kind = 'ok'; $v.Detail = ('a run is going, started {0}; {1}' -f $started, $schedule.Text); return $v }
    if ($daily) {
        $failed = 0; $null = [int]::TryParse([string]$values['Failed'], [ref]$failed)
        if ($failed -gt 0) {
            $v.State = 'Checks failed'; $v.Kind = 'act'
            $v.Detail = ('{0} of {1} check(s) gave no answer in the run of {2}: {3}' -f $failed, $values['Collectors'], $started, $values['FailedNames'])
            return $v
        }
        $fetched = 'its results are not fetched yet: Check'
        if ([string]$values['ResultsAt'] -and [string]$Timed.Taken -eq [string]$values['ResultsAt']) { $fetched = 'its results are in the consoles' }
        $v.State = 'In place'; $v.Kind = 'ok'
        $v.Detail = ('ran {0}: {1} check(s) in {2} s; {3}; {4}' -f $started, $values['Answered'], $values['Seconds'], $fetched, $schedule.Text)
        return $v
    }
    $v.State = 'In place'; $v.Kind = 'ok'
    $v.Detail = ('last run {0}: exit code {1}, {2} s, {3} line(s) written; {4}' -f $started, $values['ExitCode'], $values['Seconds'], $values['OutputLines'], $schedule.Text)
    return $v
}

function Get-TimedTaskVerdicts {
    # Server -> where a timed task stands on it (Get-TaskServerVerdict), for every server of the group files, from
    # the last check of each.  What a deployment would put there now is worked out once for all of them.
    param($Task)
    $pack = Get-TimedTaskDeploy -Task $Task
    $map = @{}
    foreach ($g in @($script:Groups)) {
        if (-not $g) { continue }
        foreach ($s in @($g.Servers)) {
            if ($map.ContainsKey($s)) { continue }
            $taken = ''
            if ([string]$Task.Kind -eq 'DailyCheck') { $had = Get-CollectorResult -Name 'DailyCheck' -Server $s; if ($had) { $taken = [string]$had.Stamp } }
            $map[$s] = Get-TaskServerVerdict -Result (Get-CollectorResult -Name 'Tasks' -Server $s) -TaskId $Task.Id -ScriptSha $pack.ScriptSha -ConfigSha $pack.ConfigSha -Timed @{ Task = $Task; Schedule = $pack.Schedule; Taken = $taken }
        }
    }
    return $map
}

# ---------------------------------------------------------------------
#  THE DAILY CHECK: ITS RESULTS, FETCHED AND TAKEN INTO THE CONSOLES
# ---------------------------------------------------------------------
#  RUNS ON THE SERVER, read-only: results.xml of the daily check as it
#  is there, packed (gzip, base64) for the way back, with the clock of
#  the server - the toolkit works out from it how old each answer is.
# ---------------------------------------------------------------------
$script:RemoteDailyFetchScript = {
    param([string]$Staging, [string]$TaskId)
    $path = $Staging.TrimEnd('\') + '\tasks\' + $TaskId + '\results.xml'
    $packed = ''; $size = 0; $failed = ''
    try {
        if (Test-Path -LiteralPath $path) {
            $raw = [System.IO.File]::ReadAllBytes($path)
            $size = $raw.Length
            $buffer = New-Object System.IO.MemoryStream
            $zip = New-Object System.IO.Compression.GZipStream($buffer, [System.IO.Compression.CompressionMode]::Compress)
            $zip.Write($raw, 0, $raw.Length); $zip.Close()
            $packed = [System.Convert]::ToBase64String($buffer.ToArray())
        } else { $failed = 'no results file on the server yet' }
    } catch { $failed = [string]$_.Exception.Message }
    return [pscustomobject]@{ Computer = $env:COMPUTERNAME; NowUtc = [datetime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ'); Bytes = $size; Packed = $packed; Failed = $failed }
}

function ConvertFrom-DailyCheckPacked {
    # What RemoteDailyFetchScript packed, as the text of the file again.
    param([string]$Packed)
    $source = New-Object System.IO.MemoryStream(, [System.Convert]::FromBase64String($Packed))
    $zip = New-Object System.IO.Compression.GZipStream($source, [System.IO.Compression.CompressionMode]::Decompress)
    $reader = New-Object System.IO.StreamReader($zip, [System.Text.Encoding]::UTF8)
    try { return $reader.ReadToEnd().TrimStart([char]0xFEFF) } finally { $reader.Dispose(); $zip.Dispose(); $source.Dispose() }
}

function ConvertTo-DailyCheckTime {
    # A time the daily check wrote in UTC (2026-12-16T06:00:00Z) as a moment, or $null.
    param([string]$Text)
    $when = [datetime]::MinValue
    $styles = [System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal
    if ([datetime]::TryParseExact([string]$Text, 'yyyy-MM-ddTHH:mm:ssZ', [System.Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$when)) { return $when }
    return $null
}

function Import-DailyCheckResults {
    # One server's results file of the daily check, as it was fetched, laid over the table every console paints from
    # (Merge-StateDocument: the newer result of each check wins).  -Fetched: the server's answer to
    # RemoteDailyFetchScript.  -Text: the text of the file in its place.
    # Each answer gets what a console gives one it receives over WinRM (Reachable, Error, Checked), and its time is
    # the moment the server ran the check, by this computer's clock: this computer's time when the file came, less
    # the age of the answer by the server's own clock - so neither a clock that differs nor another time zone moves
    # it.  As a console does after its own check: a reading of the network is added to the connections the server
    # was seen with before (Merge-NetworkSeen), the status keeps when each update was first read in effect
    # (Update-StatusVerified), and a server that is no domain controller gets the directory answer that says so.
    # A check that gave no answer is taken as a failed attempt.  Nothing of the file is run: it is read as data.
    # Returns Taken and Skipped (the names of the checks), Stamp (when the file was written, as the server says
    # it), RanAt and Error ('' when the file was read).
    param([Parameter(Mandatory = $true)][string]$Server, $Fetched, [string]$Text = '')
    $out = [pscustomobject]@{ Taken = @(); Skipped = @(); Stamp = ''; RanAt = $null; Error = '' }
    $doc = $null
    try {
        if (-not $Text) { $Text = ConvertFrom-DailyCheckPacked -Packed ([string]$Fetched.Packed) }
        $doc = [System.Management.Automation.PSSerializer]::Deserialize($Text)
    } catch { $out.Error = ('the results file could not be read: {0}' -f (Get-ShortError $_)); return $out }
    if (-not $doc -or -not $doc.PSObject.Properties['Format'] -or [string]$doc.Format -ne 'WinRMToolkit-DailyCheck-1' -or -not $doc.PSObject.Properties['Results']) { $out.Error = 'not a results file of the daily check'; return $out }
    if ($Fetched -and [string]$Fetched.Computer -and [string]$doc.Computer -ne [string]$Fetched.Computer) { $out.Error = ('the results file was written on {0}, not on {1}: not taken' -f $doc.Computer, $Fetched.Computer); return $out }
    $out.Stamp = [string]$doc.WrittenUtc
    $cameAt = Get-Date; $serverNow = [datetime]::UtcNow
    if ($Fetched) {
        if ($Fetched.Checked -is [datetime]) { $cameAt = $Fetched.Checked }
        $told = ConvertTo-DailyCheckTime -Text ([string]$Fetched.NowUtc)
        if ($told) { $serverNow = $told }
    }
    $here = {
        param([string]$Utc)
        $at = ConvertTo-DailyCheckTime -Text $Utc
        if (-not $at) { return $cameAt }
        $age = $serverNow - $at
        if ($age.Ticks -lt 0) { $age = [timespan]::Zero }
        return ($cameAt - $age)
    }
    $out.RanAt = & $here ([string]$doc.StartedUtc)
    $results = @{}; $attempts = @{}
    $found = $doc.Results; if ($null -eq $found) { $found = @{} }
    foreach ($name in @($found.Keys)) {
        $entry = $found[$name]
        $answer = $null
        if ($entry -is [System.Collections.IDictionary]) { $answer = $entry['Output'] } elseif ($entry) { $answer = $entry.Output }
        if (-not ($answer -is [psobject]) -or -not $answer.PSObject.Properties['Computer']) { continue }
        $when = & $here $(if ($entry -is [System.Collections.IDictionary]) { [string]$entry['AtUtc'] } else { [string]$entry.AtUtc })
        $answer | Add-Member -NotePropertyName Reachable -NotePropertyValue $true -Force
        $answer | Add-Member -NotePropertyName Error -NotePropertyValue '' -Force
        $answer | Add-Member -NotePropertyName Checked -NotePropertyValue $when -Force
        $results[[string]$name] = $answer
    }
    $failed = $doc.Attempts; if ($null -eq $failed) { $failed = @{} }
    foreach ($name in @($failed.Keys)) {
        $entry = $failed[$name]
        $attempts[[string]$name] = @{ At = (& $here ([string]$entry['AtUtc'])); Error = ('daily check: ' + [string]$entry['Error']) }
    }
    # a server that is no domain controller: the answer the Directory check gives of such a server
    $role = -1; $null = [int]::TryParse([string]$doc.DomainRole, [ref]$role)
    if ($role -ge 0 -and $role -lt 4 -and -not $results.ContainsKey('Directory')) {
        $results['Directory'] = [pscustomobject]@{ Computer = [string]$doc.Computer; Lines = @('AD.Read=NotDomainController'); Count = 1; Reachable = $true; Error = ''; Checked = $out.RanAt }
    }
    # a reading of the network that is newer than the one here takes over what the server was seen with
    if ($results.ContainsKey('Network')) {
        $reading = $results['Network']
        $old = Get-CollectorResult -Name 'Network' -Server $Server
        if (-not ($old -and $old.Reachable -and ($old.Checked -is [datetime]) -and $old.Checked -ge $reading.Checked)) {
            $before = @(); if ($old -and $old.PSObject.Properties['Seen']) { $before = @($old.Seen) }
            $seen = @(Merge-NetworkSeen -Previous $before -Result $reading -Now $reading.Checked -KeepDays ([int]$script:Config.NetworksKeepDays) -OwnAddresses @(Get-ThisComputerIPv4) -OwnPort ([int]$script:Config.WinRMPort))
            $reading | Add-Member -NotePropertyName Seen -NotePropertyValue $seen -Force
        }
    }
    $earlier = @(Get-StatusVerifiedEarlier -Server $Server)
    $m = Merge-StateDocument -Doc ([pscustomobject]@{ Format = 1; Server = $Server; Results = $results; Attempts = $attempts }) -Names @($Server)
    $out.Taken = @($m.Taken); $out.Skipped = @($m.Skipped)
    if ($out.Taken -contains 'Status' -and $results.ContainsKey('Status')) {
        try { Update-StatusVerified -Status $script:ServerStatus[$Server] -Earlier $earlier; if ($script:StatusVerifiedKept) { $script:StatusVerifiedKept.Remove($Server) } }
        catch { Write-PatchLog ("When the updates were first read in effect could not be noted for {0}: {1}" -f $Server, (Get-ShortError $_)) 'WARN' }
    }
    if ($out.Taken.Count -gt 0) {
        Clear-CheckRowCache -Servers @($Server)
        if (Get-Command -Name 'Clear-SecurityRowCache' -ErrorAction SilentlyContinue) { Clear-SecurityRowCache }
        $script:SoftwareRowCache = $null
    }
    return $out
}

function Get-DailyCheckDue {
    # Of the servers named, those whose last check says the daily check wrote a results file this toolkit has not
    # taken in.
    param([string[]]$Servers)
    $due = @()
    foreach ($s in @($Servers)) {
        $r = Get-CollectorResult -Name 'Tasks' -Server $s
        if (-not (Test-ResultCurrent $r)) { continue }
        $stamp = [string](Get-TaskResultFacts -Result $r -TaskId 'DailyCheck').Values['ResultsAt']
        if (-not $stamp) { continue }
        $had = Get-CollectorResult -Name 'DailyCheck' -Server $s
        if ($had -and [string]$had.Stamp -eq $stamp) { continue }
        $due += $s
    }
    return $due
}

function Receive-DailyCheckResults {
    # Fetches the results file of the daily check from the servers named that have a new one (Get-DailyCheckDue) and
    # takes each into the consoles (Import-DailyCheckResults).  Read-only on the servers.  The file itself is not
    # kept: what is kept for a server (collector 'DailyCheck') is which file was taken, when it ran and which checks
    # came in.  Returns the servers a file was taken from.
    param([string[]]$Servers)
    $due = @(Get-DailyCheckDue -Servers @(Get-UniqueNames $Servers))
    if ($due.Count -eq 0) { return @() }
    $summary = { param($r) if ($r.Failed) { [string]$r.Failed } else { 'results file of {0} KB' -f [int]($r.Bytes / 1KB) } }
    $null = Invoke-Collector -Name 'DailyFetch' -ScriptBlock $script:RemoteDailyFetchScript -ComputerName $due -ArgumentList @($script:Config.RemoteStaging, 'DailyCheck') -TimeoutSec 180 -Summary $summary
    if (-not $script:Results.ContainsKey('DailyCheck')) { $script:Results['DailyCheck'] = @{} }
    $took = @()
    foreach ($s in $due) {
        $fetched = Get-CollectorResult -Name 'DailyFetch' -Server $s
        if ($script:Results.ContainsKey('DailyFetch')) { $script:Results['DailyFetch'].Remove($s) }   # the file itself is not kept in the table
        if (-not $fetched -or -not $fetched.Reachable) { continue }
        if ([string]$fetched.Failed -or -not [string]$fetched.Packed) { Write-PatchLog ('Daily check: nothing fetched from {0} - {1}' -f $s, $(if ($fetched.Failed) { [string]$fetched.Failed } else { 'the file is empty' })) 'WARN'; continue }
        $got = Import-DailyCheckResults -Server $s -Fetched $fetched
        if ($got.Error) { Write-PatchLog ('Daily check: the results of {0} were not taken - {1}' -f $s, $got.Error) 'ERROR'; continue }
        $script:Results['DailyCheck'][$s] = [pscustomobject]@{ Computer = [string]$fetched.Computer; Reachable = $true; Error = ''; Checked = (Get-Date); Stamp = [string]$got.Stamp; RanAt = $got.RanAt
            Taken = @($got.Taken); Skipped = @($got.Skipped); Bytes = [int]$fetched.Bytes }
        $took += $s
        Write-PatchLog ('Daily check of {0}, run {1}: {2} result(s) taken into the consoles{3}{4}' -f $s, (Format-LastChecked $got.RanAt), @($got.Taken).Count, $(if (@($got.Taken).Count -gt 0) { ' (' + (@($got.Taken) -join ', ') + ')' } else { '' }),
                $(if (@($got.Skipped).Count -gt 0) { '; ' + (@($got.Skipped) -join ', ') + ' left as here - as new or newer' } else { '' })) 'OK'
    }
    if ($took.Count -gt 0) {
        Set-StateDirty -Server $took
        if (-not $script:Gui['StateTimer']) { $null = Save-DirtyStates -All }
    }
    return $took
}

function Get-DailyCheckServers {
    # The servers of the group files that have the daily check by their last check, whatever state it is in - those
    # its results are fetched from when the toolkit starts.  A server marked "winrm: no" is never among them.
    return @(Get-TaskServersHolding -TaskId 'DailyCheck' | Where-Object { -not (Test-RemoteDisabled -Name $_) })
}

function Invoke-DailyCheckCollect {
    # What the toolkit does by itself once its window is up: the servers that have the daily check are asked how
    # their tasks stand (Invoke-TaskCheck), which brings the results of the daily check with it.  Nobody pressed a
    # button for it, so no credential prompt opens: a server that refuses the login is named in the log.  Nothing
    # where no server has the task, where the setting is off, or on a spoke.  Returns the servers asked.
    if ($script:SpokeMode -or -not (Get-DailyCheckSettings).FetchAtStart) { return @() }
    $servers = @(Get-DailyCheckServers)
    if ($servers.Count -eq 0) { return @() }
    Write-PatchLog ('Daily check: {0} server(s) have the task - asking them and fetching their results' -f $servers.Count) 'INFO'
    $was = $script:NoCredentialPrompt
    $script:NoCredentialPrompt = $true
    $since = Get-Date
    try { $null = Invoke-TaskCheck -Servers $servers } finally { $script:NoCredentialPrompt = $was }
    # what this asking brought: a file taken in since it began, nothing new (the file here is the server's latest, or
    # its first run has not ended), or no answer
    $fresh = @($servers | Where-Object { $r = Get-CollectorResult -Name 'DailyCheck' -Server $_; $r -and ($r.Checked -is [datetime]) -and $r.Checked -ge $since })
    $silent = @($servers | Where-Object { -not (Test-ResultCurrent (Get-CollectorResult -Name 'Tasks' -Server $_)) })
    $same = @($servers | Where-Object { $fresh -notcontains $_ -and $silent -notcontains $_ })
    Write-PatchLog ('Daily check: new results taken from {0} of {1} server(s){2}{3}' -f $fresh.Count, $servers.Count,
        $(if ($same.Count -gt 0) { '; {0} had nothing new' -f $same.Count } else { '' }), $(if ($silent.Count -gt 0) { '; {0} did not answer' -f $silent.Count } else { '' })) 'INFO'
    return $servers
}

function Start-DailyCheckAutoFetch {
    # Called once the window is up and the saved results are read: a moment later the results of the daily check are
    # fetched (Invoke-DailyCheckCollect), as an action of the window - its buttons wait, and "Stop waiting" ends it.
    # While another action runs or a loading box is up, it waits and tries again, twenty times at most.  The timer is
    # $script:Gui['DailyFetchTimer'] until it has done its work; the window stops it when it closes.  A window that
    # closes by itself after some seconds (-AutoCloseSeconds) asks no server: a close is refused while an action runs.
    if ($script:SpokeMode -or -not $script:Gui -or -not $script:Gui['Form'] -or $script:Gui['AutoCloseTimer']) { return }
    if (-not (Get-DailyCheckSettings).FetchAtStart -or @(Get-DailyCheckServers).Count -eq 0) { return }
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 1500; $timer.Tag = 0
    $script:Gui['DailyFetchTimer'] = $timer
    $timer.Add_Tick({
        $this.Stop()
        $held = [bool]($script:Gui['Busy'] -or $script:Gui['Loading'])
        if ($held) { $this.Tag = [int]$this.Tag + 1 }
        if ($held -and [int]$this.Tag -lt 20) { $this.Interval = 5000; $this.Start(); return }
        $script:Gui.Remove('DailyFetchTimer')
        $this.Dispose()
        if (-not $held) { Invoke-GuiAction -Name 'Daily check results' -Action { $null = Invoke-DailyCheckCollect } }
    })
    $timer.Start()
}

# ---------------------------------------------------------------------
#  THE ACTIONS
# ---------------------------------------------------------------------
function Invoke-TimedTaskDeploy {
    # Deploy and start for a timed task - the checks before, the questions, the change record, the deployment, then
    # a fresh check.  In this order: the task may be deployed (Get-TimedTaskDeploy: its scripts are there, valid, hold
    # no restart and were not changed after they were signed); a fresh status of the servers (who answers, Trellix
    # Solidcore); servers where Solidcore is enforcing need their own Yes; the change record; the confirmation
    # naming the servers; the pre-action confirmations where the Settings tab asks for them.  The task runs once at
    # the deployment and from then on by its schedule.  Returns a sentence for the window, '' when nothing was said.
    param($Task, [string[]]$Servers)
    $pack = Get-TimedTaskDeploy -Task $Task
    if (@($pack.Problems).Count -gt 0) {
        Write-PatchLog ('Scheduled task not deployed - {0}: {1}' -f $Task.Name, (@($pack.Problems) -join '; ')) 'ERROR'
        $null = Show-PatcherMessage -Title 'Not deployed' -Icon 'Error' -Text ("""{0}"" is not deployed:`n`n{1}" -f $Task.Name, (@($pack.Problems) -join "`n"))
        return ''
    }
    $targets = @(Remove-RemoteDisabledServers -Names @(Get-UniqueNames $Servers) -Action 'Scheduled task')
    if ($targets.Count -eq 0) { $null = Show-PatcherMessage -Icon 'Warning' -Text "Every ticked server is marked 'winrm: no' in its group file: nothing is sent to such a server."; return '' }
    $who = Get-OperatorIdentity
    Write-PatchLog ('=== SCHEDULED TASK: deploy "{0}" ({1}) requested by {2} on {3} - checking status first ===' -f $Task.Name, $pack.Version, $who, ($targets -join ', ')) 'INFO'
    Get-ServerStatus -ComputerName $targets | Out-Null
    $who = Get-OperatorIdentity   # again: the status check may have asked for other credentials
    $targets = @(Remove-DuplicateServers $targets)
    $todo = @()
    foreach ($c in $targets) {
        $st = Get-ActionResult -Name 'Status' -Server $c
        if (-not $st -or -not $st.Reachable) { Write-PatchLog "Scheduled task: $c is unreachable - left out" 'WARN'; continue }
        $todo += $c
    }
    if ($todo.Count -eq 0) { $null = Show-PatcherMessage -Icon 'Warning' -Text 'None of the ticked servers answered the status check: nothing was deployed.'; return '' }
    # Trellix Solidcore: the toolkit reads the mode and never changes it - such servers are named and need their own Yes
    $enforcing = @()
    if (Test-TrellixInUse) { $enforcing = @($todo | Where-Object { (Get-SolidcoreInfo -Status $script:ServerStatus[$_]).State -in 'enforcing', 'unknown' }) }
    if ($enforcing.Count -gt 0) {
        $list = Get-ServerListText -Lines @($enforcing | ForEach-Object { '{0}   ({1})' -f $_, (Get-SolidcoreText -Status $script:ServerStatus[$_]) })
        $a = Show-PatcherMessage -Title 'Trellix Solidcore is not in Update Mode' -Buttons 'YesNo' -Icon 'Warning' -Default 'Button2' -Text ("Trellix Solidcore on these servers is ENFORCING (or could not be read). The task's script is a file Solidcore does not know: it may refuse the script when the task starts, and the task does nothing then.`n`n{0}`n`nThe toolkit does not change the Solidcore mode. Deploy to these servers all the same? (No leaves them out; the check after the deployment shows whether the task ran.)" -f $list)
        if ($a -ne 'Yes') { $todo = @($todo | Where-Object { $enforcing -notcontains $_ }); Write-PatchLog ("$who answered $a - not deployed while Solidcore is enforcing: " + ($enforcing -join ', ')) 'WARN' }
        else { Write-PatchLog ("$who chose to deploy while Solidcore is enforcing (the script may be refused there): " + ($enforcing -join ', ')) 'WARN' }
        if ($todo.Count -eq 0) { return 'Nothing deployed.' }
    }
    $item = ('deploy "{0}" {1}; {2}' -f $Task.Name, $pack.Version, $pack.Schedule.Text)
    $change = Request-ChangeRecord -Action $script:TaskChangeAction -Servers $todo -Items $item
    if (-not $change) { return '' }
    $after = 'What it finds stays on the server until this toolkit fetches it.'
    if ([string]$Task.Kind -eq 'Custom') { $after = 'What it writes is kept in a log in its folder on the server.' }
    $q = ("Deploy the task ""{0}"" (version {1}) on the {2} server(s) below?`n`nIt runs there as SYSTEM, once now and then {3}: {4}. {5}`n`nServers:`n{6}" -f $Task.Name, $pack.Version, $todo.Count, $pack.Schedule.Text, $pack.What, $after, (Get-ServerListText -Lines $todo))
    $answer = Show-PatcherMessage -Title 'Deploy a scheduled task' -Buttons 'YesNo' -Icon 'Warning' -Default 'Button2' -Text $q
    if ($answer -ne 'Yes') {
        Write-PatchLog ('Scheduled task not deployed - {0} answered {1}' -f $who, $answer) 'WARN'
        Write-ChangeLog -Record $change -Server $todo -Action $script:TaskChangeAction -Item $item -Result 'cancelled at the confirmation'
        return 'Nothing deployed.'
    }
    if ($script:Config.CommandAskSafety -and -not (Confirm-SafetyChecks -Servers $todo -Activity 'The scheduled task')) {
        Write-ChangeLog -Record $change -Server $todo -Action $script:TaskChangeAction -Item $item -Result 'aborted at the safety checks'
        return 'Nothing deployed.'
    }
    Write-ChangeLog -Record $change -Server $todo -Action $script:TaskChangeAction -Item $item -Result 'approved - starting'
    $steps = @([pscustomobject]@{ InstanceId = [string]$Task.Id; Mode = 'deploy'; Servers = @($todo); Destination = $null; Label = ''; Pack = $pack })
    $rows = @(Invoke-TaskChange -Task $Task -Steps $steps -Servers $todo -Change $change -Item $item)
    $null = Invoke-TaskCheck -Servers $todo
    $good = @($rows | Where-Object { $_.Success }).Count
    $said = ('Deploy and start: done on {0} of {1} server(s)' -f $good, $rows.Count)
    if ($good -lt $rows.Count) { $said += (' - not on {0}: the list below and the log say why' -f ($rows.Count - $good)) }
    return $said
}

# ---------------------------------------------------------------------
#  PAGES: the report, a server's page
# ---------------------------------------------------------------------
function Get-TimedTaskServerRows {
    # Every server of the group files with where a timed task stands on it, for the report: Server, Group, State,
    # Detail, Version, 'Last run', 'Took (s)', Deployed, By, Checked, and Kind and Light as the other reports have
    # them.
    param($Task, [hashtable]$Verdicts)
    $rows = @()
    foreach ($s in @($Verdicts.Keys | Sort-Object)) {
        $v = $Verdicts[$s]
        $g = Get-ServerGroup -Name $s
        $r = Get-CollectorResult -Name 'Tasks' -Server $s
        $line = $null; $values = @{}
        if ($v.Facts) { $line = $v.Facts.Line; $values = $v.Facts.Values }
        $rows += [pscustomobject]@{ Server = [string]$s; Group = $(if ($g) { [string]$g.Name } else { '' }); State = [string]$v.State; Detail = [string]$v.Detail
            Version = $(if ($line) { [string]$line.Version } else { '' }); 'Last run' = [string]$values['Started']; 'Took (s)' = [string]$values['Seconds']
            Deployed = $(if ($line) { [string]$line.DeployedAt } else { '' }); By = $(if ($line) { [string]$line.DeployedBy } else { '' })
            Checked = $(if ($r -and $r.Checked) { ([datetime]$r.Checked).ToString('yyyy-MM-dd HH:mm') } else { '' })
            Kind = [string]$v.Kind; Light = $(switch ([string]$v.Kind) { 'ok' { 'Green' } 'act' { 'Amber' } 'bad' { 'Red' } default { '' } }) }
    }
    return $rows
}

function Export-TimedTaskReport {
    # Report of a timed task: the task and when it runs, the group files, every server - and for the daily check
    # the checks it runs.  HTML + CSV.
    param($Task)
    $facts = Get-TimedTaskRowFacts -Task $Task
    $verdicts = Get-TimedTaskVerdicts -Task $Task
    $summary = @([pscustomobject]@{ Task = [string]$Task.Name; Version = [string]$facts.Version; Script = [string]$facts.Script; Signature = [string]$facts.Signature; Runs = [string]$facts.Runs; What = [string]$facts.Detail })
    $sections = @()
    $sections += @{ Name = 'Group files'; Rows = @(Get-TaskGroupRows -Verdicts $verdicts); Columns = @('Group', 'Servers', 'In place', 'To act on', 'Failing', 'Not deployed', 'No answer', 'Not checked') }
    $sections += @{ Name = 'Servers'; Rows = @(Get-TimedTaskServerRows -Task $Task -Verdicts $verdicts); Columns = @('Server', 'Group', 'State', 'Detail', 'Version', 'Last run', 'Took (s)', 'Deployed', 'By', 'Checked') }
    $notes = @('Where each server stands is what its last check said (the Checked column): press Check for a fresh answer.')
    if ([string]$Task.Kind -eq 'DailyCheck') {
        $sections += @{ Name = 'Checks it runs'; Rows = @(Get-DailyCheckCollectors | ForEach-Object { [pscustomobject]@{ Check = $_.Name; 'Runs on' = $(if ($_.Only -eq 'DomainController') { 'a domain controller' } else { 'every server' }) } }); Columns = @('Check', 'Runs on') }
        $notes += 'The checks are those the consoles run over WinRM. Their results stay on a server until this toolkit fetches them: with Check in the Task Scheduler window, and when the toolkit starts where that is switched on.'
    } else { $notes += 'What a run wrote is on the server, in last-run.txt and run.log in the folder of the task; the page of a server shows the end of it.' }
    return (Export-ConsoleReport -Console 'Commands' -Prefix 'Tasks' -Title ('Scheduled task: ' + [string]$Task.Name) -Summary $summary -Sections $sections -Notes $notes)
}

function Get-TimedTaskDetailSections {
    # A server's page: the timed tasks its last check found there, each with where it stands, how its last run went
    # and the end of what it wrote; for the daily check which results this toolkit took in; and the last change
    # made to each from this toolkit.  Nothing for a task that is not on the server.  Last, what else the check found
    # in the toolkit's folder of tasks on the server.
    param([string]$Server)
    $sections = @()
    $r = Get-CollectorResult -Name 'Tasks' -Server $Server
    $what = @('What', 'Value')
    foreach ($entry in @(Get-TaskCatalogue | Where-Object { Test-TimedTask -Task $_ })) {
        if ($r -and $r.Reachable) {
            $pack = Get-TimedTaskDeploy -Task $entry
            $taken = Get-CollectorResult -Name 'DailyCheck' -Server $Server
            $v = Get-TaskServerVerdict -Result $r -TaskId $entry.Id -ScriptSha $pack.ScriptSha -ConfigSha $pack.ConfigSha -Timed @{ Task = $entry; Schedule = $pack.Schedule; Taken = $(if ($taken) { [string]$taken.Stamp } else { '' }) }
            $line = $null; $values = @{}
            if ($v.Facts) { $line = $v.Facts.Line; $values = $v.Facts.Values }
            if ($line -and ($line.Present -eq '1' -or $line.HasFolder -eq '1')) {
                $rows = @(@('State', [string]$v.State), @('Detail', [string]$v.Detail))
                if (Get-ResultFailure $r) { $rows += , @('What follows', 'what the server said when it last answered') }
                $result = ''
                if ([string]$entry.Kind -eq 'DailyCheck') { if ([string]$values['Collectors']) { $result = ('{0} of {1} check(s) answered{2}' -f $values['Answered'], $values['Collectors'], $(if ($values['FailedNames']) { '; no answer from ' + $values['FailedNames'] } else { '' })) } }
                elseif ([string]$values['ExitCode']) { $result = ('exit code {0}, {1} line(s) written' -f $values['ExitCode'], $values['OutputLines']) }
                $rows += @(@('Task', ('{0}{1} - {2}{3}' -f $script:TaskSchedulerFolder, $entry.Id, $(if ($line.TaskState) { $line.TaskState } else { 'not registered' }), $(if ($line.RunAs) { ', runs as ' + $line.RunAs } else { '' }))),
                    @('Runs', (Get-TaskScheduleText -Spec ([string]$values['Config.Schedule']))), @('Last run started', [string]$values['Started']), @('Last run ended', [string]$values['Ended']), @('Took (s)', [string]$values['Seconds']),
                    @('Result of the last run', $result), @('Runs so far', [string]$values['Runs']), @('Version of the script', [string]$line.Version), @('Deployed', ('{0} by {1}' -f $line.DeployedAt, $line.DeployedBy)),
                    @('Last error', ('{0} {1}' -f $values['LastErrorAt'], $values['LastError']).Trim()))
                if ([string]$entry.Kind -eq 'DailyCheck' -and $taken) {
                    $rows += , @('Results in the consoles', ('the run of {0}, fetched {1}: {2}{3}' -f (Format-LastChecked $taken.RanAt), (Format-LastChecked $taken.Checked), $(if (@($taken.Taken).Count -gt 0) { (@($taken.Taken) -join ', ') } else { 'nothing newer than what was here' }),
                            $(if (@($taken.Skipped).Count -gt 0) { '; left as here, as new or newer: ' + (@($taken.Skipped) -join ', ') } else { '' })))
                }
                $sections += @{ Heading = ('Scheduled task: {0} (checked {1})' -f $entry.Name, ([datetime]$r.Checked).ToString('yyyy-MM-dd HH:mm:ss')); Rows = @($rows | Where-Object { [string]$_[1] } | ForEach-Object { [pscustomobject]@{ What = $_[0]; Value = $_[1] } }); Columns = $what }
                if (@($v.Facts.Notes).Count -gt 0) { $sections += @{ Heading = ('The end of the task''s own log ({0})' -f $entry.Name); Lines = @($v.Facts.Notes) } }
            }
        }
        $last = Get-CollectorResult -Name ('TaskChange-' + [string]$entry.Id) -Server $Server
        if ($last -and [string]$last.TaskId -eq [string]$entry.Id) {
            $sections += @{ Heading = ('Last change to the task from this toolkit ({0})' -f $entry.Name); Lines = @(('{0}  {1}: {2}' -f ([datetime]$last.Checked).ToString('yyyy-MM-dd HH:mm:ss'), [string]$last.Kind, (Get-TaskChangeText -Result $last))) }
        }
    }
    # what else the check found in the toolkit's folder of tasks: a task that was taken out of the list
    if ($r -and $r.Reachable -and $r.PSObject.Properties['Others'] -and @($r.Others | Where-Object { $_ }).Count -gt 0) {
        $sections += @{ Heading = 'Tasks on this server that are not in the list'; Lines = @(@($r.Others | Where-Object { $_ }) | ForEach-Object { '{0} - Add task... with this name brings it back into the list' -f $_ }) }
    }
    return $sections
}

function Get-TaskScheduleText {
    # The schedule a server was given, in words: what Get-TaskSchedule writes as Spec, read back.
    param([string]$Spec)
    $f = @(([string]$Spec).Trim() -split '\s+')
    switch ($f[0]) {
        'daily' { return ('every day at {0}{1}' -f $f[1], $(if ($f.Count -gt 2 -and [int]$f[2] -gt 0) { ', the start spread over {0} minutes' -f $f[2] } else { '' })) }
        'every' { return ('every {0} minutes' -f $f[1]) }
        'start' { return 'at every start of the server' }
    }
    return ''
}

# ---------------------------------------------------------------------
#  THE WINDOWS: the settings of the daily check, a task of one's own
# ---------------------------------------------------------------------
function New-DailyCheckSettingsForm {
    # The settings of the daily check: when it runs on a server, and whether its results are fetched when the
    # toolkit starts.  Returns its state: Form, At, Spread, Limit, Fetch, Says, OK.
    $conf = Get-DailyCheckSettings
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Settings: Daily check'
    $dlg.ClientSize = New-Object System.Drawing.Size(470, 290); $dlg.StartPosition = 'CenterParent'; $dlg.MinimizeBox = $false; $dlg.MaximizeBox = $false
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'OK'; Result = 'OK'; Width = 90; Colour = 'LightGreen'; Tip = 'Saves the settings for the whole team' }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $says = New-Object System.Windows.Forms.Label
    $says.AutoSize = $false; $says.AutoEllipsis = $true; $says.ForeColor = 'Firebrick'
    $says.Location = New-Object System.Drawing.Point(12, 13); $says.Size = New-Object System.Drawing.Size(250, 20)
    $bar.Panel.Controls.Add($says)
    $label = {
        param($Into, [string]$Caption, [int]$AtX, [int]$AtY)
        $l = New-Object System.Windows.Forms.Label
        $l.Text = $Caption; $l.AutoSize = $true; $l.Location = New-Object System.Drawing.Point($AtX, ($AtY + 3))
        $Into.Controls.Add($l)
    }
    $when = New-Object System.Windows.Forms.GroupBox
    $when.Text = 'WHEN IT RUNS'; $when.Location = New-Object System.Drawing.Point(14, 12); $when.Size = New-Object System.Drawing.Size(442, 128)
    & $label $when 'Every day at' 14 28
    $at = New-Object System.Windows.Forms.TextBox
    $at.Location = New-Object System.Drawing.Point(250, 28); $at.Width = 60; $at.MaxLength = 5; $at.Text = [string]$conf.At
    $script:Gui['Tips'].SetToolTip($at, 'Hours and minutes, by the clock of each server')
    & $label $when 'Spread the start over (minutes)' 14 60
    $spread = New-Object System.Windows.Forms.NumericUpDown
    $spread.Location = New-Object System.Drawing.Point(250, 60); $spread.Width = 80; $spread.Minimum = 0; $spread.Maximum = 240; $spread.Value = [math]::Min(240, [math]::Max(0, [int]$conf.SpreadMinutes))
    $script:Gui['Tips'].SetToolTip($spread, 'Each server starts at a moment of its own within this time')
    & $label $when 'Stop a run after (minutes)' 14 92
    $limit = New-Object System.Windows.Forms.NumericUpDown
    $limit.Location = New-Object System.Drawing.Point(250, 92); $limit.Width = 80; $limit.Minimum = 10; $limit.Maximum = 720; $limit.Value = [math]::Min(720, [math]::Max(10, [int]$conf.LimitMinutes))
    $when.Controls.AddRange(@($at, $spread, $limit))
    $back = New-Object System.Windows.Forms.GroupBox
    $back.Text = 'RESULTS'; $back.Location = New-Object System.Drawing.Point(14, 150); $back.Size = New-Object System.Drawing.Size(442, 70)
    $fetch = New-GuiSwitch -Text 'Fetch the results when the toolkit starts' -Tip 'Off: only Check in the Task Scheduler window fetches them'
    $fetch.Location = New-Object System.Drawing.Point(14, 28); $fetch.Checked = [bool]$conf.FetchAtStart
    $back.Controls.Add($fetch)
    $dlg.Controls.AddRange(@($when, $back))
    $dlg.AcceptButton = $bar.Buttons[0]; $dlg.CancelButton = $bar.Buttons[1]
    $state = @{ Form = $dlg; At = $at; Spread = $spread; Limit = $limit; Fetch = $fetch; Says = $says; OK = $bar.Buttons[0] }
    $dlg.Tag = $state
    # OK with something wrong: the window stays and says what
    $dlg.Add_FormClosing({
        $st = $this.Tag
        if (-not $st -or $this.DialogResult -ne [System.Windows.Forms.DialogResult]::OK) { return }
        $wrong = Get-DailyCheckSettingsProblem -Settings (Read-DailyCheckSettingsForm -State $st)
        if ($wrong) { $st.Says.Text = $wrong; $_.Cancel = $true }
    })
    return $state
}

function Read-DailyCheckSettingsForm {
    # The settings of the daily check as its window holds them.
    param($State)
    return [ordered]@{ At = ([string]$State.At.Text).Trim(); SpreadMinutes = [int]$State.Spread.Value; LimitMinutes = [int]$State.Limit.Value; FetchAtStart = [bool]$State.Fetch.Checked }
}

function Show-DailyCheckSettingsDialog {
    # Settings... with the daily check selected: its window, and the settings saved when it is closed with OK.
    # $true when they were saved.
    param($Owner = $null)
    $st = New-DailyCheckSettingsForm
    try {
        $answer = $(if ($Owner) { $st.Form.ShowDialog($Owner) } else { $st.Form.ShowDialog() })
        if ($answer -ne 'OK') { return $false }
        Save-DailyCheckSettings -Settings (Read-DailyCheckSettingsForm -State $st)
        return $true
    } finally { $st.Form.Dispose() }
}

function New-CustomTaskForm {
    # The window of a task of one's own (Add task..., and Settings... with such a task selected): its name, what it
    # is for, when it runs, and its script - written or pasted into the box, or inserted from a file.  -Task: the
    # task to change; without it a new one.  The name of a task that exists cannot be changed: it is its name on the
    # servers.  Returns its state: Form, Task, IsNew, Others, Name, About, Runs, At, Every, Limit, Script, Count,
    # Says, OK, Insert, CheckButton.
    param($Task = $null)
    $isNew = (-not $Task)
    $rec = $(if ($isNew) { ConvertTo-CustomTask -Saved $null } else { ConvertTo-CustomTask -Saved $Task.Record })
    $text = ''
    if (-not $isNew) { $text = [string](Get-CustomTaskScript -Task $Task).Text }
    $dlg = New-ToolkitDialogForm
    $dlg.Text = $(if ($isNew) { 'Add task' } else { 'Task: ' + [string]$rec.Id })
    $dlg.Size = New-Object System.Drawing.Size(980, 700); $dlg.StartPosition = 'CenterParent'; $dlg.MinimizeBox = $false
    $dlg.MinimumSize = New-Object System.Drawing.Size(900, 480)
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(
        @{ Text = 'Insert file...'; Width = 110; Tip = 'Puts the text of a script file where the cursor is' },
        @{ Text = 'Check script'; Width = 110; Tip = 'Reads the script with the PowerShell parser; never runs it' },
        @{ Text = 'OK'; Result = 'OK'; Width = 90; Colour = 'LightGreen'; Tip = 'Saves the task and its script for the whole team' },
        @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $says = New-Object System.Windows.Forms.Label
    $says.AutoSize = $false; $says.AutoEllipsis = $true; $says.ForeColor = 'Firebrick'
    $says.Location = New-Object System.Drawing.Point(12, 13); $says.Size = New-Object System.Drawing.Size([Math]::Max(60, $bar.Buttons[0].Left - 24), 20); $says.Anchor = 'Top, Left, Right'
    $bar.Panel.Controls.Add($says)
    $top = New-Object System.Windows.Forms.Panel
    $top.Size = New-Object System.Drawing.Size($dlg.ClientSize.Width, 84); $top.Dock = 'Top'   # its width first: the box that grows with the window is placed against it
    $label = {
        param($Into, [string]$Caption, [int]$AtX, [int]$AtY)
        $l = New-Object System.Windows.Forms.Label
        $l.Text = $Caption; $l.AutoSize = $true; $l.Location = New-Object System.Drawing.Point($AtX, ($AtY + 3))
        $Into.Controls.Add($l)
    }
    & $label $top 'Name' 14 14
    $name = New-Object System.Windows.Forms.TextBox
    $name.Location = New-Object System.Drawing.Point(70, 14); $name.Width = 230; $name.MaxLength = 40; $name.Text = [string]$rec.Id; $name.ReadOnly = (-not $isNew)
    $script:Gui['Tips'].SetToolTip($name, 'The name of the task and of its folder on a server')
    & $label $top 'What it is for' 322 14
    $about = New-Object System.Windows.Forms.TextBox
    $about.Location = New-Object System.Drawing.Point(410, 14); $about.Width = $top.Width - 424; $about.MaxLength = 120; $about.Text = [string]$rec.About; $about.Anchor = 'Top, Left, Right'
    & $label $top 'Runs' 14 48
    $runs = New-Object System.Windows.Forms.ComboBox
    $runs.DropDownStyle = 'DropDownList'; $runs.Location = New-Object System.Drawing.Point(70, 48); $runs.Width = 230
    [void]$runs.Items.AddRange([object[]]@('every day at', 'every (minutes)', 'at every start of the server'))
    $runs.SelectedIndex = $(switch ([string]$rec.Runs) { 'Every' { 1 } 'Start' { 2 } default { 0 } })
    $at = New-Object System.Windows.Forms.TextBox
    $at.Location = New-Object System.Drawing.Point(310, 48); $at.Width = 60; $at.MaxLength = 5; $at.Text = [string]$rec.At
    $script:Gui['Tips'].SetToolTip($at, 'Hours and minutes, by the clock of each server')
    $every = New-Object System.Windows.Forms.NumericUpDown
    $every.Location = New-Object System.Drawing.Point(310, 48); $every.Width = 70; $every.Minimum = 5; $every.Maximum = 1440; $every.Value = [math]::Min(1440, [math]::Max(5, [int]$rec.EveryMinutes))
    & $label $top 'Stop a run after (minutes)' 410 48
    $limit = New-Object System.Windows.Forms.NumericUpDown
    $limit.Location = New-Object System.Drawing.Point(570, 48); $limit.Width = 70; $limit.Minimum = 0; $limit.Maximum = 1440; $limit.Value = [math]::Min(1440, [math]::Max(0, [int]$rec.LimitMinutes))
    $script:Gui['Tips'].SetToolTip($limit, '0 = no limit: the script runs until it ends')
    $top.Controls.AddRange(@($name, $about, $runs, $at, $every, $limit))
    $head = New-Object System.Windows.Forms.Panel
    $head.Dock = 'Top'; $head.Height = 26
    $title = New-Object System.Windows.Forms.Label
    $title.AutoSize = $true; $title.Text = 'SCRIPT'; $title.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold); $title.Location = New-Object System.Drawing.Point(14, 6)
    $count = New-Object System.Windows.Forms.Label
    $count.AutoSize = $true; $count.ForeColor = 'DimGray'; $count.Location = New-Object System.Drawing.Point(76, 6)
    $head.Controls.AddRange(@($title, $count))
    $box = New-Object System.Windows.Forms.TextBox
    $box.Multiline = $true; $box.AcceptsReturn = $true; $box.AcceptsTab = $true; $box.WordWrap = $false; $box.ScrollBars = 'Both'; $box.Dock = 'Fill'; $box.MaxLength = 0
    $box.Font = New-Object System.Drawing.Font('Consolas', 9.5)
    $box.Text = (($text -replace "`r`n", "`n") -replace "`n", "`r`n")
    $holder = New-Object System.Windows.Forms.Panel
    $holder.Dock = 'Fill'; $holder.Padding = New-Object System.Windows.Forms.Padding(14, 0, 14, 6)
    $holder.Controls.Add($box)
    $dlg.Controls.Add($holder); $dlg.Controls.Add($head); $dlg.Controls.Add($top)
    $holder.BringToFront()
    $dlg.CancelButton = $bar.Buttons[3]
    $state = @{ Form = $dlg; Task = $Task; IsNew = $isNew; Others = @(Get-CustomTasks); Record = $rec
        Name = $name; About = $about; Runs = $runs; At = $at; Every = $every; Limit = $limit; Script = $box; Count = $count; Says = $says
        Insert = $bar.Buttons[0]; CheckButton = $bar.Buttons[1]; OK = $bar.Buttons[2] }
    $dlg.Tag = $state
    $runs.Add_SelectedIndexChanged({ $f = $this.FindForm(); if ($f -and $f.Tag) { Update-CustomTaskForm -State $f.Tag } })
    $box.Add_TextChanged({ $f = $this.FindForm(); if ($f -and $f.Tag) { Update-CustomTaskForm -State $f.Tag } })
    $bar.Buttons[0].Add_Click({ Add-CustomTaskFileText -State $this.FindForm().Tag })
    $bar.Buttons[1].Add_Click({
        $st = $this.FindForm().Tag
        $wrong = Get-CustomScriptProblem -Text ([string]$st.Script.Text)
        if ($wrong) { $st.Says.ForeColor = 'Firebrick'; $st.Says.Text = $wrong }
        else { $st.Says.ForeColor = 'DimGray'; $st.Says.Text = 'Valid PowerShell, and nothing in it restarts or shuts down a server.' }
    })
    # OK with something wrong: the window stays and says what
    $dlg.Add_FormClosing({
        $st = $this.Tag
        if (-not $st -or $this.DialogResult -ne [System.Windows.Forms.DialogResult]::OK) { return }
        $held = Read-CustomTaskForm -State $st
        $wrong = Get-CustomTaskProblem -Task $held.Task -Text $held.Text -Others $st.Others -New:$st.IsNew
        if ($wrong) { $st.Says.ForeColor = 'Firebrick'; $st.Says.Text = $wrong; $_.Cancel = $true }
    })
    Update-CustomTaskForm -State $state
    return $state
}

function Update-CustomTaskForm {
    # What follows from how the task runs - the box for the time of day, or the one for the minutes - and the count
    # of lines of the script.
    param($State)
    $State.At.Visible = ($State.Runs.SelectedIndex -eq 0)
    $State.Every.Visible = ($State.Runs.SelectedIndex -eq 1)
    $State.Count.Text = ('{0} line(s)' -f (Get-ScriptLineCount -Text ([string]$State.Script.Text)))
    $State.Says.Text = ''
}

function Read-CustomTaskForm {
    # The task as its window holds it: Task (the record) and Text (its script).
    param($State)
    $rec = ConvertTo-CustomTask -Saved $State.Record
    $rec.Id = ([string]$State.Name.Text).Trim(); $rec.About = ([string]$State.About.Text).Trim()
    $rec.Runs = @('Daily', 'Every', 'Start')[[math]::Max(0, [int]$State.Runs.SelectedIndex)]
    $rec.At = ([string]$State.At.Text).Trim(); $rec.EveryMinutes = [int]$State.Every.Value; $rec.LimitMinutes = [int]$State.Limit.Value
    return @{ Task = $rec; Text = [string]$State.Script.Text }
}

function Request-TaskScriptFile {
    # The file dialog of Insert file...: the path of the script file that was picked, or ''.
    param($Owner = $null)
    $pick = New-Object System.Windows.Forms.OpenFileDialog
    try {
        $pick.Title = 'Insert a script file'; $pick.Filter = 'PowerShell scripts (*.ps1)|*.ps1|All files (*.*)|*.*'; $pick.CheckFileExists = $true
        $folder = Get-CustomTasksFolder
        if (Test-Path -LiteralPath $folder) { $pick.InitialDirectory = $folder }
        $answer = $(if ($Owner) { $pick.ShowDialog($Owner) } else { $pick.ShowDialog() })
        if ($answer -ne 'OK') { return '' }
        return [string]$pick.FileName
    } finally { $pick.Dispose() }
}

function Add-CustomTaskFileText {
    # Insert file...: the text of a script file put into the script box where the cursor is, over what is selected
    # there.  A file that is too long or cannot be read is said in the window, and the box stays as it was.
    param($State)
    $path = Request-TaskScriptFile -Owner $State.Form
    if (-not $path) { return }
    try {
        if ((Get-Item -LiteralPath $path).Length -gt $script:CustomTaskMaxBytes) { throw ('the file is over {0} KB' -f [int]($script:CustomTaskMaxBytes / 1KB)) }
        $text = [System.IO.File]::ReadAllText($path)
        $State.Script.SelectedText = (($text -replace "`r`n", "`n") -replace "`n", "`r`n")
        $State.Says.ForeColor = 'DimGray'; $State.Says.Text = ('Inserted: {0}' -f (Split-Path -Leaf $path))
    } catch { $State.Says.ForeColor = 'Firebrick'; $State.Says.Text = ('Not inserted: {0}' -f (Get-ShortError $_)) }
}

function Request-CustomTask {
    # The window of a task of one's own, shown.  The task as the window held it when it was closed with OK - Task
    # and Text, nothing is saved here - else $null.
    param($Task = $null, $Owner = $null)
    $st = New-CustomTaskForm -Task $Task
    try {
        $answer = $(if ($Owner) { $st.Form.ShowDialog($Owner) } else { $st.Form.ShowDialog() })
        if ($answer -ne 'OK') { return $null }
        return (Read-CustomTaskForm -State $st)
    } finally { $st.Form.Dispose() }
}

function Show-CustomTaskDialog {
    # Add task..., and Settings... with a task of one's own selected: its window, and the task saved when it is
    # closed with OK (Save-CustomTask).  Its name, '' when nothing was saved.
    param($Task = $null, $Owner = $null)
    $held = Request-CustomTask -Task $Task -Owner $Owner
    if ($null -eq $held) { return '' }
    Save-CustomTask -Task $held.Task -Text $held.Text
    return [string]$held.Task.Id
}
