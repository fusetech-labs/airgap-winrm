# =====================================================================
#  81-Commands-Tasks.ps1  -  TASK SCHEDULER (THE COMMANDS CONSOLE)
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  The "Task Scheduler..." button of the Commands console: a script of
#  the toolkit's tasks\ folder, put on servers as a scheduled task that
#  runs there as SYSTEM.  Two tasks ship with the toolkit:
#    Windows events to syslog   tasks\Send-EventsToSyslog.ps1 sends the
#                               ticked categories of Windows events to a
#                               syslog server as they are written.  It
#                               runs all the time: from the moment it is
#                               deployed and after every start of the
#                               server
#    Daily check                tasks\Run-DailyCheck.ps1 runs the checks
#                               of every console on the server, once a
#                               day; the toolkit fetches what they found
#  and "Add task..." makes a task of one's own from a PowerShell script.
#  The daily check and the tasks of one's own run at a time and end; what
#  is theirs alone is 82-Commands-TimedTasks.ps1.  This file has the
#  window, the remote scripts and the actions for every kind, and all of
#  the task that sends events:
#  That task has a list of destinations (settings\tasks.json): each one a
#  syslog server with its own message form, limits and ticked categories,
#  and the servers it is for - servers by name, group files, or every
#  other server.  The most specific decides: a server sends to the
#  destinations that name it; else to those of a group file that lists
#  it; else to those for every other server - two at most
#  ($script:TaskDestinationsPerServer).  Each destination is a scheduled
#  task of its own on a server, so one does not wait for the other:
#  destination 1 is <task> below, destination n is <task>-<n>.
#  What a deployment leaves on a server:
#    <staging>\tasks\<task>\    the script, config.json (what to send and
#                               where to), deployed.txt (what was put
#                               there, by whom, under which change), and
#                               the script's own state.json and sender.log
#    \WinRMToolkitTasks\<task>  the scheduled task.  A folder of its own:
#                               a running task under \WinRMToolkit\ is an
#                               install or a software run to the status
#                               check, and would hold up patching
#  The task starts PowerShell with the script's text read from the file
#  (-Command), as the install tasks do: an execution policy that refuses
#  unsigned script files does not stand in its way, and the folder the
#  text sits in is for administrators only.
#  Deploy, Start, Stop and Remove change a server: a change record
#  (Settings tab, "Scheduled task"), a confirmation naming the servers,
#  then the change log, Application event 950 and change-log.txt on the
#  server.  Check, Estimate volume and Test connection only read.
#  Before a deployment: a script that restarts or shuts down a server,
#  or that was changed after it was signed, is refused; servers where
#  Trellix Solidcore is enforcing are named and need their own Yes; and
#  each server tries one connection to the syslog server.
#  The window shows the group files with how many of their servers stand
#  where, and the servers of the group file that is selected, each with
#  where the task stands on it.  The servers a button acts on are ticked
#  in the window itself.  The settings are settings\tasks.json.
# ---------------------------------------------------------------------
#  REVIEW RECORD  -  81-Commands-Tasks.ps1
#  New 2026-12-14 (version 2.5).  RemoteTaskCheckScript,
#  RemoteTaskDeployScript, RemoteTaskControlScript and
#  RemoteTaskProbeScript run ON the servers.  The first and the last only
#  read; the probe runs the task's script in its Estimate and
#  TestConnection modes, which write nothing.  Nothing here restarts a
#  server, and no account or password is kept: the task runs as SYSTEM.
#  Full code review of version 2.5, 2026-12-14 (CR36, see CODE-REVIEW.md).
#  Changed here: CR36-08 the page of a server gives the state its row in
#  the window and in the report gives (Get-TaskDeployShas).
#  Review of the settings window and its guides, 2026-12-15 (CR37, see
#  CODE-REVIEW.md): the frames MESSAGE FORMAT and LIMITS, Format guide and
#  Category guide (Show-TaskGuide), ASD defaults, and the limit of a
#  message by UDP (UdpMaxBytes).
#  2026-12-15 (CR38, see CODE-REVIEW.md): a task folder that holds nothing,
#  or a log and no more, counts as "the files of the task are not there".
#  2026-12-15 (CR39, see CODE-REVIEW.md): the Category guide gives the
#  addresses of ASD's guidance and subscription files and the controls of
#  the ASD ISM that name a kind of event a category selects
#  (Get-SyslogReferences).
#  2026-12-16 (CR43, see CODE-REVIEW.md): more than one destination - the
#  list in settings\tasks.json (Get-TaskDestinations), who sends where
#  (Get-TaskPlan), a task of its own for each destination of a server
#  (Get-TaskInstanceId), where a server stands over all of them
#  (Get-TaskStanding), and the windows of the list (New-TaskDestinationsForm)
#  and of who sends to a destination (New-TaskAssignForm).  The script on
#  the servers is unchanged; RemoteTaskCheckScript also tells of a task
#  '<task>-<n>' that was not asked about.
#  2026-12-16 (CR45, see CODE-REVIEW.md): Add destination... saves a
#  further destination only when its window and its Assign window are both
#  closed with OK (Request-TaskDestination, Save-TaskAssignForm); every
#  destination needs a syslog server - OK without one keeps its window
#  open (Get-TaskSettingsProblem).
#  2026-12-16 (CR46, see CODE-REVIEW.md): tasks that run at a time - the
#  daily check and the tasks of one's own (82-Commands-TimedTasks.ps1).
#  Here: the kind of a task ($TaskCatalogue, Get-TaskCatalogue), the task
#  list of the window with its selection, Add task... and Remove task,
#  RemoteTaskCheckScript tells of a run and of what else is in the folder
#  of tasks, RemoteTaskDeployScript takes a schedule and further files,
#  RemoteTaskControlScript starts a run, Get-TaskServerVerdict -Timed.
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : _____________CF_________________   Date : _________15-12-2026_____________
#  Verdict    : [X] Approved   [ ] Approved with comments   [ ] Changes required
#  Checked    : [ ] a deployment   [ ] a check   [ ] a removal   [ ] what reaches the syslog server
#  Comments   :
#    -
# =====================================================================

$script:TaskSchedulerFolder = '\WinRMToolkitTasks\'
$script:TaskChangeAction = 'Scheduled task'
$script:TaskCatalogue = @(
    @{ Id = 'EventsToSyslog'; Kind = 'Syslog'; Name = 'Windows events to syslog'; Script = 'Send-EventsToSyslog.ps1'
       About = 'Sends the ticked categories of Windows events to a syslog server as they are written' }
    @{ Id = 'DailyCheck'; Kind = 'DailyCheck'; Name = 'Daily check'; Script = 'Run-DailyCheck.ps1'
       About = 'Runs the checks of every console on the server itself, once a day; the toolkit fetches what they found' }
)
# What a script of the tasks\ folder may not call: nothing the toolkit puts on a server restarts it by itself.
$script:TaskRestartCommands = @('Restart-Computer', 'Stop-Computer', 'shutdown', 'psshutdown', 'wininit', 'tsshutdn')
# The switches that ask a command for a restart, the commands that call a method of Windows by its name, and the
# commands that start another program from text (Find-TaskRestartCommands).
$script:TaskRestartSwitches = @('Restart', 'AutoReboot', 'ForceRestart', 'ForceReboot', 'Reboot')
$script:TaskMethodCallers = @('Invoke-CimMethod', 'icim', 'Invoke-WmiMethod', 'iwmi', 'wmic')
$script:TaskProgramStarters = @('Start-Process', 'saps', 'start', 'cmd', 'Invoke-Expression', 'iex')
$script:TaskSettingsDefaults = [ordered]@{ Server = ''; Port = 514; Protocol = 'tcp'; UdpFallback = $true; UdpPort = 514; UdpMaxBytes = 4000; Format = 'rfc5424'; Body = 'json'
    Description = $false; MaxPerSecond = 200; BackfillHours = 0; TlsName = ''; TlsPin = ''; Categories = $null }
# How many destinations one server sends to at most.  Each is a scheduled task of its own that reads the event
# logs by itself, so the number is also how many times a server reads them.
$script:TaskDestinationsPerServer = 2
# The lists a server's answer to the check is made of (RemoteTaskCheckScript), by their columns.
$script:TaskLineColumns = @('Id', 'Present', 'TaskState', 'LastRun', 'LastResult', 'RunAs', 'HasFolder', 'ScriptSha', 'ConfigSha', 'ActionSha', 'Version', 'DeployedAt', 'DeployedBy',
    'DeployedScriptSha', 'DeployedConfigSha', 'DeployedActionSha', 'StateAgeSec')
$script:TaskLogColumns = @('Id', 'Log', 'State', 'LastId', 'Sent', 'Skipped', 'GapRecords', 'GapAt', 'LastEventAt', 'Behind', 'Note')
$script:TaskEstimateColumns = @('Label', 'Log', 'Count', 'Average', 'State', 'Hours')
$script:TaskScriptCache = @{}

# ---------------------------------------------------------------------
#  THE TASKS, THEIR SETTINGS AND WHAT THEY SEND
# ---------------------------------------------------------------------
function Get-TaskCatalogue {
    # The tasks Task Scheduler offers, each one a script of the tasks\ folder: those that ship with the toolkit, then
    # the tasks of one's own (Get-CustomTaskEntries, 82-Commands-TimedTasks.ps1).  Kind tells them apart: 'Syslog'
    # runs all the time and has destinations; 'DailyCheck' and 'Custom' run at a time and end.
    return @(@($script:TaskCatalogue | ForEach-Object { [pscustomobject]$_ }) + @(Get-CustomTaskEntries))
}

function Get-TextSha256 {
    # The SHA256 of a text as it is written on a server: UTF-8, no byte order mark.
    param([string]$Text)
    $algo = [System.Security.Cryptography.SHA256]::Create()
    try { return ([System.BitConverter]::ToString($algo.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Text))) -replace '-', '') } finally { $algo.Dispose() }
}

function Get-TaskDestinationName {
    # What the lists call a destination: its name, else its syslog server, else 'Destination <n>'.
    param($Destination)
    if (-not $Destination) { return '' }
    if ([string]$Destination.Name) { return [string]$Destination.Name }
    if ([string]$Destination.Server) { return [string]$Destination.Server }
    return ('Destination {0}' -f [math]::Max(1, [int]$Destination.Id))
}

function Get-TaskSuffix {
    # What tells the task of one destination from that of another, on a server and in the answers kept here: nothing
    # for destination 1 and for settings nobody has saved yet, '-<n>' for destination n.  Destination 1 has no suffix
    # so that a task version 2.5 put on a server is its task.
    param($Destination)
    $n = 0
    if ($Destination) { $n = [int]$Destination.Id }
    if ($n -le 1) { return '' }
    return ('-{0}' -f $n)
}

function Get-TaskInstanceId {
    # The name of a destination's task on a server - of the scheduled task and of its folder under <staging>\tasks:
    # the id of the task for destination 1, '<id>-<n>' for destination n.
    param([string]$TaskId = 'EventsToSyslog', $Destination)
    return ($TaskId + (Get-TaskSuffix -Destination $Destination))
}

function ConvertTo-TaskDestination {
    # One destination as the functions here hold it: the defaults of the settings with what -Saved holds laid over
    # them, and Id, Name, Every, Groups, Servers - who sends to it.  -Saved: a record of settings\tasks.json, or an
    # earlier one of these; nothing = the defaults, Id 0, for nobody.
    param($Saved)
    $out = [ordered]@{}
    foreach ($k in $script:TaskSettingsDefaults.Keys) { $out[$k] = $script:TaskSettingsDefaults[$k] }
    $out['Id'] = 0; $out['Name'] = ''; $out['Every'] = $false; $out['Groups'] = @(); $out['Servers'] = @()
    if (-not $Saved) { return $out }
    $pairs = @()
    if ($Saved -is [System.Collections.IDictionary]) { foreach ($k in @($Saved.Keys)) { $pairs += , @([string]$k, $Saved[$k]) } }
    else { foreach ($p in $Saved.PSObject.Properties) { $pairs += , @([string]$p.Name, $p.Value) } }
    foreach ($pair in $pairs) {
        $name = [string]$pair[0]; $value = $pair[1]
        if (-not $out.Contains($name) -or $null -eq $value) { continue }
        if ($name -eq 'Categories') { $out['Categories'] = @($value | ForEach-Object { [string]$_ }) }
        elseif ($name -in 'Groups', 'Servers') { $out[$name] = @($value | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ }) }
        elseif ($name -eq 'Name') { $out['Name'] = ([string]$value).Trim() }
        elseif ($out[$name] -is [bool]) { $out[$name] = ($value -eq $true) }
        elseif ($out[$name] -is [int]) { $n = 0; if ([int]::TryParse([string]$value, [ref]$n)) { $out[$name] = $n } }
        else { $out[$name] = ([string]$value).Trim() }
    }
    return $out
}

function ConvertTo-TaskDestinationList {
    # What settings\tasks.json holds for one task, as destinations.  A file of version 2.5 holds the settings of one
    # syslog server and no more: that is destination 1, for every server.
    param($Saved)
    if (-not $Saved) { return @() }
    if (-not $Saved.PSObject.Properties['Destinations']) {
        $one = ConvertTo-TaskDestination -Saved $Saved
        $one['Id'] = 1; $one['Name'] = ''; $one['Every'] = $true; $one['Groups'] = @(); $one['Servers'] = @()
        return @(, $one)
    }
    $list = @(); $seen = @{}
    foreach ($d in @($Saved.Destinations)) {
        if (-not $d) { continue }
        $one = ConvertTo-TaskDestination -Saved $d
        if ([int]$one.Id -lt 1 -or $seen.ContainsKey([int]$one.Id)) { continue }
        $seen[[int]$one.Id] = $true
        $list += , $one
    }
    return $list
}

function Get-TaskDestinations {
    # The destinations of a task as settings\tasks.json holds them, in the order of the file: each the settings of
    # one syslog server, and the group files and servers that send to it.  -OrUnset: where none is saved yet, the one
    # the windows show then - the defaults, no syslog server, for every server.
    param([string]$TaskId = 'EventsToSyslog', [switch]$OrUnset)
    $doc = $null
    try { $doc = Read-TeamFile -Kind 'Tasks' } catch { }
    $saved = $null
    if ($doc -and $doc.PSObject.Properties['Tasks'] -and $doc.Tasks -and $doc.Tasks.PSObject.Properties[$TaskId]) { $saved = $doc.Tasks.$TaskId }
    $list = @(ConvertTo-TaskDestinationList -Saved $saved)
    if ($list.Count -eq 0 -and $OrUnset) {
        $one = ConvertTo-TaskDestination -Saved $null
        $one['Every'] = $true
        $list = @(, $one)
    }
    return $list
}

function Get-TaskSettings {
    # The settings of one destination of a task: the defaults, with what settings\tasks.json holds for it laid over
    # them, and Id, Name, Every, Groups, Servers.  -Destination: the Id of the one meant; without it the first of the
    # list.  Where the list holds none, or none of that Id: the defaults with Id 0 - what Save-TaskSettings makes a
    # new destination of.  Categories is the list of ticked categories, or $null while nobody has saved one (the data
    # file's own ticks stand then).
    param([string]$TaskId = 'EventsToSyslog', [int]$Destination = 0)
    $all = @(Get-TaskDestinations -TaskId $TaskId)
    $hit = $null
    if ($Destination -gt 0) { $hit = @($all | Where-Object { [int]$_.Id -eq $Destination })[0] }
    elseif ($all.Count -gt 0) { $hit = $all[0] }
    if ($hit) { return $hit }
    $new = ConvertTo-TaskDestination -Saved $null
    $new['Every'] = ($all.Count -eq 0)
    return $new
}

function Save-TaskDestinations {
    # Writes the destinations of one task into settings\tasks.json; what the file holds for other tasks stays.  A
    # destination with Id 0 gets the next Id.  The file keeps that number: the Id of a destination that was removed
    # is never given again, so a task it left on a server is never taken for the task of another.
    param([string]$TaskId = 'EventsToSyslog', [object[]]$Destinations = @())
    $doc = $null
    try { $doc = Read-TeamFile -Kind 'Tasks' } catch { }
    $all = [ordered]@{}
    $next = 1
    if ($doc -and $doc.PSObject.Properties['Tasks'] -and $doc.Tasks) {
        foreach ($p in $doc.Tasks.PSObject.Properties) { $all[$p.Name] = $p.Value }
        $was = $doc.Tasks.PSObject.Properties[$TaskId]
        if ($was -and $was.Value) {
            if ($was.Value.PSObject.Properties['NextId']) { $n = 0; if ([int]::TryParse([string]$was.Value.NextId, [ref]$n)) { $next = [math]::Max($next, $n) } }
            foreach ($d in @(ConvertTo-TaskDestinationList -Saved $was.Value)) { $next = [math]::Max($next, [int]$d.Id + 1) }
        }
    }
    foreach ($d in @($Destinations)) { if ($d) { $next = [math]::Max($next, [int]$d.Id + 1) } }
    $list = @()
    foreach ($d in @($Destinations)) {
        if (-not $d) { continue }
        $one = ConvertTo-TaskDestination -Saved $d
        if ([int]$one.Id -lt 1) { $one['Id'] = $next; $next++ }
        $rec = [ordered]@{ Id = [int]$one.Id; Name = [string]$one.Name; Every = [bool]$one.Every; Groups = @($one.Groups); Servers = @($one.Servers) }
        foreach ($k in $script:TaskSettingsDefaults.Keys) { $rec[$k] = $one[$k] }
        $list += , $rec
    }
    $all[$TaskId] = [ordered]@{ NextId = $next; Destinations = $list }
    Save-TeamFile -Kind 'Tasks' -Document ([ordered]@{ Version = 2; Saved = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); SavedBy = (Get-OperatorIdentity); Tasks = $all })
}

function Save-TaskSettings {
    # Writes one destination of a task into settings\tasks.json: over the one of its Id, or - Id 0 - as a new one at
    # the end of the list.  The first destination of a list is for every server unless the settings say who it is
    # for.  -PassThru: its Id.
    param([string]$TaskId = 'EventsToSyslog', [Parameter(Mandatory = $true)]$Settings, [switch]$PassThru)
    $list = @(Get-TaskDestinations -TaskId $TaskId)
    $mine = ConvertTo-TaskDestination -Saved $Settings
    $given = @(if ($Settings -is [System.Collections.IDictionary]) { $Settings.Keys } else { $Settings.PSObject.Properties | ForEach-Object { $_.Name } })
    if ($list.Count -eq 0 -and $given -notcontains 'Every') { $mine['Every'] = $true }
    $at = -1
    if ([int]$mine.Id -gt 0) { for ($i = 0; $i -lt $list.Count; $i++) { if ([int]$list[$i].Id -eq [int]$mine.Id) { $at = $i } } }
    if ($at -ge 0) { $list[$at] = $mine } else { $list += , $mine }
    Save-TaskDestinations -TaskId $TaskId -Destinations $list
    if (-not $PassThru) { return }
    if ([int]$mine.Id -gt 0) { return [int]$mine.Id }
    return [int]@(Get-TaskDestinations -TaskId $TaskId)[-1].Id
}

function Remove-TaskDestination {
    # Takes one destination out of settings\tasks.json.  Nothing on a server changes: where its task still is, the
    # next check says so.  $true when the list held it.
    param([string]$TaskId = 'EventsToSyslog', [int]$Id)
    $list = @(Get-TaskDestinations -TaskId $TaskId)
    $rest = @($list | Where-Object { [int]$_.Id -ne $Id })
    if ($rest.Count -eq $list.Count) { return $false }
    Save-TaskDestinations -TaskId $TaskId -Destinations $rest
    return $true
}

function Get-TaskDestinationProblem {
    # '' when a destination can be saved beside the others of the list, else what is wrong with it - in the words of
    # its window: its settings (Get-TaskSettingsProblem), or a name the lists could not tell from another's.
    param($Settings, [object[]]$Others = @())
    $wrong = Get-TaskSettingsProblem -Settings $Settings
    if ($wrong) { return $wrong }
    $name = [string]$Settings.Name
    if ($name.Length -gt 40 -or $name -match '[|;"<>]') { return 'Name: at most 40 characters, without | ; " < >.' }
    $mine = Get-TaskDestinationName -Destination $Settings
    foreach ($o in @($Others)) {
        if (-not $o -or [int]$o.Id -eq [int]$Settings.Id) { continue }
        if ((Get-TaskDestinationName -Destination $o) -eq $mine) { return ('Name: another destination is called "{0}" - give this one a name of its own.' -f $mine) }
    }
    return ''
}

function Get-TaskAssignmentText {
    # Who sends to a destination, in words: 'groups A, B; 3 servers: a, b, c; every other server'.  -Alone: it is
    # the one destination of the list, where "every other server" is every server.
    param($Destination, [switch]$Alone, [int]$Max = 3)
    $parts = @()
    $gs = @($Destination.Groups | Where-Object { $_ })
    if ($gs.Count -gt 0) { $parts += ('{0} {1}' -f $(if ($gs.Count -eq 1) { 'group' } else { 'groups' }), (Format-NameList -Names $gs -Max 4)) }
    $ss = @($Destination.Servers | Where-Object { $_ })
    if ($ss.Count -eq 1) { $parts += [string]$ss[0] }
    elseif ($ss.Count -gt 1) { $parts += ('{0} servers: {1}' -f $ss.Count, (Format-NameList -Names $ss -Max $Max)) }   # the count first: a cell cut short still says how many
    if ($Destination.Every) { $parts += $(if ($Alone -and $parts.Count -eq 0) { 'every server' } else { 'every other server' }) }
    if ($parts.Count -eq 0) { return 'no server yet' }
    return ($parts -join '; ')
}

function Get-TaskRouting {
    # The destinations of a task with what tells where a server sends to (Get-TaskPlan), read once for many servers:
    # Destinations (those saved, or the unset one where none is), Many (more than one), ByServer (a server's name as
    # lists compare it -> the destinations that name it), ByGroup (a group file's name in lower case -> those it is
    # ticked for), Every (those for every other server), GroupsOf (a server -> the group files that list it) and
    # Order (a destination's Id -> its place in the list).  -Destinations: a list to work with in place of the saved
    # one.
    param([string]$TaskId = 'EventsToSyslog', [object[]]$Destinations = $null)
    $list = $Destinations
    if ($null -eq $list) { $list = @(Get-TaskDestinations -TaskId $TaskId -OrUnset) }
    $r = @{ TaskId = $TaskId; Destinations = @($list | Where-Object { $_ }); Many = $false; ByServer = @{}; ByGroup = @{}; Every = @(); GroupsOf = @{}; Order = @{} }
    $r.Many = ($r.Destinations.Count -gt 1)
    $n = 0
    foreach ($d in $r.Destinations) {
        $r.Order[[int]$d.Id] = $n; $n++
        foreach ($s in @($d.Servers)) { $k = Get-AccountServerKey -Name $s; if ($k) { if (-not $r.ByServer.ContainsKey($k)) { $r.ByServer[$k] = @() }; $r.ByServer[$k] += , $d } }
        foreach ($g in @($d.Groups)) { $k = ([string]$g).Trim().ToLowerInvariant(); if ($k) { if (-not $r.ByGroup.ContainsKey($k)) { $r.ByGroup[$k] = @() }; $r.ByGroup[$k] += , $d } }
        if ($d.Every) { $r.Every += , $d }
    }
    foreach ($g in @($script:Groups)) {
        if (-not $g) { continue }
        $gk = ([string]$g.Name).Trim().ToLowerInvariant()
        foreach ($s in @($g.Servers)) { $k = Get-AccountServerKey -Name $s; if ($k) { if (-not $r.GroupsOf.ContainsKey($k)) { $r.GroupsOf[$k] = @() }; $r.GroupsOf[$k] += $gk } }
    }
    return $r
}

function Get-TaskPlan {
    # Where one server sends to.  The most specific says it all: the destinations that name the server; else those
    # ticked for a group file that lists it; else those for every other server.  Wanted: the first of them in the
    # order of the list, $script:TaskDestinationsPerServer at most; Over: the others, which the server is not given;
    # From: 'server', 'group', 'every', or '' where no destination is for it.
    param([string]$Server, $Routing)
    $key = Get-AccountServerKey -Name $Server
    $found = @(); $from = ''
    if ($Routing.ByServer.ContainsKey($key)) { $found = @($Routing.ByServer[$key]); $from = 'server' }
    else {
        $seen = @{}
        foreach ($g in @($Routing.GroupsOf[$key])) {
            if (-not $g) { continue }
            foreach ($d in @($Routing.ByGroup[$g])) { if ($d -and -not $seen.ContainsKey([int]$d.Id)) { $seen[[int]$d.Id] = $true; $found += , $d } }
        }
        if ($found.Count -gt 0) { $from = 'group' }
        elseif (@($Routing.Every).Count -gt 0) { $found = @($Routing.Every); $from = 'every' }
    }
    if ($found.Count -gt 1) { $found = @($found | Sort-Object -Property @{ Expression = { [int]$Routing.Order[[int]$_.Id] } }) }
    $cap = [int]$script:TaskDestinationsPerServer
    return [pscustomobject]@{ Server = $Server; From = $from; Wanted = @($found | Select-Object -First $cap); Over = @($found | Select-Object -Skip $cap) }
}

function Get-TaskBatches {
    # The servers named, by the destination they send to: for each destination of the list that one of them sends
    # to, Destination and Servers (in the order given).  A server that sends to two is in both; one that no
    # destination is for is in none.
    param($Routing, [string[]]$Servers)
    $by = @{}
    foreach ($s in @($Servers)) {
        foreach ($d in @((Get-TaskPlan -Server $s -Routing $Routing).Wanted)) { $id = [int]$d.Id; if (-not $by.ContainsKey($id)) { $by[$id] = @() }; $by[$id] += $s }
    }
    return @(foreach ($d in @($Routing.Destinations)) { if ($by.ContainsKey([int]$d.Id)) { [pscustomobject]@{ Destination = $d; Servers = @($by[[int]$d.Id]) } } })
}

function Get-TaskAssignProblem {
    # '' when no server would send to more destinations than $script:TaskDestinationsPerServer with the list given,
    # else which servers would - in the words of the Assign window.  Every server of the group files and every server
    # a destination names is looked at.
    param([string]$TaskId = 'EventsToSyslog', [object[]]$Destinations = @())
    $routing = Get-TaskRouting -TaskId $TaskId -Destinations @($Destinations)
    $names = @(foreach ($g in @($script:Groups)) { if ($g) { $g.Servers } }) + @(foreach ($d in @($Destinations)) { if ($d) { $d.Servers } })
    $over = @()
    foreach ($s in @(Get-UniqueNames $names)) {
        $plan = Get-TaskPlan -Server $s -Routing $routing
        if (@($plan.Over).Count -gt 0) { $over += [pscustomobject]@{ Server = $s; Names = @(@($plan.Wanted) + @($plan.Over) | ForEach-Object { Get-TaskDestinationName -Destination $_ }) } }
    }
    if ($over.Count -eq 0) { return '' }
    $text = ('{0} would send to {1} destinations ({2}): {3} at most.' -f $over[0].Server, $over[0].Names.Count, ($over[0].Names -join ', '), [int]$script:TaskDestinationsPerServer)
    if ($over.Count -gt 1) { $text += (' And {0} more server(s).' -f ($over.Count - 1)) }
    return $text
}

function Get-TaskSettingsProblem {
    # '' when the settings can be saved, else what is wrong with them - in the words of the Settings window.  Every
    # destination needs a syslog server: without one there is nowhere to send to.
    param($Settings)
    $server = [string]$Settings.Server
    if (-not $server.Trim()) { return 'Syslog server: the name or address the events are sent to.' }
    if ($server -match '[\s/\\:]' ) { return 'Syslog server: a name or an address, nothing else (the port has its own box).' }
    if ([int]$Settings.Port -lt 1 -or [int]$Settings.Port -gt 65535) { return 'Port: 1 to 65535.' }
    if ([int]$Settings.UdpPort -lt 1 -or [int]$Settings.UdpPort -gt 65535) { return 'UDP port: 1 to 65535.' }
    if ([int]$Settings.UdpMaxBytes -lt 480 -or [int]$Settings.UdpMaxBytes -gt 8000) { return 'UDP message at most: 480 to 8000 bytes.' }
    if ([string]$Settings.Protocol -notin 'tcp', 'udp', 'tls') { return 'Protocol: tcp, udp or tls.' }
    $pin = ([string]$Settings.TlsPin -replace '[^0-9A-Fa-f]', '')
    if ([string]$Settings.TlsPin -and $pin.Length -ne 64) { return 'Certificate SHA256: 64 hexadecimal digits, or empty.' }
    if ([int]$Settings.MaxPerSecond -lt 1 -or [int]$Settings.MaxPerSecond -gt 5000) { return 'Events a second at most: 1 to 5000.' }
    if ([int]$Settings.BackfillHours -lt 0 -or [int]$Settings.BackfillHours -gt 8760) { return 'Older events at the first start: 0 to 8760 hours.' }
    if ([string]$Settings.Format -notin 'rfc5424', 'rfc3164') { return 'Header: rfc5424 or rfc3164.' }
    if ([string]$Settings.Body -notin 'json', 'keyvalue', 'snare', 'xml', 'cef') { return 'The event as: json, keyvalue, snare, xml or cef.' }
    return ''
}

function Get-TaskTargetText {
    # Where a task sends to, in a few words: "syslog01.corp.example:514 tcp, UDP when it does not answer".
    param($Settings)
    if (-not [string]$Settings.Server) { return 'not set' }
    $text = '{0}:{1} {2}' -f $Settings.Server, $Settings.Port, $Settings.Protocol
    if ($Settings.UdpFallback -and [string]$Settings.Protocol -ne 'udp') { $text += ', UDP when it does not answer' }
    return $text
}

function Get-SyslogCategories {
    # Every category of data\syslog-events.psd1, with Ticked: the settings' own list, or - none saved yet - On as
    # the data file has it.  Queries: Log, Select, Suppress.  Logs: the event logs the category reads.
    param($Settings = $null)
    $data = Import-ToolData -Name 'syslog-events.psd1'
    if (-not $data) { return @() }
    $ticked = $null
    if ($Settings -and $null -ne $Settings.Categories) { $ticked = @($Settings.Categories | ForEach-Object { [string]$_ }) }
    $rows = @()
    foreach ($c in @($data.Categories)) {
        if (-not $c -or -not [string]$c.Id) { continue }
        $queries = @(foreach ($q in @($c.Queries)) { if ($q -and [string]$q.Log -and [string]$q.Select) { [pscustomobject]@{ Log = [string]$q.Log; Select = [string]$q.Select; Suppress = [string]$q.Suppress } } })
        $on = ($c.On -eq $true)
        $isTicked = $on
        if ($null -ne $ticked) { $isTicked = ($ticked -contains [string]$c.Id) }
        $rows += [pscustomobject]@{ Id = [string]$c.Id; Name = [string]$c.Name; Source = [string]$c.Source; About = [string]$c.About; File = [string]$c.File; On = $on; Ticked = $isTicked
            Queries = $queries; Logs = @($queries | ForEach-Object { $_.Log } | Select-Object -Unique) }
    }
    return $rows
}

function Get-SyslogReferences {
    # Where ASD publishes the guidance and the subscription files its categories are taken from, and the controls of
    # the ASD ISM whose text names a kind of event a category selects - all from data\syslog-events.psd1.
    # A control's text is the catalogue's, so it is that of the ISM release the Security console works with; a
    # control the catalogue does not hold, or one whose categories are all gone from the file, is left out.
    $refs = [pscustomobject]@{ Guidance = ''; Repository = ''; Release = ''; Controls = @() }
    $data = Import-ToolData -Name 'syslog-events.psd1'
    if (-not $data) { return $refs }
    $refs.Guidance = [string]$data.Guidance
    $refs.Repository = [string]$data.Repository
    $names = @{}
    foreach ($c in @($data.Categories)) { if ($c -and [string]$c.Id) { $names[[string]$c.Id] = [string]$c.Name } }
    $catalogue = Get-IsmCatalogue
    $refs.Release = Get-IsmRelease
    $rows = @()
    foreach ($k in @($data.Controls)) {
        if (-not $k) { continue }
        $control = [string]$k.Ism
        if (-not $control -or -not $catalogue.ContainsKey($control)) { continue }
        $wanted = @($k.Categories | ForEach-Object { [string]$_ })
        $which = 'every category'
        if ($wanted -notcontains '*') { $which = (@($wanted | Where-Object { $names.ContainsKey($_) } | ForEach-Object { $names[$_] }) -join '; ') }
        if (-not $which) { continue }
        $rows += [pscustomobject]@{ Control = $control; Text = [string]$catalogue[$control].Text; Categories = $which; Note = [string]$k.Note }
    }
    $refs.Controls = $rows
    return $refs
}

