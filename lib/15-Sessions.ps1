# =====================================================================
#  15-Sessions.ps1  -  SEVERAL WINDOWS ON ONE TOOLKIT FOLDER: WHO IS HERE, WHO HOLDS A SERVER, WHAT CHANGED
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  Several administrators log on to the one management server and start the same toolkit folder, and one
#  administrator opens several windows to work on different groups at once.  This file lets the windows see each
#  other, through small files in the folder they share - nothing is sent anywhere and no server is asked:
#    state\sessions\<id>.json   one file per open window: who, since when, what it is doing, and a heartbeat it
#                               rewrites every few seconds.  A window that is gone (closed, or ended by an error)
#                               is recognised by its process, and its file is removed by whoever notices.
#    state\locks\<server>.json  the UPDATE LOCK of a server: who is updating it, from which window, since when.
#                               Taken before a change that belongs to an update (PATCH IT!, STAGE ONLY, a software
#                               install or removal, a reboot, the Trellix Agent services) and kept while the update
#                               is open on the server: an install still running, a reboot still pending.  It is
#                               lifted when the server has nothing open any more - it has rebooted.  The same
#                               person carries on from any window; anyone else is told who holds it, and may take
#                               it over after a confirmation (logged) - the way out when a lock was left behind.
#                               Checks, audits, reports and commands are never stopped by a lock.
#    the mark                   top right of every console: each user, the number of windows and what they are
#                               doing, with a light that blinks at every look at the shared folder.
#    refresh                    results another window wrote into state\servers\ are taken in when they have
#                               settled - only the files that changed - and the console on screen repaints once.
#    state\messages\            a line one administrator types for the others, on the page behind the mark: one
#                               small file per window it is for, read at that window's next look and deleted in the
#                               same step.  The conversation itself is held in the memory of each window and nowhere
#                               else - not in the log, not in a report - and is gone when the window closes.  A
#                               window with unread lines flashes: its mark, its title, its icon.
#    another window             the New window button left of the mark, and the offer made when something has to
#                               wait for a running action: a second window of the toolkit for the same person,
#                               started the way this one was (Start-ToolkitWindow).  It never elevates.
#  One timer does the looking (Invoke-SessionTick): it lists the sessions and the locks folder and reads a file only
#  when its time changed, looks at the time of the results folder, and lists the messages folder - a file there is
#  read only when it is for this window.
# ---------------------------------------------------------------------
#  REVIEW RECORD  -  15-Sessions.ps1
#  New 2026-12-03 (version 2.4: administrators in the field run several windows, and several of them at once).
#  Full code review of version 2.4, 2026-12-03 (CR21, see CODE-REVIEW.md).  Changed here: CR21-01 the lock file of a
#  free server is created in one step; CR21-03 a restart that a software install asked for keeps the lock; CR21-06 a
#  server the action did nothing on gives its lock back; CR21-07 a server listed by its address has a lock of its
#  own; CR21-08 a repaint that fails is not a fault of the shared folder; CR21-09 a file met in the middle of its
#  write is read again at the next look.
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : _________CF_____________________   Date : _____4-12-26_________
#  Verdict    : [x] Approved   [ ] Approved with comments   [ ] Changes required
#  Comments   :
#    -
# =====================================================================

$script:Session = $null   # this window's entry, once Start-ToolkitSession has written it ($null = not shared: nothing here acts)

function Test-SessionsOn {
    # The Settings box, and never on a spoke: its window works on the one computer it runs on
    return ([bool]$script:Config.ShareSessions -and -not $script:SpokeMode)
}

function Get-SessionFolder {
    # state\sessions\: beside the results folder (state\servers), so the windows that share results share this too
    if ($script:Config.SessionFolder) { return [string]$script:Config.SessionFolder }
    return (Join-Path (Split-Path -Path (Get-StateFolder) -Parent) 'sessions')
}

function Get-LockFolder {
    if ($script:Config.LockFolder) { return [string]$script:Config.LockFolder }
    return (Join-Path (Split-Path -Path (Get-StateFolder) -Parent) 'locks')
}

function Get-SessionUser {
    # The account the window runs as - not the WinRM credentials it may use on the servers
    $who = $script:Operator
    if (-not $who) { $who = "$env:USERDOMAIN\$env:USERNAME" }
    return [string]$who
}

function Get-ShortUserName { param([string]$User) return (([string]$User -split '\\')[-1]) }

function ConvertTo-SessionTime { param([datetime]$When) return $When.ToUniversalTime().ToString('o', [System.Globalization.CultureInfo]::InvariantCulture) }

function ConvertFrom-SessionTime {
    # The time a file holds, as UTC; MinValue when it holds none
    param($Text)
    $out = [datetime]::MinValue
    if ($Text -is [datetime]) { return $Text.ToUniversalTime() }
    if ([datetime]::TryParse([string]$Text, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::RoundtripKind, [ref]$out)) { return $out.ToUniversalTime() }
    return [datetime]::MinValue
}

function Read-SessionJson {
    # A session or lock file as an object; $null when it is not there, is being written this instant, or holds no JSON.
    # Quiet on purpose: the next look reads it again.
    param([string]$Path)
    try {
        $text = [System.IO.File]::ReadAllText($Path)
        if (-not $text) { return $null }
        return ($text | ConvertFrom-Json)
    } catch { return $null }
}

function Write-SessionJson {
    param($Object, [string]$Path)
    [System.IO.File]::WriteAllText($Path, ($Object | ConvertTo-Json -Depth 4 -Compress), (New-Object System.Text.UTF8Encoding($false)))
}

function Test-SessionAlive {
    # Is the window that wrote this session file or lock still running?  On this computer its process decides: it is
    # there, started when the file says, or it is gone.  For a window on another computer only its heartbeat can say.
    param($Doc, [datetime]$Beat = [datetime]::MinValue)
    if (-not $Doc) { return $false }
    if ([string]$Doc.Computer -ieq [string]$env:COMPUTERNAME) {
        try {
            $proc = [System.Diagnostics.Process]::GetProcessById([int]$Doc.ProcessId)
            # another account's process may refuse its start time: it exists, and that is enough
            try { return ([string]$proc.StartTime.ToUniversalTime().Ticks -eq [string]$Doc.ProcessStart) } catch { return $true }
        } catch { return $false }
    }
    return (($Beat -ne [datetime]::MinValue) -and ([datetime]::UtcNow - $Beat).TotalSeconds -lt 120)
}

# ---------------------------------------------------------------------
#  This window's own entry
# ---------------------------------------------------------------------
function Start-ToolkitSession {
    # Lists this window in state\sessions\.  $true when sessions are shared - also for a window that could not write
    # its entry (NOT LISTED: it still reads the others and their locks; one line in the log).  $false when the
    # Settings box is off or on a spoke (nothing is logged), or when the folder cannot be made or read (one line in
    # the log): the window then works by itself.
    param([string]$Folder = '', [string]$LockFolder = '')
    if ($Folder) { $script:Config.SessionFolder = $Folder }
    if ($LockFolder) { $script:Config.LockFolder = $LockFolder }
    $script:Session = $null
    if (-not (Test-SessionsOn)) { return $false }
    try {
        foreach ($dir in @((Get-SessionFolder), (Get-LockFolder))) { if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null } }
        $started = [datetime]::UtcNow
        $id = ('{0}-{1}-{2}' -f ([string]$env:COMPUTERNAME).ToLower(), $PID, $started.ToString('HHmmss'))
        $procStart = '0'; try { $procStart = [string][System.Diagnostics.Process]::GetCurrentProcess().StartTime.ToUniversalTime().Ticks } catch { }
        $script:Session = @{
            Id = $id; User = (Get-SessionUser); Computer = [string]$env:COMPUTERNAME; ProcessId = [int]$PID; ProcessStart = $procStart; Started = $started
            Path = (Join-Path (Get-SessionFolder) ($id + '.json')); Activity = ''; ActiveAt = $started; BeatAt = [datetime]::MinValue
            Others = @(); Locks = @{}; View = ''; Files = @{}; LockFiles = @{}; ResultsStamp = 0L; ResultsSince = $null; ResultsReady = $false
            Pulse = $false; Fault = ''; RefreshWanted = $false; ReadOnly = $false; ReadOnlyWhy = ''; LockWarned = $false
            # the messages: the conversation as this window saw it - here and nowhere else - and what of it is unread
            Talk = (New-Object System.Collections.Generic.List[object]); TalkNo = 0; SendNo = 0; Unread = 0; UnreadFrom = @(); Blink = $false; MessageSeen = @{}
            TalkSaid = [bool]$script:Config.SessionMessages
        }
        try { Write-SessionBeat }
        catch {
            # The folder is there and this account may not write into it (a window that is not elevated, in a folder only
            # administrators may change): the window is NOT LISTED for the others - but it still sees them, their update
            # locks and their results, and leaves a server another person is updating alone.  Said in the mark and here.
            $why = $_.Exception; while ($why.InnerException) { $why = $why.InnerException }
            $script:Session.ReadOnly = $true; $script:Session.ReadOnlyWhy = [string]$why.Message
            $null = Update-SessionView   # throws when the folder cannot even be read: then there is no session at all (below)
            Write-PatchLog ("This window is NOT LISTED for the other sessions: {0} could not be written ({1}). It still shows them and leaves the servers they are updating alone, but they do not see this window or what it updates. Give this account the right to change files in the toolkit folder, or start the window elevated." -f (Get-SessionFolder), $script:Session.ReadOnlyWhy) 'WARN'
            return $true
        }
        $null = Update-SessionView
        $others = @($script:Session.Others | Where-Object { -not $_.This })
        Write-PatchLog ("Session {0} listed in {1}: {2}" -f $id, (Get-SessionFolder), $(if ($others.Count -eq 0) { 'no other window is open on this toolkit folder' } else { '{0} other window(s) open: {1}' -f $others.Count, ((@($others | ForEach-Object { '{0} ({1})' -f $_.User, $_.Status })) -join ', ') })) 'INFO'
        return $true
    } catch {
        $script:Session = $null
        Write-PatchLog ("Sessions are not shared: {0} could not be written ({1}). This window is not listed for the others and sees no update locks." -f (Get-SessionFolder), (Get-ShortError $_)) 'WARN'
        return $false
    }
}

function Stop-ToolkitSession {
    # The window closes: its entry goes.  An update lock it holds on a server with an update still open stays - that is
    # what the lock is for; the same person picks it up from the next window.  The messages go with the window.
    $se = $script:Session
    if (-not $se) { return }
    try { Clear-SessionMessages } catch { }
    try { if (-not $se.ReadOnly -and (Test-Path -LiteralPath $se.Path)) { Remove-Item -LiteralPath $se.Path -Force -ErrorAction Stop } } catch { }
    $script:Session = $null
}

function Get-SessionActivity {
    # What the window is doing, for the others: the name of the action that runs, or nothing
    if ($script:Gui['Busy']) { return [string]$script:Gui['BusyName'] }
    return ''
}

