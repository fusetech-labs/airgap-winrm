# =====================================================================
#  05-WinRM.ps1  -  TALKING TO THE SERVERS OVER WinRM (TCP 5985, or 5986 over HTTPS)
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  Three kinds of call are used, from "no auth" to "full auth":
#    Test-WSMan      -> anonymous "identify" request. Proves the port and
#                       the WinRM service are alive. No credentials needed.
#    Invoke-Command  -> runs a script block ON the server. Uses your current
#                       Kerberos login, or the account set for the server
#                       (ACCOUNTS, below).
#    New-PSSession   -> a persistent connection used for preparing the
#                       folder on the server, copying files
#                       (Copy-FileToSession) and handing the install to
#                       the server as a task.
#
#  Credentials are ONLY asked for in the foreground, in the account window
#  of the toolkit (Get-PatcherCredential; Get-Credential where no window
#  of the toolkit is on screen):
#  when a server says "Access is denied", in the Accounts window, and at
#  the first check that needs the password of an account of your list.
#  The list keeps names only; a password stays in memory (ACCOUNTS, below).
#  Use FQDNs in the group files so Kerberos can find the service; never set
#  TrustedHosts=* to "fix" an authentication error.
#
#  A server of another forest - one the forest of this login has no trust
#  with - gives this login no Kerberos ticket.  It takes an account of its
#  own domain: the account entered is assigned that domain, and used for
#  the servers of that domain and for no other (AN ACCOUNT PER DOMAIN, below).
# =====================================================================

# ---------------------------------------------------------------------
#  REVIEW RECORD  -  05-WinRM.ps1
# ---------------------------------------------------------------------
#  Independent review 2026-10-14 (see CODE-REVIEW.md).  Fixed here:
#  R-05 status now reports servicing-in-progress and the extra reboot
#  keys (RebootInProgress, PostRebootReporting, UpdateExeVolatile,
#  computer rename); R-06 names de-duplicated case-insensitively; R-08
#  job wait loops treated any non-Running state as finished; R-17
#  -LiteralPath for file-derived paths; R-21 copy gave up after five
#  halvings with a misleading error; R-22 remote SHA256 computed even
#  when sizes differed; R-23 a corrupt staged file was left behind after
#  a failed verification; R-24 credential prompt could open behind the
#  GUI (form is re-activated afterwards).
#  Full code review of version 2.4, 2026-12-03 (CR21, see CODE-REVIEW.md).
#  Changed here: CR21-07 Get-ServerLabel where two spellings of a name are
#  matched; CR21-13 the status check hands the moment it began to
#  Update-InstallFlagsFromStatus; CR21-16 a check that started by itself
#  opens no credential prompt ($script:NoCredentialPrompt).
#  Version 2.5, the accounts (ACCOUNTS, below).  One list of accounts per
#  administrator, each assigned to servers by name, domains, group files
#  or every other server (Set-AccountTargets); a server is asked with the
#  first of these that fits it, else with the current login
#  (Get-ServerAccount, Split-ServersByCredential).  The names are saved in
#  settings\accounts\ and never a password (Save-AccountsList,
#  Sync-SavedAccounts).  The first logon of an account goes to one server
#  before the others (Confirm-ServerAccount; at once from the Accounts
#  window, Invoke-AccountFirstLogon), and an account a server refused is
#  not used again in that window.  For a server Kerberos has no ticket
#  for, the log says why in plain words, and an account is asked for once
#  per domain outside the forest (Request-DomainAccounts).
#  Get-PatcherCredential asks in a window of the toolkit that stands in
#  front of the window that asked (Show-AccountPrompt,
#  20-Console-Patching.ps1); Get-Credential only where no window of the
#  toolkit is on screen.
#  Full code review of version 2.5, 2026-12-11 (CR22, see CODE-REVIEW.md).
#  Changed here: CR22-01 the servers a "Stop waiting" between two accounts
#  left out get a row and their older result is marked as not current
#  (Set-CollectorNotAsked); CR22-03 the first logon goes to one server at
#  a time until one gives a verdict, never to all of them untried
#  (Test-ServerPortsOpen, Confirm-ServerAccount); CR22-04 a server that
#  refused an account takes its first logon last (Get-AccountLogonOrder);
#  CR22-07 a forest that could not be read is asked for again after five
#  minutes, not at every call (Test-DomainOutsideForest).
#  Full code review of version 2.5, 2026-12-14 (CR36, see CODE-REVIEW.md).
#  Changed here: CR36-01 Get-ServerStatus goes on from the record of the
#  status checks that a reboot put by (Get-StatusVerifiedEarlier).
#  Review of the comments before release, 2026-12-15 (CR40, see
#  CODE-REVIEW.md).  Changed here: CR40-01 Invoke-Collector gives the rows
#  of the names it refused also when every other name is being installed on.
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : ____CF__________________________   Date : ___30-10-2026___________
#  Verdict    : [X] Approved   [ ] Approved with comments   [ ] Changes required
#  Checked    : [x] read every function   [x] ran a status check   [x] ran a copy
#               [x] compared with CODE-REVIEW.md
#  Comments   :
#    - Note that New-PSSesssion or Invoke-Commmand may be blocked on a production
#  network, check GPOs and session configuration permissions if you get "Access is
#  denied" or "The WS-Management service cannot process the request" errors.
#    - Worked successfully in test environment.
# =====================================================================