function ConvertTo-SyslogQueryList {
    # Queries of one event log as the query the Event Log service takes: each a Query element of its own, so its
    # Suppress leaves out events of its own Select only.  An event that several of them select is read once.
    param([object[]]$Queries, [string]$Log)
    $esc = { param([string]$Plain) $Plain.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;') }
    $path = & $esc $Log
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('<QueryList>')
    $n = 0
    foreach ($q in @($Queries)) {
        [void]$sb.Append(('<Query Id="{0}" Path="{1}"><Select Path="{1}">{2}</Select>' -f $n, $path, (& $esc ([string]$q.Select))))
        if ([string]$q.Suppress) { [void]$sb.Append(('<Suppress Path="{0}">{1}</Suppress>' -f $path, (& $esc ([string]$q.Suppress)))) }
        [void]$sb.Append('</Query>')
        $n++
    }
    [void]$sb.Append('</QueryList>')
    return $sb.ToString()
}

function Get-SyslogLogEntries {
    # The categories as the "Logs" of the script's configuration: one entry for each event log, holding the queries of
    # every category that reads it.  -PerCategory (the estimate): one entry for each category and log, labelled with
    # the category, so each is counted on its own.
    param([object[]]$Categories, [switch]$PerCategory)
    $entries = @()
    if ($PerCategory) {
        foreach ($c in @($Categories)) {
            foreach ($log in @($c.Logs)) { $entries += [ordered]@{ Name = [string]$log; Query = (ConvertTo-SyslogQueryList -Queries @($c.Queries | Where-Object { $_.Log -eq $log }) -Log $log); Label = [string]$c.Id } }
        }
        return $entries
    }
    $byLog = [ordered]@{}
    foreach ($c in @($Categories)) { foreach ($q in @($c.Queries)) { $key = [string]$q.Log; if (-not $byLog.Contains($key)) { $byLog[$key] = @() }; $byLog[$key] += $q } }
    foreach ($log in @($byLog.Keys)) { $entries += [ordered]@{ Name = [string]$log; Query = (ConvertTo-SyslogQueryList -Queries @($byLog[$log]) -Log $log); Label = '' } }
    return $entries
}

function Get-TaskConfigJson {
    # The configuration the task's script gets on a server (config.json), as text: where to send and what - the ticked
    # categories as queries.  The same settings always make the same text: its SHA256 says whether a server has them.
    # -PerCategory: for the estimate.  -NoLogs: for the connection test, which reads no event log.
    param($Settings, [switch]$PerCategory, [switch]$NoLogs)
    $logs = @()
    if (-not $NoLogs) { $logs = @(Get-SyslogLogEntries -Categories @(Get-SyslogCategories -Settings $Settings | Where-Object { $_.Ticked }) -PerCategory:$PerCategory) }
    $config = [ordered]@{
        Server = [string]$Settings.Server; Port = [int]$Settings.Port; Protocol = [string]$Settings.Protocol; UdpFallback = [bool]$Settings.UdpFallback; UdpPort = [int]$Settings.UdpPort
        UdpMaxBytes = [int]$Settings.UdpMaxBytes; Format = [string]$Settings.Format; Body = [string]$Settings.Body; Description = [bool]$Settings.Description; MaxPerSecond = [int]$Settings.MaxPerSecond
        BackfillHours = [int]$Settings.BackfillHours; TlsName = [string]$Settings.TlsName; TlsPin = [string]$Settings.TlsPin; Logs = $logs }
    return (ConvertTo-Json -InputObject $config -Depth 5)
}

function Find-TaskRestartCommands {
    # Why a script may not become a task: it is not valid PowerShell, or it holds something that restarts or shuts
    # down a server - a command of that name, the same name anywhere else in the code (a path in quotes, an argument
    # of another command), one of the calls of Windows that do it, the Reboot method asked for by its name, a switch
    # that asks a command for a restart (-Restart, -AutoReboot, /forcerestart; -Restart:$false asks for none), or an
    # installer of Windows - wusa, msiexec, dism adding or removing a package, a capability or a feature - that is
    # not told /norestart in the same command: without it such an installer restarts the server by itself when a
    # package asks for it.  The script is read with the PowerShell parser, never run, and its comments are not
    # looked at.  What a script puts together while it runs (a command made of pieces of text, the arguments of an
    # installer kept in a variable) is not read: an installer whose arguments are not in its command is refused.
    # Nothing found = an empty list.
    param([string]$Text)
    $found = @()
    $tokens = $null; $faults = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$tokens, [ref]$faults)
    foreach ($fault in @($faults | Select-Object -First 3)) { $found += ('line {0}: not valid PowerShell - {1}' -f $fault.Extent.StartLineNumber, $fault.Message) }
    $said = @{}
    foreach ($cmd in @($ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true))) {
        $at = $cmd.Extent.StartLineNumber
        $name = [string]$cmd.GetCommandName()
        # called with & and a path that holds a variable: the path as it is written
        if (-not $name -and $cmd.CommandElements.Count -gt 0) { $name = ([string]$cmd.CommandElements[0].Extent.Text).Trim('"', "'") }
        if (-not $name) { continue }
        $leaf = (($name -split '[\\/]')[-1]) -replace '(?i)\.exe$', ''
        if ($script:TaskRestartCommands -contains $leaf) { $said[$at] = $true; $found += ('line {0}: {1} restarts or shuts down the server' -f $at, $name); continue }
        if ($said.ContainsKey($at)) { continue }
        $whole = [string]$cmd.Extent.Text
        if ($script:TaskMethodCallers -contains $leaf -and @($cmd.CommandElements | Where-Object { ([string]$_.Extent.Text).Trim('"', "'") -eq 'Reboot' }).Count -gt 0) {
            $said[$at] = $true; $found += ('line {0}: {1} with Reboot restarts the server' -f $at, $leaf); continue
        }
        $installer = ''
        if (@('wusa', 'msiexec', 'dism') -contains $leaf) { $installer = $leaf.ToLower() }
        elseif ($script:TaskProgramStarters -contains $leaf) { $named = [regex]::Match($whole, '(?i)(?<![\w-])(wusa|msiexec|dism)(\.exe)?(?![\w-])'); if ($named.Success) { $installer = $named.Groups[1].Value.ToLower() } }
        if ($installer -eq 'dism' -and $whole -notmatch '(?i)[/-]((add|remove)-(package|capability)|(enable|disable)-feature)') { $installer = '' }   # dism reading or repairing asks for no restart
        if (-not $installer -or $whole -match '(?i)/norestart') { continue }
        if ($installer -eq 'msiexec' -and $whole -match '(?i)(?<![\w])REBOOT\s*=\s*["'']?R') { continue }   # REBOOT=ReallySuppress
        $said[$at] = $true; $found += ('line {0}: {1} without /norestart restarts the server by itself when a package asks for it' -f $at, $installer)
    }
    foreach ($call in @($ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.InvokeMemberExpressionAst] }, $true))) {
        $at = $call.Member.Extent.StartLineNumber
        if ($said.ContainsKey($at) -or [string]$call.Member.Extent.Text -ne 'InvokeMethod') { continue }
        if (@($call.Arguments | Where-Object { $_ -and ([string]$_.Extent.Text).Trim('"', "'") -eq 'Reboot' }).Count -gt 0) { $said[$at] = $true; $found += ('line {0}: a call of Reboot restarts the server' -f $at) }
    }
    $words = '(?i)(?<![\w-])(Restart-Computer|Stop-Computer|(ps)?shutdown(\.exe)?|Win32Shutdown|InitiateSystemShutdown(Ex)?|ExitWindowsEx|/forcerestart)(?![\w-])'
    $before = $null
    $all = @($tokens)
    for ($i = 0; $i -lt $all.Count; $i++) {
        $tok = $all[$i]
        $kind = [string]$tok.Kind
        if ($kind -eq 'Comment') { continue }
        $at = $tok.Extent.StartLineNumber
        if (-not $said.ContainsKey($at)) {
            $m = [regex]::Match([string]$tok.Text, $words)
            if ($m.Success) { $said[$at] = $true; $found += ('line {0}: "{1}" restarts or shuts down the server' -f $at, $m.Value) }
            elseif ($before -eq 'Dot' -and [string]$tok.Text -eq 'Reboot') { $said[$at] = $true; $found += ('line {0}: a call of Reboot restarts the server' -f $at) }
            elseif ($kind -eq 'Parameter' -and $script:TaskRestartSwitches -contains [string]$tok.ParameterName) {
                $off = ($tok.UsedColon -and ($i + 1) -lt $all.Count -and [string]$all[$i + 1].Text -eq '$false')
                if (-not $off) { $said[$at] = $true; $found += ('line {0}: -{1} restarts the server' -f $at, $tok.ParameterName) }
            }
        }
        $before = $kind
    }
    return $found
}

function Get-TaskScript {
    # A task's script as it is in the toolkit's tasks\ folder (Get-TaskScriptFile).
    param($Task)
    return (Get-TaskScriptFile -File (Join-Path (Join-Path $script:RootFolder 'tasks') ([string]$Task.Script)))
}

function Get-TaskScriptFile {
    # A script under the toolkit's tasks\ folder: Path, Found, Text, Sha256 (of the text as a server gets it), Version
    # (the script's own "...Version = 'n'" line), Signature (in words) and Problems - why it may not be deployed: not
    # there, not valid, a restart in it, or changed after it was signed.  Read again when the file changes.
    param([string]$File)
    $path = $File
    $out = [pscustomobject]@{ Path = $path; Found = $false; Text = ''; Sha256 = ''; Version = ''; Signature = ''; Problems = @() }
    if (-not (Test-Path -LiteralPath $path)) { $out.Problems = @("the script is not in the toolkit's tasks folder: $path"); return $out }
    $item = Get-Item -LiteralPath $path
    $stamp = '{0}|{1}' -f $item.LastWriteTimeUtc.Ticks, $item.Length
    $hit = $script:TaskScriptCache[$path]
    if ($hit -and $hit.Stamp -eq $stamp) { return $hit.Value }
    $out.Found = $true
    $out.Text = [System.IO.File]::ReadAllText($path)
    $out.Sha256 = Get-TextSha256 -Text $out.Text
    $m = [regex]::Match($out.Text, '(?m)^\$\w*Version\s*=\s*''([0-9][0-9A-Za-z.\-]*)''')
    if ($m.Success) { $out.Version = $m.Groups[1].Value }
    $problems = @(Find-TaskRestartCommands -Text $out.Text)
    $words = 'not signed'
    try {
        $sig = Get-AuthenticodeSignature -LiteralPath $path -ErrorAction Stop
        switch ([string]$sig.Status) {
            'NotSigned'    { $words = 'not signed' }
            'Valid'        { $words = 'signed, valid' }
            'HashMismatch' { $words = 'CHANGED after it was signed'; $problems += 'the script was changed after it was signed: its signature does not fit it any more' }
            default        { $words = 'signed, ' + [string]$sig.Status }
        }
    } catch { $words = 'signature not read' }
    $out.Signature = $words; $out.Problems = $problems
    $script:TaskScriptCache[$path] = @{ Stamp = $stamp; Value = $out }
    return $out
}