function Write-SessionBeat {
    # This window's file, rewritten: the heartbeat, what it is doing, and when the window was last in front
    $se = $script:Session
    if (-not $se) { return }
    $now = [datetime]::UtcNow
    $se.TalkSaid = [bool]$script:Config.SessionMessages   # what the entry says about messages: a change of the box is a reason to rewrite it (Invoke-SessionTick)
    if ($se.ReadOnly) { $se.BeatAt = $now; $se.Activity = Get-SessionActivity; return }   # not listed: there is no entry to rewrite
    try { if ([System.Windows.Forms.Form]::ActiveForm) { $se.ActiveAt = $now } } catch { }
    $se.Activity = Get-SessionActivity
    $console = ''; try { if ($script:Gui['Tabs']) { $console = [string]$script:Gui['Tabs'].SelectedTab.Tag } } catch { }
    $doc = [ordered]@{
        Id = $se.Id; User = $se.User; Computer = $se.Computer; ProcessId = $se.ProcessId; ProcessStart = $se.ProcessStart
        Started = (ConvertTo-SessionTime $se.Started); Beat = (ConvertTo-SessionTime $now); ActiveAt = (ConvertTo-SessionTime $se.ActiveAt)
        Activity = $se.Activity; Console = $console; Version = [string]$script:Config.ToolVersion
        Messages = [bool]$script:Config.SessionMessages   # this window takes the lines the others write (Send-SessionMessage)
    }
    Write-SessionJson -Object $doc -Path $se.Path
    $se.BeatAt = $now
}

function Get-SessionStatusText {
    # One window in a word or two: busy with an action, active (in front lately), idle for so long, or not responding
    param([string]$Activity, [datetime]$Beat, [datetime]$ActiveAt)
    $now = [datetime]::UtcNow
    if ($Activity) { return ('busy: ' + $Activity) }
    $late = 3 * [int]$script:Config.SessionBeatSeconds + 15
    if ($Beat -ne [datetime]::MinValue -and ($now - $Beat).TotalSeconds -gt $late) { return 'not responding' }
    $idle = [int]($now - $ActiveAt).TotalMinutes
    if ($ActiveAt -ne [datetime]::MinValue -and $idle -ge [int]$script:Config.SessionIdleMinutes) { return ('idle {0} min' -f $idle) }
    return 'active'
}

function Update-SessionView {
    # Looks at state\sessions\ and state\locks\: a file is read only when its time changed since the last look.  Fills
    # $script:Session.Others (every window that is open, this one included) and .Locks (lock key -> lock).  $true when
    # anything a console shows differs from the last look.
    $se = $script:Session
    if (-not $se) { return $false }
    $list = New-Object System.Collections.Generic.List[object]
    $seen = @{}
    foreach ($file in @([System.IO.Directory]::GetFiles((Get-SessionFolder), '*.json'))) {
        $key = $file.ToLower(); $seen[$key] = $true
        $ticks = 0L; try { $ticks = [System.IO.File]::GetLastWriteTimeUtc($file).Ticks } catch { continue }
        $hit = $se.Files[$key]
        if (-not $hit -or $hit.Ticks -ne $ticks) {
            $doc = Read-SessionJson -Path $file
            # being written this instant: what was read before stands - under the time it was read at, so that the next look
            # reads the file again (the time moves when the write begins; kept with the old content, the new was never read)
            if (-not $doc -or -not $doc.PSObject.Properties['Id'] -or -not $doc.Id) { if (-not $hit) { continue } }
            else { $hit = @{ Ticks = $ticks; Doc = $doc }; $se.Files[$key] = $hit }
        }
        $doc = $hit.Doc
        $beat = ConvertFrom-SessionTime $doc.Beat
        $isThis = ([string]$doc.Id -eq $se.Id)
        if (-not $isThis -and -not (Test-SessionAlive -Doc $doc -Beat $beat)) {
            # gone without saying so (ended from the Task Manager, an error): its file goes - from this computer at once,
            # from another one when it has been silent for a day
            if ([string]$doc.Computer -ieq [string]$env:COMPUTERNAME -or ([datetime]::UtcNow - $beat).TotalHours -gt 24) { try { [System.IO.File]::Delete($file) } catch { } }
            continue
        }
        $activity = [string]$doc.Activity; $activeAt = ConvertFrom-SessionTime $doc.ActiveAt
        if ($isThis) { $activity = Get-SessionActivity; $beat = [datetime]::UtcNow; $activeAt = $se.ActiveAt }
        $list.Add([pscustomobject]@{
            Id = [string]$doc.Id; User = [string]$doc.User; Mine = ([string]$doc.User -ieq $se.User); This = $isThis; Computer = [string]$doc.Computer
            Started = (ConvertFrom-SessionTime $doc.Started); Beat = $beat; Activity = $activity; Console = [string]$doc.Console
            Status = (Get-SessionStatusText -Activity $activity -Beat $beat -ActiveAt $activeAt)
            TakesMessages = [bool]($doc.PSObject.Properties['Messages'] -and $doc.Messages)
        })
    }
    foreach ($k in @($se.Files.Keys)) { if (-not $seen[$k]) { $se.Files.Remove($k) } }
    $se.Others = $list.ToArray()

    $locks = @{}; $seenLocks = @{}
    foreach ($file in @([System.IO.Directory]::GetFiles((Get-LockFolder), '*.json'))) {
        $key = $file.ToLower(); $seenLocks[$key] = $true
        $ticks = 0L; try { $ticks = [System.IO.File]::GetLastWriteTimeUtc($file).Ticks } catch { continue }
        $hit = $se.LockFiles[$key]
        if (-not $hit -or $hit.Ticks -ne $ticks) {
            $doc = Read-SessionJson -Path $file
            if (-not $doc -or -not $doc.PSObject.Properties['Key'] -or -not $doc.Key) { if (-not $hit) { continue } }   # being written: as above
            else { $hit = @{ Ticks = $ticks; Doc = $doc }; $se.LockFiles[$key] = $hit }
        }
        $locks[[string]$hit.Doc.Key] = $hit.Doc
    }
    foreach ($k in @($se.LockFiles.Keys)) { if (-not $seenLocks[$k]) { $se.LockFiles.Remove($k) } }
    $se.Locks = $locks

    $view = ((@($se.Others | Sort-Object Id | ForEach-Object { '{0}/{1}' -f $_.Id, $_.Status })) -join ';') + '#' + ((@($locks.Keys | Sort-Object | ForEach-Object { $l = $locks[$_]; '{0}/{1}/{2}/{3}' -f $_, $l.SessionId, $l.Phase, $l.State })) -join ';')
    $changed = ($view -ne $se.View)
    $se.View = $view
    return $changed
}

# ---------------------------------------------------------------------
#  The update lock of a server
# ---------------------------------------------------------------------
function Get-ServerLockKey {
    # SRV01 in one group file and srv01.corp.local in another are one box (the rule of the open install runs): the lock
    # goes by the first label.  Two servers of two domains with one name share a lock - that only ever holds back.
    # A server listed by its IP address has a lock of its own (Get-ServerLabel keeps an address whole).
    param([string]$Server)
    return ((Get-ServerLabel $Server) -replace '[^a-z0-9\-_]', '_')
}

function Get-ServerLockPath { param([string]$Server) return (Join-Path (Get-LockFolder) ((Get-ServerLockKey $Server) + '.json')) }

function Get-ServerLock {
    # The lock on a server as this window last saw it ($null = none, or sessions are not shared)
    param([string]$Server)
    if (-not $script:Session -or -not $Server) { return $null }
    return $script:Session.Locks[(Get-ServerLockKey $Server)]
}

function Test-LockHolderHere {
    # Is the window that holds this lock open?
    param($Lock)
    if (-not $Lock -or -not $script:Session) { return $false }
    if ([string]$Lock.SessionId -eq $script:Session.Id) { return $true }
    if (@($script:Session.Others | Where-Object { $_.Id -eq [string]$Lock.SessionId }).Count -gt 0) { return $true }
    return (Test-SessionAlive -Doc $Lock)
}

function Get-ServerLockText {
    # The In use cell of a server: '' when nobody holds it; "you" / "you (other window)" / the holder's name, then what
    # for - the action that runs there now, or what is still open ("reboot pending")
    param([string]$Server)
    $lock = Get-ServerLock -Server $Server
    if (-not $lock) { return '' }
    $who = Get-ShortUserName ([string]$lock.User)
    if ([string]$lock.SessionId -eq $script:Session.Id) { $who = 'you' }
    elseif ([string]$lock.User -ieq $script:Session.User) { $who = 'you (other window)' }
    $what = [string]$lock.State
    if ([string]$lock.Phase -eq 'action') { $what = [string]$lock.Action; if (-not (Test-LockHolderHere -Lock $lock)) { $what = 'window closed during ' + [string]$lock.Action } }
    if ($what) { return ('{0}: {1}' -f $who, $what) }
    return $who
}

function Get-ServerUpdateOpenText {
    # What is still open on a server after an update action: an install run noted and not recorded, or a reboot pending -
    # Windows' own flags, or a software install since the last boot that ended with "restart needed" (3010), which the
    # consoles show as a pending reboot too.  ('' = nothing: the lock can go)
    param([string]$Server)
    $flag = Get-InstallFlag -Server $Server
    if ($flag) { return ('installing {0}' -f ((@($flag.KBs) | Where-Object { $_ }) -join ', ')).Trim() }
    $s = Get-CollectorResult -Name 'Status' -Server $Server
    if ($s -and $s.Reachable -and ($s.PendingReboot -or $s.SoftwareRebootPending)) { return 'reboot pending' }
    return ''
}

function New-ServerLockDocument {
    param([string]$Server, [string]$Action, [string]$Note = '', [string]$TakenFrom = '', [datetime]$Since = [datetime]::UtcNow)
    $se = $script:Session
    return [ordered]@{
        Key = (Get-ServerLockKey $Server); Server = $Server; User = $se.User; SessionId = $se.Id; Computer = $se.Computer; ProcessId = $se.ProcessId; ProcessStart = $se.ProcessStart
        Action = $Action; Phase = 'action'; State = ''; Note = $Note; Since = (ConvertTo-SessionTime $Since); Updated = (ConvertTo-SessionTime ([datetime]::UtcNow)); TakenFrom = $TakenFrom
    }
}

