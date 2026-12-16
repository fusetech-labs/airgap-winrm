# =====================================================================
#  Start-CustomTask.ps1  -  ONE RUN OF A TASK OF YOUR OWN
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  Runs ON A SERVER, as a scheduled task of the toolkit (Task Scheduler
#  on the Commands console deploys it with "Add task...").  It starts
#  the script that was deployed beside it - a script of the toolkit's
#  tasks\custom folder - in a PowerShell of its own, from the text of
#  the file, so an execution policy that refuses unsigned script files
#  does not stand in its way.  It keeps what the script wrote, how the
#  run ended and how long it took, and stops a run that goes on longer
#  than its limit.  Windows PowerShell 5.1 only.
#
#  The script is run only while it is the one that was deployed: its
#  SHA256 is in the configuration, and a file that reads otherwise is
#  not started.
#
#  This file restarts and shuts down nothing, and the toolkit refuses to
#  deploy a script that does.
#
#  Files, all in the folder of the configuration:
#    config.json    Task, ScriptFile, ScriptSha256, LimitMinutes (0 = no
#                   limit)
#    <ScriptFile>   the script
#    last-run.txt   everything the last run wrote, on every stream
#    state.json     how the last run went
#    run.log        every run: when it started, the end of what it
#                   wrote, how it ended
#
#  Exit code: that of the script's PowerShell; 3 when the script was not
#  started; 4 when the run was stopped at its limit.
# =====================================================================
param(
    [string]$ConfigPath = ''   # the configuration; its folder holds the script and takes the state and the logs
)

$CustomTaskVersion = '1.0'
$ErrorActionPreference = 'Stop'

function Write-CustomLog {
    # Lines into run.log, the first with the time and the level.  A log over 1 MB is put aside as run.log.old first.
    param([string[]]$Text, [string]$Level = 'INFO')
    try {
        $path = Join-Path $script:CustomFolder 'run.log'
        if ((Test-Path -LiteralPath $path) -and (Get-Item -LiteralPath $path).Length -gt 1MB) { Move-Item -LiteralPath $path -Destination ($path + '.old') -Force }
        $lines = @($Text)
        $lines[0] = ('{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $lines[0])
        Add-Content -LiteralPath $path -Value $lines -Encoding UTF8
    } catch { }
}

function Save-CustomState {
    # state.json, written beside its place and moved there: a reader never meets half a file.
    param([hashtable]$Values)
    $Values['Updated'] = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    $path = Join-Path $script:CustomFolder 'state.json'
    $part = $path + '.part'
    [System.IO.File]::WriteAllText($part, (ConvertTo-Json -InputObject $Values -Depth 3), (New-Object System.Text.UTF8Encoding($false)))
    Move-Item -LiteralPath $part -Destination $path -Force
}

if (-not $ConfigPath -or -not (Test-Path -LiteralPath $ConfigPath)) { try { [Console]::Error.WriteLine('Start-CustomTask.ps1: -ConfigPath names no file.') } catch { }; exit 3 }
$script:CustomFolder = Split-Path -Parent (Resolve-Path -LiteralPath $ConfigPath).Path
$earlier = $null
try { $earlier = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText((Join-Path $script:CustomFolder 'state.json'))) } catch { }
$started = Get-Date
$state = @{ Version = $CustomTaskVersion; Kind = 'Custom'; Task = ''; Phase = 'running'; Started = $started.ToString('yyyy-MM-dd HH:mm:ss'); Ended = ''; Seconds = ''; ExitCode = ''; TimedOut = ''
    OutputLines = ''; Runs = 1; LastOkAt = ''; LastError = ''; LastErrorAt = '' }
if ($earlier) { $state.Runs = [int]$earlier.Runs + 1; $state.LastOkAt = [string]$earlier.LastOkAt }

$code = 3
$mutex = $null; $mine = $false
try {
    $config = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($ConfigPath))
    $state.Task = [string]$config.Task
    # one run at a time: a second start while a run is going ends at once
    $mutex = New-Object System.Threading.Mutex($false, ('Global\WinRMToolkit-Task-' + ([string]$config.Task -replace '[^A-Za-z0-9_-]', '_')))
    try { $mine = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $mine = $true }
    if (-not $mine) { Write-CustomLog 'another run of this task is going on this server: this start ends here' 'WARN'; exit 0 }
    Save-CustomState -Values $state
    $file = [string]$config.ScriptFile
    if (-not $file -or $file -match '[\\/:*?"<>|'']') { throw 'the configuration names no script file' }
    $scriptPath = Join-Path $script:CustomFolder $file
    if (-not (Test-Path -LiteralPath $scriptPath)) { throw ('the script {0} is not in the folder of the task' -f $file) }
    $sha = (Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256).Hash
    if ($sha -ne [string]$config.ScriptSha256) { throw ('{0} is not the script that was deployed (its SHA256 is {1}): not started' -f $file, $sha) }
    $outPath = Join-Path $script:CustomFolder 'last-run.txt'
    if ($scriptPath.Contains('"') -or $outPath.Contains('"')) { throw 'the folder of the task has a quote in its name' }
    Remove-Item -LiteralPath $outPath -Force -ErrorAction SilentlyContinue
    # The script in a PowerShell of its own, from its text; everything it writes, on every stream, into last-run.txt.
    # cmd.exe does the redirection, so what the script wrote is on disk whichever way its PowerShell ends.  The text
    # runs as a function, TaskScript: an error the script writes is then listed under that name, not under the whole
    # of its text.
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $inner = "[Console]::OutputEncoding = [System.Text.Encoding]::UTF8; Set-Item -Path function:TaskScript -Value ([scriptblock]::Create([System.IO.File]::ReadAllText('" + $scriptPath.Replace("'", "''") + "'))); TaskScript"
    $start = New-Object System.Diagnostics.ProcessStartInfo
    $start.FileName = Join-Path $env:SystemRoot 'System32\cmd.exe'
    $start.Arguments = '/d /c ""' + $ps + '" -NoProfile -NonInteractive -Command "' + $inner + '" > "' + $outPath + '" 2>&1"'
    $start.UseShellExecute = $false; $start.CreateNoWindow = $true; $start.WorkingDirectory = $script:CustomFolder
    Write-CustomLog ('run {0} started: {1} (SHA256 {2})' -f $state.Runs, $file, $sha)
    $child = [System.Diagnostics.Process]::Start($start)
    $limit = [int]$config.LimitMinutes
    $ended = $true
    if ($limit -gt 0) { $ended = $child.WaitForExit($limit * 60000) } else { $child.WaitForExit() }
    if (-not $ended) {
        # the limit: the script's PowerShell and everything it started are ended.  What taskkill says of a process
        # that has gone already is no error of this run.
        $state.TimedOut = 'True'
        $code = 4
        $state.LastError = ('stopped after {0} minute(s), its limit' -f $limit)
        try { $ErrorActionPreference = 'Continue'; $null = & (Join-Path $env:SystemRoot 'System32\taskkill.exe') /PID $child.Id /T /F 2>&1 } catch { } finally { $ErrorActionPreference = 'Stop' }
        $null = $child.WaitForExit(15000)
    } else {
        $code = [int]$child.ExitCode
        if ($code -ne 0) { $state.LastError = ('ended with exit code {0}' -f $code) }
    }
    $state.ExitCode = [string]$code
    # what the script wrote: its lines counted and the last forty kept, read line by line whatever the size of the file
    $wrote = 0
    $newest = New-Object 'System.Collections.Generic.Queue[string]'
    try {
        $reader = New-Object System.IO.StreamReader($outPath, [System.Text.Encoding]::UTF8)
        try { while ($null -ne ($written = $reader.ReadLine())) { $wrote++; $newest.Enqueue($written); if ($newest.Count -gt 40) { $null = $newest.Dequeue() } } } finally { $reader.Dispose() }
    } catch { }
    $state.OutputLines = [string]$wrote
    $seconds = [math]::Round(((Get-Date) - $started).TotalSeconds, 1)
    $tail = @($newest.ToArray() | ForEach-Object { '    ' + [string]$_ })
    if ($wrote -gt 40) { $tail = @('    ... ({0} line(s) before these are in last-run.txt)' -f ($wrote - 40)) + $tail }
    if ($tail.Count -gt 0) { try { Add-Content -LiteralPath (Join-Path $script:CustomFolder 'run.log') -Value $tail -Encoding UTF8 } catch { } }
    if ($state.LastError) { $state.LastErrorAt = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); Write-CustomLog ('run {0} {1} after {2} s; {3} line(s) written' -f $state.Runs, $state.LastError, $seconds, $wrote) 'ERROR' }
    else { $state.LastOkAt = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); Write-CustomLog ('run {0} ended: exit code 0, {1} s; {2} line(s) written' -f $state.Runs, $seconds, $wrote) }
} catch {
    $state.LastError = ([string]$_.Exception.Message -replace '\s+', ' ').Trim()
    $state.LastErrorAt = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    $state.ExitCode = [string]$code
    Write-CustomLog ('not run: {0}' -f $state.LastError) 'ERROR'
} finally {
    if ($mine) {
        $state.Phase = 'done'
        $state.Ended = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        $state.Seconds = [string][int]((Get-Date) - $started).TotalSeconds
        try { Save-CustomState -Values $state } catch { }
        try { $mutex.ReleaseMutex() } catch { }
    }
    if ($mutex) { $mutex.Dispose() }
}
exit $code