# ---------------------------------------------------------------------
#  RUNS ON THE SERVER, read-only: the toolkit's tasks as they are there.
#  Lines, not objects (remoting flattens):
#    Tasks : one line for each task asked about (TaskLineColumns) - the
#            scheduled task, the SHA256 of the script, of config.json and
#            of what the task starts, and what deployed.txt says was put
#            there.  And one for every '<task>-<n>' found there that was
#            not asked about: the task of a destination the list no longer
#            holds, or no longer gives this server
#    State : 'task|name|value' - the script's own state.json (what it
#            sends by, since when, how much) and, as Config.<name>, where
#            config.json sends to
#    Logs  : one line for each event log the script reads (TaskLogColumns)
#    Notes : 'task|line' - the last warnings of the script's own log; of
#            a task that runs at a time, the end of its run.log
#    Others: the names of what else is in the toolkit's folder of tasks
#  A task that runs at a time (82-Commands-TimedTasks.ps1) tells in State
#  how its last run went, as Config.Schedule when it is to run, and as
#  Payload whether the script it runs is the one its configuration names.
# ---------------------------------------------------------------------
$script:RemoteTaskCheckScript = {
    param([string]$Staging, [string]$TaskFolder, [string[]]$TaskIds)
    $elevated = $false
    try { $elevated = ([System.Security.Principal.WindowsPrincipal][System.Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator) } catch { }
    $taskLines = @(); $stateLines = @(); $logLines = @(); $noteLines = @(); $problems = @()
    $clean = { param($Value) (([string]$Value) -replace '[\r\n|]+', ' ').Trim() }
    $textSha = {
        param([string]$Plain)
        $algo = [System.Security.Cryptography.SHA256]::Create()
        try { ([System.BitConverter]::ToString($algo.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Plain))) -replace '-', '') } finally { $algo.Dispose() }
    }
    # The tasks asked about, and any further task of one of them that is here: '<id>-<n>', by its scheduled task or
    # by its folder.  Such a one is told of only where its task or its files are there.
    $asked = @($TaskIds | Where-Object { $_ })
    $ids = @($asked)
    $registered = @()
    try { $registered = @(Get-ScheduledTask -TaskPath $TaskFolder -ErrorAction Stop) } catch { }
    $there = @($registered | ForEach-Object { [string]$_.TaskName })
    try { $there += @(Get-ChildItem -LiteralPath ($Staging.TrimEnd('\') + '\tasks') -Directory -Force -ErrorAction Stop | ForEach-Object { $_.Name }) } catch { }
    foreach ($name in $there) { if ($name -match '^(.+)-\d+$' -and $asked -contains $Matches[1] -and $ids -notcontains $name) { $ids += $name } }
    foreach ($taskId in $ids) {
        $folder = $Staging.TrimEnd('\') + '\tasks\' + $taskId
        $found = @($registered | Where-Object { $_.TaskName -eq $taskId })[0]
        $taskState = ''; $lastRun = ''; $lastResult = ''; $runAs = ''; $actionSha = ''
        if ($found) {
            $taskState = [string]$found.State
            try {
                $info = Get-ScheduledTaskInfo -InputObject $found -ErrorAction Stop
                if ($info.LastRunTime -and ([datetime]$info.LastRunTime).Year -gt 2000) { $lastRun = ([datetime]$info.LastRunTime).ToString('yyyy-MM-dd HH:mm:ss') }
                $lastResult = [string]$info.LastTaskResult
            } catch { }
            $runAs = [string]$found.Principal.UserId
            $first = @($found.Actions)[0]
            if ($first) { $actionSha = & $textSha ([string]$first.Execute + ' ' + [string]$first.Arguments) }
        }
        $hasFolder = $false; $scriptSha = ''; $configSha = ''; $deployed = @{}; $age = ''
        # a folder that holds nothing, or a log and no more, is no deployment: the files of the task are not there
        try { $hasFolder = (Test-Path -LiteralPath $folder -PathType Container) -and (@(Get-ChildItem -LiteralPath $folder -File -Force -ErrorAction Stop | Where-Object { $_.Extension -ne '.log' }).Count -gt 0) } catch { }
        if ($hasFolder) {
            try {
                $record = Join-Path $folder 'deployed.txt'
                if (Test-Path -LiteralPath $record) {
                    foreach ($line in @(Get-Content -LiteralPath $record -ErrorAction Stop)) { $at = $line.IndexOf('='); if ($at -gt 0) { $deployed[$line.Substring(0, $at)] = $line.Substring($at + 1) } }
                }
                $scriptName = [string]$deployed['Script']
                if (-not $scriptName) { $any = @(Get-ChildItem -LiteralPath $folder -Filter '*.ps1' -File -ErrorAction SilentlyContinue)[0]; if ($any) { $scriptName = $any.Name } }
                if ($scriptName -and (Test-Path -LiteralPath (Join-Path $folder $scriptName))) { $scriptSha = (Get-FileHash -LiteralPath (Join-Path $folder $scriptName) -Algorithm SHA256 -ErrorAction Stop).Hash }
                $configPath = Join-Path $folder 'config.json'
                if (Test-Path -LiteralPath $configPath) {
                    $configSha = (Get-FileHash -LiteralPath $configPath -Algorithm SHA256 -ErrorAction Stop).Hash
                    $conf = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($configPath))
                    if ($conf.PSObject.Properties['Server']) {
                        foreach ($key in 'Server', 'Port', 'Protocol', 'UdpFallback', 'UdpPort', 'Format', 'Body') { $stateLines += ('{0}|Config.{1}|{2}' -f $taskId, $key, (& $clean $conf.$key)) }
                        $stateLines += ('{0}|Config.Logs|{1}' -f $taskId, @($conf.Logs).Count)
                    }
                    # a task that runs at a time: when it runs, and - where it runs a script of its own - whether that
                    # script is still the one its configuration names
                    if ($conf.PSObject.Properties['Schedule']) { $stateLines += ('{0}|Config.Schedule|{1}' -f $taskId, (& $clean $conf.Schedule)) }
                    if ($conf.PSObject.Properties['ScriptFile'] -and [string]$conf.ScriptFile) {
                        $payload = Join-Path $folder ([string]$conf.ScriptFile)
                        $same = 'missing'
                        if (Test-Path -LiteralPath $payload) { $same = $(if ((Get-FileHash -LiteralPath $payload -Algorithm SHA256 -ErrorAction Stop).Hash -eq [string]$conf.ScriptSha256) { 'ok' } else { 'changed' }) }
                        $stateLines += ('{0}|Payload|{1}' -f $taskId, $same)
                    }
                }
                $statePath = Join-Path $folder 'state.json'
                if (Test-Path -LiteralPath $statePath) {
                    $age = [string][int]((Get-Date) - (Get-Item -LiteralPath $statePath).LastWriteTime).TotalSeconds
                    $told = $null
                    # the script replaces the file as it writes it: a read that meets that moment is tried once more
                    for ($try = 0; $try -lt 2 -and -not $told; $try++) { try { $told = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($statePath)) } catch { Start-Sleep -Milliseconds 300 } }
                    if ($told) {
                        foreach ($key in 'Version', 'Started', 'Updated', 'Server', 'Protocol', 'Transport', 'Since', 'LastSentAt', 'Sent', 'Skipped', 'Truncated', 'Heartbeats', 'LastError', 'LastErrorAt') { $stateLines += ('{0}|{1}|{2}' -f $taskId, $key, (& $clean $told.$key)) }
                        # what a task that runs at a time tells of its last run: only what its state holds
                        foreach ($key in 'Kind', 'Task', 'Phase', 'Ended', 'Seconds', 'ExitCode', 'TimedOut', 'OutputLines', 'Runs', 'LastOkAt', 'Collectors', 'Answered', 'Failed', 'FailedNames', 'ResultsAt', 'ResultsBytes') {
                            if ($told.PSObject.Properties[$key]) { $stateLines += ('{0}|{1}|{2}' -f $taskId, $key, (& $clean $told.$key)) }
                        }
                        foreach ($l in @($told.Logs)) { if ($l) { $logLines += ((@($taskId, $l.Name, $l.State, $l.LastId, $l.Sent, $l.Skipped, $l.GapRecords, $l.GapAt, $l.LastEventAt, $l.Behind, $l.Note) | ForEach-Object { & $clean $_ }) -join '|') } }
                    } else { $problems += ('{0}: state.json could not be read' -f $taskId) }
                }
                $logPath = Join-Path $folder 'sender.log'
                if (Test-Path -LiteralPath $logPath) {
                    foreach ($line in @(Get-Content -LiteralPath $logPath -Tail 200 -ErrorAction SilentlyContinue | Where-Object { $_ -match '\[(WARN|ERROR)\]' } | Select-Object -Last 5)) { $noteLines += ('{0}|{1}' -f $taskId, (& $clean $line)) }
                }
                # a task that runs at a time keeps run.log: its end, as it is written - the lines a run wrote are set in
                $runLog = Join-Path $folder 'run.log'
                if (Test-Path -LiteralPath $runLog) {
                    foreach ($line in @(Get-Content -LiteralPath $runLog -Tail 30 -Encoding UTF8 -ErrorAction SilentlyContinue)) { if (([string]$line).Trim()) { $noteLines += ('{0}|{1}' -f $taskId, (([string]$line) -replace '[\r\n|]+', ' ').TrimEnd()) } }
                }
            } catch { $problems += ('{0}: {1}' -f $taskId, $_.Exception.Message) }
        }
        if (-not $found -and -not $hasFolder -and $asked -notcontains $taskId) { continue }
        $taskLines += ((@($taskId, [int][bool]$found, $taskState, $lastRun, $lastResult, $runAs, [int]$hasFolder, $scriptSha, $configSha, $actionSha, $deployed['Version'], $deployed['DeployedAt'], $deployed['DeployedBy'],
                    $deployed['ScriptSha256'], $deployed['ConfigSha256'], $deployed['ActionSha256'], $age) | ForEach-Object { & $clean $_ }) -join '|')
    }
    # what else is in the toolkit's folder of tasks, by a scheduled task or by a folder: a task that is not in the list
    $others = @($there | Where-Object { $_ -and $ids -notcontains $_ } | Select-Object -Unique)
    return [pscustomobject]@{ Computer = $env:COMPUTERNAME; Elevated = $elevated; Now = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); Tasks = $taskLines; State = $stateLines; Logs = $logLines; Notes = $noteLines; Errors = $problems
        Others = $others }
}

# ---------------------------------------------------------------------
#  RUNS ON THE SERVER - a CHANGE: puts a task there and starts it.
#  The staging folder is made ready first (RemoteStagingScript, handed in
#  as text: administrators and SYSTEM only).  The task of an earlier
#  deployment is stopped, so its copy of the script ends; the script and
#  config.json are written and read back; the task is registered as
#  SYSTEM, at every start of the server and again every five minutes (a
#  copy already running is left alone, one that ended is started again);
#  deployed.txt records what was put there.  state.json stays: the script
#  goes on where the earlier one stopped.  Recorded as Application event
#  950 and in change-log.txt.
#  A task that runs at a time and ends (-Schedule: 'daily <HH:mm> <spread>
#  <limit>', 'every <minutes> <limit>' or 'start <limit>', the numbers in
#  minutes) gets that trigger in their place, no restart after a run that
#  failed, and a limit to how long a run may go on (0 = none); it is run
#  once at the deployment.  A file its script runs in its turn
#  (-ExtraNames, -ExtraTexts) is written and read back with the script.
# ---------------------------------------------------------------------
$script:RemoteTaskDeployScript = {
    param([string]$Staging, [string]$StagingScript, [string]$TaskFolder, [string]$TaskId, [string]$TaskTitle, [string]$ScriptName, [string]$ScriptText, [string]$ConfigJson, [string]$Version,
          [string]$Operator, [string]$ChangeText, [int]$WaitSeconds = 25, [string]$Schedule = '', [string[]]$ExtraNames = @(), [string[]]$ExtraTexts = @())
    $ErrorActionPreference = 'Stop'
    $steps = @(); $ok = $false; $message = ''
    $root = $Staging.TrimEnd('\')
    $folder = $root + '\tasks\' + $TaskId
    $textSha = {
        param([string]$Plain)
        $algo = [System.Security.Cryptography.SHA256]::Create()
        try { ([System.BitConverter]::ToString($algo.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Plain))) -replace '-', '') } finally { $algo.Dispose() }
    }
    $note = {
        param([string]$Step, [string]$Level)
        $line = '{0} | scheduled task | {1} ({2}) deployed | change {3} | by {4} | {5}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $TaskTitle, $Version, $ChangeText, $Operator, ($Step -replace '[\r\n|]+', ' ')
        try { Add-Content -LiteralPath ($root + '\change-log.txt') -Value $line -Encoding UTF8 -ErrorAction Stop } catch { }
        try {
            if (-not [System.Diagnostics.EventLog]::SourceExists('OfflinePatcher')) { New-EventLog -LogName Application -Source 'OfflinePatcher' -ErrorAction Stop }
            Write-EventLog -LogName Application -Source 'OfflinePatcher' -EventId 950 -EntryType $Level -Message ('WinRM Toolkit scheduled task on {0}: {1}' -f $env:COMPUTERNAME, $line) -ErrorAction Stop
        } catch { }
    }
    try {
        if ($folder.Contains("'")) { throw "the folder $folder has a quote in its name" }
        $steps += [string](& ([scriptblock]::Create($StagingScript)) $Staging)
        $earlier = @(Get-ScheduledTask -TaskPath $TaskFolder -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -eq $TaskId })[0]
        if ($earlier) {
            try { Stop-ScheduledTask -TaskPath $TaskFolder -TaskName $TaskId -ErrorAction Stop } catch { }
            for ($i = 0; $i -lt 40; $i++) {
                $now = @(Get-ScheduledTask -TaskPath $TaskFolder -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -eq $TaskId })[0]
                if (-not $now -or [string]$now.State -ne 'Running') { break }
                Start-Sleep -Milliseconds 500
            }
            $steps += 'the task of the earlier deployment was stopped'
        }
        if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
        $utf8 = New-Object System.Text.UTF8Encoding($false)
        $scriptPath = $folder + '\' + $ScriptName
        $configPath = $folder + '\config.json'
        [System.IO.File]::WriteAllText($scriptPath, $ScriptText, $utf8)
        [System.IO.File]::WriteAllText($configPath, $ConfigJson, $utf8)
        $scriptSha = (Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256).Hash
        $configSha = (Get-FileHash -LiteralPath $configPath -Algorithm SHA256).Hash
        if ($scriptSha -ne (& $textSha $ScriptText) -or $configSha -ne (& $textSha $ConfigJson)) { throw 'the files read back from the server are not what was sent' }
        $steps += ('{0} and config.json written and read back' -f $ScriptName)
        for ($i = 0; $i -lt @($ExtraNames).Count; $i++) {
            $extraName = [string]$ExtraNames[$i]
            if (-not $extraName -or $extraName -match '[\\/:*?"<>|'']') { throw ('a file of the task has a name that cannot be used: {0}' -f $extraName) }
            $extraPath = $folder + '\' + $extraName
            [System.IO.File]::WriteAllText($extraPath, [string]$ExtraTexts[$i], $utf8)
            if ((Get-FileHash -LiteralPath $extraPath -Algorithm SHA256).Hash -ne (& $textSha ([string]$ExtraTexts[$i]))) { throw ('{0} read back from the server is not what was sent' -f $extraName) }
            $steps += ('{0} written and read back' -f $extraName)
        }
        $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $command = '& ([scriptblock]::Create([System.IO.File]::ReadAllText(''' + $scriptPath + '''))) -ConfigPath ''' + $configPath + ''''
        $arguments = '-NoProfile -NonInteractive -Command "' + $command + '"'
        $taskAction = New-ScheduledTaskAction -Execute $ps -Argument $arguments
        $principal = New-ScheduledTaskPrincipal -UserId 'NT AUTHORITY\SYSTEM' -LogonType ServiceAccount -RunLevel Highest
        # no time limit: the script runs until the server stops.  Restart on failure is the task's, not the server's.
        $taskSettings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit ([timespan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
        $plan = @(([string]$Schedule).Trim() -split '\s+' | Where-Object { $_ })
        $timed = ($plan.Count -gt 1)
        $every = 5
        if ($timed) {
            # A run that failed is not started again, and a run has a limit.  A script that runs one of its own in its
            # turn ends that at the limit itself and records it: Windows ends the task five minutes later.
            $limit = 0
            $null = [int]::TryParse([string]$plan[-1], [ref]$limit)
            $span = [timespan]::Zero
            if ($limit -gt 0) { $span = New-TimeSpan -Minutes $(if (@($ExtraNames).Count -gt 0) { $limit + 5 } else { $limit }) }
            $taskSettings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit $span -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
            if ($plan[0] -eq 'every') { $every = [math]::Max(1, [int]$plan[1]) }
        }
        $description = ('{0} ({1}) - put here by the WinRM Toolkit, {2}, change {3}' -f $TaskTitle, $Version, $Operator, $ChangeText)
        if ($description.Length -gt 900) { $description = $description.Substring(0, 900) }
        $atStart = New-ScheduledTaskTrigger -AtStartup
        # A task that runs at a time gets no start that lies before its registration: it is a task that starts when a
        # start was missed, and the run it is owed now is the one this deployment starts itself.  "Every n minutes"
        # counts from midnight, so the runs stay on the same minutes of the clock.
        $from = (Get-Date).Date
        if ($timed) { while ($from -le (Get-Date)) { $from = $from.AddMinutes($every) } }
        $registered = $false
        # "again every five minutes, for good" is written without a duration from Windows Server 2016 on, and with the
        # longest duration there is before it
        foreach ($form in 'none', 'longest') {
            if ($registered) { break }
            try {
                if ($form -eq 'none') { $again = New-ScheduledTaskTrigger -Once -At $from -RepetitionInterval (New-TimeSpan -Minutes $every) }
                else { $again = New-ScheduledTaskTrigger -Once -At $from -RepetitionInterval (New-TimeSpan -Minutes $every) -RepetitionDuration ([timespan]::MaxValue) }
                $triggers = @($atStart, $again)
                if ($timed) {
                    switch ([string]$plan[0]) {
                        'daily' {
                            $daily = [datetime]::Today.Add([timespan]::Parse([string]$plan[1]))
                            if ($daily -le (Get-Date)) { $daily = $daily.AddDays(1) }   # today's time of day is past: from tomorrow's on
                            if ([int]$plan[2] -gt 0) { $triggers = @(New-ScheduledTaskTrigger -Daily -At $daily -RandomDelay (New-TimeSpan -Minutes ([int]$plan[2]))) }
                            else { $triggers = @(New-ScheduledTaskTrigger -Daily -At $daily) }
                        }
                        'every' { $triggers = @($again) }
                        'start' { $triggers = @($atStart) }
                        default { throw ('the schedule of the task is not known: {0}' -f $Schedule) }
                    }
                }
                Register-ScheduledTask -TaskName $TaskId -TaskPath $TaskFolder -Action $taskAction -Principal $principal -Trigger $triggers -Settings $taskSettings -Description $description -Force | Out-Null
                $registered = $true
            } catch { if ($form -eq 'longest') { throw } }
        }
        $steps += ('task {0}{1} registered as SYSTEM' -f $TaskFolder, $TaskId)
        $record = @("Task=$TaskId", "Script=$ScriptName", "Version=$Version", "ScriptSha256=$scriptSha", "ConfigSha256=$configSha", ('ActionSha256=' + (& $textSha ($ps + ' ' + $arguments))),
            ('DeployedAt=' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')), "DeployedBy=$Operator", "Change=$ChangeText")
        Set-Content -LiteralPath ($folder + '\deployed.txt') -Value $record -Encoding UTF8
        $startedAt = Get-Date
        Start-ScheduledTask -TaskPath $TaskFolder -TaskName $TaskId
        # the script writes state.json at the end of its first pass: that is the sign that it runs
        $statePath = $folder + '\state.json'
        $alive = $false
        for ($i = 0; $i -lt ($WaitSeconds * 2) -and -not $alive; $i++) {
            Start-Sleep -Milliseconds 500
            if ((Test-Path -LiteralPath $statePath) -and (Get-Item -LiteralPath $statePath).LastWriteTime -ge $startedAt.AddSeconds(-1)) { $alive = $true }
        }
        if (-not $alive) {
            $now = @(Get-ScheduledTask -TaskPath $TaskFolder -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -eq $TaskId })[0]
            $last = ''
            try { $last = [string](Get-ScheduledTaskInfo -InputObject $now -ErrorAction Stop).LastTaskResult } catch { }
            $tail = ''
            try { $tail = [string](@(Get-Content -LiteralPath ($folder + $(if ($timed) { '\run.log' } else { '\sender.log' })) -Tail 1 -ErrorAction Stop)[0]) } catch { }
            throw ('the task was started, and its script wrote no state within {3} s (task {0}, last result {1}){2}' -f [string]$now.State, $last, $(if ($tail) { ' - its log ends: ' + $tail } else { '' }), $WaitSeconds)
        }
        $transport = ''
        try { $transport = [string](ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($statePath))).Transport } catch { }
        $message = 'deployed and running'
        if ($timed) { $message = 'deployed, and its first run has started' }
        if ($transport) { $message += '; ' + $(if ($transport -eq 'not connected') { 'not connected to the syslog server yet' } else { 'sending by ' + $transport }) }
        $ok = $true
    } catch {
        $message = 'not deployed: ' + $_.Exception.Message
    }
    & $note $message $(if ($ok) { 'Information' } else { 'Warning' })
    return [pscustomobject]@{ Computer = $env:COMPUTERNAME; Kind = 'deploy'; TaskId = $TaskId; Success = $ok; Message = $message; Steps = $steps }
}

# ---------------------------------------------------------------------
#  RUNS ON THE SERVER - a CHANGE: start, stop or remove a task.
#    start   the task is enabled and started.  Of a task that runs at a
#            time and ends (-Timed) a run is started: it may be over
#            again two seconds later
#    stop    the task is stopped and disabled (left enabled, it would be
#            started again within five minutes); its files and its place
#            in the event logs stay
#    remove  the task is stopped and unregistered, its folder under the
#            staging folder goes, and the task folder when it is empty
#  Recorded as Application event 950 and in change-log.txt.
# ---------------------------------------------------------------------
$script:RemoteTaskControlScript = {
    param([string]$Staging, [string]$TaskFolder, [string]$TaskId, [string]$TaskTitle, [string]$Mode, [string]$Operator, [string]$ChangeText, [string]$Timed = '')
    $ErrorActionPreference = 'Stop'
    $root = $Staging.TrimEnd('\')
    $folder = $root + '\tasks\' + $TaskId
    $ok = $false; $message = ''
    $find = { @(Get-ScheduledTask -TaskPath $TaskFolder -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -eq $TaskId })[0] }
    $stop = {
        try { Stop-ScheduledTask -TaskPath $TaskFolder -TaskName $TaskId -ErrorAction Stop } catch { }
        for ($i = 0; $i -lt 40; $i++) { $now = & $find; if (-not $now -or [string]$now.State -ne 'Running') { break }; Start-Sleep -Milliseconds 500 }
    }
    try {
        $found = & $find
        switch ($Mode) {
            'start' {
                if (-not $found) { throw 'the task is not on this server' }
                if ([string]$found.State -eq 'Disabled') { Enable-ScheduledTask -TaskPath $TaskFolder -TaskName $TaskId | Out-Null }
                Start-ScheduledTask -TaskPath $TaskFolder -TaskName $TaskId
                Start-Sleep -Seconds 2
                $now = & $find
                $message = 'enabled and started (the task is ' + [string]$now.State + ')'
                $ok = ([string]$now.State -eq 'Running')
                if ($Timed) { $ok = $true; $message = 'enabled, and a run started (the task is ' + [string]$now.State + ' two seconds later)' }
                elseif (-not $ok) { $message = 'started, and the task is ' + [string]$now.State + ' two seconds later' }
            }
            'stop' {
                if (-not $found) { throw 'the task is not on this server' }
                & $stop
                Disable-ScheduledTask -TaskPath $TaskFolder -TaskName $TaskId | Out-Null
                $now = & $find
                $ok = ([string]$now.State -eq 'Disabled')
                $message = 'stopped and disabled (the task is ' + [string]$now.State + ')'
            }
            'remove' {
                $did = @()
                if ($found) { & $stop; Unregister-ScheduledTask -TaskPath $TaskFolder -TaskName $TaskId -Confirm:$false; $did += 'the task unregistered' }
                if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse -Force; $did += 'its folder removed' }
                $parent = $root + '\tasks'
                if ((Test-Path -LiteralPath $parent) -and @(Get-ChildItem -LiteralPath $parent -Force).Count -eq 0) { Remove-Item -LiteralPath $parent -Force }
                try {
                    $service = New-Object -ComObject Schedule.Service
                    $service.Connect()
                    $own = $service.GetFolder($TaskFolder.TrimEnd('\'))
                    if ($own.GetTasks(1).Count -eq 0 -and $own.GetFolders(0).Count -eq 0) { $service.GetFolder('\').DeleteFolder($TaskFolder.Trim('\'), 0) }
                } catch { }
                $ok = (-not (& $find) -and -not (Test-Path -LiteralPath $folder))
                $message = $(if ($did.Count -gt 0) { $did -join ', ' } else { 'nothing of the task was on this server' })
            }
            default { throw "unknown mode '$Mode'" }
        }
    } catch { $ok = $false; $message = ('not done ({0}): {1}' -f $Mode, $_.Exception.Message) }
    $line = '{0} | scheduled task | {1}: {2} | change {3} | by {4} | {5}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $TaskTitle, $Mode, $ChangeText, $Operator, ($message -replace '[\r\n|]+', ' ')
    if (Test-Path -LiteralPath $root) { try { Add-Content -LiteralPath ($root + '\change-log.txt') -Value $line -Encoding UTF8 -ErrorAction Stop } catch { } }
    try {
        if (-not [System.Diagnostics.EventLog]::SourceExists('OfflinePatcher')) { New-EventLog -LogName Application -Source 'OfflinePatcher' -ErrorAction Stop }
        Write-EventLog -LogName Application -Source 'OfflinePatcher' -EventId 950 -EntryType $(if ($ok) { 'Information' } else { 'Warning' }) -Message ('WinRM Toolkit scheduled task on {0}: {1}' -f $env:COMPUTERNAME, $line) -ErrorAction Stop
    } catch { }
    return [pscustomobject]@{ Computer = $env:COMPUTERNAME; Kind = $Mode; TaskId = $TaskId; Success = $ok; Message = $message; Steps = @() }
}

# ---------------------------------------------------------------------
#  RUNS ON THE SERVER, read-only: the task's script itself, from its text,
#  in a mode that writes nothing - Estimate (what each ticked category
#  would have sent in the last hours) or TestConnection (one connection to
#  the syslog server, nothing sent).  Nothing is put on the server.
# ---------------------------------------------------------------------
$script:RemoteTaskProbeScript = {
    param([string]$ScriptText, [string]$ConfigJson, [string]$Mode, [int]$Hours, [int]$BudgetSeconds)
    $clock = [System.Diagnostics.Stopwatch]::StartNew()
    $lines = @(); $failed = ''
    try { $lines = @(& ([scriptblock]::Create($ScriptText)) -ConfigJson $ConfigJson -Mode $Mode -Hours $Hours -BudgetSeconds $BudgetSeconds | ForEach-Object { [string]$_ }) }
    catch { $failed = [string]$_.Exception.Message }
    return [pscustomobject]@{ Computer = $env:COMPUTERNAME; Mode = $Mode; Lines = $lines; Failed = $failed; Hours = $Hours; Seconds = [math]::Round($clock.Elapsed.TotalSeconds, 1) }
}

# ---------------------------------------------------------------------
#  WHAT A SERVER'S ANSWER MEANS
# ---------------------------------------------------------------------
function Get-TaskResultFacts {
    # One server's answer to the check, for one task: Line (the task line as an object, or $null), Values (the state
    # by name), Logs and Notes.
    param($Result, [string]$TaskId)
    $facts = [pscustomobject]@{ Line = $null; Values = @{}; Logs = @(); Notes = @() }
    if (-not $Result -or -not $Result.Reachable) { return $facts }
    $facts.Line = @(ConvertFrom-PipeLines -Lines @($Result.Tasks) -Columns $script:TaskLineColumns | Where-Object { $_.Id -eq $TaskId })[0]
    foreach ($line in @($Result.State)) { $f = ([string]$line).Split('|', 3); if ($f.Count -eq 3 -and $f[0] -eq $TaskId) { $facts.Values[$f[1]] = $f[2] } }
    $facts.Logs = @(ConvertFrom-PipeLines -Lines @($Result.Logs) -Columns $script:TaskLogColumns | Where-Object { $_.Id -eq $TaskId })
    $facts.Notes = @(foreach ($line in @($Result.Notes)) { $f = ([string]$line).Split('|', 2); if ($f.Count -eq 2 -and $f[0] -eq $TaskId) { $f[1] } })
    return $facts
}

function Get-TaskServerVerdict {
    # Where a task stands on one server, from the server's answer to the check: State (a word), Kind ('ok' in place,
    # 'act' something to act on, 'bad' failing, 'none' not deployed, 'silent' no answer, '' not checked), Detail and
    # Facts.  -ScriptSha and -ConfigSha: what a deployment from this toolkit would put there now.
    # A server whose latest check failed is 'No answer', whatever an earlier check said (Facts keeps what it said).
    # Then 'Not read' for an answer given without administrator rights or one that does not name the task, and 'Not
    # deployed' where neither the task nor its folder is there.  After that the first of these that is true decides:
    # the files or the task are not what was deployed; stopped; not running; the script writes no state; no
    # connection; UDP in place of the connection; an older script; older settings; an event log that could not be
    # read.
    # -Timed (Task, Schedule, Taken): the task runs at a time and ends - the daily check, a task of one's own.  A
    # server whose answer does not name it was asked before the task was in the list: 'Not checked'.  What comes
    # after "stopped" is then Complete-TimedTaskVerdict (82-Commands-TimedTasks.ps1).
    param($Result, [string]$TaskId, [string]$ScriptSha = '', [string]$ConfigSha = '', $Timed = $null)
    $v = [pscustomobject]@{ State = 'Not checked'; Kind = ''; Detail = ''; Facts = $null }
    if (-not $Result) { return $v }
    if (-not $Result.Reachable) { $v.State = 'No answer'; $v.Kind = 'silent'; $v.Detail = [string]$Result.Error; return $v }
    $facts = Get-TaskResultFacts -Result $Result -TaskId $TaskId
    $v.Facts = $facts
    $line = $facts.Line
    $failed = Get-ResultFailure $Result
    if ($failed) { $v.State = 'No answer'; $v.Kind = 'silent'; $v.Detail = ('the latest check failed: {0} (the server last answered {1})' -f $failed, (Format-LastChecked $Result.Checked)); return $v }
    # a task of SYSTEM shows only to the full rights of an administrator: an answer given without them says nothing
    if ($Result.PSObject.Properties['Elevated'] -and $Result.Elevated -eq $false) {
        $v.State = 'Not read'; $v.Kind = 'act'
        $v.Detail = $(if (Test-ThisComputer -Name ([string]$Result.Computer)) { Get-UnelevatedNote -Result $Result } else { 'the account that asked is not an administrator on this server: its tasks could not be read' })
        return $v
    }
    if (-not $line -and $Timed) { $v.Detail = 'the last check did not ask about this task: tick the server and press Check'; return $v }
    if (-not $line) { $v.State = 'Not read'; $v.Kind = 'act'; $v.Detail = 'the answer of the server does not name the task: check again'; return $v }
    $present = ($line.Present -eq '1'); $hasFolder = ($line.HasFolder -eq '1')
    if (-not $present -and -not $hasFolder) { $v.State = 'Not deployed'; $v.Kind = 'none'; return $v }
    $changed = @()
    if ($present -and -not $hasFolder) { $changed += 'the task is there, its files are not' }
    elseif (-not $present) { $changed += 'the files of the task are there, the task itself is not' }
    elseif (-not $line.DeployedScriptSha) { $changed += 'no record of a deployment beside the files' }
    else {
        if ($line.ScriptSha -ne $line.DeployedScriptSha) { $changed += 'the script is not the one that was deployed' }
        if ($line.ConfigSha -ne $line.DeployedConfigSha) { $changed += 'config.json is not the one that was deployed' }
        if ($line.ActionSha -ne $line.DeployedActionSha) { $changed += 'the task does not start what was deployed' }
    }
    if ($present -and $line.RunAs -and $line.RunAs -notmatch '(?i)^(NT AUTHORITY\\)?SYSTEM$|^S-1-5-18$') { $changed += ('the task runs as {0}' -f $line.RunAs) }
    if ($changed.Count -gt 0) { $v.State = 'Changed on the server'; $v.Kind = 'bad'; $v.Detail = ($changed -join '; '); return $v }
    if ($line.TaskState -eq 'Disabled') { $v.State = 'Stopped'; $v.Kind = 'act'; $v.Detail = 'the task is disabled: Start enables and starts it'; return $v }
    if ($Timed) { return (Complete-TimedTaskVerdict -Verdict $v -Result $Result -Timed $Timed -ScriptSha $ScriptSha -ConfigSha $ConfigSha) }
    if ($line.TaskState -ne 'Running') {
        $v.State = 'Not running'; $v.Kind = 'act'
        $v.Detail = ('the task is {0}{1}; Windows starts it again within five minutes' -f $line.TaskState, $(if ($line.LastResult -and $line.LastResult -ne '0') { ', its last run ended with ' + $line.LastResult } else { '' }))
        return $v
    }
    $age = -1
    if (-not [int]::TryParse([string]$line.StateAgeSec, [ref]$age)) { $age = -1 }
    $transport = [string]$facts.Values['Transport']
    if ($age -lt 0) { $v.State = 'Not sending'; $v.Kind = 'bad'; $v.Detail = 'the task runs, and its script has written no state'; return $v }
    if ($age -gt 180) { $v.State = 'Not sending'; $v.Kind = 'bad'; $v.Detail = ('the task runs, and its script last wrote its state {0} minute(s) before the check' -f [int]($age / 60)); return $v }
    $where = '{0} by {1}' -f [string]$facts.Values['Server'], [string]$facts.Values['Protocol']
    if (-not $transport -or $transport -eq 'not connected') {
        $v.State = 'Not connected'; $v.Kind = 'bad'
        $v.Detail = ('no connection to {0}{1}; the events wait in the event logs' -f $where, $(if ($facts.Values['LastError']) { ': ' + $facts.Values['LastError'] } else { '' }))
        return $v
    }
    if ($transport -like 'udp (fallback)*') {
        $v.State = 'UDP fallback'; $v.Kind = 'act'
        $v.Detail = ('no connection to {0}{1}; sent by UDP meanwhile' -f $where, $(if ($facts.Values['LastError']) { ': ' + $facts.Values['LastError'] } else { '' }))
        return $v
    }
    if ($ScriptSha -and $line.ScriptSha -ne $ScriptSha) { $v.State = 'Outdated'; $v.Kind = 'act'; $v.Detail = ('the server has version {0} of the script, not the one in this toolkit: Deploy and start puts it there' -f $line.Version); return $v }
    if ($ConfigSha -and $line.ConfigSha -ne $ConfigSha) { $v.State = 'Settings differ'; $v.Kind = 'act'; $v.Detail = 'the server has the settings of an earlier deployment: Deploy and start puts the present ones there'; return $v }
    $unread = @($facts.Logs | Where-Object { [string]$_.State -like 'not read:*' })
    if ($unread.Count -gt 0) { $v.State = 'Log not read'; $v.Kind = 'act'; $v.Detail = ('{0}: {1}' -f $unread[0].Log, $unread[0].State); return $v }
    $v.State = 'In place'; $v.Kind = 'ok'
    $v.Detail = ('sends to {0}; {1} event(s) since {2}{3}' -f $where, $facts.Values['Sent'], $facts.Values['Started'], $(if ($facts.Values['LastSentAt']) { ', the last at ' + $facts.Values['LastSentAt'] } else { '' }))
    return $v
}

function Get-TaskStanding {
    # Where a task stands on one server, over every destination the server sends to (Get-TaskPlan): State, Kind,
    # Detail and Facts as Get-TaskServerVerdict gives them for the task of one destination, and
    #   Parts  one for each task that is meant to be on the server or that its last check found there: Destination
    #          ($null for a task whose destination is gone from the list), Name, InstanceId, Wanted, Verdict
    #   Sends  the names of the destinations the server is meant to send to
    # With one destination and no other task on the server this is that task's own verdict.  Else the first of
    # these that is true decides: no destination is for the server ('Not assigned': to act on where a task is still
    # there); a task fails; a task is missing for a destination, or one is there for a destination that is not the
    # server's ('Settings differ': Deploy and start puts both right); there is something to act on; more
    # destinations are for the server than it is given.  The detail names each destination.
    # -ConfigShas: a destination's Id -> the SHA-256 of the config.json a deployment would put there now.
    param($Result, [string]$TaskId, $Plan, $Routing, [string]$ScriptSha = '', [hashtable]$ConfigShas = @{})
    $wanted = @($Plan.Wanted)
    $parts = @()
    foreach ($d in $wanted) {
        $id = Get-TaskInstanceId -TaskId $TaskId -Destination $d
        $parts += [pscustomobject]@{ Destination = $d; Name = (Get-TaskDestinationName -Destination $d); InstanceId = $id; Wanted = $true
            Verdict = (Get-TaskServerVerdict -Result $Result -TaskId $id -ScriptSha $ScriptSha -ConfigSha ([string]$ConfigShas[[int]$d.Id])) }
    }
    $answered = [bool]($Result -and $Result.Reachable)
    if ($answered) {
        # what the server said about any other task of this kind: one of a destination that is not this server's
        $mine = @($parts | ForEach-Object { $_.InstanceId })
        foreach ($line in @($Result.Tasks)) {
            $f = ([string]$line).Split('|')
            if ($f.Count -lt 7 -or $mine -contains $f[0] -or $f[0] -notmatch ('^' + [regex]::Escape($TaskId) + '(-\d+)?$')) { continue }
            if ($f[1] -ne '1' -and $f[6] -ne '1') { continue }   # neither the task nor its files
            $v = Get-TaskServerVerdict -Result $Result -TaskId $f[0]
            $d = @($Routing.Destinations | Where-Object { [int]$_.Id -gt 0 -and (Get-TaskInstanceId -TaskId $TaskId -Destination $_) -eq $f[0] })[0]
            $name = ''
            if ($d) { $name = Get-TaskDestinationName -Destination $d }
            elseif ($v.Facts -and [string]$v.Facts.Values['Config.Server']) { $name = ('{0}:{1}' -f $v.Facts.Values['Config.Server'], $v.Facts.Values['Config.Port']) }
            else { $name = $f[0] }
            $parts += [pscustomobject]@{ Destination = $d; Name = $name; InstanceId = $f[0]; Wanted = $false; Verdict = $v }
        }
    }
    $first = $null
    if ($parts.Count -gt 0) { $first = $parts[0].Verdict } else { $first = Get-TaskServerVerdict -Result $Result -TaskId $TaskId }
    $out = [pscustomobject]@{ State = [string]$first.State; Kind = [string]$first.Kind; Detail = [string]$first.Detail; Facts = $first.Facts; Parts = $parts; Sends = @($wanted | ForEach-Object { Get-TaskDestinationName -Destination $_ }) }
    # never asked, no answer, or an answer that could not say: that is the same for every task of the server
    if (-not $answered -or $out.Kind -eq 'silent' -or ($Result.PSObject.Properties['Elevated'] -and $Result.Elevated -eq $false)) { return $out }
    $extra = @($parts | Where-Object { -not $_.Wanted })
    if ($wanted.Count -eq 0) {
        $out.State = 'Not assigned'
        if ($extra.Count -eq 0) { $out.Kind = 'none'; $out.Detail = 'no destination is for this server: Settings..., then Assign...' }
        else { $out.Kind = 'act'; $out.Detail = ('sends to {0}, and no destination is for this server any more: Remove takes the task away' -f (@($extra | ForEach-Object { $_.Name }) -join ', ')) }
        return $out
    }
    if ($wanted.Count -eq 1 -and $extra.Count -eq 0 -and @($Plan.Over).Count -eq 0 -and -not $Routing.Many) { return $out }
    $there = @($parts | Where-Object { $_.Wanted -and $_.Verdict.Kind -ne 'none' })
    $missing = @($parts | Where-Object { $_.Wanted -and $_.Verdict.Kind -eq 'none' })
    $said = @($there | ForEach-Object { $(if ([string]$_.Verdict.Detail) { '{0}: {1}' -f $_.Name, $_.Verdict.Detail } else { '{0}: {1}' -f $_.Name, $_.Verdict.State }) })
    $drift = @()
    if ($there.Count -gt 0 -or $extra.Count -gt 0) { $drift += @($missing | ForEach-Object { '{0}: not on the server yet' -f $_.Name }) }
    $capped = @($Plan.Over | ForEach-Object { [int]$_.Id })
    foreach ($p in $extra) {
        if ($p.Destination -and $capped -contains [int]$p.Destination.Id) { $drift += ('{0}: left out - a server sends to {1} at most - and its task is still there' -f $p.Name, [int]$script:TaskDestinationsPerServer) }
        else { $drift += ('{0}: not for this server any more, its task is still there' -f $p.Name) }
    }
    $worst = @($there | Where-Object { $_.Verdict.Kind -eq 'bad' })[0]
    if (-not $worst) { $worst = @($there | Where-Object { $_.Verdict.Kind -eq 'act' })[0] }
    if ($there.Count -gt 0) { $out.Facts = $there[0].Verdict.Facts }
    if ($worst -and $worst.Verdict.Kind -eq 'bad') { $out.State = [string]$worst.Verdict.State; $out.Kind = 'bad'; $out.Detail = (@($said + $drift) -join '; '); return $out }
    if ($drift.Count -gt 0) { $out.State = 'Settings differ'; $out.Kind = 'act'; $out.Detail = ((@($drift + $said) -join '; ') + ' - Deploy and start puts that right'); return $out }
    if ($worst) { $out.State = [string]$worst.Verdict.State; $out.Kind = 'act'; $out.Detail = ($said -join '; '); return $out }
    if (@($Plan.Over).Count -gt 0) {
        $out.State = 'Settings differ'; $out.Kind = 'act'
        $out.Detail = ('{0} destinations are for this server and it sends to {1} at most: {2} left out - Settings..., then Assign...' -f ($wanted.Count + @($Plan.Over).Count), [int]$script:TaskDestinationsPerServer,
            (@($Plan.Over | ForEach-Object { Get-TaskDestinationName -Destination $_ }) -join ', '))
        return $out
    }
    if ($there.Count -eq 0) { $out.State = 'Not deployed'; $out.Kind = 'none'; $out.Detail = ''; return $out }
    $out.State = 'In place'; $out.Kind = 'ok'; $out.Detail = ($said -join '; ')
    return $out
}

function Get-TaskDeployShas {
    # What a deployment from this toolkit would put on a server now, as the SHA-256 a verdict compares with: Script
    # (the task's script) and Configs - a destination's Id -> config.json as its settings make it, '' while it names
    # no syslog server.  Config: that of the first destination.
    param($Task, [object[]]$Destinations = $null)
    $facts = Get-TaskScript -Task $Task
    $list = $Destinations
    if ($null -eq $list) { $list = @(Get-TaskDestinations -TaskId $Task.Id -OrUnset) }
    $configs = @{}; $firstSha = ''; $n = 0
    foreach ($d in @($list)) {
        if (-not $d) { continue }
        $sha = ''
        if ([string]$d.Server) { $sha = Get-TextSha256 -Text (Get-TaskConfigJson -Settings $d) }
        $configs[[int]$d.Id] = $sha
        if ($n -eq 0) { $firstSha = $sha }
        $n++
    }
    return [pscustomobject]@{ Script = [string]$facts.Sha256; Config = $firstSha; Configs = $configs }
}

function Get-TaskVerdicts {
    # Server -> where the task stands on it (Get-TaskStanding), for every server of the group files, from the last
    # check of each.  The script, the destinations and who sends where are read once for all of them.  A task that
    # runs at a time has no destinations: Get-TimedTaskVerdicts (82-Commands-TimedTasks.ps1).
    param($Task)
    if (Test-TimedTask -Task $Task) { return (Get-TimedTaskVerdicts -Task $Task) }
    $routing = Get-TaskRouting -TaskId $Task.Id
    $now = Get-TaskDeployShas -Task $Task -Destinations $routing.Destinations
    $map = @{}
    foreach ($g in @($script:Groups)) {
        if (-not $g) { continue }
        foreach ($s in @($g.Servers)) {
            if ($map.ContainsKey($s)) { continue }
            $map[$s] = Get-TaskStanding -Result (Get-CollectorResult -Name 'Tasks' -Server $s) -TaskId $Task.Id -Plan (Get-TaskPlan -Server $s -Routing $routing) -Routing $routing -ScriptSha $now.Script -ConfigShas $now.Configs
        }
    }
    return $map
}

function Get-TaskGroupRows {
    # The group files, each with how many of its servers stand where: Group, Servers, 'In place', 'To act on',
    # Failing, 'Not deployed', 'No answer', 'Not checked' - and 'Sends to', the destinations its servers are meant to
    # send to (with how many servers, where they do not all send to the same).  No server is named.
    param([hashtable]$Verdicts)
    $rows = @()
    foreach ($g in @($script:Groups)) {
        if (-not $g) { continue }
        $n = @{ ok = 0; act = 0; bad = 0; none = 0; silent = 0; '' = 0 }
        $members = @($g.Servers)
        $texts = @()
        foreach ($s in $members) {
            $v = $Verdicts[$s]
            if ($v) { $n[[string]$v.Kind]++ } else { $n['']++ }
            $texts += $(if ($v -and $v.PSObject.Properties['Sends']) { (@($v.Sends) -join ' + ') } else { '' })
        }
        $sends = Get-TaskSendsSummary -Texts $texts
        $rows += [pscustomobject]@{ Group = [string]$g.Name; Servers = $members.Count; 'In place' = $n['ok']; 'To act on' = $n['act']; Failing = $n['bad']; 'Not deployed' = $n['none']; 'No answer' = $n['silent']; 'Not checked' = $n['']
            'Sends to' = $sends }
    }
    return $rows
}

function Get-TaskForwardingEvidence {
    # For the Security console (SEC-LOG-01): what the last check of the "Windows events to syslog" task says about a
    # server's Security events reaching a syslog server.  A server may send to more than one destination, each with a
    # task of its own.  A task counts where it runs, its files are those that were deployed, and it reads the
    # Security log.  Kind 'pass' = at least one such task is connected by TCP or TLS; 'warn' = such tasks send by UDP
    # only, where nothing tells whether an event arrives; '' = no evidence either way (not deployed, never checked,
    # the latest check failed, not running, not connected, or the Security log is not among what is sent).
    param([string]$Server)
    $out = [pscustomobject]@{ Kind = ''; Text = '' }
    $r = Get-CollectorResult -Name 'Tasks' -Server $Server
    if (-not (Test-ResultCurrent $r)) { return $out }
    $connected = @(); $byUdp = @()
    foreach ($line in @($r.Tasks)) {
        $id = ([string]$line).Split('|')[0]
        if ($id -notmatch '^EventsToSyslog(-\d+)?$') { continue }
        $v = Get-TaskServerVerdict -Result $r -TaskId $id
        if ([string]$v.State -notin 'In place', 'UDP fallback') { continue }
        if (@($v.Facts.Logs | Where-Object { $_.Log -eq 'Security' -and $_.State -eq 'reading' }).Count -eq 0) { continue }
        $transport = [string]$v.Facts.Values['Transport']
        if ($transport -in 'tcp', 'tls') { $connected += ('{0}, connected by {1}' -f [string]$v.Facts.Values['Server'], $transport) }
        else { $byUdp += [string]$v.Facts.Values['Server'] }
    }
    $said = 'the toolkit''s task "Windows events to syslog" runs and sends the Security log to '
    $when = Format-LastChecked $r.Checked
    if ($connected.Count -gt 0) { $out.Kind = 'pass'; $out.Text = ('{0}{1} (checked {2})' -f $said, ($connected -join ', and to '), $when) }
    elseif ($byUdp.Count -gt 0) { $out.Kind = 'warn'; $out.Text = ('{0}{1} by UDP - nothing tells whether the events arrive (checked {2})' -f $said, ($byUdp -join ' and to '), $when) }
    return $out
}

# ---------------------------------------------------------------------
#  THE ACTIONS
# ---------------------------------------------------------------------
function Invoke-TaskCheck {
    # Check: every server named says how the toolkit's tasks stand on it (collector 'Tasks', read-only) - the task of
    # every destination of the list, any other task of that kind the server has, the daily check and the tasks of
    # one's own.  A server whose daily check wrote results this toolkit has not taken in yet is then asked for them
    # (Receive-DailyCheckResults, 82-Commands-TimedTasks.ps1): read-only as well.
    param([string[]]$Servers)
    $targets = @(Remove-RemoteDisabledServers -Names @(Get-UniqueNames $Servers) -Action 'Task check')
    if ($targets.Count -eq 0) { return @() }
    $ids = @()
    foreach ($entry in @(Get-TaskCatalogue)) {
        $ids += [string]$entry.Id
        if (Test-TimedTask -Task $entry) { continue }
        foreach ($d in @(Get-TaskDestinations -TaskId $entry.Id)) { $id = Get-TaskInstanceId -TaskId $entry.Id -Destination $d; if ($ids -notcontains $id) { $ids += $id } }
    }
    $summary = {
        param($r)
        $there = @(foreach ($l in @($r.Tasks)) { $f = ([string]$l).Split('|'); if ($f.Count -gt 2 -and $f[1] -eq '1') { '{0}: {1}' -f $f[0], $f[2] } })
        if ($there.Count -eq 0) { 'no task of the toolkit' } elseif ($there.Count -eq 1) { 'task ' + $there[0] } else { '{0} tasks - {1}' -f $there.Count, ($there -join ', ') }
    }
    $answers = @(Invoke-Collector -Name 'Tasks' -ScriptBlock $script:RemoteTaskCheckScript -ComputerName $targets -ArgumentList @($script:Config.RemoteStaging, $script:TaskSchedulerFolder, $ids) -TimeoutSec 120 -Summary $summary)
    try { $null = Receive-DailyCheckResults -Servers $targets }
    catch { Write-PatchLog ('Daily check: its results were not fetched - {0}' -f (Get-ShortError $_)) 'ERROR' }
    return $answers
}

function Invoke-TaskProbe {
    # Estimate volume and Test connection for one destination: the task's script, from its text, in a mode that
    # writes nothing, on every server named (collectors 'TaskEstimate' and 'TaskTest' - with '-<n>' for destination
    # n, so what a server said about two destinations stands side by side).  -Destination: its settings; without it
    # the first of the list.  Returns the servers asked.
    param($Task, [string[]]$Servers, [ValidateSet('Estimate', 'TestConnection')][string]$Mode, [int]$Hours = 24, $Destination = $null)
    $targets = @(Remove-RemoteDisabledServers -Names @(Get-UniqueNames $Servers) -Action ('Task ' + $Mode))
    if ($targets.Count -eq 0) { return @() }
    $facts = Get-TaskScript -Task $Task
    if (@($facts.Problems).Count -gt 0) { throw ('{0} is not used: {1}' -f $Task.Script, (@($facts.Problems) -join '; ')) }
    $conf = $Destination
    if (-not $conf) { $conf = Get-TaskSettings -TaskId $Task.Id }
    $suffix = Get-TaskSuffix -Destination $conf
    if ($Mode -eq 'Estimate') {
        $json = Get-TaskConfigJson -Settings $conf -PerCategory
        $summary = { param($r) if ($r.Failed) { 'FAILED: ' + $r.Failed } else { $sum = 0; foreach ($l in @($r.Lines)) { $f = ([string]$l).Split('|'); if ($f.Count -gt 2) { $sum += [int]$f[2] } }; '{0} event(s) in the last {1} h, read in {2} s' -f $sum, $r.Hours, $r.Seconds } }
        $null = Invoke-Collector -Name ('TaskEstimate' + $suffix) -ScriptBlock $script:RemoteTaskProbeScript -ComputerName $targets -ArgumentList @($facts.Text, $json, 'Estimate', $Hours, 60) -TimeoutSec 240 -Summary $summary
    } else {
        $json = Get-TaskConfigJson -Settings $conf -NoLogs
        $summary = { param($r) if ($r.Failed) { 'FAILED: ' + $r.Failed } else { (@($r.Lines) -join '; ') } }
        $null = Invoke-Collector -Name ('TaskTest' + $suffix) -ScriptBlock $script:RemoteTaskProbeScript -ComputerName $targets -ArgumentList @($facts.Text, $json, 'TestConnection', 0, 0) -TimeoutSec 90 -Summary $summary
    }
    return $targets
}

function Invoke-TaskProbes {
    # Estimate volume and Test connection for servers that may send to different destinations: one call for each
    # destination, to the servers that send to it.  A destination there is nothing to ask about is passed over: one
    # without a ticked category for the estimate, one without a syslog server for the connection test.  Returns the
    # servers asked.
    param($Task, [string[]]$Servers, [ValidateSet('Estimate', 'TestConnection')][string]$Mode, [int]$Hours = 24)
    $routing = Get-TaskRouting -TaskId $Task.Id
    $asked = @()
    foreach ($b in @(Get-TaskBatches -Routing $routing -Servers @(Get-UniqueNames $Servers))) {
        if ($Mode -eq 'TestConnection' -and -not [string]$b.Destination.Server) { continue }
        if ($Mode -eq 'Estimate' -and @(Get-SyslogCategories -Settings $b.Destination | Where-Object { $_.Ticked }).Count -eq 0) { continue }
        $asked += @(Invoke-TaskProbe -Task $Task -Servers $b.Servers -Mode $Mode -Hours $Hours -Destination $b.Destination)
    }
    return @(Get-UniqueNames $asked)
}

function Get-TaskTestOutcome {
    # One server's connection test to one destination in a word and a sentence: Outcome 'ok', 'failed', 'no test'
    # (UDP has none), 'no answer' or '' (not tested), and Detail.  -Destination: its settings; without it the first
    # of the list.
    param([string]$Server, $Destination = $null)
    $conf = $Destination
    if (-not $conf) { $conf = Get-TaskSettings }
    $r = Get-CollectorResult -Name ('TaskTest' + (Get-TaskSuffix -Destination $conf)) -Server $Server
    if (-not $r) { return [pscustomobject]@{ Outcome = ''; Detail = '' } }
    if (-not $r.Reachable) { return [pscustomobject]@{ Outcome = 'no answer'; Detail = [string]$r.Error } }
    # the latest try got no answer: what an earlier test said does not stand for it
    $late = Get-ResultFailure $r
    if ($late) { return [pscustomobject]@{ Outcome = 'no answer'; Detail = ('the latest test got no answer: {0}' -f $late) } }
    if ([string]$r.Failed) { return [pscustomobject]@{ Outcome = 'failed'; Detail = [string]$r.Failed } }
    $outcome = 'no test'; $detail = ''
    foreach ($line in @($r.Lines)) {
        $f = ([string]$line).Split('|', 3)
        if ($f.Count -lt 3) { continue }
        if ($f[0] -eq 'OK') { $outcome = 'ok'; $detail = $f[2] }
        elseif ($f[0] -eq 'FAIL') { $outcome = 'failed'; $detail = $f[2] }
        elseif (-not $detail) { $detail = $f[2] }
    }
    return [pscustomobject]@{ Outcome = $outcome; Detail = $detail }
}

function Get-TaskChangeText {
    # One server's answer to Deploy, Start, Stop or Remove in a few words: the change log's Result and the log line.
    param($Result)
    if (-not $Result) { return 'not done - an install is running there' }
    if (-not $Result.Reachable) {
        if ($Result.PSObject.Properties['TimedOut'] -and $Result.TimedOut) { return ('no answer in time - the change MAY HAVE BEEN MADE on this server: check it (' + [string]$Result.Error + ')') }
        return ('no answer: ' + [string]$Result.Error)
    }
    $unelevated = Get-UnelevatedNote -Result $Result
    if (-not $Result.Success -and $unelevated) { return ([string]$Result.Message + ' - ' + $unelevated) }
    return [string]$Result.Message
}

function Invoke-TaskChange {
    # The remote calls of Deploy, Start, Stop and Remove, with the log and the change-log row of every server.
    # -Steps: one for each task meant - InstanceId (its name on the servers), Mode ('deploy', 'start', 'stop' or
    # 'remove'), Servers, Label (what tells it from another task of the same server; '' where the list holds one
    # destination) and, for a deployment, Destination - or Pack, what Get-TimedTaskDeploy made for a task that runs
    # at a time.  Each step is a call of its own (collector 'TaskChange', with '-<n>' for the task of destination n
    # and '-<task>' for a task that runs at a time), never cut short by "Stop waiting": only the time limit ends it.
    # A step with AfterGood goes only to the servers every step before it went well on: the others keep what the
    # step would have taken away, and their row says so.
    # Returns Server, Success, Text for each of -Servers a step was meant for: done where every one of them was.
    param($Task, [object[]]$Steps, [string[]]$Servers, $Change, [string]$Item)
    $who = Get-OperatorIdentity
    $changeText = Format-ChangeText $Change
    $summary = { param($r) [string]$r.Message }
    $told = @{}
    $timed = Test-TimedTask -Task $Task
    foreach ($step in @($Steps)) {
        if (-not $step) { continue }
        $id = [string]$step.InstanceId
        $collector = 'TaskChange' + $id.Substring(([string]$Task.Id).Length)
        if ($timed) { $collector = 'TaskChange-' + $id }
        $title = [string]$Task.Name
        if ([string]$step.Label) { $title = ('{0} -> {1}' -f $Task.Name, $step.Label) }
        $to = @($step.Servers)
        if ($step.PSObject.Properties['AfterGood'] -and $step.AfterGood) {
            $held = @()
            foreach ($s in $to) { if (@($told[$s] | Where-Object { $_ -and -not $_.Good }).Count -gt 0) { $held += $s } }
            foreach ($s in $held) {
                Write-PatchLog ('SCHEDULED TASK {0} - {1} ({2}): left as it is - the step before it did not go through on this server' -f $s, $title, $step.Mode) 'WARN'
                $told[$s] += [pscustomobject]@{ Label = [string]$step.Label; Text = 'left as it is: the deployment did not go through'; Good = $true }
            }
            $to = @($to | Where-Object { $held -notcontains $_ })
            if ($to.Count -eq 0) { continue }
        }
        if ($script:Results.ContainsKey($collector)) { foreach ($s in $to) { $script:Results[$collector].Remove($s) } }
        if ([string]$step.Mode -eq 'deploy' -and $timed) {
            $pack = $step.Pack
            $argList = @($script:Config.RemoteStaging, $script:RemoteStagingScript.ToString(), $script:TaskSchedulerFolder, $id, $title, [string]$pack.ScriptName, [string]$pack.ScriptText, [string]$pack.ConfigJson, [string]$pack.Version, $who, $changeText,
                25, [string]$pack.Schedule.Spec, [string[]]@($pack.ExtraNames), [string[]]@($pack.ExtraTexts))
            $null = Invoke-Collector -Name $collector -ScriptBlock $script:RemoteTaskDeployScript -ComputerName $to -ArgumentList $argList -TimeoutSec 240 -Summary $summary -NoStop
        } elseif ([string]$step.Mode -eq 'deploy') {
            $facts = Get-TaskScript -Task $Task
            $json = Get-TaskConfigJson -Settings $step.Destination
            $argList = @($script:Config.RemoteStaging, $script:RemoteStagingScript.ToString(), $script:TaskSchedulerFolder, $id, $title, [string]$Task.Script, $facts.Text, $json, [string]$facts.Version, $who, $changeText)
            $null = Invoke-Collector -Name $collector -ScriptBlock $script:RemoteTaskDeployScript -ComputerName $to -ArgumentList $argList -TimeoutSec 240 -Summary $summary -NoStop
        } else {
            $argList = @($script:Config.RemoteStaging, $script:TaskSchedulerFolder, $id, $title, [string]$step.Mode, $who, $changeText)
            if ($timed) { $argList += 'timed' }
            $null = Invoke-Collector -Name $collector -ScriptBlock $script:RemoteTaskControlScript -ComputerName $to -ArgumentList $argList -TimeoutSec 180 -Summary $summary -NoStop
        }
        foreach ($s in $to) {
            $r = Get-CollectorResult -Name $collector -Server $s
            $text = Get-TaskChangeText -Result $r
            $good = [bool]($r -and $r.Reachable -and $r.Success)
            Write-PatchLog ('SCHEDULED TASK {0} - {1} ({2}): {3}' -f $s, $title, $step.Mode, $text) $(if ($good) { 'OK' } else { 'ERROR' })
            if (-not $told.ContainsKey($s)) { $told[$s] = @() }
            $told[$s] += [pscustomobject]@{ Label = [string]$step.Label; Text = $text; Good = $good }
        }
    }
    $rows = @()
    foreach ($s in @($Servers)) {
        $mine = @($told[$s] | Where-Object { $_ })
        if ($mine.Count -eq 0) { continue }
        $text = [string]$mine[0].Text
        if ($mine.Count -gt 1 -or [string]$mine[0].Label) { $text = (@($mine | ForEach-Object { $(if ($_.Label) { '{0} - {1}' -f $_.Label, $_.Text } else { [string]$_.Text }) }) -join ' | ') }
        $good = (@($mine | Where-Object { -not $_.Good }).Count -eq 0)
        Write-ChangeLog -Record $Change -Server $s -Action $script:TaskChangeAction -Item $Item -Result $text
        $rows += [pscustomobject]@{ Server = $s; Success = $good; Text = $text }
    }
    return $rows
}

function Get-ServerListText {
    # Servers for a question, one on a line: the first -Max, then how many more.
    param([string[]]$Lines, [int]$Max = 25)
    $shown = @($Lines | Select-Object -First $Max)
    $text = $shown -join "`n"
    if ($Lines.Count -gt $Max) { $text += ("`n... and {0} more" -f ($Lines.Count - $Max)) }
    return $text
}

function Invoke-TaskDeploy {
    # Deploy: each server gets the task of every destination it is meant to send to (Get-TaskPlan) - the checks
    # before, the questions, the change record, the deployment, then a fresh check.  In this order: a destination is
    # for the servers, and each names a syslog server and a category; the script may be deployed (Get-TaskScript); a
    # fresh status of the servers (who answers, Trellix Solidcore); servers where Solidcore is enforcing need their
    # own Yes; each server tries one connection to each syslog server it is to send to, and those it fails on need
    # their own Yes; the change record; the confirmation naming the servers; the pre-action confirmations where the
    # Settings tab asks for them before a command that may change a server.  A task found on a server for a
    # destination that is not the server's any more is removed with the deployment, and the confirmation says so:
    # after the tasks of its destinations, and not from a server one of those did not get to.  Returns a sentence
    # for the window, '' when nothing was said.
    param($Task, [string[]]$Servers)
    $routing = Get-TaskRouting -TaskId $Task.Id
    $nameOf = { param($d) Get-TaskDestinationName -Destination $d }
    $tag = { param($d) if ($routing.Many) { '"{0}": ' -f (Get-TaskDestinationName -Destination $d) } else { '' } }
    $cats = { param([int]$n) if ($n -eq 1) { '1 category' } else { '{0} categories' -f $n } }
    $ticks = { param([int]$n) if ($n -eq 1) { 'the 1 ticked category' } else { 'the {0} ticked categories' -f $n } }
    $none = 'No destination is for the ticked servers: Settings..., then Assign...'
    $batches = @(Get-TaskBatches -Routing $routing -Servers @(Get-UniqueNames $Servers))
    if ($batches.Count -eq 0) { $null = Show-PatcherMessage -Icon 'Warning' -Text $none; return '' }
    $tickedOf = @{}
    foreach ($b in $batches) {
        if (-not [string]$b.Destination.Server) { $null = Show-PatcherMessage -Icon 'Warning' -Text ((& $tag $b.Destination) + 'Name the syslog server first: Settings...'); return '' }
    }
    foreach ($b in $batches) {
        $tickedOf[[int]$b.Destination.Id] = @(Get-SyslogCategories -Settings $b.Destination | Where-Object { $_.Ticked }).Count
        if ($tickedOf[[int]$b.Destination.Id] -eq 0) { $null = Show-PatcherMessage -Icon 'Warning' -Text ((& $tag $b.Destination) + 'No category of events is ticked: there is nothing to send. Tick what to send first: Settings...'); return '' }
    }
    $facts = Get-TaskScript -Task $Task
    if (@($facts.Problems).Count -gt 0) {
        Write-PatchLog ('Scheduled task not deployed - {0}: {1}' -f $Task.Script, (@($facts.Problems) -join '; ')) 'ERROR'
        $null = Show-PatcherMessage -Title 'Not deployed' -Icon 'Error' -Text ("tasks\{0} is not deployed:`n`n{1}" -f $Task.Script, (@($facts.Problems) -join "`n"))
        return ''
    }
    $targets = @(Remove-RemoteDisabledServers -Names @(Get-UniqueNames $Servers) -Action 'Scheduled task')
    if ($targets.Count -eq 0) { $null = Show-PatcherMessage -Icon 'Warning' -Text "Every ticked server is marked 'winrm: no' in its group file: nothing is sent to such a server."; return '' }
    $unassigned = @($targets | Where-Object { @((Get-TaskPlan -Server $_ -Routing $routing).Wanted).Count -eq 0 })
    if ($unassigned.Count -gt 0) {
        Write-PatchLog ('Scheduled task: no destination is for {0} - left out' -f ($unassigned -join ', ')) 'WARN'
        $targets = @($targets | Where-Object { $unassigned -notcontains $_ })
        if ($targets.Count -eq 0) { $null = Show-PatcherMessage -Icon 'Warning' -Text $none; return '' }
    }
    $who = Get-OperatorIdentity
    Write-PatchLog ('=== SCHEDULED TASK: deploy "{0}" ({1}) requested by {2} on {3} - checking status first ===' -f $Task.Name, $facts.Version, $who, ($targets -join ', ')) 'INFO'
    Get-ServerStatus -ComputerName $targets | Out-Null
    $who = Get-OperatorIdentity   # again: the status check may have asked for other credentials
    $targets = @(Remove-DuplicateServers $targets)
    $todo = @()
    foreach ($c in $targets) {
        $st = Get-ActionResult -Name 'Status' -Server $c   # the latest check failed = unreachable, whatever the grid still shows
        if (-not $st -or -not $st.Reachable) { Write-PatchLog "Scheduled task: $c is unreachable - left out" 'WARN'; continue }
        $todo += $c
    }
    if ($todo.Count -eq 0) { $null = Show-PatcherMessage -Icon 'Warning' -Text 'None of the ticked servers answered the status check: nothing was deployed.'; return '' }
    # Trellix Solidcore: a new script on a server where it is enforcing may be refused when the task starts.  The
    # toolkit reads the mode and never changes it: such servers are named and need their own Yes; a mode that could
    # not be read counts the same.
    $enforcing = @()
    if (Test-TrellixInUse) { $enforcing = @($todo | Where-Object { (Get-SolidcoreInfo -Status $script:ServerStatus[$_]).State -in 'enforcing', 'unknown' }) }
    if ($enforcing.Count -gt 0) {
        $list = Get-ServerListText -Lines @($enforcing | ForEach-Object { '{0}   ({1})' -f $_, (Get-SolidcoreText -Status $script:ServerStatus[$_]) })
        $a = Show-PatcherMessage -Title 'Trellix Solidcore is not in Update Mode' -Buttons 'YesNo' -Icon 'Warning' -Default 'Button2' -Text ("Trellix Solidcore on these servers is ENFORCING (or could not be read). The task's script is a file Solidcore does not know: it may refuse the script when the task starts, and nothing is sent then.`n`n{0}`n`nThe toolkit does not change the Solidcore mode. Deploy to these servers all the same? (No leaves them out; the check after the deployment shows whether the task runs.)" -f $list)
        if ($a -ne 'Yes') { $todo = @($todo | Where-Object { $enforcing -notcontains $_ }); Write-PatchLog ("$who answered $a - not deployed while Solidcore is enforcing: " + ($enforcing -join ', ')) 'WARN' }
        else { Write-PatchLog ("$who chose to deploy while Solidcore is enforcing (the script may be refused there): " + ($enforcing -join ', ')) 'WARN' }
        if ($todo.Count -eq 0) { return 'Nothing deployed.' }
    }
    # one connection from each server to each syslog server it is to send to (nothing is sent); UDP has none to try
    $failed = @()
    foreach ($b in @(Get-TaskBatches -Routing $routing -Servers $todo)) {
        if ([string]$b.Destination.Protocol -eq 'udp') { continue }
        $null = Invoke-TaskProbe -Task $Task -Servers $b.Servers -Mode 'TestConnection' -Destination $b.Destination
        foreach ($s in @($b.Servers)) {
            $o = Get-TaskTestOutcome -Server $s -Destination $b.Destination
            if ($o.Outcome -in 'failed', 'no answer') { $failed += [pscustomobject]@{ Server = $s; Destination = $b.Destination; Detail = [string]$o.Detail } }
        }
    }
    if ($failed.Count -gt 0) {
        $out = @(Get-UniqueNames @($failed | ForEach-Object { $_.Server }))
        $to = Get-TaskTargetText -Settings $failed[0].Destination
        $lines = @($failed | ForEach-Object { '{0}   ({1})' -f $_.Server, $_.Detail })
        if ($routing.Many) {
            $to = 'the syslog server named beside each'
            $lines = @($failed | ForEach-Object { '{0} -> {1}, {2}   ({3})' -f $_.Server, (& $nameOf $_.Destination), (Get-TaskTargetText -Settings $_.Destination), $_.Detail })
        }
        $withUdp = @($failed | Where-Object { $_.Destination.UdpFallback }).Count
        $after = 'the events wait in the event logs until it does'
        if ($withUdp -eq $failed.Count) { $after = 'the task sends by UDP meanwhile, and nothing tells whether that arrives' }
        elseif ($withUdp -gt 0) { $after = 'the events wait in the event logs until it does, or go by UDP meanwhile where the destination has that switch on' }
        $a = Show-PatcherMessage -Title 'The syslog server did not answer' -Buttons 'YesNo' -Icon 'Warning' -Default 'Button2' -Text ("From these servers no connection to {0} could be made:`n`n{1}`n`nDeployed all the same, the task keeps trying - {2}. Deploy to these servers all the same? (No leaves them out.)" -f $to, (Get-ServerListText -Lines $lines -Max 12), $after)
        if ($a -ne 'Yes') { $todo = @($todo | Where-Object { $out -notcontains $_ }); Write-PatchLog ("$who answered $a - not deployed where the syslog server did not answer: " + ($out -join ', ')) 'WARN' }
        else { Write-PatchLog ("$who chose to deploy although the syslog server did not answer: " + ($out -join ', ')) 'WARN' }
        if ($todo.Count -eq 0) { return 'Nothing deployed.' }
    }
    $final = @(Get-TaskBatches -Routing $routing -Servers $todo)
    # A task the last check found on a server for a destination that is not the server's any more.  A check whose
    # latest try failed says nothing (Get-ActionResult).  The servers that have such a task are asked again before
    # the question: what is removed goes by what a server says now.
    $left = {
        $map = [ordered]@{}
        foreach ($s in $todo) {
            $standing = Get-TaskStanding -Result (Get-ActionResult -Name 'Tasks' -Server $s) -TaskId $Task.Id -Plan (Get-TaskPlan -Server $s -Routing $routing) -Routing $routing
            foreach ($p in @($standing.Parts | Where-Object { -not $_.Wanted })) {
                if (-not $map.Contains([string]$p.InstanceId)) { $map[[string]$p.InstanceId] = @{ Name = [string]$p.Name; Servers = @() } }
                $map[[string]$p.InstanceId].Servers += $s
            }
        }
        $map
    }
    $gone = & $left
    $goneOn = @(Get-UniqueNames @(foreach ($id in @($gone.Keys)) { $gone[$id].Servers }))
    if ($goneOn.Count -gt 0) {
        $null = Invoke-TaskCheck -Servers $goneOn
        $gone = & $left
        $goneOn = @(Get-UniqueNames @(foreach ($id in @($gone.Keys)) { $gone[$id].Servers }))
    }
    $one = ($final.Count -eq 1 -and -not $routing.Many)
    if ($one) { $item = ('deploy "{0}" {1} -> {2}; {3}' -f $Task.Name, $facts.Version, (Get-TaskTargetText -Settings $final[0].Destination), (& $cats $tickedOf[[int]$final[0].Destination.Id])) }
    else { $item = ('deploy "{0}" {1} -> {2}' -f $Task.Name, $facts.Version, (@($final | ForEach-Object { '{0}: {1}; {2}' -f (& $nameOf $_.Destination), (Get-TaskTargetText -Settings $_.Destination), (& $cats $tickedOf[[int]$_.Destination.Id]) }) -join ' + ')) }
    if ($gone.Count -gt 0) { $item += ('; removes the task of a destination that is not the server''s any more on {0} server(s)' -f $goneOn.Count) }
    $change = Request-ChangeRecord -Action $script:TaskChangeAction -Servers $todo -Items $item
    if (-not $change) { return '' }
    $plain = ''
    if (@($final | Where-Object { [string]$_.Destination.Protocol -ne 'tls' }).Count -gt 0) { $plain = ' What is sent by tcp or udp is not encrypted.' }
    $also = ''
    if ($gone.Count -gt 0) { $also = ("`n`nOn {0} of them a task is still there for a destination that is not the server's any more ({1}): that task is removed." -f $goneOn.Count, (@($gone.Keys | ForEach-Object { $gone[$_].Name }) -join ', ')) }
    if ($one) {
        $q = ("Deploy the task ""{0}"" (version {1}) on the {2} server(s) below?`n`nIt runs there as SYSTEM, from now on and after every start of the server, and sends the events of {3} to {4}.{5}{6}`n`nServers:`n{7}" -f $Task.Name, $facts.Version, $todo.Count, (& $ticks $tickedOf[[int]$final[0].Destination.Id]), (Get-TaskTargetText -Settings $final[0].Destination), $plain, $also, (Get-ServerListText -Lines $todo))
    } else {
        $each = @($final | ForEach-Object { '   {0}: the events of {1} to {2} - {3} server(s)' -f (& $nameOf $_.Destination), (& $ticks $tickedOf[[int]$_.Destination.Id]), (Get-TaskTargetText -Settings $_.Destination), @($_.Servers).Count })
        $named = @($todo | ForEach-Object { '{0}   -> {1}' -f $_, (@((Get-TaskPlan -Server $_ -Routing $routing).Wanted | ForEach-Object { & $nameOf $_ }) -join ', ') })
        $q = ("Deploy the task ""{0}"" (version {1}) on the {2} server(s) below?`n`nIt runs there as SYSTEM, from now on and after every start of the server - a task of its own for each destination of a server, each sending for itself:`n{3}`n{4}{5}`n`nServers:`n{6}" -f $Task.Name, $facts.Version, $todo.Count, ($each -join "`n"), $plain.Trim(), $also, (Get-ServerListText -Lines $named))
    }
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
    $steps = @()
    foreach ($b in $final) { $steps += [pscustomobject]@{ InstanceId = (Get-TaskInstanceId -TaskId $Task.Id -Destination $b.Destination); Mode = 'deploy'; Servers = @($b.Servers); Destination = $b.Destination; Label = $(if ($routing.Many) { & $nameOf $b.Destination } else { '' }) } }
    # the task that is left goes last, and only from a server the deployment went through on
    foreach ($id in @($gone.Keys)) { $steps += [pscustomobject]@{ InstanceId = [string]$id; Mode = 'remove'; Servers = @($gone[$id].Servers); Destination = $null; Label = [string]$gone[$id].Name; AfterGood = $true } }
    $rows = @(Invoke-TaskChange -Task $Task -Steps $steps -Servers $todo -Change $change -Item $item)
    $null = Invoke-TaskCheck -Servers $todo
    $good = @($rows | Where-Object { $_.Success }).Count
    $said = ('Deploy and start: done on {0} of {1} server(s)' -f $good, $rows.Count)
    if ($good -lt $rows.Count) { $said += (' - not on {0}: the list below and the log say why' -f ($rows.Count - $good)) }
    return $said
}

function Invoke-TaskControl {
    # Start, Stop and Remove: the change record, the confirmation naming the servers, the change, then a fresh check.
    # On each server every task of this kind is meant that the action applies to by its last check
    # (Get-TaskActionInstances): for Stop and Remove the tasks of the server's own destinations and one left from a
    # destination that is not its any more, for Start those of its own destinations.  Where the last check names
    # none, the tasks of the destinations the server is meant to send to.  A task that runs at a time is one task on
    # a server, under its own name; Start runs it now.
    # Returns a sentence for the window, '' when nothing was said.
    param($Task, [string[]]$Servers, [ValidateSet('start', 'stop', 'remove')][string]$Mode)
    $targets = @(Remove-RemoteDisabledServers -Names @(Get-UniqueNames $Servers) -Action 'Scheduled task')
    if ($targets.Count -eq 0) { $null = Show-PatcherMessage -Icon 'Warning' -Text "Every ticked server is marked 'winrm: no' in its group file: nothing is sent to such a server."; return '' }
    $who = Get-OperatorIdentity
    $words = @{ start = @('Start', 'The task is enabled and started.'); stop = @('Stop', 'The task is stopped and disabled: it sends nothing until Start. Its files and its place in the event logs stay.')
        remove = @('Remove', 'The task is stopped and unregistered, and its folder on the server goes - the script, the settings and its place in the event logs.') }
    $byId = @{}; $labels = @{}; $several = 0
    $timed = Test-TimedTask -Task $Task
    if ($timed) {
        $words = @{ start = @('Start', 'The task is enabled, and a run is started now.'); stop = @('Stop', 'A run that is going is ended and the task is disabled: it does not run until Start. Its files stay.')
            remove = @('Remove', 'The task is stopped and unregistered, and its folder on the server goes - the script, the settings, its log and what its runs left there.') }
        $byId[[string]$Task.Id] = @($targets); $labels[[string]$Task.Id] = ''
        $routing = $null
    } else {
        $routing = Get-TaskRouting -TaskId $Task.Id
        $now = Get-TaskDeployShas -Task $Task -Destinations $routing.Destinations   # as the window holds a server against them
    }
    foreach ($s in $targets) {
        if ($timed) { break }
        $plan = Get-TaskPlan -Server $s -Routing $routing
        $standing = Get-TaskStanding -Result (Get-CollectorResult -Name 'Tasks' -Server $s) -TaskId $Task.Id -Plan $plan -Routing $routing -ScriptSha $now.Script -ConfigShas $now.Configs
        foreach ($p in @($standing.Parts)) { if (-not $labels.ContainsKey([string]$p.InstanceId)) { $labels[[string]$p.InstanceId] = $(if ($routing.Many -or -not $p.Wanted) { [string]$p.Name } else { '' }) } }
        $ids = @(Get-TaskActionInstances -Verdict $standing -Action $words[$Mode][0])
        if ($ids.Count -eq 0) { $ids = @($plan.Wanted | ForEach-Object { Get-TaskInstanceId -TaskId $Task.Id -Destination $_ }) }
        if ($ids.Count -eq 0) { $ids = @([string]$Task.Id) }
        if ($ids.Count -gt 1) { $several++ }
        foreach ($id in $ids) { if (-not $byId.ContainsKey($id)) { $byId[$id] = @() }; $byId[$id] += $s }
    }
    $item = ('{0} "{1}"' -f $Mode, $Task.Name)
    $change = Request-ChangeRecord -Action $script:TaskChangeAction -Servers $targets -Items $item
    if (-not $change) { return '' }
    $each = ''
    if ($several -gt 0) { $each = ' A server that sends to more than one destination has a task for each: every one of them is meant.' }
    $q = ("{0} the task ""{1}"" on the {2} server(s) below?`n`n{3}{4}`n`nServers:`n{5}" -f $words[$Mode][0], $Task.Name, $targets.Count, $words[$Mode][1], $each, (Get-ServerListText -Lines $targets))
    $answer = Show-PatcherMessage -Title ($words[$Mode][0] + ' a scheduled task') -Buttons 'YesNo' -Icon 'Warning' -Default 'Button2' -Text $q
    if ($answer -ne 'Yes') {
        Write-PatchLog ('Scheduled task: {0} not done - {1} answered {2}' -f $Mode, $who, $answer) 'WARN'
        Write-ChangeLog -Record $change -Server $targets -Action $script:TaskChangeAction -Item $item -Result 'cancelled at the confirmation'
        return ''
    }
    if ($script:Config.CommandAskSafety -and -not (Confirm-SafetyChecks -Servers $targets -Activity 'The scheduled task')) {
        Write-ChangeLog -Record $change -Server $targets -Action $script:TaskChangeAction -Item $item -Result 'aborted at the safety checks'
        return ''
    }
    Write-ChangeLog -Record $change -Server $targets -Action $script:TaskChangeAction -Item $item -Result 'approved - starting'
    $steps = @()
    foreach ($id in @($byId.Keys | Sort-Object -Property @{ Expression = { if ([string]$_ -match '-(\d+)$') { [int]$Matches[1] } else { 0 } } })) {
        $steps += [pscustomobject]@{ InstanceId = [string]$id; Mode = $Mode; Servers = @($byId[$id]); Destination = $null; Label = [string]$labels[[string]$id] }
    }
    $rows = @(Invoke-TaskChange -Task $Task -Steps $steps -Servers $targets -Change $change -Item $item)
    $null = Invoke-TaskCheck -Servers $targets
    $good = @($rows | Where-Object { $_.Success }).Count
    $said = ('{0}: done on {1} of {2} server(s)' -f $words[$Mode][0], $good, $rows.Count)
    if ($good -lt $rows.Count) { $said += (' - not on {0}: the log says why' -f ($rows.Count - $good)) }
    return $said
}

# ---------------------------------------------------------------------
#  PAGES: the estimate, the connection test, the report, a server's page
# ---------------------------------------------------------------------
function Get-TaskEstimateRows {
    # The last estimate of the servers named for one destination, by category: what a day would bring.  A count that
    # covers fewer hours than asked (a log that does not go back that far, or a count that was not finished in the
    # time allowed) is scaled to a day by the hours it covers; one that was not finished and found nothing is listed
    # as unread.  -Destination: its settings; without it the first of the list.
    # Returns Categories (Category, Source, Servers, 'Events a day', 'MB a day', Busiest), Servers (per server:
    # Server, Events, MB), Unread (Server, Category, Log, Why) and When (the oldest estimate among them).
    param([string[]]$Servers, $Destination = $null)
    $conf = $Destination
    if (-not $conf) { $conf = Get-TaskSettings }
    $collector = 'TaskEstimate' + (Get-TaskSuffix -Destination $conf)
    $names = @{}; foreach ($c in @(Get-SyslogCategories)) { $names[$c.Id] = $c }
    $byCat = [ordered]@{}; $perServer = @(); $unread = @(); $oldest = $null
    foreach ($s in @($Servers)) {
        $r = Get-CollectorResult -Name $collector -Server $s
        if (-not $r -or -not $r.Reachable) { continue }
        if ($null -eq $oldest -or $r.Checked -lt $oldest) { $oldest = $r.Checked }
        if ([string]$r.Failed) { $unread += [pscustomobject]@{ Server = $s; Category = ''; Log = ''; Why = [string]$r.Failed }; continue }
        $events = 0.0; $bytes = 0.0
        foreach ($e in @(ConvertFrom-PipeLines -Lines @($r.Lines) -Columns $script:TaskEstimateColumns)) {
            $label = [string]$e.Label
            $title = $label; if ($names.ContainsKey($label)) { $title = [string]$names[$label].Name }
            if ([string]$e.State -notin 'ok', 'partial') {
                if ([string]$e.State -ne 'not on this server') { $unread += [pscustomobject]@{ Server = $s; Category = $title; Log = [string]$e.Log; Why = [string]$e.State } }
                continue
            }
            $hours = 0.0
            $given = [double]::TryParse([string]$e.Hours, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$hours)
            if ([string]$e.State -eq 'partial' -and $given -and $hours -le 0) { $unread += [pscustomobject]@{ Server = $s; Category = $title; Log = [string]$e.Log; Why = 'not counted in the time allowed' }; continue }
            if (-not $given -or $hours -le 0) { $hours = [double]$r.Hours }
            if ($hours -le 0) { $hours = 24.0 }
            $perDay = ([double][int]$e.Count) * 24.0 / [math]::Max(0.05, $hours)
            $size = $perDay * ([double][int]$e.Average)
            if (-not $byCat.Contains($label)) { $byCat[$label] = @{ Title = $title; Source = $(if ($names.ContainsKey($label)) { [string]$names[$label].Source } else { '' }); Servers = @{}; Events = 0.0; Bytes = 0.0; Top = ''; TopCount = -1.0 } }
            $slot = $byCat[$label]
            if (-not $slot.Servers.ContainsKey($s)) { $slot.Servers[$s] = 0.0 }
            $slot.Servers[$s] += $perDay; $slot.Events += $perDay; $slot.Bytes += $size
            if ($slot.Servers[$s] -gt $slot.TopCount) { $slot.TopCount = $slot.Servers[$s]; $slot.Top = $s }
            $events += $perDay; $bytes += $size
        }
        $perServer += [pscustomobject]@{ Server = $s; Events = $events; MB = ($bytes / 1MB) }
    }
    $rows = @(foreach ($label in @($byCat.Keys)) {
        $slot = $byCat[$label]
        [pscustomobject]@{ Category = $slot.Title; Source = $slot.Source; Servers = $slot.Servers.Count; 'Events a day' = [long][math]::Round($slot.Events); 'MB a day' = [math]::Round($slot.Bytes / 1MB, 1)
            Busiest = $(if ($slot.TopCount -gt 0) { '{0} ({1:n0})' -f $slot.Top, $slot.TopCount } else { '' }) }
    })
    return @{ Categories = @($rows | Sort-Object -Property 'Events a day' -Descending); Servers = $perServer; Unread = $unread; When = $oldest }
}

function Get-TaskProbeParts {
    # The servers named, by the destination they send to, for the pages after Estimate volume and Test connection:
    # Destination, Name and Servers for each (Get-TaskBatches).  Where no destination is for any of them: the first
    # of the list with all of them, so a page asked for is never empty.
    param($Routing, [string[]]$Servers)
    $parts = @(Get-TaskBatches -Routing $Routing -Servers $Servers | ForEach-Object { [pscustomobject]@{ Destination = $_.Destination; Name = (Get-TaskDestinationName -Destination $_.Destination); Servers = @($_.Servers) } })
    if ($parts.Count -eq 0) { $first = @($Routing.Destinations)[0]; $parts = @([pscustomobject]@{ Destination = $first; Name = (Get-TaskDestinationName -Destination $first); Servers = @($Servers) }) }
    return $parts
}

function Get-TaskEstimateHtml {
    # The page after Estimate volume: by category (the loudest first) and by group file; no server but the busiest of
    # a category is named, and the servers where a log could not be read.  Where the list holds more than one
    # destination: each destination with what it would get, then its categories - a server that sends to two counts
    # for each what goes there.
    param($Task, [string[]]$Servers)
    $routing = Get-TaskRouting -TaskId $Task.Id
    $parts = @(Get-TaskProbeParts -Routing $routing -Servers $Servers)
    $perServer = @(); $unread = @(); $oldest = $null
    foreach ($p in $parts) {
        $est = Get-TaskEstimateRows -Servers $p.Servers -Destination $p.Destination
        $p | Add-Member -NotePropertyName Est -NotePropertyValue $est
        $perServer += @($est.Servers)
        $unread += @($est.Unread | ForEach-Object { [pscustomobject]@{ Server = $_.Server; Destination = $p.Name; Category = $_.Category; Log = $_.Log; Why = $_.Why } })
        if ($est.When -and ($null -eq $oldest -or $est.When -lt $oldest)) { $oldest = $est.When }
    }
    $total = 0.0; $megabytes = 0.0
    foreach ($row in $perServer) { $total += $row.Events; $megabytes += $row.MB }
    $answered = @($perServer | ForEach-Object { [string]$_.Server } | Select-Object -Unique).Count
    $facts = @(@('Servers that answered', ('{0} of {1}' -f $answered, @($Servers).Count)), @('Events a day', ('{0:n0}' -f $total)), @('A second, on average', ('{0:n1}' -f ($total / 86400))), @('MB a day', ('{0:n1}' -f $megabytes)))
    $byGroup = @(foreach ($g in @($script:Groups)) {
        if (-not $g) { continue }
        $mine = @($perServer | Where-Object { @($g.Servers) -contains $_.Server })
        if ($mine.Count -eq 0) { continue }
        $sum = 0.0; $mb = 0.0; foreach ($row in $mine) { $sum += $row.Events; $mb += $row.MB }
        [pscustomobject]@{ Group = [string]$g.Name; Servers = @($mine | ForEach-Object { [string]$_.Server } | Select-Object -Unique).Count; 'Events a day' = [long][math]::Round($sum); 'MB a day' = [math]::Round($mb, 1) }
    })
    $note = 'A day, scaled from the events of the last 24 hours on each server, or of the hours a count covers. An event that two categories select is counted in both, and sent once.'
    $sections = @()
    if ($routing.Many) {
        $byDest = @($parts | ForEach-Object {
            $sum = 0.0; $mb = 0.0; foreach ($row in @($_.Est.Servers)) { $sum += $row.Events; $mb += $row.MB }
            [pscustomobject]@{ Destination = $_.Name; 'Sends to' = (Get-TaskTargetText -Settings $_.Destination); Servers = @($_.Est.Servers).Count; 'Events a day' = [long][math]::Round($sum); 'MB a day' = [math]::Round($mb, 1) } })
        $sections += @{ Heading = 'By destination'; Rows = $byDest; Columns = @('Destination', 'Sends to', 'Servers', 'Events a day', 'MB a day'); Note = 'A server that sends to two destinations sends each event that both select twice: once to each.' }
        foreach ($p in $parts) { $sections += @{ Heading = ('By category: ' + $p.Name); Rows = @($p.Est.Categories); Columns = @('Category', 'Source', 'Servers', 'Events a day', 'MB a day', 'Busiest'); Note = $note }; $note = '' }
    } else {
        $sections += @{ Heading = 'By category'; Rows = @($parts[0].Est.Categories); Columns = @('Category', 'Source', 'Servers', 'Events a day', 'MB a day', 'Busiest'); Note = $note }
    }
    $sections += @{ Heading = 'By group file'; Rows = $byGroup; Columns = @('Group', 'Servers', 'Events a day', 'MB a day') }
    if ($unread.Count -gt 0) {
        $columns = @('Server', 'Category', 'Log', 'Why')
        if ($routing.Many) { $columns = @('Server', 'Destination', 'Category', 'Log', 'Why') }
        $sections += @{ Heading = 'Not read'; Rows = @($unread | Select-Object -First 200); Columns = $columns }
    }
    $when = ''; if ($oldest) { $when = ' - estimated ' + ([datetime]$oldest).ToString('yyyy-MM-dd HH:mm') }
    return (New-DetailsHtml -Title ('Estimated volume: ' + $Task.Name) -Subtitle ('what the ticked categories would send in a day' + $when) -Console 'Commands' -Facts $facts -Sections $sections)
}

function Get-TaskTestHtml {
    # The page after Test connection: by group file, and the servers a syslog server did not answer.  Where the list
    # holds more than one destination: each destination with how many of its servers connected; a server counts
    # under the worst of its connections.
    param($Task, [string[]]$Servers)
    $routing = Get-TaskRouting -TaskId $Task.Id
    $parts = @(Get-TaskProbeParts -Routing $routing -Servers $Servers)
    $rank = @{ failed = 4; 'no answer' = 3; ok = 2; 'no test' = 1; '' = 0 }
    $worst = @{}; $failing = @(); $byDest = @()
    foreach ($p in $parts) {
        $n = @{ ok = 0; failed = 0; 'no test' = 0; 'no answer' = 0; '' = 0 }
        foreach ($s in @($p.Servers)) {
            $o = Get-TaskTestOutcome -Server $s -Destination $p.Destination
            $n[[string]$o.Outcome]++
            if (-not $worst.ContainsKey($s) -or $rank[[string]$o.Outcome] -gt $rank[[string]$worst[$s]]) { $worst[$s] = [string]$o.Outcome }
            if ($o.Outcome -in 'failed', 'no answer') { $failing += [pscustomobject]@{ Server = $s; Destination = $p.Name; Outcome = $o.Outcome; Why = $o.Detail } }
        }
        $byDest += [pscustomobject]@{ Destination = $p.Name; 'Sends to' = (Get-TaskTargetText -Settings $p.Destination); Servers = @($p.Servers).Count; Connected = $n['ok']; 'Not connected' = $n['failed']; 'No answer from the server' = $n['no answer']; 'No test (UDP)' = $n['no test'] }
    }
    $byGroup = @(foreach ($g in @($script:Groups)) {
        if (-not $g) { continue }
        $mine = @(@($g.Servers) | Where-Object { $worst.ContainsKey($_) })
        if ($mine.Count -eq 0) { continue }
        $n = @{ ok = 0; failed = 0; 'no test' = 0; 'no answer' = 0; '' = 0 }
        foreach ($s in $mine) { $n[[string]$worst[$s]]++ }
        [pscustomobject]@{ Group = [string]$g.Name; Servers = $mine.Count; Connected = $n['ok']; 'Not connected' = $n['failed']; 'No answer from the server' = $n['no answer']; 'No test (UDP)' = $n['no test'] }
    })
    $good = @(@($Servers) | Where-Object { $worst[$_] -eq 'ok' }).Count
    $note = 'One connection from each server to the syslog server, closed again at once: nothing was sent. UDP has no connection to try.'
    $sections = @()
    if ($routing.Many) {
        $facts = @(@('Destinations', [string]$parts.Count), @('Servers that connected', ('{0} of {1}' -f $good, @($Servers).Count)))
        $sections += @{ Heading = 'By destination'; Rows = $byDest; Columns = @('Destination', 'Sends to', 'Servers', 'Connected', 'Not connected', 'No answer from the server', 'No test (UDP)'); Note = $note }
        $sections += @{ Heading = 'By group file'; Rows = $byGroup; Columns = @('Group', 'Servers', 'Connected', 'Not connected', 'No answer from the server', 'No test (UDP)'); Note = 'A server that sends to two destinations counts under the worse of its two connections.' }
        if ($failing.Count -gt 0) { $sections += @{ Heading = 'Servers that did not connect'; Rows = @($failing | Select-Object -First 200); Columns = @('Server', 'Destination', 'Outcome', 'Why') } }
        return (New-DetailsHtml -Title ('Connection test: ' + $Task.Name) -Subtitle 'one connection from each ticked server to each syslog server it sends to' -Console 'Commands' -Facts $facts -Sections $sections)
    }
    $facts = @(@('Syslog server', (Get-TaskTargetText -Settings $parts[0].Destination)), @('Servers that connected', ('{0} of {1}' -f $good, @($Servers).Count)))
    $sections += @{ Heading = 'By group file'; Rows = $byGroup; Columns = @('Group', 'Servers', 'Connected', 'Not connected', 'No answer from the server', 'No test (UDP)'); Note = $note }
    if ($failing.Count -gt 0) { $sections += @{ Heading = 'Servers that did not connect'; Rows = @($failing | Select-Object -First 200); Columns = @('Server', 'Outcome', 'Why') } }
    return (New-DetailsHtml -Title ('Connection test: ' + $Task.Name) -Subtitle 'one connection from each ticked server to the syslog server' -Console 'Commands' -Facts $facts -Sections $sections)
}

function Get-TaskServerRows {
    # Servers by name with where the task stands on each: every server of the group files for the report, which
    # may name them all, or those of -Servers (the group file the window shows).  Kind is the verdict's: 'ok', 'act',
    # 'bad', 'none', 'silent', or '' for a server that was never checked.  'Sends to': the destinations the server is
    # meant to send to.  Where a server has more than one task, what each sends by and has sent is named by its
    # destination, and Deployed is the latest of them.
    param($Task, [hashtable]$Verdicts, [string[]]$Servers)
    $names = @($Verdicts.Keys)
    if ($PSBoundParameters.ContainsKey('Servers')) { $names = @($Servers) }
    $rows = @()
    foreach ($s in @($names | Sort-Object)) {
        $v = $Verdicts[$s]
        if (-not $v) { $v = [pscustomobject]@{ State = 'Not checked'; Kind = ''; Detail = ''; Facts = $null } }
        $g = Get-ServerGroup -Name $s
        $r = Get-CollectorResult -Name 'Tasks' -Server $s
        $line = $null; $values = @{}
        if ($v.Facts) { $line = $v.Facts.Line; $values = $v.Facts.Values }
        $version = $(if ($line) { [string]$line.Version } else { '' }); $by = [string]$values['Transport']; $sent = [string]$values['Sent']; $lastSent = [string]$values['LastSentAt']
        $deployed = $(if ($line) { [string]$line.DeployedAt } else { '' }); $who = $(if ($line) { [string]$line.DeployedBy } else { '' })
        $sends = ''
        if ($v.PSObject.Properties['Sends']) { $sends = (@($v.Sends) -join ' + ') }
        $there = @()
        if ($v.PSObject.Properties['Parts']) { $there = @($v.Parts | Where-Object { $_.Verdict.Facts -and $_.Verdict.Facts.Line -and ($_.Verdict.Facts.Line.Present -eq '1' -or $_.Verdict.Facts.Line.HasFolder -eq '1') }) }
        if ($there.Count -gt 1) {
            $version = (@($there | ForEach-Object { [string]$_.Verdict.Facts.Line.Version } | Where-Object { $_ } | Select-Object -Unique) -join ', ')
            $by = (@($there | ForEach-Object { '{0}: {1}' -f $_.Name, $_.Verdict.Facts.Values['Transport'] }) -join '; ')
            $sent = (@($there | ForEach-Object { '{0}: {1}' -f $_.Name, $_.Verdict.Facts.Values['Sent'] }) -join '; ')
            $lastSent = [string]@($there | ForEach-Object { [string]$_.Verdict.Facts.Values['LastSentAt'] } | Sort-Object)[-1]
            $latest = @($there | Sort-Object -Property @{ Expression = { [string]$_.Verdict.Facts.Line.DeployedAt } })[-1]
            $deployed = [string]$latest.Verdict.Facts.Line.DeployedAt; $who = [string]$latest.Verdict.Facts.Line.DeployedBy
        }
        $rows += [pscustomobject]@{ Server = [string]$s; Group = $(if ($g) { [string]$g.Name } else { '' }); State = [string]$v.State; Detail = [string]$v.Detail; 'Sends to' = $sends
            Version = $version; 'Sends by' = $by; Sent = $sent; 'Last sent' = $lastSent; Deployed = $deployed; By = $who
            Checked = $(if ($r -and $r.Checked) { ([datetime]$r.Checked).ToString('yyyy-MM-dd HH:mm') } else { '' })
            Kind = [string]$v.Kind; Light = $(switch ([string]$v.Kind) { 'ok' { 'Green' } 'act' { 'Amber' } 'bad' { 'Red' } default { '' } }) }
    }
    return $rows
}

function Get-TaskSendsToText {
    # Where a task sends to, in a line: the server, port and protocol of its one destination, or - with several -
    # how many there are and their names.
    param([string]$TaskId = 'EventsToSyslog')
    $all = @(Get-TaskDestinations -TaskId $TaskId -OrUnset)
    if ($all.Count -eq 1) { return (Get-TaskTargetText -Settings $all[0]) }
    return ('{0} destinations: {1}' -f $all.Count, (@($all | ForEach-Object { Get-TaskDestinationName -Destination $_ }) -join ', '))
}

function Get-TaskDestinationRows {
    # The destinations of a task, one row each in the order of the list: Id, Destination, 'Sends to', Message (the
    # header and the form of the event), Events (how many categories are ticked), For (who sends to it, in words) and
    # Servers - how many servers of the group files send to it as the list stands.
    param($Routing)
    $count = @{}; $seen = @{}
    foreach ($g in @($script:Groups)) {
        if (-not $g) { continue }
        foreach ($s in @($g.Servers)) {
            $k = Get-AccountServerKey -Name $s
            if ($seen.ContainsKey($k)) { continue }
            $seen[$k] = $true
            foreach ($d in @((Get-TaskPlan -Server $s -Routing $Routing).Wanted)) { $count[[int]$d.Id] = 1 + [int]$count[[int]$d.Id] }
        }
    }
    $alone = (@($Routing.Destinations).Count -eq 1)
    $rows = @()
    foreach ($d in @($Routing.Destinations)) {
        $cats = @(Get-SyslogCategories -Settings $d)
        $rows += [pscustomobject]@{ Id = [int]$d.Id; Destination = (Get-TaskDestinationName -Destination $d); 'Sends to' = (Get-TaskTargetText -Settings $d); Message = ('{0}, {1}' -f $d.Format, $d.Body)
            Events = ('{0} of {1} categories' -f @($cats | Where-Object { $_.Ticked }).Count, $cats.Count); For = (Get-TaskAssignmentText -Destination $d -Alone:$alone -Max 6); Servers = [int]$count[[int]$d.Id] }
    }
    return $rows
}

function Export-TaskReport {
    # Report: the task, where it sends to and what; the group files; every server; the categories - and, where the
    # list holds more than one destination, the destinations with who sends to each.  HTML + CSV.
    param($Task)
    $routing = Get-TaskRouting -TaskId $Task.Id
    $dests = @($routing.Destinations)
    $facts = Get-TaskScript -Task $Task
    $verdicts = Get-TaskVerdicts -Task $Task
    $cats = @(Get-SyslogCategories -Settings $dests[0])
    $tickedBy = @{}
    foreach ($d in $dests) { foreach ($c in @(Get-SyslogCategories -Settings $d | Where-Object { $_.Ticked })) { if (-not $tickedBy.ContainsKey($c.Id)) { $tickedBy[$c.Id] = @() }; $tickedBy[$c.Id] += (Get-TaskDestinationName -Destination $d) } }
    $catRows = @($cats | ForEach-Object {
        $sent = 'no'
        if ($tickedBy.ContainsKey($_.Id)) { $sent = $(if ($routing.Many) { 'to ' + ($tickedBy[$_.Id] -join ', ') } else { 'yes' }) }
        [pscustomobject]@{ Category = $_.Name; Sent = $sent; Source = $_.Source; 'Event logs' = ($_.Logs -join '; '); What = $_.About } })
    $summary = @([pscustomobject]@{ Task = [string]$Task.Name; Version = [string]$facts.Version; Script = ('tasks\' + [string]$Task.Script); Signature = [string]$facts.Signature
            'Sends to' = (Get-TaskSendsToText -TaskId $Task.Id); Categories = $(if ($routing.Many) { 'by destination' } else { '{0} of {1}' -f @($cats | Where-Object { $_.Ticked }).Count, $cats.Count }) })
    $groupColumns = @('Group', 'Servers', 'In place', 'To act on', 'Failing', 'Not deployed', 'No answer', 'Not checked')
    $serverColumns = @('Server', 'Group', 'State', 'Detail', 'Version', 'Sends by', 'Sent', 'Last sent', 'Deployed', 'By', 'Checked')
    $sections = @()
    if ($routing.Many) {
        $groupColumns = @('Group', 'Servers', 'Sends to', 'In place', 'To act on', 'Failing', 'Not deployed', 'No answer', 'Not checked')
        $serverColumns = @('Server', 'Group', 'Sends to', 'State', 'Detail', 'Version', 'Sends by', 'Sent', 'Last sent', 'Deployed', 'By', 'Checked')
        $sections += @{ Name = 'Destinations'; Rows = @(Get-TaskDestinationRows -Routing $routing); Columns = @('Destination', 'Sends to', 'Message', 'Events', 'For', 'Servers') }
    }
    $sections += @{ Name = 'Group files'; Rows = @(Get-TaskGroupRows -Verdicts $verdicts); Columns = $groupColumns }
    $sections += @{ Name = 'Servers'; Rows = @(Get-TaskServerRows -Task $Task -Verdicts $verdicts); Columns = $serverColumns }
    $sections += @{ Name = 'Categories of events'; Rows = $catRows; Columns = @('Category', 'Sent', 'Source', 'Event logs', 'What') }
    $notes = @('Where each server stands is what its last check said (the Checked column): press Check for a fresh answer.')
    if ($routing.Many) { $notes += ('A server sends to the destinations that name it; else to those ticked for a group file that lists it; else to those for every other server - {0} at most, each by a task of its own.' -f [int]$script:TaskDestinationsPerServer) }
    if (@($dests | Where-Object { [string]$_.Protocol -ne 'tls' }).Count -gt 0) { $notes += 'What is sent by tcp or udp is not encrypted.' }
    $notes += 'Source of a category - ASD: an event query of the Windows Event Forwarding subscriptions ASD publishes with its guidance "Windows event logging and forwarding" (not the ISM). Toolkit: added by the toolkit.'
    return (Export-ConsoleReport -Console 'Commands' -Prefix 'Tasks' -Title 'Scheduled tasks of the toolkit' -Summary $summary -Sections $sections -Notes $notes)
}

function Get-TaskDetailSections {
    # A server's page (Health console): the toolkit's tasks as the last check found them, the event logs the script
    # reads, the last change, the last estimate and the last connection test - nothing where none has run.  The
    # state is the one the window and the report give the server: held against the script and the settings of
    # this toolkit (Get-TaskDeployShas).  Where the list holds more than one destination, or the server has a task
    # that is not for one of its own, the server as a whole comes first and then each task under the name of its
    # destination.  A task no syslog server is named for on this server, and of which nothing is there, is not in
    # use here: the page says nothing of it.  The daily check and the tasks of one's own follow
    # (Get-TimedTaskDetailSections, 82-Commands-TimedTasks.ps1).
    param([string]$Server)
    $sections = @()
    $r = Get-CollectorResult -Name 'Tasks' -Server $Server
    $what = @('What', 'Value')
    foreach ($entry in @(Get-TaskCatalogue | Where-Object { -not (Test-TimedTask -Task $_) })) {
        $routing = Get-TaskRouting -TaskId $entry.Id
        $plan = Get-TaskPlan -Server $Server -Routing $routing
        $ids = [ordered]@{}   # the name of a task on the server -> what the page calls it ('' where no destination is named)
        foreach ($d in @($plan.Wanted)) { $ids[(Get-TaskInstanceId -TaskId $entry.Id -Destination $d)] = $(if ($routing.Many) { Get-TaskDestinationName -Destination $d } else { '' }) }
        $inUse = (@($plan.Wanted | Where-Object { [string]$_.Server }).Count -gt 0)
        if ($r) {
            if (-not $r.Reachable) { $sections += @{ Heading = $(if ($inUse) { 'Scheduled task: ' + $entry.Name } else { 'Scheduled tasks' }); Lines = @('the last check failed: ' + [string]$r.Error) } }
            else {
                $now = Get-TaskDeployShas -Task $entry -Destinations $routing.Destinations
                $standing = Get-TaskStanding -Result $r -TaskId $entry.Id -Plan $plan -Routing $routing -ScriptSha $now.Script -ConfigShas $now.Configs
                $parts = @($standing.Parts)
                $named = ($routing.Many -or $parts.Count -ne 1 -or -not $parts[0].Wanted)
                $checked = ([datetime]$r.Checked).ToString('yyyy-MM-dd HH:mm:ss')
                $stale = [bool](Get-ResultFailure $r)
                $quiet = (-not $inUse -and @($parts | Where-Object { $_.Verdict.Facts.Line -and ($_.Verdict.Facts.Line.Present -eq '1' -or $_.Verdict.Facts.Line.HasFolder -eq '1') }).Count -eq 0)
                if ($quiet) { $parts = @() }
                if ($named -and -not $quiet) {
                    $rows = @(@('State', [string]$standing.State), @('Detail', [string]$standing.Detail))
                    if ($stale) { $rows += , @('What follows', 'what the server said when it last answered') }
                    $sections += @{ Heading = ('Scheduled task: {0} (checked {1})' -f $entry.Name, $checked); Rows = @($rows | Where-Object { [string]$_[1] } | ForEach-Object { [pscustomobject]@{ What = $_[0]; Value = $_[1] } }); Columns = $what }
                }
                foreach ($p in $parts) {
                    $v = $p.Verdict; $line = $v.Facts.Line; $values = $v.Facts.Values
                    $tag = ''
                    if ($named) { $tag = ' (' + [string]$p.Name + ')'; $ids[[string]$p.InstanceId] = [string]$p.Name }
                    $rows = @(@('State', [string]$v.State), @('Detail', [string]$v.Detail))
                    if ($stale -and -not $named) { $rows += , @('What follows', 'what the server said when it last answered') }
                    if ($line -and ($line.Present -eq '1' -or $line.HasFolder -eq '1')) {
                        $rows += @(@('Task', ('{0}{1} - {2}{3}' -f $script:TaskSchedulerFolder, $p.InstanceId, $(if ($line.TaskState) { $line.TaskState } else { 'not registered' }), $(if ($line.RunAs) { ', runs as ' + $line.RunAs } else { '' }))),
                            @('Last started', [string]$line.LastRun), @('Version of the script', [string]$line.Version), @('Deployed', ('{0} by {1}' -f $line.DeployedAt, $line.DeployedBy)),
                            @('Sends to', ('{0}:{1} by {2}' -f $values['Config.Server'], $values['Config.Port'], $values['Config.Protocol'])), @('Sends by now', [string]$values['Transport']),
                            @('Events sent since the script started', ('{0} since {1}' -f $values['Sent'], $values['Started'])), @('Last sent', [string]$values['LastSentAt']),
                            @('Left out as too old', [string]$values['Skipped']), @('Lines cut to fit', [string]$values['Truncated']), @('Last error', ('{0} {1}' -f $values['LastErrorAt'], $values['LastError']).Trim()))
                    }
                    $shown = @($rows | Where-Object { [string]$_[1] } | ForEach-Object { [pscustomobject]@{ What = $_[0]; Value = $_[1] } })
                    $head = ('Scheduled task: {0} (checked {1})' -f $entry.Name, $checked)
                    if ($named) { $head = ('Destination: {0}{1}' -f $p.Name, $(if ($p.Wanted) { '' } else { ' - not for this server any more' })) }
                    $sections += @{ Heading = $head; Rows = $shown; Columns = $what }
                    $logs = @($v.Facts.Logs | ForEach-Object { [pscustomobject]@{ 'Event log' = $_.Log; State = $_.State; Sent = $_.Sent; 'Too old' = $_.Skipped; 'Lost before read' = $_.GapRecords; 'Last event sent' = $_.LastEventAt; Note = $_.Note } })
                    if ($logs.Count -gt 0) { $sections += @{ Heading = ('Event logs the task reads' + $tag); Rows = $logs; Columns = @('Event log', 'State', 'Sent', 'Too old', 'Lost before read', 'Last event sent', 'Note') } }
                    if (@($v.Facts.Notes).Count -gt 0) { $sections += @{ Heading = ('Last warnings of the task''s own log' + $tag); Lines = @($v.Facts.Notes) } }
                }
                if (@($r.Errors).Count -gt 0) { $sections += @{ Heading = 'Not read by the check'; Lines = @($r.Errors) } }
            }
        }
        if ($ids.Count -eq 0) { $ids[[string]$entry.Id] = '' }
        foreach ($id in @($ids.Keys)) {
            $last = Get-CollectorResult -Name ('TaskChange' + ([string]$id).Substring(([string]$entry.Id).Length)) -Server $Server
            if ($last -and [string]$last.TaskId -eq [string]$id) {
                $sections += @{ Heading = ('Last change to the task from this toolkit' + $(if ($ids[$id]) { ' (' + $ids[$id] + ')' } else { '' })); Lines = @(('{0}  {1}: {2}' -f ([datetime]$last.Checked).ToString('yyyy-MM-dd HH:mm:ss'), [string]$last.Kind, (Get-TaskChangeText -Result $last))) }
            }
        }
    }
    $routing = Get-TaskRouting
    $names = @{}; foreach ($c in @(Get-SyslogCategories)) { $names[$c.Id] = [string]$c.Name }
    foreach ($d in @((Get-TaskPlan -Server $Server -Routing $routing).Wanted)) {
        $suffix = Get-TaskSuffix -Destination $d
        $for = ''; $to = 'the syslog server'
        if ($routing.Many) { $for = ' for ' + (Get-TaskDestinationName -Destination $d); $to = Get-TaskDestinationName -Destination $d }
        $est = Get-CollectorResult -Name ('TaskEstimate' + $suffix) -Server $Server
        if ($est -and $est.Reachable) {
            $rows = @(ConvertFrom-PipeLines -Lines @($est.Lines) -Columns $script:TaskEstimateColumns | Where-Object { [string]$_.State -ne 'not on this server' } | ForEach-Object {
                [pscustomobject]@{ Category = $(if ($names.ContainsKey([string]$_.Label)) { $names[[string]$_.Label] } else { [string]$_.Label }); 'Event log' = $_.Log; Events = $_.Count; 'Average line' = $_.Average
                    Read = $(if ([string]$_.State -eq 'partial' -and [string]$_.Hours -match '^0(\.0+)?$') { 'not counted in the time allowed' } else { $_.State }); 'Hours covered' = $_.Hours } })
            $head = ('Estimated volume{0} (estimated {1}, the last {2} h)' -f $for, ([datetime]$est.Checked).ToString('yyyy-MM-dd HH:mm'), $est.Hours)
            if ([string]$est.Failed) { $sections += @{ Heading = $head; Lines = @('not estimated: ' + [string]$est.Failed) } }
            elseif ($rows.Count -gt 0) { $sections += @{ Heading = $head; Rows = $rows; Columns = @('Category', 'Event log', 'Events', 'Average line', 'Read', 'Hours covered') } }
        }
        $test = Get-CollectorResult -Name ('TaskTest' + $suffix) -Server $Server
        if ($test -and $test.Reachable) {
            $lines = @(@($test.Lines) | ForEach-Object { ([string]$_).Replace('|', ' - ') })
            if ([string]$test.Failed) { $lines = @('not tested: ' + [string]$test.Failed) }
            if ($lines.Count -gt 0) { $sections += @{ Heading = ('Connection test to {0} ({1})' -f $to, ([datetime]$test.Checked).ToString('yyyy-MM-dd HH:mm:ss')); Lines = $lines } }
        }
    }
    $sections += @(Get-TimedTaskDetailSections -Server $Server)
    return $sections
}

function Get-TaskSchedulerHelpHtml {
    $sections = @()
    $sections += @{ Heading = 'What this window is for'; Lines = @(
        'A script of the toolkit''s tasks folder is put on servers as a scheduled task. It runs there as SYSTEM.',
        'Windows events to syslog sends the ticked categories of Windows events to a syslog server as they are written - what no category selects is never read. It runs all the time: from the moment it is deployed and after every start of the server.',
        'While the syslog server does not answer, nothing is lost: the Windows event log is the buffer, and the task goes on where it stopped. Events older than a day are then left out and counted.',
        'Daily check runs the checks of every console on the server itself, once a day, and keeps what they found on the server. The toolkit fetches it, and the consoles show it.',
        'Add task... makes a task of your own from a PowerShell script: it runs every day at a time, every so many minutes, or at every start of the server.',
        'Select a task: the window shows the group files with how many of their servers stand where for that task. Select a group file to see its servers, each with where the task stands on it by its last check; a double-click on a server opens its page.') }
    $sections += @{ Heading = 'The order of the work'; Lines = @(
        'Settings... first: where to send - a syslog server, and which events are sent to it. That is a destination; the task may have several.',
        'Select a group file and tick the servers. The buttons act on the servers ticked in this window, and the ticks go when another group file is selected: what is ticked is always in view.',
        'Test connection shows whether the servers reach the syslog server they send to; Estimate volume shows what the ticked categories would send.',
        'Deploy and start puts the task on the ticked servers and starts it. Nothing more is needed: the server''s row then says In place, with what was sent.',
        'A button waits until a press makes sense. Start is for a task that Stop has stopped, so it waits until such a server is ticked; Stop and Remove wait until a ticked server has the task. A server that was never asked says Not checked: tick it and press Check.') }
    $sections += @{ Heading = 'The buttons'; Html = (New-HelpTable -Headers @('Button', 'What it does') -Rows @(
        @(((Get-HelpButton 'Add task...' 'LightGreen') + ' ' + (Get-HelpButton 'Remove task')), 'Add task... opens the window of a task of your own: its name, when it runs, and its script. Remove task takes such a task out of the list - only while no server has it by its last check; its script stays in tasks\custom.'),
        @((Get-HelpButton 'Settings...' 'LightGreen'), 'For the task that sends events: its destinations. Each one: where to send (server, port, protocol), the format of a message, its limits, and which categories of events are sent. Its Format guide says which form which SIEM product reads; its Category guide says what each category selects and what ASD defaults ticks. Assign... says which group files and servers send to a destination. For the daily check: when it runs, and whether its results are fetched when the toolkit starts. For a task of your own: its window again. Saved for the whole team in settings\tasks.json; a server gets them with the next deployment.'),
        @((Get-HelpButton 'Check' 'LightSkyBlue'), 'Asks the ticked servers how the tasks stand: is it there, does it run, is its script the one of this toolkit, does it send, how did its last run go. A server whose daily check has new results is asked for them too. Read-only.'),
        @((Get-HelpButton 'Estimate volume' 'LightSkyBlue'), 'Counts on the ticked servers what each ticked category would have sent in the last 24 hours, and shows it by category and by group file. Read-only: nothing is put on a server and nothing is sent.'),
        @((Get-HelpButton 'Test connection' 'LightSkyBlue'), 'Each ticked server makes one connection to each syslog server it sends to and closes it again. Nothing is sent. UDP has no connection to try.'),
        @((Get-HelpButton 'Deploy and start' 'Tomato'), 'Puts the script and its settings on the ticked servers and registers and starts the task - a change: a change record and a confirmation first. On a server that has the task already, the script and the settings are replaced and the task goes on where it stopped. A server that sends to two destinations gets a task for each.'),
        @(((Get-HelpButton 'Start' 'Tomato') + ' ' + (Get-HelpButton 'Stop' 'Tomato')), 'Stop stops and disables the task: it sends nothing until Start. Its files and its place in the event logs stay. Start enables and starts a task that was stopped. Both are changes. Stop means every task of this kind on a server; Start those of its destinations. For the daily check and a task of your own, Start runs the task now, and Stop ends a run and disables the task.'),
        @((Get-HelpButton 'Remove' 'LightCoral'), 'Stops and unregisters the task and removes its folder from the server - every task of this kind the server has. A change.'),
        @((Get-HelpButton 'Report'), 'The task, its destinations where there are several, the group files, every server and the categories as a page, with a CSV beside it.'))) }
    $sections += @{ Heading = 'What the states mean'; Html = (New-HelpTable -Headers @('State', 'Meaning') -Rows @(
        @((Get-HelpCell 'In place' 'Honeydew'), 'The task runs, its script and settings are those of this toolkit, and it is connected to the syslog server. For the daily check and a task of your own: the task is there as this toolkit would deploy it, and its last run ended well.'),
        @(((Get-HelpCell 'Outdated' 'Khaki') + ' ' + (Get-HelpCell 'Settings differ' 'Khaki')), 'The task runs with an earlier script, or with earlier settings - or the tasks on the server are not those of its destinations: one is missing, or one is left from a destination that is not the server''s any more. Deploy and start puts that right.'),
        @((Get-HelpCell 'Not assigned' 'Khaki'), 'No destination is for this server. Where a task is still there, Remove takes it away.'),
        @(((Get-HelpCell 'Stopped' 'Khaki') + ' ' + (Get-HelpCell 'Not running' 'Khaki')), 'The task is disabled (Stop), or it is not running at the moment - Windows starts it again within five minutes.'),
        @((Get-HelpCell 'UDP fallback' 'Khaki'), 'The syslog server does not answer on TCP: the task sends by UDP meanwhile and goes back to TCP when it answers.'),
        @((Get-HelpCell 'Log not read' 'Khaki'), 'The Event Log service refused the query of one event log. The other logs are sent.'),
        @((Get-HelpCell 'Not read' 'Khaki'), 'The toolkit that read this computer was not started with "Run as administrator", or the account that asked a server is not an administrator on it.'),
        @(((Get-HelpCell 'Not run yet' 'Khaki') + ' ' + (Get-HelpCell 'Checks failed' 'Khaki')), 'The daily check or a task of your own has not run on the server yet - or, of the daily check, one or more checks gave no answer in its last run: the detail names them.'),
        @((Get-HelpCell 'Failing' 'MistyRose'), 'The last run of the daily check or of a task of your own did not end, was stopped at its limit, or ended with an error. The page of the server shows the end of its log.'),
        @((Get-HelpCell 'Not connected' 'MistyRose'), 'The task runs and cannot reach the syslog server. The events wait in the event logs.'),
        @((Get-HelpCell 'Not sending' 'MistyRose'), 'The task runs, and its script has stopped writing its state.'),
        @((Get-HelpCell 'Changed on the server' 'MistyRose'), 'The script, the settings or the task are not what was deployed. Look at the server before deploying again.'),
        @((Get-HelpCell 'No answer' 'Gainsboro'), 'The server did not answer the latest check.'))) }
    $before = @('A script that restarts or shuts down a server, or that was changed after it was signed, is refused.')
    if (Test-TrellixInUse) { $before += 'Servers where Trellix Solidcore is enforcing are named and need their own Yes: the script is a file Solidcore does not know. The toolkit never changes the Solidcore mode.' }
    $before += 'Each server tries one connection to each syslog server it is to send to. Servers it fails on are named and need their own Yes.'
    $sections += @{ Heading = 'Before a deployment'; Lines = $before }
    $sections += @{ Heading = 'More than one destination'; Lines = @(
        ('Settings... lists the destinations. A server sends to {0} at most, and a copy goes to each: a task of its own for each destination, so one that does not answer never holds up the other.' -f [int]$script:TaskDestinationsPerServer),
        'Assign... says who sends to a destination: group files, servers by name - ticked in the list of the group file that is selected - or every other server. The most specific decides - a server sends to the destinations that name it; else to those of a group file that lists it; else to those for every other server.',
        'Each destination has its own ticked categories, form of a message and limits. An event that both destinations of a server select is sent to both.',
        'A destination that is removed, or no longer given to a server, leaves its task on the servers that have it until the next Deploy and start there, or Remove. Such a server says Settings differ meanwhile.') }
    $sections += @{ Heading = 'The daily check'; Lines = @(
        'The checks are those the consoles run over WinRM, with the settings of this toolkit: status, inventory, software, health, agents, settings, security, group policy, licensing, roles, the network - and the directory on a domain controller. They only read.',
        'What they found stays on the server (results.xml in the folder of the task) until this toolkit fetches it over WinRM: with every Check here, and by itself a moment after the toolkit starts - from the servers that have the task. Settings... switches that off.',
        'The newer result of each check wins: a console that was refreshed after the run keeps what it has. A reading of the network is added to what the server was seen with before, so the Networks console grows by a reading a day.',
        'A server gets the checks and the settings as they are at the deployment. After an upgrade of the toolkit, or a change of the settings a check uses, the server says Outdated: Deploy and start puts the present ones there.',
        'A server marked "winrm: no" cannot get the task, and no account is asked for when the toolkit starts: a server that refuses the login then is named in the log.') }
    $sections += @{ Heading = 'A task of your own'; Lines = @(
        'Add task... takes a name, when the task runs, and a PowerShell script - written or pasted into the box, or put there with Insert file.... Check script reads it with the PowerShell parser and never runs it.',
        'A script that is not valid PowerShell, or that restarts or shuts down a server, is refused: when it is saved, and again before every deployment.',
        'The script is kept as tasks\custom\<name>.ps1 in the toolkit folder. On a server it runs as SYSTEM, in a PowerShell of its own; what it wrote is kept in last-run.txt and run.log in the folder of the task, and the page of a server shows the end of it.',
        'A run that goes on longer than its limit is ended. Exit code 0 is a good run; any other shows as Failing.',
        'A script that was changed here shows the servers that have the earlier one as Settings differ, until the next Deploy and start.') }
    $sections += @{ Heading = 'What is sent'; Lines = @(
        'One message for each event: a syslog header (RFC 5424, or RFC 3164) and the event in the form picked under "The event as" - json, keyvalue, snare, xml or cef. Each holds the event id, log, provider, record number, level, time, computer, the account, and every value the event carries by its name.',
        'The categories are data\syslog-events.psd1. Those marked ASD are the event queries of the Windows Event Forwarding subscriptions the Australian Signals Directorate publishes with its guidance "Windows event logging and forwarding", ticked as ASD enables them; the others were added by the toolkit. Add your own in that file.',
        'tcp and udp are not encrypted. tls is TLS 1.2: the certificate of the syslog server must be valid for its name on each server, or be the one whose SHA256 is entered.',
        'Every ten minutes the task sends a line of its own (heartbeat) with its counts: a syslog server that hears nothing from a server for longer knows that the task there has stopped.') }
    $sections += @{ Heading = 'On the server'; Lines = @(
        'The files are in the staging folder, under tasks\EventsToSyslog: the script, config.json, deployed.txt, state.json (where the script stands in each event log) and sender.log (its own log).',
        'The task of a further destination has the same under a name that ends with the number of the destination: tasks\EventsToSyslog-2 and \WinRMToolkitTasks\EventsToSyslog-2.',
        'The scheduled task is \WinRMToolkitTasks\EventsToSyslog. Every deployment, start, stop and removal is written to the change log, to Application event 950 and to change-log.txt on the server.',
        'The daily check is tasks\DailyCheck and \WinRMToolkitTasks\DailyCheck; a task of your own has both under its name.') }
    return (New-DetailsHtml -Title 'Help: Task Scheduler' -Subtitle 'a script of the toolkit on servers as a scheduled task' -Console 'Commands' -Sections $sections)
}

# ---------------------------------------------------------------------
#  THE SETTINGS WINDOW
# ---------------------------------------------------------------------
function New-TaskSettingsForm {
    # The window of one destination (Add destination... and Edit... in the settings of the task): its name, where it
    # sends to, the format of a message, its limits and which categories of events are sent.  -Destination: its
    # settings; without it the first of the list.  Returns its state: Form, Task, Destination, Others (the other
    # destinations of the list: a name is held against theirs), Name, Server, Port, Protocol, Plain, Fallback,
    # UdpPort, TlsName, TlsPin, Format, Body, Description, MaxPerSecond, Backfill, UdpMaxBytes, Categories, Count,
    # Says, OK, AsdButton, FormatGuide, CategoryGuide; and Snare, FormatWas, DescriptionWas, which
    # Update-TaskSettingsForm keeps.
    param([Parameter(Mandatory = $true)]$Task, $Destination = $null)
    $conf = $Destination
    if (-not $conf) { $conf = Get-TaskSettings -TaskId $Task.Id }
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Destination: ' + $(if ([int]$conf.Id -gt 0 -or [string]$conf.Server) { Get-TaskDestinationName -Destination $conf } else { 'new' })
    $dlg.Size = New-Object System.Drawing.Size(1120, 726); $dlg.StartPosition = 'CenterParent'; $dlg.MinimizeBox = $false; $dlg.MaximizeBox = $false
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $others = @(Get-TaskDestinations -TaskId $Task.Id | Where-Object { [int]$_.Id -ne [int]$conf.Id })
    # a new destination beside others is saved by its Assign window, which opens after this one
    $okTip = $(if ([int]$conf.Id -lt 1 -and $others.Count -gt 0) { 'Its Assign window opens next; saved with the OK there' } else { 'Saves the settings for the whole team' })
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'OK'; Result = 'OK'; Width = 90; Colour = 'LightGreen'; Tip = $okTip }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $says = New-Object System.Windows.Forms.Label
    $says.AutoSize = $false; $says.AutoEllipsis = $true; $says.ForeColor = 'Firebrick'
    $says.Location = New-Object System.Drawing.Point(12, 13); $says.Size = New-Object System.Drawing.Size(880, 20)
    $bar.Panel.Controls.Add($says)
    $label = {
        param($Parent, [string]$Caption, [int]$Left, [int]$Top)
        $l = New-Object System.Windows.Forms.Label
        $l.Text = $Caption; $l.AutoSize = $true; $l.Location = New-Object System.Drawing.Point($Left, ($Top + 3))
        $Parent.Controls.Add($l)
    }
    # ---- where to ----
    $to = New-Object System.Windows.Forms.GroupBox
    $to.Text = 'SYSLOG SERVER'; $to.Location = New-Object System.Drawing.Point(14, 12); $to.Size = New-Object System.Drawing.Size(400, 294)
    & $label $to 'Name' 14 28
    $name = New-Object System.Windows.Forms.TextBox
    $name.Location = New-Object System.Drawing.Point(150, 28); $name.Width = 232; $name.MaxLength = 40; $name.Text = [string]$conf.Name
    $script:Gui['Tips'].SetToolTip($name, 'What the lists call this destination; empty = its server')
    & $label $to 'Server' 14 60
    $server = New-Object System.Windows.Forms.TextBox
    $server.Location = New-Object System.Drawing.Point(150, 60); $server.Width = 232; $server.MaxLength = 253; $server.Text = [string]$conf.Server
    & $label $to 'Port' 14 92
    $port = New-Object System.Windows.Forms.NumericUpDown
    $port.Location = New-Object System.Drawing.Point(150, 92); $port.Width = 80; $port.Minimum = 1; $port.Maximum = 65535; $port.Value = [math]::Min(65535, [math]::Max(1, [int]$conf.Port))
    & $label $to 'Protocol' 14 124
    $protocol = New-Object System.Windows.Forms.ComboBox
    $protocol.DropDownStyle = 'DropDownList'; $protocol.Location = New-Object System.Drawing.Point(150, 124); $protocol.Width = 80
    [void]$protocol.Items.AddRange([object[]]@('tcp', 'udp', 'tls'))
    $protocol.SelectedItem = [string]$conf.Protocol; if ($protocol.SelectedIndex -lt 0) { $protocol.SelectedIndex = 0 }
    $plain = New-Object System.Windows.Forms.Label
    $plain.AutoSize = $true; $plain.Location = New-Object System.Drawing.Point(240, 127); $plain.ForeColor = 'DimGray'
    $fallback = New-GuiSwitch -Text 'UDP when it does not answer' -Tip 'After three failed connections, until one gets through'
    $fallback.Location = New-Object System.Drawing.Point(14, 158); $fallback.Checked = [bool]$conf.UdpFallback
    & $label $to 'UDP port' 14 192
    $udpPort = New-Object System.Windows.Forms.NumericUpDown
    $udpPort.Location = New-Object System.Drawing.Point(150, 192); $udpPort.Width = 80; $udpPort.Minimum = 1; $udpPort.Maximum = 65535; $udpPort.Value = [math]::Min(65535, [math]::Max(1, [int]$conf.UdpPort))
    & $label $to 'Name in the certificate' 14 224
    $tlsName = New-Object System.Windows.Forms.TextBox
    $tlsName.Location = New-Object System.Drawing.Point(150, 224); $tlsName.Width = 232; $tlsName.MaxLength = 253; $tlsName.Text = [string]$conf.TlsName
    $script:Gui['Tips'].SetToolTip($tlsName, 'tls: empty = the server name above')
    & $label $to 'Certificate SHA256' 14 256
    $tlsPin = New-Object System.Windows.Forms.TextBox
    $tlsPin.Location = New-Object System.Drawing.Point(150, 256); $tlsPin.Width = 232; $tlsPin.MaxLength = 100; $tlsPin.Text = [string]$conf.TlsPin
    $script:Gui['Tips'].SetToolTip($tlsPin, 'tls: accept this one certificate only; empty = any valid one')
    $to.Controls.AddRange(@($name, $server, $port, $protocol, $plain, $fallback, $udpPort, $tlsName, $tlsPin))
    # ---- how a message looks ----
    $how = New-Object System.Windows.Forms.GroupBox
    $how.Text = 'MESSAGE FORMAT'; $how.Location = New-Object System.Drawing.Point(14, 316); $how.Size = New-Object System.Drawing.Size(400, 160)
    & $label $how 'Header' 14 28
    $format = New-Object System.Windows.Forms.ComboBox
    $format.DropDownStyle = 'DropDownList'; $format.Location = New-Object System.Drawing.Point(150, 28); $format.Width = 232
    [void]$format.Items.AddRange([object[]]@('rfc5424', 'rfc3164'))
    $format.SelectedItem = [string]$conf.Format; if ($format.SelectedIndex -lt 0) { $format.SelectedIndex = 0 }
    & $label $how 'The event as' 14 60
    $body = New-Object System.Windows.Forms.ComboBox
    $body.DropDownStyle = 'DropDownList'; $body.Location = New-Object System.Drawing.Point(150, 60); $body.Width = 232
    [void]$body.Items.AddRange([object[]]@('json', 'keyvalue', 'snare', 'xml', 'cef'))
    $body.SelectedItem = [string]$conf.Body; if ($body.SelectedIndex -lt 0) { $body.SelectedIndex = 0 }
    $script:Gui['Tips'].SetToolTip($body, 'json, name=value, Snare, the event''s XML (Splunk) or CEF (Cortex)')
    $description = New-GuiSwitch -Text 'Add the description of the event' -Tip 'The text Event Viewer shows; makes a line much longer'
    $description.Location = New-Object System.Drawing.Point(14, 94); $description.Checked = [bool]$conf.Description
    $formatGuide = New-Object System.Windows.Forms.Button
    $formatGuide.Text = 'Format guide'; $formatGuide.Size = New-Object System.Drawing.Size(120, 28); $formatGuide.Location = New-Object System.Drawing.Point(262, 122)
    Set-ButtonFace -Button $formatGuide
    $script:Gui['Tips'].SetToolTip($formatGuide, 'Header and form of a message, by the product that reads it')
    $how.Controls.AddRange(@($format, $body, $description, $formatGuide))
    # ---- how much ----
    $limits = New-Object System.Windows.Forms.GroupBox
    $limits.Text = 'LIMITS'; $limits.Location = New-Object System.Drawing.Point(14, 486); $limits.Size = New-Object System.Drawing.Size(400, 128)
    & $label $limits 'Events a second at most' 14 28
    $maxRate = New-Object System.Windows.Forms.NumericUpDown
    $maxRate.Location = New-Object System.Drawing.Point(230, 28); $maxRate.Width = 80; $maxRate.Minimum = 1; $maxRate.Maximum = 5000; $maxRate.Value = [math]::Min(5000, [math]::Max(1, [int]$conf.MaxPerSecond))
    & $label $limits 'Older events at the first start (hours)' 14 60
    $backfill = New-Object System.Windows.Forms.NumericUpDown
    $backfill.Location = New-Object System.Drawing.Point(230, 60); $backfill.Width = 80; $backfill.Minimum = 0; $backfill.Maximum = 8760; $backfill.Value = [math]::Min(8760, [math]::Max(0, [int]$conf.BackfillHours))
    $script:Gui['Tips'].SetToolTip($backfill, '0 = only what is written after the task first starts on a server')
    & $label $limits 'UDP message at most (bytes)' 14 92
    $udpMax = New-Object System.Windows.Forms.NumericUpDown
    $udpMax.Location = New-Object System.Drawing.Point(230, 92); $udpMax.Width = 80; $udpMax.Minimum = 480; $udpMax.Maximum = 8000; $udpMax.Increment = 100; $udpMax.Value = [math]::Min(8000, [math]::Max(480, [int]$conf.UdpMaxBytes))
    $script:Gui['Tips'].SetToolTip($udpMax, 'A longer event is cut. Over about 1,400 a datagram travels in parts')
    $limits.Controls.AddRange(@($maxRate, $backfill, $udpMax))
    # ---- what ----
    $what = New-Object System.Windows.Forms.GroupBox
    $what.Text = 'EVENTS TO SEND'; $what.Location = New-Object System.Drawing.Point(428, 12); $what.Size = New-Object System.Drawing.Size(664, 608)
    $list = New-Object System.Windows.Forms.ListView
    $list.View = 'Details'; $list.CheckBoxes = $true; $list.FullRowSelect = $true; $list.GridLines = $true; $list.HideSelection = $false; $list.MultiSelect = $false; $list.ShowItemToolTips = $true
    $list.Location = New-Object System.Drawing.Point(12, 24); $list.Size = New-Object System.Drawing.Size(640, 538)
    [void]$list.Columns.Add('Category', 322); [void]$list.Columns.Add('From', 50); [void]$list.Columns.Add('Event logs', 244)
    foreach ($c in @(Get-SyslogCategories -Settings $conf)) {
        $it = New-Object System.Windows.Forms.ListViewItem([string]$c.Name)
        [void]$it.SubItems.Add([string]$c.Source)
        [void]$it.SubItems.Add((@($c.Logs | ForEach-Object { ($_ -replace '^Microsoft-Windows-', '') }) -join '; '))
        $it.Tag = [string]$c.Id; $it.Checked = [bool]$c.Ticked; $it.ToolTipText = [string]$c.About
        [void]$list.Items.Add($it)
    }
    $count = New-Object System.Windows.Forms.Label
    $count.AutoSize = $true; $count.Location = New-Object System.Drawing.Point(12, 576); $count.ForeColor = 'DimGray'
    $categoryGuide = New-Object System.Windows.Forms.Button
    $categoryGuide.Text = 'Category guide'; $categoryGuide.Size = New-Object System.Drawing.Size(120, 28); $categoryGuide.Location = New-Object System.Drawing.Point(402, 570)
    Set-ButtonFace -Button $categoryGuide
    $script:Gui['Tips'].SetToolTip($categoryGuide, 'What each category selects, and what the ASD defaults tick')
    $asd = New-Object System.Windows.Forms.Button
    $asd.Text = 'ASD defaults'; $asd.Size = New-Object System.Drawing.Size(120, 28); $asd.Location = New-Object System.Drawing.Point(532, 570)
    Set-ButtonFace -Button $asd
    $script:Gui['Tips'].SetToolTip($asd, 'Ticks ASD''s categories as ASD enables them; the others as shipped')
    $what.Controls.AddRange(@($list, $count, $categoryGuide, $asd))
    $dlg.Controls.AddRange(@($to, $how, $limits, $what))
    $dlg.AcceptButton = $bar.Buttons[0]; $dlg.CancelButton = $bar.Buttons[1]
    $state = @{ Form = $dlg; Task = $Task; Destination = $conf; Others = $others
        Name = $name; Server = $server; Port = $port; Protocol = $protocol; Plain = $plain; Fallback = $fallback; UdpPort = $udpPort; TlsName = $tlsName; TlsPin = $tlsPin
        Format = $format; Body = $body; Description = $description; MaxPerSecond = $maxRate; Backfill = $backfill; UdpMaxBytes = $udpMax; Categories = $list; Count = $count; Says = $says
        OK = $bar.Buttons[0]; AsdButton = $asd; FormatGuide = $formatGuide; CategoryGuide = $categoryGuide; Snare = $false; FormatWas = ''; DescriptionWas = $false }
    $dlg.Tag = $state
    $protocol.Add_SelectedIndexChanged({ $f = $this.FindForm(); if ($f -and $f.Tag) { Update-TaskSettingsForm -State $f.Tag } })
    $body.Add_SelectedIndexChanged({ $f = $this.FindForm(); if ($f -and $f.Tag) { Update-TaskSettingsForm -State $f.Tag } })
    $fallback.Add_CheckedChanged({ $f = $this.FindForm(); if ($f -and $f.Tag) { Update-TaskSettingsForm -State $f.Tag } })
    $list.Add_ItemChecked({ $f = $this.FindForm(); if ($f -and $f.Tag) { Update-TaskSettingsForm -State $f.Tag } })
    $asd.Add_Click({
        $st = $this.FindForm().Tag
        $on = @{}; foreach ($c in @(Get-SyslogCategories)) { $on[$c.Id] = [bool]$c.On }
        foreach ($it in @($st.Categories.Items)) { $it.Checked = [bool]$on[[string]$it.Tag] }
    })
    $formatGuide.Add_Click({ Show-TaskGuide -Form $this.FindForm() -Kind 'Format' })
    $categoryGuide.Add_Click({ Show-TaskGuide -Form $this.FindForm() -Kind 'Category' })
    # OK with something wrong: the window stays and says what; where it is the syslog server, the cursor goes there
    $dlg.Add_FormClosing({
        $st = $this.Tag
        if (-not $st -or $this.DialogResult -ne [System.Windows.Forms.DialogResult]::OK) { return }
        $wrong = Get-TaskDestinationProblem -Settings (Read-TaskSettingsForm -State $st) -Others $st.Others
        if ($wrong) { $st.Says.Text = $wrong; $_.Cancel = $true; if ($wrong -like 'Syslog server:*') { $null = $st.Server.Focus() } }
    })
    Update-TaskSettingsForm -State $state
    return $state
}

function Update-TaskSettingsForm {
    # What follows from the protocol picked: whether what is sent is encrypted, and which boxes belong to it; what
    # follows from the form of the event; and the count of ticked categories.
    param($State)
    # a Snare line has a header of its own and is the description of the event: the two boxes show that and cannot
    # be changed; with another form they are back as they were
    $asSnare = ([string]$State.Body.SelectedItem -eq 'snare')
    if ($asSnare -and -not $State.Snare) {
        $State.FormatWas = [string]$State.Format.SelectedItem; $State.DescriptionWas = [bool]$State.Description.Checked
        $State.Format.SelectedItem = 'rfc3164'; $State.Description.Checked = $true
    } elseif (-not $asSnare -and $State.Snare) {
        $State.Format.SelectedItem = [string]$State.FormatWas; $State.Description.Checked = [bool]$State.DescriptionWas
    }
    $State.Snare = $asSnare
    $State.Format.Enabled = (-not $asSnare); $State.Description.Enabled = (-not $asSnare)
    $picked = [string]$State.Protocol.SelectedItem
    $State.Plain.Text = $(if ($picked -eq 'tls') { 'encrypted (TLS 1.2)' } else { 'not encrypted' })
    $State.Fallback.Enabled = ($picked -ne 'udp')
    $State.UdpPort.Enabled = ($picked -ne 'udp' -and $State.Fallback.Checked)
    $State.UdpMaxBytes.Enabled = ($picked -eq 'udp' -or $State.Fallback.Checked)
    $State.TlsName.Enabled = ($picked -eq 'tls'); $State.TlsPin.Enabled = ($picked -eq 'tls')
    $State.Count.Text = ('{0} of {1} ticked' -f $State.Categories.CheckedItems.Count, $State.Categories.Items.Count)
    $State.Says.Text = ''
}

function Read-TaskSettingsForm {
    # The destination as its window holds it: the settings of the boxes, and who sends to it as it was when the
    # window opened.
    param($State)
    $out = ConvertTo-TaskDestination -Saved $State.Destination
    $out.Name = ([string]$State.Name.Text).Trim()
    $out.Server = ([string]$State.Server.Text).Trim(); $out.Port = [int]$State.Port.Value; $out.Protocol = [string]$State.Protocol.SelectedItem
    $out.UdpFallback = [bool]$State.Fallback.Checked; $out.UdpPort = [int]$State.UdpPort.Value; $out.UdpMaxBytes = [int]$State.UdpMaxBytes.Value
    $out.TlsName = ([string]$State.TlsName.Text).Trim(); $out.TlsPin = (([string]$State.TlsPin.Text) -replace '[^0-9A-Fa-f]', '').ToUpper()
    $out.Format = [string]$State.Format.SelectedItem; $out.Body = [string]$State.Body.SelectedItem; $out.Description = [bool]$State.Description.Checked
    $out.MaxPerSecond = [int]$State.MaxPerSecond.Value; $out.BackfillHours = [int]$State.Backfill.Value
    $out.Categories = @(foreach ($it in @($State.Categories.Items)) { if ($it.Checked) { [string]$it.Tag } })
    return $out
}

function Request-TaskDestination {
    # The window of one destination, shown.  The destination as the window held it when it was closed with OK -
    # nothing is saved here - else $null.
    param($Task, $Destination = $null, $Owner = $null)
    $st = New-TaskSettingsForm -Task $Task -Destination $Destination
    try {
        $answer = $(if ($Owner) { $st.Form.ShowDialog($Owner) } else { $st.Form.ShowDialog() })
        if ($answer -ne 'OK') { return $null }
        return (Read-TaskSettingsForm -State $st)
    } finally { $st.Form.Dispose() }
}

function Save-TaskDestination {
    # One destination as its window held it, saved (Save-TaskSettings), with a line in the log.  Its Id.
    param($Task, $Settings)
    $id = [int](Save-TaskSettings -TaskId $Task.Id -Settings $Settings -PassThru)
    Write-PatchLog ('Task Scheduler: destination "{0}" of "{1}" saved by {2} - sends to {3}, {4} categories ticked' -f (Get-TaskDestinationName -Destination $Settings), $Task.Name, (Get-OperatorIdentity), (Get-TaskTargetText -Settings $Settings), @($Settings.Categories).Count) 'INFO'
    return $id
}

function Show-TaskSettingsDialog {
    # The window of one destination, shown, and the destination saved when it is closed with OK.  Its Id then,
    # else 0.
    param($Task, $Destination = $null, $Owner = $null)
    $held = Request-TaskDestination -Task $Task -Destination $Destination -Owner $Owner
    if ($null -eq $held) { return 0 }
    return (Save-TaskDestination -Task $Task -Settings $held)
}

# ---------------------------------------------------------------------
#  THE DESTINATIONS OF THE TASK (the "Settings..." button) AND WHO SENDS
#  TO EACH (its "Assign..." button)
# ---------------------------------------------------------------------
function Get-TaskSendsSummary {
    # Where the servers of one group file send to, in a cell: the destinations where all of them send to the same,
    # else each set of destinations with how many servers send to it.  -Texts: one for each server - its destinations
    # in a word, '' for none.
    param([string[]]$Texts = @())
    $sets = [ordered]@{}
    foreach ($t in @($Texts)) {
        $k = [string]$t
        if (-not $k) { $k = 'nothing' }
        if (-not $sets.Contains($k)) { $sets[$k] = 0 }
        $sets[$k] = 1 + [int]$sets[$k]
    }
    if ($sets.Count -eq 0) { return '' }
    if ($sets.Count -eq 1) { return [string]@($sets.Keys)[0] }
    return (@($sets.Keys | ForEach-Object { '{0} ({1})' -f $_, $sets[$_] }) -join '; ')
}

function Get-TaskGroupSends {
    # The group files with where their servers send to as the list of destinations stands: Group, Servers, 'Sends
    # to'.  No server is named.
    param($Routing)
    $rows = @()
    foreach ($g in @($script:Groups)) {
        if (-not $g) { continue }
        $texts = @(foreach ($s in @($g.Servers)) { (@((Get-TaskPlan -Server $s -Routing $Routing).Wanted | ForEach-Object { Get-TaskDestinationName -Destination $_ }) -join ' + ') })
        $rows += [pscustomobject]@{ Group = [string]$g.Name; Servers = @($g.Servers).Count; 'Sends to' = (Get-TaskSendsSummary -Texts $texts) }
    }
    return $rows
}

function New-TaskDestinationsForm {
    # Settings... of Task Scheduler: the destinations of the task, one row each in the order of the list
    # (Get-TaskDestinationRows), and under them the group files with where their servers send to
    # (Get-TaskGroupSends) - no server is listed by name.  Add destination..., Edit..., Assign... and Remove act at
    # once; the window stays open.  -Group: the group file the Task Scheduler window shows, for the Assign window.
    # Returns its state: Form, Task, Group, Destinations, Groups, Status, Add, Edit, Assign, Remove, Close, Buttons,
    # Busy, Select (the Id of the destination to select at the next fill) and Changed ($true once something was
    # saved).
    param([Parameter(Mandatory = $true)]$Task, [string]$Group = '')
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Settings: ' + [string]$Task.Name
    $dlg.Size = New-Object System.Drawing.Size(1120, 600); $dlg.StartPosition = 'CenterParent'; $dlg.MinimizeBox = $false
    $dlg.MinimumSize = New-Object System.Drawing.Size(860, 420)
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(
        @{ Text = 'Add destination...'; Width = 140; Tip = 'Another syslog server, with events and servers of its own' },
        @{ Text = 'Edit...'; Width = 80; Tip = 'Where the selected destination sends to, and which events' },
        @{ Text = 'Assign...'; Width = 90; Tip = 'The group files and servers that send to the selected one' },
        @{ Text = 'Remove'; Width = 80; Tip = 'Takes the selected destination out of the list' },
        @{ Text = 'Close'; Result = 'Cancel'; Width = 90 })
    $status = New-Object System.Windows.Forms.Label
    $status.AutoSize = $false; $status.AutoEllipsis = $true; $status.ForeColor = 'DimGray'
    $status.Location = New-Object System.Drawing.Point(10, 13); $status.Size = New-Object System.Drawing.Size([Math]::Max(60, $bar.Buttons[0].Left - 20), 20); $status.Anchor = 'Top, Left, Right'
    $bar.Panel.Controls.Add($status)
    $split = New-Object System.Windows.Forms.SplitContainer
    $split.Dock = 'Fill'; $split.Orientation = 'Horizontal'
    $lists = @()
    foreach ($spec in @(
            @{ Title = 'DESTINATIONS'; Panel = $split.Panel1; Columns = @(@('Destination', 170), @('Sends to', 340), @('Message', 110), @('Events', 130), @('For', 270), @('Servers', 70)); Fill = 4 },
            @{ Title = 'GROUP FILES'; Panel = $split.Panel2; Columns = @(@('Group', 240), @('Servers', 70), @('Sends to', 780)); Fill = 2 })) {
        $view = New-Object System.Windows.Forms.ListView
        $view.View = 'Details'; $view.FullRowSelect = $true; $view.GridLines = $true; $view.HideSelection = $false; $view.MultiSelect = $false; $view.Dock = 'Fill'; $view.ShowItemToolTips = $true
        foreach ($c in @($spec.Columns)) { [void]$view.Columns.Add([string]$c[0], [int]$c[1]) }
        $view.Columns[[int]$spec.Fill].Tag = 'fill:200'   # takes the spare width of a wider window (Resize-GridFillColumn, 07-Gui.ps1)
        $view.Add_Resize({ Resize-GridFillColumn -Grid $this })
        $head = New-Object System.Windows.Forms.Label
        $head.Dock = 'Top'; $head.Height = 24; $head.Text = [string]$spec.Title; $head.Padding = New-Object System.Windows.Forms.Padding(4, 6, 0, 0)
        $head.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
        $spec.Panel.Controls.Add($view); $spec.Panel.Controls.Add($head); $view.BringToFront()
        $lists += $view
    }
    $dlg.Controls.Add($split)
    $split.BringToFront()   # the lists fill what the button bar leaves
    try { $split.SplitterDistance = 200 } catch { }
    $dlg.CancelButton = $bar.Buttons[4]
    $state = @{ Form = $dlg; Task = $Task; Group = $Group; Destinations = $lists[0]; Groups = $lists[1]; Status = $status
        Add = $bar.Buttons[0]; Edit = $bar.Buttons[1]; Assign = $bar.Buttons[2]; Remove = $bar.Buttons[3]; Close = $bar.Buttons[4]
        Buttons = @($bar.Buttons[0..3]); Busy = $false; Select = -1; Changed = $false }
    $dlg.Tag = $state
    $dlg.Add_FormClosing({ if ($this.Tag.Busy) { $_.Cancel = $true } })
    $dlg.Add_Shown({ Update-TaskDestinationsButtons -State $this.Tag })
    $lists[0].Add_SelectedIndexChanged({ Update-TaskDestinationsButtons -State $this.FindForm().Tag })
    $lists[0].Add_DoubleClick({ $st = $this.FindForm().Tag; if ($st.Edit.Enabled) { Invoke-TaskDestinationsAction -State $st -Action 'Edit' } })
    $bar.Buttons[0].Add_Click({ Invoke-TaskDestinationsAction -State $this.FindForm().Tag -Action 'Add' })
    $bar.Buttons[1].Add_Click({ Invoke-TaskDestinationsAction -State $this.FindForm().Tag -Action 'Edit' })
    $bar.Buttons[2].Add_Click({ Invoke-TaskDestinationsAction -State $this.FindForm().Tag -Action 'Assign' })
    $bar.Buttons[3].Add_Click({ Invoke-TaskDestinationsAction -State $this.FindForm().Tag -Action 'Remove' })
    Update-TaskDestinationsWindow -State $state
    return $state
}

function Update-TaskDestinationsWindow {
    # Fills both lists of the settings of the task.  The cells in colour are something to act on: a destination
    # without a syslog server, and one that no server sends to.  The destination that was selected stays selected;
    # where none was, the first is.
    param($State)
    $routing = Get-TaskRouting -TaskId $State.Task.Id
    $list = $State.Destinations
    $keep = [int]$State.Select
    if ($keep -lt 0) { $keep = Get-TaskDestinationsPickedId -State $State }
    $State.Select = -1
    $list.BeginUpdate()
    try {
        $list.Items.Clear()
        foreach ($r in @(Get-TaskDestinationRows -Routing $routing)) {
            $it = New-Object System.Windows.Forms.ListViewItem([string]$r.Destination)
            foreach ($v in @([string]$r.'Sends to', [string]$r.Message, [string]$r.Events, [string]$r.For, [string]$r.Servers)) { [void]$it.SubItems.Add($v) }
            $it.Tag = [int]$r.Id; $it.ToolTipText = [string]$r.For
            $it.UseItemStyleForSubItems = $false
            if ([string]$r.'Sends to' -eq 'not set') { $it.SubItems[1].BackColor = [System.Drawing.Color]::Khaki }
            if ([int]$r.Servers -eq 0 -and [int]$r.Id -gt 0) { $it.SubItems[4].BackColor = [System.Drawing.Color]::Khaki }
            [void]$list.Items.Add($it)
            if ($keep -ge 0 -and [int]$r.Id -eq $keep) { $it.Selected = $true }
        }
        if ($list.Items.Count -gt 0 -and @($list.Items | Where-Object { $_.Selected }).Count -eq 0) { $list.Items[0].Selected = $true }
    } finally { $list.EndUpdate() }
    $grp = $State.Groups
    $grp.BeginUpdate()
    try {
        $grp.Items.Clear()
        foreach ($r in @(Get-TaskGroupSends -Routing $routing)) {
            $it = New-Object System.Windows.Forms.ListViewItem([string]$r.Group)
            foreach ($v in @([string]$r.Servers, [string]$r.'Sends to')) { [void]$it.SubItems.Add($v) }
            [void]$grp.Items.Add($it)
        }
    } finally { $grp.EndUpdate() }
    Update-TaskDestinationsButtons -State $State
}

function Update-TaskDestinationsButtons {
    # Edit... acts on the destination selected; Assign... and Remove on one that is saved - the row shown while
    # nothing is saved yet is first given its settings with Edit...
    param($State)
    if ($State.Busy) { return }
    $id = Get-TaskDestinationsPickedId -State $State
    $State.Add.Enabled = $true; $State.Edit.Enabled = ($id -ge 0); $State.Assign.Enabled = ($id -gt 0); $State.Remove.Enabled = ($id -gt 0)
}

function Get-TaskDestinationsPickedId {
    # The Id of the destination selected in the settings of the task: 0 for the row shown while nothing is saved
    # yet, -1 where no row is selected.  Asked of the rows themselves: a list that is not on screen yet knows its
    # selected rows that way only.
    param($State)
    $hit = @($State.Destinations.Items | Where-Object { $_.Selected })[0]
    if (-not $hit) { return -1 }
    return [int]$hit.Tag
}

function Get-TaskDestinationsSelection {
    # The destination selected in the settings of the task - as the list holds it now - or $null.  The row shown
    # while nothing is saved yet is the unset one.
    param($State)
    $id = Get-TaskDestinationsPickedId -State $State
    if ($id -lt 0) { return $null }
    return @(Get-TaskDestinations -TaskId $State.Task.Id -OrUnset | Where-Object { [int]$_.Id -eq $id })[0]
}

function Invoke-TaskDestinationsAction {
    # One press in the settings of the task; then both lists are filled again.  Add destination... opens the window
    # of a new one.  The first destination of a list is for every server and is saved by that window.  A further one
    # is for the servers its Assign window gives it, which opens next: the destination is saved when that window
    # too is closed with OK (Save-TaskAssignForm) - Cancel in either adds nothing, and the list and its next Id are
    # as they were.  Remove asks first; nothing on a server changes by it.
    param($State, [ValidateSet('Add', 'Edit', 'Assign', 'Remove')][string]$Action)
    if ($State.Busy) { return }
    $State.Busy = $true
    foreach ($b in @($State.Buttons)) { $b.Enabled = $false }
    $State.Status.Text = ''
    try {
        $picked = Get-TaskDestinationsSelection -State $State
        switch ($Action) {
            'Add' {
                $saved = @(Get-TaskDestinations -TaskId $State.Task.Id)
                $fresh = ConvertTo-TaskDestination -Saved $null
                $fresh['Every'] = ($saved.Count -eq 0)
                $held = Request-TaskDestination -Task $State.Task -Destination $fresh -Owner $State.Form
                if ($null -ne $held) {
                    if ($saved.Count -eq 0) { $State.Select = Save-TaskDestination -Task $State.Task -Settings $held; $State.Changed = $true }
                    elseif (Show-TaskAssignDialog -Task $State.Task -Destination $held -Group ([string]$State.Group) -Owner $State.Form) {
                        $State.Select = [int]@(Get-TaskDestinations -TaskId $State.Task.Id)[-1].Id; $State.Changed = $true
                    } else { $State.Status.Text = ('"{0}" was not added: its Assign window was cancelled.' -f (Get-TaskDestinationName -Destination $held)) }
                }
            }
            'Edit' { if ($picked) { $id = Show-TaskSettingsDialog -Task $State.Task -Destination $picked -Owner $State.Form; if ($id -gt 0) { $State.Changed = $true; $State.Select = $id } } }
            'Assign' { if ($picked -and [int]$picked.Id -gt 0 -and (Show-TaskAssignDialog -Task $State.Task -Destination $picked -Group ([string]$State.Group) -Owner $State.Form)) { $State.Changed = $true; $State.Select = [int]$picked.Id } }
            'Remove' {
                if ($picked -and [int]$picked.Id -gt 0) {
                    $name = Get-TaskDestinationName -Destination $picked
                    $a = Show-PatcherMessage -Title 'Remove a destination' -Buttons 'YesNo' -Icon 'Warning' -Default 'Button2' -Text ("Remove the destination ""{0}"" ({1}) from the list?`n`nNothing on a server changes by this: a server that has its task goes on sending there. The window then shows such a server as one to act on, and Deploy and start or Remove takes the task away." -f $name, (Get-TaskTargetText -Settings $picked))
                    if ($a -eq 'Yes' -and (Remove-TaskDestination -TaskId $State.Task.Id -Id ([int]$picked.Id))) {
                        $State.Changed = $true
                        Write-PatchLog ('Task Scheduler: destination "{0}" ({1}) of "{2}" removed from the list by {3}' -f $name, (Get-TaskTargetText -Settings $picked), $State.Task.Name, (Get-OperatorIdentity)) 'INFO'
                    }
                }
            }
        }
    } catch {
        Write-PatchLog ('Task Scheduler settings ({0}): {1}' -f $Action, (Get-ShortError $_)) 'ERROR'
        $State.Status.Text = ('{0} failed: {1}' -f $Action, (Get-ShortError $_))
    } finally {
        $State.Busy = $false
        if (-not $State.Form.IsDisposed) { Update-TaskDestinationsWindow -State $State }
    }
}

function Show-TaskDestinationsDialog {
    # The settings of the task, shown.  $true when something was saved.
    param($Task, [string]$Group = '', $Owner = $null)
    $st = New-TaskDestinationsForm -Task $Task -Group $Group
    try {
        if ($Owner) { [void]$st.Form.ShowDialog($Owner) } else { [void]$st.Form.ShowDialog() }
        return [bool]$st.Changed
    } finally { $st.Form.Dispose() }
}

function New-TaskAssignForm {
    # Who sends to a destination (Assign... in the settings of the task).  On the left the group files, a tick box
    # each - ticked when the destination is for every server of the file - with how many servers the file has, how
    # many of them the destination names, and the other destinations the file is ticked for; under them "Every other
    # server".  On the right the servers of the group file that is selected, a tick box each - ticked when the
    # destination names that server - and where each sends to with the window as it stands
    # (Update-TaskAssignServers).  The Server box ticks a server by its name: a part of the name is enough while one
    # server has it (Add-TaskAssignServer).  A last row on the left, "(in no group file)", is there while the
    # destination names a server that no group file lists any more: its tick is taken away there.
    # A group file and a server may be for more than one destination; a server sends to
    # $script:TaskDestinationsPerServer at most, and OK with more for any server keeps the window open and says
    # which (Get-TaskAssignProblem).
    # -Destination: one of the list, or one that is not saved yet (Id 0, from Add destination...): the title says
    # "(new)", and OK saves it as the last of the list with who sends to it (Save-TaskAssignForm).
    # -Group: the group file shown first where the destination names no server yet.
    # Returns its state: Form, Task, Destination, Groups, Servers, ServersHead, Group (the group file shown, '' for
    # the row of the servers in none), Named (a server's name as lists compare it -> the name, for the servers the
    # destination names), Seen (those keys in the order they came), Members (a group file -> its servers), InGroups,
    # Every, Pick, AddOne, PickSays, Listed, Says, OK, Ready ($true once the window is on screen: a list tells of
    # every tick while it is being put there) and Filling.
    param([Parameter(Mandatory = $true)]$Task, [Parameter(Mandatory = $true)]$Destination, [string]$Group = '')
    $mine = [int]$Destination.Id
    $others = @(Get-TaskDestinations -TaskId $Task.Id | Where-Object { [int]$_.Id -ne $mine })
    $dlg = New-ToolkitDialogForm
    $dlg.Text = ('Assign: {0}{1}' -f (Get-TaskDestinationName -Destination $Destination), $(if ($mine -lt 1) { ' (new)' } else { '' }))
    $dlg.Size = New-Object System.Drawing.Size(1080, 552); $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $heads = @()
    foreach ($h in @(@('Group files', 16), @('Servers', 512))) {
        $l = New-Object System.Windows.Forms.Label; $l.Text = [string]$h[0]; $l.Location = New-Object System.Drawing.Point([int]$h[1], 12); $l.AutoSize = $true
        $l.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold); $heads += $l
    }
    # both lists: a tick is set on its box only, a click on a row of the group files shows its servers
    $lists = @()
    foreach ($spec in @(
            @{ At = @(16, 34, 480, 356); Columns = @(@('Group file', 160), @('Servers', 56), @('By name', 60), @('Also for', 183)) },
            @{ At = @(512, 34, 536, 320); Columns = @(@('Server', 240), @('Sends to', 275)) })) {
        $view = New-Object System.Windows.Forms.ListView
        $view.View = 'Details'; $view.FullRowSelect = $true; $view.GridLines = $true; $view.HideSelection = $false; $view.MultiSelect = $false; $view.CheckBoxes = $true; $view.ShowItemToolTips = $true
        $view.Location = New-Object System.Drawing.Point([int]$spec.At[0], [int]$spec.At[1]); $view.Size = New-Object System.Drawing.Size([int]$spec.At[2], [int]$spec.At[3])
        foreach ($c in @($spec.Columns)) { [void]$view.Columns.Add([string]$c[0], [int]$c[1]) }
        Set-GridTickOnBoxOnly -Grid $view
        $lists += $view
    }
    # the servers of each group file, every server a group file lists, and the servers the destination names
    $members = @{}; $inGroups = @{}; $listed = @()
    foreach ($g in @($script:Groups)) {
        if (-not $g -or -not [string]$g.Name) { continue }
        $names = @(Get-UniqueNames @($g.Servers))
        $members[[string]$g.Name] = $names
        foreach ($s in $names) { $inGroups[(Get-AccountServerKey -Name $s)] = $true }
        $listed += $names
    }
    $listed = @(Get-UniqueNames $listed)
    $named = @{}; $seen = @()
    foreach ($s in @($Destination.Servers)) { $k = Get-AccountServerKey -Name $s; if ($k -and -not $named.ContainsKey($k)) { $named[$k] = [string]$s; $seen += $k } }
    $keys = @()
    foreach ($g in @($script:Groups)) {
        if (-not $g -or -not [string]$g.Name) { continue }
        $also = (@($others | Where-Object { @($_.Groups) -contains [string]$g.Name } | ForEach-Object { Get-TaskDestinationName -Destination $_ }) -join ', ')
        $it = New-Object System.Windows.Forms.ListViewItem([string]$g.Name)
        foreach ($v in @([string]@($members[[string]$g.Name]).Count, '0', $also)) { [void]$it.SubItems.Add($v) }
        $it.Tag = [string]$g.Name; $it.ToolTipText = $also; $it.Checked = (@($Destination.Groups) -contains [string]$g.Name)
        [void]$lists[0].Items.Add($it)
        $keys += [string]$g.Name
    }
    if (@($seen | Where-Object { -not $inGroups.ContainsKey($_) }).Count -gt 0) {
        $it = New-Object System.Windows.Forms.ListViewItem('(in no group file)')
        foreach ($v in @('0', '0', '')) { [void]$it.SubItems.Add($v) }
        $it.Tag = ''
        [void]$lists[0].Items.Add($it)
    }
    $every = New-Object System.Windows.Forms.CheckBox
    $every.Location = New-Object System.Drawing.Point(18, 400); $every.AutoSize = $true
    $alsoEvery = @($others | Where-Object { $_.Every } | ForEach-Object { Get-TaskDestinationName -Destination $_ })
    $every.Text = 'Every other server' + $(if ($alsoEvery.Count -gt 0) { ' - also for ' + ($alsoEvery -join ', ') } else { '' })
    $every.Checked = [bool]$Destination.Every
    # a server by its name: the box offers the servers of the group files as their names are typed
    $pickLabel = New-Object System.Windows.Forms.Label
    $pickLabel.Text = 'Server'; $pickLabel.Location = New-Object System.Drawing.Point(512, 368); $pickLabel.AutoSize = $true
    $pick = New-Object System.Windows.Forms.TextBox
    $pick.Location = New-Object System.Drawing.Point(562, 364); $pick.Size = New-Object System.Drawing.Size(374, 23); $pick.MaxLength = 253
    $pick.AutoCompleteMode = 'SuggestAppend'; $pick.AutoCompleteSource = 'CustomSource'
    if ($listed.Count -gt 0) { $pick.AutoCompleteCustomSource.AddRange([string[]]$listed) }
    $addOne = New-Object System.Windows.Forms.Button
    $addOne.Text = 'Tick server'; $addOne.Location = New-Object System.Drawing.Point(944, 362); $addOne.Size = New-Object System.Drawing.Size(104, 28)
    Set-ButtonFace -Button $addOne
    $pickSays = New-Object System.Windows.Forms.Label
    $pickSays.AutoSize = $false; $pickSays.AutoEllipsis = $true; $pickSays.ForeColor = 'Firebrick'
    $pickSays.Location = New-Object System.Drawing.Point(512, 396); $pickSays.Size = New-Object System.Drawing.Size(536, 32)
    if ($script:Gui -and $script:Gui['Tips']) {
        $script:Gui['Tips'].SetToolTip($pick, 'A server of the group files: its name, or a part of it')
        $script:Gui['Tips'].SetToolTip($addOne, 'Ticks the server typed and shows its group file')
    }
    # why OK was refused: two lines above the buttons - it names a server and its destinations
    $says = New-Object System.Windows.Forms.Label
    $says.AutoSize = $false; $says.AutoEllipsis = $true; $says.ForeColor = 'Firebrick'
    $says.Location = New-Object System.Drawing.Point(16, 430); $says.Size = New-Object System.Drawing.Size(1032, 34)
    $dlg.Controls.AddRange(@($heads + @($lists[0], $every, $lists[1], $pickLabel, $pick, $addOne, $pickSays, $says)))
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'OK'; Result = 'OK'; Width = 90; Colour = 'LightGreen' }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $dlg.AcceptButton = $bar.Buttons[0]; $dlg.CancelButton = $bar.Buttons[1]
    # shown first: a group file the destination names a server of; else the one asked for; else the first it is
    # ticked for; else the first that has servers
    $show = ''
    foreach ($name in $keys) {
        if ($show) { break }
        foreach ($s in @($members[$name])) { if ($named.ContainsKey((Get-AccountServerKey -Name $s))) { $show = $name; break } }
    }
    if (-not $show -and $Group) { $show = [string](@($keys | Where-Object { $_ -eq $Group })[0]) }
    if (-not $show) { $show = [string](@($keys | Where-Object { @($Destination.Groups) -contains $_ })[0]) }
    if (-not $show) { $show = [string](@($keys | Where-Object { @($members[$_]).Count -gt 0 })[0]) }
    if (-not $show) { $show = [string](@($keys)[0]) }
    $state = @{ Form = $dlg; Task = $Task; Destination = $Destination; Groups = $lists[0]; Servers = $lists[1]; ServersHead = $heads[1]; Group = $show
        Named = $named; Seen = $seen; Members = $members; InGroups = $inGroups; Every = $every
        Pick = $pick; AddOne = $addOne; PickSays = $pickSays; Listed = $listed; Says = $says; OK = $bar.Buttons[0]; Ready = $false; Filling = $false }
    $dlg.Tag = $state
    # on screen: the row of the servers in no group file has no tick to set, so its box is taken away
    $dlg.Add_Shown({
        $st = $this.Tag
        foreach ($row in @($st.Groups.Items)) { if (-not [string]$row.Tag) { $row.StateImageIndex = -1 } }
        $st.Ready = $true
    })
    $addOne.Add_Click({
        $st = $this.FindForm().Tag
        $null = Add-TaskAssignServer -State $st
        $null = $st.Pick.Focus()
    })
    # OK with a name still in the Server box: that server is ticked first, so a name typed is never dropped unsaid.
    # Then no server may send to more destinations than it is given: the window stays and names the first that would
    $dlg.Add_FormClosing({
        $st = $this.Tag
        if (-not $st -or $this.DialogResult -ne [System.Windows.Forms.DialogResult]::OK) { return }
        if (([string]$st.Pick.Text).Trim() -and -not (Add-TaskAssignServer -State $st)) { $_.Cancel = $true; $null = $st.Pick.Focus(); return }
        $wrong = Get-TaskAssignProblem -TaskId $st.Task.Id -Destinations @(Read-TaskAssignForm -State $st)
        $st.Says.Text = [string]$wrong
        if ($wrong) { $_.Cancel = $true }
    })
    $pick.Add_TextChanged({ $f = $this.FindForm(); if ($f -and $f.Tag -and $this.TextLength -gt 0) { $f.Tag.PickSays.Text = '' } })
    # Enter in the Server box ticks the server; anywhere else it is OK
    $pick.Add_Enter({ $f = $this.FindForm(); if ($f -and $f.Tag) { $f.AcceptButton = $f.Tag.AddOne } })
    $pick.Add_Leave({ $f = $this.FindForm(); if ($f -and $f.Tag) { $f.AcceptButton = $f.Tag.OK } })
    # a click on a group file shows its servers.  The row of the servers in no group file has no tick to set
    $lists[0].Add_SelectedIndexChanged({
        $f = $this.FindForm(); if (-not $f -or -not $f.Tag) { return }
        $st = $f.Tag
        if (-not $st.Ready -or $st.Filling) { return }
        $hit = @($this.Items | Where-Object { $_.Selected })[0]
        if ($hit) { Set-TaskAssignGroup -State $st -Name ([string]$hit.Tag) }
    })
    $lists[0].Add_ItemCheck({
        $f = $this.FindForm(); if (-not $f -or -not $f.Tag -or -not $f.Tag.Ready) { return }
        if (-not [string]$this.Items[$_.Index].Tag) { $_.NewValue = $_.CurrentValue }
    })
    # a tick changes where servers send to, and what was refused is said until the next change to who it is for
    $lists[0].Add_ItemChecked({
        $f = $this.FindForm(); if (-not $f -or -not $f.Tag) { return }
        $st = $f.Tag
        if (-not $st.Ready -or $st.Filling) { return }
        $st.Says.Text = ''
        Update-TaskAssignSends -State $st
    })
    $lists[1].Add_ItemChecked({
        $f = $this.FindForm(); if (-not $f -or -not $f.Tag) { return }
        $st = $f.Tag
        if (-not $st.Ready -or $st.Filling) { return }
        Sync-TaskAssignNamed -State $st -Items @($_.Item)
        $st.Says.Text = ''
        Update-TaskAssignSends -State $st -Items @($_.Item)
    })
    $every.Add_CheckedChanged({
        $f = $this.FindForm(); if (-not $f -or -not $f.Tag) { return }
        $f.Tag.Says.Text = ''
        if ($f.Tag.Ready) { Update-TaskAssignSends -State $f.Tag }
    })
    foreach ($it in $lists[0].Items) { $it.Selected = ([string]$it.Tag -eq $show) }
    Update-TaskAssignServers -State $state
    return $state
}

function Sync-TaskAssignNamed {
    # The ticks of the server list of the Assign window, taken into the servers the destination names: a row that is
    # ticked is named, one that is not is not.  Servers that are not in the list stay as they are.  -Items: the rows
    # to read; without it every row of the list.
    param($State, $Items = $null)
    $rows = $Items
    if ($null -eq $rows) { $rows = @($State.Servers.Items) }
    foreach ($it in @($rows)) {
        if (-not $it) { continue }
        $k = Get-AccountServerKey -Name ([string]$it.Text)
        if (-not $k) { continue }
        if (-not $it.Checked) { $State.Named.Remove($k); continue }
        if (-not $State.Named.ContainsKey($k)) { $State.Named[$k] = [string]$it.Text }
        if (@($State.Seen) -notcontains $k) { $State.Seen = @($State.Seen) + $k }
    }
}

function Get-TaskAssignList {
    # The destinations of the task as they would be saved with what the Assign window holds: the one it is about
    # with the group files that are ticked, the servers it names - in the order they came - and its "every other
    # server"; the others as they are.  A destination that is not saved yet (Id 0) is the last of the list.
    param($State)
    $mine = [int]$State.Destination.Id
    $list = @(Get-TaskDestinations -TaskId $State.Task.Id)
    $at = -1
    for ($i = 0; $i -lt $list.Count; $i++) { if ([int]$list[$i].Id -eq $mine) { $at = $i } }
    if ($at -lt 0 -and $mine -lt 1) { $list += , (ConvertTo-TaskDestination -Saved $State.Destination); $at = $list.Count - 1 }
    if ($at -ge 0) {
        $d = $list[$at]
        $d['Groups'] = @($State.Groups.Items | Where-Object { $_.Checked -and [string]$_.Tag } | ForEach-Object { [string]$_.Tag })
        $d['Servers'] = @(foreach ($k in @($State.Seen)) { if ($State.Named.ContainsKey($k)) { [string]$State.Named[$k] } })
        $d['Every'] = [bool]$State.Every.Checked
    }
    return $list
}

function Update-TaskAssignSends {
    # Where each server shown in the Assign window would send to with the window as it stands (Get-TaskPlan over the
    # list the window would save), and for each group file how many of its servers the destination names.  A server
    # given more destinations than it may have shows them all, in yellow: OK is refused while there is one.
    # -Items: the rows to work out; without it every row of the server list.
    param($State, $Items = $null)
    $routing = Get-TaskRouting -TaskId $State.Task.Id -Destinations @(Get-TaskAssignList -State $State)
    $rows = $Items
    if ($null -eq $rows) { $rows = @($State.Servers.Items) }
    foreach ($it in @($rows)) {
        if (-not $it) { continue }
        $plan = Get-TaskPlan -Server ([string]$it.Text) -Routing $routing
        $names = @(@($plan.Wanted) + @($plan.Over) | Where-Object { $_ } | ForEach-Object { Get-TaskDestinationName -Destination $_ })
        $over = (@($plan.Over).Count -gt 0)
        $cell = $it.SubItems[1]
        $cell.Text = $(if ($names.Count -gt 0) { $names -join ' + ' } else { 'nothing' })
        $cell.BackColor = $(if ($over) { [System.Drawing.Color]::Khaki } else { [System.Drawing.SystemColors]::Window })
        $cell.ForeColor = $(if ($names.Count -gt 0) { [System.Drawing.SystemColors]::WindowText } else { [System.Drawing.Color]::DimGray })
        $it.ToolTipText = $(if ($over) { '{0} destinations: a server sends to {1} at most' -f $names.Count, [int]$script:TaskDestinationsPerServer } else { '' })
    }
    foreach ($row in @($State.Groups.Items)) {
        $n = 0
        if ([string]$row.Tag) { foreach ($s in @($State.Members[[string]$row.Tag])) { if ($s -and $State.Named.ContainsKey((Get-AccountServerKey -Name $s))) { $n++ } } }
        else { $n = @($State.Named.Keys | Where-Object { -not $State.InGroups.ContainsKey($_) }).Count; $row.SubItems[1].Text = [string]$n }
        $row.SubItems[2].Text = [string]$n
    }
}

function Update-TaskAssignServers {
    # Fills the server list of the Assign window: the servers of the group file that is shown - on the row "(in no
    # group file)" the servers the destination names that no group file lists - each ticked where the destination
    # names it; then where each sends to (Update-TaskAssignSends).
    param($State)
    $names = @()
    if ([string]$State.Group) { $names = @($State.Members[[string]$State.Group]) }
    else { $names = @(foreach ($k in @($State.Seen)) { if ($State.Named.ContainsKey($k) -and -not $State.InGroups.ContainsKey($k)) { [string]$State.Named[$k] } }) }
    $State.ServersHead.Text = $(if ([string]$State.Group) { 'Servers of ' + [string]$State.Group } elseif ($State.Groups.Items.Count -gt 0) { 'Servers in no group file' } else { 'Servers' })
    $list = $State.Servers
    $State.Filling = $true; $script:GridProgrammatic = $true
    $list.BeginUpdate()
    try {
        $list.Items.Clear()
        foreach ($s in $names) {
            if (-not $s) { continue }
            $it = New-Object System.Windows.Forms.ListViewItem([string]$s)
            [void]$it.SubItems.Add('')
            $it.UseItemStyleForSubItems = $false
            $it.Checked = $State.Named.ContainsKey((Get-AccountServerKey -Name $s))
            [void]$list.Items.Add($it)
        }
    } finally { $list.EndUpdate(); $script:GridProgrammatic = $false; $State.Filling = $false }
    Update-TaskAssignSends -State $State
}

function Set-TaskAssignGroup {
    # Shows the servers of another group file in the Assign window; the ticks of the list that was shown are taken
    # along first (Sync-TaskAssignNamed).  -Name: the group file, '' for the row "(in no group file)".
    param($State, [string]$Name = '')
    if ([string]$State.Group -eq $Name) { return }
    Sync-TaskAssignNamed -State $State
    $State.Group = $Name
    $State.Filling = $true
    try { foreach ($it in $State.Groups.Items) { $it.Selected = ([string]$it.Tag -eq $Name) } } finally { $State.Filling = $false }
    Update-TaskAssignServers -State $State
}

function Add-TaskAssignServer {
    # The server typed into the Server box of the Assign window is ticked - the destination names it - and the box is
    # emptied.  The list shows a group file that lists the server, with its row selected and in view.  $true when the
    # server is ticked now; $false when the text stands for no one server - the window says why, and the text stays
    # in the box.
    param($State)
    $hit = Resolve-AccountAssignServer -Text $State.Pick.Text -Listed $State.Listed
    $State.PickSays.Text = [string]$hit.Problem
    if (-not $hit.Server) { return $false }
    Sync-TaskAssignNamed -State $State
    $key = Get-AccountServerKey -Name $hit.Server
    if (-not $State.Named.ContainsKey($key)) { $State.Named[$key] = [string]$hit.Server }
    if (@($State.Seen) -notcontains $key) { $State.Seen = @($State.Seen) + $key }
    # the group file shown stays where it lists the server; else the first that does is shown
    $listedBy = @()
    foreach ($row in @($State.Groups.Items)) {
        $file = [string]$row.Tag
        if (-not $file) { continue }
        foreach ($s in @($State.Members[$file])) { if ($s -and (Get-AccountServerKey -Name $s) -eq $key) { $listedBy += $file; break } }
    }
    if ($listedBy.Count -gt 0 -and $listedBy -notcontains [string]$State.Group) {
        $State.Group = [string]$listedBy[0]
        $State.Filling = $true
        try { foreach ($it in $State.Groups.Items) { $it.Selected = ([string]$it.Tag -eq [string]$State.Group) } } finally { $State.Filling = $false }
    }
    Update-TaskAssignServers -State $State
    $State.Filling = $true
    try {
        foreach ($it in $State.Servers.Items) {
            $it.Selected = ((Get-AccountServerKey -Name ([string]$it.Text)) -eq $key)
            if ($it.Selected) { $it.EnsureVisible() }
        }
    } finally { $State.Filling = $false }
    $State.Pick.Text = ''; $State.Says.Text = ''
    return $true
}

function Read-TaskAssignForm {
    # The destinations of the task as they would be saved with what the Assign window holds (Get-TaskAssignList),
    # with the ticks of the server list read first.
    param($State)
    Sync-TaskAssignNamed -State $State
    return @(Get-TaskAssignList -State $State)
}

function Save-TaskAssignForm {
    # OK in the Assign window: who sends to the destination becomes what the window holds, and the list is saved.
    # The log says who it is for now.  A destination that was not saved yet is saved by this, as the last of the
    # list, and the log says that it was added and where it sends to.  $true when the list holds the destination.
    param($State)
    $list = @(Read-TaskAssignForm -State $State)
    $mine = @($list | Where-Object { [int]$_.Id -eq [int]$State.Destination.Id })[0]
    if (-not $mine) { return $false }
    Save-TaskDestinations -TaskId $State.Task.Id -Destinations $list
    $who = Get-TaskAssignmentText -Destination $mine -Max 12
    if ([int]$mine.Id -lt 1) {
        Write-PatchLog ('Task Scheduler: destination "{0}" of "{1}" added by {2} - sends to {3}, {4} categories ticked; for: {5}' -f (Get-TaskDestinationName -Destination $mine), $State.Task.Name, (Get-OperatorIdentity), (Get-TaskTargetText -Settings $mine), @($mine.Categories).Count, $who) 'INFO'
    } else {
        Write-PatchLog ('Task Scheduler: destination "{0}" of "{1}" assigned by {2}: {3}' -f (Get-TaskDestinationName -Destination $mine), $State.Task.Name, (Get-OperatorIdentity), $who) 'INFO'
    }
    return $true
}

function Show-TaskAssignDialog {
    # The Assign window, shown.  $true when OK saved who sends to the destination - and, where it was not saved
    # yet, the destination with it.
    param($Task, $Destination, [string]$Group = '', $Owner = $null)
    $st = New-TaskAssignForm -Task $Task -Destination $Destination -Group $Group
    try {
        $answer = $(if ($Owner) { $st.Form.ShowDialog($Owner) } else { $st.Form.ShowDialog() })
        if ($answer -ne 'OK') { return $false }
        return (Save-TaskAssignForm -State $st)
    } finally { $st.Form.Dispose() }
}

# ---------------------------------------------------------------------
#  THE GUIDES OF THE SETTINGS WINDOW
# ---------------------------------------------------------------------
function Get-TaskFormatExamples {
    # One made-up event - Security 4740, a user account was locked out - in each form of a message, as the task's
    # script writes it under an RFC 5424 header (Lines: Form, Line; a tab of a Snare line is written <tab>), and the
    # three headers as they begin such a message (Heads).
    $lines = @(
        [pscustomobject]@{ Form = 'json'; Line = '<110>1 2026-12-14T03:21:07.123456Z dc01.corp.example Microsoft-Windows-Security-Auditing 624 4740 - {"EventID":4740,"Channel":"Security","Provider":"Microsoft-Windows-Security-Auditing","RecordId":812345,"Level":"Audit Success","Task":13824,"Opcode":0,"Keywords":"0x8020000000000000","Computer":"dc01.corp.example","UserSid":"","ProcessId":624,"Time":"2026-12-14T03:21:07.1234567Z","Data":{"TargetUserName":"alex.sample","TargetDomainName":"WS-0142","TargetSid":"S-1-5-21-1111111111-2222222222-3333333333-1104","SubjectUserSid":"S-1-5-18","SubjectUserName":"DC01$","SubjectDomainName":"CORP","SubjectLogonId":"0x3e7"}}' },
        [pscustomobject]@{ Form = 'keyvalue'; Line = '<110>1 2026-12-14T03:21:07.123456Z dc01.corp.example Microsoft-Windows-Security-Auditing 624 4740 - EventID=4740 Channel=Security Provider=Microsoft-Windows-Security-Auditing RecordId=812345 Level="Audit Success" Task=13824 Opcode=0 Keywords=0x8020000000000000 Computer=dc01.corp.example UserSid="" ProcessId=624 Time=2026-12-14T03:21:07.1234567Z TargetUserName=alex.sample TargetDomainName=WS-0142 TargetSid=S-1-5-21-1111111111-2222222222-3333333333-1104 SubjectUserSid=S-1-5-18 SubjectUserName=DC01$ SubjectDomainName=CORP SubjectLogonId=0x3e7' },
        [pscustomobject]@{ Form = 'snare'; Line = '<110>Dec 14 03:21:07 dc01.corp.example MSWinEventLog<tab>1<tab>Security<tab>812345<tab>Mon Dec 14 03:21:07 2026<tab>4740<tab>Microsoft-Windows-Security-Auditing<tab>N/A<tab>N/A<tab>Success Audit<tab>dc01.corp.example<tab>User Account Management<tab><tab>A user account was locked out.    Subject:   Security ID:  S-1-5-18   Account Name:  DC01$   Account Domain:  CORP   Logon ID:  0x3E7    Account That Was Locked Out:   Security ID:  S-1-5-21-1111111111-2222222222-3333333333-1104   Account Name:  alex.sample    Additional Information:   Caller Computer Name: WS-0142<tab>812345' },
        [pscustomobject]@{ Form = 'xml'; Line = '<110>1 2026-12-14T03:21:07.123456Z dc01.corp.example Microsoft-Windows-Security-Auditing 624 4740 - <Event xmlns=''http://schemas.microsoft.com/win/2004/08/events/event''><System><Provider Name=''Microsoft-Windows-Security-Auditing'' Guid=''{54849625-5478-4994-a5ba-3e3b0328c30d}''/><EventID>4740</EventID><Version>0</Version><Level>0</Level><Task>13824</Task><Opcode>0</Opcode><Keywords>0x8020000000000000</Keywords><TimeCreated SystemTime=''2026-12-14T03:21:07.123456700Z''/><EventRecordID>812345</EventRecordID><Correlation/><Execution ProcessID=''624'' ThreadID=''2172''/><Channel>Security</Channel><Computer>dc01.corp.example</Computer><Security/></System><EventData><Data Name=''TargetUserName''>alex.sample</Data><Data Name=''TargetDomainName''>WS-0142</Data><Data Name=''TargetSid''>S-1-5-21-1111111111-2222222222-3333333333-1104</Data><Data Name=''SubjectUserSid''>S-1-5-18</Data><Data Name=''SubjectUserName''>DC01$</Data><Data Name=''SubjectDomainName''>CORP</Data><Data Name=''SubjectLogonId''>0x3e7</Data></EventData></Event>' },
        [pscustomobject]@{ Form = 'cef'; Line = '<110>1 2026-12-14T03:21:07.123456Z dc01.corp.example Microsoft-Windows-Security-Auditing 624 4740 - CEF:0|Microsoft|Microsoft Windows||Microsoft-Windows-Security-Auditing:4740|User Account Management|3|rt=1797218467123 externalId=4740 cat=Security dvchost=dc01.corp.example dvcpid=624 outcome=success Provider=Microsoft-Windows-Security-Auditing RecordId=812345 Level=Audit Success Task=13824 Opcode=0 Keywords=0x8020000000000000 TargetUserName=alex.sample TargetDomainName=WS-0142 TargetSid=S-1-5-21-1111111111-2222222222-3333333333-1104 SubjectUserSid=S-1-5-18 SubjectUserName=DC01$ SubjectDomainName=CORP SubjectLogonId=0x3e7' })
    $heads = [ordered]@{
        rfc5424 = '<110>1 2026-12-14T03:21:07.123456Z dc01.corp.example Microsoft-Windows-Security-Auditing 624 4740 -'
        rfc3164 = '<110>Dec 14 03:21:07 dc01 Microsoft-Windows-Security-Audit:'
        snare   = '<110>Dec 14 03:21:07 dc01.corp.example MSWinEventLog' }
    return [pscustomobject]@{ Lines = $lines; Heads = $heads }
}

function Get-TaskFormatGuideHtml {
    # The page behind "Format guide" of the Settings window: what a message is made of, the headers, the five forms of
    # the event, which of them a SIEM product reads and what is set on its side, one event in each form, and how a
    # message that is too long is cut.
    $ex = Get-TaskFormatExamples
    $either = 'rfc5424 or rfc3164'
    $sections = @()
    $sections += @{ Heading = 'A message'; Lines = @(
        'One event is one message: a syslog header, then the event in the form picked under "The event as". By tcp and tls a message is one line; by udp it is one datagram.',
        'Pick the form that the product reading the messages knows already. The header only has to be one that its syslog input takes.',
        'Each form follows what its vendor publishes; none was tried against the product it is meant for. Look at the first events there - its fields, its ready-made rules - before the form is relied on.') }
    $sections += @{ Heading = 'Header'
        Note = 'The number in front is the priority: facility 13 (log audit) and the severity of the event - 2 critical, 3 error, 4 warning or a failed audit, 6 information or a successful audit, 7 verbose. With cef under rfc3164 no tag is written: CEF: follows the name of the computer.'
        Html = (New-HelpTable -Headers @('Header', 'It begins', 'What it holds', 'Pick it for') -Rows @(
            @('rfc5424', [string]$ex.Heads.rfc5424, 'The priority and the version 1, the time in UTC with its year, the full name of the computer, the provider, the process id and the event id.', 'A syslog server of today. The default.'),
            @('rfc3164', [string]$ex.Heads.rfc3164, 'The priority, the server''s own time without a year, the short name of the computer, and the first 32 characters of the provider as the tag.', 'A syslog server that takes only the older form.'),
            @('with snare', [string]$ex.Heads.snare, 'Snare''s own header: the server''s own time, the full name of the computer, and MSWinEventLog where the tag would be.', 'Set by the form: with snare picked, the Header box shows rfc3164 and waits.'))) }
    $sections += @{ Heading = 'The event as'; Html = (New-HelpTable -Headers @('Choice', 'What a message holds', 'Who reads it') -Rows @(
        @('json', 'One JSON object: EventID, Channel, Provider, RecordId, Level, Task, Opcode, Keywords, Computer, UserSid, ProcessId, Time, and under Data every value of the event by its name.', 'Any receiver that reads JSON. The names are the toolkit''s own, so a SIEM needs them mapped once.'),
        @('keyvalue', 'The same names and values as name=value pairs.', 'A receiver that splits a line into pairs and reads no JSON.'),
        @('snare', 'The line of a Snare agent: MSWinEventLog, then fourteen values with a tab before each. The description of the event is one of them, so it is always read. The account is the name Windows gives for the SID the event carries, N/A for an event that carries none.', 'Snare Central, and a SIEM or syslog server with a parser for Snare lines.'),
        @('xml', 'The event''s XML as Windows renders it, on one line.', 'Splunk: the Splunk Add-on for Microsoft Windows reads this text under the source type XmlWinEventLog.'),
        @('cef', 'The Common Event Format: a header of seven parts - Microsoft, Microsoft Windows, the provider with the event id, the category, a severity - then every value of the event as a key of its own.', 'Cortex XSIAM, ArcSight, Microsoft Sentinel and other receivers that read CEF.'))) }
    $sections += @{ Heading = 'By product'; Html = (New-HelpTable -Headers @('Product', 'The event as', 'Header', 'On its side') -Rows @(
        @('Splunk', 'xml', $either, 'The Splunk Add-on for Microsoft Windows, with the source type XmlWinEventLog set on the input: Splunk does not know by itself what arrives at a network input. Splunk does not say how the add-on takes the syslog header in front of the XML.'),
        @('Cortex XSIAM', 'cef', $either, 'The Syslog Collector of the Broker VM, with the format CEF. It takes the syslog header off, makes a field of every key and puts the events in a dataset named after vendor and product. The rules Cortex ships for Windows events are written for its own agent and for Windows Event Collector.'),
        @('Snare Central, or a parser for Snare lines', 'snare', 'Snare''s own', 'A parser for Snare looks for MSWinEventLog and counts the values behind it. The kind of account is N/A and the data value is empty.'),
        @('Microsoft Sentinel', 'cef', $either, 'A Linux log forwarder with the Azure Monitor Agent and the connector Common Event Format (CEF) via AMA: the events land in the table CommonSecurityLog. Any other form lands in the table Syslog as text.'),
        @('IBM QRadar', 'snare', 'Snare''s own', 'The log source type Microsoft Windows Security Event Log with the protocol Syslog, which IBM names for Snare and other third-party Windows agents.'),
        @('ArcSight', 'cef', $either, 'CEF is ArcSight''s own format. Vendor, product and the class of an event are written as ArcSight''s own connector writes Windows events.'),
        @('Another receiver', 'json or keyvalue', $either, 'json where it reads JSON, keyvalue where it splits a line into pairs. The names are the toolkit''s own: the fields are mapped there once.'))) }
    $text = (@(foreach ($one in @($ex.Lines)) { [string]$one.Form; [string]$one.Line; '' }) -join "`r`n").TrimEnd()
    $sections += @{ Heading = 'One event in each form'; Text = $text
        Note = 'Event 4740 of the Security log - a user account was locked out - as each form writes it under an RFC 5424 header, without the description except in the Snare line. Each is one message; a tab is shown as <tab>. An event of the Security log usually carries no account of its own, so the Snare line says N/A: its accounts are among its values and in the description.' }
    $sections += @{ Heading = 'Length and characters'; Lines = @(
        'Messages go out as UTF-8. A json or keyvalue message holds ASCII only, any other character as \uXXXX; the other three forms keep such a character as it is.',
        'A message of more than 8,000 bytes - by UDP of more than "UDP message at most", 4,000 unless it was changed - loses its description first. Then its longest values are cut, and it says so: Truncated in json, keyvalue and cef, ...[truncated] at the end of a cut value in xml. In a snare message only the description is cut, and <truncated N bytes> ends it.',
        'xml is the longest of the five forms. An event''s XML that is still too long loses its last values, and a comment in their place says how many.',
        'By UDP a message of more than about 1,400 bytes travels in parts on an Ethernet network. Where something on the way does not let the parts through, 1,400 as "UDP message at most" keeps every message in one piece, cut where it is longer.',
        '"Add the description of the event" puts the text Event Viewer shows into the message: Message in json and keyvalue, a RenderingInfo element in xml, msg in cef. It makes a message much longer and costs the server more work for every event.') }
    return (New-DetailsHtml -Title 'Format guide: Windows events to syslog' -Subtitle 'the header and the form of a message, and the product that reads it' -Console 'Commands' -Sections $sections)
}

function Get-TaskCategoryGuideHtml {
    # The page behind "Category guide" of the Settings window: where the categories come from and where ASD publishes
    # them, what the ASD defaults button ticks, the controls of the ASD ISM that name a kind of event a category
    # selects, and every category with the event logs it reads and what it selects.
    $cats = @(Get-SyslogCategories)
    $refs = Get-SyslogReferences
    $fromAsd = @($cats | Where-Object { $_.Source -eq 'ASD' })
    $own = @($cats | Where-Object { $_.Source -ne 'ASD' })
    $ownOn = @($own | Where-Object { $_.On } | ForEach-Object { [string]$_.Name })
    $ownSays = 'Of the {0} other categories it ticks none.' -f $own.Count
    if ($ownOn.Count -gt 0) { $ownSays = 'Of the {0} other categories it ticks: {1}.' -f $own.Count, ($ownOn -join ', ') }
    $notIsm = 'That guidance is a publication of its own: the queries are not part of the Information Security Manual (ISM).'
    if (@($refs.Controls).Count -gt 0) { $notIsm += ' The controls of the ISM that name such events are under ASD ISM controls.' }
    $sections = @()
    $sections += @{ Heading = 'Where the categories come from'; Lines = @(@(
        'A category is a set of event queries of the kind a Windows Event Forwarding subscription holds: the event log, the events to send, and events among them to leave out. An event that no ticked category selects is never read.',
        ('From ASD ({0}): the queries of the Windows Event Forwarding subscriptions that the Australian Signals Directorate publishes with its guidance "Windows event logging and forwarding", each as it is written in the subscription file named below.' -f $fromAsd.Count),
        $(if ($refs.Guidance) { 'The guidance: ' + $refs.Guidance }),
        $notIsm,
        ('From Toolkit ({0}): added by the toolkit, not from ASD.' -f $own.Count),
        'The categories are data\syslog-events.psd1. Add your own there; a category whose event log a server does not have is passed over on that server.') | Where-Object { $_ }) }
    $sections += @{ Heading = 'ASD defaults'; Lines = @(@(
        ('Each subscription file of ASD says whether the subscription is enabled. The button ASD defaults puts the ticks back to that: {0} of the {1} ASD categories ticked.' -f @($fromAsd | Where-Object { $_.On }).Count, $fromAsd.Count),
        $(if ($refs.Repository) { 'The subscription files, in the folder events: ' + $refs.Repository }),
        $ownSays,
        'These are also the ticks of the window until somebody saves others. OK saves the ticks for the whole team; a server gets them with the next deployment.') | Where-Object { $_ }) }
    if (@($refs.Controls).Count -gt 0) {
        $named = @($refs.Controls | ForEach-Object { [pscustomobject]@{ Control = [string]$_.Control; 'What it says' = [string]$_.Text; 'Categories with such events' = [string]$_.Categories; Note = [string]$_.Note } })
        $sections += @{ Heading = 'ASD ISM controls'
            Note = ('ASD ISM, {0}. A control is listed where a category selects the kind of event its text names. That a category is sent is evidence for the control, not a rating of it: what a server records and what the facility does with the events are not seen from here.' -f $refs.Release)
            Rows = $named; Columns = @('Control', 'What it says', 'Categories with such events', 'Note'); NoWrap = @('Control') }
    }
    $rows = @($cats | ForEach-Object { [pscustomobject]@{ Category = [string]$_.Name; From = [string]$_.Source; 'ASD defaults' = $(if ($_.On) { 'ticked' } else { 'not ticked' })
            'Event logs' = (@($_.Logs | ForEach-Object { $_ -replace '^Microsoft-Windows-', '' }) -join '; '); 'Subscription file' = [string]$_.File; 'What it selects' = [string]$_.About } })
    $sections += @{ Heading = 'The categories'; Rows = $rows; Columns = @('Category', 'From', 'ASD defaults', 'Event logs', 'Subscription file', 'What it selects'); NoWrap = @('From', 'ASD defaults') }
    return (New-DetailsHtml -Title 'Category guide: Windows events to syslog' -Subtitle 'where the categories of events come from, and what the ASD defaults tick' -Console 'Commands' -Sections $sections)
}

function Show-TaskGuide {
    # A guide of the Settings window, shown as a page over it: the format of a message, or the categories of events.
    param($Form, [ValidateSet('Format', 'Category')][string]$Kind)
    try {
        if ($Kind -eq 'Format') { Show-DetailsWindow -Title 'Format guide' -Html (Get-TaskFormatGuideHtml) -Owner $Form }
        else { Show-DetailsWindow -Title 'Category guide' -Html (Get-TaskCategoryGuideHtml) -Owner $Form }
    } catch {
        Write-PatchLog ('Task Scheduler ({0} guide): {1}' -f $Kind, (Get-ShortError $_)) 'ERROR'
        if ($Form -and $Form.Tag -and $Form.Tag.Says) { $Form.Tag.Says.Text = ('{0} guide: {1}' -f $Kind, (Get-ShortError $_)) }
    }
}

# ---------------------------------------------------------------------
#  THE TASK SCHEDULER WINDOW
# ---------------------------------------------------------------------
function Get-TaskActionInstances {
    # The tasks of one server that Start, Stop or Remove applies to by what its last check said - their names on the
    # server: Start where a task is there and does not run, Stop where it is there and not disabled, Remove where the
    # task or its folder is there.  -Verdict: where the task stands on the server (Get-TaskStanding).  For Stop and
    # Remove every task of the server counts - those of its destinations, and one left from a destination that is
    # not its any more; Start is for the tasks of its destinations only: one that is left is not set going again.
    # None for a server that was never checked or that gave no answer, and none of a task the answer could not
    # read or does not name.
    param($Verdict, [ValidateSet('Start', 'Stop', 'Remove')][string]$Action)
    if (-not $Verdict -or [string]$Verdict.State -in 'Not checked', 'No answer') { return @() }
    $parts = @([pscustomobject]@{ Wanted = $true; Verdict = $Verdict })
    if ($Verdict.PSObject.Properties['Parts']) { $parts = @($Verdict.Parts | Where-Object { $_ -and $_.Verdict }) }
    $found = @()
    foreach ($p in $parts) {
        if ([string]$p.Verdict.State -in 'Not checked', 'No answer', 'Not read' -or -not $p.Verdict.Facts -or -not $p.Verdict.Facts.Line) { continue }
        $line = $p.Verdict.Facts.Line
        $present = ($line.Present -eq '1')
        $applies = $false
        switch ($Action) {
            'Start' { $applies = ($present -and [bool]$p.Wanted -and [string]$line.TaskState -ne 'Running') }
            'Stop' { $applies = ($present -and [string]$line.TaskState -ne 'Disabled') }
            'Remove' { $applies = ($present -or $line.HasFolder -eq '1') }
        }
        if ($applies -and $found -notcontains [string]$line.Id) { $found += [string]$line.Id }
    }
    return $found
}

function Get-TaskActionServers {
    # Of the servers named, those Start, Stop or Remove applies to by what the last check of each said: the servers
    # with a task the action applies to (Get-TaskActionInstances).
    param([hashtable]$Verdicts, [string[]]$Servers, [ValidateSet('Start', 'Stop', 'Remove')][string]$Action)
    $fit = @()
    foreach ($s in @($Servers)) {
        $v = $null; if ($Verdicts) { $v = $Verdicts[$s] }
        if (@(Get-TaskActionInstances -Verdict $v -Action $Action).Count -gt 0) { $fit += $s }
    }
    return $fit
}

function Get-TaskServerPageHtml {
    # A server's page from the Task Scheduler window: the task as the last check found it, the event logs it reads,
    # the last change, the last estimate and the last connection test (Get-TaskDetailSections).  '' while nothing
    # has been asked of the server.
    param([string]$Server)
    $sections = @(Get-TaskDetailSections -Server $Server)
    if ($sections.Count -eq 0) { return '' }
    return (New-DetailsHtml -Title $Server -Subtitle 'the scheduled tasks of the toolkit on this server' -Console 'Commands' -Sections $sections)
}

function Get-TaskListRow {
    # What the task list of the window says of a task: Version, Script, Signature, Runs, Detail, Problems (why its
    # script may not be deployed) and Unset - a destination that names no syslog server yet.
    param($Task)
    if (Test-TimedTask -Task $Task) {
        $told = Get-TimedTaskRowFacts -Task $Task
        return [pscustomobject]@{ Version = [string]$told.Version; Script = [string]$told.Script; Signature = [string]$told.Signature; Runs = [string]$told.Runs; Detail = [string]$told.Detail; Problems = @($told.Problems); Unset = $false }
    }
    $facts = Get-TaskScript -Task $Task
    $dests = @(Get-TaskDestinations -TaskId $Task.Id -OrUnset)
    $events = 'categories by destination'
    if ($dests.Count -eq 1) { $cats = @(Get-SyslogCategories -Settings $dests[0]); $events = ('{0} of {1} categories' -f @($cats | Where-Object { $_.Ticked }).Count, $cats.Count) }
    $to = Get-TaskSendsToText -TaskId $Task.Id
    return [pscustomobject]@{ Version = [string]$facts.Version; Script = ('tasks\' + [string]$Task.Script); Signature = [string]$facts.Signature; Runs = 'all the time'
        Detail = ('{0}; {1}' -f $(if ($to -eq 'not set') { 'syslog server not set' } else { 'to ' + $to }), $events); Problems = @($facts.Problems); Unset = (@($dests | Where-Object { -not [string]$_.Server }).Count -gt 0) }
}

function New-TaskSchedulerForm {
    # The tasks (one row each), the group files with how many of their servers stand where, and the servers of the
    # group file that is selected - each with a tick box and with where the task stands on it.  The task that is
    # selected in the task list is the one the other lists and the buttons are about ($State.TaskId).  The buttons of
    # the upper bar are in the order of the work (the settings, what asks, what changes) and act on the servers ticked
    # in this window; a button waits, with a pale face, until a press makes sense (Update-TaskSchedulerButtons).
    # Beside the title of the task list: Add task... for a task of one's own, and Remove task.
    # -Group: the group file shown first; without it, or where no group file has that name, the first one that has
    # servers.
    # Returns its state: Form, Group, TaskId, Kind, Verdicts, HasTarget, Tasks, TasksPanel, Groups, Servers,
    # ServersInfo, Status, Hint, SettingsButton, Check, Estimate, Test, Deploy, Start, Stop, Remove, AddTask,
    # RemoveTask, TickAll, UntickAll, Report, Help, Close, ServerButtons, Buttons, Busy, Filling.
    param([string]$Group = '')
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Task Scheduler'
    $dlg.Size = New-Object System.Drawing.Size(1180, 720); $dlg.StartPosition = 'CenterParent'; $dlg.MinimizeBox = $false
    $dlg.MinimumSize = New-Object System.Drawing.Size(1000, 520)
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $bold = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(
        @{ Text = 'Report'; Width = 80; Tip = 'The task, the groups and every server as a page' },
        @{ Text = 'Help'; Width = 70 },
        @{ Text = 'Close'; Result = 'Cancel'; Width = 90 })
    $status = New-Object System.Windows.Forms.Label
    $status.AutoSize = $false; $status.AutoEllipsis = $true; $status.ForeColor = 'DimGray'
    $status.Location = New-Object System.Drawing.Point(10, 13); $status.Size = New-Object System.Drawing.Size([Math]::Max(60, $bar.Buttons[0].Left - 20), 20); $status.Anchor = 'Top, Left, Right'
    $bar.Panel.Controls.Add($status)
    # the upper bar, in the order of the work and in the colours of the consoles: green saves on this PC, blue asks
    # the servers, red changes them, coral removes
    $top = New-Object System.Windows.Forms.Panel
    $top.Dock = 'Top'; $top.Height = 46
    $made = @()
    $x = 10
    foreach ($spec in @(
            @{ Text = 'Settings...'; Width = 100; Colour = 'LightGreen'; Tip = 'Where to send, and which events'; Gap = 24 },
            @{ Text = 'Check'; Width = 80; Colour = 'LightSkyBlue'; Tip = 'Asks the ticked servers how the task stands' },
            @{ Text = 'Estimate volume'; Width = 130; Colour = 'LightSkyBlue'; Tip = 'What the ticked categories would send in a day' },
            @{ Text = 'Test connection'; Width = 130; Colour = 'LightSkyBlue'; Tip = 'One connection from each server; nothing is sent'; Gap = 24 },
            @{ Text = 'Deploy and start'; Width = 130; Colour = 'Tomato'; Tip = 'Puts the task on the ticked servers and starts it' },
            @{ Text = 'Start'; Width = 70; Colour = 'Tomato'; Tip = 'Enables and starts a task that was stopped' },
            @{ Text = 'Stop'; Width = 70; Colour = 'Tomato'; Tip = 'Stops and disables the task; its files stay' },
            @{ Text = 'Remove'; Width = 90; Colour = 'LightCoral'; Tip = 'Unregisters the task and removes its folder' })) {
        $b = New-Object System.Windows.Forms.Button
        $b.Text = [string]$spec.Text; $b.Size = New-Object System.Drawing.Size([int]$spec.Width, 30); $b.Location = New-Object System.Drawing.Point($x, 8)
        Set-ButtonFace -Button $b -Colour ([string]$spec.Colour) -PaleWhenOff
        if ($script:Gui -and $script:Gui['Tips']) { $script:Gui['Tips'].SetToolTip($b, [string]$spec.Tip) }
        $top.Controls.Add($b)
        $made += $b
        $x += [int]$spec.Width + 8
        if ($spec.Gap) { $x += [int]$spec.Gap - 8 }   # a wider gap after the settings, and between what asks and what changes
    }
    $views = @()
    foreach ($spec in @(
            @{ Title = 'TASKS'; Columns = @(@('Task', 190), @('Version', 80), @('Script', 230), @('Signature', 130), @('Runs', 170), @('Detail', 300)); Fill = 5 },
            @{ Title = 'GROUP FILES'; Columns = @(@('Group', 240), @('Servers', 70), @('In place', 90), @('To act on', 90), @('Failing', 90), @('Not deployed', 100), @('No answer', 90), @('Not checked', 100)); Fill = 0 },
            @{ Title = 'SERVERS'; Columns = @(@('Server', 250), @('State', 150), @('Detail', 390), @('Deployed', 230), @('Checked', 120)); Fill = 2; Ticks = $true })) {
        $view = New-Object System.Windows.Forms.ListView
        $view.View = 'Details'; $view.FullRowSelect = $true; $view.GridLines = $true; $view.HideSelection = $false; $view.MultiSelect = $false; $view.Dock = 'Fill'; $view.ShowItemToolTips = $true
        foreach ($c in @($spec.Columns)) { [void]$view.Columns.Add([string]$c[0], [int]$c[1]) }
        $view.Columns[[int]$spec.Fill].Tag = 'fill:200'   # takes the spare width of a wider window (Resize-GridFillColumn, 07-Gui.ps1)
        $view.Add_Resize({ Resize-GridFillColumn -Grid $this })
        $head = New-Object System.Windows.Forms.Panel
        $head.Dock = 'Top'; $head.Height = 30
        $title = New-Object System.Windows.Forms.Label
        $title.AutoSize = $true; $title.Text = [string]$spec.Title; $title.Font = $bold; $title.Location = New-Object System.Drawing.Point(4, 9)
        $head.Controls.Add($title)
        $holder = New-Object System.Windows.Forms.Panel
        $holder.Dock = 'Fill'
        $holder.Controls.Add($view); $holder.Controls.Add($head); $view.BringToFront()
        $views += @{ View = $view; Panel = $holder; Head = $head }
    }
    # the server list: a tick is set on its box only (a double-click opens the server's page), and beside its title
    # the two buttons for all the ticks and the count
    $servers = $views[2].View
    $servers.CheckBoxes = $true
    Set-GridTickOnBoxOnly -Grid $servers
    $ticks = @()
    $x = 86
    foreach ($spec in @(@{ Text = 'Tick all'; Width = 70 }, @{ Text = 'Untick all'; Width = 80 })) {
        $b = New-Object System.Windows.Forms.Button
        $b.Text = [string]$spec.Text; $b.Size = New-Object System.Drawing.Size([int]$spec.Width, 24); $b.Location = New-Object System.Drawing.Point($x, 3)
        Set-ButtonFace -Button $b -PaleWhenOff
        $views[2].Head.Controls.Add($b)
        $ticks += $b
        $x += [int]$spec.Width + 6
    }
    $info = New-Object System.Windows.Forms.Label
    $info.AutoSize = $true; $info.ForeColor = 'DimGray'; $info.Location = New-Object System.Drawing.Point(($x + 8), 9)
    $views[2].Head.Controls.Add($info)
    # the task list: beside its title, the two buttons for the tasks of one's own
    $own = @()
    $x = 86
    foreach ($spec in @(@{ Text = 'Add task...'; Width = 90; Colour = 'LightGreen'; Tip = 'A task of your own: a name, a schedule and a script' }, @{ Text = 'Remove task'; Width = 100; Colour = 'Gainsboro'; Tip = 'Takes a task of your own out of the list' })) {
        $b = New-Object System.Windows.Forms.Button
        $b.Text = [string]$spec.Text; $b.Size = New-Object System.Drawing.Size([int]$spec.Width, 24); $b.Location = New-Object System.Drawing.Point($x, 3)
        Set-ButtonFace -Button $b -Colour ([string]$spec.Colour) -PaleWhenOff
        if ($script:Gui -and $script:Gui['Tips']) { $script:Gui['Tips'].SetToolTip($b, [string]$spec.Tip) }
        $views[0].Head.Controls.Add($b)
        $own += $b
        $x += [int]$spec.Width + 6
    }
    $views[0].Panel.Dock = 'Top'; $views[0].Panel.Height = 64 + 20 * [math]::Min(6, [math]::Max(1, @(Get-TaskCatalogue).Count))   # the head, the column titles, a row for each task
    $split = New-Object System.Windows.Forms.SplitContainer
    $split.Dock = 'Fill'; $split.Orientation = 'Horizontal'; $split.FixedPanel = 'Panel1'
    $split.Panel1.Controls.Add($views[1].Panel); $split.Panel2.Controls.Add($views[2].Panel)
    $dlg.Controls.Add($split); $dlg.Controls.Add($views[0].Panel); $dlg.Controls.Add($top)
    $split.BringToFront()   # the lists fill what the bars and the task list leave
    # the group files get the height of their rows (eight at most): the servers have the rest
    try { $split.SplitterDistance = 64 + 20 * [math]::Min(8, [math]::Max(2, @($script:Groups | Where-Object { $_ }).Count)) } catch { }
    $dlg.CancelButton = $bar.Buttons[2]
    $state = @{ Form = $dlg; Group = $Group; TaskId = ''; Kind = 'Syslog'; Verdicts = @{}; HasTarget = $false; Tasks = $views[0].View; TasksPanel = $views[0].Panel; Groups = $views[1].View; Servers = $servers; ServersInfo = $info
        Status = $status; Hint = ''
        SettingsButton = $made[0]; Check = $made[1]; Estimate = $made[2]; Test = $made[3]; Deploy = $made[4]; Start = $made[5]; Stop = $made[6]; Remove = $made[7]; AddTask = $own[0]; RemoveTask = $own[1]
        TickAll = $ticks[0]; UntickAll = $ticks[1]; Report = $bar.Buttons[0]; Help = $bar.Buttons[1]; Close = $bar.Buttons[2]
        ServerButtons = @($made[1..7]); Buttons = @($made) + @($own) + @($ticks) + @($bar.Buttons[0..1]); Busy = $false; Filling = $false }
    $dlg.Tag = $state
    $dlg.Add_FormClosing({ if ($this.Tag.Busy) { $_.Cancel = $true } })   # a call to the servers finishes first
    $made[0].Add_Click({ Invoke-TaskSchedulerAction -State $this.FindForm().Tag -Action 'Settings' })
    $made[1].Add_Click({ Invoke-TaskSchedulerAction -State $this.FindForm().Tag -Action 'Check' })
    $made[2].Add_Click({ Invoke-TaskSchedulerAction -State $this.FindForm().Tag -Action 'Estimate' })
    $made[3].Add_Click({ Invoke-TaskSchedulerAction -State $this.FindForm().Tag -Action 'Test' })
    $made[4].Add_Click({ Invoke-TaskSchedulerAction -State $this.FindForm().Tag -Action 'Deploy' })
    $made[5].Add_Click({ Invoke-TaskSchedulerAction -State $this.FindForm().Tag -Action 'Start' })
    $made[6].Add_Click({ Invoke-TaskSchedulerAction -State $this.FindForm().Tag -Action 'Stop' })
    $made[7].Add_Click({ Invoke-TaskSchedulerAction -State $this.FindForm().Tag -Action 'Remove' })
    $bar.Buttons[0].Add_Click({ Invoke-TaskSchedulerAction -State $this.FindForm().Tag -Action 'Report' })
    $bar.Buttons[1].Add_Click({ Invoke-TaskSchedulerAction -State $this.FindForm().Tag -Action 'Help' })
    $own[0].Add_Click({ Invoke-TaskSchedulerAction -State $this.FindForm().Tag -Action 'AddTask' })
    $own[1].Add_Click({ Invoke-TaskSchedulerAction -State $this.FindForm().Tag -Action 'RemoveTask' })
    # another task selected: the group files and the servers say where that one stands.  The ticks stay.
    $views[0].View.Add_SelectedIndexChanged({
        $st = $this.FindForm().Tag
        if (-not $st -or $st.Filling -or $st.Busy -or $this.SelectedItems.Count -eq 0) { return }
        $id = [string]$this.SelectedItems[0].Tag
        if ($id -eq [string]$st.TaskId) { return }
        $st.TaskId = $id; $st.Status.Text = ''; $st.Hint = ''
        Update-TaskSchedulerWindow -State $st -KeepTasks
    })
    $ticks[0].Add_Click({ $st = $this.FindForm().Tag; Set-TaskSchedulerTicks -State $st -Names @($st.Servers.Items | ForEach-Object { [string]$_.Text }) })
    $ticks[1].Add_Click({ Set-TaskSchedulerTicks -State $this.FindForm().Tag -Names @() })
    $views[1].View.Add_SelectedIndexChanged({
        $st = $this.FindForm().Tag
        if (-not $st -or $st.Filling -or $this.SelectedItems.Count -eq 0) { return }
        Set-TaskSchedulerGroup -State $st -Name ([string]$this.SelectedItems[0].Text)
    })
    $servers.Add_ItemChecked({ $st = $this.FindForm().Tag; if ($st -and -not $st.Filling) { Update-TaskSchedulerButtons -State $st } })
    $servers.Add_DoubleClick({
        $st = $this.FindForm().Tag
        if (-not $st -or $st.Busy -or $this.SelectedItems.Count -eq 0) { return }
        $name = [string]$this.SelectedItems[0].Text
        $html = Get-TaskServerPageHtml -Server $name
        if ($html) { Show-DetailsWindow -Title ('Task Scheduler: ' + $name) -Html $html -Owner $st.Form }
        else { $st.Status.Text = ('{0} has not been asked yet: tick it and press Check' -f $name) }
    })
    Update-TaskSchedulerWindow -State $state
    return $state
}

function Get-TaskSchedulerSelection {
    # The task the lists and the buttons are about: the one that was selected in the task list ($State.TaskId), else
    # the first.
    param($State)
    $all = @(Get-TaskCatalogue)
    $hit = @($all | Where-Object { [string]$_.Id -eq [string]$State.TaskId })[0]
    if ($hit) { return $hit }
    return $all[0]
}

function Update-TaskSchedulerButtons {
    # The count beside the server list, and which buttons a press makes sense on.  What asks the servers needs a
    # tick; the connection test and the deployment need a syslog server as well; Start, Stop and Remove need a ticked
    # server on which the last check found something to start, to stop or to remove (Get-TaskActionServers).  The
    # estimate and the connection test are for the task that sends events; Remove task is for a task of one's own.
    # While the status line has nothing to say of a press, it names the step that is missing: the syslog server, then
    # a tick.
    param($State)
    $ticked = @(Get-GridChecked -Grid $State.Servers)
    $n = $ticked.Count
    $State.ServersInfo.Text = $(if ([string]$State.Group) { '{0}: {1} shown, {2} ticked' -f $State.Group, $State.Servers.Items.Count, $n } else { 'no group file' })
    if ($State.Busy) { return }
    foreach ($b in @($State.Buttons)) { $b.Enabled = $true }
    $sends = ([string]$State.Kind -eq 'Syslog')
    $State.Check.Enabled = ($n -gt 0); $State.Estimate.Enabled = ($n -gt 0 -and $sends)
    $State.Test.Enabled = ($n -gt 0 -and $State.HasTarget -and $sends); $State.Deploy.Enabled = ($n -gt 0 -and $State.HasTarget)
    $State.RemoveTask.Enabled = ([string]$State.Kind -eq 'Custom')
    foreach ($name in 'Start', 'Stop', 'Remove') {
        $fit = @(Get-TaskActionServers -Verdicts $State.Verdicts -Servers $ticked -Action $name)
        $State[$name].Enabled = ($fit.Count -gt 0)
    }
    $State.TickAll.Enabled = ($State.Servers.Items.Count -gt $n); $State.UntickAll.Enabled = ($n -gt 0)
    $hint = ''
    if (-not $State.HasTarget) { $hint = 'Name the syslog server first: Settings...' }
    elseif ($n -eq 0 -and $State.Servers.Items.Count -gt 0) { $hint = 'Tick the servers the task is for.' }
    if (-not [string]$State.Status.Text -or [string]$State.Status.Text -eq [string]$State.Hint) { $State.Status.Text = $hint; $State.Hint = $hint }
}

function Set-TaskSchedulerTicks {
    # Ticks the servers named among those shown and unticks the others (Tick all, Untick all); the buttons follow.
    param($State, [string[]]$Names = @())
    $State.Filling = $true; $script:GridProgrammatic = $true
    try { foreach ($it in $State.Servers.Items) { $it.Checked = ($Names -contains [string]$it.Text) } }
    finally { $script:GridProgrammatic = $false; $State.Filling = $false }
    Update-TaskSchedulerButtons -State $State
}

function Set-TaskSchedulerGroup {
    # Shows the servers of another group file.  The ticks do not come along: what is ticked is always in view.
    param($State, [string]$Name)
    if ([string]$State.Group -eq $Name) { return }
    $State.Group = $Name
    $State.Filling = $true
    try { foreach ($it in $State.Groups.Items) { $it.Selected = ([string]$it.Text -eq $Name) } } finally { $State.Filling = $false }
    Update-TaskSchedulerServers -State $State -Ticked @()
}

function Update-TaskSchedulerServers {
    # The servers of the group file that is shown, each with where the task stands on it by its last check.  One cell
    # of a row carries the colour: green where the task is in place, yellow where there is something to act on, red
    # where it fails, grey where the server gave no answer.  -Ticked: the servers that get a tick; without it the
    # ticks stay as they are.
    param($State, [string[]]$Ticked)
    $keep = @(Get-GridChecked -Grid $State.Servers)
    if ($PSBoundParameters.ContainsKey('Ticked')) { $keep = @($Ticked) }
    $members = @()
    $shown = @($script:Groups | Where-Object { $_ -and [string]$_.Name -eq [string]$State.Group })[0]
    if ($shown) { $members = @($shown.Servers) }
    $rows = @()
    if ($members.Count -gt 0) { $rows = @(Get-TaskServerRows -Task (Get-TaskSchedulerSelection -State $State) -Verdicts $State.Verdicts -Servers $members) }
    $list = $State.Servers
    $State.Filling = $true; $script:GridProgrammatic = $true
    $list.BeginUpdate()
    try {
        $list.Items.Clear()
        foreach ($r in $rows) {
            $it = New-Object System.Windows.Forms.ListViewItem([string]$r.Server)
            $deployed = ''; if ([string]$r.Deployed) { $deployed = ('{0} by {1}' -f ([string]$r.Deployed -replace '^(\S+ \d\d:\d\d):\d\d$', '$1'), $r.By) }   # to the minute: the page has the second
            foreach ($value in @([string]$r.State, [string]$r.Detail, $deployed, [string]$r.Checked)) { [void]$it.SubItems.Add($value) }
            $it.UseItemStyleForSubItems = $false; $it.ToolTipText = [string]$r.Detail
            switch ([string]$r.Kind) {
                'ok' { $it.SubItems[1].BackColor = [System.Drawing.Color]::Honeydew }
                'act' { $it.SubItems[1].BackColor = [System.Drawing.Color]::Khaki }
                'bad' { $it.SubItems[1].BackColor = [System.Drawing.Color]::MistyRose }
                'silent' { $it.SubItems[1].BackColor = [System.Drawing.Color]::Gainsboro }
                '' { $it.SubItems[1].ForeColor = [System.Drawing.Color]::DimGray }
            }
            $it.Checked = ($keep -contains [string]$r.Server)
            [void]$list.Items.Add($it)
        }
    } finally { $list.EndUpdate(); $script:GridProgrammatic = $false; $State.Filling = $false }
    Update-TaskSchedulerButtons -State $State
}

function Update-TaskSchedulerWindow {
    # Fills the three lists from the last check of each server.  In the group files the counts carry the colour, never
    # the whole row: green on the count of servers that have the task in place, yellow on the count to act on, red on
    # the failing - each where it is above zero.  Where the task has more than one destination the group files get a
    # last column, "Sends to", and the task row says how many there are.  The group file that is shown and the ticks
    # stay as they are.  The row of the task the lists are about is the selected one.  A script that may not be
    # deployed shows in red, a syslog server that is not set in yellow.  -KeepTasks: the task list stays as it is -
    # for the moment another of its rows is selected.
    param($State, [switch]$KeepTasks)
    $picked = Get-TaskSchedulerSelection -State $State
    $all = @(Get-TaskCatalogue)
    $State.TaskId = [string]$picked.Id; $State.Kind = [string]$picked.Kind
    $many = $false
    if (Test-TimedTask -Task $picked) { $State.HasTarget = $true }
    else {
        $dests = @(Get-TaskDestinations -TaskId $picked.Id -OrUnset)
        $State.HasTarget = (@($dests | Where-Object { [string]$_.Server }).Count -gt 0); $many = ($dests.Count -gt 1)
    }
    if ($script:Gui -and $script:Gui['Tips']) {
        $tips = @('Where to send, and which events', 'Enables and starts a task that was stopped')
        if ([string]$picked.Kind -eq 'DailyCheck') { $tips = @('When it runs, and when its results are fetched', 'Enables the task and runs it now') }
        elseif ([string]$picked.Kind -eq 'Custom') { $tips = @('Its name, when it runs, and its script', 'Enables the task and runs it now') }
        $script:Gui['Tips'].SetToolTip($State.SettingsButton, $tips[0]); $script:Gui['Tips'].SetToolTip($State.Start, $tips[1])
    }
    if (-not $KeepTasks) {
        $list = $State.Tasks
        $State.TasksPanel.Height = 64 + 20 * [math]::Min(6, [math]::Max(1, $all.Count))
        $State.Filling = $true
        $list.BeginUpdate()
        try {
            $list.Items.Clear()
            foreach ($entry in $all) {
                $row = Get-TaskListRow -Task $entry
                $it = New-Object System.Windows.Forms.ListViewItem([string]$entry.Name)
                foreach ($value in @($row.Version, $row.Script, $row.Signature, $row.Runs, $row.Detail)) { [void]$it.SubItems.Add([string]$value) }
                $it.Tag = [string]$entry.Id; $it.ToolTipText = [string]$entry.About
                $it.UseItemStyleForSubItems = $false
                if (@($row.Problems).Count -gt 0) { $it.SubItems[2].BackColor = [System.Drawing.Color]::MistyRose; $it.ToolTipText = (@($row.Problems) -join '; ') }
                if ($row.Unset) { $it.SubItems[5].BackColor = [System.Drawing.Color]::Khaki }
                [void]$list.Items.Add($it)
                if ([string]$entry.Id -eq [string]$picked.Id) { $it.Selected = $true }
            }
        } finally { $list.EndUpdate(); $State.Filling = $false }
    }
    $State.Verdicts = Get-TaskVerdicts -Task $picked
    $rows = @(Get-TaskGroupRows -Verdicts $State.Verdicts)
    if (@($rows | Where-Object { [string]$_.Group -eq [string]$State.Group }).Count -eq 0) {
        $first = @($rows | Where-Object { [int]$_.Servers -gt 0 })[0]
        if (-not $first) { $first = @($rows)[0] }
        $State.Group = $(if ($first) { [string]$first.Group } else { '' })
    }
    $grp = $State.Groups
    $State.Filling = $true
    $grp.BeginUpdate()
    try {
        $grp.Items.Clear()
        if ($many -and $grp.Columns.Count -eq 8) { [void]$grp.Columns.Add('Sends to', 260) }
        elseif (-not $many -and $grp.Columns.Count -gt 8) { $grp.Columns.RemoveAt(8) }
        foreach ($r in $rows) {
            $it = New-Object System.Windows.Forms.ListViewItem([string]$r.Group)
            foreach ($value in @([string]$r.Servers, [string]$r.'In place', [string]$r.'To act on', [string]$r.Failing, [string]$r.'Not deployed', [string]$r.'No answer', [string]$r.'Not checked')) { [void]$it.SubItems.Add($value) }
            if ($many) { [void]$it.SubItems.Add([string]$r.'Sends to') }
            $it.UseItemStyleForSubItems = $false
            if ([int]$r.'In place' -gt 0) { $it.SubItems[2].BackColor = [System.Drawing.Color]::Honeydew }
            if ([int]$r.'To act on' -gt 0) { $it.SubItems[3].BackColor = [System.Drawing.Color]::Khaki }
            if ([int]$r.Failing -gt 0) { $it.SubItems[4].BackColor = [System.Drawing.Color]::MistyRose }
            [void]$grp.Items.Add($it)
            if ([string]$r.Group -eq [string]$State.Group) { $it.Selected = $true }
        }
    } finally { $grp.EndUpdate(); $State.Filling = $false }
    Update-TaskSchedulerServers -State $State
}

function Get-TaskProbeProblem {
    # '' when Estimate volume or Test connection has something to ask the servers named, else what is missing - in
    # the words of the status line: a destination for them, a syslog server, or a ticked category.
    param($Task, [string[]]$Servers, [ValidateSet('Estimate', 'TestConnection')][string]$Mode)
    $routing = Get-TaskRouting -TaskId $Task.Id
    $batches = @(Get-TaskBatches -Routing $routing -Servers @(Get-UniqueNames $Servers))
    if ($batches.Count -eq 0) { return 'No destination is for the ticked servers: Settings..., then Assign...' }
    if ($Mode -eq 'TestConnection') {
        if (@($batches | Where-Object { [string]$_.Destination.Server }).Count -eq 0) { return 'Name the syslog server first: Settings...' }
        return ''
    }
    foreach ($b in $batches) { if (@(Get-SyslogCategories -Settings $b.Destination | Where-Object { $_.Ticked }).Count -gt 0) { return '' } }
    return 'No category of events is ticked: Settings...'
}

function Invoke-TaskSchedulerAction {
    # One press in the Task Scheduler window, for the servers that are ticked in it at the press: a tick or another
    # group file chosen while the call runs changes nothing of it.  The buttons wait meanwhile - a call to the
    # servers keeps the window painted, and a second press must not get into it - then the lists are filled again.
    # Start, Stop and Remove go only to the ticked servers they apply to by the last check (Get-TaskActionServers);
    # how many were passed over is said in the window.
    # Deploy, the settings and the report are those of the kind of task that is selected.  Add task... and Remove
    # task change the list of tasks and no server: a task of one's own is taken out of the list only while no server
    # has it by its last check.
    param($State, [ValidateSet('Check', 'Estimate', 'Test', 'Deploy', 'Start', 'Stop', 'Remove', 'Settings', 'Report', 'Help', 'AddTask', 'RemoveTask')][string]$Action)
    if ($State.Busy) { return }
    $State.Busy = $true
    foreach ($b in @($State.Buttons)) { $b.Enabled = $false }
    $picked = Get-TaskSchedulerSelection -State $State
    $ticked = @(Get-GridChecked -Grid $State.Servers)
    $targets = $ticked
    if ($Action -in 'Start', 'Stop', 'Remove') { $targets = @(Get-TaskActionServers -Verdicts $State.Verdicts -Servers $ticked -Action $Action) }
    $say = { param([string]$Line) $State.Status.Text = $Line; $State.Status.Refresh() }
    $control = {
        param([string]$Mode, [string]$Why)
        if ($targets.Count -eq 0) { & $say ('{0}: {1} on the ticked servers by their last check' -f $Action, $Why); return }
        & $say ($Action + ' ...')
        $said = [string](Invoke-TaskControl -Task $picked -Servers $targets -Mode $Mode)
        if ($said -and $targets.Count -lt $ticked.Count) { $said += (' - {0} ticked server(s) passed over: {1} there' -f ($ticked.Count - $targets.Count), $Why) }
        & $say $said
    }
    try {
        switch ($Action) {
            'Check' { & $say ('Asking {0} server(s) ...' -f $targets.Count); $got = @(Invoke-TaskCheck -Servers $targets); & $say ('Check: {0} of {1} server(s) answered' -f @($got | Where-Object { $_.Reachable }).Count, $targets.Count) }
            'Estimate' {
                if (Test-TimedTask -Task $picked) { & $say 'Estimate volume is for the task that sends events.'; break }
                $missing = Get-TaskProbeProblem -Task $picked -Servers $targets -Mode 'Estimate'
                if ($missing) { & $say $missing; break }
                & $say ('Counting the events of the last 24 hours on {0} server(s) ...' -f $targets.Count)
                $asked = @(Invoke-TaskProbes -Task $picked -Servers $targets -Mode 'Estimate')
                & $say ''
                if ($asked.Count -gt 0) { Show-DetailsWindow -Title 'Estimated volume' -Html (Get-TaskEstimateHtml -Task $picked -Servers $asked) -Owner $State.Form }
            }
            'Test' {
                if (Test-TimedTask -Task $picked) { & $say 'Test connection is for the task that sends events.'; break }
                $missing = Get-TaskProbeProblem -Task $picked -Servers $targets -Mode 'TestConnection'
                if ($missing) { & $say $missing; break }
                & $say ('{0} server(s) try a connection to the syslog server ...' -f $targets.Count)
                $asked = @(Invoke-TaskProbes -Task $picked -Servers $targets -Mode 'TestConnection')
                & $say ''
                if ($asked.Count -gt 0) { Show-DetailsWindow -Title 'Connection test' -Html (Get-TaskTestHtml -Task $picked -Servers $asked) -Owner $State.Form }
            }
            'Deploy' {
                & $say 'Deploy and start ...'
                if (Test-TimedTask -Task $picked) { & $say (Invoke-TimedTaskDeploy -Task $picked -Servers $targets) } else { & $say (Invoke-TaskDeploy -Task $picked -Servers $targets) }
            }
            'Start' { & $control 'start' 'no stopped task' }
            'Stop' { & $control 'stop' 'no task to stop' }
            'Remove' { & $control 'remove' 'nothing of the task' }
            'Settings' {
                if ([string]$picked.Kind -eq 'DailyCheck') { if (Show-DailyCheckSettingsDialog -Owner $State.Form) { & $say 'Settings saved. A server gets another time with the next deployment.' } }
                elseif ([string]$picked.Kind -eq 'Custom') { if (Show-CustomTaskDialog -Task $picked -Owner $State.Form) { & $say 'Task saved. A server gets it with the next deployment.' } }
                elseif (Show-TaskDestinationsDialog -Task $picked -Group ([string]$State.Group) -Owner $State.Form) { & $say 'Settings saved. A server gets them with the next deployment.' }
            }
            'AddTask' {
                $added = [string](Show-CustomTaskDialog -Owner $State.Form)
                if ($added) { $State.TaskId = $added; & $say ('Task "{0}" added: tick the servers it is for, then Deploy and start.' -f $added) }
            }
            'RemoveTask' {
                if ([string]$picked.Kind -ne 'Custom') { & $say 'Remove task is for a task of your own.'; break }
                $holding = @(Get-TaskServersHolding -TaskId $picked.Id)
                if ($holding.Count -gt 0) { & $say ('"{0}" is on {1} server(s) by their last check: Remove takes it off them first.' -f $picked.Name, $holding.Count); break }
                $answer = Show-PatcherMessage -Title 'Remove a task' -Buttons 'YesNo' -Icon 'Warning' -Default 'Button2' -Text ("Take the task ""{0}"" out of the list?`n`nIts script stays in the toolkit's tasks\custom folder. A server that has the task and was not asked keeps it: press Check for the servers first." -f $picked.Name)
                if ($answer -eq 'Yes' -and (Remove-CustomTask -Id $picked.Id)) { $State.TaskId = ''; & $say ('Task "{0}" taken out of the list.' -f $picked.Name) }
            }
            'Report' {
                $report = $(if (Test-TimedTask -Task $picked) { Export-TimedTaskReport -Task $picked } else { Export-TaskReport -Task $picked })
                if ($report) { & $say ('Report written: ' + [string]$report.Html); Show-ReportDone -Report $report }
            }
            'Help' { Show-DetailsWindow -Title 'Help: Task Scheduler' -Html (Get-TaskSchedulerHelpHtml) -Owner $State.Form }
        }
    } catch {
        Write-PatchLog ('Task Scheduler ({0}): {1}' -f $Action, (Get-ShortError $_)) 'ERROR'
        & $say ('{0} failed: {1}' -f $Action, (Get-ShortError $_))
    } finally {
        $State.Busy = $false
        if (-not $State.Form.IsDisposed) { Update-TaskSchedulerWindow -State $State }
    }
}

function Show-TaskSchedulerWindow {
    # The "Task Scheduler..." button: the window, on the group file the Commands tab shows where it shows one.  The
    # servers are ticked in the window itself: the ticks of the Commands tab do not count here.
    $group = ''; try { $group = [string]$script:Gui['CommandGroupCombo'].SelectedItem } catch { }
    $st = New-TaskSchedulerForm -Group $group
    try { [void]$st.Form.ShowDialog($script:Gui['Form']) } finally { $st.Form.Dispose() }
}