function Request-ServerLock {
    # Asks for the update lock of one server for this window.  @{ Granted; Lock (the holder's, when refused); Busy (its
    # window is running an action there now); TookFrom (the user it was taken over from) }.
    #   nobody holds it                          -> granted (the file is created in one step: of two windows only one succeeds)
    #   this window holds it                     -> granted
    #   the same person, no action running there -> granted: the lock moves to this window
    #   anyone else, or an action running there  -> refused, unless -TakeOver
    param([Parameter(Mandatory = $true)][string]$Server, [string]$Action = '', [string]$Note = '', [switch]$TakeOver)
    $se = $script:Session
    if (-not $se) { return @{ Granted = $true; Lock = $null; Busy = $false; TookFrom = '' } }
    $path = Get-ServerLockPath -Server $Server
    if ($se.ReadOnly) {
        # a window that is not listed cannot write a lock: it reads them.  A server nobody holds, or one its own user holds
        # with no action running, is granted - without a file; anyone else's is refused, and cannot be taken over.
        $have = $null; if ([System.IO.File]::Exists($path)) { $have = Read-SessionJson -Path $path }
        if (-not $have) { return @{ Granted = $true; Lock = $null; Busy = $false; TookFrom = '' } }
        $busy = ([string]$have.Phase -eq 'action' -and (Test-LockHolderHere -Lock $have))
        if ([string]$have.User -ieq $se.User -and -not $busy) { return @{ Granted = $true; Lock = $null; Busy = $false; TookFrom = '' } }
        return @{ Granted = $false; Lock = $have; Busy = $busy; TookFrom = '' }
    }
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    for ($try = 0; $try -lt 4; $try++) {
        $have = $null
        $there = [System.IO.File]::Exists($path)   # one look decides how the file is written below: a second look would let two windows both get the lock
        if ($there) { $have = Read-SessionJson -Path $path; if (-not $have) { Start-Sleep -Milliseconds 40; $have = Read-SessionJson -Path $path } }
        if (-not $have) {
            if ($there -and $try -lt 3) { continue }   # there, and not readable yet: look again
            try {
                $bytes = $utf8.GetBytes((New-ServerLockDocument -Server $Server -Action $Action -Note $Note | ConvertTo-Json -Depth 4 -Compress))
                if (-not $there) {
                    # nobody holds it: the file is created in one step.  A window that created it in the same instant makes
                    # this fail - and then this window reads who has it (the catch below).
                    $fs = New-Object System.IO.FileStream($path, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
                    try { $fs.Write($bytes, 0, $bytes.Length) } finally { $fs.Dispose() }
                    return @{ Granted = $true; Lock = $null; Busy = $false; TookFrom = '' }
                }
                # A file that never became readable (a window ended in the middle of writing it) is replaced - through one
                # handle that no other window can open meanwhile, and only when it still holds no lock at that moment.
                $taken = $false
                $fs = New-Object System.IO.FileStream($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
                try {
                    $old = New-Object byte[] ([int][math]::Min([long]$fs.Length, 65536L)); $got = $fs.Read($old, 0, $old.Length)
                    $text = $utf8.GetString($old, 0, $got).Trim()
                    if ($text) { try { $now = ($text | ConvertFrom-Json); if ($now -and $now.PSObject.Properties['SessionId'] -and $now.SessionId) { $taken = $true } } catch { } }
                    if (-not $taken) { $fs.Position = 0; $fs.Write($bytes, 0, $bytes.Length); $fs.SetLength($bytes.Length) }
                } finally { $fs.Dispose() }
                if (-not $taken) { return @{ Granted = $true; Lock = $null; Busy = $false; TookFrom = '' } }
                continue   # another window wrote its lock into it this instant: read who (after the last look: refused, below)
            } catch [System.IO.IOException] { continue }   # another window created it, or has it open, this instant: read who
        }
        if ([string]$have.SessionId -eq $se.Id) {
            $doc = New-ServerLockDocument -Server ([string]$have.Server) -Action $Action -Note $Note -TakenFrom ([string]$have.TakenFrom) -Since (ConvertFrom-SessionTime $have.Since)
            $doc.State = [string]$have.State   # what was open under it stays on record while the new action runs
            try { Write-SessionJson -Object $doc -Path $path } catch [System.IO.IOException] { Start-Sleep -Milliseconds 30; continue }   # another window has the file open this instant: look again in a moment
            return @{ Granted = $true; Lock = $null; Busy = $false; TookFrom = '' }
        }
        $busy = ([string]$have.Phase -eq 'action' -and (Test-LockHolderHere -Lock $have))
        $sameUser = ([string]$have.User -ieq $se.User)
        if (($sameUser -and -not $busy) -or $TakeOver) {
            $from = ''; if (-not $sameUser) { $from = [string]$have.User }
            $doc = New-ServerLockDocument -Server $Server -Action $Action -Note $Note -TakenFrom $from
            $doc.State = [string]$have.State   # what is open on the server stays on record under the new holder
            try { Write-SessionJson -Object $doc -Path $path } catch [System.IO.IOException] { Start-Sleep -Milliseconds 30; continue }   # another window has the file open this instant: look again in a moment
            $now = Read-SessionJson -Path $path
            if ($now -and [string]$now.SessionId -eq $se.Id) { return @{ Granted = $true; Lock = $have; Busy = $false; TookFrom = $from } }
            continue   # another window wrote after this one: look again
        }
        return @{ Granted = $false; Lock = $have; Busy = $busy; TookFrom = '' }
    }
    return @{ Granted = $false; Lock = (Read-SessionJson -Path $path); Busy = $false; TookFrom = '' }
}

function Get-LockHolderLine {
    # One refused server for the pop-up and the log: who holds it, since when, what for
    param([string]$Server, $Lock, [bool]$Busy)
    if (-not $Lock) { return ('{0,-36} its lock could not be read - look again in a moment' -f $Server) }
    $since = ConvertFrom-SessionTime $Lock.Since
    $when = '?'; if ($since -ne [datetime]::MinValue) { $when = $since.ToLocalTime().ToString('yyyy-MM-dd HH:mm') }
    $state = [string]$Lock.State
    if ($Busy) { $state = 'that window is running "' + [string]$Lock.Action + '" there now' }
    elseif ([string]$Lock.Phase -eq 'action') { $state = 'the window closed during "' + [string]$Lock.Action + '"' }
    elseif (-not $state) { $state = [string]$Lock.Action }
    return ('{0,-36} {1} since {2}: {3}' -f $Server, [string]$Lock.User, $when, $state)
}

function Confirm-ServerLocks {
    # Before a change that belongs to an update: takes the update lock of every server for this window and RETURNS THE
    # SERVERS IT MAY GO ON WITH.  A server another person holds, or another window is working on this instant, is named;
    # the operator may take those over (default No, logged) - the way out when a lock was left behind by an error - or
    # go on without them.  While another action runs alongside no pop-up may open: such servers are left out, and said.
    param([string[]]$Servers, [Parameter(Mandatory = $true)][string]$Action, [string]$Note = '')
    $names = @(Get-UniqueNames @($Servers))
    if (-not $script:Session -or $names.Count -eq 0) { return $names }
    $ok = @(); $held = @()
    foreach ($s in $names) {
        $r = Request-ServerLock -Server $s -Action $Action -Note $Note
        if ($r.Granted) { $ok += $s } else { $held += [pscustomobject]@{ Server = $s; Lock = $r.Lock; Busy = [bool]$r.Busy } }
    }
    if ($held.Count -gt 0) {
        $lines = @($held | ForEach-Object { Get-LockHolderLine -Server $_.Server -Lock $_.Lock -Busy $_.Busy })
        foreach ($line in $lines) { Write-PatchLog ("{0}: in use - {1}" -f $Action, ($line -replace '\s{2,}', ' ')) 'WARN' }
        $take = $false
        if ($script:Gui['NestedBusy'] -or -not $script:Gui['Form']) { Write-PatchLog ("{0}: {1} server(s) left out - another session holds their update lock" -f $Action, $held.Count) 'WARN' }
        elseif ($script:Session.ReadOnly) {
            Write-PatchLog ("{0}: {1} server(s) left out - another session holds their update lock, and this window cannot take one over (it is not listed: {2})" -f $Action, $held.Count, $script:Session.ReadOnlyWhy) 'WARN'
            $null = Show-PatcherMessage -Title 'In use by another session' -Icon 'Warning' -Text ("{0} server(s) are being updated from another session and are left out of this action:`n`n{1}`n`nThis window cannot take a lock over: it is not listed, because the session folder could not be written." -f $held.Count, ($lines -join "`n"))
        }
        else {
            $a = Show-PatcherMessage -Title 'In use by another session' -Buttons 'YesNo' -Icon 'Warning' -Default 'Button2' -Text ("{0} server(s) are being updated from another session:`n`n{1}`n`nNo  = leave them out of this action; the others go on.`nYes = take them over. Only when that session has finished with them, or its lock was left behind by an error.`n`nTake these servers over?" -f $held.Count, ($lines -join "`n"))
            $take = ($a -eq 'Yes')
        }
        if ($take) {
            foreach ($h in $held) {
                $r = Request-ServerLock -Server $h.Server -Action $Action -Note $Note -TakeOver
                if ($r.Granted) { $ok += $h.Server; Write-PatchLog ("UPDATE LOCK TAKEN OVER by {0} on {1} for {2} - it was held by {3}" -f (Get-OperatorIdentity), $h.Server, $Action, ((Get-LockHolderLine -Server '' -Lock $h.Lock -Busy $h.Busy).Trim())) 'WARN' }
                else { Write-PatchLog ("{0}: the update lock on {1} could not be taken over - left out" -f $Action, $h.Server) 'WARN' }
            }
        }
    }
    if ($script:Session.ReadOnly -and $ok.Count -gt 0 -and -not $script:Session.LockWarned) {
        $script:Session.LockWarned = $true
        Write-PatchLog ("{0}: this window is not listed, so no update lock is written for {1} server(s) - the other sessions do not see that they are being updated here" -f $Action, $ok.Count) 'WARN'
    }
    $null = Update-SessionView
    Update-SessionMarks
    Update-LockCells   # this window's own grid says "you: <action>" now, while the action runs
    return @($names | Where-Object { $ok -contains $_ })   # in the order they were asked for
}

function Complete-ServerLocks {
    # After the action: a server with an update still open - an install running, a reboot pending - keeps its lock,
    # marked "open" with what is open; any other server loses it.  Only locks this window holds are touched.
    # A lock the action took fresh - nothing was open under it before - stays only where the action itself may have
    # left something open:
    #   -Changed  the servers the action did something on (an install or a removal went to them).  A server it left
    #             alone - the operator stopped at a confirmation, the plan held the server back - loses the lock again,
    #             whatever was pending there before: that is not this window's update, and "In use" must not say so.
    #   -Release  the action opens nothing itself (STAGE ONLY, a reboot, the Trellix Agent buttons): the lock goes at
    #             its end, whatever else is pending on the server.
    # A lock that was already "open" before the action is left as it was; so is one on a server with an install run noted.
    param([string[]]$Servers, [switch]$Release, [string[]]$Changed)
    $se = $script:Session
    if (-not $se -or $se.ReadOnly) { return }
    $told = ($Release -or $PSBoundParameters.ContainsKey('Changed'))   # the caller says which servers the action touched (neither: every server counts)
    $touched = @{}; if (-not $Release) { foreach ($c in @($Changed)) { if ($c) { $touched[(Get-ServerLockKey $c)] = $true } } }
    foreach ($s in @(Get-UniqueNames @($Servers))) {
        $path = Get-ServerLockPath -Server $s
        try {
            $have = Read-SessionJson -Path $path
            if (-not $have -or [string]$have.SessionId -ne $se.Id) { continue }
            $open = Get-ServerUpdateOpenText -Server $s
            if ($told -and -not $touched[(Get-ServerLockKey $s)] -and -not (Get-InstallFlag -Server $s) -and -not [string]$have.State) { $open = '' }   # taken fresh, and this action opened nothing there
            if (-not $open) { [System.IO.File]::Delete($path); continue }
            $doc = New-ServerLockDocument -Server ([string]$have.Server) -Action ([string]$have.Action) -Note ([string]$have.Note) -TakenFrom ([string]$have.TakenFrom) -Since (ConvertFrom-SessionTime $have.Since)
            $doc.Phase = 'open'; $doc.State = $open
            Write-SessionJson -Object $doc -Path $path
        } catch { Write-PatchLog ("The update lock on {0} was not updated: {1}" -f $s, (Get-ShortError $_)) 'WARN' }
    }
    $null = Update-SessionView
    Update-SessionMarks
    Update-LockCells
}

function Update-ServerLocksFromStatus {
    # A lock that outlived its action is lifted when the server has nothing open any more: the install run is recorded
    # and no reboot is pending - the server has rebooted.  Any window may see that, from a status read after the lock was
    # last written; the lock of a window that is in the middle of an action is left alone.  $true when one was lifted
    # or rewritten with what is still open.
    $se = $script:Session
    if (-not $se -or $se.ReadOnly -or $se.Locks.Count -eq 0) { return $false }   # a window that cannot write lifts nothing: the others do
    $lifted = $false
    $typed = $null
    foreach ($key in @($se.Locks.Keys)) {
        $lock = $se.Locks[$key]
        if ([string]$lock.Phase -eq 'action' -and (Test-LockHolderHere -Lock $lock)) { continue }
        if ($null -eq $typed) { $typed = @(Get-UniqueNames @(foreach ($g in @($script:Groups)) { @($g.Servers) })) }
        $names = @($typed | Where-Object { (Get-ServerLockKey $_) -eq $key }); if ($names.Count -eq 0) { $names = @([string]$lock.Server) }
        $updated = ConvertFrom-SessionTime $lock.Updated
        $fresh = $false; $open = ''
        foreach ($n in $names) {
            $s = Get-CollectorResult -Name 'Status' -Server $n
            if ($s -and $s.Reachable -and ($s.Checked -is [datetime]) -and $s.Checked.ToUniversalTime() -gt $updated -and -not (Get-ResultFailure $s)) { $fresh = $true }
            $o = Get-ServerUpdateOpenText -Server $n; if ($o) { $open = $o }
        }
        if (-not $fresh) { continue }
        $path = Join-Path (Get-LockFolder) ($key + '.json')
        try {
            if ($open) {
                # still open, and what is open changed (the install finished, the reboot is what is left): the lock says so
                if ([string]$lock.Phase -eq 'open' -and [string]$lock.State -ne $open) { $lock.State = $open; $lock.Updated = (ConvertTo-SessionTime ([datetime]::UtcNow)); Write-SessionJson -Object $lock -Path $path; $lifted = $true }
                continue
            }
            [System.IO.File]::Delete($path)
            $lifted = $true
            Write-PatchLog ("Update lock on {0} lifted (held by {1}): nothing is open on the server any more" -f [string]$lock.Server, [string]$lock.User) 'INFO'
        } catch { }
    }
    return $lifted
}

# ---------------------------------------------------------------------
#  The mark in every console's banner, and the page behind it
# ---------------------------------------------------------------------
function New-SessionMark {
    # The mark of a console's banner: a light and one line - each user, the number of windows, what they are doing.
    # Hidden until this window is listed (Start-ToolkitSession).  -RightGap: the room the NOT ELEVATED mark takes.
    # -Title: the console's title in the same banner, which the New window button never stands on.
    param($Banner, [int]$RightGap = 12, $Title = $null)
    $text = New-Object System.Windows.Forms.Label
    $text.AutoSize = $false; $text.Size = New-Object System.Drawing.Size(120, 20); $text.TextAlign = 'MiddleCenter'; $text.AutoEllipsis = $true
    $text.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $text.BackColor = 'Gainsboro'; $text.ForeColor = 'Black'; $text.Cursor = [System.Windows.Forms.Cursors]::Hand
    $text.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right
    $text.Location = New-Object System.Drawing.Point(($Banner.Width - $RightGap - 120), 4)
    $text.Visible = $false; $text.Tag = $RightGap
    $light = New-Object System.Windows.Forms.Label
    $light.AutoSize = $false; $light.Size = New-Object System.Drawing.Size(18, 20); $light.TextAlign = 'MiddleCenter'
    $light.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $light.Text = [string][char]0x25CF; $light.BackColor = 'Gainsboro'; $light.ForeColor = 'SteelBlue'; $light.Cursor = [System.Windows.Forms.Cursors]::Hand
    $light.Anchor = $text.Anchor; $light.Location = New-Object System.Drawing.Point(($text.Left - 18), 4); $light.Visible = $false
    $text.Add_Click({ Show-SessionsPage }); $light.Add_Click({ Show-SessionsPage })
    if ($script:Gui['Tips']) { $script:Gui['Tips'].SetToolTip($text, 'Who has this toolkit open: click for sessions, locks and messages'); $script:Gui['Tips'].SetToolTip($light, 'Blinks at every look at the shared session folder') }
    $Banner.Controls.Add($text); $Banner.Controls.Add($light); $text.BringToFront(); $light.BringToFront()
    # to the left of it, the button that opens another window of the toolkit for the same person (Start-ToolkitWindow):
    # the way to go on working while an action runs here, so it is never greyed out.  Not on a copy for a server.
    $open = $null
    if (Test-NewWindowOffered) {
        $open = New-Object System.Windows.Forms.Button
        $open.Text = 'New window'; $open.Size = New-Object System.Drawing.Size(92, 20); $open.Font = New-Object System.Drawing.Font('Segoe UI', 8.25); $open.TabStop = $false
        $open.Anchor = $text.Anchor; $open.Location = New-Object System.Drawing.Point(($Banner.Width - $RightGap - 92), 4)
        Set-ButtonFace -Button $open
        $open.Add_Click({ $null = Start-ToolkitWindow })
        if ($script:Gui['Tips']) { $script:Gui['Tips'].SetToolTip($open, 'Opens another toolkit window to work in while this one is busy') }
        $Banner.Controls.Add($open); $open.BringToFront()
    }
    $mark = [pscustomobject]@{ Text = $text; Light = $light; Open = $open; Banner = $Banner; Title = $Title }
    # a plain array: @() around a generic list of objects fails in Windows PowerShell 5.1 ("Argument types do not match")
    $script:Gui['SessionMarks'] = @($script:Gui['SessionMarks'] | Where-Object { $_ }) + @($mark)
    if ($open) {
        Set-NewWindowButtonPlace -Mark $mark
        # the banner gets its width when the window is laid out, and a new one whenever the window is resized
        $Banner.Add_Resize({ foreach ($m in @($script:Gui['SessionMarks'])) { if ($m -and [object]::ReferenceEquals($m.Banner, $this)) { Set-NewWindowButtonPlace -Mark $m } } })
    }
    return $mark
}

function Set-NewWindowButtonPlace {
    # The New window button of one banner: left of the session mark, or - while there is no mark - where the mark would
    # be.  It never stands on the console's title: in a banner too narrow for both it is not shown (the offer made when
    # something has to wait for a running action is there all the same).
    param($Mark)
    $b = $Mark.Open
    if (-not $b) { return }
    $left = $Mark.Banner.ClientSize.Width - [int]$Mark.Text.Tag - $b.Width
    if ($script:Session) { $left = $Mark.Light.Left - $b.Width - 8 }
    $floor = 0; if ($Mark.Title) { $floor = $Mark.Title.Right + 8 }
    if ($b.Left -ne $left) { $b.Left = $left }
    $b.Visible = ($left -ge $floor)
}

function Get-SessionMarkText {
    # "you 2 | alice 1 busy | bob 1 idle": per user the number of windows and the most telling of their states
    $se = $script:Session
    if (-not $se) { return '' }
    $parts = @()
    $rank = { param($st) if ($st -like 'busy*') { 0 } elseif ($st -eq 'not responding') { 1 } elseif ($st -eq 'active') { 2 } else { 3 } }
    foreach ($g in @($se.Others | Group-Object User | Sort-Object @{ Expression = { -not $_.Group[0].Mine } }, Name)) {
        $best = @($g.Group | Sort-Object @{ Expression = { & $rank $_.Status } })[0]
        $state = ($best.Status -split ':')[0] -replace ' \d+ min$', ''
        if ($g.Group[0].Mine) { $parts += ('you {0}' -f $g.Count) } else { $parts += ('{0} {1} {2}' -f (Get-ShortUserName $g.Name), $g.Count, $state) }
    }
    if ($se.ReadOnly) { $parts = @('NOT LISTED') + $parts }   # this window could not write its own entry: the others do not see it
    $text = ($parts -join ' | ')
    $mine = @($se.Locks.Values | Where-Object { [string]$_.User -ieq $se.User }).Count
    $theirs = $se.Locks.Count - $mine
    if ($se.Locks.Count -gt 0) { $text += (' | locks: {0} yours, {1} others' -f $mine, $theirs) }
    return $text
}

function Update-SessionMarks {
    # Every console's mark from what the last look found: the line, its width, and the light - blue and pale blue in
    # turn while the shared folder is read, khaki when it could not be.  While a message waits unread the line names
    # who wrote, and the mark is gold and grey in turn (Update-MessageFlash) until the page behind it has been opened.
    $marks = $script:Gui['SessionMarks']
    if (-not $marks) { return }
    $se = $script:Session
    $line = Get-SessionMarkText
    $unread = ($se -and $se.Unread -gt 0)
    if ($unread) { $line = Get-MessageMarkText }
    foreach ($m in @($marks)) {
        try {
            # the New window button stands to the left of the mark, and where the mark would be while there is none
            if (-not $se) { $m.Text.Visible = $false; $m.Light.Visible = $false; Set-NewWindowButtonPlace -Mark $m; continue }
            if ($m.Text.Text -ne $line) {
                $m.Text.Text = $line
                $wide = [Math]::Min(560, [System.Windows.Forms.TextRenderer]::MeasureText($line, $m.Text.Font).Width + 26)   # the label keeps a margin of its own inside
                $m.Text.Width = $wide
                $m.Text.Left = $m.Banner.ClientSize.Width - [int]$m.Text.Tag - $wide
                $m.Light.Left = $m.Text.Left - $m.Light.Width
            }
            Set-NewWindowButtonPlace -Mark $m
            $m.Text.BackColor = $(if ($unread -and $se.Blink) { 'Gold' } elseif ($se.ReadOnly) { 'Khaki' } else { 'Gainsboro' })   # khaki, as NOT ELEVATED beside it: something to put right
            if ($se.Fault) { $m.Light.ForeColor = 'Black'; $m.Light.BackColor = 'Khaki' }
            else { $m.Light.BackColor = 'Gainsboro'; $m.Light.ForeColor = $(if ($se.Pulse) { 'RoyalBlue' } else { 'LightSteelBlue' }) }
            $m.Text.Visible = $true; $m.Light.Visible = $true
        } catch { }
    }
}

function Update-LockCells {
    # The In use cell of every row of the two update grids, rewritten in place - no repaint, so it also happens in the
    # middle of an action: the window that took a lock shows it at once, as the other windows do, not when its action
    # has ended.
    if (-not $script:Session) { return }
    foreach ($name in 'ServerList', 'SoftwareServerGrid') {
        $grid = $script:Gui[$name]
        if (-not $grid -or $grid.IsDisposed) { continue }
        $at = -1
        for ($i = 0; $i -lt $grid.Columns.Count; $i++) { if ($grid.Columns[$i].Text -eq 'In use') { $at = $i; break } }
        if ($at -lt 0) { continue }
        foreach ($item in $grid.Items) {
            if ($item.SubItems.Count -le $at) { continue }
            $cell = Get-ServerLockText -Server $item.Text
            if ($item.SubItems[$at].Text -ne $cell) { $item.SubItems[$at].Text = $cell }
        }
    }
}

function Get-SessionsHtml {
    # The page behind the mark: every open window, and every update lock
    $se = $script:Session
    $null = Update-SessionView
    $now = [datetime]::UtcNow
    $rows = @($se.Others | Sort-Object @{ Expression = { -not $_.This } }, User, Started | ForEach-Object {
        [pscustomobject]@{ User = $_.User; Window = $(if ($_.This) { 'this window' } elseif ($_.Mine) { 'yours, another window' } else { 'another user' }); Started = $_.Started.ToLocalTime().ToString('yyyy-MM-dd HH:mm'); Status = $_.Status; Console = (Get-ConsoleName $_.Console); 'Heartbeat (s ago)' = [int]($now - $_.Beat).TotalSeconds } })
    $lockRows = @($se.Locks.Values | Sort-Object { [string]$_.Server } | ForEach-Object {
        $since = ConvertFrom-SessionTime $_.Since
        $state = [string]$_.State; if ([string]$_.Phase -eq 'action') { $state = $(if (Test-LockHolderHere -Lock $_) { 'running now: ' + [string]$_.Action } else { 'window closed during ' + [string]$_.Action }) }
        [pscustomobject]@{ Server = [string]$_.Server; 'Held by' = $(if ([string]$_.SessionId -eq $se.Id) { [string]$_.User + ' (this window)' } else { [string]$_.User }); Since = $since.ToLocalTime().ToString('yyyy-MM-dd HH:mm'); 'Taken for' = [string]$_.Action; Open = $state; 'Taken over from' = [string]$_.TakenFrom } })
    $facts = @(@('This window', ('{0}, since {1}' -f $se.User, $se.Started.ToLocalTime().ToString('yyyy-MM-dd HH:mm'))), @('Sessions folder', (Get-SessionFolder)), @('Locks folder', (Get-LockFolder)))
    if (Test-MessagesOn) { $facts += , @('Messages folder', ('{0} - a line waits there until its window has read it; none is kept' -f (Get-MessageFolder))) }
    if ($se.ReadOnly) { $facts += , @('Not listed', ('this window could not write into the sessions folder ({0}): the others do not see it or what it updates, and it neither sends nor gets messages. It shows them, and leaves the servers they hold alone. Give this account the right to change files in the toolkit folder, or start the window elevated.' -f $se.ReadOnlyWhy)) }
    return (New-DetailsHtml -Title 'Sessions and update locks' -Subtitle 'who has this toolkit open, and which servers are being updated' -Console 'About' -Facts $facts -Sections @(
        @{ Heading = 'Open windows'; Rows = $rows; Columns = @('User', 'Window', 'Started', 'Status', 'Console', 'Heartbeat (s ago)') },
        @{ Heading = 'Update locks'; Rows = $lockRows; Columns = @('Server', 'Held by', 'Since', 'Taken for', 'Open', 'Taken over from'); Note = 'A lock is lifted when the server has nothing open any more (no install running, no reboot pending). Another person may take it over at the next update action, after a confirmation.' }))
}

function Show-SessionsPage {
    # The click on a console's session mark: the page of open windows and update locks, and under it the messages.
    # The window is not modal.  It stays open beside the consoles, and it opens while an action runs: a modal window
    # would hold that action up until it was closed (Test-GuiDialogAllowed), and the hour of an update is when a
    # colleague writes.  One at a time - a second click brings the open one to the front.
    # -NoShow builds the window without showing it.  Its parts are in $script:Gui['SessionsPage'] either way.
    param([switch]$NoShow)
    if (-not $script:Session) { return }
    $open = $script:Gui['SessionsPage']
    if ($open -and $open.Form -and -not $open.Form.IsDisposed) {
        if (-not $NoShow) { if ($open.Form.WindowState -eq 'Minimized') { $open.Form.WindowState = 'Normal' }; $open.Form.Activate() }
        return
    }
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Sessions and update locks'; $dlg.ShowInTaskbar = $false; $dlg.StartPosition = 'Manual'
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $dlg.MinimumSize = New-Object System.Drawing.Size(720, 520)
    # 1100 x 760 over the middle of the toolkit's window, or what the screen has
    $w = 1100; $h = 760; $owner = $script:Gui['Form']
    try {
        if ($owner -and -not $owner.IsDisposed) {
            $wa = [System.Windows.Forms.Screen]::FromControl($owner).WorkingArea
            $w = [Math]::Min($w, $wa.Width - 40); $h = [Math]::Min($h, $wa.Height - 40)
            $dlg.Location = New-Object System.Drawing.Point(([Math]::Max($wa.Left, $owner.Left + [int](($owner.Width - $w) / 2))), ([Math]::Max($wa.Top, $owner.Top + [int](($owner.Height - $h) / 2))))
        }
    } catch { }
    $dlg.Size = New-Object System.Drawing.Size($w, $h)
    $html = Get-SessionsHtml
    $view = New-Object System.Windows.Forms.WebBrowser
    $view.Dock = 'Fill'; $view.ScriptErrorsSuppressed = $true; $view.AllowWebBrowserDrop = $false; $view.IsWebBrowserContextMenuEnabled = $true
    # the page is set as DocumentText (about:blank), and set again when the list of windows or locks changes; any other
    # address is refused: the tool never goes online
    $view.Add_Navigating({ if ($_.Url -and $_.Url.Scheme -ne 'about') { $_.Cancel = $true } })
    $view.DocumentText = $html
    $page = @{ Form = $dlg; View = $view; Html = $html; Hint = $null; Log = $null; Say = $null; Send = $null; To = $null; LastNo = 0; Fault = '' }
    if (Test-MessagesOn) {
        # the messages, under the page: who a line goes to, this window's memory of the conversation, the line to send.
        # Controls of the window, not part of the page above: Save as HTML... writes the two tables and never a message.
        $talk = New-Object System.Windows.Forms.Panel
        $talk.Dock = 'Bottom'; $talk.Height = 236; $talk.Width = $dlg.ClientSize.Width   # the width first: an anchored control keeps the distance to the edge it had when it was placed
        $wide = $talk.Width
        $head = New-Object System.Windows.Forms.Label
        $head.Text = 'Messages'; $head.AutoSize = $true; $head.Location = New-Object System.Drawing.Point(10, 9)
        $head.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
        $toLine = New-Object System.Windows.Forms.Label
        $toLine.AutoSize = $false; $toLine.AutoEllipsis = $true; $toLine.ForeColor = 'DimGray'; $toLine.TextAlign = 'MiddleLeft'
        $toLine.Location = New-Object System.Drawing.Point(96, 9); $toLine.Size = New-Object System.Drawing.Size(($wide - 106), 20); $toLine.Anchor = 'Top, Left, Right'
        $log = New-Object System.Windows.Forms.RichTextBox
        $log.ReadOnly = $true; $log.BackColor = 'White'; $log.DetectUrls = $false; $log.ScrollBars = 'Vertical'; $log.BorderStyle = 'FixedSingle'
        $log.Location = New-Object System.Drawing.Point(10, 34); $log.Size = New-Object System.Drawing.Size(($wide - 20), 156); $log.Anchor = 'Top, Bottom, Left, Right'
        $say = New-Object System.Windows.Forms.TextBox
        $say.MaxLength = 500; $say.Location = New-Object System.Drawing.Point(10, 201); $say.Size = New-Object System.Drawing.Size(($wide - 130), 23); $say.Anchor = 'Bottom, Left, Right'
        $send = New-Object System.Windows.Forms.Button
        $send.Text = 'Send'; $send.Size = New-Object System.Drawing.Size(100, 27); $send.Location = New-Object System.Drawing.Point(($wide - 110), 199); $send.Anchor = 'Bottom, Right'
        Set-ButtonFace -Button $send
        if ($script:Gui['Tips']) { $script:Gui['Tips'].SetToolTip($send, 'Send to every other open window (Enter)') }
        $send.Add_Click({ Send-SessionsPageLine })
        $say.Add_KeyDown({ if ($_.KeyCode -eq [System.Windows.Forms.Keys]::Return) { $_.SuppressKeyPress = $true; Send-SessionsPageLine } })
        $talk.Controls.AddRange([System.Windows.Forms.Control[]]@($head, $toLine, $log, $say, $send))
        $dlg.Controls.Add($talk)
        $page.Log = $log; $page.Say = $say; $page.Send = $send; $page.To = $toLine
        $page.Plain = New-Object System.Drawing.Font('Segoe UI', 9.5); $page.Bold = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
        $log.Font = $page.Plain
    }
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'Save as HTML...'; Width = 130 }, @{ Text = 'Close'; Width = 90 }) -Height 40 -Hint 'Ctrl+A then Ctrl+C copies the page; Save as HTML... asks where to save it (the reports folder is offered first).'
    $page.Hint = $bar.Panel.Controls[0]
    $bar.Buttons[0].Add_Click({ Save-SessionsPage })
    $bar.Buttons[1].Add_Click({ $this.FindForm().Close() })
    $dlg.CancelButton = $bar.Buttons[1]
    $dlg.Controls.Add($view)
    $view.BringToFront()
    $dlg.Add_Activated({ Set-SessionMessagesRead })   # the administrator is in the window: what waited unread has been looked at
    $dlg.Add_FormClosed({
        $mine = $script:Gui['SessionsPage']
        if ($mine -and [object]::ReferenceEquals($mine.Form, $this)) { $script:Gui.Remove('SessionsPage') }
    })
    $script:Gui['SessionsPage'] = $page
    Update-SessionsPageTalk
    if ($NoShow) { return }
    if ($owner -and -not $owner.IsDisposed -and $owner.Visible) { $dlg.Show($owner) } else { $dlg.Show() }
    if ($page.Say) { $page.Say.Select() }
    Update-MessageFlash   # with the page open the lines are taken in every second (Invoke-MessageTick)
}