# ---------------------------------------------------------------------
#  This script block is sent to each server and RUNS THERE.
#  It must be self contained: no functions or variables from this tool
#  exist on the remote side, only what is passed via -ArgumentList.
# ---------------------------------------------------------------------
$script:RemoteStatusScript = {
    param([bool]$TreatPfroAsReboot, [string]$Staging = '')
    $ErrorActionPreference = 'Stop'

    # Operating system, build and last boot
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $cv = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $ubr = $cv.UBR
    if (-not $ubr) { $ubr = 0 }

    # Hardware: the Software console deploys VMware Tools to VMware virtual machines only
    $hw = $null
    try { $hw = Get-CimInstance -ClassName Win32_ComputerSystem } catch { }

    # Free space on C: (patches need room to stage and install)
    $disk = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='C:'"

    # Installed updates, read TWO ways:
    #  1. Get-HotFix (Win32_QuickFixEngineering): only the CBS packages still present.  Each new
    #     cumulative update supersedes the previous one, which then drops off this list, so a
    #     well patched server shows only a handful of entries here.  This is the primary source.
    #  2. Windows Update Agent history (the same list as Settings > Update history): the newest
    #     80 entries, including superseded, failed and Defender updates.
    #     Read offline from the local WUA database via COM - nothing goes to the internet.
    # Nested objects get flattened to text by remoting, so both lists are sent as ready-made lines.
    # The date of each is read from the text Windows keeps, not through Get-HotFix's own InstalledOn property: that
    # property parses the text and THROWS on one it cannot read, and Windows lists some updates with an EMPTY date -
    # sorting by the property then failed the whole status check (field, 2026-12: a Server 2022 on the day its
    # updates went in).  An empty or an unreadable date is "unknown date", never an error.
    $hotfixes = @(Get-HotFix | ForEach-Object {
        $raw = ''; $when = $null
        try { $raw = ('' + $_.psbase.Properties['InstalledOn'].Value).Trim() } catch { }
        if ($raw) {
            $read = [datetime]::MinValue
            # month/day/year, the way Windows writes it whatever the server's region; then the two forms of old builds
            if ([datetime]::TryParse($raw, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$read)) { $when = $read }
            elseif ($raw -match '^(\d{4})(\d{2})(\d{2})$') { try { $when = New-Object datetime ([int]$Matches[1]), ([int]$Matches[2]), ([int]$Matches[3]) } catch { } }
            elseif ($raw -match '^[0-9a-fA-F]{16}$') { try { $fileTime = [datetime]::FromFileTimeUtc([Convert]::ToInt64($raw, 16)); if ($fileTime.Year -ge 1980) { $when = $fileTime } } catch { } }
        }
        [pscustomobject]@{ HotFixID = [string]$_.HotFixID; Description = [string]$_.Description; InstalledBy = [string]$_.InstalledBy; InstalledOn = $when }
    })
    $withDate = @($hotfixes | Where-Object { $_.InstalledOn } | Sort-Object InstalledOn)
    # "Newest hotfixes" = the Get-HotFix entries of the most recent install date: the first three by
    # name, the rest as a count.  The cumulative
    # update and the .NET cumulative update normally land on the same day, so one KB alone would be
    # misleading.  The Build number (UBR) is the real patch level; this column is only a hint.
    $lastText = 'none'
    if ($withDate.Count -gt 0) {
        $newestDate = $withDate[-1].InstalledOn.Date
        $sameDay = @($withDate | Where-Object { $_.InstalledOn.Date -eq $newestDate } | ForEach-Object { $_.HotFixID } | Sort-Object -Unique)
        $more = ''
        if ($sameDay.Count -gt 3) { $more = ' +{0}' -f ($sameDay.Count - 3) }
        $lastText = '{0}{1} ({2:yyyy-MM-dd})' -f (@($sameDay | Select-Object -First 3) -join ' + '), $more, $newestDate
    }
    $hotfixLines = @($hotfixes | Sort-Object InstalledOn -Descending | ForEach-Object {
        $d = 'unknown date'
        if ($_.InstalledOn) { $d = $_.InstalledOn.ToString('yyyy-MM-dd') }
        '{0,-10}  {1,-12}  {2,-24}  {3}' -f $_.HotFixID, $d, $(if ($_.Description) { $_.Description } else { '-' }), $_.InstalledBy   # '-': a blank column would merge
    })

    $historyLines = @()
    $historyInstalled = @()
    $historyCount = 0
    $historyError = ''
    try {
        $wuSession  = New-Object -ComObject 'Microsoft.Update.Session'
        $wuSearcher = $wuSession.CreateUpdateSearcher()
        $historyCount = [int]$wuSearcher.GetTotalHistoryCount()
        if ($historyCount -gt 0) {
            $take = [math]::Min($historyCount, 80)
            $seen = @{}
            foreach ($entry in $wuSearcher.QueryHistory(0, $take)) {
                if (-not $entry.Title) { continue }
                $kb = ''
                if ($entry.Title -match '(?i)(KB\d{6,7})') { $kb = $Matches[1].ToUpper() }
                $result = 'Code ' + $entry.ResultCode
                switch ([int]$entry.ResultCode) {
                    1 { $result = 'In progress' }
                    2 { $result = 'Succeeded' }
                    3 { $result = 'Succeeded w/errors' }
                    4 { $result = 'Failed' }
                    5 { $result = 'Aborted' }
                }
                $op = 'Install'
                if ([int]$entry.Operation -eq 2) { $op = 'Uninstall' }
                $when = ''
                if ($entry.Date) { $when = ([datetime]$entry.Date).ToLocalTime().ToString('yyyy-MM-dd HH:mm') }
                # '-' for an empty field: the reader splits on two or more spaces, so a blank column would merge into its neighbour
                $historyLines += '{0,-16}  {1,-9}  {2,-18}  {3,-10}  {4}' -f $(if ($when) { $when } else { '-' }), $op, $result, $(if ($kb) { $kb } else { '-' }), $entry.Title
                # newest entry per KB decides whether it counts as installed
                if ($kb -and -not $seen.ContainsKey($kb)) {
                    $seen[$kb] = $true
                    if ($op -eq 'Install' -and $result -like 'Succeeded*') { $historyInstalled += $kb }
                }
            }
        }
    } catch {
        $historyError = $_.Exception.Message
    }

    # Pending reboot - the HARD flags, every one of them counted:
    $reasons = @()
    $cbs = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing'
    foreach ($k in 'RebootPending', 'PackagesPending', 'RebootInProgress') { if (Test-Path -LiteralPath "$cbs\$k") { $reasons += "CBS:$k" } }
    foreach ($k in 'RebootRequired', 'PostRebootReporting') { if (Test-Path -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\$k") { $reasons += "WU:$k" } }
    $vol = (Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Updates' -Name UpdateExeVolatile -ErrorAction SilentlyContinue).UpdateExeVolatile
    if ($vol -and $vol -ne 0) { $reasons += 'UpdateExeVolatile' }
    $activeName = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ActiveComputerName' -Name ComputerName -ErrorAction SilentlyContinue).ComputerName
    $wantedName = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ComputerName' -Name ComputerName -ErrorAction SilentlyContinue).ComputerName
    if ($activeName -and $wantedName -and $activeName -ne $wantedName) { $reasons += 'ComputerRename' }
    # PendingFileRenameOperations (PFRO): a list of files Windows must rename/delete at the next boot
    # because they were locked.  Installers and anti-virus products add to it all the time and it is
    # often left behind, so on its own it is a WEAK sign.  Shown, but not counted, unless the operator
    # ticks its box on the Settings tab (TreatPendingFileRenameAsReboot).
    $pfro = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction SilentlyContinue).PendingFileRenameOperations
    $pfroPresent = [bool]$pfro
    $pfroEntries = @()
    if ($pfroPresent) {
        $pfroEntries = @($pfro | Where-Object { $_ } | ForEach-Object { $_ -replace '^\\\?\?\\', '' } | Select-Object -First 15)
    }
    if ($pfroPresent -and $TreatPfroAsReboot) { $reasons += 'PendingFileRenameOperations' }

    # The toolkit's own software runs since the last boot whose installer asked for a reboot (exit 3010 / 1641): the
    # reboot was suppressed, and an installer that does so often sets none of the flags above.  The run left a result
    # file per item in <staging>\software.  Kept apart from PendingReboot on purpose: the reboot is due, but it must not
    # block the OS patches - they go first and the one reboot finishes both.
    # A removal since the last boot that did not ask for a reboot still leaves the reboot ADVISED (non-critical): an
    # uninstaller often leaves a service marked for deletion or files to delete at the next start, which only a reboot
    # finishes.  Advised blocks nothing and never reboots anything; the reboot stays the operator's own step.
    $swReboot = @(); $swAdvised = @(); $swLate = @()
    if ($Staging) {
        $swDir = $Staging.TrimEnd('\') + '\software'
        foreach ($f in @(Get-ChildItem -LiteralPath $swDir -Filter 'result-*.txt' -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -gt $os.LastBootUpTime } | Sort-Object LastWriteTime)) {
            $h = @{}
            foreach ($l in @(Get-Content -LiteralPath $f.FullName -TotalCount 12 -ErrorAction SilentlyContinue)) { if ($l -match '^([^=]+)=(.*)$') { $h[$Matches[1]] = $Matches[2] } }
            if ($h['RebootRequired'] -eq 'True') { $swReboot += ('{0} (exit {1})' -f $h['Item'], $h['ExitCode']) }
            elseif ($h['Kind'] -eq 'uninstall' -and $h['Success'] -eq 'True') { $swAdvised += ([string]$h['Item'] -replace '^Remove ', '') }
        }
        # a software task that outlived the tool's watch (SoftwareTimeoutMin) has no result file until the next software run
        # on this server collects it: its exit code goes back as SoftwareLate (the toolkit PC adds it to its change log), and
        # a 3010 since the last boot is a pending reboot just the same (read only; nothing is written here, R6-C03)
        try {
            foreach ($t in @(Get-ScheduledTask -TaskPath '\WinRMToolkit\' -ErrorAction Stop | Where-Object { $_.TaskName -like 'WRT-*' -and [string]$_.State -ne 'Running' })) {
                if (Test-Path -LiteralPath ($swDir + '\result-' + $t.TaskName + '.txt')) { continue }
                $ti = $t | Get-ScheduledTaskInfo -ErrorAction Stop
                if (-not $ti.LastRunTime -or [int64]$ti.LastTaskResult -in 267009, 267011) { continue }   # still finishing, or never ran
                $item = $t.TaskName
                $meta = $swDir + '\task-' + $t.TaskName + '.txt'
                if (Test-Path -LiteralPath $meta) { $hit = @(Get-Content -LiteralPath $meta -ErrorAction SilentlyContinue | Where-Object { $_ -like 'Item=*' }); if ($hit.Count -gt 0) { $item = $hit[0].Substring(5) } }
                $swLate += ('{0}|{1}|{2}' -f $t.TaskName, [int64]$ti.LastTaskResult, ($item -replace '\|', '/'))
                if ($ti.LastRunTime -le $os.LastBootUpTime -or [int64]$ti.LastTaskResult -notin 3010, 1641) { continue }
                $swReboot += ('{0} (exit {1}, finished after the tool stopped watching)' -f $item, $ti.LastTaskResult)
            }
        } catch { }
        # the same task once a later software run's sweep has collected it: that sweep writes the result file with Late=True
        # (dated when the task ran), so the exit code still reaches the toolkit PC - which adds only what its change log lacks
        foreach ($f in @(Get-ChildItem -LiteralPath $swDir -Filter 'result-*.txt' -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -gt (Get-Date).AddDays(-14) })) {
            $h = @{}
            foreach ($l in @(Get-Content -LiteralPath $f.FullName -TotalCount 14 -ErrorAction SilentlyContinue)) { if ($l -match '^([^=]+)=(.*)$') { $h[$Matches[1]] = $Matches[2] } }
            if ($h['Late'] -eq 'True' -and $h['TaskName'] -and $h['ExitCode']) { $swLate += ('{0}|{1}|{2}' -f $h['TaskName'], $h['ExitCode'], ([string]$h['Item'] -replace '\|', '/')) }
        }
    }

    # Is somebody servicing this box RIGHT NOW?  (another admin, Windows Update, a previous run)
    # dism.exe / wusa.exe present = yes.  TiWorker.exe alone is NOT enough: it idles for minutes after routine
    # maintenance, so it only counts while it is actually burning CPU (sampled over 2 s), and the Windows
    # Update agent is asked directly whether it is installing.  Same block in RemoteInstallScript/RemoteRebootScript.
    $busy = @(Get-Process -Name dism, wusa -ErrorAction SilentlyContinue | ForEach-Object { $_.ProcessName } | Sort-Object -Unique)
    $ti = @(Get-Process -Name TiWorker -ErrorAction SilentlyContinue)
    if ($ti.Count -gt 0) {
        $cpu1 = 0.0; foreach ($p in $ti) { try { if ($p.CPU) { $cpu1 += $p.CPU } } catch { } }
        Start-Sleep -Seconds 2
        $cpu2 = 0.0; foreach ($p in @(Get-Process -Name TiWorker -ErrorAction SilentlyContinue)) { try { if ($p.CPU) { $cpu2 += $p.CPU } } catch { } }
        if (($cpu2 - $cpu1) -ge 0.25) { $busy += ('TiWorker busy ({0:N1} s CPU in 2 s)' -f ($cpu2 - $cpu1)) }
    }
    try { if ((New-Object -ComObject 'Microsoft.Update.Session').CreateUpdateInstaller().IsBusy) { $busy += 'Windows Update agent installing' } } catch { }
    # the toolkit's own install or software task (another operator's run, or a software install that outlived its watch):
    # expand.exe runs before dism.exe does, and a task of the tool's folder that is Running is an install in progress
    if (@(Get-Process -Name expand -ErrorAction SilentlyContinue).Count -gt 0) { $busy += 'expand.exe unpacking an update' }
    try { $tk = @(Get-ScheduledTask -TaskPath '\WinRMToolkit\' -ErrorAction Stop | Where-Object { [string]$_.State -eq 'Running' } | ForEach-Object { $_.TaskName }); if ($tk.Count -gt 0) { $busy += ('toolkit task running: ' + ($tk -join ', ')) } } catch { }

    # Trellix Solidcore (Application Control).  A Solidifier that is ENFORCING ("Enabled") when the server reboots rolls
    # the update back: poqexec.exe applies the pending operations at boot and its writes are denied (field test, October
    # 2026: CBS.log full of poqexec errors, the patch gone after the reboot).  "sadmin status" is the one command the CLI
    # still answers in lockdown; its lines are sent as they are and read on the operator side (Get-SolidcoreInfo).
    # Read-only: the tool never changes the mode - the Update Mode task in ePO does that.
    $scPresent = $false; $scLines = @(); $scError = ''
    $sadmin = $null
    foreach ($p in @("$env:ProgramFiles\McAfee\Solidcore\sadmin.exe", "$env:ProgramFiles\Trellix\Solidcore\sadmin.exe", 'C:\Program Files\McAfee\Solidcore\sadmin.exe')) { if (-not $sadmin -and (Test-Path -LiteralPath $p)) { $sadmin = $p } }
    if ($sadmin) {
        $scPresent = $true
        try {
            # a native command's stderr under $ErrorActionPreference = 'Stop' would end the whole status check: Continue inside
            $scLines = @(& { $ErrorActionPreference = 'Continue'; & $sadmin status 2>&1 } | ForEach-Object { [string]$_ } | Where-Object { $_.Trim() } | Select-Object -First 40)
            if ($scLines.Count -eq 0) { $scError = 'sadmin status printed nothing' }
        } catch { $scError = 'sadmin status failed: ' + $_.Exception.Message }
    } elseif (Get-Service -Name scsrvc -ErrorAction SilentlyContinue) { $scPresent = $true; $scError = 'the Solidcore service (scsrvc) exists but sadmin.exe was not found under Program Files' }

    # The Trellix Agent (ePO agent): masvc "Trellix Agent Service" and macmnsvc "Trellix Agent Common Services".  The field
    # test (October 2026) found an OS patch install only completes with both Disabled and stopped, so the tool shows
    # their state (the Trellix Agent column; stopped = a warning, ePO hears nothing from the server) and can set them to
    # Disabled + stopped before an install and to Automatic + running after the reboot (06-Install, RemoteTrellixAgentScript).
    #   TrellixAgentLines 'Name|DisplayName|State|StartMode'   (empty = the agent is not on the server)
    #   TrellixAgentError  why the services could not be read (then the state is unknown, never "not on the server")
    $taLines = @(); $taError = ''
    try { foreach ($ws in @(Get-CimInstance -ClassName Win32_Service -Filter "Name='masvc' OR Name='macmnsvc'" -ErrorAction Stop)) { $taLines += '{0}|{1}|{2}|{3}' -f $ws.Name, $ws.DisplayName, $ws.State, $ws.StartMode } } catch { $taError = 'the services could not be read: ' + $_.Exception.Message }

    # OS patch runs the toolkit handed to this server as tasks (06-Install): the run markers, the tasks and the result
    # files of the last 14 days, so a status check finishes the record of a run the operator left to itself.
    #   PatchRuns    'Stamp|TaskState|LastResult|Started|Finished'
    #   PatchResults 'Stamp|KB|When|Success|RebootRequired|ExitCode|Message|File'
    $patchRuns = @(); $patchResults = @(); $patchRunsError = ''   # the error text when the run records could not be read: "no record" is then not known
    if ($Staging -and (Test-Path -LiteralPath $Staging)) {
        try {
            $taskStates = @{}
            $tasksUnread = $false   # the task list could not be read: every run says 'unread' (still running, as far as anyone knows), never 'absent'
            try {
                foreach ($tk in @(Get-ScheduledTask -TaskPath '\WinRMToolkit\' -ErrorAction Stop | Where-Object { $_.TaskName -like 'OSPatch-*' })) {
                    $tkLast = ''; try { $tkLast = [string]($tk | Get-ScheduledTaskInfo -ErrorAction Stop).LastTaskResult } catch { $tkLast = '?' }
                    $taskStates[$tk.TaskName.Substring(8)] = @([string]$tk.State, $tkLast)
                }
            } catch { if ([string]$_.CategoryInfo.Category -ne 'ObjectNotFound') { $tasksUnread = $true } }   # no \WinRMToolkit\ folder yet = no tasks
            foreach ($rf in @(Get-ChildItem -LiteralPath $Staging -Filter 'run-*.txt' -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -gt (Get-Date).AddDays(-14) })) {
                $st = $rf.BaseName.Substring(4)
                $started = ''; $finished = ''
                foreach ($l in @(Get-Content -LiteralPath $rf.FullName -ErrorAction SilentlyContinue)) { if ($l -match '^Started=(.*)$') { $started = $Matches[1] } elseif ($l -match '^Finished=(.*)$') { $finished = $Matches[1] } }
                $ts = 'absent'; $tkLast = ''; if ($taskStates.ContainsKey($st)) { $ts = $taskStates[$st][0]; $tkLast = $taskStates[$st][1] } elseif ($tasksUnread) { $ts = 'unread' }
                # a finished run's task has done its work: removed here (the result files and the run marker are the record)
                if ($finished -and $ts -notin 'Running', 'absent', 'unread') { try { Unregister-ScheduledTask -TaskName ('OSPatch-' + $st) -TaskPath '\WinRMToolkit\' -Confirm:$false -ErrorAction Stop; $ts = 'removed' } catch { } }
                $patchRuns += '{0}|{1}|{2}|{3}|{4}' -f $st, $ts, $tkLast, $started, $finished
            }
            foreach ($rf in @(Get-ChildItem -LiteralPath $Staging -Filter 'result-*.txt' -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -gt (Get-Date).AddDays(-14) })) {
                $h = @{}
                foreach ($l in @(Get-Content -LiteralPath $rf.FullName -ErrorAction SilentlyContinue)) { if ($l -match '^([^=]+)=(.*)$') { $h[$Matches[1]] = $Matches[2] } }
                if (-not $h['Run']) { continue }
                $patchResults += '{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}' -f $h['Run'], $h['KB'], $h['When'], $h['Success'], $h['RebootRequired'], $h['ExitCode'], ([string]$h['Message'] -replace '\|', '/'), $h['File']
            }
        } catch { $patchRunsError = $_.Exception.Message }
    }
    # patch files already on the server (STAGE ONLY, or kept by an earlier run): "name|bytes", so the grid says READY (staged)
    $staged = @()
    if ($Staging -and (Test-Path -LiteralPath $Staging)) { foreach ($sf in @(Get-ChildItem -LiteralPath $Staging -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in '.msu', '.cab' })) { $staged += '{0}|{1}' -f $sf.Name, $sf.Length } }

    [pscustomobject]@{
        Computer      = $env:COMPUTERNAME
        DnsDomain     = $(try { [System.Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().DomainName } catch { '' })
        Manufacturer  = $(if ($hw) { [string]$hw.Manufacturer } else { '' })
        Model         = $(if ($hw) { [string]$hw.Model } else { '' })
        Caption       = $os.Caption
        Build         = '{0}.{1}' -f $cv.CurrentBuildNumber, $ubr
        LastBoot      = $os.LastBootUpTime
        UptimeDays    = [math]::Round(((Get-Date) - $os.LastBootUpTime).TotalDays, 1)
        FreeGB        = [math]::Round($disk.FreeSpace / 1GB, 1)
        PendingReboot = ($reasons.Count -gt 0)
        RebootReasons = ($reasons -join ', ')
        SoftwareRebootPending = ($swReboot.Count -gt 0)
        SoftwareRebootReasons = ($swReboot -join '; ')
        RebootAdvised = ($swAdvised.Count -gt 0)
        RebootAdvisedReasons = ($swAdvised -join '; ')
        SoftwareLate  = $swLate
        PfroPresent   = $pfroPresent
        PfroEntries   = $pfroEntries
        PfroCount     = @($pfro | Where-Object { $_ }).Count
        ServicingActive  = ($busy.Count -gt 0)
        ServicingReasons = ($busy -join ', ')
        SolidcorePresent = $scPresent
        SolidcoreLines   = $scLines
        SolidcoreError   = $scError
        TrellixAgentLines = $taLines
        TrellixAgentError = $taError
        PatchRuns     = $patchRuns; PatchRunsError = $patchRunsError
        PatchResults  = $patchResults
        StagedFiles   = $staged
        HotFixIDs     = @($hotfixes | ForEach-Object { $_.HotFixID })
        HotFixLines   = $hotfixLines
        HistoryInstalledKBs = $historyInstalled
        HistoryLines  = $historyLines
        HistoryCount  = $historyCount
        HistoryError  = $historyError
        LastHotFix    = $lastText
        PSVersion     = $PSVersionTable.PSVersion.ToString()
    }
}

function New-PatcherSessionOption {
    # OpenTimeout = how long to wait for a server that does not answer before giving up.
    return (New-PSSessionOption -OpenTimeout ($script:Config.OpenTimeoutSec * 1000))
}

function Test-WinRMUseSsl {
    # WinRMPort 5986 is the HTTPS listener: every call then goes with -UseSSL, and PowerShell checks the server's
    # certificate the normal way - it must chain to a CA this PC trusts and carry the name in the group file. Nothing is
    # skipped (no SkipCACheck, no SkipCNCheck): a certificate problem is an error to read, not one to silence.
    return ([int]$script:Config.WinRMPort -eq 5986)
}

function Get-WinRMPortText {
    # '5985' or '5986 (HTTPS)' - for the window title, tips, help pages and messages
    if (Test-WinRMUseSsl) { return ('{0} (HTTPS)' -f $script:Config.WinRMPort) }
    return ([string]$script:Config.WinRMPort)
}

function Get-WinRMSchemeText {
    # 'HTTP' or 'HTTPS' - the transport the port setting selects
    if (Test-WinRMUseSsl) { return 'HTTPS' }
    return 'HTTP'
}

function Get-WinRMCallText {
    # what a CMD log line shows after the computer name: '-Port 5985' or '-Port 5986 -UseSSL'
    if (Test-WinRMUseSsl) { return ('-Port {0} -UseSSL' -f $script:Config.WinRMPort) }
    return ('-Port {0}' -f $script:Config.WinRMPort)
}

# ---------------------------------------------------------------------
#  ACCOUNTS: EACH ADMINISTRATOR'S LIST, AND THE ACCOUNT EACH SERVER IS ASKED WITH
# ---------------------------------------------------------------------
#  A server is asked with the current login unless an account of the operator's list is for it.  The list is each
#  administrator's own (the Accounts window, 20-Console-Patching.ps1): every account by its name, and what it is for -
#  group files, domains, servers by name, every other server.  Each of these belongs to one account at most.
#  The names and what each is for are saved in settings\accounts\<domain>-<user>.json (Get-AccountsFilePath) - never a
#  password - and read again when the file has changed (Sync-SavedAccounts: when the window opens, before each run).
#  A password is entered in the account window and kept in this window's memory only: never written to disk, forgotten
#  when the window closes.  A new window asks for it once, at the first check that needs it.
#  A server takes the most particular account there is for it (Get-ServerAccount):
#    1. the account it is assigned to by name - in the Accounts window, or at the prompt after it refused the login
#    2. the account of its domain - of the domains assigned, the longest its name ends in (AN ACCOUNT PER DOMAIN, below)
#    3. the account of its group file - the first of its group files that has one
#    4. the account of every other server
#    5. none: the current login
#  ($script:Accounts: objects Name; Id (Get-AccountKey); Credential - a PSCredential, or $null while its password has not
#  been entered in this window; Groups; Domains; Servers; Every.)  Nothing falls back: a server whose account has no
#  password in this window yet, or was refused, is not asked with another one.
#
#  THE FIRST LOGON.  An account logs on to ONE server first, with a call that reads only the server's name
#  (Test-ServerAccount), before the other servers it is for are asked (Confirm-ServerAccount) - and at once in the
#  Accounts window, when its password is entered or it is given servers (Invoke-AccountFirstLogon): a mistyped password
#  costs one failed logon, not one per server per check.  Refused there (Test-AccountRefused - a wrong password, or not
#  an administrator there: WinRM's words do not tell them apart), the account is used no more in this window until its
#  password is entered again; every server it is for says why, and nothing is sent.  Once it has worked it is not tried
#  first again, and a later refusal is about that one server.  ($script:AccountTried: the account's key -> @{ State
#  'worked' | 'refused'; Server; Reason; When })
#  The first logon goes to one server at a time until one of them gives a verdict - worked or refused: an account
#  that has not been tried is never sent to several servers at once.  A server whose WinRM port takes no connection
#  (Test-ServerPortsOpen) is sent none, and where no server gives a verdict none is asked with the account.  A server
#  that refused the account takes its first logon last from then on (Get-AccountLogonOrder; $script:AccountRefusedBy:
#  the account's key -> those servers): entered again, the password is tried on another server first - an account that
#  is no administrator on one server does not hold up the others.
#
#  AN ACCOUNT PER DOMAIN.  Kerberos gives a login a ticket for a server of its own forest, or of a forest a trust leads
#  to.  For a server of any other forest WinRM says "Cannot find the computer", although the name resolves and the
#  server answers.  Such a server takes an account of its own domain: the prompt for one opens in the foreground when a
#  server of that domain got no ticket (Request-DomainAccounts), and the account entered is assigned that domain - used
#  for the servers whose name ends in it, and for no other.
$script:Accounts = @()
$script:AccountIndex = $null   # server, domain, group file -> its account; built again when the list changes (Get-AccountIndex)
$script:AccountsStamp = ''     # the file the list was read from, with its time and size then; 'unsaved' after a save failed
$script:ForestDomains = @()    # the domains of the forest this computer is in, once they have been read (Test-DomainOutsideForest)
$script:ForestDomainsAsked = [datetime]::MinValue   # when the forest was last asked for: a read that gave nothing is tried again after five minutes, not at every call
$script:AccountTried = @{}
$script:AccountRefusedBy = @{}   # the account's key -> the servers that refused it in this window (THE FIRST LOGON, above)

function Get-ServerDnsDomain {
    # 'srv01.corp.example' -> 'corp.example'.  '' for a short name and for an IP address: neither names a domain.
    param([string]$ComputerName)
    $n = ([string]$ComputerName).Trim().TrimEnd('.').ToLower()
    if (-not $n -or $n -match '^\d{1,3}(\.\d{1,3}){3}$' -or $n.Contains(':')) { return '' }
    $i = $n.IndexOf('.')
    if ($i -lt 1 -or $i -ge $n.Length - 1) { return '' }
    return $n.Substring($i + 1)
}

function Get-AccountKey {
    # The key of an account - in the list, in $script:AccountTried and in the parts of a run: 'acct:' and its name in
    # lower case.  One name is one account, whatever its capitals.
    param([string]$Name)
    return ('acct:' + ([string]$Name).Trim().ToLowerInvariant())
}

function Get-AccountServerKey {
    # A server's name as the list compares it: trimmed, without a closing dot, lower case
    param([string]$Name)
    return ([string]$Name).Trim().TrimEnd('.').ToLowerInvariant()
}

function New-AccountRecord {
    param([string]$Name)
    $n = ([string]$Name).Trim()
    return [pscustomobject]@{ Name = $n; Id = (Get-AccountKey -Name $n); Credential = $null; Groups = @(); Domains = @(); Servers = @(); Every = $false }
}

function Get-SavedAccount {
    # The account of the list with this name (any capitals), or $null
    param([string]$Name)
    $k = Get-AccountKey -Name $Name
    foreach ($a in @($script:Accounts)) { if ($a -and [string]$a.Id -eq $k) { return $a } }
    return $null
}

function Reset-AccountIndex { $script:AccountIndex = $null }

function Get-AccountIndex {
    # Server, domain and group file -> the account assigned to it, and the account of every other server.  Built again
    # when the list is a new one or was changed (Reset-AccountIndex).  Should two accounts claim one (a file edited by
    # hand), the first in the list has it.
    if ($script:AccountIndex -and [object]::ReferenceEquals($script:AccountIndex.List, $script:Accounts)) { return $script:AccountIndex }
    $idx = @{ List = $script:Accounts; Servers = @{}; Domains = @{}; Groups = @{}; Every = $null }
    foreach ($a in @($script:Accounts)) {
        if (-not $a) { continue }
        foreach ($s in @($a.Servers)) { $k = Get-AccountServerKey -Name $s; if ($k -and -not $idx.Servers.ContainsKey($k)) { $idx.Servers[$k] = $a } }
        foreach ($d in @($a.Domains)) { $k = ([string]$d).Trim().TrimEnd('.').ToLowerInvariant(); if ($k -and -not $idx.Domains.ContainsKey($k)) { $idx.Domains[$k] = $a } }
        foreach ($g in @($a.Groups)) { $k = ([string]$g).Trim().ToLowerInvariant(); if ($k -and -not $idx.Groups.ContainsKey($k)) { $idx.Groups[$k] = $a } }
        if ($a.Every -and -not $idx.Every) { $idx.Every = $a }
    }
    $script:AccountIndex = $idx
    return $idx
}

function Get-AccountsFilePath {
    # This administrator's list: settings\accounts\<domain>-<user>.json beside the settings file, named after the account
    # the window runs as - each administrator who shares the toolkit folder keeps a list of their own
    $leaf = (([string](Get-SessionUser)).Trim().ToLowerInvariant() -replace '\\', '-') -replace '[^a-z0-9\.\-_]', '_'
    if (-not $leaf) { $leaf = 'operator' }
    return (Join-Path (Join-Path (Split-Path -Path $script:Config.SettingsFile -Parent) 'accounts') ($leaf + '.json'))
}

function Get-AccountsFileStamp {
    # The file, its time and its size: a list read from it is read again only when this changes
    $path = Get-AccountsFilePath
    try { if (Test-Path -LiteralPath $path -PathType Leaf) { $f = Get-Item -LiteralPath $path; return ('{0}|{1}|{2}' -f $path, $f.LastWriteTimeUtc.Ticks, $f.Length) } } catch { }
    return ($path + '|none')
}

function Sync-SavedAccounts {
    # Reads this administrator's list again when the file has changed since it was read - another window of theirs saved
    # it - or with -Force.  The passwords this window holds stay with their accounts; an account the file no longer has
    # goes, with its password.  A list that could not be saved in this window is not read over (Save-AccountsList), and
    # neither is it by a file that cannot be read (Read-TeamFile says so in the log): its next save keeps that file aside.
    param([switch]$Force)
    if ($script:AccountsStamp -eq 'unsaved' -and -not $Force) { return }
    $stamp = Get-AccountsFileStamp
    if (-not $Force -and $stamp -eq $script:AccountsStamp) { return }
    $doc = Read-TeamFile -Kind 'Accounts'
    $read = $null; if ($script:TeamFiles) { $read = $script:TeamFiles[(Get-AccountsFilePath)] }
    if ($read -and $read.Bad) { $script:AccountsStamp = $stamp; return }
    $held = @{}
    foreach ($a in @($script:Accounts)) { if ($a -and $a.Credential) { $held[[string]$a.Id] = $a.Credential } }
    $list = @(); $seen = @{}
    $items = @(); if ($doc -and $doc.PSObject.Properties['Accounts']) { $items = @($doc.Accounts) }
    foreach ($item in $items) {
        if (-not $item) { continue }
        $rec = New-AccountRecord -Name ([string]$item.Name)
        if (-not $rec.Name -or $seen.ContainsKey($rec.Id)) { continue }
        $seen[$rec.Id] = $true
        $rec.Groups = @(Get-UniqueNames @(@($item.Groups) | Where-Object { $_ } | ForEach-Object { ([string]$_).Trim() }))
        $rec.Domains = @(Get-UniqueNames @(@($item.Domains) | Where-Object { $_ } | ForEach-Object { ([string]$_).Trim().TrimEnd('.').ToLowerInvariant() }))
        $rec.Servers = @(Get-UniqueNames @(@($item.Servers) | Where-Object { $_ } | ForEach-Object { ([string]$_).Trim().TrimEnd('.') }))
        $rec.Every = ([string]$item.Every -eq 'True')   # true in the file - also when a hand wrote it as text; "false" is not true
        if ($held.ContainsKey($rec.Id)) { $rec.Credential = $held[$rec.Id] }
        $list += $rec
    }
    $gone = @(@($script:Accounts) | Where-Object { $_ -and -not $seen.ContainsKey([string]$_.Id) })
    foreach ($a in $gone) { Clear-AccountTried -Key ([string]$a.Id) }
    $lost = @($gone | Where-Object { $_.Credential } | ForEach-Object { [string]$_.Name })
    if ($lost.Count -gt 0) { Write-PatchLog ("{0} no longer in {1} - removed in another window of yours: {2} forgotten here too" -f ($lost -join ', '), (Get-AccountsFilePath), $(if ($lost.Count -eq 1) { 'its password is' } else { 'their passwords are' })) 'INFO' }
    $script:Accounts = $list
    Reset-AccountIndex
    $script:AccountsStamp = $stamp
}

function Save-AccountsList {
    # Writes this administrator's list (Save-TeamFile: beside the file first, then over it): each account's name and what
    # it is for - never a password.  $false when it could not be written: the list is then kept in this window only, and
    # the file is not read over it until a save works.
    $doc = [ordered]@{
        Version  = 1
        User     = [string](Get-SessionUser)
        Saved    = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
        Accounts = @(foreach ($a in @($script:Accounts)) { if ($a) { [ordered]@{ Name = [string]$a.Name; Groups = @($a.Groups); Domains = @($a.Domains); Servers = @($a.Servers); Every = [bool]$a.Every } } })
    }
    try { Save-TeamFile -Kind 'Accounts' -Document $doc }
    catch {
        if ($script:AccountsStamp -ne 'unsaved') { Write-PatchLog ("The list of accounts could not be saved ({0}) - it is kept in this window only" -f (Get-ShortError $_)) 'WARN' }
        $script:AccountsStamp = 'unsaved'
        return $false
    }
    $script:AccountsStamp = Get-AccountsFileStamp
    return $true
}

function Get-ServerAccount {
    # The account a server is asked with, and why (ACCOUNTS, above).  Returns an object: Credential (a PSCredential; $null
    # = the current login, or an account whose password has not been entered in this window); Key ('' for the current
    # login, else the account's - Get-AccountKey); Name; Scope ('server', 'domain', 'group', 'all', 'login'); For (the
    # server, the domain, the group file, 'every other server'); Group; Need (the account's name while its password has
    # not been entered in this window, else '').
    param([string]$ComputerName = '')
    $n = Get-AccountServerKey -Name $ComputerName
    $idx = Get-AccountIndex
    $hit = $null; $scope = 'login'; $for = ''; $group = ''
    if ($n -and $idx.Servers.ContainsKey($n)) { $hit = $idx.Servers[$n]; $scope = 'server'; $for = ([string]$ComputerName).Trim().TrimEnd('.') }
    if (-not $hit -and $n -and $idx.Domains.Count -gt 0) {
        $best = ''
        foreach ($d in @($idx.Domains.Keys)) { if ($n.EndsWith('.' + [string]$d) -and ([string]$d).Length -gt $best.Length) { $best = [string]$d } }
        if ($best) { $hit = $idx.Domains[$best]; $scope = 'domain'; $for = $best }
    }
    if (-not $hit -and $n -and $idx.Groups.Count -gt 0) {
        foreach ($g in @(Get-ServerGroups -Name ([string]$ComputerName).Trim().TrimEnd('.'))) {
            $gk = ([string]$g.Name).Trim().ToLowerInvariant()
            if ($idx.Groups.ContainsKey($gk)) { $hit = $idx.Groups[$gk]; $scope = 'group'; $for = [string]$g.Name; $group = [string]$g.Name; break }
        }
    }
    if (-not $hit -and $idx.Every) { $hit = $idx.Every; $scope = 'all'; $for = 'every other server' }
    if (-not $hit) { return [pscustomobject]@{ Credential = $null; Key = ''; Name = ''; Scope = 'login'; For = ''; Group = ''; Need = '' } }
    return [pscustomobject]@{ Credential = $hit.Credential; Key = [string]$hit.Id; Name = [string]$hit.Name; Scope = $scope; For = $for; Group = $group; Need = $(if ($hit.Credential) { '' } else { [string]$hit.Name }) }
}

function Get-ServerCredential {
    # The account a server is asked with (Get-ServerAccount): a PSCredential, or $null - the current login, or an account
    # whose password has not been entered in this window (Get-ConnectionArgs does not call such a server).
    param([string]$ComputerName = '')
    return (Get-ServerAccount -ComputerName $ComputerName).Credential
}

function Get-ServerAccountText {
    # 'current login', or the user name of the account a server is asked with - for the log
    param([string]$ComputerName = '')
    $a = Get-ServerAccount -ComputerName $ComputerName
    if ($a.Credential) { return [string]$a.Credential.UserName }
    if ($a.Need) { return [string]$a.Need }
    return 'current login'
}

function Get-AccountScopeWords {
    # Why a server takes its account, in words for the log, the details page and the Accounts window
    param($Account)
    switch ([string]$Account.Scope) {
        'server' { return 'the account assigned to it' }
        'domain' { return ('the account assigned to {0}' -f $Account.For) }
        'group' { return ('the account assigned to group {0}' -f $Account.Group) }
        'all' { return 'the account of every other server' }
    }
    return 'the current login'
}

function Get-AccountNote {
    # What a CMD line adds for a server with an account of its own: '  (as other.example\adm, the account assigned to
    # other.example)'.  '' for the current login and for the account of every other server - those lines stay as they were.
    param([string]$ComputerName = '')
    $a = Get-ServerAccount -ComputerName $ComputerName
    if ($a.Scope -in 'login', 'all') { return '' }
    return ('  (as {0}, {1})' -f (Get-ServerAccountText -ComputerName $ComputerName), (Get-AccountScopeWords -Account $a))
}

function Get-ServerAccountWords {
    # The Connects as line of a server's details page: the account it is asked with and why - with the password not
    # entered yet, or the first logon refused, when that is so
    param([string]$ComputerName)
    $me = "$env:USERDOMAIN\$env:USERNAME"
    if (Test-ThisComputer -Name $ComputerName) { return ('this window''s login, {0}: its checks run here, without WinRM' -f $me) }
    $a = Get-ServerAccount -ComputerName $ComputerName
    if ($a.Scope -eq 'login') { return ('the current login, {0}' -f $me) }
    $text = ('{0} - {1}' -f (Get-ServerAccountText -ComputerName $ComputerName), (Get-AccountScopeWords -Account $a))
    if ($a.Need) { return ($text + '; its password has not been entered in this window - the next check asks for it') }
    $t = Get-AccountTried -Key $a.Key
    if ($t -and $t.State -eq 'refused') { $text += ('; REFUSED by {0} at {1} - not used again until its password is entered again (Accounts...)' -f $t.Server, ([datetime]$t.When).ToString('HH:mm')) }
    return $text
}

function Split-ServersByCredential {
    # The servers by the account they are asked with (Get-ServerAccount), in the order given: one part per account, and
    # one for the current login.  One call to several servers carries one account, so each part is a call of its own.
    # The list is read again first when another window of this administrator has changed it (Sync-SavedAccounts).
    # Returns objects: Key ('' = the current login), Servers.
    param([string[]]$ComputerName = @())
    Sync-SavedAccounts
    $parts = [ordered]@{}
    foreach ($n in @($ComputerName)) {
        if (-not $n) { continue }
        $k = [string](Get-ServerAccount -ComputerName $n).Key
        if (-not $parts.Contains($k)) { $parts[$k] = @() }
        $parts[$k] += $n
    }
    return @(foreach ($k in @($parts.Keys)) { [pscustomobject]@{ Key = [string]$k; Servers = @($parts[$k]) } })
}

function Test-KerberosNoTicket {
    # WinRM's words when Kerberos had no ticket for a server: the name resolved, and no domain the account could ask
    # has a computer of that name
    param([string]$Reason)
    return [bool]($Reason -match 'Kerberos' -and $Reason -match 'Cannot find the computer')
}

function Test-DomainOutsideForest {
    # Is this DNS domain outside the forest this computer is in - neither one of its domains nor under one?  $false
    # when the forest cannot be read: nothing is claimed then.  The forest is read once (Get-HostDomainNames); a read
    # that gave nothing - no domain controller answered, or this computer is in no domain - is tried again after five
    # minutes, not at every call: each try waits for the directory, and a check asks this for every server it names.
    param([string]$Domain)
    $d = ([string]$Domain).Trim().TrimEnd('.').ToLower()
    if (-not $d) { return $false }
    if (-not $script:ForestDomains -and ((Get-Date) - $script:ForestDomainsAsked).TotalMinutes -ge 5) {
        $script:ForestDomainsAsked = Get-Date
        $script:ForestDomains = @(Get-HostDomainNames | Where-Object { $_ })
    }
    if (-not $script:ForestDomains) { return $false }
    foreach ($f in @($script:ForestDomains)) { if ($d -eq [string]$f -or $d.EndsWith('.' + [string]$f)) { return $false } }
    return $true
}

function Get-ConnectionArgs {
    # A "splat" hashtable so every WinRM call is built the same way: @conn.  -ComputerName: the server the call goes
    # to - or one of several that take the same account (Split-ServersByCredential): it decides the account.  A server
    # whose account has no password entered in this window, or was refused in this window, is not called with another
    # one: this throws, and says why (ACCOUNTS, above).
    param([string]$ComputerName = '')
    $splat = @{
        Port          = $script:Config.WinRMPort
        SessionOption = (New-PatcherSessionOption)
    }
    if (Test-WinRMUseSsl) { $splat['UseSSL'] = $true }
    $account = Get-ServerAccount -ComputerName $ComputerName
    if ($account.Need) { throw (Get-AccountNotEnteredText -Account $account) }
    $tried = Get-AccountTried -Key $account.Key
    if ($tried -and $tried.State -eq 'refused') { throw (Get-AccountRefusedText -Account $account -Tried $tried) }
    if ($account.Credential) { $splat['Credential'] = $account.Credential }
    return $splat
}

function Get-PatcherCredential {
    # Asks for an account in the foreground: in the account window of the toolkit (Show-AccountPrompt,
    # 20-Console-Patching.ps1), which stands in front of the window that asked - the Accounts window when it came from
    # there, else the toolkit's own - while that window waits.  Only where no window of the toolkit is on screen is it
    # the credential dialog of Windows (Get-Credential): that dialog is no window of the toolkit and can open behind
    # another one (finding R-24).
    # What is entered joins this administrator's list of accounts (ACCOUNTS, above): the name saved, the password kept
    # in memory only.
    #   -Account  the password of that account of the list - its name is offered; another name entered keeps nothing
    #   -Domain   an account for the servers of that domain: the domain is assigned to it (AN ACCOUNT PER DOMAIN, above)
    #   -Servers  an account for those servers and no other: they are assigned to it by name (the servers that refused
    #             the current login)
    #   none      an account to add to the list (Add account... in the Accounts window)
    # A password entered again starts afresh: the account's first logon is tried again (THE FIRST LOGON, above).
    # Returns the account - its record in the list - or $null when nothing was kept.
    param([string]$Reason = 'an account for WinRM', [string]$Account = '', [string]$Domain = '', [string[]]$Servers = @())
    $Domain = ([string]$Domain).Trim().TrimEnd('.').ToLowerInvariant()
    $Account = ([string]$Account).Trim()
    $Servers = @(Get-UniqueNames @($Servers))
    $start = Get-AccountPromptName -Account $Account -Domain $Domain -Servers $Servers
    $front = Get-ToolkitFrontWindow
    if ($front) {
        Write-PatchLog "Asking for an account in the account window, in front of this one: $Reason" 'WHY'
        Set-GuiStatus 'The account window is open'
        $cred = Show-AccountPrompt -Reason $Reason -UserName $start -Fixed:([bool]$Account) -Owner $front
        # the keyboard goes back to the window that asked
        if (-not $front.IsDisposed) { try { $front.Activate() } catch { } }
    } else {
        Write-PatchLog "Prompting for credentials in the foreground, with the credential dialog of Windows: $Reason" 'WHY'
        $cred = Get-Credential -Message "$($script:Config.ToolName) - $Reason" -UserName $start
    }
    $given = ''; if ($cred) { $given = ([string]$cred.UserName).Trim() }
    # a user name is needed: the domain offered, left as it was ("CORP\"), is no account
    if (-not $given -or $given -match '^[\\@]' -or $given -match '[\\@]$') {
        if ($Account) { Write-PatchLog ("Credential prompt cancelled - no password for {0}: the servers it is for are not asked" -f $Account) 'WARN' }
        elseif ($Domain) { Write-PatchLog "Credential prompt cancelled - no account is kept for $Domain" 'WARN' }
        elseif ($Servers.Count -gt 0) { Write-PatchLog ("Credential prompt cancelled - no account is kept for {0}" -f (Format-NameList -Names $Servers)) 'WARN' }
        else { Write-PatchLog 'Credential prompt cancelled - no account added' 'WARN' }
        return $null
    }
    if ($Account -and $given -ne $Account) {   # -ne on two strings: any capitals are the same name
        Write-PatchLog ("Credential prompt for {0}: {1} was entered instead - nothing is kept. Add {1} in Accounts... to use it" -f $Account, $given) 'WARN'
        return $null
    }
    Sync-SavedAccounts
    $rec = Get-SavedAccount -Name $given
    $added = (-not $rec)
    if ($added) { $rec = New-AccountRecord -Name $given; $script:Accounts = @(@($script:Accounts | Where-Object { $_ }) + @($rec)) }
    $rec.Credential = $cred
    Clear-AccountTried -Key $rec.Id
    $taken = @()
    if ($Domain) { $taken = @(Set-AccountTargets -Account $rec -Domains @($Domain)) }
    elseif ($Servers.Count -gt 0) { $taken = @(Set-AccountTargets -Account $rec -Servers $Servers) }
    Reset-AccountIndex
    if ($added -or $Domain -or $Servers.Count -gt 0) { $null = Save-AccountsList }
    $use = 'used for what it is assigned to in the list of accounts'
    if ($Domain) { $use = "used for the servers of $Domain and for no other" }
    elseif ($Servers.Count -gt 0) { $use = ('used for {0} and for no other server' -f (Format-NameList -Names $Servers)) }
    elseif ($added) { $use = 'added to the list of accounts' }
    Write-PatchLog ("Credentials stored in memory for {0} (never written to disk) by {1} - {2}" -f $cred.UserName, "$env:USERDOMAIN\$env:USERNAME", $use) 'OK'
    if ($taken.Count -gt 0) { Write-PatchLog ("Taken from another account for {0}: {1}" -f $rec.Name, ($taken -join '; ')) 'INFO' }
    return $rec
}

function Get-AccountPromptName {
    # The user name a credential prompt offers: the account's own name; "<domain>\" for a domain; for servers, the domain
    # of another forest they all share, with its backslash; else the domain of this login
    param([string]$Account = '', [string]$Domain = '', [string[]]$Servers = @())
    if ($Account) { return $Account }
    if ($Domain) { return "$Domain\" }
    if (@($Servers).Count -gt 0) {
        $doms = @(Get-UniqueNames @(@($Servers) | ForEach-Object { $d = Get-ServerDnsDomain -ComputerName $_; if ($d) { $d } else { '-' } }))
        if ($doms.Count -eq 1 -and $doms[0] -ne '-' -and (Test-DomainOutsideForest -Domain $doms[0])) { return ($doms[0] + '\') }
    }
    return "$env:USERDOMAIN\"
}

function Set-AccountTargets {
    # What an account is for.  Each group file, domain and server, and "every other server", belongs to one account at
    # most: another account that had one of them loses it.  -Replace: the account's targets become these (the Assign
    # window); otherwise they join what it has (the prompts).  Returns what was taken from other accounts, a line each.
    param([Parameter(Mandatory = $true)]$Account, [string[]]$Groups = @(), [string[]]$Domains = @(), [string[]]$Servers = @(), [switch]$Every, [switch]$Replace)
    $gs = @(Get-UniqueNames @(@($Groups) | Where-Object { $_ } | ForEach-Object { ([string]$_).Trim() }))
    $ds = @(Get-UniqueNames @(@($Domains) | Where-Object { $_ } | ForEach-Object { ([string]$_).Trim().TrimEnd('.').ToLowerInvariant() }))
    $ss = @(Get-UniqueNames @(@($Servers) | Where-Object { $_ } | ForEach-Object { ([string]$_).Trim().TrimEnd('.') }))
    $serverKeys = @{}; foreach ($s in $ss) { $serverKeys[(Get-AccountServerKey -Name $s)] = $true }
    $taken = @()
    foreach ($other in @($script:Accounts)) {
        if (-not $other -or [string]$other.Id -eq [string]$Account.Id) { continue }
        $lostGroups = @($other.Groups | Where-Object { $gs -contains $_ })
        $lostDomains = @($other.Domains | Where-Object { $ds -contains $_ })
        $lostServers = @($other.Servers | Where-Object { $serverKeys.ContainsKey((Get-AccountServerKey -Name $_)) })
        $lostEvery = [bool]($Every -and $other.Every)
        if ($lostGroups.Count -eq 0 -and $lostDomains.Count -eq 0 -and $lostServers.Count -eq 0 -and -not $lostEvery) { continue }
        $other.Groups = @($other.Groups | Where-Object { $lostGroups -notcontains $_ })
        $other.Domains = @($other.Domains | Where-Object { $lostDomains -notcontains $_ })
        $other.Servers = @($other.Servers | Where-Object { -not $serverKeys.ContainsKey((Get-AccountServerKey -Name $_)) })
        if ($lostEvery) { $other.Every = $false }
        $taken += ('{0} from {1}' -f (Get-AccountTargetText -Account ([pscustomobject]@{ Groups = $lostGroups; Domains = $lostDomains; Servers = $lostServers; Every = $lostEvery })), $other.Name)
    }
    if ($Replace) { $Account.Groups = $gs; $Account.Domains = $ds; $Account.Servers = $ss; $Account.Every = [bool]$Every }
    else {
        $Account.Groups = @(Get-UniqueNames (@($Account.Groups) + $gs))
        $Account.Domains = @(Get-UniqueNames (@($Account.Domains) + $ds))
        $Account.Servers = @(Get-UniqueNames (@($Account.Servers) + $ss))
        if ($Every) { $Account.Every = $true }
    }
    Reset-AccountIndex
    return $taken
}

function Get-AccountTargetText {
    # What an account is for, in words: 'groups A, B; domain other.example; 3 servers: a, b, c; every other server'
    param($Account, [int]$Max = 3)
    $parts = @()
    $gs = @($Account.Groups | Where-Object { $_ })
    if ($gs.Count -gt 0) { $parts += ('{0} {1}' -f $(if ($gs.Count -eq 1) { 'group' } else { 'groups' }), (Format-NameList -Names $gs -Max 4)) }
    $ds = @($Account.Domains | Where-Object { $_ })
    if ($ds.Count -gt 0) { $parts += ('{0} {1}' -f $(if ($ds.Count -eq 1) { 'domain' } else { 'domains' }), (Format-NameList -Names $ds -Max 4)) }
    $ss = @($Account.Servers | Where-Object { $_ })
    if ($ss.Count -eq 1) { $parts += [string]$ss[0] }
    elseif ($ss.Count -gt 1) { $parts += ('{0} servers: {1}' -f $ss.Count, (Format-NameList -Names $ss -Max $Max)) }   # the count first: a cell cut short still says how many
    if ($Account.Every) { $parts += 'every other server' }
    return ($parts -join '; ')
}

function Remove-SavedAccount {
    # Takes an account out of the list - its name, what it was for, its password - and saves the list.  The log says
    # what it was for, so that can be given to another account.  $true when there was one.
    param([string]$Name)
    Sync-SavedAccounts
    $a = Get-SavedAccount -Name $Name
    if (-not $a) { return $false }
    $script:Accounts = @($script:Accounts | Where-Object { $_ -and [string]$_.Id -ne [string]$a.Id })
    Reset-AccountIndex
    Clear-AccountTried -Key $a.Id
    $null = Save-AccountsList
    $for = Get-AccountTargetText -Account $a -Max 12
    Write-PatchLog ("Account removed from the list by {0}: {1}{2}" -f "$env:USERDOMAIN\$env:USERNAME", $a.Name, $(if ($for) { ', which was for ' + $for } else { '' })) 'INFO'
    return $true
}

function Clear-PatcherCredential {
    # Forgets every password this window holds, and how the first logons went.  The list keeps its names and what each
    # is for: the next check that needs one asks for its password again.
    $had = @($script:Accounts | Where-Object { $_ -and $_.Credential } | ForEach-Object { [string]$_.Name })
    foreach ($a in @($script:Accounts)) { if ($a) { $a.Credential = $null } }
    $script:AccountTried = @{}
    Reset-AccountIndex
    if ($had.Count -gt 0) { Write-PatchLog ("Passwords forgotten by {0}: {1} - the list keeps the names; the next check that needs one asks for it" -f "$env:USERDOMAIN\$env:USERNAME", ($had -join ', ')) 'INFO'; return }
    Write-PatchLog 'Passwords forgotten - none was held' 'INFO'
}

function Test-AccountsHeld {
    # Does this window hold the password of an account in memory?
    return [bool](@($script:Accounts | Where-Object { $_ -and $_.Credential }).Count -gt 0)
}

function Get-AccountListedServers {
    # The servers of the group files that are asked over WinRM: not this computer (its checks run here) and none marked
    # winrm: no (never called)
    $all = @(); foreach ($g in @($script:Groups)) { if ($g) { $all += @($g.Servers) } }
    return @(Get-UniqueNames $all | Where-Object { $_ -and -not (Test-RemoteDisabled -Name $_) -and -not (Test-ThisComputer -Name $_) })
}

function Get-AccountRows {
    # The accounts of the Accounts window: every account of the list in its order, then - while no account is for every
    # other server - the current login.  Objects: Key ('' = the current login), Account, For, Servers (how many servers
    # of the group files it asks), Password ('entered' / 'not entered'; '' for the login), Logon.
    Sync-SavedAccounts
    $count = @{}
    foreach ($s in @(Get-AccountListedServers)) { $k = [string](Get-ServerAccount -ComputerName $s).Key; $count[$k] = 1 + [int]$count[$k] }
    $rows = @()
    foreach ($a in @($script:Accounts)) {
        if (-not $a) { continue }
        $logon = ''
        if ($a.Credential) {
            $t = Get-AccountTried -Key $a.Id
            $logon = 'not tried yet'
            if ($t -and $t.State -eq 'worked') { $logon = ('worked on {0} at {1}' -f $t.Server, ([datetime]$t.When).ToString('HH:mm')) }
            elseif ($t) { $logon = ('REFUSED by {0} at {1}' -f $t.Server, ([datetime]$t.When).ToString('HH:mm')) }
        }
        $rows += [pscustomobject]@{ Key = [string]$a.Id; Account = [string]$a.Name; For = (Get-AccountTargetText -Account $a); Servers = [int]$count[[string]$a.Id]; Password = $(if ($a.Credential) { 'entered' } else { 'not entered' }); Logon = $logon }
    }
    if (-not (Get-AccountIndex).Every) {
        $rows += [pscustomobject]@{ Key = ''; Account = ('{0}\{1} (current login)' -f $env:USERDOMAIN, $env:USERNAME); For = $(if ($rows.Count -gt 0) { 'every other server' } else { 'every server' }); Servers = [int]$count['']; Password = ''; Logon = '' }
    }
    return $rows
}

function Get-AccountGroupRows {
    # The group files of the Accounts window: how many servers each lists, the accounts they are asked with - how many
    # each, most first - and the servers that wait: their account refused, or its password not entered in this window,
    # by how many and the first few names.  No other server is named.  Objects: Group, Servers, 'Connect as', Waiting.
    $rows = @()
    foreach ($g in @($script:Groups)) {
        if (-not $g -or -not [string]$g.File) { continue }   # the spoke's "This computer" is no group file
        $by = @{}; $need = [ordered]@{}; $refused = [ordered]@{}
        $servers = @($g.Servers)
        foreach ($s in $servers) {
            $label = 'current login'
            if (Test-RemoteDisabled -Name $s) { $label = 'winrm: no' }
            elseif (-not (Test-ThisComputer -Name $s)) {
                $a = Get-ServerAccount -ComputerName $s
                if ($a.Key) {
                    $label = [string]$a.Name
                    $t = $null; if (-not $a.Need) { $t = Get-AccountTried -Key $a.Key }
                    if ($a.Need) { if (-not $need.Contains($label)) { $need[$label] = @() }; $need[$label] += $s }
                    elseif ($t -and $t.State -eq 'refused') { $why = ('{0} refused by {1}' -f $label, $t.Server); if (-not $refused.Contains($why)) { $refused[$why] = @() }; $refused[$why] += $s }
                }
            }
            $by[$label] = 1 + [int]$by[$label]
        }
        $connect = @($by.Keys | Sort-Object @{ Expression = { $by[$_] }; Descending = $true }, @{ Expression = { $_ } } | ForEach-Object { '{0} ({1})' -f $_, $by[$_] }) -join ', '
        # the servers that wait: one by its name, more by how many first - a cell cut short still says how many
        $which = { param([string[]]$List) $n = @($List); if ($n.Count -eq 1) { return [string]$n[0] }; return ('{0} servers: {1}' -f $n.Count, (Format-NameList -Names $n -Max 3)) }
        $wait = @()
        foreach ($k in @($refused.Keys)) { $wait += ('{0} - {1}' -f $k, (& $which -List @($refused[$k]))) }
        foreach ($k in @($need.Keys)) { $wait += ('{0} password not entered - {1}' -f $k, (& $which -List @($need[$k]))) }
        $rows += [pscustomobject]@{ Group = [string]$g.Name; Servers = $servers.Count; 'Connect as' = $connect; Waiting = ($wait -join '; ') }
    }
    return $rows
}

# ---------------------------------------------------------------------
#  THE FIRST LOGON (ACCOUNTS, above)
# ---------------------------------------------------------------------
function Get-AccountTried {
    # How the first logon of an account went in this window: @{ State; Server; Reason; When }, or $null
    param([string]$Key)
    if (-not $Key -or -not $script:AccountTried -or -not $script:AccountTried.ContainsKey($Key)) { return $null }
    return $script:AccountTried[$Key]
}

function Clear-AccountTried {
    param([string]$Key)
    if ($Key -and $script:AccountTried) { $script:AccountTried.Remove($Key) }
}

function Test-AccountRefused {
    # WinRM's words for a logon that was refused: a wrong password, an account locked, disabled or with an expired
    # password, or one that is not an administrator on the server - the words do not tell these apart
    param([string]$Reason)
    return [bool]($Reason -match 'Access is denied|user name or password is incorrect|logon attempt failed|logon failure|unknown user name or bad password|account (is )?(currently )?(locked|disabled)|password (has )?expired|password must be changed')
}

function Get-AccountRefusedText {
    # Why a server is not asked: its account was refused in this window.  -Plain leaves out why the server takes it: a
    # line of the log about several servers, which may take it for different reasons.
    param($Account, $Tried, [switch]$Plain)
    $user = $(if ($Account.Credential) { [string]$Account.Credential.UserName } else { [string]$Account.Need })
    $from = $(if ($Plain) { '' } else { ' ({0})' -f (Get-AccountScopeWords -Account $Account) })
    return ("not asked - {0}{1} was refused by {2} at {3}: a wrong password, or not an administrator there. It is used no more in this window; enter its password again (Accounts...)" -f $user, $from, $Tried.Server, ([datetime]$Tried.When).ToString('HH:mm'))
}

function Get-AccountNotEnteredText {
    # Why a server is not asked: the password of its account has not been entered in this window
    param($Account)
    return ("not asked - {0} ({1}) has no password entered in this window; the next check asks for it" -f $Account.Need, (Get-AccountScopeWords -Account $Account))
}

function Register-AccountOutcome {
    # What a call showed about the account a server is asked with (nothing for the current login): it worked there, or
    # that server refused it.  A refusal counts only while the account has not worked anywhere in this window - once it
    # has, its password is right and a refusal is about that one server.  Said once in the log when an account is refused.
    param([string]$ComputerName, [string]$Reason = '', [switch]$Worked)
    $a = Get-ServerAccount -ComputerName $ComputerName
    if (-not $a.Key -or -not $a.Credential) { return }
    $was = Get-AccountTried -Key $a.Key
    if ($Worked) {
        if (-not $was -or $was.State -ne 'worked') { $script:AccountTried[$a.Key] = [pscustomobject]@{ State = 'worked'; Server = $ComputerName; Reason = ''; When = (Get-Date) } }
        return
    }
    if ($was -or -not (Test-AccountRefused -Reason $Reason)) { return }
    $script:AccountTried[$a.Key] = [pscustomobject]@{ State = 'refused'; Server = $ComputerName; Reason = $Reason; When = (Get-Date) }
    if (@($script:AccountRefusedBy[$a.Key]) -notcontains $ComputerName) { $script:AccountRefusedBy[$a.Key] = @(@($script:AccountRefusedBy[$a.Key] | Where-Object { $_ }) + $ComputerName) }
    Write-PatchLog ("{0} ({1}) was refused by {2}: {3} - a wrong password, or not an administrator there. It is used no more in this window, so a wrong password cannot lock it out; enter its password again (Accounts...)" -f $a.Credential.UserName, (Get-AccountScopeWords -Account $a), $ComputerName, $Reason) 'WARN'
}

function Register-AccountRefusal {
    # A logon of an account of the list that was no call to a server - the read of a directory with it (Find hosts,
    # 94-Networks-Hosts.ps1) - was refused.  Kept like a refused first logon, while the account has not been tried in this
    # window: it is used no more until its password is entered again, so a wrong password costs one failed logon.  -By:
    # who refused it, in words.  A logon that works there says nothing about the servers: the account's first logon on a
    # server is still tried.  Returns $true when the account is refused now.
    param($Account, [string]$By, [string]$Reason = '')
    if (-not $Account -or -not $Account.Credential -or (Get-AccountTried -Key ([string]$Account.Id)) -or -not (Test-AccountRefused -Reason $Reason)) { return $false }
    $script:AccountTried[[string]$Account.Id] = [pscustomobject]@{ State = 'refused'; Server = $By; Reason = $Reason; When = (Get-Date) }
    Write-PatchLog ("{0} was refused by {1}: {2} - a wrong password, most likely. It is used no more in this window, so a wrong password cannot lock it out; enter its password again (Accounts...)" -f $Account.Credential.UserName, $By, $Reason) 'WARN'
    return $true
}

function Test-ServerAnsweredLast {
    # Did the server answer its last status check?  Such a server takes the first logon of an account.
    param([string]$Name)
    $r = $null
    if ($script:Results -and $script:Results.ContainsKey('Status')) { $r = $script:Results['Status'][$Name] }
    return [bool]($r -and $r.Reachable -and -not (Get-ResultFailure $r))
}

function Get-AccountLogonOrder {
    # The order in which the servers of an account take its first logon: those that answered their last status check
    # first, and a server that refused the account in this window last.
    param([string[]]$Servers, [string]$Key)
    $refusedBy = @($script:AccountRefusedBy[[string]$Key] | Where-Object { $_ })
    $fresh = @($Servers | Where-Object { $refusedBy -notcontains $_ })
    $again = @($Servers | Where-Object { $refusedBy -contains $_ })
    return @(@($fresh | Where-Object { Test-ServerAnsweredLast -Name $_ }) + @($fresh | Where-Object { -not (Test-ServerAnsweredLast -Name $_) }) + $again)
}

function Test-ServerPortsOpen {
    # Which of these servers take a connection on the WinRM port: one TCP connection each, so many at a time, closed
    # at once - nothing is sent and no logon is tried.  Returns the name -> @{ Open; Reason }.
    param([string[]]$ComputerName = @(), [int]$TimeoutMs = 3000, [int]$Batch = 64)
    $out = @{}
    $names = @($ComputerName | Where-Object { $_ })
    $port = [int]$script:Config.WinRMPort
    for ($at = 0; $at -lt $names.Count; $at += $Batch) {
        $work = @(foreach ($n in @($names[$at..([Math]::Min($at + $Batch, $names.Count) - 1)])) {
            $w = @{ Name = [string]$n; Client = $null; Task = $null; Why = '' }
            try { $w.Client = New-Object System.Net.Sockets.TcpClient; $w.Task = $w.Client.ConnectAsync([string]$n, $port) } catch { $w.Why = (Get-ShortError $_) }
            $w
        })
        $watch = [System.Diagnostics.Stopwatch]::StartNew()
        while ($watch.ElapsedMilliseconds -lt $TimeoutMs -and @($work | Where-Object { $_.Task -and -not $_.Task.IsCompleted }).Count -gt 0) { Start-Sleep -Milliseconds 40 }
        foreach ($w in $work) {
            $open = $false; $why = [string]$w.Why
            if ($w.Task) {
                if (-not $w.Task.IsCompleted) { $why = ('no answer within {0} s' -f [int][Math]::Ceiling($TimeoutMs / 1000)) }
                elseif ($w.Task.IsFaulted) { $x = $w.Task.Exception; while ($x.InnerException) { $x = $x.InnerException }; $why = [string]$x.Message }
                else { try { $open = [bool]$w.Client.Connected } catch { }; if (-not $open) { $why = 'the connection was not made' } }
            }
            try { if ($w.Client) { $w.Client.Close() } } catch { }
            $out[$w.Name] = @{ Open = $open; Reason = $why }
        }
    }
    return $out
}

function Test-ServerAccount {
    # THE FIRST LOGON of an account: one call to one server, with the account that server is asked with, that reads only
    # the server's name.  Returns @{ Outcome ('worked', 'refused', 'no answer'); Server; Reason }; the outcome is kept
    # (Register-AccountOutcome).  The operator may stop waiting.
    param([string]$ComputerName, [int]$TimeoutSec = 60)
    $who = Get-ServerAccountText -ComputerName $ComputerName
    $conn = Get-ConnectionArgs -ComputerName $ComputerName
    Write-PatchLog ("Invoke-Command -ComputerName {0} {1} -AsJob  (the first logon of {2}: only the server's name is read, before its other servers are asked)" -f $ComputerName, (Get-WinRMCallText), $who) 'CMD'
    $outcome = 'no answer'; $reason = 'no answer'; $job = $null
    try {
        $job = Invoke-Command -ComputerName $ComputerName @conn -ScriptBlock { [pscustomobject]@{ Computer = $env:COMPUTERNAME } } -AsJob -ErrorAction SilentlyContinue
        Wait-PatcherJob -Job $job -Activity ('{0}: the first logon of {1}' -f $ComputerName, $who) -TimeoutSec $TimeoutSec -Stoppable
        foreach ($child in @($job.ChildJobs)) {
            $errs = @(); $o = Receive-Job -Job $child -ErrorAction SilentlyContinue -ErrorVariable errs
            if (@($o | Where-Object { $_ -is [psobject] -and $_.PSObject.Properties['Computer'] }).Count -gt 0) { $outcome = 'worked'; $reason = '' }
            elseif (@($errs).Count -gt 0) { $reason = Get-ShortError $errs[0] }
            elseif ($child.JobStateInfo.Reason) { $reason = Get-ShortError $child.JobStateInfo.Reason }
            elseif ([string]$child.State -eq 'Stopped') { $reason = $(if ($script:Gui -and $script:Gui['WaitStopped']) { 'given up: the operator stopped waiting' } else { ('no answer within {0} s' -f $TimeoutSec) }) }
        }
    } catch { $reason = Get-ShortError $_ } finally { if ($job) { Remove-Job -Job $job -Force -ErrorAction SilentlyContinue } }
    if ($outcome -ne 'worked' -and (Test-AccountRefused -Reason $reason)) { $outcome = 'refused' }
    if ($outcome -eq 'worked') { Register-AccountOutcome -ComputerName $ComputerName -Worked; Write-PatchLog ("{0}: the first logon of {1} worked - its other servers are asked with it" -f $ComputerName, $who) 'OK' }
    elseif ($outcome -eq 'refused') { Register-AccountOutcome -ComputerName $ComputerName -Reason $reason }
    else { Write-PatchLog ("{0}: the first logon of {1} got no answer ({2})" -f $ComputerName, $who, $reason) 'WARN' }
    return [pscustomobject]@{ Outcome = $outcome; Server = $ComputerName; Reason = $reason }
}

function Confirm-ServerAccount {
    # Before a call to servers that take one account (a part of Split-ServersByCredential): which of them are asked.
    #   * an account whose password has not been entered in this window: asked for now, once for all of them - not on
    #     the second attempt of a run, not while another action runs, not from a check that runs by itself
    #   * an account refused in this window: none of them is asked
    #   * an account not yet tried: its first logon (Test-ServerAccount) on one server at a time, in the order of
    #     Get-AccountLogonOrder, until one says it worked - then all are asked - or refuses it - then none of the others
    #     is.  A server whose WinRM port takes no connection is sent no logon.  No verdict from any of them: none is
    #     asked with it, and each says what it answered
    # Returns @{ Ask (names); NotAsked (objects: Server, Reason) }.  The servers of one part share the account, but each
    # may take it for a reason of its own (assigned to it, to its domain, to its group file): each reason is in its own
    # server's words.
    param([string[]]$Servers, [string]$Name = 'Check', [switch]$NoPrompt)
    $all = @($Servers)
    if ($all.Count -eq 0) { return @{ Ask = @(); NotAsked = @() } }
    $notAsked = {
        param([string[]]$Names, [string]$Why)   # 'need', 'refused', or the reason itself
        @(foreach ($n in @($Names)) {
            $own = Get-ServerAccount -ComputerName $n
            $text = $Why
            if ($Why -eq 'need') { $text = Get-AccountNotEnteredText -Account $own } elseif ($Why -eq 'refused') { $text = Get-AccountRefusedText -Account $own -Tried (Get-AccountTried -Key $own.Key) }
            [pscustomobject]@{ Server = [string]$n; Reason = [string]$text }
        })
    }
    $a = Get-ServerAccount -ComputerName $all[0]
    if ($a.Need) {
        $held = ''
        if ($NoPrompt) { $held = 'the second attempt of a run' }
        elseif ($script:Gui -and $script:Gui['NestedBusy']) { $held = ("a check while '{0}' is running" -f $script:Gui['BusyName']) }
        elseif ($script:NoCredentialPrompt) { $held = 'a check that runs by itself' }
        if ($held) { Write-PatchLog ("{0}: no password prompt for {1} from {2} - {3} not asked" -f $Name, $a.Need, $held, ($all -join ', ')) 'WARN' }
        elseif (Get-PatcherCredential -Account $a.Need -Reason ('the password of {0}, for {1}' -f $a.Need, (Format-NameList -Names $all -Max 5))) { $a = Get-ServerAccount -ComputerName $all[0] }
        if ($a.Need) { return @{ Ask = @(); NotAsked = @(& $notAsked $all 'need') } }
    }
    if (-not $a.Credential) { return @{ Ask = $all; NotAsked = @() } }   # the current login: nothing to try first
    $tried = Get-AccountTried -Key $a.Key
    if ($tried -and $tried.State -eq 'worked') { return @{ Ask = $all; NotAsked = @() } }
    if ($tried -and $tried.State -eq 'refused') {
        Write-PatchLog ("{0}: {1} {2}" -f $Name, ($all -join ', '), (Get-AccountRefusedText -Account $a -Tried $tried -Plain)) 'WARN'
        return @{ Ask = @(); NotAsked = @(& $notAsked $all 'refused') }
    }
    $order = @(Get-AccountLogonOrder -Servers $all -Key $a.Key)
    $who = Get-ServerAccountText -ComputerName $all[0]
    Set-GuiStatus ('{0}: the first logon of {1} - looking for a server that answers' -f $Name, $who)
    $ports = Test-ServerPortsOpen -ComputerName $order
    $quiet = @(); $logons = 0   # the servers that gave no verdict, each with what it answered
    foreach ($s in $order) {
        $port = $ports[[string]$s]
        if (-not $port -or -not $port.Open) {
            $quiet += [pscustomobject]@{ Server = [string]$s; Reason = ('not asked - no connection to its WinRM port ({0}): {1}. The first logon of {2} is tried on a server that answers' -f (Get-WinRMPortText), $(if ($port) { $port.Reason } else { 'not tried' }), $who) }
            continue
        }
        $logons++
        $t = Test-ServerAccount -ComputerName $s -TimeoutSec $(if ($logons -le 2) { 60 } else { 20 })
        if ($t.Outcome -eq 'worked') { return @{ Ask = $all; NotAsked = @() } }
        if ($t.Outcome -eq 'refused') {
            $rest = @($all | Where-Object { $_ -ne $s })
            if ($rest.Count -gt 0) { Write-PatchLog ("{0}: {1} not asked with it" -f $Name, ($rest -join ', ')) 'WHY' }
            return @{ Ask = @(); NotAsked = @(@([pscustomobject]@{ Server = [string]$s; Reason = $t.Reason }) + @(& $notAsked $rest 'refused')) }
        }
        if ($script:Gui -and $script:Gui['WaitStopped']) {
            Write-PatchLog ("{0}: {1} not asked - the operator stopped waiting" -f $Name, ($all -join ', ')) 'WHY'
            return @{ Ask = @(); NotAsked = @(& $notAsked $all 'given up: the operator stopped waiting') }
        }
        $quiet += [pscustomobject]@{ Server = [string]$s; Reason = ('not asked - the first logon of {0} got no answer from it: {1}' -f $who, $t.Reason) }
    }
    Write-PatchLog ("{0}: the first logon of {1} got no verdict - {2} of its server(s) took no connection on the WinRM port, {3} gave no answer to the logon. None is asked with it: an account that has not been tried is not sent to several servers at once. Check them again when one answers" -f $Name, $who, ($quiet.Count - $logons), $logons) 'WARN'
    return @{ Ask = @(); NotAsked = $quiet }
}

function Invoke-AccountFirstLogon {
    # The first logon of an account, tried at once (the Accounts window): after its password was entered, or after it was
    # given servers.  One server it asks - the first of Get-AccountLogonOrder - with a short wait.  Nothing when it
    # has no password, asks no server of the group files, or has been tried in this window already.  Returns
    # Test-ServerAccount's answer, or $null.
    param([string]$Name, [int]$TimeoutSec = 20)
    $a = Get-SavedAccount -Name $Name
    if (-not $a -or -not $a.Credential -or (Get-AccountTried -Key $a.Id)) { return $null }
    $mine = @(Get-AccountListedServers | Where-Object { [string](Get-ServerAccount -ComputerName $_).Key -eq [string]$a.Id })
    if ($mine.Count -eq 0) { return $null }
    $first = @(Get-AccountLogonOrder -Servers $mine -Key ([string]$a.Id))[0]
    return (Test-ServerAccount -ComputerName $first -TimeoutSec $TimeoutSec)
}

function Request-DomainAccounts {
    # After a run: the servers Kerberos had no ticket for (Test-KerberosNoTicket).  The log says why, in plain words.
    # A server of a domain outside the forest of this computer, assigned no account by name or by its domain, takes an
    # account of that domain: it is asked for ONCE per domain, in the foreground, and assigned that domain.  Not while
    # another action runs (an install's sessions keep the account its plan was made with), not from a check that runs by
    # itself (nobody is there to answer), not with -NoPrompt (the second attempt of a run).  Any other server gets the
    # plain words only: its name is most likely not the one its computer account carries.
    # Returns the servers to ask again: those of a domain an account was entered for just now.
    param([string[]]$Servers = @(), [string]$Who = 'current login', [switch]$NoPrompt)
    $askAgain = @()
    $byDomain = [ordered]@{}
    foreach ($server in @($Servers)) {
        if (-not $server) { continue }
        $own = Get-ServerAccount -ComputerName $server
        $dns = Get-ServerDnsDomain -ComputerName $server
        if ($own.Scope -in 'server', 'domain') {
            # an account assigned to it or to its domain: the way out is to assign another one there
            $of = $(if ($dns) { $dns } else { 'its domain' })
            $way = $(if ($own.Scope -eq 'server') { 'Assign it an account of {0} (Accounts...)' -f $of } else { 'Assign {0} another account (Accounts...)' -f $own.For })
            Write-PatchLog ("{0}: Kerberos has no ticket for it as {1} either, {2}. {3}, written {4}\user" -f $server, (Get-ServerAccountText -ComputerName $server), (Get-AccountScopeWords -Account $own), $way, $of) 'WHY'
        } elseif ($dns -and (Test-DomainOutsideForest -Domain $dns)) {
            if (-not $byDomain.Contains($dns)) { $byDomain[$dns] = @() }
            $byDomain[$dns] += $server
        } else {
            Write-PatchLog ("{0}: Kerberos has no ticket for it as {1}: no domain that account can ask has a computer of this name. Check that it is the server's own full name - not another name for it - and that its domain is in the forest of this computer or trusted by it" -f $server, $Who) 'WHY'
        }
    }
    foreach ($dns in @($byDomain.Keys)) {
        $those = @($byDomain[$dns])
        Write-PatchLog ("{0}: Kerberos has no ticket for it as {1}. {2} is not in the forest of this computer and Kerberos found no trust that leads to it, so this login cannot be used there, however well the name resolves - it takes an account of {2}. Kerberos then asks a domain controller of {2} itself, found in DNS; nothing is added to TrustedHosts" -f ($those -join ', '), $Who, $dns) 'WHY'
        if ($NoPrompt) { continue }
        if ($script:Gui -and $script:Gui['NestedBusy']) { Write-PatchLog ("{0}: the credential prompt is not offered while '{1}' is running - check these servers again afterwards" -f $dns, $script:Gui['BusyName']) 'WARN'; continue }
        if ($script:NoCredentialPrompt) { Write-PatchLog ("{0}: no credential prompt opens from a check that runs by itself - press Check for these servers" -f $dns) 'WARN'; continue }
        if (Get-PatcherCredential -Domain $dns -Reason ("an account of {0} for {1} - written {0}\user or user@{0}" -f $dns, ($those -join ', '))) { $askAgain += $those }
    }
    return $askAgain
}

function Test-ServerWinRM {
    # The "no authentication" check. Good first step when a server shows as unreachable.
    param([Parameter(Mandatory = $true)][string]$ComputerName)
    if (Test-ThisComputer -Name $ComputerName) { Write-PatchLog "$ComputerName is this computer: the toolkit runs its work here, without a WinRM call to itself - nothing to test" 'OK'; return $true }
    Write-PatchLog "Test-WSMan -ComputerName $ComputerName $(Get-WinRMCallText)" 'CMD'
    try {
        $r = Test-WSMan -ComputerName $ComputerName -Port $script:Config.WinRMPort -UseSSL:(Test-WinRMUseSsl) -ErrorAction Stop
        Write-PatchLog "$ComputerName answers on WinRM (stack $($r.ProductVersion))" 'OK'
        return $true
    } catch {
        Write-PatchLog "$ComputerName did NOT answer on $(Get-WinRMPortText): $(Get-ShortError $_)" 'ERROR'
        return $false
    }
}

function Get-ShortError {
    # The exception message in full, but on ONE line (PowerShell's own multi-line
    # "+ CategoryInfo" noise is left out) so the log stays easy to read and grep.
    param($ErrorRecord)
    $msg = ''
    if ($ErrorRecord -is [System.Management.Automation.ErrorRecord]) { $msg = $ErrorRecord.Exception.Message }
    elseif ($ErrorRecord -is [System.Exception]) { $msg = $ErrorRecord.Message }
    else { $msg = [string]$ErrorRecord }
    $lines = @($msg -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    return ($lines -join ' | ')
}

function Get-ErrorLocation {
    # "file.ps1: line 123" for a caught error: the first line of its script stack trace.
    param($ErrorRecord)
    if ($ErrorRecord.ScriptStackTrace) { return (($ErrorRecord.ScriptStackTrace -split "`r?`n")[0] -replace '^at ', '') }
    return ''
}

function New-UnreachableStatus {
    # Same shape as the remote object so the GUI never trips over a missing property.
    param([string]$ComputerName, [string]$Reason)
    return [pscustomobject]@{
        Computer = $ComputerName; Manufacturer = ''; Model = ''; Caption = ''; Build = ''; LastBoot = $null; UptimeDays = $null
        FreeGB = $null; PendingReboot = $false; RebootReasons = ''; SoftwareRebootPending = $false; SoftwareRebootReasons = ''; RebootAdvised = $false; RebootAdvisedReasons = ''; SoftwareLate = @(); PfroPresent = $false; PfroEntries = @(); PfroCount = 0
        ServicingActive = $false; ServicingReasons = ''; SolidcorePresent = $false; SolidcoreLines = @(); SolidcoreError = ''; TrellixAgentLines = @(); TrellixAgentError = ''; PatchRuns = @(); PatchRunsError = ''; PatchResults = @(); StagedFiles = @()
        HotFixIDs = @(); HotFixLines = @(); HistoryInstalledKBs = @(); HistoryLines = @(); HistoryCount = 0; HistoryError = ''
        LastHotFix = ''; PSVersion = ''
        Reachable = $false; Error = $Reason; Checked = (Get-Date)
    }
}

function Wait-PatcherJob {
    # Waits for a job while keeping the GUI alive (DoEvents) and the status bar ticking.
    # "Finished" means Completed / Failed / Stopped / Disconnected - NotStarted, Blocked and
    # Suspending (robust-connection retries after a network blip) are still "in progress".
    # -Stoppable (read-only collectors only): the "Stop waiting" button on the status bar gives up on the servers that
    # have not answered, and each server has its own budget: one that has not answered $SilentAfterSec after its turn
    # began (a throttled child starts later than the first wave) is given up on its own while the others carry on - a
    # wedged WMI call, a half-dead server or an account that never gets an answer must not hold a 35-server check for
    # ten minutes (field test 2026-11).  Without -Stoppable only the time limit ends the wait.
    param($Job, [string]$Activity = 'Working', [int]$TimeoutSec = 3600, [switch]$Stoppable, [int]$SilentAfterSec = 0)
    $finished = @('Completed', 'Failed', 'Stopped', 'Disconnected')
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $button = $null; $lent = $null
    if ($null -eq $script:Gui) { $script:Gui = @{} }   # functions-only use (no window): the flags below still need a table
    $script:Gui['WaitStopped'] = $false   # this wait's own "Stop waiting" (Invoke-Collector reads it for the reason text)
    if ($Stoppable -and $script:Gui['StopButton']) {
        $button = $script:Gui['StopButton']
        # an install watch (Watch-PatchRuns) may own the button as "Let the servers go": a read-only check running alongside
        # borrows it and hands it back as it was - neither hidden, nor with this check's stop turned into "let them go" (R6-00)
        if ($script:Gui['StopOwner']) { $lent = @{ Text = $button.Text; Tip = $button.ToolTipText; Enabled = $button.Enabled; Stop = [bool]$script:Gui['StopRequested'] } }
        $script:Gui['StopRequested'] = $false; $button.Enabled = $true; $button.Text = 'Stop waiting'; $button.ToolTipText = 'Stop waiting for the servers that have not answered (read-only)'; $button.Visible = $true
    }
    $turnBegan = @{}   # child job -> seconds on the watch when it was first seen running (NotStarted = still queued for a slot)
    try {
        while ($finished -notcontains $Job.State -and $watch.Elapsed.TotalSeconds -lt $TimeoutSec) {
            $open = @($Job.ChildJobs | Where-Object { $finished -notcontains $_.State })
            Set-GuiStatus ('{0} ... {1}s{2}' -f $Activity, [int]$watch.Elapsed.TotalSeconds, $(if ($Stoppable -and $open.Count -gt 0 -and $open.Count -lt @($Job.ChildJobs).Count) { ' - waiting for ' + $open.Count } else { '' }))
            if ($Stoppable -and $script:Gui['StopRequested']) {
                $script:Gui['WaitStopped'] = $true
                Write-PatchLog ("{0}: stopped by {1} - {2} server(s) had not answered: {3}" -f $Activity, (Get-OperatorIdentity), $open.Count, (@($open | ForEach-Object { $_.Location }) -join ', ')) 'WARN'
                foreach ($c in $open) { Stop-Job -Job $c -ErrorAction SilentlyContinue }
                break
            }
            if ($Stoppable -and $SilentAfterSec -gt 0) {
                $now = $watch.Elapsed.TotalSeconds
                $late = @()
                foreach ($c in $open) {
                    if ($c.State -eq 'NotStarted') { continue }
                    $key = [string]$c.InstanceId
                    if (-not $turnBegan.ContainsKey($key)) { $turnBegan[$key] = $now; continue }
                    if ($now - $turnBegan[$key] -ge $SilentAfterSec) { $late += $c }
                }
                if ($late.Count -gt 0) {
                    Write-PatchLog ("{0}: {1} server(s) have not answered {2} s after their turn began - giving up on them, the others carry on: {3}" -f $Activity, $late.Count, $SilentAfterSec, (@($late | ForEach-Object { $_.Location }) -join ', ')) 'WARN'
                    foreach ($c in $late) { Stop-Job -Job $c -ErrorAction SilentlyContinue }
                }
            }
            Start-Sleep -Milliseconds 300
        }
    } finally {
        if ($button) {
            if ($lent) { $button.Text = $lent.Text; $button.ToolTipText = $lent.Tip; $button.Enabled = $lent.Enabled; $script:Gui['StopRequested'] = $lent.Stop }
            else { $button.Visible = $false }
        }
    }
    if ($finished -notcontains $Job.State) {
        Write-PatchLog "$Activity timed out after $TimeoutSec s - stopping the job" 'ERROR'
        Stop-Job -Job $Job
    }
}

function Set-GuiStatus {
    # Updates the status bar text if the GUI exists; harmless from the console.
    param([string]$Text)
    $label = $script:Gui['StatusLabel']
    if ($label -and -not $label.IsDisposed) {   # a window closed under a running step (functions-only use after the GUI): nothing to update
        $label.Text = $Text
        [System.Windows.Forms.Application]::DoEvents()
    }
}

function Set-GuiProgress {
    # Patch-o-meter: -Percent 0..100 shows a real bar, -Marquee goes back to "busy, unknown length".
    param([int]$Percent = -1, [switch]$Marquee)
    $bar = $script:Gui['Progress']
    if (-not $bar -or $bar.IsDisposed) { return }
    if ($Marquee) { $bar.Style = 'Marquee'; return }
    $bar.Style = 'Continuous'
    if ($Percent -lt 0) { $Percent = 0 }
    if ($Percent -gt 100) { $Percent = 100 }
    $bar.Value = $Percent
    [System.Windows.Forms.Application]::DoEvents()
}

function Set-CollectorNotAsked {
    # Servers a check did not get to - "Stop waiting" between the accounts of one check: a row each with the reason,
    # and the good result the table holds for a server is marked with this attempt (Set-ResultFailure), as it is for
    # a server given up on inside one call.  What was not asked is not the answer of this check, and no action takes
    # the older result for one (Get-ActionResult).  A server marked "winrm: no" is never called: nothing changes for it.
    param([Parameter(Mandatory = $true)][string]$Name, [string[]]$Servers = @(), [string]$Reason = '', [scriptblock]$Unreachable)
    if (-not $script:Results.ContainsKey($Name)) { $script:Results[$Name] = @{} }
    $store = $script:Results[$Name]
    $rows = @(); $touched = @()
    foreach ($server in @($Servers | Where-Object { $_ })) {
        if (Test-RemoteDisabled -Name $server) { continue }
        $row = $null
        if ($Unreachable) { try { $row = & $Unreachable $server $Reason } catch { $row = $null } }
        if (-not $row) { $row = [pscustomobject]@{ Computer = $server; Reachable = $false; Error = $Reason; Checked = (Get-Date) } }
        $prev = $store[$server]
        if ($prev -and $prev.Reachable) { Set-ResultFailure -Result $prev -Reason $Reason } else { $store[$server] = $row }
        $rows += $row; $touched += [string]$server
    }
    if ($touched.Count -gt 0) {
        Clear-CheckRowCache -Servers $touched
        if ($Name -notin 'Command', 'LoggedOn', 'HostNames', 'DailyFetch') {
            Set-StateDirty -Server $touched
            if (-not $script:Gui['StateTimer']) { $null = Save-DirtyStates -All }
        }
    }
    return $rows
}

function Invoke-Collector {
    # THE fan-out engine.  Runs one self-contained script block on many servers at once (one child job
    # per server, up to MaxParallel), stores each server's result under $script:Results[$Name][$server]
    # with Reachable / Error / Checked added, and returns the array of results.  Every console uses it:
    # the O/S Patching console through Get-ServerStatus, the Health and Security consoles directly.
    param(
        [Parameter(Mandatory = $true)][string]$Name,              # collector name, e.g. Status, Inventory, Settings
        [Parameter(Mandatory = $true)][scriptblock]$ScriptBlock,  # runs ON the server; must be self contained
        [Parameter(Mandatory = $true)][string[]]$ComputerName,
        [object[]]$ArgumentList = @(),
        [int]$TimeoutSec = 600,
        [scriptblock]$Summary,        # optional: formats the per-server OK log line, receives the result
        [scriptblock]$Unreachable,    # optional: builds the "unreachable" object, receives (name, reason)
        [switch]$NoRetry,             # internal: stops the "prompt for credentials and retry" loop
        [int]$SilentAfterSec = -1,    # internal (the retry): the first call's per-server silence budget; -1 = worked out below
        [switch]$NoStop               # a command that may change a server: no "Stop waiting" button and no giving up on a server
    )                                 # that is slower than the others - only the time limit ends it (and says it may have run)
    $names = @(Get-UniqueNames $ComputerName)
    if ($names.Count -eq 0) { return @() }
    # Servers that take different accounts (ACCOUNTS, above) are asked one account after the other: one call carries one
    # account, so each part is this function again for its own servers.  Stop waiting ends them all.
    $parts = @(Split-ServersByCredential -ComputerName $names)
    if ($parts.Count -gt 1) {
        $all = @(); $left = @(); $ran = 0
        if ($script:Gui) { $script:Gui['WaitStopped'] = $false }   # what an earlier wait left behind is not this run's stop
        foreach ($part in $parts) {
            if ($left.Count -gt 0 -or ($ran -gt 0 -and $script:Gui -and $script:Gui['WaitStopped'])) { $left += @($part.Servers); continue }
            $partCall = @{}
            foreach ($bound in @($PSBoundParameters.Keys)) { $partCall[$bound] = $PSBoundParameters[$bound] }
            $partCall['ComputerName'] = @($part.Servers)
            $all += @(Invoke-Collector @partCall)
            $ran++
        }
        if ($left.Count -gt 0) {
            Write-PatchLog ("{0}: {1} not asked - the operator stopped waiting" -f $Name, ($left -join ', ')) 'WHY'
            $all += @(Set-CollectorNotAsked -Name $Name -Servers $left -Reason 'given up: the operator stopped waiting' -Unreachable $Unreachable)
        }
        return $all
    }
    if (-not $script:Results.ContainsKey($Name)) { $script:Results[$Name] = @{} }
    $store = $script:Results[$Name]
    # one malformed name makes Invoke-Command refuse the WHOLE batch: such names are reported on their own
    $invalid = @($names | Where-Object { -not (Test-LooksLikeHostname $_) })
    $early = @()
    foreach ($bad in $invalid) {
        $why = 'not a valid host name (letters, digits and inner dashes between single dots)'
        if ($Unreachable) { $r0 = & $Unreachable $bad $why } else { $r0 = [pscustomobject]@{ Computer = $bad; Reachable = $false; Error = $why; Checked = (Get-Date) } }
        $store[$bad] = $r0; $early += $r0
        Write-PatchLog "$bad FAILED ($Name): $why" 'ERROR'
    }
    $names = @($names | Where-Object { Test-LooksLikeHostname $_ })
    if ($names.Count -eq 0) { return $early }
    # a server marked "winrm: no" in its group file is never called: its results come from its own self-check (14-State.ps1)
    # and stay in the table as they are
    $offline = @($names | Where-Object { Test-RemoteDisabled -Name $_ })
    if ($offline.Count -gt 0) {
        Write-PatchLog ("{0}: {1} not called - marked 'winrm: no' in the group file; the results shown come from its own self-check (Import results)" -f $Name, ($offline -join ', ')) 'WHY'
        $names = @($names | Where-Object { $offline -notcontains $_ })
        if ($names.Count -eq 0) { return $early }
    }

    $who = Get-ServerAccountText -ComputerName $names[0]   # every name left takes the same account (the parts above)
    $ownAccount = [bool](Get-ServerCredential -ComputerName $names[0])

    # A read-only action running alongside an install keeps its hands off the servers being installed on.
    if ($script:Gui['NestedBusy'] -and $script:InstallTargets) {
        $targetLabels = @($script:InstallTargets | ForEach-Object { Get-ServerLabel ([string]$_) })
        $skip = @($names | Where-Object { $targetLabels -contains (Get-ServerLabel $_) })   # SRV01 and srv01.corp.local are one box
        if ($skip.Count -gt 0) {
            Write-PatchLog ("{0}: skipping {1} - an install is running there; collect again when it has finished" -f $Name, ($skip -join ', ')) 'WHY'
            $names = @($names | Where-Object { $skip -notcontains $_ })
            if ($names.Count -eq 0) { return $early }
        }
    }
    # The toolkit PC itself in the list (Test-ThisComputer): the same script block runs HERE, as a local background job -
    # no WinRM call to itself, so this PC needs no listener and no loopback rights (field test 2026-11: the server that
    # runs the toolkit is patched too).  Every other name fans out over WinRM as before.
    $asked = @($names)
    $localNames = @($names | Where-Object { Test-ThisComputer -Name $_ })
    $names = @($names | Where-Object { $localNames -notcontains $_ })
    # the account of the servers this call goes to (one per call - the parts above): an account whose password has not
    # been entered in this window has it asked for, an account refused in this window is not used, one not yet tried
    # logs on to one server first (Confirm-ServerAccount).  The toolkit PC itself runs its part here, without an account.
    $notAsked = @()
    if ($names.Count -gt 0) {
        $guard = Confirm-ServerAccount -Servers $names -Name $Name -NoPrompt:$NoRetry
        $names = @($guard.Ask); $notAsked = @($guard.NotAsked)
        if ($names.Count -gt 0) { $who = Get-ServerAccountText -ComputerName $names[0]; $ownAccount = [bool](Get-ServerCredential -ComputerName $names[0]) }
    }
    $localJob = $null
    # the job runs with this window's rights: one not started with "Run as administrator" reads this computer without
    # them, and the answer says so (Elevated, read by Get-UnelevatedNote) - over WinRM a server hands an administrator all of them
    $elevatedHere = $true
    if ($localNames.Count -gt 0) {
        $elevatedHere = [bool](Test-ToolkitAdmin)
        Write-PatchLog ("Start-Job  ({0} collector on this computer - {1} - as {2}; no WinRM call to itself)" -f $Name, ($localNames -join ','), (Get-OperatorIdentity)) 'CMD'
        $localCall = @{ ScriptBlock = $ScriptBlock }
        if ($ArgumentList.Count -gt 0) { $localCall['ArgumentList'] = $ArgumentList }
        $localJob = Start-Job @localCall
    }
    # a collector only reads: the operator may stop waiting, and a server that has not answered SilentServerSec (Settings
    # tab) after its turn began is given up on its own, the others carry on (it is reported unreachable with that reason).
    # A collector that asks for a limit of its own (-TimeoutSec: Impact 900 s, Analysis 300 s, a command at CommandTimeoutSec)
    # is given that long per server instead - a slow but working server is not a wedged one (review 2026-11-03)
    $silentSec = $SilentAfterSec
    if ($silentSec -lt 0) {
        $silentSec = [int]$script:Config.SilentServerSec
        if ($PSBoundParameters.ContainsKey('TimeoutSec')) { $silentSec = $TimeoutSec }
    }
    if ($NoStop) { $silentSec = 0 }
    $silentWhy = 'SilentServerSec on the Settings tab'
    if ($silentSec -ne [int]$script:Config.SilentServerSec) { $silentWhy = "the $Name collector's own limit" }
    $job = $null
    if ($names.Count -gt 0) {
        $conn = Get-ConnectionArgs -ComputerName $names[0]
        Write-PatchLog ("Invoke-Command -ComputerName {0} {1} -AsJob  ({2} collector, as {3})" -f ($names -join ','), (Get-WinRMCallText), $Name, $who) 'CMD'
        $call = @{
            ComputerName  = $names
            ScriptBlock   = $ScriptBlock
            ThrottleLimit = $script:Config.MaxParallel
            AsJob         = $true
            ErrorAction   = 'SilentlyContinue'
        }
        if ($ArgumentList.Count -gt 0) { $call['ArgumentList'] = $ArgumentList }
        $job = Invoke-Command @call @conn
        # one limit covers the whole fan-out: with more servers than MaxParallel the later ones wait for a free slot, so
        # the limit grows with the number of waves (an upper bound, not an expected time)
        $waves = [math]::Max(1, [math]::Ceiling($names.Count / [double][math]::Max(1, $script:Config.MaxParallel)))
        $TimeoutSec = [int]($TimeoutSec * $waves)
        Wait-PatcherJob -Job $job -Activity ("{0}: {1} server(s)" -f $Name, $names.Count) -TimeoutSec $TimeoutSec -Stoppable:(-not $NoStop) -SilentAfterSec $silentSec
    }
    if ($localJob) { Wait-PatcherJob -Job $localJob -Activity ("{0}: this computer" -f $Name) -TimeoutSec $TimeoutSec -Stoppable:(-not $NoStop) -SilentAfterSec $silentSec }

    # every answer under the name it was asked by: a remote child by its Location, the local job once per alias of this
    # computer in the list (localhost and the name are one box: one run, a row for each)
    $answers = @()
    if ($job) { foreach ($child in $job.ChildJobs) { $errs = @(); $o = Receive-Job -Job $child -ErrorAction SilentlyContinue -ErrorVariable errs; $answers += [pscustomobject]@{ Child = $child; Server = [string]$child.Location; Out = $o; Errors = @($errs); Local = $false; NotAsked = $false; Reason = '' } } }
    if ($localJob) { $child = $localJob.ChildJobs[0]; $errs = @(); $o = Receive-Job -Job $child -ErrorAction SilentlyContinue -ErrorVariable errs; foreach ($alias in $localNames) { $answers += [pscustomobject]@{ Child = $child; Server = $alias; Out = $o; Errors = @($errs); Local = $true; NotAsked = $false; Reason = '' } } }
    # the servers Confirm-ServerAccount kept back: a row each, with the reason (the log has said it once for them all)
    foreach ($na in @($notAsked)) { $answers += [pscustomobject]@{ Child = $null; Server = [string]$na.Server; Out = $null; Errors = @(); Local = $false; NotAsked = $true; Reason = [string]$na.Reason } }
    $results = @($early)
    $denied  = @()
    $noTicket = @()   # Kerberos had no ticket for these (Test-KerberosNoTicket)
    $workedOn = @(); $refusedBy = @()   # what this call showed about its account (THE FIRST LOGON, above)
    $keep = $null   # what goes into the table for a server: its fresh result, or the good result it had when this attempt failed
    try {   # whatever a summary or unreachable block throws, the jobs are removed and every answer read so far is kept
        foreach ($answer in $answers) {
            $child = $answer.Child; $server = $answer.Server; $out = $answer.Out; $jobErrors = @($answer.Errors)
            $result = $null
            # Only a real result object counts (every Remote*Script returns one with a Computer property);
            # a stray string in the output stream must never be mistaken for the result.
            $objects = @($out | Where-Object { $_ -is [psobject] -and $_.PSObject.Properties['Computer'] })
            if ($objects.Count -gt 0) {
                $result = $objects[-1]
                $result | Add-Member -NotePropertyName Reachable -NotePropertyValue $true  -Force
                $result | Add-Member -NotePropertyName Error     -NotePropertyValue ''     -Force
                $result | Add-Member -NotePropertyName Checked   -NotePropertyValue (Get-Date) -Force
                if ($answer.Local) { $result | Add-Member -NotePropertyName Elevated -NotePropertyValue $elevatedHere -Force } else { $workedOn += $server }
                $sumText = ''
                if ($Summary) { try { $sumText = [string](& $Summary $result) } catch { $sumText = ('collected (the summary line failed: {0})' -f (Get-ShortError $_)) } } else { $sumText = "$Name collected" }
                Write-PatchLog ("{0}: {1}" -f $server, $sumText) 'OK'
            } else {
                $reason = 'no data returned'
                if ($answer.NotAsked) { $reason = [string]$answer.Reason }
                elseif ($jobErrors.Count -gt 0) { $reason = Get-ShortError $jobErrors[0] }
                elseif ($child.State -eq 'Stopped') { $reason = $(if ($script:Gui['WaitStopped']) { 'given up: the operator stopped waiting' } elseif ($silentSec -gt 0) { "no answer within $silentSec s of its turn - given up ($silentWhy; the server is down, wedged, or the account gets no answer from it)" } else { "no answer within $TimeoutSec s - given up" }) }
                elseif ($child.JobStateInfo.Reason) { $reason = Get-ShortError $child.JobStateInfo.Reason }
                elseif ($out) { $first = ([string]($out | Select-Object -First 1)) -replace '\s+', ' '; $reason = 'unexpected output instead of a result object: ' + $first.Substring(0, [Math]::Min(80, $first.Length)) }
                if ($Unreachable) { try { $result = & $Unreachable $server $reason } catch { $result = $null } }
                if (-not $result) { $result = [pscustomobject]@{ Computer = $server; Reachable = $false; Error = $reason; Checked = (Get-Date) } }
                # out of time, not stopped by the operator: the Commands console tells the operator a command that long needs its own console
                if ($child.State -eq 'Stopped' -and -not $script:Gui['WaitStopped']) { $result | Add-Member -NotePropertyName TimedOut -NotePropertyValue $true -Force }
                if (-not $answer.NotAsked) {
                    if ($reason -match 'Access is denied') { $denied += $server }
                    elseif (-not $answer.Local -and (Test-KerberosNoTicket -Reason $reason)) { $noTicket += $server }
                    if (-not $answer.Local -and (Test-AccountRefused -Reason $reason)) { $refusedBy += [pscustomobject]@{ Server = $server; Reason = $reason } }
                    Write-PatchLog "$server FAILED ($Name): $reason" 'ERROR'
                }
                # the table keeps the last good result, marked with this failed attempt (14-State.ps1: the grids paint what the
                # server last said, with its age, and say the latest attempt failed); this run's own answer stays the failure
                $prev = $store[$server]
                if ($prev -and $prev.Reachable) {
                    Set-ResultFailure -Result $prev -Reason $reason
                    Write-PatchLog ("{0}: the {1} result of {2} stays in the window until a check succeeds" -f $server, $Name, (Format-LastChecked $prev.Checked)) 'WHY'
                    $keep = $prev
                }
            }
            if ($null -eq $keep) { $keep = $result }
            $store[$server] = $keep
            $results += $result
            $keep = $null
        }
    } finally { foreach ($j in @($job, $localJob)) { if ($j) { Remove-Job -Job $j -Force -ErrorAction SilentlyContinue } } }
    Clear-CheckRowCache -Servers @($store.Keys | Where-Object { $asked -contains $_ })   # only these servers' rows are stale now
    # the results of this run go to state\servers\ (14-State.ps1): the window's timer writes them a few files at a time; with
    # no window they are written now
    if ($Name -notin 'Command', 'LoggedOn', 'HostNames', 'DailyFetch') {   # a command's answer, the people logged on before a reboot, the names a server's DNS gave Find hosts and a daily check's results file on its way in are of the moment: never saved
        Set-StateDirty -Server @($store.Keys | Where-Object { $asked -contains $_ })
        if (-not $script:Gui['StateTimer']) { $null = Save-DirtyStates -All }
    }

    # what this call showed about the account of its servers - it worked on one, or only refusals came back (THE FIRST
    # LOGON, above: a refusal counts while the account has not worked anywhere)
    if ($ownAccount -and $workedOn.Count -gt 0) { Register-AccountOutcome -ComputerName $workedOn[0] -Worked }
    elseif ($ownAccount -and $refusedBy.Count -gt 0) { Register-AccountOutcome -ComputerName $refusedBy[0].Server -Reason $refusedBy[0].Reason }

    # Access denied with the current login?  Ask once (foreground) for an account for THOSE servers, assigned to them by
    # name and to no other, and retry just them - but never from a read-only action running alongside an install: the
    # install's remaining sessions would silently switch to the new account.  Refused with an account of the operator's
    # own: nothing to ask - the log says what to do.
    if ($ownAccount -and $denied.Count -gt 0) {
        Write-PatchLog ("{0}: {1} was refused ({2}) - it must be an administrator on these servers; assign them another account, or enter its password again (Accounts...), and check them again" -f ($denied -join ', '), $who, (Get-AccountScopeWords -Account (Get-ServerAccount -ComputerName $denied[0]))) 'WARN'
    }
    if ($denied.Count -gt 0 -and -not $NoRetry -and -not $ownAccount -and $script:Gui['NestedBusy']) {
        Write-PatchLog ("{0} server(s) refused the current login; the credential prompt is not offered while '{1}' is running - assign them an account first (Accounts...), or retry afterwards" -f $denied.Count, $script:Gui['BusyName']) 'WARN'
    } elseif ($denied.Count -gt 0 -and -not $NoRetry -and -not $ownAccount -and $script:NoCredentialPrompt) {
        # a check that started by itself (the one after a reboot, 06-Install.ps1): nobody is waiting for a prompt
        Write-PatchLog ("{0} server(s) refused the current login; no credential prompt opens from a check that runs by itself - press Check for them" -f $denied.Count) 'WARN'
    } elseif ($denied.Count -gt 0 -and -not $NoRetry -and -not $ownAccount) {
        Write-PatchLog ("{0} server(s) refused the current login - offering a credential prompt for them, and for no other server" -f $denied.Count) 'WHY'
        if (Get-PatcherCredential -Servers $denied -Reason ("an account for {0} - refused your login" -f (Format-NameList -Names $denied -Max 5))) {
            $retried = Invoke-Collector -Name $Name -ScriptBlock $ScriptBlock -ComputerName $denied -ArgumentList $ArgumentList -TimeoutSec $TimeoutSec -SilentAfterSec $silentSec -NoStop:$NoStop -Summary $Summary -Unreachable $Unreachable -NoRetry
            # replace the "denied" placeholders by name as typed (a reachable result carries the server's own NetBIOS name)
            $results = @($results | Where-Object { $denied -notcontains $_.Computer }) + @($retried)
        }
    }

    # Kerberos had no ticket for a server (Request-DomainAccounts): the log says why, and a server of another forest is
    # asked again with an account of its own domain, if one was entered just now
    if ($noTicket.Count -gt 0) {
        $askAgain = @(Request-DomainAccounts -Servers $noTicket -Who $who -NoPrompt:$NoRetry)
        if ($askAgain.Count -gt 0) {
            $retried = Invoke-Collector -Name $Name -ScriptBlock $ScriptBlock -ComputerName $askAgain -ArgumentList $ArgumentList -TimeoutSec $TimeoutSec -SilentAfterSec $silentSec -NoStop:$NoStop -Summary $Summary -Unreachable $Unreachable -NoRetry
            $results = @($results | Where-Object { $askAgain -notcontains $_.Computer }) + @($retried)
        }
    }
    Set-GuiStatus "$Name finished"
    return $results
}

function Get-ServerStatus {
    # The O/S Patching console's status check = the Status collector.  Results land in $script:ServerStatus
    # (which IS $script:Results['Status']).  Kept as a named function because everything in the Patching
    # console calls it and because the log line it writes is the one operators read most.
    param(
        [Parameter(Mandatory = $true)][string[]]$ComputerName,
        [switch]$NoRetry
    )
    $summary = {
        param($s)
        $flag = 'no reboot pending'
        if ($s.PendingReboot -or $s.SoftwareRebootPending) { $flag = 'PENDING REBOOT (' + (Get-PendingRebootText -Status $s).Substring(5) + ')' }
        elseif ($s.RebootAdvised) { $flag = 'reboot advised (removed ' + $s.RebootAdvisedReasons + ')' }
        if ($s.ServicingActive) { $flag += ", SERVICING ACTIVE ($($s.ServicingReasons))" }
        if ($s.PSObject.Properties['SolidcorePresent'] -and $s.SolidcorePresent) { $flag += ', Solidcore ' + (Get-SolidcoreText -Status $s) }
        $ta = Get-TrellixAgentInfo -Status $s
        if ($ta.Present -and (Test-TrellixInUse)) { $flag += ', Trellix Agent ' + $ta.Text }
        return ("build {0}, {1} GB free, up {2} d, {3}, newest hotfixes {4}" -f $s.Build, $s.FreeGB, $s.UptimeDays, $flag, $s.LastHotFix)
    }
    $unreachable = { param($n, $reason) New-UnreachableStatus -ComputerName $n -Reason $reason }
    $callStart = Get-Date
    # when each update was first read in effect is carried from the status a server has now to the one it gets (Update-StatusVerified)
    $verified = @{}
    foreach ($one in @($ComputerName)) { $lines = @(Get-StatusVerifiedEarlier -Server $one); if ($lines.Count -gt 0) { $verified[$one] = $lines } }
    $out = Invoke-Collector -Name 'Status' -ScriptBlock $script:RemoteStatusScript -ComputerName $ComputerName -ArgumentList @($script:Config.TreatPendingFileRenameAsReboot, $script:Config.RemoteStaging) -Summary $summary -Unreachable $unreachable -NoRetry:$NoRetry
    # an OS patch run left to itself (06-Install): what the server reported finishes its record, or says it is still going.
    # Only servers this call really read: a check running alongside an install skips the servers being installed, and
    # their stored status (from before the launch) knows nothing of the run - it would read as "no record" (R6-01)
    $fresh = @(@($ComputerName) | Where-Object { $st = $script:ServerStatus[$_]; $st -and $st.Reachable -and $st.Checked -is [datetime] -and $st.Checked -ge $callStart })
    try {
        foreach ($one in $fresh) { Update-StatusVerified -Status $script:ServerStatus[$one] -Earlier @($verified[$one] | Where-Object { $_ }); $script:StatusVerifiedKept.Remove($one) }
        if ($fresh.Count -gt 0) { Set-StateDirty -Server $fresh; if (-not $script:Gui['StateTimer']) { $null = Save-DirtyStates -All } }
    } catch { Write-PatchLog "When the updates were first read in effect could not be noted: $(Get-ShortError $_)" 'WARN' }
    # the toolkit PC itself in the list: a managed server like any other, worked without a WinRM call to itself - said once
    # per check, so nobody wonders
    foreach ($self in @($fresh | Where-Object { Test-ThisComputer -Name $_ })) { Write-PatchLog "$self is this computer, the toolkit PC: checked and patched like any other managed server, with every step run here instead of over WinRM; its reboot comes last, with a 60 s countdown, and closes the toolkit with it" 'WHY' }
    # ... and read with this window's rights: without "Run as administrator" Windows refuses part of it, here only
    if (@($fresh | Where-Object { Test-ThisComputer -Name $_ }).Count -gt 0 -and -not (Test-ToolkitAdmin)) { Write-PatchLog 'This window was not started with "Run as administrator": on THIS computer the Security log (failed logons, lockouts), the policy results (RSoP), the audit policy, the user rights and a few settings are refused and show as not read. Every other server is read in full. To read them here too, close the toolkit and start it from a PowerShell opened with "Run as administrator".' 'WARN' }
    try { Update-InstallFlagsFromStatus -Servers $fresh -Asked $callStart } catch { Write-PatchLog "The open install runs could not be matched against the status: $(Get-ShortError $_)" 'WARN' }   # a run noted since this check began is not in its answers
    # a software item the tool stopped waiting for, finished since: its real result goes into the change log on this PC (50-Console-Software)
    try { Update-SoftwareLateResults -Servers $fresh } catch { Write-PatchLog "Late software results could not be added to the change log: $(Get-ShortError $_)" 'WARN' }
    # the Trellix Agent services stopped (by the tool before an install, or by hand): ePO hears nothing from such a server
    # until they run again - the warning in the log at every check; the scan buttons add a pop-up (Show-TrellixAgentWarning)
    $agentOff = @(Get-TrellixStoppedServers -Servers $fresh)
    if ($agentOff.Count -gt 0) { Write-PatchLog ("TRELLIX AGENT services stopped or disabled on {0} server(s): {1} - ePO gets no reports from them; when the patching and the reboot are done, tick them and press 'Start Trellix Agent (ticked)'" -f $agentOff.Count, ($agentOff -join ', ')) 'WARN' }
    return $out
}

function Get-PendingRebootText {
    # The "Pending reboot" cell, the same in every console: Windows' own hard flags, then the toolkit's software runs
    # since the last boot whose installer asked for a reboot (3010 / 1641, the reboot suppressed).  Only the first
    # blocks OS patches; both make the reboot due.  Then, non-critical, "advised": a removal since the last boot.
    param($Status)
    $parts = @()
    if ($Status.PendingReboot) { $parts += [string]$Status.RebootReasons }
    if ($Status.SoftwareRebootPending) { $parts += ('software: ' + $Status.SoftwareRebootReasons) }
    if ($parts.Count -gt 0) { return ('YES: ' + ($parts -join '; ')) }
    # non-critical: a product was removed since the last boot - the reboot finishes its clean-up
    if ($Status.RebootAdvised) { return ('advised: removed ' + $Status.RebootAdvisedReasons) }
    if ($Status.PfroPresent) { return 'no (PFRO only, ignored)' }
    return 'no'
}

function Get-CollectorResult {
    # The last result of one collector for one server, or $null.
    param([string]$Name, [string]$Server)
    if (-not $script:Results.ContainsKey($Name)) { return $null }
    return $script:Results[$Name][$Server]
}

function Get-UnelevatedNote {
    # Why a result read on the computer itself may be short of values, or '': the toolkit there (this window, or the copy
    # on a server) was not started with "Run as administrator".  Windows then hands even an administrator a session
    # without the rights the Security log, the policy results (RSoP), the audit policy and the user rights are read
    # with.  A result read over WinRM, or from before 2.3, carries no such mark and gets no note.
    param($Result)
    if (-not $Result -or -not $Result.PSObject.Properties['Elevated'] -or $Result.Elevated -ne $false) { return '' }
    return 'the toolkit that read this computer was not started with "Run as administrator" - start it that way and check again'
}

function ConvertTo-SettingsTable {
    # Collectors send settings as "Key=Value" text lines (remoting flattens nested objects).  This turns
    # one or more such line arrays into a case-insensitive hashtable the checks can read.
    param([string[][]]$LineSets)
    $t = @{}
    foreach ($lines in $LineSets) {
        foreach ($line in @($lines)) {
            if ($line -match '^([^=]+)=(.*)$') { $t[$Matches[1].Trim()] = $Matches[2] }
        }
    }
    return $t
}

# =====================================================================
#  COPYING A FILE OVER WinRM - IN SLICES
# ---------------------------------------------------------------------
#  Every WinRM request has to fit inside the server's "MaxEnvelopeSizekb"
#  (default 500 KB).  Copy-Item -ToSession in PowerShell 5.1 sends bigger
#  requests than that and fails with "...exceeded the configured
#  MaxEnvelopeSize quota".  So the copy is done here: the file is read in slices,
#  each slice goes as Base64 text (that makes it 37% bigger) in an argument to a
#  tiny script block that appends it on the server.  The slice size is worked
#  out from the server's own MaxEnvelopeSizekb (500 -> 224 KB slices), the
#  copy can resume, and the result is verified with a SHA256 hash on both sides.
# =====================================================================

# RUNS ON THE TARGET SERVER: what is there already, and how big may a request be?
$script:RemoteFileInfoScript = {
    param([string]$Path, [bool]$WithHash)
    $r = [pscustomobject]@{ Exists = $false; Length = -1; Hash = ''; EnvelopeKB = 500 }
    if (Test-Path -LiteralPath $Path) {
        $r.Exists = $true
        $r.Length = (Get-Item -LiteralPath $Path).Length
        if ($WithHash) { $r.Hash = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
    }
    # How big may one request be?  Try the WSMan provider, then winrm.cmd, else assume the default 500.
    $kb = 0
    try { $kb = [int](Get-Item -Path 'WSMan:\localhost\MaxEnvelopeSizekb' -ErrorAction Stop).Value } catch { }
    if ($kb -le 0) {
        try {
            $line = @(& winrm.cmd get winrm/config 2>$null | Where-Object { $_ -match 'MaxEnvelopeSizekb\s*=\s*(\d+)' })
            if ($line.Count -gt 0 -and $line[0] -match 'MaxEnvelopeSizekb\s*=\s*(\d+)') { $kb = [int]$Matches[1] }
        } catch { }
    }
    if ($kb -le 0) { $kb = 500 }
    $r.EnvelopeKB = $kb
    return $r
}

# RUNS ON THE TARGET SERVER: appends one slice (Create on the first slice) and returns the new length.
$script:RemoteWriteSliceScript = {
    param([string]$Path, [string]$Base64, [bool]$FirstSlice)
    $bytes = [System.Convert]::FromBase64String($Base64)
    $mode = [System.IO.FileMode]::Append
    if ($FirstSlice) {
        $mode = [System.IO.FileMode]::Create
        $folder = Split-Path -Path $Path -Parent
        if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    }
    $fs = New-Object System.IO.FileStream($Path, $mode, [System.IO.FileAccess]::Write)
    try { $fs.Write($bytes, 0, $bytes.Length) } finally { $fs.Close() }
    return (Get-Item -LiteralPath $Path).Length
}

# RUNS ON THE TARGET SERVER: throws away a staged file that failed verification.
$script:RemoteDeleteScript = {
    param([string]$Path)
    Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
}

function New-ToolkitSession {
    # The session an install, a staging copy or a software run works through: a PSSession over WinRM - or, for the
    # toolkit PC itself (Test-ThisComputer), a LOCAL session: a marker that Invoke-RemoteBlock, Copy-FileToSession and
    # Close-ToolkitSession recognise and serve on this PC, with no WinRM call to itself (field test 2026-11).
    param([Parameter(Mandatory = $true)][string]$ComputerName, [string]$Prefix = '')
    if (Test-ThisComputer -Name $ComputerName) {
        Write-PatchLog ("{0}{1} is this computer: no session - the staging, the launch and the checks run here" -f $Prefix, $ComputerName) 'WHY'
        return [pscustomobject]@{ ComputerName = $ComputerName; Local = $true; State = 'Opened' }
    }
    $conn = Get-ConnectionArgs -ComputerName $ComputerName   # throws when the server's account was not entered or was refused
    Write-PatchLog ("{0}New-PSSession -ComputerName {1} {2}{3}" -f $Prefix, $ComputerName, (Get-WinRMCallText), (Get-AccountNote -ComputerName $ComputerName)) 'CMD'
    try { $session = New-PSSession -ComputerName $ComputerName @conn -ErrorAction Stop }
    catch { if ($_.Exception -is [System.Management.Automation.Remoting.PSRemotingTransportException]) { Register-AccountOutcome -ComputerName $ComputerName -Reason (Get-ShortError $_) }; throw }
    Register-AccountOutcome -ComputerName $ComputerName -Worked
    return $session
}

function Test-LocalSession {
    # A local session marker from New-ToolkitSession (this computer), as opposed to a PSSession or nothing
    param($Session)
    return [bool]($Session -and $Session.PSObject.Properties['Local'] -and $Session.Local)
}

function Close-ToolkitSession {
    param($Session)
    if ($Session -and -not (Test-LocalSession -Session $Session)) { Remove-PSSession -Session $Session -ErrorAction SilentlyContinue }
}

function Invoke-RemoteBlock {
    # Runs a script block inside the session - or here when there is no session or the session is this computer's
    # local one (which also lets the copy logic be tested on one machine, see the Code Tour).
    param($Session, [scriptblock]$ScriptBlock, [object[]]$ArgumentList)
    if ($Session -and -not (Test-LocalSession -Session $Session)) { return (Invoke-Command -Session $Session -ScriptBlock $ScriptBlock -ArgumentList $ArgumentList -ErrorAction Stop) }
    return (& $ScriptBlock @ArgumentList)
}

function Invoke-ToolkitCommand {
    # One script block on one server, answered at once (the reboot, the Trellix Agent services): over WinRM, or here
    # when the server is this computer - the block itself does not know the difference.
    param([Parameter(Mandatory = $true)][string]$ComputerName, [Parameter(Mandatory = $true)][scriptblock]$ScriptBlock, [object[]]$ArgumentList = @(), [string]$Explain = '')
    if (Test-ThisComputer -Name $ComputerName) {
        Write-PatchLog ("{0} is this computer: run here, no WinRM call{1}" -f $ComputerName, $(if ($Explain) { ' (' + $Explain + ')' } else { '' })) 'CMD'
        return (& $ScriptBlock @ArgumentList)
    }
    $conn = Get-ConnectionArgs -ComputerName $ComputerName   # throws when the server's account was not entered or was refused
    Write-PatchLog ("Invoke-Command -ComputerName {0} {1}{2}{3}" -f $ComputerName, (Get-WinRMCallText), $(if ($Explain) { ' (' + $Explain + ')' } else { '' }), (Get-AccountNote -ComputerName $ComputerName)) 'CMD'
    # only a refused connection says anything about the account - not an error of the block itself
    try { $answer = Invoke-Command -ComputerName $ComputerName @conn -ScriptBlock $ScriptBlock -ArgumentList $ArgumentList -ErrorAction Stop }
    catch { if ($_.Exception -is [System.Management.Automation.Remoting.PSRemotingTransportException]) { Register-AccountOutcome -ComputerName $ComputerName -Reason (Get-ShortError $_) }; throw }
    Register-AccountOutcome -ComputerName $ComputerName -Worked
    return $answer
}

function Copy-FileToSession {
    param(
        [Parameter(Mandatory = $true)][string]$Path,          # local file
        [Parameter(Mandatory = $true)][string]$Destination,   # full path on the server
        $Session,                                              # PSSession; $null = a local copy, no session
        [int]$SliceKB = 0,                                     # 0 = derive from the server's MaxEnvelopeSizekb
        [string]$LocalHash = ''                                # SHA256 if already known (saves hashing a big file again)
    )
    $local = Get-Item -LiteralPath $Path
    $label = 'local'
    if ($Session) { $label = $Session.ComputerName }
    $totalMB = [math]::Round($local.Length / 1MB, 1)
    if (-not $LocalHash) { $LocalHash = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }

    # 1. Is it already there?  Only hash the remote file when the sizes match (hashing a partial file is wasted work).
    $info = Invoke-RemoteBlock -Session $Session -ScriptBlock $script:RemoteFileInfoScript -ArgumentList $Destination, $false
    $offset = 0
    if ($info.Exists -and $info.Length -eq $local.Length) {
        Set-GuiStatus "$label - $($local.Name) already staged, checking its hash..."
        $info = Invoke-RemoteBlock -Session $Session -ScriptBlock $script:RemoteFileInfoScript -ArgumentList $Destination, $true
        if ($LocalHash -eq $info.Hash) {
            Write-PatchLog "$label - $($local.Name) is already there and the SHA256 matches - no copy needed" 'OK'
            return $true
        }
        Write-PatchLog "$label - a file of the same size is there but its hash differs - copying again from the start" 'WARN'
    } elseif ($info.Exists -and $info.Length -gt 0 -and $info.Length -lt $local.Length) {
        $offset = $info.Length
        Write-PatchLog ("{0} - a partial copy ({1} MB) is there - resuming from that point (the final hash check catches a bad one)" -f $label, [math]::Round($offset / 1MB, 1)) 'INFO'
    }

    # this computer (a local session): a plain file copy - no slices, no envelope; the same verification below
    $completed = $false
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    if (Test-LocalSession -Session $Session) {
        Set-GuiStatus "$label - copying $($local.Name) ($totalMB MB) on this computer..."
        Write-PatchLog ("Copy-Item -LiteralPath '{0}' -Destination '{1}'   (this computer: a plain copy, {2} MB)" -f $Path, $Destination, $totalMB) 'CMD'
        $destDir = Split-Path -Path $Destination -Parent
        if ($destDir -and -not (Test-Path -LiteralPath $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
        Copy-Item -LiteralPath $Path -Destination $Destination -Force
        $offset = 0; $completed = $true
    }
    if (-not $completed) {
    # 2. Slice size: 65% of the envelope, shrunk by the Base64 overhead, rounded to 16 KB.
    if ($SliceKB -le 0) {
        $SliceKB = [int]([math]::Floor($info.EnvelopeKB * 0.65 / 1.37 / 16) * 16)
        if ($SliceKB -lt 32) { $SliceKB = 32 }
        if ($SliceKB -gt 4096) { $SliceKB = 4096 }
    }
    $trips = [math]::Ceiling(($local.Length - $offset) / ($SliceKB * 1024))
    # the tool sizes its slices to whatever the server allows; it never suggests changing the server's WinRM configuration
    Write-PatchLog ("{0} - MaxEnvelopeSizekb on the server is {1}, so {2} MB goes over in {3} KB slices = {4} round trips" -f $label, $info.EnvelopeKB, $totalMB, $SliceKB, $trips) 'WHY'

    # 3. Send the slices.  If the server still says the request is too big, halve the slice and carry on.
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $lastTick = -10
    $completed = $false
    for ($attempt = 1; $attempt -le 6; $attempt++) {
        $fs = [System.IO.File]::OpenRead($Path)
        try {
            $fs.Position = $offset
            $sent = $offset
            $first = ($offset -eq 0)
            $buffer = New-Object byte[] ($SliceKB * 1024)
            while (($read = $fs.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $b64 = [System.Convert]::ToBase64String($buffer, 0, $read)
                $remoteLength = Invoke-RemoteBlock -Session $Session -ScriptBlock $script:RemoteWriteSliceScript -ArgumentList $Destination, $b64, $first
                $first = $false
                $sent += $read
                if ([long]$remoteLength -ne $sent) { throw "The server reports $remoteLength bytes but $sent were sent - aborting the copy" }
                if ($watch.Elapsed.TotalSeconds - $lastTick -ge 2) {
                    $lastTick = $watch.Elapsed.TotalSeconds
                    $rate = 0
                    if ($watch.Elapsed.TotalSeconds -gt 0) { $rate = [math]::Round(($sent - $offset) / 1MB / $watch.Elapsed.TotalSeconds, 1) }
                    Set-GuiStatus ("Copying {0} to {1}: {2} / {3} MB  ({4} MB/s)" -f $local.Name, $label, [math]::Round($sent / 1MB), $totalMB, $rate)
                    Set-GuiProgress -Percent ([int](100 * $sent / $local.Length))
                }
            }
            $completed = $true
            break
        } catch {
            $msg = Get-ShortError $_
            if ($msg -match 'MaxEnvelopeSize' -and $SliceKB -gt 32) {
                $SliceKB = [int]($SliceKB / 2)
                $again = Invoke-RemoteBlock -Session $Session -ScriptBlock $script:RemoteFileInfoScript -ArgumentList $Destination, $false
                $offset = 0
                if ($again.Exists -and $again.Length -gt 0) { $offset = $again.Length }
                Write-PatchLog ("{0} - the server rejected a slice as too big; retrying with {1} KB slices from {2} MB (attempt {3})" -f $label, $SliceKB, [math]::Round($offset / 1MB, 1), ($attempt + 1)) 'WARN'
            } else {
                throw
            }
        } finally {
            $fs.Close()
        }
    }
    }   # end of the WinRM slice copy
    Set-GuiProgress -Marquee
    if (-not $completed) { throw "$label - the server kept rejecting even small slices (last size $SliceKB KB); what is copied so far stays and the next attempt resumes from it" }

    # 4. Verify: size and SHA256 must match on both sides.  A bad copy is deleted so the next run starts clean.
    Set-GuiStatus "$label - verifying the copy (SHA256)..."
    $final = Invoke-RemoteBlock -Session $Session -ScriptBlock $script:RemoteFileInfoScript -ArgumentList $Destination, $true
    if ($final.Length -ne $local.Length -or $final.Hash -ne $LocalHash) {
        Invoke-RemoteBlock -Session $Session -ScriptBlock $script:RemoteDeleteScript -ArgumentList $Destination | Out-Null
        throw "Copy verification FAILED on $label - size $($final.Length) vs $($local.Length), hash match = $($final.Hash -eq $LocalHash). The staged file was deleted; run the install again."
    }
    $secs = [math]::Round($watch.Elapsed.TotalSeconds)
    $rate = 0
    if ($secs -gt 0) { $rate = [math]::Round(($local.Length - $offset) / 1MB / $secs, 1) }
    Write-PatchLog ("{0} - copy finished: {1} MB in {2} s ({3} MB/s), SHA256 verified" -f $label, $totalMB, $secs, $rate) 'OK'
    return $true
}
