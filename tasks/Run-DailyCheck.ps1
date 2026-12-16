# =====================================================================
#  Run-DailyCheck.ps1  -  THE DAILY CHECK OF A SERVER
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  Runs ON A SERVER, as a scheduled task of the toolkit (Task Scheduler
#  on the Commands console deploys it), once a day.  It runs the checks
#  the consoles of the toolkit run over WinRM - the same script blocks,
#  handed to it in its configuration - on the computer it is on, over no
#  network, and writes what each of them answered into one file beside
#  itself.  The toolkit fetches that file over WinRM and shows it in
#  every console.  Windows PowerShell 5.1 only: no module, nothing
#  compiled, nothing installed.
#
#  The checks only read.  Nothing here changes the server, sends
#  anything anywhere, or restarts or shuts down anything.
#
#  Each check runs as a background job of its own, so one that fails or
#  does not end takes no other with it, and its answer is the object a
#  console gets from the same script block over WinRM.
#
#  Files, all in the folder of the configuration:
#    config.json   Tool, ToolVersion and Collectors - for each check its
#                  Name, Script (the text of the script block),
#                  Arguments (as PowerShell serialises them, or empty),
#                  TimeoutSec and Only ('' or 'DomainController')
#    results.xml   what the last run found: the answer of every check
#                  that gave one, and the error of every other.  It is
#                  written again after every check, so a run that is
#                  ended from outside leaves the answers it had
#    state.json    how the last run went
#    run.log       the script's own log
#
#  Exit code 0 = the run ended and results.xml was written; 2 = the
#  configuration was not found.
# =====================================================================
param(
    [string]$ConfigPath = ''   # the configuration; its folder takes the results, the state and the log
)

$DailyCheckVersion = '1.1'
$ErrorActionPreference = 'Stop'

function Write-DailyLog {
    # One line into run.log.  A log over 512 KB is put aside as run.log.old first.
    param([string]$Text, [string]$Level = 'INFO')
    try {
        $path = Join-Path $script:DailyFolder 'run.log'
        if ((Test-Path -LiteralPath $path) -and (Get-Item -LiteralPath $path).Length -gt 512KB) { Move-Item -LiteralPath $path -Destination ($path + '.old') -Force }
        Add-Content -LiteralPath $path -Value ('{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Text) -Encoding UTF8
    } catch { }
}

function Move-DailyFile {
    # A file that was written beside its place, moved there: a reader never meets half a file.  While the toolkit
    # reads the file in its place the move fails: it is tried again, for five seconds.
    param([string]$From, [string]$To)
    for ($turn = 1; ; $turn++) {
        try { Move-Item -LiteralPath $From -Destination $To -Force; return }
        catch { if ($turn -ge 10) { throw }; Start-Sleep -Milliseconds 500 }
    }
}

function Save-DailyState {
    # state.json, written beside its place and moved there.
    param([hashtable]$Values)
    $Values['Updated'] = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    $path = Join-Path $script:DailyFolder 'state.json'
    $part = $path + '.part'
    [System.IO.File]::WriteAllText($part, (ConvertTo-Json -InputObject $Values -Depth 3), (New-Object System.Text.UTF8Encoding($false)))
    Move-DailyFile -From $part -To $path
}

function Save-DailyResults {
    # results.xml as the run stands: the answer of every check that gave one so far and the error of every other,
    # written beside its place and moved there.  The toolkit knows a results file by the second it was written
    # (WrittenUtc), so no two files of a run carry the same second.  Returns the size of the file.
    param($Document)
    while ((Get-DailyUtcText) -eq $script:DailyWritten) { Start-Sleep -Milliseconds 100 }
    $Document.WrittenUtc = Get-DailyUtcText
    $path = Join-Path $script:DailyFolder 'results.xml'
    $Document | Export-Clixml -LiteralPath ($path + '.part') -Depth 8 -Encoding UTF8 -Force
    Move-DailyFile -From ($path + '.part') -To $path
    $script:DailyWritten = $Document.WrittenUtc
    return (Get-Item -LiteralPath $path).Length
}

function Get-DailyUtcText {
    # A moment as text, in UTC: 2026-12-16T06:00:00Z
    param([datetime]$When = [datetime]::UtcNow)
    return $When.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
}

function Invoke-DailyCollector {
    # One check as a background job: Output (the last object of its answer that has a Computer property - what a
    # console takes for the answer over WinRM - or $null), Error ('' with an answer) and Seconds.
    param($Collector)
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $limit = 600
    if ([int]$Collector.TimeoutSec -gt 0) { $limit = [int]$Collector.TimeoutSec }
    $output = $null; $failed = ''
    $job = $null
    try {
        $call = @{ ScriptBlock = [scriptblock]::Create([string]$Collector.Script) }
        if ([string]$Collector.Arguments) { $call['ArgumentList'] = @([System.Management.Automation.PSSerializer]::Deserialize([string]$Collector.Arguments)) }
        $job = Start-Job @call
        if (Wait-Job -Job $job -Timeout $limit) {
            $problems = @()
            $answer = @(Receive-Job -Job $job -ErrorAction SilentlyContinue -ErrorVariable problems)
            $objects = @($answer | Where-Object { $_ -is [psobject] -and $_.PSObject.Properties['Computer'] })
            if ($objects.Count -gt 0) { $output = $objects[-1] }
            elseif (@($problems).Count -gt 0) { $failed = [string]$problems[0] }
            elseif ($job.ChildJobs[0].JobStateInfo.Reason) { $failed = [string]$job.ChildJobs[0].JobStateInfo.Reason.Message }
            else { $failed = 'no data returned' }
        } else {
            Stop-Job -Job $job -ErrorAction SilentlyContinue
            $failed = ('no answer within {0} s - given up' -f $limit)
        }
    } catch { $failed = [string]$_.Exception.Message }
    finally { if ($job) { Remove-Job -Job $job -Force -ErrorAction SilentlyContinue } }
    return [pscustomobject]@{ Output = $output; Error = ($failed -replace '\s+', ' ').Trim(); Seconds = [math]::Round($watch.Elapsed.TotalSeconds, 1) }
}

if (-not $ConfigPath -or -not (Test-Path -LiteralPath $ConfigPath)) { try { [Console]::Error.WriteLine('Run-DailyCheck.ps1: -ConfigPath names no file.') } catch { }; exit 2 }
$script:DailyFolder = Split-Path -Parent (Resolve-Path -LiteralPath $ConfigPath).Path
$script:DailyWritten = ''
$runs = 0
try { $runs = [int](ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText((Join-Path $script:DailyFolder 'state.json')))).Runs } catch { }
$started = Get-Date
$state = @{ Version = $DailyCheckVersion; Kind = 'DailyCheck'; Phase = 'running'; Started = $started.ToString('yyyy-MM-dd HH:mm:ss'); Ended = ''; Seconds = ''; Collectors = 0; Answered = 0; Failed = 0; FailedNames = ''
    ResultsAt = ''; ResultsBytes = ''; Runs = ($runs + 1); LastError = ''; LastErrorAt = '' }

# one run at a time: a second start while a run is going ends at once
$mutex = New-Object System.Threading.Mutex($false, 'Global\WinRMToolkit-DailyCheck')
$mine = $false
try { $mine = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $mine = $true }
if (-not $mine) { Write-DailyLog 'another run of the daily check is going on this server: this start ends here' 'WARN'; exit 0 }

$code = 1
try {
    Save-DailyState -Values $state
    $config = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($ConfigPath))
    $collectors = @($config.Collectors | Where-Object { $_ -and [string]$_.Name -and [string]$_.Script })
    # what this computer is to its domain: 4 and 5 are domain controllers
    $role = -1; $domain = ''
    try { $system = Get-CimInstance -ClassName Win32_ComputerSystem; $role = [int]$system.DomainRole; if ($system.PartOfDomain) { $domain = ([string]$system.Domain).ToLower() } } catch { }
    # the checks of this run: one that is for a domain controller only runs on one
    $due = @($collectors | Where-Object { -not ([string]$_.Only -eq 'DomainController' -and $role -lt 4) })
    $state.Collectors = $due.Count
    Write-DailyLog ('run {0} started: {1} check(s), version {2} of the script, toolkit {3}' -f $state.Runs, $due.Count, $DailyCheckVersion, [string]$config.ToolVersion)
    $results = @{}; $attempts = @{}; $bad = @()
    $doc = [pscustomobject]@{ Format = 'WinRMToolkit-DailyCheck-1'; Tool = [string]$config.Tool; ToolVersion = [string]$config.ToolVersion; RunnerVersion = $DailyCheckVersion
        Computer = [string]$env:COMPUTERNAME; Domain = $domain; DomainRole = $role; StartedUtc = (Get-DailyUtcText -When $started); WrittenUtc = ''
        Results = $results; Attempts = $attempts }
    foreach ($c in $due) {
        $name = [string]$c.Name
        $at = Get-DailyUtcText
        $r = Invoke-DailyCollector -Collector $c
        if ($null -ne $r.Output) {
            $results[$name] = @{ Output = $r.Output; AtUtc = $at; Seconds = $r.Seconds }
            $state.Answered++
            Write-DailyLog ('{0}: done in {1} s' -f $name, $r.Seconds)
        } else {
            $attempts[$name] = @{ AtUtc = $at; Error = [string]$r.Error }
            $state.Failed++; $bad += $name
            Write-DailyLog ('{0}: FAILED - {1}' -f $name, $r.Error) 'ERROR'
        }
        $state.FailedNames = ($bad -join '; ')
        # what the run has so far goes to disk after every check but the last: a run that is ended from outside - at
        # the limit of the task, at a shutdown of the server - leaves the answers it had.  A write that fails here
        # is a line in the log, and the run goes on.
        if (($state.Answered + $state.Failed) -lt $due.Count) {
            try {
                $state.ResultsBytes = [string](Save-DailyResults -Document $doc)
                $state.ResultsAt = $doc.WrittenUtc
                Save-DailyState -Values $state
            } catch { Write-DailyLog ('the results so far were not written: {0}' -f ([string]$_.Exception.Message -replace '\s+', ' ').Trim()) 'WARN' }
        }
    }
    $state.ResultsBytes = [string](Save-DailyResults -Document $doc)
    $state.ResultsAt = $doc.WrittenUtc
    Write-DailyLog ('run {0} ended: {1} of {2} check(s) answered in {3} s; results.xml {4} KB' -f $state.Runs, $state.Answered, $state.Collectors, [int]((Get-Date) - $started).TotalSeconds, [int]([long]$state.ResultsBytes / 1KB)) $(if ($state.Failed -gt 0) { 'WARN' } else { 'INFO' })
    $code = 0
} catch {
    $state.LastError = ([string]$_.Exception.Message -replace '\s+', ' ').Trim()
    $state.LastErrorAt = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    Write-DailyLog ('the run did not end: {0}' -f $state.LastError) 'ERROR'
} finally {
    $state.Phase = 'done'
    $state.Ended = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    $state.Seconds = [string][int]((Get-Date) - $started).TotalSeconds
    try { Save-DailyState -Values $state } catch { }
    try { $mutex.ReleaseMutex() } catch { }
    $mutex.Dispose()
}
exit $code