function Save-SessionsPage {
    # Save as HTML...: the two tables as they are on the page now - never a message.  The Save dialog is a modal
    # window, so it waits while an action runs.
    $page = $script:Gui['SessionsPage']
    if (-not $page) { return }
    if ($script:Gui['Busy']) { $page.Hint.Text = 'Busy - saving is available again when the current action finishes.'; return }
    try {
        $path = Save-HtmlAs -Html $page.Html -BaseName 'Details-Sessions and update locks' -Owner $page.Form
        if ($path) { $page.Hint.Text = 'Saved: ' + $path } else { $page.Hint.Text = 'Not saved.' }
    } catch { $page.Hint.Text = 'Not saved: ' + (Get-ShortError $_); Write-PatchLog "Save failed: $(Get-ShortError $_)" 'ERROR' }
}

function Close-SessionsPage {
    $page = $script:Gui['SessionsPage']
    if (-not $page) { return }
    $script:Gui.Remove('SessionsPage')
    try { if ($page.Form -and -not $page.Form.IsDisposed) { $page.Form.Close(); $page.Form.Dispose() } } catch { }
}

function Update-SessionsPageView {
    # The page, while it is open and another window came, went, changed what it does or took a lock: the two tables
    # are drawn again, and the line that says who a message goes to
    $page = $script:Gui['SessionsPage']
    if (-not $page -or -not $page.Form -or $page.Form.IsDisposed) { return }
    $page.Html = Get-SessionsHtml
    $page.View.DocumentText = $page.Html
    Update-SessionsPageTalk
}

function Update-SessionsPageTalk {
    # The messages on the page, while it is open: who a line goes to now, and the lines the box does not show yet
    $page = $script:Gui['SessionsPage']
    $se = $script:Session
    if (-not $page -or -not $page.Log -or -not $se) { return }
    if ($page.Fault) { $page.To.Text = $page.Fault; $page.To.ForeColor = 'Firebrick' } else { $page.To.Text = Get-MessageToText; $page.To.ForeColor = 'DimGray' }
    $can = (@(Get-MessageRecipients).Count -gt 0)
    if ($page.Send.Enabled -ne $can) { $page.Send.Enabled = $can }
    $box = $page.Log
    $added = $false
    foreach ($m in $se.Talk.ToArray()) {
        if ($m.No -le $page.LastNo) { continue }
        $page.LastNo = $m.No
        $who = Get-ShortUserName $m.User
        if ($m.Here) { $who = 'you' } elseif ($m.Mine) { $who = 'you (other window)' }
        $box.SelectionStart = $box.TextLength; $box.SelectionLength = 0
        $box.SelectionFont = $page.Plain; $box.SelectionColor = [System.Drawing.Color]::DimGray
        $box.AppendText($m.When.ToString('HH:mm') + '   ')
        $box.SelectionStart = $box.TextLength
        $box.SelectionFont = $page.Bold; $box.SelectionColor = $(if ($m.Mine) { [System.Drawing.Color]::DimGray } else { [System.Drawing.Color]::Black })
        $box.AppendText($who + '   ')
        $box.SelectionStart = $box.TextLength
        $box.SelectionFont = $page.Plain; $box.SelectionColor = [System.Drawing.Color]::Black
        $box.AppendText([string]$m.Text + "`r`n")
        $added = $true
    }
    if ($added) { $box.SelectionStart = $box.TextLength; $box.ScrollToCaret() }
}

function Send-SessionsPageLine {
    # Send, or Enter in the box
    $page = $script:Gui['SessionsPage']
    if (-not $page -or -not $page.Say) { return }
    $line = ConvertTo-MessageText $page.Say.Text
    if (-not $line) { return }
    $sent = 0; $why = Get-MessageToText   # "nobody else has this toolkit open", or switched off meanwhile
    try { $sent = Send-SessionMessage -Text $line } catch { $why = Get-ShortError $_ }
    if ($sent -gt 0) { $page.Fault = ''; $page.Say.Clear() } else { $page.Fault = ('NOT SENT - ' + $why) }
    Update-SessionsPageTalk
}

# ---------------------------------------------------------------------
#  Another window for the same person
#  Whoever has an action running here can go on working in a second window of the toolkit: it is a session of its
#  own, and the update locks keep the two apart like any two windows.  The "New window" button of every banner starts
#  one, and so does the offer made when something has to wait for the running action.
# ---------------------------------------------------------------------
function Test-NewWindowOffered {
    # Not on a copy for a server: that window works on its own computer only, without sessions and update locks
    return (-not $script:SpokeMode)
}

function Start-ToolkitWindow {
    # Another window of this toolkit: a new PowerShell with the same launcher file, started in the toolkit folder with
    # the rights this window has - the toolkit never elevates itself, so a window that is not elevated opens another
    # that is not.  The new PowerShell inherits this one's environment, the execution policy it was started with among
    # it, so it starts the way this one did.  Returns the new process, or $null (said in the log) when none was started.
    if (-not (Test-NewWindowOffered)) { return $null }
    $now = [datetime]::UtcNow
    $last = $script:Gui['NewWindow']
    if ($last -and ($now - $last.At).TotalSeconds -lt 8) { Write-PatchLog 'Another toolkit window is already starting - it takes some seconds to appear' 'INFO'; return $null }
    $launcher = Join-Path $script:RootFolder 'Start-WinRMToolkit.ps1'
    $exe = Join-Path $PSHOME 'powershell.exe'
    if (-not (Test-Path -LiteralPath $exe)) { $exe = 'powershell.exe' }
    $switches = '-NoLogo'
    if (@([Environment]::GetCommandLineArgs() | Where-Object { $_ -match '^[-/](nop|noprofile)$' }).Count -gt 0) { $switches += ' -NoProfile' }   # as this window was started
    try {
        $proc = Start-Process -FilePath $exe -ArgumentList ('{0} -File "{1}"' -f $switches, $launcher) -WorkingDirectory $script:RootFolder -PassThru -ErrorAction Stop
    } catch {
        Write-PatchLog ("Another toolkit window could not be started: {0}" -f (Get-ShortError $_)) 'ERROR'
        return $null
    }
    $script:Gui['NewWindow'] = @{ Process = $proc; At = $now; Checked = $false }
    Write-PatchLog ("Another toolkit window is starting (process {0}) - it takes some seconds, and the session mark counts it once it is listed" -f $proc.Id) 'INFO'
    # a start that ends at once - the scripts refused, a missing file - leaves nothing on screen: looked at once, ten seconds on
    $form = $script:Gui['Form']
    if ($form -and -not $form.IsDisposed -and $form.Visible) {
        $watch = New-Object System.Windows.Forms.Timer
        $watch.Interval = 10000
        $watch.Add_Tick({ $this.Stop(); $this.Dispose(); $null = Confirm-ToolkitWindowStarted })
        $watch.Start()
    }
    return $proc
}

function Confirm-ToolkitWindowStarted {
    # Ten seconds after Start-ToolkitWindow: a new window that has already ended never got as far as its window - said
    # once, with its exit code, since the PowerShell that could have shown the reason is gone with it.
    $last = $script:Gui['NewWindow']
    if (-not $last -or $last.Checked) { return $true }
    $last.Checked = $true
    $ended = $false; $code = ''
    try { $ended = [bool]$last.Process.HasExited; if ($ended) { $code = [string]$last.Process.ExitCode } } catch { }
    if (-not $ended) { return $true }
    Write-PatchLog ("The new toolkit window ended within seconds (exit code {0}) - start Start-WinRMToolkit.ps1 from a PowerShell window to see why" -f $code) 'WARN'
    return $false
}

function Show-BusyOffer {
    # Something has to wait for the action that runs.  It is said in the log, and in a small window that
    # offers another window of the toolkit to go on working in.  The small window is NOT modal - a modal one would
    # hold the running action up until it was closed (Test-GuiDialogAllowed) - there is one at a time, and it goes by
    # itself when the action ends (Invoke-GuiAction).  Nothing is shown before the toolkit's window is on screen.
    param([string]$Text)
    Write-PatchLog $Text 'WARN'
    $form = $script:Gui['Form']
    if (-not (Test-NewWindowOffered) -or -not $form -or $form.IsDisposed -or -not $form.Visible) { return }
    try {
        New-BusyOfferWindow -Text $Text
        $offer = $script:Gui['BusyOffer']
        if ($offer.Form.Visible) { $offer.Form.Activate() } else { $offer.Form.Show($form) }
    } catch { Write-PatchLog ("The offer of another window could not be shown: {0}" -f (Get-ShortError $_)) 'WARN' }
}

function Get-BusyOfferText {
    # The line of the log as the small window says it, with the name of the action that runs:
    # "Busy - details are available again when the current action finishes" -> "Details are available again when 'PATCH IT!' finishes."
    param([string]$Text)
    $line = ([string]$Text -replace '^Busy - ', '').Trim()
    $running = [string]$script:Gui['BusyName']
    if ($running) { $line = $line.Replace('the current action', ("'" + $running + "'")) }
    if ($line.Length -gt 0) { $line = $line.Substring(0, 1).ToUpper() + $line.Substring(1) }
    if ($line -notmatch '[.!?]$') { $line += '.' }
    return $line
}

function New-BusyOfferWindow {
    # The small window of Show-BusyOffer, built or - when it is there already - told the newest thing that has to wait.
    # Its parts are in $script:Gui['BusyOffer'] (Form, Line, Open, Close); showing it is the caller's.
    param([string]$Text)
    $offer = $script:Gui['BusyOffer']
    if ($offer -and $offer.Form -and -not $offer.Form.IsDisposed) { $offer.Line.Text = Get-BusyOfferText $Text; return }
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Busy'; $dlg.ShowInTaskbar = $false; $dlg.StartPosition = 'Manual'
    $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $dlg.ClientSize = New-Object System.Drawing.Size(560, 136)
    $owner = $script:Gui['Form']
    try { if ($owner -and -not $owner.IsDisposed) { $dlg.Location = New-Object System.Drawing.Point(($owner.Left + [int](($owner.Width - $dlg.Width) / 2)), ($owner.Top + [int](($owner.Height - $dlg.Height) / 2))) } } catch { }
    $line = New-Object System.Windows.Forms.Label
    $line.AutoSize = $false; $line.Location = New-Object System.Drawing.Point(16, 16); $line.Size = New-Object System.Drawing.Size(528, 40)
    $line.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
    $line.Text = Get-BusyOfferText $Text
    $more = New-Object System.Windows.Forms.Label
    $more.AutoSize = $false; $more.Location = New-Object System.Drawing.Point(16, 60); $more.Size = New-Object System.Drawing.Size(528, 22)
    $more.Text = 'Go on working in another window of the toolkit meanwhile?'
    $dlg.Controls.AddRange([System.Windows.Forms.Control[]]@($line, $more))
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'Open another window'; Width = 170; Tip = 'Starts a second window of the toolkit; this one goes on' }, @{ Text = 'Close'; Width = 90 })
    $bar.Buttons[0].Add_Click({ $null = Start-ToolkitWindow; Close-BusyOffer })
    $bar.Buttons[1].Add_Click({ Close-BusyOffer })
    $dlg.CancelButton = $bar.Buttons[1]
    $dlg.ActiveControl = $bar.Buttons[1]   # a key pressed as the window appears closes it; it never starts a window by accident
    $dlg.Add_FormClosed({
        $mine = $script:Gui['BusyOffer']
        if ($mine -and [object]::ReferenceEquals($mine.Form, $this)) { $script:Gui.Remove('BusyOffer') }
    })
    $script:Gui['BusyOffer'] = @{ Form = $dlg; Line = $line; Open = $bar.Buttons[0]; Close = $bar.Buttons[1] }
}

function Close-BusyOffer {
    # The offer goes: a button of it was pressed, or the action it waited for has ended
    $offer = $script:Gui['BusyOffer']
    if (-not $offer) { return }
    $script:Gui.Remove('BusyOffer')
    try { if ($offer.Form -and -not $offer.Form.IsDisposed) { $offer.Form.Close(); $offer.Form.Dispose() } } catch { }
}

# ---------------------------------------------------------------------
#  Messages between the administrators who have the toolkit open
#  A line typed on the page behind the mark goes to every other window that is open now.  It travels as one small
#  file per window in state\messages\, which that window reads at its next look and deletes in the same step.  What a
#  window shows is its own memory of the conversation ($script:Session.Talk): nothing of it is written to the log,
#  the change record, the saved results or a report; a window opened later does not get what was said before; and
#  when the window closes it is gone.  A file is on disk for the seconds between the two looks, where whoever may
#  read the toolkit folder could read it - a note between colleagues, not the place for a password.
# ---------------------------------------------------------------------
function Get-MessageFolder {
    if ($script:Config.MessageFolder) { return [string]$script:Config.MessageFolder }
    return (Join-Path (Split-Path -Path (Get-StateFolder) -Parent) 'messages')
}

function Test-MessagesOn {
    # This window sends and gets messages: the switch is on and the window is listed (one that cannot write into the
    # shared folder can neither send a line nor delete one it has read, so it takes no part)
    $se = $script:Session
    return ([bool]$se -and -not $se.ReadOnly -and [bool]$script:Config.SessionMessages)
}

function Get-MessageRecipients {
    # Every other window that is open now and takes messages - this person's own other windows too, which show the
    # line as their own
    $se = $script:Session
    if (-not (Test-MessagesOn)) { return @() }
    return @($se.Others | Where-Object { -not $_.This -and $_.TakesMessages })
}

function Get-MessageToText {
    # Who a line goes to, for the page: "to alice (2 windows), bob, your other window"
    if (-not (Test-MessagesOn)) { return 'messages are switched off for this window (Settings tab)' }   # unticked while the page is open
    $to = @(Get-MessageRecipients)
    if ($to.Count -eq 0) { return 'nobody else has this toolkit open' }
    $parts = @()
    foreach ($g in @($to | Where-Object { -not $_.Mine } | Group-Object User | Sort-Object Name)) {
        if ($g.Count -gt 1) { $parts += ('{0} ({1} windows)' -f (Get-ShortUserName $g.Name), $g.Count) } else { $parts += (Get-ShortUserName $g.Name) }
    }
    $own = @($to | Where-Object { $_.Mine }).Count
    if ($own -eq 1) { $parts += 'your other window' } elseif ($own -gt 1) { $parts += ('your {0} other windows' -f $own) }
    return ('to ' + ($parts -join ', '))
}

function ConvertTo-MessageText {
    # One line of plain text, whoever wrote it: line breaks, tabs, control and direction characters become a space,
    # and a line ends at 500 characters.  Applied to what is typed, and again to what arrives.
    param([string]$Text)
    # (the separator and direction characters are written by their numbers: this file stays plain ASCII)
    $odd = '[\x00-\x1F\x7F-\x9F' + [char]0x2028 + [char]0x2029 + [char]0x202A + '-' + [char]0x202E + [char]0x2066 + '-' + [char]0x2069 + ']+'
    $line = ([string]$Text -replace $odd, ' ').Trim()
    if ($line.Length -gt 500) { $line = $line.Substring(0, 500) }
    return $line
}

function Add-SessionTalkLine {
    # One line into this window's memory of the conversation - the only place it is kept.  The oldest go after 300.
    param([string]$User, [string]$Text, [datetime]$When, [switch]$Mine, [switch]$Here)
    $se = $script:Session
    $se.TalkNo++
    $se.Talk.Add([pscustomobject]@{ No = $se.TalkNo; When = $When; User = $User; Mine = [bool]$Mine; Here = [bool]$Here; Text = $Text })
    while ($se.Talk.Count -gt 300) { $se.Talk.RemoveAt(0) }
}

function Send-SessionMessage {
    # A line to every other open window: one file per window, written under another name and then renamed, so that a
    # window never reads half a file.  -Kind 'seen' is the note without text a window sends to this person's other
    # windows when the unread lines have been looked at: their flashing stops too.
    # Returns the number of windows it was written for (0: nobody else is here, or there was nothing to say), and
    # throws when not one of the files could be written.
    param([string]$Text = '', [ValidateSet('text', 'seen')][string]$Kind = 'text')
    $se = $script:Session
    if (-not (Test-MessagesOn)) { return 0 }
    $line = ''
    if ($Kind -eq 'text') { $line = ConvertTo-MessageText $Text; if (-not $line) { return 0 } }
    $to = @(Get-MessageRecipients)
    if ($Kind -eq 'seen') { $to = @($to | Where-Object { $_.Mine }) }
    if ($to.Count -eq 0) { return 0 }
    $folder = Get-MessageFolder
    if (-not [System.IO.Directory]::Exists($folder)) { [void][System.IO.Directory]::CreateDirectory($folder) }
    $now = [datetime]::UtcNow
    $doc = [ordered]@{ Kind = $Kind; From = $se.User; FromId = $se.Id; Sent = (ConvertTo-SessionTime $now); Text = $line }
    $sent = 0; $failed = $null
    foreach ($w in $to) {
        $se.SendNo++
        $name = '{0}~{1}-{2}-{3:d6}' -f $w.Id, $now.ToString('yyyyMMddHHmmssfff', [System.Globalization.CultureInfo]::InvariantCulture), $se.Id, [int]$se.SendNo   # read in the order of the names
        $part = Join-Path $folder ($name + '.tmp')
        try { Write-SessionJson -Object $doc -Path $part; [System.IO.File]::Move($part, (Join-Path $folder ($name + '.json'))); $sent++ }
        catch { $failed = $_; try { [System.IO.File]::Delete($part) } catch { } }
    }
    if ($sent -eq 0 -and $failed) { throw $failed }
    if ($Kind -eq 'text' -and $sent -gt 0) { Add-SessionTalkLine -User $se.User -Text $line -When (Get-Date) -Mine -Here }
    return $sent
}

function Receive-SessionMessages {
    # The lines the other windows wrote for this one: each file is read and DELETED IN THE SAME STEP, so a line is on
    # disk only until the window it is for has looked.  A file for a window that is gone, or one a write left half
    # done, is removed by whichever window sees it a minute later.  Returns the number of lines that came in.
    $se = $script:Session
    if (-not (Test-MessagesOn)) {
        # The Messages box was unticked while the window is open (Settings tab): what waited unread stops flashing, and
        # a line another window wrote before it saw the change is deleted unread - it would otherwise wait in the
        # folder for as long as this window stays open.
        if ($se -and -not $se.ReadOnly) { if ($se.Unread -gt 0) { Set-SessionMessagesRead -Quiet }; Remove-WaitingMessages }
        return 0
    }
    $folder = Get-MessageFolder
    if (-not [System.IO.Directory]::Exists($folder)) { return 0 }
    $open = @{}; foreach ($o in @($se.Others)) { $open[[string]$o.Id] = $true }
    $mine = @()
    $now = [datetime]::UtcNow
    foreach ($file in @([System.IO.Directory]::GetFiles($folder))) {
        $name = [System.IO.Path]::GetFileName($file)
        if ($name -notmatch '^([^~]+)~.+\.(json|tmp)$') { continue }   # not a file of the toolkit's: left alone
        $toId = $Matches[1]; $whole = ($Matches[2] -eq 'json')
        if ($whole -and $toId -eq $se.Id) { $mine += $file; continue }
        if ($whole -and $open[$toId]) { continue }                      # waiting for its window
        try { if (($now - [System.IO.File]::GetLastWriteTimeUtc($file)).TotalSeconds -gt 60) { [System.IO.File]::Delete($file) } } catch { }
    }
    $got = 0; $told = $false
    foreach ($file in @($mine | Sort-Object { ([System.IO.Path]::GetFileName($_) -split '~', 2)[1] })) {   # in the order they were sent
        $key = [System.IO.Path]::GetFileName($file).ToLower()
        $seen = [bool]$se.MessageSeen[$key]
        $doc = $null
        if (-not $seen) {
            $doc = Read-SessionJson -Path $file
            if (-not $doc) {
                # not readable this instant: the next look reads it; a file that stays unreadable for a minute goes
                try { if (($now - [System.IO.File]::GetLastWriteTimeUtc($file)).TotalSeconds -le 60) { continue } } catch { continue }
            }
        }
        try { [System.IO.File]::Delete($file); if ($seen) { $se.MessageSeen.Remove($key) } }
        catch { if ($doc) { $se.MessageSeen[$key] = $true } }   # shown now and never twice: the delete is tried again at every look
        if (-not $doc) { continue }
        $fromId = [string]$doc.FromId
        $who = [string]$doc.From
        $known = @($se.Others | Where-Object { $_.Id -eq $fromId })
        if ($known.Count -gt 0) { $who = [string]$known[0].User }   # the name its window is listed under, not the one the file gives itself
        if (-not $who) { continue }
        $own = ($known.Count -gt 0 -and [bool]$known[0].Mine)
        if ([string]$doc.Kind -eq 'seen') { if ($own -and $se.Unread -gt 0) { $se.Unread = 0; $se.UnreadFrom = @(); $told = $true }; continue }
        $line = ConvertTo-MessageText ([string]$doc.Text)
        if (-not $line) { continue }
        $sent = ConvertFrom-SessionTime $doc.Sent
        if ($sent -eq [datetime]::MinValue) { $sent = $now }
        Add-SessionTalkLine -User $who -Text $line -When $sent.ToLocalTime() -Mine:$own
        $got++
        if ($own) { if ($se.Unread -gt 0) { $se.Unread = 0; $se.UnreadFrom = @() } }   # this person answered from another window: what came before was looked at there
        else {
            $se.Unread++
            $short = Get-ShortUserName $who
            if (@($se.UnreadFrom) -notcontains $short) { $se.UnreadFrom = @($se.UnreadFrom) + $short }
        }
    }
    if ($got -gt 0 -or $told) {
        Update-SessionsPageTalk
        if ($se.Unread -gt 0 -and (Test-SessionsPageInFront)) { Set-SessionMessagesRead } else { Update-MessageFlash }
    }
    return $got
}

function Test-SessionsPageInFront {
    # The page is open and it is the window the administrator is in: a line that arrives is read as it arrives
    $page = $script:Gui['SessionsPage']
    if (-not $page -or -not $page.Form -or $page.Form.IsDisposed) { return $false }
    try { return [object]::ReferenceEquals([System.Windows.Forms.Form]::ActiveForm, $page.Form) } catch { return $false }
}

function Set-SessionMessagesRead {
    # The unread lines have been looked at: the flashing stops here, and in this person's other windows, which a note
    # without text tells.  -Quiet: this window was told so itself and passes nothing on.
    param([switch]$Quiet)
    $se = $script:Session
    if (-not $se -or $se.Unread -le 0) { return }
    $se.Unread = 0; $se.UnreadFrom = @()
    if (-not $Quiet) { try { $null = Send-SessionMessage -Kind 'seen' } catch { } }
    Update-MessageFlash
}

function Get-MessageMarkText {
    # The mark while lines wait unread: "MESSAGE from alice", "3 MESSAGES from alice, bob"
    $se = $script:Session
    if (-not $se -or $se.Unread -le 0) { return '' }
    $from = (@($se.UnreadFrom) -join ', ')
    if ($se.Unread -eq 1) { return ('MESSAGE from {0}' -f $from) }
    return ('{0} MESSAGES from {1}' -f $se.Unread, $from)
}

function Update-MessageFlash {
    # A window with unread lines flashes until they have been looked at: the mark of every console is gold and grey in
    # turn and names who wrote, and the window's title and its icon - what its taskbar button shows - change with it,
    # so a window behind others or minimised says so too.  All of it is the window's own drawing, in step with a
    # timer that runs only meanwhile; nothing takes the keyboard away from what the administrator is doing.
    if (-not $script:Gui) { return }
    $se = $script:Session
    $unread = ($se -and $se.Unread -gt 0)
    $form = $script:Gui['Form']
    if ($form -and -not $form.IsDisposed) {
        if ($unread) {
            if (-not $script:Gui.ContainsKey('TitleKept')) { $script:Gui['TitleKept'] = [string]$form.Text }
            $title = [string]$script:Gui['TitleKept']; $icon = Get-ToolkitIcon
            if ($se.Blink) { $title = (Get-MessageMarkText) + '  -  ' + $title; $icon = Get-ToolkitIcon -Alert }
            if ($form.Text -ne $title) { $form.Text = $title }
            if (-not [object]::ReferenceEquals($form.Icon, $icon)) { $form.Icon = $icon }
        } elseif ($script:Gui.ContainsKey('TitleKept')) {
            $form.Text = [string]$script:Gui['TitleKept']; $form.Icon = Get-ToolkitIcon
            $script:Gui.Remove('TitleKept')
        }
    }
    Update-SessionMarks
    if ($unread -or $script:Gui['SessionsPage']) { Start-MessageTimer } else { Stop-MessageTimer }
}

function Start-MessageTimer {
    # Twice a second, and only while lines wait unread or the page is open.  A window that pumps no messages has no
    # session timer either (Show-ToolkitGui), and gets none.
    if ($script:Gui['MessageTimer'] -or -not $script:Gui['SessionTimer']) { return }
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 500
    $timer.Add_Tick({ Invoke-MessageTick })
    $timer.Start()
    $script:Gui['MessageTimer'] = $timer
}

function Stop-MessageTimer {
    $timer = $script:Gui['MessageTimer']
    if (-not $timer) { return }
    try { $timer.Stop(); $timer.Dispose() } catch { }
    $script:Gui.Remove('MessageTimer')
}

function Invoke-MessageTick {
    # The flash, in turn - and with the page open a look for new lines every second: a conversation should not wait
    # for the three-second look of Invoke-SessionTick
    $se = $script:Session
    $page = $script:Gui['SessionsPage']
    if (-not $se -or ($se.Unread -le 0 -and -not $page)) { Stop-MessageTimer; return }
    try {
        $se.Blink = -not $se.Blink
        if ($page -and $se.Blink) { $null = Receive-SessionMessages }
        if ($se.Unread -gt 0) { Update-MessageFlash }
    } catch { }
}

function Clear-SessionMessages {
    # The window closes (Stop-ToolkitSession): the page goes, the flashing stops, the conversation is dropped, and the
    # lines still waiting for this window are deleted unread.  Nothing of it was ever written anywhere else.
    $se = $script:Session
    if (-not $se) { return }
    $se.Talk.Clear(); $se.Unread = 0; $se.UnreadFrom = @()
    if ($script:Gui) { Close-SessionsPage; Update-MessageFlash }
    Remove-WaitingMessages
}

function Remove-WaitingMessages {
    # The lines still waiting for this window are deleted unread: the window closes, or its Messages box is unticked
    $se = $script:Session
    if (-not $se -or $se.ReadOnly) { return }
    $folder = Get-MessageFolder
    if (-not [System.IO.Directory]::Exists($folder)) { return }
    foreach ($file in @([System.IO.Directory]::GetFiles($folder))) {
        if ([System.IO.Path]::GetFileName($file).StartsWith(($se.Id + '~'), [System.StringComparison]::OrdinalIgnoreCase)) { try { [System.IO.File]::Delete($file) } catch { } }
    }
}

# ---------------------------------------------------------------------
#  The timer: heartbeat, the other windows, the locks, and results another window wrote
# ---------------------------------------------------------------------
function Get-SessionResultsStamp {
    # The time of the results folder (state\servers\): it moves when a window writes a results file there.  0 = no folder.
    $folder = Get-StateFolder
    try { if ([System.IO.Directory]::Exists($folder)) { return [long][System.IO.Directory]::GetLastWriteTimeUtc($folder).Ticks } } catch { }
    return 0L
}

function Start-SessionResultsWatch {
    # From here on the timer takes in the results other windows write.  Not before the window has read the saved results
    # itself, behind its "Loading last data" box: until then every file in the folder is new to it, and a look that got
    # in first - the timer runs wherever the start pumps messages, hashing an installer for one - read them all in the
    # middle of the start.  Every console then drew itself in full before the window was on screen: 20 seconds and more
    # with nothing to see (field 2026-12-03).
    # -Stamp: the folder's time from BEFORE the window read the files, so that a file another window wrote during the
    # reading still counts as a change (Import-ServerStates reads only the files whose own time moved).
    param([long]$Stamp = -1)
    $se = $script:Session
    if (-not $se) { return }
    if ($Stamp -lt 0) { $Stamp = Get-SessionResultsStamp }
    $se.ResultsStamp = $Stamp; $se.ResultsSince = $null; $se.ResultsReady = $true
}

function Import-OtherSessionResults {
    # Results another window wrote into state\servers\: the folder's own time says whether anything was written, and
    # only then are the files looked at - Import-ServerStates reads those that changed, never this window's own.  The
    # files of a running check arrive a few at a time, so they are taken in when the folder has been still for one look
    # (or after 10 seconds of writing), and never while this window is in the middle of an action - nor before it has
    # read the saved results itself (Start-SessionResultsWatch).  Returns the number of servers whose results came in.
    $se = $script:Session
    if (-not $se -or -not $se.ResultsReady -or -not $script:Config.KeepResults) { return 0 }
    $stamp = Get-SessionResultsStamp
    $now = [datetime]::UtcNow
    if ($stamp -ne $se.ResultsStamp) {
        $se.ResultsStamp = $stamp
        if (-not $se.ResultsSince) { $se.ResultsSince = $now }
        if (($now - $se.ResultsSince).TotalSeconds -lt 10) { return 0 }   # still being written: wait for a still moment
    }
    if (-not $se.ResultsSince -or $script:Gui['Busy']) { return 0 }
    $se.ResultsSince = $null
    $got = Import-ServerStates -Quiet
    if ($got.Servers -gt 0) { Write-PatchLog ("Results of {0} server(s) taken in from another session: {1}" -f $got.Servers, (((@($got.Names) | Select-Object -First 12) -join ', ') + $(if (@($got.Names).Count -gt 12) { ' ...' } else { '' }))) 'INFO' }
    return [int]$got.Servers
}

function Invoke-SessionTick {
    # One look, every SessionReadSeconds: cheap when nothing changed (the lists of the sessions, locks and messages
    # folders, the time of the results folder), and a repaint of the console on screen only when another window
    # changed something this one shows.
    $se = $script:Session
    if (-not $se) { return }
    try {
        $now = [datetime]::UtcNow
        $switched = ([bool]$script:Config.SessionMessages -ne [bool]$se.TalkSaid)   # the Messages box was saved on the Settings tab: the others are told in this look
        if ($switched -or (Get-SessionActivity) -ne $se.Activity -or ($now - $se.BeatAt).TotalSeconds -ge [int]$script:Config.SessionBeatSeconds) { Write-SessionBeat }
        $changed = Update-SessionView
        if (Update-ServerLocksFromStatus) { $null = Update-SessionView; $changed = $true }
        $took = Import-OtherSessionResults
        if ($took -gt 0 -and (Update-ServerLocksFromStatus)) { $null = Update-SessionView }
        $null = Receive-SessionMessages                  # lines the other windows wrote for this one: it flashes until they are looked at
        if ($changed) { Update-LockCells }               # who holds what: the cells, in place, also in the middle of an action
        if ($changed -or $switched) { Update-SessionsPageView }   # and the page behind the mark, when it is open
        if ($took -gt 0) { $se.RefreshWanted = $true }   # results another window found: the console repaints, once
        $se.Pulse = -not $se.Pulse; $se.Fault = ''
        Update-SessionMarks
    } catch {
        if (-not $se.Fault) { Write-PatchLog ("The shared session folder could not be read or written: {0} - the mark's light is khaki until it works again" -f (Get-ShortError $_)) 'WARN' }
        $se.Fault = (Get-ShortError $_)
        try { Update-SessionMarks } catch { }
    }
    # the repaint waits for a moment when no action runs: an action repaints its console itself when it ends.  Outside
    # the look above: a console that fails to repaint is not a fault of the shared folder, and must not turn the light khaki.
    if ($se.RefreshWanted -and -not $script:Gui['Busy'] -and $script:Gui['Form'] -and $script:Gui['Form'].Visible) {
        $se.RefreshWanted = $false
        try { Invoke-ConsoleRefresh } catch { Write-PatchLog ("The console could not repaint with the results another session wrote: {0}" -f (Get-ShortError $_)) 'WARN' }
    }
}
