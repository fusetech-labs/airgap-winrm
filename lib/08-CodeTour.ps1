# =====================================================================
#  08-CodeTour.ps1  -  THE TRAINING CONTENT SHOWN IN THE "CODE TOUR" TAB
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  Each entry = a Title, an Explain text, the name of the function (or
#  script block variable) whose LIVE source is printed underneath, and
#  optionally an Image (a PNG in images\).
#  "Live" means it is read from memory with Get-Command, so what you see
#  is exactly what is running - even if somebody edited a file.
#  Special sources (see Get-CodeTourSource at the bottom):
#     Config            the $Config table as it is right now
#     Remote*Script     a script block that runs on the servers
#     Checks:<Console>  the check catalogue rendered from $Checks
#     SettingsKeys      every key the Settings collector produces
#     DataFiles         the data\ catalogues with their dates and sizes
# =====================================================================

# ---------------------------------------------------------------------
#  REVIEW RECORD  -  08-CodeTour.ps1
# ---------------------------------------------------------------------
#  Independent review 2026-10-14 (see CODE-REVIEW.md): R-31 text that
#  disagreed with the code was corrected.  Version 2 (2026-10-16): the
#  tour was reorganised into parts A-F for the three consoles; the
#  check catalogues and the settings keys are rendered from the code so
#  they cannot drift.  Text only - nothing here runs on a server.
#  Full code review of version 2.4, 2026-12-03 (CR21, see CODE-REVIEW.md):
#  B10, B15, F10 and F11 say what that review changed.
#  Full code review of version 2.5, 2026-12-11 (CR22, see CODE-REVIEW.md):
#  the topics of the accounts, the reboot, the network model and Remote
#  Desktop say what that review changed.
#  Full code review of version 2.5, 2026-12-14 (CR36, see CODE-REVIEW.md):
#  E13 and F12 say what that review changed.
#  Review of the task's settings window and its guides, 2026-12-15 (CR37,
#  see CODE-REVIEW.md): F12 says what it changed.
#  The folder on a server under its new name, 2026-12-15 (CR38, see
#  CODE-REVIEW.md): F8 and the topic of the migration say what it changed.
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : ________cf______________________   Date : __30-10-2026____________
#  Verdict    : [x] Approved   [ ] Approved with comments   [ ] Changes required
#  Checked    : [ ] every topic read against the live source it shows
#  Comments   :
#    -
# =====================================================================

$script:CodeTour = @(
    # =================================================================  PART A - START HERE
    [pscustomobject]@{ Title = 'A1. Start here - the toolkit in one page'; Source = ''; Explain = @'
WHAT THIS TOOL IS
  Seven consoles (tabs) over ONE engine, all over WinRM on TCP 5985 (or 5986 over HTTPS), all offline:
    PATCHING  checks and installs Windows / .NET updates, reboots, shows roles and software
              currency, detects SQL / Exchange patch levels.
    SOFTWARE  stages, installs and updates third-party software from a catalogue (VMware
              Tools first) with the reboot suppressed, and removes old or dormant products.
              With Patching (and a Commands-tab command that may change a server), the only
              console that changes a server - every install, update, removal and reboot asks for
              a change record and the pre-action confirmations first.  STAGE ONLY copies files
              with no record by default; the Trellix Agent buttons ask one Yes/No and a change
              record (or a maintenance tick); the Settings tab decides the recording per action.
    HEALTH    read-only: automatic services not running, scheduled tasks failing, failed logons
              and lockouts, dormant software, disks, uptime, event-log errors, time sync,
              expiring certificates, memory, agents, Group Policy (what applies, errors, the last
              refresh, the domain trust) - plus SOE standards you compose yourself.
    SECURITY  read-only: an ISM audit (audit policy, local security policy, hardening, application
              control, AV / EDR, firewall, LAPS, logging, patch timeframes) with a security
              profile (classification, framework), tailoring (recorded risk decisions) and
              Red / Amber / Green / Grey lights; ASD Essentials - a server's domains, the
              evidence for each action, the audit's rating and the assessor's - or the
              Essential Eight view; GPO recommendations - what Group
              Policy is missing, which GPO to put it in, and whether its impact would be felt.
    NETWORKS  read-only: how the servers hang together - subnets and routes, what listens on each
              server and for whom, which servers talk to which and what goes outside the fleet,
              what Windows Firewall lets in on each server, the folders each server shares, and
              the applications the servers form (web, application, database): the ones named,
              and candidates to confirm.  The hosts that are in no server list yet - from the
              directory and the readings - have a page each and can be added to a group.  The
              Network map draws it all - everything, a subnet, a server or an application.  A
              Migration view with the facts a cloud migration assessment asks for is there only
              when the Settings tab switches it on.
    SHARED LINKS  the team's links to the web consoles of the environment, each with its support
              details and its licences - one table of them all, by end date; the portals the servers host
              can be found and added.  No password and no licence key is kept, and the console
              makes no connection to a server.
    COMMANDS  one PowerShell command on the ticked servers, every answer underneath, with a
              cheat sheet of one-line commands for an investigation.  Get-CommandRisk reads the
              command first: a read-only one runs at once; one that may change a server asks for
              a change record and a confirmation, and is recorded like every other change.
              Task Scheduler... puts a script of the tasks\ folder on the servers ticked in its
              window as a scheduled task: Windows events to a syslog server, a daily check whose
              results the toolkit fetches, or a script of one's own.
  All but the Commands tab have a Report button: HTML (summary on top, data below) + CSV (data
  only); the Commands tab saves its output as text.
  Three more tabs: the CODE TOUR (this text), SETTINGS (which confirmations pop up before a
  change, what a change record holds and which actions need one, the running log, thresholds)
  and ABOUT (version, GitHub link, this copy, the code signature of every script, and the data of a
  previous version's folder brought across).

THE FILES (root folder)
  Start-WinRMToolkit.ps1     the launcher - checks the folder, loads lib\*.ps1 (explicit list)
  lib\01-Config.ps1          the defaults + shared variables ($Config, $Results, $Checks ...)
  lib\02-Logging.ps1         Write-PatchLog: file + console + GUI, colour coded; audit identity
  lib\03-Groups.ps1          Get-PatchGroups: the *.txt lists, "# class:" and "# soe:" directives
  lib\04-Patches.ps1         Get-PatchFiles : scan patches\<type>\, read build/signature/hash
  lib\05-WinRM.ps1           Invoke-Collector (the fan-out engine), status, credentials, slice copy
  lib\06-Install.ps1         pre-action confirmations, plan, locked staging folder, DISM install, reboot
  lib\07-Gui.ps1             the window shell: tabs, banners, toolbars, grids, details, this tab
  lib\08-CodeTour.ps1        this text
  lib\09-Reports.ps1         Export-ConsoleReport: HTML + CSV
  lib\10-Checks.ps1          New-Check / Invoke-Checks, verdicts, lights, JSON + data-file readers
  lib\11-ChangeLog.ps1       the change record before every change; changes\change-log.csv
  lib\12-Settings.ps1        what the Settings tab may change; settings\settings.json over the defaults
  lib\13-GroupPolicy.ps1     the Group Policy collector (Health and Security): GPOs, errors, RSoP
  lib\14-State.ps1           saved results (state\servers\), "Last checked", the self-check and the spoke (topic F9)
  lib\15-Sessions.ps1        several windows on one folder: who is here, the update lock, refresh, messages (topic F10)
  lib\20-Console-Patching.ps1   the O/S Patching tab
  lib\30-Console-Health.ps1     the Health tab
  lib\31-Health-Scripts.ps1     scripts and scheduled tasks on a server: the bounded walk, scripts parsed (never run),
                                what to look at; the Scripts report and the server's Health page
  lib\40-Console-Security.ps1   the Security tab
  lib\45-Security-Gpo.ps1       its GPO recommendations: impact checks, gaps, the GPO plan
  lib\46-Security-Compliance.ps1  its compliance dashboard and the executive summary
  lib\47-Licensing.ps1            licensing: the models (cores, VMs, CALs), activation, KMS, RD Licensing - the Software report's
                                  licensing sections, the Licensing page and the SEC-LIC checks
  lib\48-Directory.ps1            domain controllers and the domain: the Directory collector (ADSI, dcdiag - no module) and
                                  its checks H-AD, SEC-ADC and SEC-AD (topic E10)
  lib\49-ServerRoles.ps1          SQL Server and Certificate Services: the Roles collector (read from the server, no connection
                                  to an instance) and its checks H-SQL, SEC-SQL, H-CA and SEC-CA (topic E11)
  lib\50-Console-Software.ps1   the Software tab (data\software-packages.psd1, installers in software\)
  lib\60-Console-Settings.ps1   the Settings tab
  lib\70-Console-About.ps1      the About tab
  lib\71-About-Migration.ps1    its "Migrate from a previous version...": the folder of the version before compared
                                with this one, the ticked items copied, all of it read again here (topic F11)
  lib\80-Console-Commands.ps1   the Commands tab (one command, Get-CommandRisk, the cheat sheet)
  lib\81-Commands-Tasks.ps1     its "Task Scheduler...": a script of tasks\ on the servers ticked in its
                                window, as a scheduled task that runs as SYSTEM (topic F12)
  lib\82-Commands-TimedTasks.ps1  its tasks that run at a time: the daily check, whose results are
                                fetched into the consoles, and the tasks made with "Add task..." (topic F12)
  lib\90-Console-Networks.ps1  the Networks tab: its views, the application windows, the report (topic N1)
  lib\91-Networks-Reading.ps1    its Network collector - adapters, routes, listening ports, connections, the
                                  firewall rules for those ports - and the model the views read (topics N1 to N3)
  lib\92-Networks-Applications.ps1  the applications the administrators name, the candidates, what links
                                  them, tiers, the migration facts; the files a team shares (topic N4)
  lib\93-Networks-Map.ps1        the Network map: what a map holds, where each box stands, the picture, the
                                  window that leads from one map to the next (topic N5)
  lib\94-Networks-Hosts.ps1      the hosts that are in no server list: the directory, the readings, DNS,
                                  who is online, the page of one host, and how ticked hosts get into a group
                                  file (topic N6)
  lib\95-Console-SharedLinks.ps1    the Shared Links tab: links, support details, licences, the portals the servers
                                host (topics P1 and P2)
  lib\96-SharedLinks-RemoteDesktop.ps1   its Remote Desktop view: every server, a click starts a session as
                                the account the toolkit has for it (topic P3)
  data\*.psd1                catalogues (known apps, product patches, benign services, agents,
                             SOE configuration points, software packages, expected security
                             settings, the ISM catalogue, GPO guidance, the Commands cheat
                             sheet, the names and roles of ports and programs, the portals known
                             by their program, the categories of Windows events the syslog task
                             sends) - see data\README.txt
  tasks\*.ps1                the scripts Task Scheduler puts on servers as scheduled tasks, those of
                             the tasks made with "Add task..." in tasks\custom\; they run there; the
                             toolkit itself never runs one (topic F12)
  Sign-Toolkit.ps1           signs every .ps1 with your code-signing certificate (topic F6)
  README.md                  what the toolkit is, how to install it and move to a new version, the internet side
  MANUAL.md / README.txt     the manual; how to start and sign it
  Every .ps1 starts with a REVIEW RECORD block with space for a human reviewer.

RUNNING IT WITHOUT A GUI (handy for fault finding)
  cd to the root folder, then in PowerShell 5.1 load the building blocks only:
     $NoGui = $true
     . .\Start-WinRMToolkit.ps1
  then call any function by hand:
     Get-PatchGroups; Get-PatchFiles
     Get-ServerStatus -ComputerName SRV01      # everything is logged to logs\
     $Results['Status']['SRV01'] | Format-List # raw result ($ServerStatus is the same table)
     Get-ServerHealth -ComputerName SRV01; Invoke-Checks -Console Health -Server SRV01 | Format-Table Id, Light, Evidence
     & $RemoteStatusScript $false              # run the remote status block on THIS machine
     Show-ToolkitGui                           # open the window when you are ready

LOG LEVELS
  CMD    = the exact command sent - copy it into a console to reproduce by hand
  WHY    = the reasoning behind the next step
  Every INSTALL / CONFIRM / RESULT / REBOOT / CHANGE / AUDIT line names the operator (audit trail).
'@ }

    [pscustomobject]@{ Title = 'A2. PICTURE: the big picture'; Source = ''; Image = 'images\1-big-picture.png'; Explain = @'
Who talks to whom.  Three machines matter: the INTERNET PC where the .msu (and the ISM
spreadsheet) is downloaded - any PC, the tool is not involved - the OPERATOR PC where this
tool runs, and the TARGET SERVERS from the group files.  Only one connection is made by the
tool: operator PC -> server on TCP 5985, WinRM over HTTP, authenticated with Kerberos (use
FQDNs in the group files; an IP address forces NTLM and would need TrustedHosts - never set
that to *).  Servers with an HTTPS listener: set WinRMPort = 5986 in 01-Config.ps1 and every
call goes with -UseSSL (Test-WinRMUseSsl); the listener's certificate must chain to a CA the
operator PC trusts and carry the server's FQDN - no check is skipped.  The domain controller
is already in the picture for DNS and Kerberos; nothing new is opened.  The red box lists what
the tool deliberately never uses, which is also the answer to "what do I need to allow through
the firewall?": the one WinRM port and nothing else.  One more port is yours to choose, and it
runs the other way: a server marked "winrm: no" is never called, and its own copy of the toolkit
may read patches\ and software\ from, and write its results file to, a share of this PC - SMB,
TCP 445, from that server to this PC.  Carry the copy and the results file by hand ("Import
results") and that port is not used either (topic F9).
'@ }

    [pscustomobject]@{ Title = 'A3. PICTURE: ports and protocols'; Source = ''; Image = 'images\2-ports-and-protocols.png'; Explain = @'
The table is the firewall conversation in one page.  Its TCP 445 row is the one optional port,
and the only one towards this PC: a server marked "winrm: no", whose own copy uses a share of
this PC for patches\, software\ and its results file (topic F9).  The tool itself never opens
SMB to a server - no \\server\C$.  Below the table, the layers inside 5985
from the outside in - HTTP, then the WS-Management SOAP envelope (whose size limit,
MaxEnvelopeSizekb, is why files are copied in slices), then PSRP carrying our commands,
then wsmprovhost.exe on the server actually running them.  Every collector of every
console - Get-Service, Get-HotFix, the registry, the event logs, auditpol, secedit, w32tm -
runs inside that same process, as you.  The yellow box lists the only WinRM settings on
a server that ever matter to this tool.
'@ }

    [pscustomobject]@{ Title = 'A4. PICTURE: seven consoles, one engine'; Source = ''; Image = 'images\7-consoles-and-engine.png'; Explain = @'
The map of version 2.  The seven boxes at the top are the tabs; each lists the collectors
it runs and what it shows.  The yellow box is the engine they share: Invoke-Collector (the
fan-out), the Remote*Script blocks (what runs on the servers), the check model, the data
files, the change records, the report writer, the GUI shell and this tour.  The Shared Links tab
is the one that calls no server: it reads what the Networks tab's check has saved.  Only the
O/S Patching and Software paths (STAGE ONLY, installs, removals, reboots, the Trellix Agent
services), and a Commands-tab command that may change a server, write to a server - each
recorded as the Settings tab says per action; everything else reads (a status check also
removes the toolkit's own finished install tasks, B3).  The group
files feed every tab: a
server line may carry "; soe: <name>" and "; class: internet-facing" (Health standard,
Security rules), and "# soe:" / "# class:" comment lines are the group-wide fallbacks.
'@ }

    [pscustomobject]@{ Title = 'A5. Config - settings and shared state'; Source = 'Config'; Explain = @'
$script:Config is a plain hashtable, filled when the tool starts: the defaults of
lib\01-Config.ps1, then what the Settings tab saved in settings\settings.json laid over them
(Import-ToolkitSettings, topic F5).  To change a value for good, use the Settings tab - or for
a value it does not offer, edit lib\01-Config.ps1 and start the tool again.  To try a value right now, type in
the console behind the GUI, e.g.  $Config.MinFreeGB = 8  - it takes effect at the next
status check.  "Reload lists + patches" re-reads the group files and patches\ only.
  ToolName / ToolVersion / OperatorName  -> window title, banner, log header
  WinRMPort 5985      -> the HTTP WinRM listener; 5986 = HTTPS, every call then goes with -UseSSL
  OpenTimeoutSec      -> how long a silent server is given to open a session before we call it unreachable
  SilentServerSec     -> a read-only check gives up on a server that has not answered this long after
                         its turn began (unreachable with that reason; the others carry on) - Settings tab;
                         a check with a limit of its own (Impact 900 s, Analysis 300 s, a command at
                         CommandTimeoutSec) gives each server that long instead
  MaxParallel         -> servers checked at the same time (ThrottleLimit)
  RemoteStaging       -> the toolkit's folder on a server: staged files and its records (ACL
                         locked down); RemoteStagingBefore -> that folder as versions before 2.5
                         named it (Remove-OldToolkitFolder, topic F8)
  MinFreeGB           -> below this the install is refused (DISM needs room)
  RequireValidSignature  -> the .msu must be Authenticode-signed by Microsoft (checked twice)
  AllowUnknownTargetBuild -> off: a file whose build cannot be read is blocked
  TreatPendingFileRenameAsReboot -> PendingFileRenameOperations is set by many installers and
                         AV products; it is NOT counted as "pending reboot" unless $true.
  ProgressEverySec / ProgressDetailEveryMin / InstallTimeoutMin -> the install wait loop
  RebootCheckAfterSec / RebootCheckEverySec / RebootWatchMin -> the watch after a reboot
                         (20 s, 10 s, 30 min; RebootWatchMin 0 = off)
  RebootGraceSec      -> someone is logged on and the operator chose to message them: the
                         restart begins this long after the message (60 s)
  SessionMessages     -> the open windows can write each other a line (topic F10); off: this
                         window neither sends nor gets one
  PatchTypes          -> the patches\ sub-folders and whether the tool installs them
                         (Windows, DotNet = install; SQL, Exchange, Other = report only)
  ReportFolder / DataFolder / SoeFolder / SecurityFolder -> where reports, catalogues, SOE
                         standards and the security profile / tailoring live
  ConsoleColours / ConsoleText / ConsoleNames -> each console's colours and the name it is shown by
  BrandColour         -> the Fusetech blue: the frame round the window, the window icon (drawn at start-up,
                         no picture file) and the favicon of every HTML page
  SafetyChecks        -> the pre-action confirmations, in the order asked (topic B8)
  ChangeSystem / ChangeSystems / ChangeRequiredFields / ChangePolicy -> the change records (S9)
  LogShowCmd / LogShowWhy / LogKeepDays / MaxLogBoxChars -> the running log and the log files
  SettingsFile        -> settings\settings.json (what the Settings tab saved)
  Health thresholds   -> DiskWarnPercent, DiskFailGB, DiskSmallVolumeGB, UptimeWarnDays, EventErrorWarn,
                         EventWindowHours, LogonFailWindowHours, LogonFailWarn / LogonFailFail,
                         MaxEvents, TaskFailDays, DormantMonths, CertExpiryDays,
                         TimeOffsetFailSec, MemoryWarnPercent / MemoryFailPercent,
                         CpuWarnPercent / CpuFailPercent, CpuSampleSeconds, MaxProducts,
                         MinLogicalProcessors / MinMemoryGB / MinCpuScore (H-HW-01, hardware fit)
  Scripts scan        -> ScriptSearchFolders (empty = every fixed drive), ScriptSearchSkip (folders never
                         entered), ScriptSearchSeconds (the budget per server) - D11
Shared state: the accounts - $script:Accounts (each administrator's list: the names saved in
settings\accounts\, the passwords in memory only, forgotten when the GUI closes),
$script:Results[<collector>][<server>] (every collector result; $script:ServerStatus IS
$Results['Status']), $script:Groups, $script:Patches, $script:Checks (every check
definition), $script:Gui (the WinForms controls), $script:Operator (who is running the tool).
'@ }

    [pscustomobject]@{ Title = 'A6. PICTURE: the folder on the operator PC'; Source = ''; Image = 'images\3-operator-folder.png'; Explain = @'
Every file in the root folder and its one job.  lib\ is loaded in number order from an
explicit list; patches\<type>\ is yours to fill; data\ holds the catalogues the checks read;
soe\ and security\ hold what you compose (JSON, Notepad-friendly); settings\ what the Settings
tab saved; logs\ and reports\ are
written by the tool; software\ holds installers and changes\ the change log.  The yellow
box lists the variables you can inspect from the console while the GUI is open.
TRUST BOUNDARY: everything in this folder runs as you on every server.  Keep the folder
writable only by the operators.  Reports, logs, SOE standards and the security files contain
host names and findings - they are git-ignored on purpose.
'@ }

    [pscustomobject]@{ Title = 'A7. Write-PatchLog - one log, three outputs'; Source = 'Write-PatchLog'; Explain = @'
Every message goes to logs\Patcher-YYYYMMDD.log, to the console (colour) and to the
GUI log box.  The GUI part calls Application.DoEvents() so the window repaints while
a long job runs - that is the trick that keeps a single-threaded WinForms script alive.
AUDIT: the session header and every INSTALL / CONFIRM / RESULT / REBOOT / AUDIT line carry
the operator identity from Get-OperatorIdentity ("DOMAIN\user", plus "(WinRM as X)" when
alternate credentials are in use).  Each install also writes Application event 900
(source OfflinePatcher) and a result-*.txt on the server itself.  Saving a security profile,
a tailoring rule or an SOE standard logs who did it.  Passwords are never logged anywhere.
FAULT FINDING: the log file is plain text; search for [ERROR] or for a server name.
'@ }

    [pscustomobject]@{ Title = 'A8. Get-PatchGroups - reading the server lists'; Source = 'Get-PatchGroups'; Explain = @'
Any *.txt in the root folder is a candidate.  A line is a server if the part before the
first semicolon only has letters, digits, dots and dashes.  Comments start with #.  A few odd lines are
skipped with a warning that names them; a file that is mostly not host names (a README) is ignored.
The file name without .txt is the group name shown in every Group drop-down.
A server line may carry settings after the name, separated by semicolons (Read-GroupFile):
   srv-web01.corp.local; soe: Web tier; class: internet-facing   # comment
   soe:    the SOE standard the Health console compares THIS server with
   class:  internet-facing = the Security console applies the internet-facing rules
           (application control on internet-facing servers, the shorter patch timeframes)
   essentials:  the ASD Essentials domains of THIS server, in place of where the audit puts
           it ("identity, privileged", or "none"; topic E12)
Two comment lines are the group-wide fallbacks for lines without their own:
   # class: internet-facing     # soe: Web servers
A third, "# essentials: critical", is ADDED to where the audit puts each server of the file
(Set-GroupDirective writes it; topic E12).
"Assign SOE standard..." on the Health console writes the soe entry (Set-ServerAttribute).
Names are de-duplicated case-insensitively (Get-UniqueNames), an IP address gets a
warning (no Kerberos), and the same first label written two ways (SRV01 and
srv01.corp.local) is flagged - the install de-duplicates again by the server's real
name after the status check so one box is never patched twice at once.
FAULT FINDING: a group missing from the drop-down?  Look for "Ignoring ... not a
server list" in the log - it names the offending line.
'@ }

    # =================================================================  PART B - PATCHING CONSOLE
    [pscustomobject]@{ Title = 'B1. Get-PatchFiles - scanning patches\<type>\'; Source = 'Get-PatchFiles'; Explain = @'
The tool creates five folders under patches\ and scans them one level deep:
   Windows\   cumulative updates, SSUs        -> installed by the tool (DISM)
   DotNet\    .NET Framework cumulative updates -> installed by the tool (DISM)
   SQL\       SQL Server CUs / GDRs           -> detected and reported only ("By hand")
   Exchange\  Exchange SUs / CUs              -> detected and reported only
   Other\     anything else you want tracked  -> detected and reported only
A file in the root of patches\ counts as Windows.  The KB number is pulled from the FILE
NAME with the regex (KB\d{6,7}), so keep the Microsoft Update Catalog name, e.g.
   windows10.0-kb5034770-x64_....msu   ->  KB5034770
A file without a KB in its name is skipped with a warning - just rename it.
For every installable file Get-PatchFileInfo reads, once, and caches in patches\_info\<file>.txt
(re-read when the size or date changes):
  TARGET BUILD   The name alone cannot say: Server 2016, 2019 and 2022 all use
                 "windows10.0-kb..." names.  expand.exe pulls the small .xml out of the
                 MSU (package versions like 20348.5614.1.3), or pkgProperties.txt
                 (Installer Version="10.0.20348.x"), or the SSU cab name.  A .NET rollup
                 names no build in those: its update.mum INSIDE the cab does (the parent
                 editions, 10.0.20348.1), read with a second expand.  14393 = 2016,
                 17763 = 2019, 20348 = 2022, 26100 = 2025.  Unknown = blocked, because
                 the file-name fallback cannot tell 2019 from 2022.
  REVISION       A cumulative update brings one build: 20348.5761.  The older .msu layout
                 names Package_for_RollupFix with that version in its .xml; the 2022 layout
                 keeps it in the update.mum of the big cab (the cab out of the msu, then
                 update.mum out of the cab - a second or two).  A server at or above that
                 build already holds the update: Installed (build), nothing is sent.
  SIGNATURE      Get-AuthenticodeSignature must say Valid AND the signer must be
                 Microsoft, otherwise "Blocked: signature".  Works offline.
  SHA256         used to verify the copy on the server and again right before DISM.
Report-only types get the signature check and a column in the grid; the cell says
"By hand" because SQL and Exchange setups need their own installers and service windows.
Mixed groups are fine: put the 2019 and the 2022 cumulative updates in Windows\ together
and each server gets a READY only in its own column.  DISM is the last line of defence
for a cumulative update - it refuses a wrong one with 0x800F081E.  NOT for a .NET rollup:
one for another build it takes as an empty wrapper, exit 0, nothing installed (field,
2026-11: the Server 2022 rollup on a Server 2019 toolkit PC), which is why the build is
read from inside its cab, and why an exit 0 without a reboot is checked against Get-HotFix
on the server afterwards.
This tool is OFFLINE: nothing is ever downloaded; you put the files there.
'@ }

    [pscustomobject]@{ Title = 'B2. Finding this month''s patch (the companion tools, or by hand)'; Source = ''; Image = 'images\12-across-the-air-gap.png'; Explain = $script:PatchHowTo }

    [pscustomobject]@{ Title = 'B3. RemoteStatusScript - what runs ON the server'; Source = 'RemoteStatusScript'; Explain = @'
This script block is shipped to each server by Invoke-Command and executed there.
It must be self contained: it cannot see our functions or variables, only the
parameters passed with -ArgumentList.  It reads, with one exception: the scheduled task of an
OS patch run whose run marker says Finished (\WinRMToolkit\OSPatch-<stamp>) is removed - the
result files and the marker stay as the record (F3-03).
  Win32_OperatingSystem       -> caption, last boot time
  HKLM\...\CurrentVersion     -> CurrentBuildNumber + UBR  = e.g. 20348.2322
  Win32_LogicalDisk C:        -> free space
  Get-HotFix                  -> installed KB list (primary "is it installed?" source).  Only CBS
                                 packages still on disk: superseded cumulative updates drop off,
                                 so expect a SHORT list (current LCU, SSU, .NET, a few more).
                                 The date of each is read from the text Windows keeps, not
                                 through the InstalledOn property: that property throws on an
                                 EMPTY date, which Windows gives some updates, and one such
                                 entry failed the whole check.  No date = "unknown date".
  Microsoft.Update.Session    -> Windows Update Agent history = Settings > Update history.
     QueryHistory               Every install attempt ever, newest first (80 shown).  Read from
                                 the local database over COM, nothing goes online.  A KB whose
                                 newest entry is a successful Install counts as installed too.
  Registry keys               -> pending reboot.  HARD signs, always counted:
                                 CBS\RebootPending, CBS\PackagesPending, CBS\RebootInProgress,
                                 WU\RebootRequired, WU\PostRebootReporting, UpdateExeVolatile,
                                 a pending computer rename.
                                 WEAK sign, shown but not counted: PendingFileRenameOperations
                                 (PFRO) = files to rename/delete at next boot because they were
                                 locked.  AV products and installers add to it constantly and it
                                 is often left behind, hence "no (PFRO only, ignored)" in the grid.
  <staging>\software\result-*.txt -> the toolkit's own software runs (topic S7): a result written
                                 since the last boot with RebootRequired=True (exit 3010 / 1641)
                                 = SoftwareRebootPending.  The installer said a reboot completes
                                 it, but with the reboot suppressed Windows may set none of the
                                 flags above.  Kept apart from PendingReboot: it makes the reboot
                                 due (Get-PendingRebootText, Restart-PatchedServers) but does NOT
                                 block OS patches - they go first, one reboot finishes both.
                                 A successful REMOVAL since the last boot without a 3010 =
                                 RebootAdvised ("advised: removed X"), non-critical: an
                                 uninstaller often leaves a service marked for deletion or files
                                 for the next start.  It blocks nothing; the reboot button asks
                                 about such servers separately, No by default.
  \WinRMToolkit\WRT-* tasks   -> SoftwareLate: a software task finished after the tool stopped
                                 watching it (SoftwareTimeoutMin), with no result file yet - or
                                 with the Late=True result file a later run's sweep wrote for it.
                                 Read only; Update-SoftwareLateResults adds its real result to
                                 changes\change-log.csv on the PC while that item's newest row
                                 there is still the UNKNOWN (so once).  A 3010 / 1641 since the
                                 last boot also counts as SoftwareRebootPending.
  ServicingActive            -> somebody is servicing the box right now (another admin, Windows
                                 Update, a previous run).  Blocks installs and reboots.  Counted:
                                 dism.exe or wusa.exe running; TiWorker.exe ONLY while it is burning
                                 CPU (sampled over 2 s - it idles for minutes after routine
                                 maintenance, which is not servicing); the Windows Update agent's
                                 own "installing" flag (IUpdateInstaller.IsBusy).  A "Blocked:
                                 servicing" normally clears within a few minutes - re-check.
  Both update lists are sent as pre-formatted text lines because PowerShell remoting
  flattens nested objects to strings (serialization depth 1).  Every collector in the
  tool follows the same rule: flat text lines out, parsed on the operator PC.
  WHICH KB IS "THE" PATCH LEVEL?  None - the BUILD is.  The UBR (number after the dot in
  20348.5622) changes with every cumulative update and only moves after the reboot.  The
  "Newest hotfixes" column lists all Get-HotFix entries from the latest install date because
  the cumulative update and the .NET cumulative update land on the same day with different KBs.
Run it on THIS machine from the console to see the raw output:   & $RemoteStatusScript $false
'@ }

    [pscustomobject]@{ Title = 'B4. Invoke-Collector - the fan-out engine'; Source = 'Invoke-Collector'; Explain = @'
Every "ask the servers" action in every console is one call to Invoke-Collector: a NAME
(Status, Inventory, Health, Agents, Settings, SecurityPolicy), the self-contained script
block to run, the server list and an optional argument list.
One Invoke-Command with -ComputerName <many> -AsJob gives a parent job with one child job
per server, all running at the same time (up to MaxParallel).  We wait with Wait-PatcherJob
(which keeps the GUI alive and treats only Completed / Failed / Stopped / Disconnected as
finished), then harvest each child:
  * output received  -> reachable: the object is stored as $Results[<Name>][<server>] with
                        Reachable = $true, Error = '', Checked = now
  * no output        -> unreachable: Reachable = $false and the full error text (one line)
If a server answered "Access is denied" to the current login, the tool asks ONCE in the
account window (foreground), assigns the account to those servers and no other, and retries
just them.  Before a call, Confirm-ServerAccount looks at the account its servers take: a
password not entered in this window yet is asked for, an account refused in this window is
not sent, and an account not yet tried logs on to one server first (topic B6).  A server of a domain
outside the forest that Kerberos had no ticket for ("Cannot find the computer"):
Request-DomainAccounts asks ONCE for an account of that domain and retries those servers
(topic B6).  A -Summary block turns the raw result into the one [OK] log line per server
("build 20348.5622, 41 GB free ...").
Get-ServerStatus is a thin wrapper around this for the Status collector - kept by name
because the O/S Patching console and the log lines everybody reads are built on it.
Get-CollectorResult -Name X -Server Y returns the last result or $null; the checks never
read $Results directly.  Only objects that carry a Computer property count as results - a
stray string in the output stream is reported as "unexpected output", not stored.
ALONGSIDE AN INSTALL a collector started from a read-only button skips the servers being
installed on (a WHY line names them) and never offers the credential prompt: the install's
remaining sessions must keep the account the plan was made with.
FAULT FINDING: the CMD line in the log shows exactly what was sent.  Typical errors:
  "WinRM cannot complete the operation"  -> port 5985 (or 5986) blocked or service stopped
  "certificate ... unknown authority",
  "... does not match the CN"            -> WinRMPort is 5986: the listener's certificate must chain to
                                            a CA this PC trusts and carry the FQDN in the group file
  "Access is denied"                     -> account is not an admin on that server; the same with an
                                            admin account on a server whose baseline refuses remote
                                            PowerShell (a hardened domain controller): "; winrm: no"
                                            on its line and let it check itself (topic F9)
  "Kerberos ... "                        -> use the FQDN in the group file.  Do NOT "fix"
                                            it with TrustedHosts=*; that turns off the
                                            check that you are talking to the right server.
  A server of ANOTHER forest gives "Kerberos ... Cannot find the computer" however well its
  name resolves: this login gets no ticket there.  It takes an account of its own domain -
  the tool asks for one (topic B6) - and still no TrustedHosts.
'@ }

    [pscustomobject]@{ Title = 'B5. PICTURE: a status check, step by step'; Source = ''; Image = 'images\4-status-check.png'; Explain = @'
Three lanes: operator PC, the wire, target server.  One Invoke-Command fans out to every
server at once; on each server RemoteStatusScript reads the OS, build, disk, both update
lists, the reboot flags and the servicing processes - read-only, 2-5 seconds - and one
result object comes back per server.  The Health and Security collectors travel exactly the
same road; only the script block differs.  The two branches at the bottom are the only
things that ever go wrong at this stage: "Access is denied" (credential prompt, foreground)
and "no answer" (grey row, Test-WSMan button).
'@ }

    [pscustomobject]@{ Title = 'B6. Credentials - foreground only'; Source = 'Get-PatcherCredential'; Explain = @'
The tool never stores passwords on disk.  An account is asked for in a window of the
toolkit - "Account and password" (Show-AccountPrompt, 20-Console-Patching.ps1) - that stands
in front of the window that asked, which waits for it (Get-ToolkitFrontWindow).  The
credential dialog of Windows (Get-Credential) is no window of the toolkit and can open
behind the GUI: it asks only where no window of the toolkit is on screen.
THE PASSWORD BOX  What is typed is not read as text: Windows copies it into memory of its
own, the SecureString is made from that memory and the memory is wiped
(Read-AccountPromptPassword); the box is emptied before the window goes, also when it is
closed without OK.  The call of Windows for this (SendMessageW) is a type made in memory -
no compiler runs, no file is written.
If you cancel, nothing is kept and the servers the account was for are not asked.  Every
password is cleared from memory when the GUI closes, so nothing is left behind in the
console that started it.
Get-ConnectionArgs builds the same -Port / -SessionOption / -Credential set for every
call so all WinRM traffic is uniform - the Health and Security collectors included.
THE LIST OF ACCOUNTS  Each administrator keeps a list of their own (the Accounts window):
every account by name, assigned to group files, domains, servers by name or every other
server - each of these belongs to one account (Set-AccountTargets).  In the Assign window a
server is typed into the Server box - a part of its name is enough while one server of the
group files has it (Resolve-AccountAssignServer) - or ticked on the O/S Patching tab first; OK
adds a name still in the box (Add-AccountAssignServer).  The names are saved in
settings\accounts\<domain>-<user>.json, never a password (Save-AccountsList), and read again
when another window of the same administrator changed the file (Sync-SavedAccounts).
Get-ServerAccount decides per server, the most particular first: the account assigned to it,
to its domain, to its group file, to every other server, else none - the current login.  A
password is asked for once per window, at the first check that needs it (Confirm-ServerAccount).
Get-ConnectionArgs -ComputerName asks Get-ServerAccount, and refuses - throws - for a server
whose password was not entered or whose account was refused: nothing falls back to another
account.  One call carries one account, so Invoke-Collector asks the servers of each account
in turn (Split-ServersByCredential).
THE FIRST LOGON  An account the operator entered logs on to one server first
(Test-ServerAccount: a call that reads only the server's name), before its other servers are
asked.  Refused there (Test-AccountRefused), it is used no more in this window
(Register-AccountOutcome, $script:AccountTried): a mistyped password costs one failed logon,
not one per server per check, and cannot lock the account out.  The Accounts window tries it
at once when a password is entered or the account is given servers (Invoke-AccountFirstLogon).
Confirm-ServerAccount tries one server at a time, in the order of Get-AccountLogonOrder - a
server that answered its last check first, one that refused the account in this window last -
and sends no logon to a server whose WinRM port takes no connection (Test-ServerPortsOpen).
No verdict from any of them: none is asked in that check, and each says what it answered.
AN ACCOUNT PER DOMAIN  A server of a forest this login has no trust with takes an account of
its own domain.  Request-DomainAccounts asks for one in the foreground - once per domain,
when a server of it got no Kerberos ticket - and Get-PatcherCredential -Domain assigns the
account entered to that domain: used for the servers whose name ends in it and no other.
Kerberos then asks a domain controller of that domain itself: no TrustedHosts.  The Accounts
window shows the list and a summary per group file - never every server (Get-AccountRows,
Get-AccountGroupRows); Forget passwords, or closing the window, forgets every password.
ONE PLACE A PASSWORD LEAVES THIS MEMORY  The Remote Desktop view of the Shared Links tab hands
the logon of one server to the credential store of the Windows session - for one start of the
Remote Desktop program, for this session only, never to disk - and takes it back (topic P3).
'@ }

    [pscustomobject]@{ Title = 'B7. Test-ServerWinRM - the no-auth check'; Source = 'Test-ServerWinRM'; Explain = @'
Test-WSMan sends a WS-Management "Identify" request.  WinRM answers it anonymously,
which is why "winrm get/enumerate" style calls worked without credentials in testing.
It proves: DNS resolves, the WinRM port is open, the WinRM service is running - and on 5986
that the listener's certificate is trusted here, because the probe goes with -UseSSL too.
It does NOT prove you are allowed in - that needs Invoke-Command.
'@ }

    [pscustomobject]@{ Title = 'B8. Confirm-SafetyChecks - the pre-action confirmations'; Source = 'Confirm-SafetyChecks'; Explain = @'
One Yes/No pop-up per step switched on in SafetyChecks (the Settings tab, first box), asked in
the list's order before every OS patch install, software install / update and removal:
   "Has a VMware SNAPSHOT been taken of every server below?"          on by default
   "Is TRELLIX SOLIDCORE in UPDATE MODE on every server below ...?"   on by default
   "Does AIRLOCK allow this change on every server below ...?"        offered, off by default
   ... and any step the operator adds (a backup job, a monitoring maintenance window).
Each names the servers; its title says "SAFETY CHECK 2 of 3 - <step>".  The default button is
No, so pressing Enter by accident can never approve.  -Activity names what is aborted (patching,
a software change, a removal); the questions are the same for all three.  With every step
switched off nothing is asked, and the log says so in a WARN line.
Any No -> the step's own "after a No" text, the function returns $false at once (the later
steps are not asked), Install-PatchOnServers returns without
opening a single session, and an [ERROR] ABORTED line with the operator's name goes in
the log.  With many servers the pop-up becomes a scrollable window with the same buttons.
A LESSON FROM THE REVIEW: a MessageBox RETURNS the button pressed.  The first version
showed an extra "Patching aborted" box without capturing its result, so the function
returned @('OK', $false) - which PowerShell treats as TRUE - and the install went ahead
after a No.  Every pop-up whose answer is not needed is now written  $null = Show-...
and the caller checks for a real [bool] $true.  Watch for this pattern in any script.
'@ }

    [pscustomobject]@{ Title = 'B9. Get-PatchVerdict - can it be installed?'; Source = 'Get-PatchVerdict'; Explain = @'
ONE function decides, and both the grid cell and the install plan call it, so they can
never disagree.  For every (server, file) pair, in this order:
  an open run on the server      -> INSTALLING (n min) for its KBs, Blocked: installing for the
                                     rest; RUN UNKNOWN / Blocked: run unknown once it ended without
                                     a result (settings\patch-runs.json - also with no status yet)
  not checked / unreachable      -> no verdict yet / "?"
  KB in Get-HotFix               -> Installed
  server build >= the KB's build -> Installed (build)   (a later cumulative update already contains it;
                                     the build a file brings is read from inside it - TargetUbr - and
                                     data\product-patches.psd1 answers for a file that does not give it)
  KB in Windows Update history   -> Installed (history)  (unless the build is BELOW the KB's: removed again)
  report-only patch type         -> By hand  (SQL, Exchange, Other: the tool never installs these)
  a Dynamic Update (Safe OS)     -> Blocked: dynamic update  (a package for setup media and WinRE,
                                     read from the manifest inside: Kind; a running server's reboot
                                     undoes it - field test 2026-11)
  .NET file for another line     -> Not applicable  (the inventory's .NET line differs from the file's)
  pending reboot                 -> Blocked: reboot      (0x800F0922 territory otherwise)
  dism / TiWorker / wusa running -> Blocked: servicing   (re-check in a minute)
  Solidcore enforcing / unread   -> Blocked: Solidcore   (now OR on reboot; RequireSolidcoreUpdateMode)
  free space < MinFreeGB         -> Blocked: disk
  signature not Valid/Microsoft  -> Blocked: signature
  target build unknown           -> Blocked: OS unknown  (unless AllowUnknownTargetBuild, or a .NET
                                     rollup whose OS line is known)
  build does not match the server-> Blocked: wrong OS
  otherwise                      -> READY, or READY (staged) when the file is already on the server
New-PatchPlan turns the verdicts into the plan rows that are shown and logged.
The Help button on the O/S Patching tab (Get-PatchingHelpHtml, lib\20-Console-Patching.ps1)
draws every one of these cells the way the grid colours them, with the next step.
'@ }

    [pscustomobject]@{ Title = 'B10. Install-PatchOnServers - the orchestration'; Source = 'Install-PatchOnServers'; Explain = @'
  1. Fresh status check, duplicates by real computer name removed
  2. New-PatchPlan, logged line by line
  3. Plan pop-up (OK/Cancel), then the change record (S9): reference, approver, window
  4. Safety pop-up 1 - VMware snapshot        (strict: anything but a real $true aborts)
  5. Safety pop-up 2 - Trellix Solidcore Update Mode (the status check already read the
     mode: "Blocked: Solidcore" never reaches the plan; this is the human's word on top)
  6. Status check AGAIN - the pop-ups may have been open for minutes; any pair that is
     no longer READY is dropped.  With "Stop the Trellix Agent services first" ticked (off at
     start) the two ePO agent services are now set to Disabled and stopped on each server
     (Invoke-TrellixAgentChange, under the install's change record; a server where that
     fails is dropped - B18).  Then, one server at a time: New-PSSession,
     RemoteStagingScript (C:\WinRMToolkit must be a real folder owned by admins; ACL
     locked to SYSTEM + Administrators), Copy-FileToSession ...
  7. ... and the moment that server's copy is verified, RemoteInstallLaunchScript writes
     install-<stamp>.ps1 (New-InstallTaskScript: this run's files, hashes, operator and
     change reference as literals, then the body of RemoteInstallScript) into the staging
     folder and starts it as the one-shot SYSTEM task \WinRMToolkit\OSPatch-<stamp> - so
     server 1 is already installing while server 2 is being copied, and the install
     belongs to the SERVER from then on: this session, this tool, this PC can go away.
     The run is noted in settings\patch-runs.json (Set-InstallFlag): the row turns cyan,
     the KB cell says INSTALLING, Get-PatchVerdict refuses another install meanwhile, and
     the note survives a restart of the tool.  The session is closed at once.
  8. Watch-PatchRuns, while "Auto-check status" is ticked: every N s (the field next to
     the box, changeable mid-run) RemoteRunStateScript reports the task's state, the run
     marker, the result files and the CBS progress; Resolve-InstallRun turns that into
     finished / running / unknown and Complete-InstallRun records a finished run (RESULT
     lines, change-log rows, flag cleared).  Unticking the box, "Let the servers go" on the
     status bar or InstallTimeoutMin end the watch - nothing stops on the server.  Ticking
     the box again (Request-PatchWatch) watches the open runs again (Resume-PatchWatch,
     after the action running then, if one is).  Any
     later status check (Update-InstallFlagsFromStatus, from RemoteStatusScript's
     PatchRuns / PatchResults lines) finishes the record - today, tomorrow, after a restart.
     A run that ended without a result stays flagged RUN UNKNOWN (purple) until "Analyse a
     failure" has looked at the server; the finish pop-up offers that at once.
     The open runs are ONE file for every window (F10), so a look judges a run only when it
     could know it: a run noted later than two minutes before the servers were asked (-Asked)
     is 'early' - nothing is recorded, the next look reads it.  A run whose note is gone at a
     look was recorded by another window: the watch lets it go and writes nothing twice.
  9. Fresh status check; a run the watch let go that finished meanwhile is recorded by it and
     joins the run's results (Get-ServerStatusWithRunResults); the results of a run another
     window recorded are read from the same status and counted, with a line that says so -
     one summary pop-up with one count (Show-InstallOutcome), one INSTALL FINISHED line.
     A ticked update that waited (one update per server per run) is named there and in
     the log as STILL TO INSTALL, with what the fresh status says of it: ready now, or
     after the reboot (Get-InstallNextSteps) - a servicing stack update leaves no reboot
     pending, so the cumulative update can follow at once

WHAT A GROUP RUN LOOKS LIKE (say 10 servers, one LCU)
  * Copies are sequential: about 3 min each at the default MaxEnvelopeSizekb (30 min for
    ten; STAGE the files ahead of the window and the window itself has no copy).  Each server's
    install starts as soon as its own copy is done, so by the time the last copy finishes
    the first servers are usually complete.
  * The log during the wait: ONE summary line every 45 s -
      "12 min elapsed - 7 servers installing, dism.exe alive on 7: CBS progress 23%..81% (avg 55%) on 6 of them"
    plus one line per server every ProgressDetailEveryMin (5 min).  With 3 servers or
    fewer the per-server line appears every poll.  The Patch-o-meter shows the average.
  * Then one RESULT line per server/KB, a fresh status check, and the summary pop-up.
  * While all that runs, every read-only button in every console still works (status
    checks, Health checks, Security audits, reports, details); PATCH IT!, Reboot, Reload
    and the credential buttons stay locked until the run finishes.
'@ }

    [pscustomobject]@{ Title = 'B11. Copy-FileToSession - the file goes over in slices'; Source = 'Copy-FileToSession'; Explain = @'
WHY NOT Copy-Item -ToSession?  Every WinRM request must fit inside the server's
MaxEnvelopeSizekb (default 500 KB).  Copy-Item -ToSession in PowerShell 5.1 sends
bigger requests and dies with "...exceeded the configured MaxEnvelopeSize quota".
WHAT WE DO INSTEAD
  1. Ask the server (RemoteFileInfoScript): is the file there, how big, and its
     MaxEnvelopeSizekb.  Only when the sizes match is the remote file hashed.
  2. Same size + same hash  -> nothing to copy.   Smaller -> resume from that byte.
  3. Slice size = 65% of the envelope, shrunk by the Base64 overhead (x1.37), rounded
     down to 16 KB: with the default 500 KB that is 224 KB per round trip.  Each slice is
     Base64 text passed as an argument to RemoteWriteSliceScript, which appends it.
  4. If the server still says "too big", the slice is halved and the copy resumes
     (six attempts, then a clear error naming the last slice size).
  5. Afterwards both sides hash the file; a mismatch DELETES the staged file and throws,
     so the next run starts clean and nothing is ever installed from a bad copy.
SPEED  A 560 MB LCU is ~2560 round trips; on a LAN that is a few minutes.  The slice size
follows whatever MaxEnvelopeSizekb the server has; the tool never changes it or suggests
changing it - it is the server owner's WinRM configuration.  (It limits one WinRM message,
not network frames: TCP splits every message into normal-sized segments either way.)  The
status bar shows MB sent and MB/s; the Patch-o-meter shows the percentage.
WITHOUT A SESSION  Pass no -Session and it copies locally through the same code path:
   Copy-FileToSession -Path .\patches\Windows\x.msu -Destination C:\Temp\x.msu -SliceKB 64
'@ }

    [pscustomobject]@{ Title = 'B12. PICTURE: an install, step by step'; Source = ''; Image = 'images\5-install-flow.png'; Explain = @'
The eight steps of PATCH IT!, left = operator PC, right = what runs on the server.  Step 2
is the only place a human says "go" (plan, change record, confirmations).  Step 3 re-checks
the servers, stops the Trellix Agent services (the box) and locks down the staging folder;
4 is the slice copy with its SHA256 check; 5 hands the install to the server as a one-shot
SYSTEM task - its guards (nothing else servicing, not even another toolkit task; Windows
Installer idle; no pending reboot; hash and signature re-checked), then expand + DISM, run
there whatever happens to this window.  Step 6 is the
watch while Auto-check is ticked (every N s, the field next to the box), step 7 the exit
codes and the result file - read now or by any later status check - and step 8 the reboot
button with its own guards.
'@ }

    [pscustomobject]@{ Title = 'B13. RemoteInstallScript - DISM on the server'; Source = 'RemoteInstallScript'; Explain = @'
WHY NOT wusa.exe?  Windows Update Standalone Installer refuses to run inside a WinRM
session (exit code 5 / 0x80070005).  DISM does not care.
GUARDS, in order, before anything is touched (each one throws = that KB is "failed"):
  1. dism.exe / TiWorker.exe / wusa.exe already running  -> somebody else is servicing
  2. hard pending-reboot keys set                         -> reboot first
  3. SHA256 of the staged file == the hash we copied       -> nobody swapped the file
  4. Get-AuthenticodeSignature Valid and signed by Microsoft (RequireValidSignature)
THEN
  expand.exe -F:* file.msu C:\WinRMToolkit\extract-KBxxxx-abcdef\   (unpack the container;
     the 6-char suffix comes from the file name so two files with one KB never collide)
  dism.exe /Online /Add-Package /PackagePath:<the .cab> /NoRestart /Quiet /LogPath:...
WSUSSCAN.cab is skipped (metadata only).  If a separate SSU cab exists it goes first.
A plain .cab in patches\Windows\ is passed straight to DISM.  .NET cumulative updates from
patches\DotNet\ take exactly the same road.
EXIT CODES (also in the log, one line per package):
  0           installed, no reboot needed - then the KB must be in Get-HotFix or the
              servicing store, else FAILED: a .NET rollup for another build goes in as
              an empty wrapper with exit 0 (field, 2026-11), and a cumulative update
              older than the server's is "Superseded" to CBS - nothing done, exit 0
              (field, 2026-12).  The message gives both causes and the server's build
  3010        installed, REBOOT REQUIRED  (success!)
  0x800F081E  NOT APPLICABLE - wrong Windows build, missing prerequisite, or a newer
              update that replaces it is already installed (failure)
  0x800F0922  failed - usually pending reboot, missing SSU, or full System Reserved partition
  anything else -> the last Error lines of the DISM log are copied into our log
If the SSU went in and the LCU then failed, the message starts with "PARTIAL" and lists
the packages that did install.
WHAT "STILL GOING" LOOKS LIKE  The DISM log (C:\WinRMToolkit\dism-KBxxxx-*.log) shows the
SSU install, then the LCU start, then "CBS session options=0x100!" - and then NOTHING for
the whole install, which is 10-30 minutes.  That silence is normal: CBS is doing the work
and writes its progress to C:\Windows\Logs\CBS\CBS.log as "Percent progress: NN".  The
tool reads that line every 45 s and logs it, together with whether dism.exe and TiWorker
are still busy.  To check by hand on the server:
   Get-Process dism, TiWorker
   Get-Content C:\Windows\Logs\CBS\CBS.log -Tail 3000 | Select-String 'Percent progress' | Select-Object -Last 1
AFTERWARDS the server writes C:\WinRMToolkit\result-KBxxxx-*.txt and Application event
900 (source OfflinePatcher) with the operator, KB and result - so the outcome survives a
lost connection.  On success the staged file and extract folder are deleted
(CleanupStaging); on failure they are kept, together with the DISM log, for you.
'@ }

    [pscustomobject]@{ Title = 'B14. PICTURE: what lands on the target server'; Source = ''; Image = 'images\6-endpoint-layout.png'; Explain = @'
Everything you will find on an endpoint during and after a patch: C:\WinRMToolkit\ and
what is inside the extracted MSU, the DISM log, the result file and the CBS log, the
registry keys the reboot flags and the build come from, the process chain while DISM
runs, the Application event the tool writes, and the two WinRM settings on the server
that matter.  Use it when you RDP to a server to look.  The Health and Security consoles
leave nothing of their own behind - no folder, no file, no event of the tool's.  What any
WinRM connection leaves: your profile folder on the server and logon events 4624 / 4672;
the Settings collector's feature query also writes to DISM's own log, and the secedit
export is deleted again before the collector returns.
'@ }

    [pscustomobject]@{ Title = 'B15. Restart-PatchedServers - reboot button'; Source = 'Restart-PatchedServers'; Explain = @'
Never automatic, and no longer "reboot whatever is ticked":
  1. A fresh status check of the ticked servers (duplicates removed).  A server whose OS
     patch run is still open (INSTALLING) is named and left alone - never rebooted from here.
  2. Servers that are PENDING A REBOOT are listed in a Yes/No pop-up (default No).
     Servers where a reboot is only ADVISED (software removed since the last boot) get their
     own Yes/No, default No.
  3. Servers that are NOT pending a reboot are listed in a SECOND pop-up and need their
     own explicit Yes - they are never rebooted by accident alongside the others.
  3b. With RequireSolidcoreUpdateMode, servers whose Trellix Solidcore is enforcing (or
     unreadable) are named in one more Yes/No: the update would be rolled back at this boot.
  4. The change record (S9) for the reboot - Cancel = no reboot.  One reboot finishes the OS
     patches and any software update that returned 3010 (the Software console's reboot
     button is this same function).
     Then who is logged on (Request-RebootNotice): Get-LoggedOnUsers runs quser on the
     servers about to restart (RemoteLoggedOnScript, read-only; the answer is never saved).
     Nobody anywhere = on with the reboot.  Otherwise New-RebootSessionsDialog lists the
     console and Remote Desktop sessions with three buttons: "Message, reboot in 60 s" (the
     message, offered by Get-RebootNoticeText with the change in it, goes to every session
     on those servers - msg.exe - and their restart begins RebootGraceSec later), "Reboot
     now" (as always, no message) and "Abort" (no reboot; the change log says so).  A server
     that could not be asked counts as one with someone on it.
  5. On each server RemoteRebootScript refuses while servicing is really happening: dism,
     wusa or expand running, TiWorker actively using CPU, the Windows Update agent installing,
     or a toolkit task running in \WinRMToolkit\ (a
     reboot in the middle of CBS servicing is how a server ends up half patched), then
     schedules the restart with shutdown.exe /r /t 10 so the call returns before the
     connection drops - which is why the old Restart-Computer call sometimes logged
     "failed" for a server that was in fact rebooting.  The message to the people logged on
     (msg.exe) is sent after shutdown.exe has taken the restart, never before.
  6. The toolkit PC itself (Test-ThisComputer, lib\03-Groups.ps1: localhost, 127.0.0.1, its
     name, its FQDN) is a managed server like any other, but nothing goes over WinRM to it:
     Invoke-Collector runs the collector here as a local background job (Start-Job),
     New-ToolkitSession hands the install and the software runs a LOCAL session marker that
     Invoke-RemoteBlock and Copy-FileToSession serve on this PC (a plain Copy-Item instead of
     slices), and Invoke-ToolkitCommand runs the reboot and the Trellix Agent script blocks in
     this process.  No listener on the toolkit PC, no loopback rights.  Its restart closes the
     toolkit, so the usual Reboot? question names it as this computer, it is sent last with a
     60 s countdown (shutdown /a cancels it), and the log and the change log are written first.
     The open run is on record (settings\patch-runs.json); the next status check after the
     toolkit is started again finishes it.  Every status check logs a WHY line for it.
     The local job has this window's rights.  A window not started with "Run as
     administrator" is refused the Security log, RSoP, the audit policy and the user rights
     on this PC, so Invoke-Collector marks every answer read here with Elevated (True or
     False).  Get-UnelevatedNote turns a False into the reason the rows and the checks show
     ("NOT ALL READ ..."), and the status check writes a WARN line.  A server read over
     WinRM carries no such mark: there an administrator gets all of them.
     The window says it too: New-ConsoleBanner puts NOT ELEVATED in the top right corner of
     every console while the window has no administrator rights; a click opens
     Get-UnelevatedHelpHtml, the page of what is not read and not done here
     (Show-UnelevatedHelp).
  7. AFTER THE REBOOT THE CHECK RUNS BY ITSELF (Start-RebootWatch, right under this function).
     Each server a reboot went to gets an entry in $script:RebootWatch: its status from just
     before the request (the boot time, and the updates a run installed with success since
     the server last started that are not in place yet - a result from before that start is
     the story of an earlier restart), the console the button was pressed in, and when the
     first look is due (RebootCheckAfterSec, 20 s).  A WinForms timer (5 s) calls
     Invoke-RebootWatchTick:
       - Get-RebootProbeAnswer reads the TCP connect to the WinRM port that the last look
         asked for and asks for the next one - never a wait, never a login;
       - a server is back when it answered two looks in a row after having been away, or
         still answers 90 s after the request (asked once: a restart quicker than the looks);
       - Invoke-RebootWatchCheck then runs the status check without a credential prompt and,
         for the servers whose boot time moved (Test-RebootSeen), the console's own check:
         the inventory for O/S Patching, Update-SoftwareFacts for Software - through
         Invoke-GuiAction, and only while no other action runs and no loading box is up
         (a pass of the timer also runs between two items of such a box);
       - Complete-RebootWatch writes the server's line (updates installed / NOT on the
         server, reboot pending or not) and ends its watch - also when a Check button or
         another window's result showed the later boot first.
     A server that answered with its old boot time has not restarted: it stays watched and is
     asked again only after it has been away.  A server whose port answers while the check
     does not get through (a login refused, Windows not ready yet) is tried again after a
     pause that doubles each time, five minutes at the most.  RebootWatchMin (30) ends a
     watch with a WARN line that says which of the three it was.  The grids say "restarting"
     in the WinRM cell meanwhile (Test-RebootWatched).
     Nothing in the watch restarts anything.
The shutdown comment, Application event 920 and C:\WinRMToolkit\change-log.txt carry the reference.  Every REBOOT line in the log names the operator.  The stored status for that server is
thrown away because it is now stale.
'@ }

    [pscustomobject]@{ Title = 'B16. RemoteInventoryScript - roles, software, SQL and Exchange'; Source = 'RemoteInventoryScript'; Explain = @'
The Inventory collector (run by every Patching status check - it always rides along - and by
the Software, Health and Security consoles) reads, read-only:
  Products     both Uninstall registry hives: Name|Version|Publisher|InstallDate|Location|
               KeyName|MSI|Quiet|Hive (the last four tell the Software console's UNINSTALL
               how, and in which hive: 7-Zip x64 and x86 share the key name "7-Zip")
               (capped at MaxProducts) - the raw material for software currency, dormant
               software and SOE standards
  Features     Get-WindowsFeature: installed roles and features (AD-Domain-Services tells the
               checks "this is a domain controller")
  .NET         the Release value under NDP\v4\Full -> 4.8 / 4.8.1, plus .NET runtimes found
  SqlInstances registry: instance name, version, patch level, edition (report only)
  Exchange     ExSetup.exe version (report only)
  Services     Name|Display|StartMode|State|Account|Path   (also used by SOE and security)
  Processes    running image names   (dormant-software evidence, agent detection)
  Tasks        Path|Name|State|Result|LastRun|Action
Get-RoleSummary turns Features into "IIS, SQL, .NET 4.8.1" for the grid; Get-SoftwareRows
compares Products with data\known-apps.psd1, with the software library (a registered package
covers its product: Get-SoftwareLibraryReference) and with the rest of the fleet:
  Current      at or above the Latest version in the catalogue or the library's installer
               (or the newest in the fleet)
  Behind       a newer version is known, the library holds a newer installer, or another
               server runs a newer one
  Stale        installed long ago and nothing newer anywhere - verify with the owner; also an
               unknown product installed over UnknownStaleMonths (6) ago: updates likely waiting
  Ageing       an unknown product installed over UnknownAgeingMonths (12) ago: updates probably
               waiting, or no longer maintained - a cessation risk; confirm a patch source
  End of life  the catalogue's EOL date has passed
  Unknown      not in the catalogue, only one version in the fleet, installed recently
Keep data\known-apps.psd1 fresh by hand (it carries an AsOf date); the tool never goes online.
'@ }

    [pscustomobject]@{ Title = 'B17. Analyse a failure - where did it break?'; Source = 'RemoteFailureAnalysisScript'; Explain = @'
Field test, October 2026: an update installed (exit 3010), was rolled back at the reboot
(CBS.log full of poqexec.exe errors), and the second update of the run failed on the
pending reboot - with Trellix Solidcore in Update Mode by ePO's account.  Nobody could say
which control had denied what.  Three things came out of it:

  1. The Solidcore column (RemoteStatusScript runs "sadmin status", the one command the
     CLI answers in lockdown; Get-SolidcoreInfo reads the lines): the mode now and the mode
     ON REBOOT.  Enabled on either = "Blocked: Solidcore" on every KB and a separate Yes on
     the reboot button - the pending operations run at the boot under the on-reboot mode,
     and a Solidifier that is enforcing then denies poqexec.exe.  Read-only: the Update
     Mode task in ePO changes the mode, never the tool.
  2. One patch per server per run (Limit-PlanToOnePatch; always since 2.4, a Settings box
     until 2.3): the first ready file goes, the next waits for the next run.  "First" is by
     what the package is (Kind, read from the manifest inside each file): a separate
     servicing stack update, then the cumulative update, then other Windows files, then
     .NET - never the smallest file first.  A separate servicing stack update of Server
     2016 names only its KB in the .xml of the .msu; Read-PatchTargetBuild then reads the
     update.mum inside its cab, where the package is marked selfUpdate="true"
     (Get-PatchKindFromText).  In the field (2026-11) a Dynamic Update went first for
     being the smallest and the reboot undid it, the servicing stack it needed being inside
     the cumulative update still waiting; a Dynamic Update is now Blocked: dynamic update
     and never installed.
  3. This page.  "Analyse a failure (ticked)" runs RemoteFailureAnalysisScript on the
     server (read-only, lib\21-Patching-Analysis.ps1) and brings back, for the last
     AnalysisHoursBack (72) hours:
       result-*.txt and dism-*.log   the tool's own records of each install
       CBS.log                       every Error line, every poqexec / Startup / rollback line
       the Setup event log           per package: reached Installed, or failed - and when
       the Windows Update history    with the HResult this time
       System log 6005/6006/6008/1074/41   boots, shutdowns, who asked for the restart
       solidcore.log                 every denied / blocked line with the process and the
                                     feature that denied it; the update-mode markers
       Application + System          events from McAfee, Trellix, Solidcore, Defender,
                                     CrowdStrike ... and the toolkit's own (OfflinePatcher)
       the state now                 pending-reboot flags, pending.xml, sadmin status
     Get-FailureFindings turns that into findings, worst first, each with WHERE it broke
     (the tool's run / at the boot / Trellix Solidcore / a security product / Windows
     Update / the state now), the evidence line and the next step; Get-FailureTimeline
     puts every dated line from every source on one list.  The page (Get-FailureAnalysisHtml)
     opens in the details window and is saved to reports\Analysis-<server>-<stamp>.html for
     the ticket.  The rules that matter most:
       - a package "successfully changed to the Installed state" in the Setup log and then
         a failure for the same KB = ROLLED BACK (red, "at the boot")
       - poqexec.exe lines with an error in CBS.log = the pending operations failed; with
         0x80070005 / ERROR_ACCESS_DENIED the text says a control denied them
       - a Solidcore line that denies poqexec / TrustedInstaller / TiWorker / dism = the
         smoking gun, with the feature named - the line the ePO team needs
       - a 3010 result followed by a failure that mentions a pending reboot = the second
         file of one run was refused by the first one's reboot flag
     Every source is also shown as the server gave it, so nothing is hidden behind a rule.
'@ }

    [pscustomobject]@{ Title = 'B18. The Trellix Agent services - stopped before, started after'; Source = 'Set-TrellixAgentOnServers'; Explain = @'
Field test, October 2026, second finding: the OS patch install only completed with the two
Trellix Agent (ePO agent) services - masvc "Trellix Agent Service" and macmnsvc "Trellix
Agent Common Services" - set to Disabled and stopped.  Most likely an ATP policy; the ePO
server kept no log of what the agent did and the client reports component status only, so
the cause stays open.  The tool therefore handles the two services, and nothing else of
Trellix (the Solidcore mode is read, never changed):

  the column      RemoteStatusScript sends one 'Name|DisplayName|State|StartMode' line per
                  service (TrellixAgentLines); Get-TrellixAgentInfo (04-Patches) reads them
                  into running / stopped / mixed and the cell text - Running (Auto), STOPPED
                  (Disabled), MIXED: ...  Stopped or mixed = the cell is orange in both
                  consoles, Get-ServerStatus writes a WARN line, a scan from the toolbar adds
                  a pop-up (Show-TrellixAgentWarning): ePO hears nothing from that server.
  the box         "Stop the Trellix Agent services first" on the O/S Patching and Software
                  tabs, unticked at start (StopTrellixAgentForInstall, Settings tab: tick it
                  there where the agent blocks installs).  Test-TrellixStopOn reads the tab's box.
                  PATCH IT! and INSTALL / UPDATE call Invoke-TrellixAgentChange -Mode stop
                  right after their second status check, under the install's own change
                  record: a server where the stop fails is not installed (fail closed; the
                  result row says why).  STAGE ONLY and UNINSTALL never touch the services.
  the buttons     "Start Trellix Agent (ticked)" and "Stop Trellix Agent (ticked)", wheat,
                  on both tabs: Set-TrellixAgentOnServers (below) - fresh status, the servers
                  it applies to (no agent / already so / unreachable are skipped; Start is
                  refused while an OS patch run is still open), one Yes/No naming them with
                  No as the default, Request-ChangeRecord for 'Trellix Agent services'
                  (Maintenance by default), the change, a fresh status, the summary.
  on the server   RemoteTrellixAgentScript: stop = Set-Service Disabled first (so nothing
                  starts them again, least of all the boot), then Stop-Service and a wait of
                  up to 90 s; start = Automatic on both first (a dependency must be
                  startable), then Start-Service and the wait.  Each service on its own; an
                  "access is denied" is reported with the hint that the agent's self-
                  protection may be on (an ePO policy).  The state is read back and sent; a
                  change writes Application event 940 and the line in change-log.txt.
  the reminder    Restart-PatchedServers names every rebooted server whose agent is disabled
                  ("start them when it is back"), Show-InstallOutcome counts them, the
                  Patching report keeps such a server off green.
  not used here   TrellixInUse off (Settings tab, Test-TrellixInUse): the grids leave out the
                  Solidcore and Trellix Agent columns as they are built; the boxes and buttons
                  are panel bands (Add-PanelBand) that Update-TrellixShown hides, moving what is
                  below up so no gap is left; Test-TrellixStopOn says no; Get-TrellixStoppedServers
                  names none, so the WARN line, the scan pop-up, the reboot reminder and the
                  outcome count go quiet; Get-SafetyChecks leaves a Trellix confirmation out; the
                  Help pages drop their Trellix rows and columns.  The Solidcore guard stays: it
                  acts only where Solidcore is found.
'@ }

    # =================================================================  PART S - SOFTWARE CONSOLE AND CHANGE RECORDS
    [pscustomobject]@{ Title = 'S1. The Software console - deploy, update, remove'; Source = 'Install-SoftwareOnServers'; Explain = @'
WHAT IT IS FOR
  Third-party software handled the way OS patches are: a new version is staged ahead of the
  change window, installed with the reboot SUPPRESSED, and the one reboot that finishes the
  OS patches finishes the software too.  The first package is VMware Tools, deployed by this
  tool instead of vCenter-managed upgrades.  Old or dormant software can be removed.

WHAT DECIDES WHAT
  data\software-packages.psd1   the only source of a command line: per package the folder,
                                the file pattern, the version source, the signer, the
                                allowed modes (Install, Update, Uninstall), the hardware it
                                needs, and the exact silent arguments
  software\<package Id>\        the installer files; each one is vetted (version, signer,
                                SHA256, reboot suppression) before it can be ticked
  Get-SoftwareVerdict           per server x installer: INSTALL / UPDATE / Installed /
                                N/A (hardware) / Blocked / Remove x first / Task running -
                                grid, plan, report
  Get-UninstallVerdict          per product: MSI / quiet string / by hand / Protected / SOE

THE RUN (Install-SoftwareOnServers, below)
  1. Fresh facts: status, inventory and the software state (hardware, staged files, tasks)
  2. The plan (OK / Cancel), every server x installer with the reason
  3. The change record (S9) - Cancel = nothing happens
  4. The pre-action confirmations (B8) - No = an "aborted" row in the change log, nothing happens
  5. The facts AGAIN; anything that changed is dropped; "approved - starting" rows written
  6. Per server: a session, the locked staging folders, the verified copy
  7. Invoke-SoftwareRun: the run script queues the items as tasks (S6); polls collect the
     results and start the next item (S7); each result goes to the log and the change log
  8. A fresh inventory, so the grid shows the new versions
  STAGE ONLY stops after step 6 and asks for the plan only: nothing is installed.
  UNINSTALL (Uninstall-SoftwareOnServers) has the same steps without the copy, and a third
  confirmation that names every product, flagging the ones a service, process or task uses.
'@ }

    [pscustomobject]@{ Title = 'S2. PICTURE: a software run, step by step'; Source = ''; Image = 'images\11-software-run.png'; Explain = @'
The operator PC on the left, the server on the right, in the order things happen.  Steps 1
and 2 never touch a server.  From step 5 on, the server does the work as one-shot SYSTEM
tasks, so a dropped connection (the VMware Tools installer replaces the network driver) does
not stop it: step 6 reconnects and reads the result, from the result file if the answer was
lost.  Step 8 is the O/S Patching console's reboot, shared by both consoles.
'@ }

    [pscustomobject]@{ Title = 'S3. Finding software - the companion tools, VMware Tools first'; Source = ''; Image = 'images\12-across-the-air-gap.png'; Explain = 'set by 50-Console-Software.ps1 ($SoftwareHowTo)' }

    [pscustomobject]@{ Title = 'S4. Get-SoftwarePackageFiles - vetting the installers'; Source = 'Get-SoftwarePackageFiles'; Explain = @'
The scan reads every folder under software\ - any name, spaces and sub-folders included.  A
package claims the files in its folder (Folder, else its Id) that match its FilePattern; any
other .msi or .exe is NEW (topic S10) and other file types are listed as not usable.  For
each claimed file it works out, once per file version (name, size, time) - and keeps it in
software\_info\vetting-cache.json (Read- / Save-SoftwareVettingCache), so a big library is
not read in full at every start, and the log names only new or blocked files:
  Version     from the file name (VersionRegex: VMware-tools-12.5.4-24964629-x64.exe gives
              12.5.4 - the build number is matched, not captured) or from inside the file
              (an MSI's ProductVersion through the Windows Installer COM object)
  Signature   Get-AuthenticodeSignature: Valid, and the signer's O= one of Signers
              (VMware or Broadcom for VMware Tools); AllowUnsigned only for an MSI that
              carries no signature: an internal one, or 7-Zip, whose author signs nothing
  SHA256      checked again on the server before the installer runs
  Refuses     an .msi only (Get-MsiRefusals): the Uninstall keys its own launch conditions name
              as a copy it will not install over - Wireshark's .msi names the key its .exe
              installer writes.  Read from the LaunchCondition, AppSearch and RegLocator tables.
  OwnEntry    an .msi only (Get-MsiOwnEntry): it carries the product's files and lists them under
              its own entry in Programs and Features (rows in its File table, entry not hidden).
              Not so for an .msi that only starts another setup program (Firefox, Chrome, Edge).
  Setup       an .exe only (Get-SetupProgram): the setup program the file names, '' = none
Get-SoftwarePackageBlock gives the reason a file cannot be used: no readable version, a bad
or foreign signature, a mode list without Install or Update, or - for an .exe - arguments
that do not suppress the reboot (REBOOT=R, REBOOT=ReallySuppress or /norestart), or a setup
program that has no switch to hold a restart back (NSIS: refused whatever is typed).  A blocked
file stays in the list with its reason and every cell for it reads "Blocked: file".
On a server each package stages into its own folder, C:\WinRMToolkit\software\<Id>\ (spaces as _),
so two installers that are both called setup.exe never share a path.
'@ }

    [pscustomobject]@{ Title = 'S5. Get-SoftwareVerdict - install, update or leave alone'; Source = 'Get-SoftwareVerdict'; Explain = @'
The Software twin of Get-PatchVerdict: ONE function, called by the grid, the plan, the
details page and the report.  For one server and one installer file, in this order:
  no inventory / unreachable       -> not checked / ?
  the file is blocked              -> Blocked: file
  Requires and hardware not read   -> not checked   (press Check)
  Requires and other hardware      -> N/A (hardware)  (VMware Tools on a physical server)
  installed, newer than the file   -> Newer x
  installed, the file's version    -> Installed x
  installed, older, Update allowed -> UPDATE -> y     (Go)
  installed, older, no Update      -> Behind
  not installed, Install allowed   -> INSTALL y       (Go)
  not installed, Update only       -> Not installed
  INSTALL / UPDATE, but the server has a copy from another installer: one the .msi itself
  refuses to run over (Refuses), or one under Match that Windows Installer did not register
  while the .msi brings its own entry (OwnEntry) - it would go in beside that copy
                                   -> Remove x first  (no Go; that copy goes first: UNINSTALL
                                      where Get-UninstallVerdict allows it, else by hand)
  a toolkit task running there     -> Task running    (no Go)
  "(staged)" is added when the same file (name and size) is already in C:\WinRMToolkit\software.
The installed version comes from the Inventory collector's Uninstall keys (Match against the
DisplayName); the hardware from the SoftwareState collector (Win32_ComputerSystem).
'@ }

    [pscustomobject]@{ Title = 'S6. RemoteSoftwareRunScript - one SYSTEM task per item'; Source = 'RemoteSoftwareRunScript'; Explain = @'
WHY A SCHEDULED TASK AND NOT THE SESSION?
  The VMware Tools installer replaces the VMXNET3 network driver: the WinRM connection drops
  for a few seconds and anything running inside the session would die with it.  A one-shot
  task in \WinRMToolkit\ runs as SYSTEM with a full token, independent of the connection.
GUARDS, ONCE PER SERVER
  no toolkit task running, no queue of another run (under 3 h old), nothing servicing (dism,
  wusa, a busy TiWorker, the Windows Update agent), Windows Installer idle (the
  Global\_MSIExecute mutex), MinFreeGB free on C:.  Tasks an earlier run left behind are
  recorded on the server and removed: a finished one gets the result file the poll would have
  written (Late=True, under ITS change and operator, dated when it ran - so a 3010 stays a
  pending reboot and the status check still hands the exit code to the PC), a never-started
  one a "never started" line; a task still finishing (0x41301) is left alone.
PER ITEM
  install: the staged file exists, its SHA256 is the package's, its signer is allowed, the
  hardware matches Requires, the installed version still calls for Install / Update.
  removal: the Uninstall key still exists under the same name and DisplayName; MSI -> msiexec
  /x {code} /qn /norestart REBOOT=ReallySuppress; else its QuietUninstallString with that
  uninstaller's no-restart switches added ($noRestart: msiexec, Inno Setup, WiX bundles).
  An uninstaller $noRestart does not know is refused here as well, whatever the plan said.
  The command line is built HERE from the catalogue's fields - {log} becomes
  C:\WinRMToolkit\software\sw-<run>-<n>.log - registered as a task (not started), a task-*.txt
  file beside it, and a START line in the server's change record.  Then the first task starts.
'@ }

    [pscustomobject]@{ Title = 'S7. RemoteSoftwarePollScript - results, the next item, the record'; Source = 'RemoteSoftwarePollScript'; Explain = @'
Asked every SoftwarePollSec (15 s) by Invoke-SoftwareRun.  For each task of the run:
  Running   how long, how big the installer log is
  Queued    never run (LastTaskResult 0x41303)
  Done      LastTaskResult is the installer's exit code: 0, 3010 (reboot needed - suppressed)
            and 1641 are success; 1603, 1618, 1619, 1638, 1639 ... are explained; a failure
            brings the log lines with "error", "failed" or "Return value 3"
A finished task is written down ON THE SERVER - result-<task>.txt, Application event 910 and a
line in C:\WinRMToolkit\change-log.txt, all with the change reference - then the task is
removed and, unless another item still needs it, the installer is deleted (CleanupStaging).
Only then the next queued task starts: Windows Installer runs one install at a time.
If the answer of a poll is lost, the next poll reads the result file back.  When the run
times out, -AbandonQueued withdraws the items that never started; a running one carries on.
The result files also feed the status check (topic B3): one written since the last boot with
RebootRequired=True makes the server's Pending reboot "YES: software: ..." until it reboots.
'@ }

    [pscustomobject]@{ Title = 'S8. Get-UninstallVerdict - what may be removed'; Source = 'Get-UninstallVerdict'; Explain = @'
UNINSTALL removes products ticked in the inventory list, and only what this function allows:
  Protected   ProtectedProducts in data\software-packages.psd1 (security and management agents,
              shared runtimes, SQL Server, Exchange ...), or a package that does not list
              Uninstall in its modes (VMware Tools)
  SOE         the server's SOE standard has a REQUIRED software item, or a required agent whose
              product patterns (data\soe-agents.psd1) match - optional items do not protect
  MSI         the Uninstall key is a product code {GUID} and WindowsInstaller = 1
  quiet string  the product has a QuietUninstallString whose uninstaller the tool knows how to
              keep from restarting the server; the run script adds the switches ($noRestart,
              the same block in RemoteInventoryScript and RemoteSoftwareRunScript):
              msiexec /norestart REBOOT=ReallySuppress, Inno Setup (unins000.exe) /NORESTART
              /SUPPRESSMSGBOXES, WiX bundles /norestart
  by hand     any other QuietUninstallString: no known no-restart switch, so it could restart
              the server by itself - never run; and a product with neither a product code nor
              a QuietUninstallString: the tool will not guess a command line
A removal never restarts a server; afterwards the server reads "advised: removed X" until it
restarts (topic B3), so the reboot that finishes the uninstaller's clean-up is planned.
WHAT THE UNINSTALLER LEFT BEHIND (Get-RemovalLeftovers)  Some uninstallers do not remove their
own service or task - an Inno Setup uninstaller has no service handling of its own, so the
service stays registered, a reboot or not.  After a successful removal the tool takes a fresh
inventory and lists every service whose program, and every scheduled task whose action, still
points INTO the removed product's folder (the folder plus "\", so "App Tools" is not inside
"App").  They go into the log, the change log ("left behind by the uninstaller: ...") and the
pop-up at the end.  Nothing is deleted by the tool; H-SVC-01 flags such a service too ("its
program no longer exists"), and sc.exe delete <name> on the Commands tab removes it under a
change record.
The Use column (Get-ProductUse, the rule of Health check H-SW-01): "in use (service X)" when a
service, process or task runs from the product's folder; "dormant" when nothing does and it
was installed over DormantMonths ago - the removal candidates.  The plan re-reads the
inventory first: a product that is gone or has a new key is dropped.
'@ }

    [pscustomobject]@{ Title = 'S9. Change records - Request-ChangeRecord and the change log'; Source = 'Write-ChangeLog'; Explain = @'
Before an OS patch install, a reboot, a software install, update or removal, or a command on the
Commands tab that may change a server, Request-ChangeRecord asks for the change it belongs to: the reference (a Jira key, a ServiceNow CHG number ...), the
system, who approved it, the window and a note.  It sits between the plan and the pre-action
confirmations; Cancel stops everything.  The last record is offered again, so one change window
is typed once.  The form is built by New-ChangeRecordForm: the text above its fields says what is
about to be done and takes the height it needs, the window growing with it.
THE SETTINGS TAB DECIDES (Get-ChangePolicy, Get-ChangeRecordGaps):
  ChangeSystem          filled into the form every time (not picked each time)
  ChangeRequiredFields  what must be filled in - Ref (the reference) by default; ApprovedBy,
                        Window and Notes can be required too.  A gap re-opens the form.
  ChangePolicy          per action: Required (the form); Maintenance (the form with a tick,
                        "Maintenance activity - no change required": the record reads
                        MAINTENANCE, no reference needed, the other required fields still are);
                        NotRecorded (no form; the record says so and Write-ChangeLog writes
                        no row - the running log still has every step).  STAGE ONLY in both
                        consoles is NotRecorded by default: it copies files and installs nothing.
WHERE IT IS KEPT
  changes\change-log.csv   Write-ChangeLog (below): one row per server per action - approved,
                           aborted, and every result - with the operator.  Append-only; a value
                           starting with = + - @ gets an apostrophe so Excel cannot run it
  each server              Application log, source OfflinePatcher: event 900 (OS patch), 910
                           (software), 920 (reboot, also the shutdown comment), 930 (command),
                           940 (the Trellix Agent services stopped or started), 950 (a scheduled
                           task deployed, started, stopped or removed);
                           and the line in C:\WinRMToolkit\change-log.txt (admin-only folder)
WHERE IT IS SHOWN
  every server's details page (Patching, Software, Health): its rows, newest first; the Change
  log button: every row, filterable, savable; the Software report: the rows of its servers.
'@ }

    [pscustomobject]@{ Title = 'S10. Registering software - NEW installers, Register and Edit'; Source = 'New-SoftwarePackageDraft'; Explain = @'
HOW A NEW PRODUCT GETS IN
  1. Its installer goes into any folder under software\ (software\Google Chrome\, Vendor\App\ ...).
  2. Reload: the scan finds a .msi / .exe no package claims and shows it as * NEW in a yellow box
     under the installer list (Update-SoftwareNewPanel), one row each with its own Register...
     button - it is not in the tickable list, because nothing is known about how to run it yet.
  3. Register...: Get-SoftwareFileFacts reads the file (signature and signer;
     ProductName / ProductVersion / Manufacturer from inside an .msi, the version resource of an
     .exe) and New-SoftwarePackageDraft, below, fills the form:
       Id, Name     the product name, made plain ASCII (a trademark sign becomes a space)
       Match        the same name with * for such signs and for a version number in it, widened
                    to the names the fleet's inventory lists the same product under
                    (Get-SoftwareMatchSuggestion: Wireshark* covers the .msi's "Wireshark" and
                    the .exe install's "Wireshark 4.4.2 x64"), never onto another product; the
                    list offers the names seen, and the preview warns when Match leaves one out
       FilePattern  the file name with its version-like parts as *  (Get-SoftwareNamePattern):
                    VMware-tools-12.5.4-24964629-x64.exe -> VMware-tools-*-*-x64.exe, so later
                    versions are picked up without registering again
       VersionFrom  msi for an .msi; name (with the matching VersionRegex) when the name holds a
                    version; else file (the .exe's ProductVersion)
       Arguments    an .msi needs none.  An .exe is a setup program of its own, and each kind has
                    its own silent switches: Get-SetupProgram reads the kind from the file (a
                    .wixburn section = WiX bundle, a manifest that names JR.Inno.Setup or
                    Nullsoft.NSIS.exehead, resources that say InstallShield) and the draft starts
                    with that kind's usual switches ($SoftwareSetupPrograms).  NSIS has no switch
                    that holds back a restart: it gets none, and Get-SoftwarePackageBlock refuses
                    such a file whatever is typed (a /norestart it ignores would promise nothing).
       Signers      the O= of the file's signer; unsigned only by ticking it explicitly
       Modes        Install, Update and Uninstall.  A package without Uninstall protects its
                    product (Get-ProductProtection): right for VMware Tools, but an ordinary
                    application whose old version has to go would be stuck
  4. Every change in the form re-runs Test-SoftwarePackageDraft: a free Id, a usable folder,
     plain ASCII, the pattern matching the file - and Get-SoftwarePackageBlock, the scan's own
     vetting, on this very file.  The preview shows the exact command lines a server would run.
  5. Register: Add-SoftwarePackage finds the end of the Packages list with the PowerShell parser,
     inserts the entry there, leaves every other byte of data\software-packages.psd1 alone, reads
     the file back with Import-PowerShellDataFile and puts the original back if anything is off.
EDITING A REGISTRATION
  Every row of the installer list has its own Edit... (Update-SoftwarePackageList).  Edit-SoftwarePackage
  turns the entry back into a form draft (ConvertTo-SoftwarePackageDraft - a field the form does not
  show rides along) and opens the same form with -OriginalId, so the Id check ignores the entry's own
  name.  Save changes: Update-SoftwarePackage swaps that one @{ ... } for the new text.
  Get-SoftwarePackageEntry finds it with the parser and notes each comment written by hand with the
  field it belongs to, so the comments go back beside their fields; every other byte of the file stays.
  Register... and Edit... only record the job and start a 50 ms timer: the form opens after the click
  has finished, because saving rebuilds the rows - including the button that was clicked.
WHY NOT AUTOMATIC
  Registering decides which signer is trusted and which command line runs as SYSTEM on the
  servers.  A person confirms that once per product; after that, new versions are automatic.
'@ }

    [pscustomobject]@{ Title = 'S11. A big library - the packages shown and All packages'; Source = 'Get-SoftwareShownIds'; Explain = @'
THE UNIT IS THE PACKAGE, NOT THE FILE
  Get-SoftwareLibraryFiles: one installer per package - the ticked one, else the newest usable
  - for the whole library.  Get-SoftwareGridFiles: the packages shown, at most
  MaxSoftwareColumns (6; Settings tab).  Get-SoftwareShownIds (below) decides which: every
  package while the library is that small; else the operator's choice from the Software
  library window, kept in settings\software-shown.json; else the first by name.
WHAT THE CONSOLE SHOWS
  grid           one column per package shown, each cell coloured on its own
                 (Get-SoftwareCellColour: green = installed, yellow = an update, pink =
                 blocked; INSTALL is white in any row - a package need not be on every server;
                 Set-GridRows -CellColourProperty), and - when the library is bigger - an
                 All packages column right after WinRM: Get-SoftwareSummary counts every
                 package's verdict ("2 to update, 1 not installed"), the row's tooltip lists
                 them.  The row is yellow for something to act on - a package to update, a
                 reboot pending - and green when every package installed is current
  installer list the installers of the packages shown; a tick on a package no longer shown
                 is dropped (Get-CheckedSoftwareFiles reads only shown packages), so INSTALL
                 never acts on a tick the operator cannot see
  Tick to update a switch in the frame of the installer list (New-GuiSwitch: a tick box painted
                 as a switch), to be switched once an installer is ticked.  On:
                 Set-SoftwareUpdateTicks ticks exactly the servers a ticked installer would
                 UPDATE (Get-SoftwareUpdateServers reads the same verdicts as the grid) and
                 unticks the rest - Tick all would also put the package where it never was -
                 and switches "Updates only" on.  Update-SoftwareTickSwitch keeps it true after
                 every redraw of the grid and every tick by hand: another installer ticked, and
                 the servers are ticked afresh; ticked rows that are no longer those servers,
                 and it goes off and leaves the ticks alone.  Switched off by the operator, it
                 unticks them (Invoke-SoftwareTickSwitch)
  Updates only   the switch beside it, off at every start.  On, New-SoftwarePlan turns every
                 new install into a skip (Install-SoftwareOnServers -UpdatesOnly, read once by
                 the button), in the plan and in the re-check alike
  library window Show-SoftwareLibrary: every package with its counts over the servers shown
                 (Get-SoftwareLibraryRows) - update, install, current, not checked, newest
                 deployed - yellow where the library is newer than what is deployed; most to do
                 first; tick up to the limit (a NEW tick past it is refused), or press Tick most
                 to do; OK shows the ticked packages in the console.
                 Remove package... (Remove-SoftwarePackageFromLibrary) takes the selected package
                 out: Remove-SoftwarePackage cuts its @{ ... } out of the catalogue's text - found
                 with the parser, every other byte kept, the entry logged first - and, when the
                 operator says so in a second question, deletes the installer files the package
                 claimed (never on a spoke, never outside software\).  No server is touched.
  report         every package, always
WHY IT STAYS QUICK
  Get-SoftwareVerdictCached keeps each verdict under a key of the server, the times its
  status, inventory and software state were collected, and the file and its package: a
  refresh with nothing new is a table look-up, however many packages times servers.  A new
  scan of software\ empties it.  The vetting cache (topic S4) does the same for the files.
'@ }

    # =================================================================  PART C - THE CHECK ENGINE
    [pscustomobject]@{ Title = 'C1. New-Check and Invoke-Checks - how a check works'; Source = 'Invoke-Checks'; Explain = @'
A CHECK is one question asked of one server.  New-Check registers it in $script:Checks:
   Id        H-SVC-01, SEC-OS-02 ...        Console   Health or Security
   Title     the sentence in the grid       Group     the heading in details and reports
   Ism       ISM identifiers                ML        Essential Eight maturity level (0 = none)
   Severity  High / Medium / Low            Needs     collector names it depends on
   Test      { param($c) ... }              Fix       how to comply, in plain words
   Applies   all / dc / member / internet-facing       Data  anything the test needs (its table entry)
Invoke-Checks -Console X -Server Y builds ONE context object $c per server:
   $c.Status $c.Inventory $c.Health $c.Agents $c.Settings $c.SecurityPolicy  (collector results)
   $c.S      every Key=Value line of Settings + SecurityPolicy merged into one table
   $c.Check  the definition being evaluated (so a data-driven test can read $c.Check.Data)
then runs every check of that console and returns one row each: Verdict, Light, Evidence, Fix.
   collector missing      -> Verdict Error, "collector not available: Settings (reason)"
   Applies not matched    -> NotApplicable (grey) with the reason
   the test throws        -> Verdict Error with the exception text - shown, never swallowed
The -Resolve block (Security only) can change Verdict / Light / Note afterwards: that is where
the profile and the tailoring rules are applied (see the Security topics).
The verdict helpers are deliberately short so a test reads like a sentence; -Items carries the
separate findings, shown one per line on the details pages and in the HTML reports:
   if ($stopped.Count -eq 0) { return (Pass 'all automatic services running') }
   return (Fail ("{0} automatic service(s) not running" -f $stopped.Count) -Items $stopped)
WHY PLAIN SCRIPT BLOCKS: a closure (GetNewClosure) runs in its own module scope and cannot
see the toolkit's functions - the first Security build failed that way.  A test gets what it
needs through $c, never through captured variables.
Try it:  Invoke-Checks -Console Health -Server SRV01 | Format-Table Id, Light, Evidence -Wrap
'@ }

    [pscustomobject]@{ Title = 'C2. PICTURE: the life of a check'; Source = ''; Image = 'images\8-check-life.png'; Explain = @'
Six boxes, one check: the definition (code or a line in data\security-settings.psd1), the
collectors the Check / Audit button runs, the context object $c, the test and its verdict,
the resolve step that turns a verdict into a light (Health: fixed mapping; Security: the
profile's classification column, the framework and the tailoring rules), and the
places the row is shown.  The worked example follows SEC-OS-02 (SMB version 1) from the
expected value "False" to a red row and to the grey row a recorded risk decision would give.
'@ }

    [pscustomobject]@{ Title = 'C3. The data files - catalogues that replace the internet'; Source = 'DataFiles'; Explain = @'
The tool never goes online, so everything that would normally be looked up on a vendor page
is shipped as a plain data file in data\ (values only, never code, editable in Notepad):
  known-apps.psd1         third-party products: match pattern, latest version, cadence, EOL
  product-patches.psd1    latest cumulative update per Windows build (KB, UBR, release date),
                          end-of-support dates; its .NET, SQL and Exchange tables are notes of
                          your own, which nothing reads
                          (what the Download Toolkit carries across in patches\update-ratings.json
                          names more updates per build, with the vendor's rating: topic E13)
  benign-services.psd1    automatic services allowed to be stopped, task result codes that
                          mean "fine", products ignored by the dormant-software check
  soe-agents.psd1         the agents looked for on a server (service, exe, product match)
  soe-config-points.psd1  the configuration points an SOE pins (update server, time source ...)
  software-packages.psd1  what the Software console may deploy, update or remove, and how
  security-settings.psd1  the expected value of every setting the Security console checks
  gpo-guidance.psd1       how to close each Security gap with Group Policy, and what could break
  command-cheatsheet.psd1 the Commands console's one-line commands
  network-roles.psd1      what a port or a program is called on the Networks console, and its
                          role (Web, Database ...); which ports nearly every server has open
  portal-catalogue.psd1   the categories of the Shared Links console, and the web consoles known by
                          their program, service or web application - what "Find portals" names -
                          and the consoles of appliances, by the name of the host or a port
  ism-catalogue.psd1      GENERATED from the ISM annex spreadsheet (never edited by hand)
  essential-eight.psd1    GENERATED: the Essential Eight maturity levels as the last ISM release
                          to mark them had them (the Essential Eight view)
  asd-essentials.psd1     GENERATED from ASD's assessment evidence guide: the domains, principles
                          and actions of ASD Essentials, with ASD's indicators of good practice
  essentials-evidence.psd1  which check counts as evidence for which action, the statements of
                          ASD's indicators it speaks to, the actions the audit rates, and what
                          the toolkit itself puts in place for an action (kept by hand)
  essentials-domains.psd1 the rules that place a server in its ASD Essentials domains (kept by hand)
Each file carries an AsOf date.  Refresh them by hand (on a machine with internet, then copy
the file over) and the verdicts follow.  data\README.txt describes every field.
HOW THEY ARE READ  Import-ToolData parses a file once and keeps it until the file changes; an
edit to a catalogue shows at the next refresh.  A file that reads differently from the last
time forgets the check rows kept for the servers; one that is read for the first time does
not - no row can have been made from it.  The one exception is security-settings.psd1:
its entries become checks when the tool starts, so restart after editing it.
PowerShell's own Import-PowerShellDataFile stops with "Cannot generate a Windows PowerShell
object" once a file holds roughly 2,000 values (the ISM catalogue has 13,000), so files over
100 KB - and any file the standard loader refuses - go through Import-DataFileSafely: the
same file, parsed into a syntax tree and turned into values node by node; a command, an
expression or a variable other than $true/$false/$null is refused with its line number.
Nothing in data\ is ever executed.
The list below is rendered live from the data\ folder.
'@ }

    [pscustomobject]@{ Title = 'C4. Export-ConsoleReport - HTML + CSV'; Source = 'Export-ConsoleReport'; Explain = @'
Every console's Report button ends up here with a Summary (the rows of its main grid), one
or more Sections (name, rows, columns) and Notes.  The result:
  reports\<Console>-<yyyyMMdd-HHmmss>.html banner in the console colour, the operator and
                                           time, the notes, the summary table, then one
                                           table per section; a filter box searches every
                                           row, a click on a column heading sorts; rows
                                           wear their Light colour; inline CSS, no
                                           external files, opens anywhere offline
  reports\<Console>-<stamp>-<Section>.csv  one CSV per section (data only, UTF-8 with BOM
                                           so Excel reads it); a single section = one .csv
Arrays inside a cell become "a, b" so a CSV row stays one line.  Reports contain host names,
account names and findings: the folder is git-ignored and the footer says so.
'@ }

    # =================================================================  PART D - HEALTH CONSOLE
    [pscustomobject]@{ Title = 'D1. RemoteHealthScript - what the Health collector reads'; Source = 'RemoteHealthScript'; Explain = @'
"Check health (ticked or all)" runs Status + Inventory + Health on the servers; the Health
collector is this block (arguments: LogonFailWindowHours, MaxEvents, TaskFailDays,
CertExpiryDays, the task result codes that mean "fine", the event window, CpuSampleSeconds).
Read-only, 2-4 seconds plus the processor sample:
  StoppedAuto        Get-Service / Win32_Service: StartMode Automatic and not Running, with the
                     delayed-start and trigger-start services told apart; data\benign-services.psd1
                     lists the ones Windows itself leaves stopped.  For each, its program (from
                     PathName: quoted, or up to ".exe", %variables% and \SystemRoot\ expanded)
                     and whether that file still exists - a service whose program is gone was
                     left behind by an uninstall, and H-SVC-01 says to remove it (sc.exe delete)
                     rather than start it
  FailingTasks       Get-ScheduledTask + Get-ScheduledTaskInfo: tasks that ran within TaskFailDays whose last result
                     is not in TaskOkCodes (0, 267009 running, 267011 never run, 267045 ...; compared
                     as unsigned 32-bit numbers, so 0x8... codes can be listed too).
                     Codes are read as [int64]: 2147806724 overflows [int].  A task that is running
                     with 0x800710E0 (a start refused because it was already running) is left out
  LogonFailures      Security log event 4625 in the last LogonFailWindowHours, grouped by account
                     and source, capped at MaxEvents so a brute-force burst cannot stall the check;
                     LogonFailureTotal is the count the H-LOG-01 thresholds use
  Lockouts           Security log event 4740 (account lockouts) in the same window
  Disks              every fixed drive: size, free, percent
  ErrorCount/Top     Error and Critical entries in System + Application in EventWindowHours,
                     and the top sources
  TimeSource/Offset  w32tm /query /status /verbose: source, phase offset in seconds, and hours
                     since the last successful sync (computed on the server, not from the clock
                     of the operator PC)
  Certs              Cert:\LocalMachine\My certificates expiring within CertExpiryDays
  MemoryFreePct      free physical memory (and MemoryTotalGB); MemoryTop = the three processes with the
                     largest working set ("name|MB")
  CpuPercent         Win32_Processor.LoadPercentage read once a second for CpuSampleSeconds and
                     averaged - a snapshot, as H-CPU-01's evidence says; CpuTop = the three processes
                     that used the most processor time over the same seconds ("name|percent of the
                     machine", from the change in TotalProcessorTime - a process the account may not
                     inspect is skipped)
  Hw* / CpuScore     the hardware (sockets, cores, processor model and clock, machine model) and a
                     one-thread speed score: four million random integers sorted (Array.Sort, native
                     code, no cryptography) again and again for about a second - millions sorted a
                     second, with CpuScoreMs the time it took.  H-HW-01 holds the logical processors,
                     the memory and the score to MinLogicalProcessors / MinMemoryGB / MinCpuScore
                     (Settings tab): Microsoft's minimum installs Windows, it does not patch it in a
                     sensible time (field test 2026-11: 2 vCPU / 4 GB on a 2 GHz host at 100% for the
                     whole window).  The grid's Hardware and Speed columns show the figures
  Errors             every query that failed, with the reason - H-COL-01 shows them, so a
                     non-admin run or a locked-down log never looks like a clean bill of health
The same button runs the Agents collector (RemoteAgentsScript), the Settings collector
(RemoteSettingsScript) and the Probe collector (RemoteProbeScript: the configuration points of
data\soe-config-points.psd1 and of every standard - registry values and config-file lines,
nothing executed).  Their results feed the SOE standard check (H-SOE-01) and the Security console.
Run it on THIS machine:  & $RemoteHealthScript 24 500 7 30 @(0)
'@ }

    [pscustomobject]@{ Title = 'D2. RemoteSettingsScript - over 100 facts about a server'; Source = 'RemoteSettingsScript'; Explain = @'
One collector, one flat list of Key=Value lines, used by three things: the SOE "setting"
items (any key can become an SOE rule), the Health checks (time, uptime) and most of the
Security checks (hardening).  It reads registry values, Windows features, Defender,
AppLocker, LAPS, event-log sizes, TLS, SMB, RDP, WinRM, UAC, LSA, PowerShell logging ...
and the server's own users and groups (LocalUsers, LocalGroups) through ADSI - the WinNT
provider, plain .NET, no PowerShell module loaded; not on a domain controller, which has no
local accounts.  Get-LocalAccounts (30-Console-Health.ps1) turns the two lines into objects
for the checks H-ACC-01, H-ACC-02 and SEC-ACC-01..08.
A value it cannot read is reported as ERROR:<reason> or Unknown - the checks turn that into
a Warn with the reason, never into a Pass.  Values that are simply not set come back as
NotConfigured, which the Security table judges by what Windows does then: Pass, Fail or Warn
(topic E3).
The complete key list is in the next topic; it is rendered from this block so it cannot be
out of date.  Run it on THIS machine:  (& $RemoteSettingsScript).Lines
'@ }

    [pscustomobject]@{ Title = 'D3. Settings keys - the complete list'; Source = 'SettingsKeys'; Explain = @'
Every key the Settings collector produces, read from the collector's own source right now.
Fixed keys are listed first; keys built in a loop (one per firewall profile, TLS protocol,
event log, Windows feature, AppLocker collection) are shown as the pattern that makes them.
Use these names in data\security-settings.psd1 (Key = ...) and in SOE "setting" items.
'@ }

    [pscustomobject]@{ Title = 'D4. Health checks - the catalogue'; Source = 'Checks:Health'; Explain = @'
The Health checks, rendered from $script:Checks so the list below IS the code (H-AD-01..10 are for
domain controllers and come from lib\48-Directory.ps1, topic E10).
Lights in the Health tab are fixed: Fail = Red, Warn = Amber, Pass = Green, otherwise Grey.
The thresholds are in lib\01-Config.ps1 (A5); the lists of benign services, task codes and
ignored products in data\benign-services.psd1.  Double-click a server on the Health page
for every check with its evidence and fix.
'@ }

    [pscustomobject]@{ Title = 'D5. PICTURE: Health sources and SOE standards'; Source = ''; Image = 'images\9-health-and-soe.png'; Explain = @'
Left: where every Health number comes from and which threshold judges it.  Right: how an
SOE standard is composed - from one scanned server, from the fleet majority, or by hand -
what the JSON file holds, and how Compare-SoeStandard turns it into lights.  The bottom
boxes explain the terminology (Windows' own names, so Event Viewer and the tool agree) and
the Health lights.
'@ }

    [pscustomobject]@{ Title = 'D6. SOE standards - Compare-SoeStandard'; Source = 'Compare-SoeStandard'; Explain = @'
An SOE standard is a list of RULES, not a golden server.  It lives in soe\<name>.json
(several standards allowed; the group file's "# soe: <name>" line says which one a group
is compared with; a server line's own "; soe: <name>" overrides it - "Assign to servers..." and
"Assign SOE standard..." write that entry for you).  Item types:
   software    product name pattern + version rule (">= 10.7", "= 24.08", or any) + required?
   service     service name, must it run, expected start type
   agent       one of data\soe-agents.psd1 (name + version rule)
   feature     a Windows feature that must be installed
   setting     a Settings-collector key + the expected value (TimeZone, PowerPlan, RDP.NLA ...)
   registry    a registry key + value name + the expected value (WSUS server, KMS host, NTP ...)
   file        a config file + setting name (or re:<regex>) + the expected value (Zabbix Server=,
               Splunk outputs.conf server=, the Trellix site list ...) - read, never executed
   forbidden   a product pattern that must NOT be present (TeamViewer*, ...)
COMPOSING ("SOE standards" page - composing only): New -> then "Add from server..." (pick
from a checked server's software, services, agents, features, settings and configuration
points: Get-SoeCandidates), "Add fleet agents" (the agents and versions most servers share:
Get-FleetAgentItems), "Add by hand..." (the item editor: a Type list, under it only the boxes
that type uses; a list wherever the value must match exactly - the agents of soe-agents.psd1,
the keys the Settings collector writes, start types, states; for a registry or file rule the
known configuration points fill the path and the key; a Help button; Set-SoeItemEditorType,
Get-SoeItemProblem; a table that lays itself out at any display scaling), or tick rows in the
lower pane, PIN FROM THE REFERENCE SERVER: what one
checked server has.  "Show:" picks the CONFIGURATION POINTS it answers (data\soe-config-points.psd1
lists the registry values and config-file lines an SOE deployment customises per server - which
WSUS, KMS, NTP, monitoring or security server, the DNS suffixes, SNMP contact, the page file ...;
a point the server does not have, Zabbix's file on a server without Zabbix, is left out so the
pane never reads as if the agent were there - the "(all ...)" mode lists every point so a value
can be typed), or its installed SOFTWARE with versions, AGENTS, FEATURES, SERVICES or SETTINGS;
"Add to the standard (ticked)" turns each row into a rule (a point: "every server must have this
value"; a product: ">= this version", through ConvertTo-SoeItem).  The reference list is refilled
only from a console repaint, never from the box's own events (Update-SoeRefCombo: a type-ahead box
whose items change inside its own event took the tool down in the field).  Every addition, edit
or removal is written to soe\<name>.json at once - there is no separate Save step.  Standards are
ordinary JSON - edit in Notepad too.  The label says which groups use the selected standard.
COMPARING happens on the Health checks page, with "Check health": check H-SOE-01 holds each
server to the standard on its own group-file line ("; soe: <name>", set from the list with
"Assign SOE standard...", which writes the line), or to soe\default.json when the group
names none (DefaultSoeStandard in 01-Config.ps1), and Compare-SoeStandard
gives one row per item: Expected, Actual, Verdict, Light, Note.  Compare-VersionRule does the
version arithmetic ("Compliant / Below / Above / Unknown"); a registry or file
rule is compared as plain text, with a * wildcard, or as re:<regex> (Test-SoeRegex: a
search, case ignored - ^ and $ make it the whole value; as the setting name of a file rule
the pattern finds the value in the file, the first (group) of the first match).  The SOE column, the
server's details page and the Health report show the result.  A new server joins the fleet
when it goes green against the standard; a drifted server shows exactly which item drifted.
'@ }

    [pscustomobject]@{ Title = 'D7. Get-SoeCandidates - what a server offers a standard'; Source = 'Get-SoeCandidates'; Explain = @'
"Add from server..." lists everything the collectors know about one server as candidate
items: each installed product (with its version as the suggested rule), each automatic
service, each agent found, each installed feature, every Settings key with its current
value, and every configuration point of the catalogue with the value the server returned.
A filter box and a type drop-down narrow the list; ticked candidates become items
through ConvertTo-SoeItem, which records where the item came from (Source = the server) so
a reviewer can see which server the rule was copied from.  Nothing is written to the server.
'@ }

    [pscustomobject]@{ Title = 'D8. RemoteProbeScript - configuration points'; Source = 'RemoteProbeScript'; Explain = @'
The one collector that reads what YOU ask for: the probe list is the catalogue
(data\soe-config-points.psd1) plus the registry and file items of every standard, as lines
   registry|HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate|WUServer
   file|C:\Program Files\Zabbix Agent\zabbix_agentd.conf|ServerActive
   file|C:\ProgramData\McAfee\Agent\SiteList.xml|re:ServerName="([^"]+)"
and the answer is the same line with the value appended: the registry data (a value name of
* lists every value as name=data), the first "Key = value" line of the file outside # and ;
comments, or the first capture group of the regular expression.  Not readable comes back as
words, never as a guess: NotConfigured, file missing, key missing, ERROR: <why>.
It reads registry values and files up to 2 MB.  It never runs a command, so a standard that
somebody edited by hand can only make it READ - that is the whole trust boundary of SOE
standards, and why there is no "command" item type.
Compare-SoeStandard turns the answer into the verdict: Compliant, Setting differs, Missing
(required and not there) - or Not checked when the server has not been probed yet.
Run it on THIS machine:  & $RemoteProbeScript ([string[]](Get-SoeProbeList))
'@ }

    [pscustomobject]@{ Title = 'D9. RemoteGpoScript - what Group Policy does on a server'; Source = 'RemoteGpoScript'; Explain = @'
One read-only collector ('Gpo', lib\13-GroupPolicy.ps1) for two consoles.  "Check health" and
AUDIT both run it.  What it reads, and from where:
  Gpos             HKLM\...\Group Policy\State\Machine\GPO-List: the GPOs of the last computer
                   policy run in the order they applied (0 = the local policy), each with where it
                   is linked (SOM), its version, and whether it applied - AccessDenied = security
                   filtering, WQLFilterPass = 0 = a WMI filter said no, GPO-Disabled.  Readable
                   without an administrator.  A version is two halves: computer edits (low 16 bits)
                   and user edits (high 16 bits).
  Extensions       each client-side extension (Registry = administrative templates, Security,
                   Audit Policy Configuration, Preferences ...) with its last result code (0 = OK;
                   Format-GpoStatus turns 1355 into "the specified domain either does not exist or
                   could not be contacted") and its last run.  Read from two places:
                   ...\State\Machine\Extension-List, which on Windows Server today holds the core
                   entry only, and ...\Group Policy\Status\GPExtensions\{guid} (Status, and
                   LastPolicyTime in minutes since 1980-01-01 UTC - the last time the extension
                   had policy to apply).
                   The core extension {00000000-...} ends every refresh: its time is LastRefresh.
                   Registry DWORDs can arrive as negative Int32s or larger numbers - $u32 folds both
                   into the unsigned value (a FILETIME is two of them).
  Events           Group Policy errors and warnings (levels 1-3) in the System log and the
                   Group Policy log within EventWindowHours.
  SecureChannel    Test-ComputerSecureChannel - a broken trust stops every policy refresh.  Not
                   run on the PDC emulator of a domain (DomainRole 5): it is the domain's end of
                   every secure channel and has none of its own, so the answer there is "not
                   tested (PDC emulator)" and H-GPO-03 is not applicable.
  Rsop             root\rsop\computer (an administrator is needed; RsopError says why not):
                   which GPO sets which value, winning settings only (precedence 1) -
                   R administrative templates, S account policy, V security options, U user rights,
                   A legacy audit, G each GPO's extensions; D = the advanced audit policy Group
                   Policy applied (%windir%\security\audit\audit.csv - RSoP has no class for it).
HEALTH reads the first four: H-GPO-01 (an extension failed or a GP error = Red, warnings =
Amber), H-GPO-02 (no refresh for GpoStaleHours = Amber, 7 x that = Red), H-GPO-03 (secure
channel), the GPO column and the Group Policy page (Get-GpoFleetRows, Get-GpoServerRows).
A workgroup server answers Joined = $false and the three checks are not applicable.
SECURITY reads Rsop through Get-GpoSettingSource: "which GPO sets this" for a spec such as
'V:MACHINE\System\CurrentControlSet\Control\Lsa\LmCompatibilityLevel' - and, when the RSoP could not
be read, Known = $false, so "missing from Group Policy" is never claimed on a guess (topic E7).
Run it on THIS machine:  & $RemoteGpoScript 24 3000
'@ }

    [pscustomobject]@{ Title = 'D10. The Health summary - dials and what needs attention'; Source = 'Get-HealthAttentionRows'; Explain = @'
Under the Health checks page's grid, behind a divider (a SplitContainer with FixedPanel = Panel2,
as on the Security Servers page), New-HealthDashboard sums up the servers shown (lib\30-Console-Health.ps1).
THE DIALS - Get-HealthCapacity reads one server's three figures from the Health collector:
  Processor  CpuPercent  (Win32_Processor.LoadPercentage once a second for CpuSampleSeconds, averaged)
  Memory     100 - MemoryFreePct
  Disk       % used of the volume the disk check is about (Get-HealthWorstVolume: the one under
             the limits, else the fullest judged - a volume smaller than DiskSmallVolumeGB, a
             recovery partition given a letter, is listed and never moves the dot)
and takes each one's BAND from its own check - H-CPU-01, H-MEM-01, H-DSK-01: Pass = within,
Warn = warning, Fail = critical - so a dial can never disagree with the grid.  New-HealthGauge
draws a 270-degree dial with System.Drawing: zones from Get-HealthThresholds (the Settings tab
values turned into "% used"; the disk has no red zone because its critical limit needs DiskFailGB,
a size, as well as the percentage), a dot per server in its band's colour, the range from lowest
to highest as a dark band inside, the highest reading in the middle.
NEEDS ATTENTION - Get-HealthAttentionRows (below) walks every shown server's check rows (from the
cache the grid just filled) and keeps the red and amber ones, one row per check: Critical when
any server has it red ("2 of 3, 1 critical"), else Warning; plus Unreachable and Not checked.  A
check with no verdict (Error: a collector missing or refused) is folded into one "Checks that
could not run" row instead of one row per check.  Critical first, then by how many servers.
Get-HealthAttentionHtml is the double-click page: every server with the finding, the fix.
Only the Level cell is coloured - the word says it, the colour repeats it once.
'@ }

    [pscustomobject]@{ Title = 'D11. RemoteScriptsScript - scripts and scheduled tasks on a server'; Source = 'RemoteScriptsScript'; Explain = @'
WHAT IT ANSWERS
  "What runs on this server by itself, from where, and what does it do?" - Scripts and tasks audit
  (ticked), the one plum button, on the Health console.  The Scripts collector (lib\31-Health-Scripts.ps1) runs on each ticked server,
  read-only, and brings back:
  1. Every scheduled task outside \Microsoft\ and not the OS's own: state, author, the account and run
     level, each trigger in words (daily at 03:00, weekly Mon,Fri, at startup, repeat every 1h), the
     action, the script it runs (a bare .ps1, powershell -File, a batch file followed into the .ps1 it
     calls), last run, last result, next run.
  2. Every .ps1 and .psm1 under the folders on the Settings tab (ScriptSearchFolders; empty = every
     fixed drive), each parsed with PowerShell's own parser and never run: its functions, what it does
     (web requests, Active Directory, SQL, mail, files, services, remoting, credentials, cloud ...) from
     the commands it calls, the scripts it calls, its .SYNOPSIS, its signature.
  3. What to look at: a password written in clear (the line is named, never the value), an encoded
     command, code downloaded or decoded and run, a task whose script is missing, and a task that runs
     a script elevated from a folder every user can write to.  The folder note alone colours nothing (a
     data drive's default rights make it common): the task that runs the script from there lights up.
THE WALK IS BOUNDED (field concern 2026-11: a search that is slow or stalls)
  An explicit stack, not recursion; every folder read in its own try - one that cannot be read is one
  line of the report and the walk carries on; junctions and symbolic links are never followed; Windows,
  Program Files, ProgramData\Microsoft, AppData, $Recycle.Bin and the like are skipped by rule
  (ScriptSearchSkip); each script is analysed the moment it is found, so the budget (ScriptSearchSeconds,
  60 s) ends the walk with every script listed complete, and the result says PARTIAL with what was left.
  Caps: 3,000 scripts, 1 MB per script, the signature read for the first 500 scripts.  A server without
  the ScheduledTasks module is read with schtasks (fewer fields).
THE PAGE
  The two tables are wide (a task's command line, a script's folder, its functions) and long (thousands
  of rows): fixed column widths, so a date or a size never breaks and a path wraps at a backslash; the
  page shows a task's full name and a script's name and folder, the CSV keeps the path and every column;
  a click on a column heading sorts (every report and page has that); a script file named in a task's
  Scripts cell or a script's Calls cell is a link that puts the name into the filter box (FilterLinks in
  ConvertTo-ReportTable), so the script's own row is one click away.
THE RESULT
  Saved like every collector's (state\servers\).  Export-ScriptsReport writes reports\Scripts-<date>.html
  + CSV (the scan per server, every task, every script, the folders not read); Get-ScriptsDetailSections
  puts the same on the server's Health page.  Red = look at it now, amber = worth a look.  The button
  scans afresh at every press (a Health check reads only the tasks with a failing last result, never
  scripts); a rescan that fails keeps the earlier scan, and the summary's Scan column says so.
'@ }
    # =================================================================  PART E - SECURITY CONSOLE
    [pscustomobject]@{ Title = 'E1. PICTURE: the Security console pipeline'; Source = ''; Image = 'images\10-security-pipeline.png'; Explain = @'
Top: the ISM annex spreadsheet becomes data\ism-catalogue.psd1, generated offline.  Middle: the 89 expected values, the code checks and the collectors that feed
them.  Then the profile (what applies, what is red) and the tailoring file (recorded risk
decisions), and the one table that decides every light.  Bottom: the controls that cannot
be assessed from a server, and the pages the tab offers (Servers, Controls, Server config - one column per ticked server - Tailoring, Security profile; the GPO recommendations page came later, topic E7).
'@ }

    [pscustomobject]@{ Title = 'E2. RemoteSecurityPolicyScript - auditpol and secedit'; Source = 'RemoteSecurityPolicyScript'; Explain = @'
The one collector the Security console adds.  Both tools need an administrator; if they
refuse, the result carries the reason and every check that needs them says "not collected
(auditpol returned no rows - run as an administrator?)" - a Warn, never a Pass.
  auditpol /get /category:* /r    CSV: one row per subcategory -> Audit:<Subcategory>=<setting>
                                  e.g. Audit:Logon=Success and Failure
  secedit /export /cfg <tmp.inf>  the local security policy as INI text, deleted afterwards:
     [System Access]      -> Sec:<name>       Sec:LockoutBadCount=5, Sec:MinimumPasswordLength=14
     [Privilege Rights]   -> Right:<privilege> Right:SeDebugPrivilege=*S-1-5-32-544 (SIDs)
     [Registry Values]    -> Reg:<leaf>        the type prefix (1, / 4, / 7,) and quotes stripped
     [Event Audit]        -> LegacyAudit:<name> (the nine old categories, for reference)
The lines join the Settings lines in $c.S, so a check reads $c.S['Audit:Logon'] exactly
like $c.S['SMB.SMB1'].  GPO wins over local policy, and that is what these tools report:
the EFFECTIVE policy on the server, which is what an auditor asks for.
Run it on THIS machine (elevated):  (& $RemoteSecurityPolicyScript).Lines
'@ }

    [pscustomobject]@{ Title = 'E3. Test-SettingRule - the 89 expected values'; Source = 'Test-SettingRule'; Explain = @'
Each entry of data\security-settings.psd1 becomes one check (Register-SecuritySettingChecks)
whose test is this function, with the entry as $c.Check.Data.  Fields:
   Id Group Title    Key (a collector key)    Op + Expected    Ism  ML  Severity  Fix
   Applies (dc / member)    NotConfiguredOk ($true when the OS default already complies)
   Unset = 'Fail'           the Windows default is a state the check fails when it is set outright
                            (UnsetOn = a pattern: only on a Windows whose name matches it)
   ExpectedAt @{ S = ..; TS = .. }  the value the ISM asks for at that classification (the password
                            length: 15, then 17 on SECRET and 20 on TOP SECRET)
   ML                       the Essential Eight level the check evidences = the lowest level among
                            the controls it cites, as data\essential-eight.psd1 holds them (every id
                            must be in the catalogue); shown in the Essential Eight view
Operators:  eq ne ge le (numbers compared as numbers)   between '1-900'   in 'a;b;c'
            contains   subset (every member of the actual list is allowed: user rights)
            match (regex)   report (show the value, never fail)
Missing or unreadable values never pass quietly:
   ERROR:<reason>           -> Warn "could not read <key> - <reason>"
   not collected at all     -> Warn with the collector's own reason (auditpol / secedit refused,
                               older OS, missing module)
   Unknown                  -> Warn "could not read <key>": the collector's query failed, so
                               the value is NOT READ - it is left out of the compliance figures
                               and gets no GPO recommended (Test-UnreadEvidence in 10-Checks)
   NotConfigured            -> judged by what Windows does then; the row quotes the default from
                               data\gpo-guidance.psd1 ("Windows default: off; expected 1"):
                               NotConfiguredOk, or expecting "empty" / "anything but X" -> Pass
                               Unset = 'Fail' (module logging off, LLMNR on)            -> Fail
                               otherwise: met in part, or not documented for certain    -> Warn
Rows say an expectation in words ("expected at least 192", Get-ExpectedPhrase), and a user
right by the names of its well-known holders (Format-SidList).
A tailoring rule with action "threshold" replaces Expected for one check and scope
(Get-TailoredExpected) - the entry in the file stays as the organisation's standard.
'@ }

    [pscustomobject]@{ Title = 'E4. Security checks - the catalogue'; Source = 'Checks:Security'; Explain = @'
All Security checks rendered from $script:Checks: the 89 expected-value checks (their "why"
line shows the key, operator and expected value), the code checks (application control,
antivirus and EDR, firewall, LAPS, local administrators, the built-in Administrator
(SEC-CRD-03: enabled is a failure whatever the account is called - it is found by its
identifier; on a domain controller renamed is enough), the local
users and groups (SEC-ACC-01..08: default accounts enabled, a password not required, accounts
not used for 45 days, an old administrator password, privileged groups, members that no
longer exist - each with its ISM control), service
accounts, event forwarding, time service, OS support and release, Internet Explorer 11,
the patch timeframes and their verification (SEC-PAT-01..05: topic E13), the record of Find
hosts (SEC-AST-01), and at SECRET and above the cryptography and wireless checks SEC-CRY-01..05
and SEC-WLS-01), the seven "not assessable from the server" controls, and the 37 checks of a
domain controller and its domain (SEC-ADC-01..04, SEC-AD-01..33: topic E10), SQL Server, a
certification authority and a DNS server (SEC-SQL-01..07, SEC-CA-01..06, SEC-DNS-01..02: topic E11).
ML is the Essential Eight maturity level a control belongs to (0 = not an Essential Eight
control): the Essential Eight view shows it and uses it (topic E5).  Severity High makes a
failure Red in either view.  SEC-PAT-02 cites two rescinded Essential Eight controls and no
control of today's ISM: it belongs to the Essential Eight view alone (Get-SecurityChecks).
'@ }

    [pscustomobject]@{ Title = 'E5. Resolve-SecurityRow - profile, tailoring and the lights'; Source = 'Resolve-SecurityRow'; Explain = @'
Every Security row passes through this function after its test.  Three inputs:
THE PROFILE  security\profile.json (the Security profile tab of the console)
   classification        Non-classified / OFFICIAL / OFFICIAL: Sensitive / PROTECTED / SECRET /
                         TOP SECRET -> the catalogue column (NC OS P S TS).  A control whose
                         column is $false at your classification becomes NotApplicable (Grey).
   framework             Essentials (ASD Essentials, the default) or EssentialEight: what the
                         console shows beside the ISM figure (Get-SecurityFramework; topic E12)
   maturityTarget 1-3    in the Essential Eight view: a FAILED check with ML at or below the
                         target is Red
   internet-facing       per SERVER, not in the profile: the Security profile tab ticks write
                         "; class: internet-facing" onto the server's group-file line (SEC-AC-01,
                         the shorter patch timeframes); a group's "# class:" line is the fallback
                         (Get-ServerClass)
TAILORING  security\tailoring.json ("Tailoring (risk decisions)" page) - OpenSCAP-style:
   rule = check + scope (all / group:<name> / server:<name>) + action + reason + by + date + review
   disable    the row becomes RiskAccepted (Grey) with the reason and reviewer in its Note
   downgrade  a Red becomes Amber (a compensating control exists)
   threshold  another expected value for an expected-value check
   A rule whose review date has passed - or that has no readable review date - shows Amber with
   "REVIEW OVERDUE" (disable) or stops applying (downgrade, threshold) until it is renewed.  A
   reason is mandatory - it is a recorded decision.
THE LIGHT
   Red    Fail where Severity = High - in the Essential Eight view also where
          ML > 0 and ML <= maturityTarget
   Amber  any other Fail, every Warn, a downgraded Red, an overdue acceptance
   Green  Pass
   Grey   NotApplicable, NotAssessable, RiskAccepted   (a check that threw an error is Amber, never hidden)
The worst light of a server is its row colour on the Servers page; the Controls page does the
same per check across the servers shown, counts them per light and names the ones that are red
or amber for it (Get-SecurityControlRows - also the report's By control table; the row colour
and the counts say which light the names have, so no word stands before them, and only a row
with both reads "a, b; amber: c"); the Pass rate is Green / (Red + Amber + Green), rounded down - a pass rate, not the compliance percentage of the dashboard, which counts accepted risks too.
Both JSON files are read once and re-read when they change on disk ("Reload from file").
'@ }

    [pscustomobject]@{ Title = 'E6. The ISM catalogue - Get-IsmCatalogue'; Source = 'Get-IsmCatalogue'; Explain = @'
data\ism-catalogue.psd1 holds every ISM control: Id, Section, Topic, Rev, Updated, the
applicability columns NC / OS / P / S / TS, and the control text.  The ISM marks no Essential
Eight maturity levels any more: data\essential-eight.psd1 holds them as the release of
September 2026 had them, with the text of the controls rescinded since.  It is GENERATED from the ISM annex spreadsheet (cyber.gov.au, "System security
plan annex template") and never edited by hand; the typographic quotes and dashes of the
spreadsheet are turned into plain ASCII (PowerShell treats a curly apostrophe as a string
delimiter).  Its Release ("December 2026") names the ISM release it was generated from, and
Get-IsmRelease puts that on the Security console (Servers page header, Security profile page),
on every server and control page and in every security report: a new ISM release means a new
catalogue and code updates for the checks it adds or changes.
Get-IsmCatalogue (below) reads it with Import-DataFileSafely - PowerShell's own loader gives up
on a data file this large - once per session.
Source material: Australian Signals Directorate, Information Security Manual, (c) Commonwealth
of Australia, licensed under Creative Commons Attribution 4.0.
In the console the catalogue gives: the ISM wording under every red or amber row in the
details window and the report, and the classification columns the resolver uses.
'@ }

    [pscustomobject]@{ Title = 'E7. GPO recommendations - the gap, the GPO, the impact light'; Source = 'Get-ImpactVerdict'; Explain = @'
The GPO recommendations page answers three questions per security setting and server
(Get-GpoGapRows, lib\45-Security-Gpo.ps1):
1. WHERE IT STANDS.  The check's verdict plus Get-GpoSettingSource (topic D9) on the guidance's
   Rsop spec: Missing from GPO (fails, no GPO sets it), Weaker in GPO (fails, a GPO sets it -
   "Set by now"), Not enforced (passes, nothing keeps it so), Enforced (no gap), Not compliant
   (not a Group Policy setting - a feature, firmware, Preferences - or the RSoP was not readable),
   Not read (the audit could not read the value: no recommendation on a guess).  Not applicable
   and risk-accepted checks are left out.
2. HOW TO CLOSE IT.  data\gpo-guidance.psd1: the recommended GPO (one per area, "Server Baseline -
   ..."), the path in the Group Policy Management Editor, the value, and what could break.
3. WOULD THE IMPACT BE FELT HERE.  Get-ImpactVerdict (below) asks the entry's impact checks
   (Get-ImpactProbeResult; the list is $ImpactProbes): Remote ones come from the Impact collector
   (topic E8), the others from what was already collected - SecurityLogSize (Settings),
   LockoutRisk (the Health collector's failed logons), RightHolders (the accounts a user right
   would be taken from, from the actual and expected value), DiskForLogs (Status).
   InUse anywhere = "Impact found" (red); not collected = "Not checked" (grey); Review or Unknown =
   "Check first" (amber); else "No impact found" (BLUE).  No impact check at all: the guidance's
   Expect - None / Low = "No impact expected" (blue), Review = "Check first".  A server that already
   complies is blue too: a GPO changes nothing there.  GREEN is kept for "Enforced" (a GPO sets it):
   a colour must never suggest a setting is in place when it is not (operator feedback 2026-10-22).
   Found = the answers that decided it - what the page's Impact details shows.
4. ITS VALUE NOW.  Get-GuidedNow: the value as read, "not set - <the guidance's Default>" when
   nothing sets it, user-right SIDs by name (Format-SidList), "(GPO: name)" when a GPO sets it.
Get-GpoGapSummaryRows rolls the servers into one row per setting, in the order of the recommended
GPOs: the worst outcome (Red beats Grey beats Amber beats Blue beats Green), the value now (one
line per distinct value, with how many servers when they differ), the impact details, and the
servers with no impact / to check / with an impact found.  Only the Impact cell is coloured
(Set-GridRows -CellColourProperty): the word says it, the row stays plain.  Get-GpoPlanHtml
groups the rows by recommended GPO under the approach: one GPO per area linked to the servers'
OU, a pilot first, servers with an impact found kept out by security filtering and recorded as
tailoring, a GPO edit raised as a change, AUDIT again afterwards.  Nothing here edits a GPO or a
server.
ADDING A SETTING: an entry in data\gpo-guidance.psd1 with the check's Id; the check, the GPO,
the impact probes and the Rsop spec it names must all exist.
'@ }

    [pscustomobject]@{ Title = 'E8. RemoteImpactScript - would applying it break something in use?'; Source = 'RemoteImpactScript'; Explain = @'
"Check impact" on the GPO recommendations page runs this on the servers (collector 'Impact').
Read-only: sessions, listening ports, the registry, event-log queries.  One line per check,
Name|Level|Evidence, Level = InUse (current use found), Review (something to look at), Clear
(no sign of use) or Unknown (cannot tell - and it says why).
THE SECURITY LOG (logon event 4624, the last ImpactDays): one XPath query per question, so the
event log service filters on the server and only matches travel - LmPackageName 'NTLM V1' / 'LM'
(NTLMv1), TargetUserSid S-1-5-7 (anonymous), LogonType 8 (Basic: clear-text), LogonType 10 (RDP),
the built-in Administrator's or Guest's SID.  Where the log has no 4624 at all in the window,
"none found" would be a guess: the answer is Unknown (logon auditing off, or the log too small).
The oldest event's date is quoted, so "none in 30 days" is not claimed of a log that holds two.
SMB: Get-SmbSession / Get-SmbConnection now (dialect 1.x = SMB1; 3.x clients all sign), and the
SMB1 access audit log (event 3000) when AuditSmb1Access is on - if it is off, Unknown.
LISTENING: TLS ports (443, 636, 1433, 5986, mail ...) with their process; port 139 and WINS for
NetBIOS; every listening port for the firewall.  PROGRAMS: PowerShell 2.0 engine starts (Windows
PowerShell log, event 400, EngineVersion=2), programs on the .NET 2.0 runtime (tasklist /m
mscorwks.dll), LSA packages that are not Windows', whether virtualization based security can run,
ASR audit hits (Defender event 1122), AppLocker audit hits (8003 / 8006), removable drives,
WinRM TrustedHosts.  "Now" answers only see what is connected or running at that moment - the
evidence says so.
Run it on THIS machine:  & $RemoteImpactScript 30 500
'@ }

    [pscustomobject]@{ Title = 'E9. The compliance dashboard and the executive summary'; Source = 'Get-ComplianceClass'; Explain = @'
Under the Servers page's grid, behind a divider (a SplitContainer with FixedPanel = Panel2, so the
dashboard keeps its height and the grid takes the rest): two charts for the servers shown and a
table for every group (lib\46-Security-Compliance.ps1).  The first chart is the framework's: the
principles of each ASD Essentials domain by rating (New-EssentialsChart, topic E12), or
the Essential Eight donut.  The second is the ISM donut.
HOW A CHECK COUNTS - Get-ComplianceClass (below) on each resolved row (Resolve-SecurityRow has already
applied the profile and the tailoring):
  Pass                       Compliant - or Accepted when only a tailored threshold made it pass
  RiskAccepted               Accepted ("compliant by tailoring") - but NonCompliant once the rule is
                             past its review date: a decision nobody reviewed stops counting
  Fail, Warn                 NonCompliant (a downgrade only changes the colour, not the answer)
  Warn "not collected", Error  NotRead - left out, counted separately
  NotApplicable, NotAssessable  left out (not at this classification / not a server setting)
Get-ComplianceFigures adds the rows up twice: ISM = every counted row; Essential Eight = the rows whose
ML is 1 up to the maturity target (shown in the Essential Eight view).  Percent = (Compliant + Accepted) / counted, rounded DOWN, so
"100%" never hides an open control.  Get-ComplianceGroupRows does the same per group of the group files.
Get-ServerCompliance classifies one server and keeps the result in the check-row cache under
"Compliance<ML>|<server>", so it is dropped with that server's rows (a new audit, a tailoring change)
and a fleet of hundreds is a sum of cached counts.
MORE THAN ONE GROUP - a server may be listed in several group files.  Get-ServerGroups returns all of
them: a tailoring rule for ANY of its groups applies (Get-TailoringRules), the server counts in each
group's figures and once in the totals.  Get-ServerGroup (the first group) still gives class and SOE.
THE CHARTS - New-ComplianceChart draws a bitmap with System.Drawing (FillPie for the slices, a white
circle for the hole, the percentage in it, the legend with counts underneath).  The dashboard shows it
in a PictureBox (the old image is disposed on every repaint); the executive summary embeds the same
picture as an inline PNG (ConvertTo-ImageTag), so the report is one file that can be mailed.
Green = compliant, BLUE = compliant by tailoring, red = not compliant: green only ever means "in place".
THE EXECUTIVE SUMMARY - Get-ComplianceExecutiveHtml: for a manager, not a technician - the charts first
with the headline in sentences (in the ASD Essentials view the table of the domains follows), a card per
group (its ISM donut, in the Essential Eight view both donuts, New-ComplianceDonut; lowest first,
at most 24, every group in the table under them), the main gaps (controls not met on the most
servers, by name and priority), the risk decisions that reach a server in the report (who, why, the
review date, still in force or overdue), how the figures are worked out, and a line per server with
every group it is in.  A report for one group lists the other groups it shares servers with, figured on
the shared servers only ("1 of 1 audited (3 in the group)").  Export-ComplianceExecutiveReport writes
reports\Security-Summary-<stamp>.html.  Nothing here talks to a server.
PRINTING TO PDF - the report is laid out for A4 portrait (@page in the page itself); the print styles in
Get-ReportCss keep the colours, never split a chart, card or table row, repeat table headers, and keep
each heading off the foot of a page: an empty block after every h2 (cancelled by a negative margin)
must fit on the page with it, or the heading moves on.  Charts are drawn at twice the size they are
shown (New-ChartTag), so they print sharp.
'@ }

    [pscustomobject]@{ Title = 'E10. Domain controllers and the domain - the Directory collector'; Source = 'RemoteDirectoryScript'; Explain = @'
A domain controller is read with what it has itself - no ActiveDirectory module, no module at
all (lib\48-Directory.ps1).  RemoteDirectoryScript runs ON the domain controller and reads:
  ADSI (LDAP)   the directory of the server it runs on, bound by the server's own name: the
                rootDSE, the operations master roles (fSMORoleOwner on five objects), paged
                searches with bit filters on userAccountControl, group members in chain
                (the matching rule 1.2.840.113556.1.4.1941), permissions as a searcher returns
                them (SecurityMasks = Dacl), and two computed attributes the directory keeps
                for itself: msDS-NCReplInboundNeighbors (replication, partner by partner) and
                msDS-ReplAttributeMetaData (the stamp a backup leaves on dSASignature)
  the registry  LDAP signing and channel binding, certificate mapping, SysvolReady
  WMI           the directory's services and the Print Spooler, the two shares, the state of
                SYSVOL under DFS Replication ([wmisearcher], no cmdlet)
  dcdiag.exe    /skip:SystemLog, stopped after 150 s; "passed test" / "failed test" lines
  SYSVOL        the Group Policy Preferences files, for cpassword
WHO IS ASKED - Get-ServerDirectory
  Only servers the Settings (or Inventory) collector has shown to be domain controllers are
  called; a server known not to be one gets its answer (AD.Read=NotDomainController) without a
  call; a server marked "winrm: no" keeps what its own local copy wrote.  The self-check runs
  the collector too (Get-SelfCheckSteps), so a domain controller that refuses WinRM is read
  by its local copy and reaches the hub in its results file.
THREE SCOPES - New-Check -Applies (Invoke-Checks decides)
  dc       every domain controller, on its own
  domain   once per domain: on the domain controller whose rootDSE names it as PDC emulator
           (AD.IsPdc); the others answer "judged once for the domain, on ..."
  forest   once per forest: on the PDC emulator of the root domain (AD.IsRootDomain)
  The collector does the domain's sweeps only where they will be judged.
WHAT TRAVELS
  "AD.Key=Value" lines, merged into the same table as the Settings lines ($c.S).  A list is
  AD.<Key> (the first 40 names) with AD.<Key>.Count; a read that failed is AD.<Key>=ERROR: ...
  Each read is a step of its own (Invoke-Step): one that throws, or that the 240 s budget no
  longer allows, costs only itself.  Get-DirectoryFact turns a key into Unread / Value /
  Names / Count for a check; unread is Amber with the reason, never a pass.
THE CHECKS
  H-AD-01..10 (Health), SEC-ADC-01..04 and SEC-AD-01..33 (Security).  Most are "this list
  must be empty": one test block ($script:DirectoryListTest) reads its key and its words
  from the check's -Data.  The privileged accounts (SEC-AD-13..18) share one read:
  Get-DirectoryPrivileged.
ON THE HEALTH TAB - all from the saved answer (Get-DirectoryTable), no server asked again
  The grid has no column for the directory: its checks count in Red / Amber / Green.
  Get-DirectorySummaryText        the Directory fact at the head of the details page:
                                  "dcdiag 29/29", then by a word each what else of H-AD-02..10
                                  is red or amber, two named and the rest counted
  Get-DirectoryDetailsSections    the server's details page: its place in the domain, dcdiag
                                  test by test (Get-DirectoryDcdiagRows), every inbound link
                                  (Get-DirectoryReplicationRows), role holders, services
  Get-DirectoryReportSections     the same as three tables of the Health report
  SEC-CRD-03 reads AD.Admin500 on a domain controller: it has no local Administrator.
Run the collector on a domain controller:  & $RemoteDirectoryScript
'@ }

    [pscustomobject]@{ Title = 'E11. SQL Server, Certificate Services and DNS Server - the Roles collector'; Source = 'RemoteRolesScript'; Explain = @'
Three roles are read from the server that holds them, with every Health check, every Security
audit and the self-check (lib\49-ServerRoles.ps1).  RemoteRolesScript runs ON every server
and answers at once where it finds none (SQL.Read=None, CA.Read=None, DNS.Read=None).
SQL SERVER - no connection is made to an instance
  the registry    ...\Microsoft SQL Server\Instance Names\SQL names the instances; under each
                  instance id: Setup (version, edition), MSSQLServer (LoginMode, AuditLevel,
                  the data, log and backup folders) and SuperSocketNetLib (TCP, Named Pipes,
                  ForceEncryption, the certificate's thumbprint)
  services        the engine, the Agent and the Browser with their accounts (Win32_Service)
  folders         Get-Acl: who of nearly everybody (Everyone, Authenticated Users, Users,
                  Domain Users) may reach the data, log and backup folders
  the Application log, by the instance's own source: its errors of the last hours (823, 824
                  and 825 are damaged pages), and events 18264 / 18265 / 3041 - a database
                  backup, a log backup, a backup that failed
CERTIFICATE SERVICES - ...\Services\CertSvc\Configuration\<name of the CA>
  EditFlags of the policy module in use, AuditFilter, InterfaceFlags, the CSP's Provider,
  CRLNextPublish (eight bytes, a time), CACertHash (its certificates, the newest last),
  Security (its access list: 1 = manage the CA, 2 = issue and manage certificates), and the
  CertSrv application in the web server's applicationHost.config.
  A binary value handed back by a function arrives as its bytes one by one: the collector
  counts them and puts them together again ([byte[]]) before it reads a time or an access list.
DNS SERVER - the server's own DnsServer commands; no name is looked up
  Get-DnsServerZone          every zone: its type, kept in the directory or a file, signed with
                             DNSSEC or not, forward or reverse, made by Windows itself or not
  Get-DnsServerRecursion     whether the server resolves for others
  Get-DnsServerForwarder     how many forwarders, and whether the root hints are used
  Get-DnsServerSetting -All  EnableDnsSec
  Get-DnsServerTrustPoint    the trust anchors it validates with, and the state of each
WHAT TRAVELS
  "SQL.Key=Value", "CA.Key=Value" and "DNS.Key=Value" lines in the same table as the Settings
  lines ($c.S).  A list is rows with ; between them and | between the fields: Get-RoleRows
  splits them; Get-SqlInstances, Get-RoleCertificate and Get-DnsZones turn a row into an object.
THE CHECKS - H-SQL-01..03, SEC-SQL-01..07, H-CA-01..03, SEC-CA-01..06, SEC-DNS-01..02
  Each begins with Get-RoleGate: the role is not on the server = not applicable; it was not
  read = Amber with the reason; else the check goes on.  A result saved before the collector
  read the DNS server has no DNS line: its two checks say the role was not read.  The
  certificate templates are the directory's: SEC-AD-30..33 (topic E10).
  SEC-DNS-01 judges the forward lookup zones the server is the primary of (Get-DnsZones marks
  them Judged: not a reverse zone, not _msdcs, not TrustAnchors, not one Windows made).
  SEC-DNS-02 judges a server with recursion on: an active trust anchor of the root zone passes.
ON THE HEALTH TAB - Get-RolesDetailsSections (the server's page) and Get-RolesReportSections
  (the report's tables); the grid has no column for a role.
Run the collector on a server:  (& $RemoteRolesScript 24 7).Lines
'@ }

    [pscustomobject]@{ Title = 'E12. ASD Essentials - domains, evidence, the audit''s rating and the assessor''s, the roll-up'; Source = 'Get-EssentialsRollup'; Explain = @'
The console shows one framework at a time (security\profile.json: framework; Get-SecurityFramework).
The checks, their ISM controls and the tailoring are the same in both; Set-SecurityFrameworkView
puts the window in the look of the one in force:
   ASD Essentials (the default)   the page "ASD Essentials", the box of the domains on the
                                  Security profile page, the column "Essentials action" on the
                                  Controls page
   Essential Eight                the ML column, the maturity target, the Essential Eight donut,
                                  and SEC-PAT-02 (Get-SecurityChecks leaves it out otherwise)
THE DATA (lib\44-Security-Essentials.ps1)
   data\asd-essentials.psd1       ASD's domains, principles and actions, generated from its
                                  assessment evidence guide (Get-AsdEssentials: lookup tables)
   data\essentials-evidence.psd1  Evidence: Control -> Action, with Shows - what the check's
                                  result says about the action - Ne / Pe, the statement of
                                  ASD's indicators the check speaks to, and Fe, the statements
                                  of "fully effective" its result is evidence for.  Rated: the
                                  actions the audit rates, each with what is left to the assessor.
                                  Successors: a control of today's ISM that stands where a
                                  rescinded one stood which the guide still names.  NotUsed: a
                                  control the guide names that is left out, and why.  Toolkit:
                                  what the toolkit itself puts in place for an action - Fact,
                                  Does, Not.  Kept by hand.
   data\essentials-domains.psd1   Rules: Domain, Fact, Is, Unless, Why - what places a server in
                                  a domain - and Default.  Kept by hand.
   Get-EssentialsCheckIndex       check -> actions and action -> checks, through the controls a
                                  check cites.  A check counts once for an action.
DOMAINS  Get-ServerDomainInfo says where a server belongs and what placed it there, the first
   of these that holds:
      its own entry       "; essentials: identity, privileged" on its group-file line, or
                          "; essentials: none" - in place of everything below
      its group's "none"  "# essentials: none" in the group file: in no technical domain
      the rules           Get-EssentialsAuditDomains tries every rule on what is on record of
                          the server (Get-ServerDomainFacts: its class, whether it is a domain
                          controller or a certification authority, the features and products
                          of its inventory, whether the toolkit runs on it); the domains of
                          the group's own directive ("# essentials: critical") are added
      the default         once the inventory has been read; until then the server is "not
                          read yet" and in no domain
   Kept in the check-row cache under "Domains|<server>".  The two capability domains take every
   server, User devices none (Get-EssentialsDomainServers).  The box on the Security profile
   page (New-EssentialsDomainBox) lists the servers; its two buttons open one window
   (New-EssentialsDomainForm) for the ticked servers or for a group file.
   Save-EssentialsDomainChoice writes what was chosen - Set-ServerAttribute for a server's
   line, Set-GroupDirective for the file - re-reads the group files in place and drops only the
   "Domains|" entries, so the check rows stay worked out.
EVIDENCE  Get-ServerEssentialsEvidence counts one audited server's rows per action, in the
   classes of the compliance figures (topic E9) and two more for a row that is not assessable:
   Outside (the check reads nothing on a server) and NotJudged (it read the server and could
   not judge it).  Kept in the check-row cache under "Essentials|<server>", so it goes with the
   server's rows.  Get-EssentialsEvidenceTotals adds the servers of a domain up in one pass;
   Get-EssentialsEvidence turns one action's counts into the cell: "12 met, 3 not met, 1 by
   tailoring - 4 check(s), 6 server(s)".  The counts are also kept per statement of ASD's
   indicators (the Ne and Pe of the evidence rows), for the audit's rating, and per statement
   of "fully effective" a row names (Fe), for the statements in evidence.
CONTROLS  Get-EssentialsControlFacts gives, for an action, the controls ASD's guide names, the
   controls the checks that count for it cite, and how many of the named ones are cited.  A
   named control that was rescinded counts through the control that stands where it stood.
   Get-EssentialsControlCell writes them as a cell: "2 of 11 cited: ISM-1409 ISM-1622".  The
   cell of an action is kept with the check index: a grid asks for it once per domain.
THE TOOLKIT ITSELF  The Toolkit table names the actions the toolkit does part of, each with a
   reading of the toolkit's own records (Get-EssentialsToolkitFact): the record of Find hosts,
   the results on record for the servers of the domain (inventory, security audit, status
   check, scripts audit, an update read in effect), the update files with their signatures,
   the vendor's ratings, the change log, the expected settings and the tailoring rules.
   Nothing is asked of a server and no file of a library is read again.
   Get-EssentialsToolkitFacts gives the rows of one action in one domain and keeps each
   reading with the assessment; a domain with no server of the toolkit has none, and domains
   that hold the same servers share a reading that counts servers.  The cell shows them after
   "toolkit:", the action's page and the report under a heading of their own.  No rating
   comes from them.
THE AUDIT'S RATING  Get-EssentialsAuditFinding, for an action of the Rated table in one domain,
   over the audited servers of the domain:
      not effective        a "not effective" statement whose checks have a result short and
                           none met
      partially effective  a result short that no such statement accounts for
      no rating            nothing short ("no gap found"), or nothing to go by yet
   Met = compliant, accepted by tailoring, or an update still inside its timeframe.  It never
   gives "fully effective": the checks read part of what an action asks, and Open says what is
   left to the assessor.
STATEMENTS IN EVIDENCE  An evidence row names with Fe the statements of "fully effective" that
   say what its check reads.  Get-EssentialsInEvidence, for an action in one domain: a
   statement is in evidence when every result of the checks that name it is met on the audited
   servers - none short, none unread, none left unjudged; a result accepted by tailoring
   counts as met.  It gives the cell ("FE-1", or "FE-1 (11 of 12 servers)" where not every
   server is audited), the statement in ASD's words and what it rests on.
   Get-EssentialsAssessment keeps them as InEvidence; the row of an action carries the cell
   and its colour (Cells, for Set-GridRows), the roll-up the number of actions that have one.
   It is evidence and never a rating: no rating in force and no figure of the roll-up comes
   from it.
RATINGS  Set-EssentialsRating writes the assessor's rating of one action in one domain to
   security\essentials-ratings.json: rating, reliedOn (the evidence given with the rating),
   reason, by, date.  Get-EssentialsAnswerGap says what an answer lacks before a window records
   it, after ASD's process guide: a rating of partially or fully effective needs its evidence,
   one below fully effective its reason - the gaps found; "not effective" needs no evidence and
   "not assessed" neither.  It names the box that lacks it, and Set-EssentialsAnswerGap shows
   that box in the colour of something to act on, until it is written in
   (Reset-EssentialsAnswerBox).  Where nothing is on record for the action in the domain
   (Test-EssentialsNothingOnRecord), "not effective" is offered the reason "No evidence
   exists." (Set-EssentialsReasonOffer).  A rating that needs its evidence opens an empty
   Evidence box on the statements in evidence (Set-EssentialsEvidenceOffer); an offer left
   unchanged goes again with a rating that needs none.
   Get-EssentialsEffectiveRating gives the rating in force: the assessor's record, else the
   audit's, else not assessed.  The rating window (New-EssentialsRatingForm) opens on the
   audit's rating where no record exists.
THE SURVEY  Run survey... (Invoke-EssentialsSurveyAction) asks about the actions an assessor
   rates, one question after another, in a window of its own (New-EssentialsSurveyForm).  It
   opens on the first question with a domain still to answer - where the last run left off -
   and the list at its head pulls up any other:
      Get-EssentialsSurveyItems    the questions: one per action with a domain that is open or
                                   holds an assessor's answer - Domains, Open (no rating in
                                   force when the survey began), Recorded (an assessor's answer
                                   then), Ask (those of the two the survey asks about: of the
                                   domain surveyed, or all), Answers (domain -> the answer on
                                   record, kept up as the run records).  A domain the audit
                                   alone rates is in neither list
      Get-EssentialsSurveyTitle    a question in the list: the action, its principle, and how
                                   far it is answered (Get-EssentialsSurveyOpen: the domains
                                   asked about that hold no answer yet)
      Set-EssentialsSurveyPage     puts the window on a question: what the action asks, its
                                   notes (Get-EssentialsSurveyNotes: the controls ASD names as
                                   potential evidence sources, those the checks cite, what the
                                   audit leaves to the assessor), a row per domain with what
                                   is on record, ASD's indicators beside each rating
                                   (Get-EssentialsSurveyExamples), and the answer the domain
                                   shown holds - the first one still open, else the first
      Get-EssentialsSurveyTargets  the domains the answer goes to: the one picked; with "Same
                                   answer for every domain" every domain without an answer and
                                   every one that holds the same answer as the domain shown
      Update-EssentialsSurveyOffer the reason offered for "not effective" where nothing is on
                                   record for any domain the answer goes to; as a rating is
                                   ticked, first the evidence (Get-EssentialsSurveyEvidence:
                                   the statements in evidence that every domain of the answer
                                   with servers holds, those domains named)
      Save-EssentialsSurveyAnswer  Get-EssentialsAnswerGap, then Set-EssentialsRating per target,
                                   in place of the answer the domain held
      Step-EssentialsSurvey        Back, Skip, or on after a save: the same question again
                                   while one domain at a time is asked and one is still open
   An answer is on record as soon as it is saved, so a run can stop anywhere.  An answer that
   differs in another domain is not among the targets of the one shown, and a domain the audit
   alone rates is in no question's lists: the survey writes over nothing that is not on the
   page.  Get-EssentialsSurveyOutcome counts what a run came to, for the log line.
THE ROLL-UP - ASD's rules, over the ratings in force
   Get-EssentialsPrincipleRating  the lowest rating among the principle's actions in the domain:
                                  one action not effective = not effective; otherwise one not
                                  yet assessed = not assessed
   Get-EssentialsPrincipleState   the same with how far the principle has got: "Not assessed
                                  (1 of 3 rated)" while some of its actions are rated
   Get-EssentialsRollup (below)   per domain: the principles at each rating, and the percentage
                                  = (fully effective + 0.5 x partially effective) / the
                                  principles that apply, rounded DOWN; N/A while none is assessed.
                                  "Part rated" counts the principles not assessed yet that hold
                                  a rated action; ActionCounts is the actions by rating
SHOWN  Update-SecurityEssentialsPage fills the two grids of the page; Get-EssentialsActionHtml
   is the page of one action (what ASD asks, the rating in force, the statements in evidence,
   the checks with their results on the servers of the domain, what the toolkit itself puts in
   place, ASD's indicators);
   New-EssentialsChart draws two bars per domain - the principles by rating and, thinner, the
   actions by rating, where an action rated partially effective shows before its principle can
   take a rating; Export-EssentialsReport writes reports\Security-Essentials-<stamp>.html.
   A rating written repaints the chart and the page alone (Update-SecurityRatingViews): no
   check row depends on one.  Nothing here talks to a server: it reads the audit already made.
'@ }

    [pscustomobject]@{ Title = 'E13. Patch timeframes - what the vendor says of an update, and the record of the status checks'; Source = 'Update-StatusVerified'; Explain = @'
The ISM counts the time to patch from the day an update is released, and shortens it where
the vendor rates a vulnerability critical or reports it as exploited.  Five checks:
   SEC-PAT-01  the oldest update the server lacks: two weeks, seven days internet-facing
   SEC-PAT-02  Essential Eight view only: one month, two weeks internet-facing
   SEC-PAT-03  every update the server lacks by its own rating: critical = seven days (48 hours
               internet-facing), exploited = 48 hours (24 hours internet-facing)
   SEC-PAT-04  the newest update the server has is verified: a status check read its build
   SEC-PAT-05  that update was read in effect within its own timeframe
WHICH UPDATES ARE KNOWN - Get-KnownUpdates, the newest first, from two places:
   patches\update-ratings.json   written by the Download Toolkit on the internet side and
                                 carried across (Get-UpdateRatings in 04-Patches.ps1): per
                                 build the cumulative updates of the last months - KB, the build
                                 number it brings (UBR), the day of release, how many of the
                                 vulnerabilities it fixes are rated critical / reported exploited
   data\product-patches.psd1     one entry per build, kept by hand; it may carry Critical,
                                 Exploited and Rated
   An update both name is taken from the carried file.  Get-PatchReference gives, for a server's
   build, the known updates and the ones it lacks (Missing, the one released first at the head).
THE TIME  Get-PatchHoursOut counts from the END of the day of release in the vendor's time
   (08:00 UTC of the next day): the hours an update has been out for certain.  Get-PatchLimit
   gives the hours and the ISM control for a rating and a server class; Get-PatchRating reads
   the rating of one update, $null where neither place has it - SEC-PAT-03 then judges nothing.
THE RECORD - Update-StatusVerified (below), called by Get-ServerStatus for every answer
   A status holds a line per known update of its build: "KB|UBR|first read in effect|last read
   missing".  A server below an update: the last-missing time is this check.  At or above it:
   the first-in-effect time is set once and stays, with the last-missing time before it.  The
   lines travel with the status into state\servers\ (14-State.ps1), so they outlive the window.
   Get-PatchVerified reads one update's line.  A reboot sent from the tool takes the status of
   its servers out of the table: Set-StatusVerifiedKept puts their lines by first, and
   Get-StatusVerifiedEarlier hands them to the next answer, which goes on from them.
   SEC-PAT-05: Pass = read in effect within the timeframe.  Fail = a status check AFTER the
   timeframe still read it missing - the only case that is certain.  No check before the first
   that read it in effect: not assessable.  The timeframe ended between two checks, or within
   the day the release is known to: Amber, and the row says which.
SHOWN  Get-KnownUpdateRows is the table "Cumulative updates known for build N" on the page of
   a server (O/S Patching tab); Get-KnownUpdateReportRows the table "Operating system updates"
   of the Security report.
THE RECORD OF FIND HOSTS  Save-HostDiscoveryRecord (94-Networks-Hosts.ps1) writes what a Find
   hosts came to into security\asset-discovery.json; SEC-AST-01 reads it with
   Get-HostDiscoveryRecord - not assessable until one is there.
'@ }

    # =================================================================  PART S, CONTINUED - LICENSING
    [pscustomobject]@{ Title = 'S12. Licensing - the models, activation, KMS, RD Licensing CALs, RD Session Hosts'; Source = 'RemoteLicensingScript'; Explain = @'
WHY
  A licence reconciliation needs, per server, the model that applies and the count it is driven by -
  cores, processors, VMs, CALs - beside the activation state: Windows activation and its channel on
  every server, the KMS hosts and their counts, every RD Licensing server's CAL packs (installed,
  issued, available), every RD Session Host's licensing mode and grace days, the SQL Server and
  Exchange editions.  Reported with the software checks, in the Software report (prints to PDF).
THE COLLECTOR (lib\47-Licensing.ps1)
  RemoteLicensingScript runs with every software check, every Security audit and the self-check,
  read-only CIM:
    Win32_ComputerSystem,         the hardware the models count on: sockets, cores, logical processors,
    Win32_Processor               physical or virtual (the model and maker), a hypervisor present
    Win32_OperatingSystem         the edition (Standard, Datacenter, Essentials, evaluation) and version
    Msvm_ComputerSystem           a Hyper-V host's virtual machines (count, running, the first 200 named)
    SoftwareLicensingProduct      every product with a key: Windows (and Office) - LicenseStatus,
                                  the channel from the Description (KMS client, MAK, retail, OEM,
                                  evaluation; VLActivationType 1 = Active Directory), grace days,
                                  the KMS host it uses
    Win32_ServerFeature           the roles: RD Licensing, RD Session Host, broker, gateway, web
                                  access, Volume Activation Services
    SoftwareLicensingService      a KMS host (IsKeyManagementServiceMachine): current count, the
                                  count required, requests by outcome
    Win32_TSLicenseKeyPack        the CAL packs: type, per user or device, version, total, issued,
                                  available; Win32_TSIssuedLicense the issued CALs (counts per pack
                                  and status, the first 300 listed); Win32_TSLicenseServer activation
    Win32_TerminalServiceSetting  the RD Session Host: licensing mode, the licence servers
                                  (GetSpecifiedLicenseServerList), the grace days (GetGracePeriodDays)
  Everything travels as strings with | between the fields; ConvertFrom-LicensingResult reads them
  back on the hub.  A read that fails lands in Errors - it never fails the rest.  A CIM uint32 can be
  4294967295 ("not applicable"): every number is read as int64 (the first run cast one to int).
THE MODELS - Get-LicensingModelRows
  One row per licensable product per server: Windows Server 2016 and later per core (16 per server
  and 8 per processor at least, 2-core packs; a Hyper-V host on Standard needs a core set per two
  VMs, Datacenter covers them all; a VM reads the per-VM option, 8 core licences at least, or its
  host), Essentials per server, 2012 R2 and older per processor; SQL Server by edition - Enterprise
  per core (4 per processor or VM at least), Standard per core or Server + CAL, Express, Developer
  and Evaluation free; Exchange server + CALs; the RD Session Host's CAL mode; the licence server's
  packs; Office by channel (volume per device, Microsoft 365 per user); the KMS host itself.  The
  Activation column says volume (KMS, Active Directory, MAK) or direct (retail, OEM).  The rules
  are $script:LicensingRules: headed lists of short points (Windows Server, Essentials, CALs, SQL
  Server, Exchange, RDS, KMS, Office, the agreement) on the page, in the report and on a server's
  page; under every table: the agreement decides, verify with the reseller.
THE REPORT, THE PAGE, THE CHECKS
  Export-SoftwareReport carries Licensing models, Licensing totals (Get-LicensingTotals: physical
  and virtual servers, Hyper-V hosts and VMs, the core licences needed by product, Windows by state
  and channel, KMS hosts, RD Licensing servers and every CAL pack summed, RD Session Hosts, SQL
  Server by edition, Exchange) and Licensing by server (Get-LicensingRows); the browser prints the
  HTML to PDF.  The Licensing button of the Software console shows the same page
  (Get-LicensingReportHtml); a server's Security page has the short form of its own.  The Security
  audit collects it too, for SEC-LIC-01 Windows activated (grace = Warn), SEC-LIC-02 RD Session Host
  licensing configured (High: the grace period ends in refused connections), SEC-LIC-03 RD Licensing
  CALs available, none temporary, server activated, SEC-LIC-04 KMS host threshold reached.
'@ }

    # =================================================================  PART N - THE NETWORKS CONSOLE
    [pscustomobject]@{ Title = 'N1. The Networks console - RemoteNetworkScript'; Source = 'RemoteNetworkScript'; Explain = @'
WHAT IT IS FOR
  How the servers of a group hang together: where each is on the network, what listens on it
  and for whom, which servers talk to which, what goes outside the fleet, and what Windows
  Firewall does with each listening port.  Read-only, like Health and Security.
THE COLLECTOR  (91-Networks-Reading.ps1; it runs on the server through Invoke-Collector, B4)
  Get-ServerNetwork sends RemoteNetworkScript.  The answer is lists of text lines with | between
  the fields - small to send, and readable in the saved results:
    Adapters, Routes      the addresses with their prefix, gateways and DNS servers; the IPv4
                          routing table
    Listeners             TCP or UDP | port | process id | the addresses it is bound to
    Connections           in or out | process id | port | remote address | how many
    Processes             the program behind a process id: its file, product, services, account
                          and IIS application pool
    HttpUrls, Sites       the addresses HTTP.sys answers, and for which request queue; the IIS
                          sites with their bindings and applications
    Shares                share | folder | description - the folders the server shares
                          (Win32_Share, the shared folders only: type 0), 500 at most
    FwProfiles, FwActive  each profile (on or off, its defaults) and which one is in force
    FwRules               of the rules in force those that can say something about a port that
                          listens here: every rule that blocks, and the inbound rules for a
                          listening port, for any port or for the dynamic RPC ports (at most
                          NetworksMaxRules; FwRulesOther counts the ones left out).  A rule's
                          list of remote addresses is kept up to 200 entries, the rest counted
  Nothing is sent from one server to another, and nothing is left running on a server.
ONE CHECK IS ONE MOMENT
  A connection is there only while it is open, so Merge-NetworkSeen adds each reading to the
  ones before it and keeps the sum with the saved results (topic F9):
    in or out | program | port | remote address | first seen | last seen | readings | most at once
  The program is kept by name (Get-NetworkProgramLabel: a service host with its services, a web
  server's worker with its pool) - a process id means nothing at the next check.  A row that no
  check has seen for NetworksKeepDays goes.  The check's own WinRM session is not a finding
  and is left out.  A check that fails leaves the last good reading as it is.
THE CONSOLE  (90-Console-Networks.ps1)
  The views on the left, the table of the view at the top, the rows behind its selected line
  under it: Servers, Subnets, Listening ports, Connections, Outside the fleet, Firewall, File
  shares, Hosts not in a list (topic N6), Applications - and Migration when the Settings tab
  switches it on.  The banner of the tab says what it is for: Network, Host and Application discovery.  $script:NetworksViews
  holds the columns of every view; Update-NetworksView and Update-NetworksDetail fill them.
  Update-NetworksTree lists the views.  Hosts not in a list stands out there: the tree's own
  font is bold, and every other entry is given the plain one ($script:Gui['NetworksTreePlain']).
  A table names traffic by its direction at the server it is said of: ingress arrives at a
  listening port, egress leaves for one.  The rule tables keep Windows Firewall's own words.
  An address outside the fleet has its Name beside it - in the view, on the page of a server and
  in the report (Get-NetworksOutsideRows -Names, Get-SeenAddressNames; topic N6 says where a
  name comes from).
  FILE SHARES  Get-NetworksShareRows gives a row per share with the path it is reached by: the
  name the server has in its list, then the share (ConvertFrom-NetworkResult makes it).  Under
  the selected one Get-NetworksShareCallerRows lists who was seen connected to TCP 445 of the
  server - a connection is to the file sharing as a whole, not to one share.  The page of a
  server, the report, the servers of an application and the migration facts name the shares
  too (Get-ServerSharesText).  A reading taken before the check read the shares says "not read
  yet" (SharesRead).
  The Network map (topic N5) draws the same model in a window of its own; the report holds the
  map of everything and the map of each application.
'@ }

    [pscustomobject]@{ Title = 'N2. Get-NetworksModel - subnets, routes, connections'; Source = 'Get-NetworksModel'; Explain = @'
Every table and the Network map read ONE model, built from the last good readings of the servers
shown and kept until one of those readings changes (its Stamp):
  Servers   name -> the reading, parsed once (Get-NetworkParsed, ConvertFrom-NetworkResult)
  Owner     address -> the server that has it.  This is what turns "a connection to an
            address" into "a connection to that server"
  Subnets   worked out from each adapter's address and prefix: the members, and the gateways
            the members use there.  An address without a usable prefix (none, or wider than
            /8) is in no subnet: it must not make every address one of the fleet's own
  Edges     a connection between two servers shown: From, To, Port, the calling programs, in
            how many readings, first and last seen, and who saw it - the caller, the listener
            or both.  The Service and Role of the port come from what listens there
  Outside   a connection to or from an address that no server shown has
  Local     a connection between two programs of one server
A server answers for itself only, so a server of another group is "outside" until its group is
shown with this one - (all groups) shows the fleet as one.
SUBNETS  Get-NetworksSubnetRows says, for each subnet, which other subnets call its servers
(Ingress from) and which its servers call (Egress to), counted from the edges by
Get-NetworksSubnetPairs: two servers that share a subnet talk on that link and cross nothing.
With -Places (Get-NetworksMapHostPlaces, topic N5) a row also counts the hosts in no list that
have an address in the subnet, the stale records apart.
A server's routes other than its default route and its own subnets are its static routes
(Get-ServerStaticRoutes), named on its line under the subnet.
NAMES  What a port or a program is called, and its role (Web, Database ...), comes from
data\network-roles.psd1 (Get-NetworkService).  The port gives the name when the catalogue lists
it; a program the catalogue lists gives the role - a database on a port of its own is still a
database.  "Shared" marks what nearly every server has open, "ServerRole" what a server is
there for all the same (the directory on a domain controller).
'@ }

    [pscustomobject]@{ Title = 'N3. Resolve-ListenerFirewall - what the firewall does with a port'; Source = 'Resolve-ListenerFirewall'; Explain = @'
The Firewall column of a listening port is worked out from the rules, not tested: nothing is
sent to the port.
  1. The port is bound to the loopback address only        -> Local only
  2. For each profile in force on the server (FwActive; when that was not read, every profile -
     and the reasoning says so):
       the profile is switched off                          -> off
       the rules were not read                              -> unread
       Get-ListenerRules: the inbound rules in force whose profile, protocol, port, program and
       service all fit the listener.  A rule for "RPC" fits a TCP port of the dynamic range
       when the program and the service fit, and the reasoning says so
       a block rule for every address applies               -> blocked (it wins over an allow)
       an allow rule applies                                -> allowed; From = its addresses
       no rule applies                                      -> the profile's inbound default
  3. One word for the server: Firewall off when a profile in force is off; else Allowed when one
     allows; else Not read when the rules were not read; else Blocked.  ByRule tells a port a
     block rule shuts from one that nothing lets in.
The verdict comes with the rules that applied (the rows under the table) and the reasoning in
words (the server's page).  A rule that asks for an authenticated connection (IPsec) is named.
A BLOCK LIST  A block rule for listed addresses that names no port, program or service fits
  every port alike.  It is no rule of any one port: listed under each it would say the same
  thing on every line and hide the rules that are about that port.  Get-ServerFirewallSummary
  says it once for the server (Lists).
ONE CONNECTION  Resolve-ConnectionFirewall judges a port for ONE caller: of the rules that fit
  the port it keeps those whose addresses take in an address of the caller
  (Test-FirewallRemoteAddress: an address, a range, a subnet, LocalSubnet, DefaultGateway).  A
  block list is there only when the caller is on it.  A list that cannot be compared - a
  keyword such as Internet, or more entries than the check keeps - is counted in the text and
  decides nothing.
THE SUMMARY  Get-ServerFirewallSummary puts a server's listening ports in groups by who may
  reach them - open to any address, open to listed addresses, blocked by a rule, blocked
  because no rule lets them in, local only - each with the rules that make it so
  (Get-NetworksFirewallReachRows: the rows of the Firewall view).  The rule tables stay on the
  server's page and in the report.
A LONG LIST OF ADDRESSES  Get-FirewallAddressText writes a rule's remote addresses with a space
  after each comma, so that a table cell can break the line, and of a long list the first ones
  and how many there are.  The server's page gives each long list whole under the table
  (Get-NetworksAddressListLines); the report's CSV has it in a column of its own.  Those tables
  have column widths that add up to the page, so one long cell cannot push the others aside.
It is the server's own firewall only: a firewall on the network between two servers is not
known here, and the Help page says so.
'@ }

    [pscustomobject]@{ Title = 'N4. Applications, candidates, tiers and the migration facts'; Source = 'Get-CandidateApplications'; Explain = @'
An application is a set of servers with a name the administrators gave it
(92-Networks-Applications.ps1).
THE FILE  settings\applications.json, shared by everybody who uses the toolkit folder.
  Save-Application reads the file first and changes only its own entry, so two administrators
  who each name one both keep theirs.  Save-TeamFile writes beside the file and then moves the
  new one over it - a half-written file never replaces a good one - and a file that could not
  be read is first copied aside (<name>.unreadable-<when>.json).  Read-TeamFile reads it again
  only when it has changed on disk.  The Shared Links console keeps portals.json the same way.
CANDIDATES  What the readings say may be an application, for an administrator to confirm.
  Get-ApplicationLinks picks the connections that can make two servers one application:
  between two servers shown, to a port that is not one nearly every server uses (Shared in
  data\network-roles.psd1), not to a port of one server that more than ApplicationHubCallers
  (10) servers call - that is a service of the fleet, whatever it is called - and not from a
  server that calls more than that many servers (a backup, monitoring or discovery server).
  Get-CandidateApplications leaves out every server that is in a named application already and
  offers two kinds:
    a set     the servers those links join (union-find).  Evidence: who calls whom, on what
    a server  joined to no other, that listens as a tier (a web server, a database).
              Evidence: what it listens as, and its web sites
  The name offered is the web site's when the servers have exactly one of their own, else the
  lead server's - the database server, else the web server - "and N more".  A site name that
  two candidates would share, or that a named application has, is followed by the lead
  server's.  A candidate has no entry in the file: "Confirm candidate..." opens the editor with
  its servers ticked, and OK saves it as a named application - or, with Part of, adds them to
  a named application it is linked with.
LINKED WITH  Set-ApplicationLinkedWith (run by Get-ApplicationList) gives each application what
  joins it to the servers outside it, from the same links: per server and direction (ingress,
  egress) the ports, and where that server is - in a named application, a candidate or none.
  A server put in a list after its application was named is the common case; whether it
  belongs to the application or is one of its own is the administrator's call.  A named
  application is to review (Review) for each linked server in no named application that its
  Reviewed list does not hold.  New-ApplicationEditorForm lists those servers after its own;
  Save-ApplicationEditor saves the ticked ones, and the ones the window offered and that were
  left unticked go into Reviewed - in the file, so the next window and the next administrator
  see the same.  Resolve-NetworksTreeWant keeps the line selected on the left with a candidate
  whose servers changed, or that was confirmed.
TIERS  Get-ServerTierInfo: a server's tier is what it listens as - Database when a database
  listens on it, else Web when a web server does, else Application.  The ports nearly every
  server has open do not count, unless they are what the server is there for.
MIGRATION  Off until the Settings tab switches it on (NetworksMigration).  Get-MigrationFactRows
  lists per server what the consoles have read already - operating system, machine, processors,
  memory, disk, SQL Server instances, web sites, what it depends on and what depends on it -
  and "Not read yet" names the checks that have not run.  A server in no named application has
  a tier there only where it listens as one (a domain controller has none).  Set-ApplicationStrategy records the
  strategy chosen for a named application, one of $script:MigrationStrategies or none.  The
  toolkit records the choice; it does not make it, and it suggests none.
'@ }

    [pscustomobject]@{ Title = 'N5. The Network map - scene, layout, picture, window'; Source = 'New-NetworksMapScene'; Explain = @'
One picture of how traffic runs, top to bottom: who comes in (ingress), the servers, where
they go (egress).  It reads the model of topic N2 and asks no server anything
(93-Networks-Map.ps1).  Four steps, each a function that can be run on its own:
1. THE SCENE  New-NetworksMapScene -Scope ... -Item ... says WHAT a map holds - no co-ordinates:
     Everything       the addresses outside the fleet that call in, every subnet with its
                      gateway and its servers, the addresses the servers call
     A subnet         who calls into it, its servers, what they call
     A server         who calls it, what listens on it and what its firewall does with each
                      port, the programs that call out, and what they call
     An application   who calls it, its servers by tier, what it calls
   Bands hold lanes (web, application, other servers, database, the services of the fleet),
   lanes hold boxes, edges join boxes.  -Outside $false leaves out the addresses outside the
   fleet; -Common $false the services nearly every server uses (Shared in the catalogue).
   Complete-NetworksMapScene keeps a map readable: the busiest boxes of a lane are drawn, the
   rest counted ("+N more"), and a long list of outside addresses becomes one counted box.
   Notes say what was left out; the tables always list everything.
   THE HOSTS IN NO LIST are part of every map that shows the addresses outside the fleet.
   Get-NetworksMapHosts takes the candidates of topic N6 that have an address - what the
   readings saw, else what Find hosts asked the host at, never a public one - and
   Get-NetworksMapHostPlaces says in which subnet of the servers shown each lies.
   Add-NetworksMapHostNodes gives a subnet two lanes under its servers: HOSTS IN NO LIST, and
   STALE RECORDS in grey (the Online column of the host says "Stale record") - one row of
   each on the map of everything, two on the map of a subnet.  Add-NetworksMapFlows sends a
   connection with such a host to its box (the scene's HostAt).  A host elsewhere is a box
   among the callers or the called, under its name (Add-NetworksMapOutsideNode).  A window
   reads the hosts once for all its maps (-Hosts).
2. THE LAYOUT  Set-NetworksMapLayout gives everything its place.  A band has two parts: a
   column at its left for its words and nothing else (its name, what is said of it, where it
   leads, the names of its rows - broken into lines by Split-PictureLines), and right of it
   the boxes in rows.  The lanes of a subnet stand side by side while one row holds them
   (Get-NetworksMapOneRow), else under each other.  The sizes are in $script:NetworksMapMetrics.
3. THE PICTURE  New-NetworksMapPicture draws frames and words, arrows, boxes and the arrows'
   words in that order.  WHY NO HEADING CAN LIE UNDER AN ARROW: an arrow starts and ends on a
   box, each of its pieces stays between its two ends, and past a row of boxes it runs
   through a gap (Get-NetworksMapWay) - so it never leaves the part of the picture that is
   for boxes, and the words of the bands are not there.  It holds for any number of arrows,
   because it comes from where things are put and not from where the arrows happen to run.
   A port is written once: a box that listens says it itself, and the same words into one
   box are written at one arrow.  The words go where nothing else is (Test-NetworksMapFree:
   no box, no other words, no edge of a band); an arrow that finds no such place carries a
   dot.  The services nearly every server uses are drawn pale.
   Get-NetworksMapClashes checks a drawn picture: every word in its column, no arrow through
   the column or through a box, no words over anything.  It says nothing when all is well.
4. THE WINDOW  New-NetworksMapForm; its state is in the form's Tag.  The picture records what
   lies where (Hits); a click asks Get-NetworksMapHit, and Invoke-NetworksMapClick goes to
   the map of that server, subnet or application - on a host in no list it opens the page of
   the host over the map (Show-HostDetails) and stays.  The map it leaves is kept for Back
   (Set-NetworksMapScope, Invoke-NetworksMapBack).  Save as PNG... writes the picture as drawn.
THE REPORT  New-NetworksMapBitmap makes one map as a picture; Export-NetworksReport embeds the
   map of everything and the maps of the first 20 applications (ConvertTo-PictureHtml).
'@ }

    [pscustomobject]@{ Title = 'N6. Hosts not in a list - the directory, the readings, a group file'; Source = 'Get-HostCandidates'; Explain = @'
The servers and workstations that are known and that no group file names: candidates for a
server list (94-Networks-Hosts.ps1).  Only the online check sends anything to a host, and only
with the tick of the window Find hosts... opens.
WHERE THEY COME FROM
  The directory   Find-NetworkHosts asks every domain of the forest this computer is in
                  (Get-HostDomainNames) for its computer accounts, by LDAP, as the user of the
                  window (Read-HostDirectory).  ConvertTo-HostRecord says what an account is:
                  a Server or a Workstation by its operating system, a Domain controller, a
                  Cluster name (an account, not a computer), or Other.  A domain that does not
                  answer is named, and the others are read all the same.
  The readings    Get-HostSeenAddresses: the addresses the Network checks saw in a connection
                  with a server of a list, that no server of a list has, in a private range or
                  a subnet of the fleet.  They come from the model of topic N2, built here for
                  the servers of EVERY list (Get-HostsModel) - a host is a candidate when no
                  list has it, whatever group is shown.
  DNS             Resolve-HostAddressName asks for the name of each such address: DNS only, so
                  nothing goes to the address itself.  An address with a name is lined up with
                  its account.  Where DNS has no name for an address (no reverse record), it
                  is asked the other way round - Resolve-HostNameAddresses, for the address of
                  the listed servers without a reading, then of the accounts, the one that
                  logged on last first.  The first name that has the address keeps it.
  What was found is kept in $script:HostDiscovery for as long as the window is open.
A DOMAIN OUTSIDE THE FOREST  The login of the window reads its own forest.  Get-HostOtherDomains
  lists the domains outside it that Find hosts asks too: a domain an account of the operator's
  list is assigned to, and the domain of a listed server that is asked over WinRM with such an
  account (or with the login, once the server answered a check: a trust leads there).
  Test-HostDirectoryDomain looks in DNS for a domain controller first - the name of a server may
  end in a DNS suffix that is no domain.  Get-HostDomainAccount picks what to ask with: an
  account whose password the window has and that was not refused, else the login, else the
  password is asked for once (Get-PatcherCredential, topic B6).  Read-HostDirectory -Credential
  logs on to that directory with it, signed and sealed; the password goes nowhere else, which
  is why the directory is read from this computer and not through the server.  A refusal there
  is kept like a refused first logon (Register-AccountRefusal).
  An address the DNS of this computer has no name for is then asked of the DNS of one listed
  server of each such domain (Update-HostNamesByServer picks them with Get-HostNameServers):
  Read-HostNamesByServer runs $script:RemoteHostNamesScript there through Invoke-Collector -
  one WinRM call, DNS only - and keeps only an address it asked for with what can be a host
  name.  The answer is of that search: the HostNames table is never saved (14-State.ps1).
THE NAME OF AN ADDRESS  Update-HostAddressNames does the asking.  Find hosts calls it for every
  address, with the full limits.  A view that shows names (Outside the fleet, Hosts not in a
  list, the page of a server, the report) calls it too: then only the addresses not asked yet
  in this window are asked, for a few seconds at most, so DNS is asked once for an address; a
  pass that runs into its limit sets Held, and no view asks again until Find hosts has.  A
  public address is never asked.  Get-SeenAddressNames gives address -> name: a server of
  another list by its own reading (the model's Owner), any other address by what DNS said.
  Until the directory is read, a host DNS names has the kind "Directory not read".
ONLINE OR NOT  With -Online - the tick of the window - Find-NetworkHosts ends with
  Update-HostOnline: every host that is in no list, the servers first and 2,000 at most, is
  asked at the address the readings saw, else at the first one DNS has for its name that lies
  in a private range or in a subnet of the fleet - a public address is never asked.
  What is private is decided in one place, Get-NetworksMapAddressKind (topic N5), for the map,
  the names and this check alike: the private ranges, and the public ranges the Settings tab
  names as used inside (NetworksInsideRanges, read by Get-NetworksInsideRanges; each range is
  checked by ConvertTo-IPv4Range when it is saved - /8 or narrower).
  Test-HostAddressesOnline sends each address one ping and opens one connection to the WinRM
  port ($script:Config.WinRMPort), a hundred addresses at a time, and closes it at once: no
  logon, nothing is read.  The answers are kept in $script:HostDiscovery.Online by host.
  Get-HostOnlineText makes the word of the Online column of one: "Yes: ping, WinRM",
  "No answer", "No address in DNS", "Not asked: public", "Not checked" - and "Stale record"
  where nothing answered and the last logon of the account is more than 90 days back
  (StaleDays).
IN A LIST OR NOT  Test-HostNameListed: a host is in a list when a group file has its name, or
  its short name (Get-ServerLabel, A8).  The same short name under another domain is another
  host.
INTO A GROUP FILE  Add-HostsToGroup appends the names to the file of a group that is there -
  the file keeps its encoding (Get-TextFileEncoding), its line ends and every line it has - or
  writes a new <name>.txt in the toolkit folder (Get-GroupFileNameProblem says why a name
  cannot be used).  A list takes host names, so an address without a name cannot be added.
  Invoke-NetworksHostAction then reads the lists again (Initialize-ToolkitData), and every
  console has the group.  Where a ticked row could not go in, Get-HostAddNoticeText says what
  was added and names what was not.
THE PAGE OF ONE HOST  A double-click on a host - or a click on its box on the map - opens
  Get-HostDetailsHtml in the details window (Show-HostDetails): what the directory, DNS and
  the readings know of it, the ports by which it and the listed servers call each other
  (Get-HostPortRows), every connection (Get-HostConnectionRows), and what Find portals...
  offers for it (topic P2).  Get-HostAddressPlace says where an address lies.  The page shows
  what has been read and asks nothing.
THE WINDOWS  New-HostFindForm is what the Find hosts... button opens first: the steps of the
  search, the tick for the online check, and what in the server lists helps the search find
  more (Get-HostFindText - Help shows the same lines).  Cancelled, nothing is asked.
  New-HostGroupForm asks where the hosts go.  The state of each is in the form's Tag.
'@ }

    # =================================================================  PART P - THE SHARED LINKS CONSOLE
    [pscustomobject]@{ Title = 'P1. The Shared Links console - links, support details, licences'; Source = 'Save-Portal'; Explain = @'
WHAT IT IS FOR
  One set of links for the whole team - the consoles of the hypervisor, the hardware, the
  backup, the vendors' support sites - instead of a bookmark list per administrator.  A link
  can carry its support details and its licences (95-Console-SharedLinks.ps1).
THE FILE  settings\portals.json, written through Save-TeamFile like applications.json (N4).
  A link: Id, Name, Url, Category, Vendor, Note, Support (Phone, Email, Portal, Account,
  Contract, Ends, Hours, Note), Licences (Product, Model, Quantity, Ends, KeyKeptAt, Note),
  Found, Changed, ChangedBy.
NO SECRET IS KEPT
  The file has no field for a password or a licence key, and the window has no box for one.
  Get-PortalSecretProblem refuses, in every box, a text that looks like a licence key (four or
  more groups of five letters or digits with dashes between them, a digit among them).
  "KeyKeptAt" says where the key is kept - a password safe, the vendor's portal.
ONLY A WEB ADDRESS IS KEPT OR OPENED
  Test-PortalAddress: it starts with https:// or http://, is a well-formed address and has no
  user name in it.  Save-Portal checks it, and Open-Portal checks it again at every press - the
  file can be edited by hand, and what is handed to the browser must still be a web address.
  Start-PortalBrowser hands the address to the default browser of the operator PC; the toolkit
  itself makes no connection.
SAVE-PORTAL  Get-PortalProblems names the first thing wrong (a name is needed, at most 60
  characters and not in use; the address; an end date written year-month-day; a secret) and
  nothing is written.  Otherwise the file is read, the one link added or replaced, the file
  written, and the log says who added or changed which link.
THE CONSOLE
  A button per link, a column per category (Update-PortalTiles, Set-PortalTileLayout).  The
  buttons are built anew only when the links shown change: a press on one ends in a repaint of
  the console, and the button that was pressed must still be there.  Under the categories is
  ONE table of every link, Support and licences (Get-PortalRecordRows): a row for the support
  details of a link, a row for each of its licences, what ends first at the top - so a support
  contract stands in one place.  Get-PortalEndStatus gives the word and the colour of an end
  date (Expired, Ends soon within PortalLicenceWarnDays, Current, No end date).  The report has
  the same table; its CSV adds the hours and the support portal ($script:PortalRecordColumns).
'@ }

    [pscustomobject]@{ Title = 'P2. Find-FleetPortals - the portals the servers host'; Source = 'Find-FleetPortals'; Explain = @'
"Find portals..." sends nothing to a server - and nothing to a host unless the second tick of
its window is set (THE TWO TICKS, below).  For the servers of the lists it reads what the Network check
of the Networks console has saved (Get-NetworkParsed, topic N1) and offers addresses, each with
a name, a category and what it was found from.
  1. IIS sites     a link per site: its https binding where it has one, the host name of the
                   binding where it has one, else the server's name.  A site named in NotSites
                   of data\portal-catalogue.psd1 is left out.  An application under a site that
                   the catalogue knows (/CertSrv, /RDWeb ...) is a link of its own.
  2. HTTP.sys      the addresses HTTP.sys answers for another program than the web server.
                   The addresses of Windows itself (NotPortals: remote management, device
                   discovery ...) and the loopback ones are left out.
  3. Listeners     a program that listens on TCP for the network, not Windows itself, and is
                   either known to the catalogue by its program or its service, or listens on
                   a port whose role is Web (data\network-roles.psd1).
Get-PortalKnown looks a find up in the catalogue: the name, the category, the vendor, and
where the catalogue says so the scheme, the port and the path of the address.
Add-PortalCandidate keeps one offer per address and marks it:
  Sure   an IIS site, or a product the catalogue knows - ticked when it is offered
  Saved  the address is a link already - not offered again
THE HOSTS IN NO LIST  Find-NetworkPortals offers the consoles of what is no server of the
lists - an appliance, a Linux server, a management card.  The hosts are those of the Hosts not
in a list view (Get-HostCandidates, topic N6): what the readings saw, and what Find hosts read
from the directory and DNS in this window.  Get-PortalAppliance looks a host up in the
Appliances lines of the catalogue:
  SeenPort   a port a listed server was seen to call the host on (the egress rows of the
             model, Dir 'out'): the port of a console - 5480, 8834 ...  Offered ticked.
  Host       the short name of the host.  Offered ticked when the port of that console was
             seen as well; by its name alone it is offered unticked (-NotSure), and not at all
             for a disabled account, or one that has not logged on for StaleDays and did
             not answer Find hosts.
A web port a listed server was seen to call (Get-NetworkService: role Web) is offered unticked,
as "Web address, port N" - unless that port of the host has an offer already.  A workstation
is never offered.  Without the second tick nothing is sent to a host, so what a host IS, is not known
for certain: that is why a name alone is never ticked.  Found starts with "host in no list:".
Get-PortalOffers puts both together, one offer per address.  Find-NetworkHosts ends by saying
in the log how many of the hosts it found can be a portal.  The one thing asked: the DNS of
this computer, for the name of an address no view of the Networks tab has asked about yet
(Update-HostAddressNames, topic N6) - a link is offered under a name where there is one.
The window (New-PortalFinderForm) lists the offers and says beside its heading what the hosts
in no list rest on (Get-HostDiscoveryText); OK hands the ticked ones to Add-FoundPortals,
which saves them in one write and logs who added them.
A portal nothing here knows - a vendor's site - is added by hand.
THE TWO TICKS of the window find more.  Both are unset when it opens, and it opens whatever
is offered so far (Show-PortalFinder).  Update-PortalFinderOffers acts on either, and makes
the list again.
THE FIRST  "Look for hosts in no list first": Find-NetworkHosts (topic N6) without its online
check - the directory and DNS, nothing is sent to a host.  It is done once in a window and the
tick stays set: what was found is known to the Networks tab as well.  Pages read before are
asked for again where the second tick is set, because more hosts are known then.
THE SECOND  "Ask the hosts in no list for the title of their web page" - the one step of this
tab that sends something to a host (Update-PortalPages -> Read-HostPages):
  who     Get-PortalPageHosts: the hosts of the view but a workstation and one most likely gone
          (Test-PortalHostGone), 500 at most, each at an address INSIDE - what the readings
          saw, what Find hosts asked, else the first address of DNS in a private range or a
          subnet of the fleet.  A public address is never asked.
  ports   Get-PortalPagePorts: PagePorts of the catalogue.  First a connection to each port, a
          batch at a time, closed as soon as it is open (the online check of N6 does the same).
  page    Read-HostPage: to an open port "GET /" with Host, User-Agent (the name of the tool),
          Accept-Encoding: identity and Connection: close - no logon, no cookie.  Over TLS the
          certificate is not looked at: an appliance signs its own, and nothing secret is sent.
          It reads until the title is in - 64 KB and three seconds at most.  A port that
          answers over TLS and sends no page in time is Status 0: a console that wakes slowly.
  on      Get-HostPage: the usual way of the port first (TLS, but for 80, 8080 and the http
          lines of the catalogue), then the other.  A redirect is followed three times at most
          and only on THIS host - its address, its name, a name with the same first label; the
          connection always goes to the address that was asked.  A name in an answer is never
          looked up.
  title   ConvertTo-HostPageTitle: text from outside - entities read, tags and control or
          direction characters out, one line, 40 characters.
  many    The pages of eight hosts are read at a time: each host by a worker of its own - a
          second PowerShell in this process that is given the page functions as text and
          nothing else (Get-HostPageWorker) - and a host is never asked two things at once.
          90 seconds in all; what was not asked is said (Cut).
Find-NetworkPortals -Pages names a page by its own title: ticked when Get-PortalTitleKnown
finds a word of it in PageTitles, or the port is the port of a console the catalogue knows for
the host; a title in NotTitles (an error, an empty web server) is no offer, and that port is
not offered from the readings either.  Nothing of the answers outlives the window.
'@ }

    [pscustomobject]@{ Title = 'P3. Remote Desktop - a session to a server, as the account the toolkit has'; Source = 'Connect-RemoteDesktop'; Explain = @'
THE VIEW  "Remote Desktop" in the tree of the Shared Links tab (96-SharedLinks-RemoteDesktop.ps1):
  Get-RemoteDesktopRows makes a line per server of the group files - the account it is asked
  with (Get-ServerAccount, topic B6), what a click does with the logon
  (Get-RemoteDesktopPlan), whether the last network reading saw port 3389 listen, when a
  session was last started here.  Nothing is asked of a server or of the credential store.
A CLICK  Connect-RemoteDesktop.  The name is checked first (Test-RemoteDesktopName: letters,
  digits, dots, dashes, underscores) - it is the only thing the program is given, so it must
  not be readable as a switch.  Then, by the plan:
  windows   the current login: mstsc.exe /v:<server>, nothing else.  Windows signs on or asks.
  ask       the password of the account is not in this window: Get-PatcherCredential asks for
            it (not while another action runs).  No password, no session.
  hand      the logon is handed to Windows for this start - below.
  refused   the account was refused in this window (THE FIRST LOGON, topic B6): nothing is
            handed over.
WHY THE CREDENTIAL STORE  mstsc.exe takes a logon from one place: the credential store of
  Windows, under the name TERMSRV/<server>.  cmdkey.exe would put it there, but takes the
  password on its command line - process auditing would record it - and keeps it on disk.  So
  the toolkit calls Windows itself (advapi32: CredWriteW), with:
    kind      a generic logon - the kind the program reads for a name given with /v:
    kept      for this Windows session only (CRED_PERSIST_SESSION): not on disk
    comment   the name of the tool and the number of this window - how it knows its own again
  The password goes from the SecureString to memory the call reads, and that memory is wiped
  (Set-RemoteDesktopLogon).  Get-RemoteDesktopStore makes the four calls as a type in memory -
  no compiler runs, no file is written; where that cannot be done, sessions start without a
  logon handed over and Windows asks.
WHAT IS LEFT ALONE  Get-RemoteDesktopLogon reads what the store has for the server first, the
  password never: a logon somebody saved himself - by the program's "remember me", by cmdkey -
  is 'other': it is not overwritten, and Windows uses it.  Remove-RemoteDesktopLogon deletes
  only what carries this window's own comment, and looks at the generic kind alone
  (-OwnOnly): a logon of the domain kind saved for the same server does not stand in the way.
TAKING IT BACK  Invoke-RemoteDesktopSweep, from a timer of the window (Start-RemoteDesktopWatch):
  when the program has gone (ten seconds at least after the start), after HoldSeconds (30), and
  for every logon at once when the window closes.  The program reads the logon when it
  connects - seconds after the start.  Until it is taken back, a program of the same Windows
  user can read it: the manual says so.
THE LOG  "REMOTE DESKTOP to <server> started by <who> as <account> (<why that account>)", with
  "handed to Windows for this start" or "Windows asks" and the reason, and a line when the
  logon is taken back.
'@ }

    # =================================================================  PART F - GUI AND FAULT FINDING
    [pscustomobject]@{ Title = 'F1. The GUI shell - Show-ToolkitGui'; Source = 'Show-ToolkitGui'; Explain = @'
Plain Windows Forms, no designer, no XAML.  The window is a SplitContainer: the console tabs
on top, the shared log box and status bar underneath.  Each console file adds its own tab
through the same helpers (New-PatchingConsole, New-SoftwareConsole, New-HealthConsole,
New-SecurityConsole, New-NetworksConsole, New-SharedLinksConsole, New-CommandsConsole, New-CodeTourTab,
New-SettingsConsole, New-AboutConsole):
   Register-ConsoleTab   a TabPage whose header is painted in the console colour (owner-drawn
                         TabControl - the DrawItem handler in this function)
   New-ConsoleBanner     the coloured banner with title and subtitle
   New-ConsoleToolbar    the button strip (56 px: room for 40 px buttons)
   New-GroupPicker       the Group drop-down; Initialize-ToolkitData fills every one of them
   New-ConsoleGrid       a ListView with the given columns (tick boxes unless -NoCheckBoxes)
   Set-GridRows          rows in, cells out: cell text = the property named like the column,
                         row colour from a script block, tooltip from a property, ticks kept
   Set-GridSort          a click on a column heading: the rows by that column, the same heading
                         again the other way round, a third time the order they were built in.
                         Get-GridSortKey makes the text sortable (9 before 10, 12.5.0 before
                         12.10.0); the rows themselves are handed back (Invoke-GridSort), so
                         ticks, colours and tool tips stay with them, and the next Set-GridRows
                         comes back in the same order.  While rows are handed back
                         $script:GridSorting is set: a ListView raises ItemChecked for every row
                         it is given, and the handlers return at once
   Show-DetailsWindow    the scrollable text window every double-click opens
Controls are kept in $script:Gui so the helper functions - and the event handlers - can reach
them.  A handler runs long after the function that built the control has returned, in whatever
scope is current when the event fires, so a local variable of that function is $null by then:
handlers read $this (the control that raised the event) or $script:Gui, never a local.  Docking order
matters: the Fill control is added first, then Right/Top/Bottom edges, then BringToFront()
on the Fill control.
Every button goes through Invoke-GuiAction: disable the state-changing buttons -> run ->
catch errors into the log -> repaint -> re-enable.  Invoke-ConsoleRefresh runs the refresher
of the console on screen (Register-ConsoleRefresher); the others are marked stale and repaint
when their tab is opened, so a click stays quick with hundreds of servers; while a console
repaints, the status bar says so and the pointer waits (Show-RepaintNotice).  Where a repaint
has seconds of work per server ahead of it - the Security console working out the check rows
of three or more audited servers (Update-SecurityGrids) - Invoke-WithLoadingBox does that work
behind a box that counts the servers off, and fills the pages before the box closes.  A crash in a
button never kills the window; it shows up as [ERROR] with the line that failed.
NO REPAINT WHERE NOTHING CHANGED  A button whose action changes nothing a console shows - a
report written, a folder opened - is tagged -NoRepaint, and an action whose window was closed
with Cancel says so for that run (Set-RepaintSkipped): no repaint follows.
WHAT A REPAINT WORKS OUT AGAIN  The check rows worked out for a server are kept
(Get-CheckRows, Get-SecurityRows) until something they were made from changes.  A collector
that stored new results, or saved results taken from disk, forget the rows of those servers
(Clear-CheckRowCache -Servers).  A file edited by hand forgets the rows of the console it
feeds: an SOE standard the Health rows, the profile, the tailoring or the record of a
discovery the Security console's (Clear-CheckRowCache -Console; Test-ToolFilesChanged says
which).  A data file that reads differently, the update ratings and a group file forget
everything.
READ-ONLY buttons (every Health and Security button, status checks, reports, tick/untick)
are tagged -ReadOnly and stay enabled during an install: the install's wait loop pumps the
message queue (DoEvents), the click arrives in the middle of it, and Invoke-GuiAction runs
the read-only action nested, without touching the busy flag.  One nested action at a time.
"-ReadOnly" means: changes nothing a server runs on and starts no install (it may still save a
JSON file, and a status check removes the toolkit's own finished OS patch tasks - see B3).
A dialog opened from a nested action - an editor, a confirmation, "open the report?" - is
refused with a log line while the outer action runs (Test-GuiDialogAllowed), because a modal
window would suspend the install's wait loop; and a nested collector skips the servers being
installed on and never offers the credential prompt (see B4).
A console that builds its page only when first opened (About, and the Commands cheat sheet)
puts a script block in $script:Gui['OnFirstShow']; the tab-change handler runs it once.
While an action runs the window refuses to close (FormClosing) - the install itself is a
SYSTEM task on the server and would carry on, but the copies, the launches and the watch's
records belong to the window (untick Auto-check or press "Let the servers go" first); with
unsaved changes on the Settings tab it asks first.  When the GUI closes, any stored credential is cleared.
THE FIRST SIZE  Get-ToolkitStartSize measures the right-hand panels of the O/S Patching and
Software consoles (every control they hold, plus banner and toolbar) and opens the window tall
enough to show all of them without scrolling, up to the screen's working area and 1600 px wide.
The log underneath gets 220 px and gives way, down to 120 px, on a short screen; a screen
shorter still opens the window maximised.  The log's height is set before the first paint, so
nothing jumps.
From the console:  $f = Show-ToolkitGui -NoShow   (builds the form, no window)
'@ }

    [pscustomobject]@{ Title = 'F2. Update-ServerList - the O/S Patching grid'; Source = 'Update-ServerList'; Explain = @'
Rebuilds the O/S Patching ListView from three things: $script:Groups (rows), $script:Patches
(one column per file, with its [type]) and the Status results (cell values via
Get-PatchVerdict), plus the Roles and Software columns from the Inventory results.
Ticks survive a rebuild.  Row colour: white = not checked, grey = unreachable (hover =
reason), pink = pending reboot, yellow = something READY, green = everything installed,
cyan = an OS patch run is open (INSTALLING), purple = a run ended without a result (RUN
UNKNOWN).  One cell has its own colour: Trellix Agent, orange when the services are off.
The Health and Security grids are built the same way through Set-GridRows: a row object
per server, the row colour from Get-LightColour (the worst check).  The Health grid has no
Light column: each cell that stands for a check carries that check's own colour
(Get-HealthCellColours), so a green or amber cell shows inside a row that is red for
another finding; the Server, Group, Checked and Worst cells keep the row's colour.
'@ }

    [pscustomobject]@{ Title = 'F3. Troubleshooting checklist'; Source = ''; Explain = @'
GRID SHOWS "FAILED" / A GREY ROW FOR A SERVER (any console)
  1. Tick it, press "Test WinRM port (ticked)" (O/S Patching tab).  No answer -> network/firewall/
     service: on the server:  winrm quickconfig ; Get-Service WinRM
  2. Answers but status fails with Access is denied -> the prompt offers an account for it
     (an administrator's), or assign one in "Accounts...".  "not asked - ... was refused":
     that account's first logon was refused - enter its password again (Accounts...).
  3. Kerberos errors -> use the FQDN in the group file.  Never set TrustedHosts=*.
     A server of another forest: the tool asks for an account of its own domain (B6).
  4. Hover the grey row: the tooltip is the error.  Full text in the log.

A SERVER 2019 BOX SHOWS "READY" FOR A SERVER 2022 PATCH
  Should not happen: the target build is read from inside the file and compared with
  the server build; an unreadable build is blocked.  If it does, check patches\_info\<file>.txt
  and the log line for that file.

TWO SERVERS SHOW DIFFERENT "NEWEST HOTFIX" KBs BUT THE SAME BUILD
  Compare the Build column, not the KB.  Same build = same cumulative update level.  A server
  patched by Windows Update also got the .NET cumulative update that day, so its newest entry
  may be the .NET KB; a server patched by this tool only got the one file you gave it.

"NO (PFRO ONLY, IGNORED)" IN THE PENDING REBOOT COLUMN
  No hard reboot flag is set, but PendingFileRenameOperations exists.  Double-click the server
  to see the file paths.  Temp or anti-virus files: ignore.  Windows servicing files: reboot.

"BLOCKED: SERVICING"  /  "REBOOT ... refused: servicing still running"
  dism or wusa is running, TiWorker is actively using CPU, or the Windows Update agent says it
  is installing.  Another admin, Windows Update, or a previous run that timed out.  Wait a few
  minutes and try again; on the server:  Get-Process dism, TiWorker, wusa | Select Name, CPU
  (an idle TiWorker - CPU not climbing - no longer blocks anything).

ONLY A FEW HOTFIXES ARE LISTED
  Normal.  Get-HotFix shows CBS packages still present; each cumulative update replaces the
  one before it.  Double-click the server: the details window shows both Get-HotFix AND the
  full Windows Update history, with dates, results and titles.

INSTALL FAILS
  * 0x800F0922 -> reboot the server first, then retry.  Check the SSU is included.
  * "staging failed" -> copy problem: free space on C:, the folder's owner/ACL, or the session dropped.
    "...exceeded the configured MaxEnvelopeSize quota" -> a request was bigger than the
    server allows; the tool halves its slice size and retries by itself.  The
    "failed at:" line under every error names the file and line of our code.
  * "signature check failed" -> the file is not the Microsoft original.  Download it again.
  * "staged file hash changed" -> something modified the file on the server between the copy
    and the install.  Investigate before retrying.

THE ROW STAYS CYAN, "INSTALLING (n min)" - OR TURNS PURPLE, "RUN UNKNOWN"
  The install is a SYSTEM task on the server; nothing on this PC holds it.  INSTALLING = the
  run is noted in settings\patch-runs.json and no result has been read yet: wait, or press
  "Check status (ticked)" - the status check reads the run marker and result files and
  records the result (a long DISM is normal; InstallTimeoutMin only ends the watching).
  RUN UNKNOWN = the run ended without a result (the task is gone, the server rebooted
  mid-way, the launch lost its answer): press "Analyse a failure (ticked)" - it reads the
  server's own logs, says where it broke, and clears the note.  A status check that later
  finds the run still going turns the row back to INSTALLING.

HEALTH / SECURITY: "COLLECTOR NOT AVAILABLE: Settings (...)"
  That collector was never run for the server, or it failed (the reason is in brackets).
  Press the tab's Check / Audit button for that server; look for [ERROR] lines in the log.

SECURITY: MANY AMBER ROWS SAYING "WAS NOT COLLECTED (auditpol returned no rows ...)"
  auditpol and secedit need an administrator on the server.  Assign an administrator's account
  ("Accounts...") and audit again.  The Settings keys (SMB, TLS, UAC ...) are mostly readable anyway.

SECURITY: EVERYTHING IS GREY
  The profile's classification may be set to a level where those controls do not apply, or
  a tailoring rule with scope "all" disabled them.  Open the Security profile page and the Tailoring
  page; the Note column of a grey row says which it is.

"DATA FILE UNREADABLE" IN THE LOG
  A data\*.psd1 file has a syntax error (an unbalanced quote, a curly quote pasted from a web
  page) or contains something other than values.  The log line names the file and the line.
  The tool keeps running without that catalogue (the checks that need it say so).

A JSON FILE WILL NOT LOAD ("Could not read ... as JSON")
  soe\*.json, security\profile.json or security\tailoring.json was edited by hand and is no
  longer valid JSON (a missing comma or quote).  The tool falls back to defaults until the file
  is fixed; the log line names the file.

NOTHING HAPPENS WHEN I CLICK / THE WINDOW WILL NOT CLOSE
  The status bar says what it is busy with.  Buttons are disabled on purpose while a
  job runs, and the window refuses to close until the action finishes.  The console
  window behind the GUI shows the same log in colour.

A CHECK SAT ON ONE SERVER FOR MINUTES / "NO ANSWER WITHIN 180 S OF ITS TURN"
  A server that is down, wedged, or that the account gets no answer from used to hold a
  whole check until the collector's time limit (600 s).  Now each server has its own budget,
  SilentServerSec (Settings tab, 180 s): one that has not answered that long after its turn
  began is given up on its own - a grey row with that reason - and the others carry on.  A
  check with a limit of its own (Impact 900 s, Analysis 300 s, a command at CommandTimeoutSec)
  gives each server that long instead: a slow but working server is not a wedged one.
  "Stop waiting" on the status bar gives up on every silent server at once.  Neither touches
  an install or a command that may change a server: those run to their own limit.

DISM SAID INSTALLED (EXIT 0) BUT THE STATUS CHECK STILL SAYS READY
  A .NET Framework rollup for ANOTHER Windows build (the Server 2022 file on a Server 2019
  box) is not refused by DISM: its wrapper package goes in with every part skipped as not
  applicable, DISM returns 0, and Get-HotFix never lists the KB (field, 2026-11).  Now the
  build is read from the update.mum inside the rollup's cab, so such a file shows
  "Blocked: wrong OS" before anything is copied; and an install that ends with exit 0 and
  no reboot is checked against Get-HotFix and the servicing store - a KB that is not there
  is reported FAILED with that reason, never "Installed".  Get the rollup for the build.

THE INSTALL SEEMS STUCK
  It almost never is.  Watch for the progress lines every 45 s: "CBS stage 1 out of 1 at
  NN%".  As long as the percentage moves or TiWorker CPU seconds keep climbing, wait.
  Only if dism.exe is gone, TiWorker CPU stops climbing AND the percentage is frozen for
  10+ minutes should you look at C:\Windows\Logs\CBS\CBS.log on the server.

"POWERSHELL IS IN CONSTRAINEDLANGUAGE MODE"
  AppLocker / WDAC is blocking scripts on this PC.  Sign every .ps1 with a certificate the
  policy trusts (topic F6, MANUAL.md "Code signing"), or run the tool from a PC where PowerShell
  is in FullLanguage (and .ps1 files are allowed).

I WANT TO RUN A STEP BY HAND
  Open PowerShell in the root folder, set $NoGui = $true and dot-source the launcher (see
  topic A1), then call any function: Get-ServerStatus, Get-ServerHealth, Invoke-Checks,
  Get-SecurityRows, Export-HealthReport ...
'@ }

    [pscustomobject]@{ Title = 'F4. How to extend the tool'; Source = ''; Explain = @'
ADDING THINGS
  A benign stopped service / task code / ignored product -> data\benign-services.psd1
  An agent to look for on the servers                    -> data\soe-agents.psd1
  A third-party product to track                         -> data\known-apps.psd1
  A new month's cumulative update                        -> data\product-patches.psd1
  An expected security setting (any collector key)       -> data\security-settings.psd1
  A new fact about a server                              -> one Add-S line in RemoteSettingsScript
  A logic check                                          -> New-Check in 30- or 40-Console-*.ps1
  A new remote collector                                 -> a self-contained Remote*Script block,
                                                            a Get-Server* wrapper calling
                                                            Invoke-Collector, a Needs name
  A new console                                          -> a lib\NN-Console-*.ps1 file with
                                                            New-<X>Console -Tabs, add it to the
                                                            launcher's list and to Show-ToolkitGui
After any edit, restart the tool.
HOUSE RULES: ASCII only (PowerShell 5.1 reads a file without a BOM as ANSI), "} else {" on one line, no closures in
checks, every remote block self-contained, every list sent as flat text lines, event handlers
read $this or $script:Gui (never a local of the function that built the control).
'@ }

    [pscustomobject]@{ Title = 'F5. The Settings tab - Save-ToolkitSettings'; Source = 'Save-ToolkitSettings'; Explain = @'
THE LAYERS  lib\01-Config.ps1 holds the defaults.  At start-up the launcher calls
Import-ToolkitSettings, which lays settings\settings.json over them - but only the keys listed in
$script:SettingSpecs (lib\12-Settings.ps1), and only after ConvertTo-SettingValue has checked each
one against its spec: bool, int with a range, plain-ASCII text with a length, a list, the change
fields, the per-action rules, the confirmation steps.  A value that does not fit (a hand edit gone
wrong) is skipped with a WARN line naming it, and its default stays - a typo can never switch a
safeguard off.  Not offered at all, among others: RequireValidSignature, AllowUnknownTargetBuild,
the WinRM port and timeouts, the folders, the query windows and intervals, the fleet caps
(01-Config.ps1 only - its comment lists them).
THE PAGE  (60-Console-Settings.ps1)  Eight boxes: the confirmations (an editable table - Ask, step,
question, the text after a No - with Add / Remove / Move up / Move down), the change records (system,
required fields, a Recording drop-down per action), the running log, warnings and safety limits,
the Software console (its timeout, packages shown at once), the Commands console (its timeout, how
much of an answer is kept), Health thresholds, the Security console (ImpactDays).  Any edit shows
UNSAVED CHANGES.  Set-SettingsForm fills the page, and
Get-SettingsFormValues reads it back - read back unchanged, the page changes nothing.
SAVE  Get-SettingsPreview lists every change and the ones that weaken a safeguard (a confirmation no
longer asked, an action recorded less strictly, a field no longer required); with any of those the
confirmation's default answer is No.  Save-ToolkitSettings (below) writes only what differs from the
defaults - so a default changed in a later version still reaches everything not set here - writes
the file beside the old one and moves it over (a half-written file never replaces a good one),
applies the values at once, logs every change with who made it, and the consoles re-judge their
rows with the new thresholds when next shown.
'@ }

    [pscustomobject]@{ Title = 'F6. Code signing and the About tab - Sign-Toolkit.ps1'; Source = 'Get-ToolkitSignatureRows'; Explain = @'
WHY  Where the execution policy is AllSigned, or application control (AppLocker / WDAC script
rules and similar) trusts only signed scripts, an unsigned .ps1 is refused - or runs in
ConstrainedLanguage, where Add-Type and WinForms do not work: the launcher stops with a message.
Sign-Toolkit.ps1 (root folder) signs every .ps1 with your organisation's certificate:
   -Thumbprint <tp>        sign (no -Thumbprint: list the code-signing certificates)
   -TimestampServer <url>  RFC 3161 timestamp - the only network call, and only when given
   -Check                  report every file's signature, sign nothing
TESTED UNDER AllSigned (2026-10-21)
  * only the .ps1 files are checked; Import-PowerShellDataFile and the parser read unsigned .psd1
    files, JSON is plain data, and script blocks (what Invoke-Command sends) are not files - so
    the Software tab can still write data\software-packages.psd1, and nothing on a server needs a
    signature
  * a signed copy runs exactly as before; the signature block is ASCII and the BOM stays
  * an edit inside a signed file -> HashMismatch; text added after the signature block -> NotSigned
  * a PC that does not trust the chain refuses the file with "is not digitally signed" - which
    is misleading: -Check, or the About tab, shows UnknownError (signed, chain not trusted)
TRUST comes from the PCs that run the tool (Group Policy): the issuing CA in Trusted Root, the
certificate in Trusted Publishers (AllSigned without a prompt), a publisher rule for application
control.  Sign LAST: sign again after every update.
THE ABOUT TAB (70-Console-About.ps1)  The version, the author and the support address (Copy support
email), the GitHub link (Copy GitHub link - the tool never opens it and sends no mail; the page refuses
any navigation), this copy's PowerShell version, language mode and
execution policy, and Get-ToolkitSignatureRows (below): every script, loaded at start or by hand,
its status in plain words, signer, expiry and timestamp.  The page is built when the tab is first
opened ('OnFirstShow') and on Check signatures again.  Migrate from a previous version... brings the
data of the folder of the version before into this one (71-About-Migration.ps1, topic F11).
LOADING THE SCRIPTS ON THIS PC (2026-10-29: the field test of version 1 asked before every script)
Get-ScriptLoadingRows says what the next start meets: the execution policy a Group Policy sets
(Get-ScriptPolicySource - it overrides the launch command's Bypass), the "downloaded" mark of each
script (Get-ToolkitFileZone reads the Zone.Identifier stream: the zone API ignores it on a local
file - tested), a folder on a network path in the Internet zone, the signatures and whether the
signer is a Trusted Publisher.  Get-ScriptLoadVerdict turns that into green / amber / red.  The
buttons are ON THE PAGE in that section (Get-AboutActionsHtml; a click is wired after each load by
Register-AboutActions and run a moment later by a timer - the action rebuilds the page; a saved
copy has no buttons).  They act on THIS PC only, each after a Yes:
  Unblock the scripts         Unblock-File on the marked scripts
  Self-sign on this PC        Invoke-ToolkitSelfSign: a certificate made here (the key size and hash
                              chosen in the dialog against the ISM - 3072 / SHA-384 offered first - the
                              key not exportable), trusted in Root and Trusted Publishers (every user when
                              run as an administrator, else this user - Windows asks), every script
                              signed, then its private key deleted whatever happened.  Trust FIRST:
                              a No to Windows' question signs nothing
  Create a signing request    New-ToolkitSigningRequest: certreq -new makes the key (this user, not
                              exportable) and signing\*.req, with a .txt of what to ask the CA for -
                              the tool never talks to a CA
  Install the CA certificate  refused unless a request made here has its public key; then certreq
                              -accept, and where that refuses (the CA's root is not trusted here yet)
                              the certificate is joined to the request's key directly - never a
                              search of the key providers (the smart-card one asks for a card)
  Sign with a certificate     Invoke-ToolkitSign with a code-signing certificate whose key is here
KEY AND HASH AGAINST THE ISM  The three dialogs share Add-CodeSigningPanel: the classification (the
Security profile's to start), the key size and the certificate hash - only what meets the
classification's minimum is offered (Get-CodeSigningChoices) - and Get-CodeSigningCheck's rows:
ISM-0476 / 1765 (RSA modulus), 1766 / 1767 / 1768 (SHA-2 output), 0477 (a signing-only key pair),
1917 (post-quantum by 2030).  Which applies, and the words shown, come from data\ism-catalogue.psd1;
the thresholds are in $script:CodeSigningRules.  Script signatures are SHA-256 whatever is asked:
Windows PowerShell 5.1 writes SHA-256 into a script's signature even for SHA-384 (tested) - shown
as fixed, and at TOP SECRET it does not meet ISM-1768.  A red row asks again (Confirm-CodeSigningGaps).
'@ }

    [pscustomobject]@{ Title = 'F7. The Commands console - Get-CommandRisk'; Source = 'Get-CommandRisk'; Explain = @'
For an investigation, one step at a time: type ONE command, tick the servers, Enter.  Every
server's answer comes back under its own heading; read it, take what it shows into the next
command (a service's PathName into Test-Path, a process Id into Get-CimInstance Win32_Process).
The cheat sheet (data\command-cheatsheet.psd1) holds one-line commands by topic - deliberately no
chains: each answers one question.  Use this command (or a double-click) puts one in the box with
its first <placeholder> selected (Select-CommandPlaceholder, a moment later by timer, because a
double-click hands the focus back to the tree when it finishes).
BEFORE ANYTHING RUNS  Get-CommandRisk (below) reads the command with the PowerShell parser - it is
never run on the operator PC - and walks the syntax tree.  It is an ALLOW list: only what it can
show to be read-only is read-only; everything else MAY CHANGE a server.
  read-only    every command (CommandAst) is a Get- or Test- command, or one that only filters,
               sorts, picks, formats or converts ($CommandReadOnlyNames - Format-Table, not
               Format-Volume); or a tool on $CommandReadOnlyTools by its BARE name, with arguments
               matching its Allow pattern and not its Deny pattern (sc.exe qc, not sc.exe delete;
               ping, not ping -t).  Aliases are resolved first, from a table read once: sc is
               Set-Content, gsv is Get-Service, ? and % are Where- and ForEach-Object.
  may change   any other command; a tool given by path (C:\temp\ipconfig.exe could be anything)
               or with arguments worked out at run time; & $x; a method call not on
               $CommandSafeMethods (.Delete(), .Kill(), [IO.File]::Delete); ForEach-Object Kill;
               > file; setting a property ((Get-Item x).Attributes = ...); ${C:\file} = ...;
               -Repair on a Test- command.  Nested blocks are walked too: "$(Stop-Service x)",
               & { Stop-Service x }, a Where-Object filter.  Since the 2026-10-29 review (R6):
               a cast, typed variable or -as to a type outside $CommandValueTypes (a cast runs a
               constructor: [IO.StreamWriter]'file' empties the file); a static property of such
               a type outside a comparison; a write to function:, alias: or env:, or to
               $PSDefaultParameterValues and the *Preference variables; ForEach-Object
               -MemberName:<method>; Format / Replace except on a provable string; every native
               argument that is not a constant (brackets, variables, --%); netsh only as
               <known contexts> show; route print and arp -a/-g word by word; certutil -store /
               -hashfile with plain arguments; Win32_Product (reading it repairs every MSI);
               using / #requires that load code.
  refused      Restart-Computer and shutdown (Reboot (ticked) checks for servicing and
               records event 920), and commands that wait for someone at the server's screen.
A <placeholder> is replaced by x for the analysis, so a cheat-sheet entry is coloured by what it
WOULD do (dark red = may change) while Run waits for the real value ("Fill in").
RUN  Start-CommandRun.  Read-only: Invoke-GuiAction -ReadOnly (so it may run alongside an
install; the collector skips the servers being installed on).  May change: a normal action -
Request-ChangeRecord (action "Command (may change)", Settings tab), a Yes/No naming the command,
the reasons and the servers (No is the default), the pre-action confirmations when
CommandAskSafety is on, then change-log.csv rows (approved, then the result per server) and the
server's own record (topic F8).  The answer of each server lands in the grid's Last result.
'@ }

    [pscustomobject]@{ Title = 'F8. RemoteCommandScript - one command on the server'; Source = 'RemoteCommandScript'; Explain = @'
What runs on the server for the Commands tab (collector 'Command', Invoke-ServerCommand).  The
typed text becomes a script block THERE ([scriptblock]::Create) and runs as you, in a WinRM
session that loads no profile.  Every stream is merged (*>&1) and streamed into a list, so what
came out before a terminating error is kept; errors come back as "ERROR: ...", warnings as
"WARNING: ...", Write-Host lines as they are, a tool's own error text (stderr) unchanged.  The
objects are turned into text ON the server (Out-String -Width 250), so the answer reads as the
server's own console would show it - and nothing but a string travels back.
  CommandTimeoutSec   the job is stopped after this (per wave of MaxParallel servers)
  CommandMaxOutputKB  each answer is cut at this size (Truncated = $true, the pane says so)
  Result              ok / N error(s) / FAILED: <message>, plus ", exit code N" from a tool
-Record (only for a command that may change the server): a line in C:\WinRMToolkit\change-log.txt
and Application event 930 BEFORE it runs ("starting") and AFTER ("finished: <result>") - so even
a command that cuts the connection (Restart-Service WinRM) leaves its start on record.
-Before: the text that defines the toolkit's own commands a command names (Get-CommandOwnText),
dot-sourced on the server ahead of the command.  There is one: Remove-OldToolkitFolder
($CommandOwn; Get-CommandRisk says "may change").  Its body is $RemoteOldFolderScript with the
two folders of lib\01-Config.ps1 written in - RemoteStagingBefore (C:\PatchStaging, what the
versions before 2.5 kept on a server) and RemoteStaging - and RemoteStagingScript, so the new
folder is made and locked as for any staged file.  It takes no argument.  On the server it
  refuses   while the old folder is in use (a \WinRMToolkit\ task that starts from it and runs
            or has not run; a program whose command line names it, other than one under its
            tasks\); the folder in use now, one around it or inside it; a link in its place;
            a folder of Windows (the Windows folder and the program folders with all that is in
            them, the folders of program data and of the profiles), or one that holds any
  moves     change-log.txt (its lines in front of the new file's, never twice), the run-,
            result- and task- files and *.log of the root, software\ and tasks\<task>\
  deletes   the old folder with the rest - never through a link: with one inside, the records
            are moved and the folder stays ("Left in part")
and answers Removed / Nothing to do / Left in part; the new change-log.txt gets a line.
Run it on THIS machine:
   & $RemoteCommandScript 'Get-Service WinRM' $false 'me' '' 'C:\Temp\x' 256 250
'@ }
    [pscustomobject]@{ Title = 'F9. Saved results, Last checked, the self-check and the spoke'; Source = 'Invoke-SelfCheck'; Explain = @'
WHY (field test 2026-11)
  The window forgot everything when it closed, and a few domain controllers under a security
  baseline refused remote PowerShell ("Access is denied" whatever the account) while RDP worked.
  lib\14-State.ps1 answers both.
SAVED RESULTS
  Every console paints from $Results[<collector>][<server>].  Invoke-Collector marks each server it
  touched (Set-StateDirty); a 700 ms timer in the window writes the files a few at a time
  (Save-DirtyStates, about 250 ms a tick), all of them when the window closes, at once without a
  window.  One file per server, state\servers\<name as typed>.xml, Export-Clixml depth 8: the good
  result of every collector, the latest failed attempt of the others, who wrote it and when.
  Import-SavedResults reads them (Import-ServerStates): at the first open once the window is on
  screen, behind the "Loading last data" box that counts the files off (Show-SavedResultsLoading,
  from the window's Shown handler, so a big fleet's files never hold the window back), and at a
  Reload only the files written since - that is how a self-check or a spoke that writes into the
  hub's share arrives.  Merge-StateDocument lays a file over the table collector by collector: the
  newer result wins, so a partial run never wipes a fuller one.  Import-Clixml builds property bags only: a
  results file cannot run anything.  KeepResults (Settings tab) turns the writing off;
  ResultsKeepDays deletes a file no check has written for that long.
A FAILED CHECK KEEPS THE GOOD RESULT
  Invoke-Collector: a server that fails while the table holds a good result keeps that result,
  marked with the attempt (Set-ResultFailure: LastAttempt, LastError).  The grids paint the data
  with its age; the WinRM cell says FAILED in grey (O/S Patching, Software), the Worst / Top red
  text says it first (Health, Security).  An action asks Get-ActionResult, which hands back an
  "unreachable" stand-in for such a result: nothing is installed, rebooted or planned on data the
  server did not confirm this time.
LAST CHECKED
  Every grid: Format-LastChecked (yyyy-MM-dd HH:mm) and Get-ResultAgeColour - PaleGreen up to
  ResultFreshDays, Khaki up to ResultStaleDays, LightCoral beyond (Settings tab).  One cell; the row
  keeps its own colour.  Get-LastCheckedTip is the row's tool tip: the age, the failed attempt.
PARTIAL ROWS (field finding 2026-11-06)
  Every check button collects Status and Inventory, a Health check collects Settings: one console's
  check fills part of another's table, and a row built from that passed for a finished check.
  Get-ConsoleCollectors names what each console's rows rely on; Get-ConsoleCoverage says whether
  every one has a result and gives the OLDEST of their times - the row's Last checked, so a row is
  never fresher than its weakest input.  A row short of one says PARTIAL in grey (the WinRM cell
  on Software, Worst or Top red on Health and Security), names what was never collected and is
  left out of the dashboards (Test-SecurityCollected).  Invoke-Checks gives a check whose collector
  was never asked the verdict NotCollected (grey); one that ran and was refused stays Error (amber).
WINRM: NO
  "; winrm: no" on a server's line, or "# winrm: no" in its file (Read-GroupFile, Test-RemoteDisabled):
  Invoke-Collector never calls it, every action takes it out (Remove-RemoteDisabledServers), the
  WinRM cell says self-check and its name cell is grey in every console.  Remove-ServerResults (the
  "Clear saved data (ticked)" button) forgets a server on this PC: every collector's result and its
  results file, so the rows say not checked until the next check.  The "Mark winrm: no (ticked)" button writes the mark on the ticked
  servers' lines (Set-RemoteDisabledMark, through Set-ServerAttribute like the SOE and class
  entries) and takes it off again when every ticked server carries it; the group files are read
  again at once, so "Check status (all shown)" skips the server from the next press.  Its results
  come from itself:
     Start-WinRMToolkit.ps1 -SelfCheck [-ResultsFolder <the hub's state\servers share>] [-Only Status]
  run on the server, in a copy of the toolkit folder.  Invoke-SelfCheck (below) sets the server list
  to this computer, runs the collectors of Get-SelfCheckSteps through their own functions
  (Invoke-Collector runs them as a local job - no WinRM call to itself), writes the one file and
  returns the outcome; the launcher turns it into the exit code (0 every collector answered, 1 one
  failed, 3 no file).  New-ServerCopies (the Copy for a server button: the ticked marked servers, or
  every marked one) writes state\server-copies\<server>-local-winrm\ per server (New-ServerCopy,
  Get-ServerCopyFolderName): a
  ready-to-carry copy of the toolkit - scripts, catalogues, standards, pictures, settings; never the
  patches, installers, group files or results (Get-ServerCopyItems) - with settings\spoke.json filled
  in with the hub folder and the results folder as the server sees them (Get-ToolkitUncPath: this
  PC's folders through its administrative share, \\<fqdn>\<drive>$\... - SMB, TCP 445, from the
  server to this PC, the one port besides WinRM and only when a share is used), INSTRUCTIONS.txt and, when
  asked, Run-SelfCheck.ps1 from New-SelfCheckPackage - a short launcher of the self-check with the
  results folder baked in; the collectors stay the toolkit's own, never copied out, so a self-check
  always matches the hub's version.  Import-ResultsFile
  (the Import results button) takes such files from anywhere; Resolve-StateServerNames finds the
  name the hub lists the server under (short name or FQDN).
THE SPOKE
  Start-WinRMToolkit.ps1 -Spoke - or a plain start of a copy written by Copy for a server: its
  settings\spoke.json carries the mark ServerCopy (Test-ServerCopyFolder), the launcher sets the
  spoke itself, and a spoke start passes the mark on.  Initialize-SpokeMode asks for the hub folder
  and the results folder (Show-SpokeSetupDialog; the answers kept in spoke.json and offered again),
  Set-SpokeFolders points PatchFolder and SoftwareFolder at the hub's and StateFolder at the
  results folder; Get-PatchGroups returns one group, "This computer".  Every check, install and
  reboot then runs locally (Test-ThisComputer), from the hub's files; the results file goes where the
  hub reads it.  Logs, reports and the change log stay in the copy.  The hub's vetting caches are
  read and trusted - the same file by size and time (Get-PatchInfoCacheFolders; the software cache
  is keyed by the path under software\, so a share path matches) - and never written: what the copy
  vets itself goes under its own root (Get-SoftwareVettingCacheWritePath).
'@ }
    [pscustomobject]@{ Title = 'F10. Several windows on one folder - sessions, the update lock, refresh'; Source = 'Invoke-SessionTick'; Explain = @'
WHY (2.4)
  Administrators log on to the one management server and start the same toolkit folder, several of
  them at once, and one administrator opens a window per group of servers.  Two windows could start
  an update on one server, and neither saw what the other had found.
lib\15-Sessions.ps1 lets the windows see each other through small files in the folder they share.
Nothing is sent anywhere, and no server is asked.
WHO IS HERE  state\sessions\<id>.json, one per open window (Start-ToolkitSession when the window
  shows, Stop-ToolkitSession when it closes): who, since when, the action that runs, when the window
  was last in front, and a heartbeat rewritten every SessionBeatSeconds (Write-SessionBeat).
  Test-SessionAlive: on this computer the PROCESS decides whether a window is still there - a window
  that ended without closing loses its file at the next look of any other window.
  A folder this account may read and not write: the session is read-only (NOT LISTED in the mark) -
  it sees the others and their locks, is refused a server they hold, and writes nothing.
THE UPDATE LOCK  state\locks\<first label of the server>.json  (Get-ServerLabel: srv01 for
  SRV01 and for srv01.corp.local; an IP address is kept whole - its first number is not a name)
  Request-ServerLock   nobody holds it: the file is CREATED in one step (CreateNew), so of two
                       windows that ask at the same instant only one succeeds - the other one's
                       CreateNew fails and it reads who has it.  ONE look at the folder decides
                       between "create" and "there already"; a file left unreadable is replaced
                       through a handle no other window can open, and only if still unreadable
                       this window, or the same person with no action running there: granted
                       anyone else, or an action running there: refused - unless -TakeOver
  Confirm-ServerLocks  what the eleven update buttons call first: it returns the servers this
                       window may go on with, names the holders of the others, and offers the
                       take-over (default No; logged as UPDATE LOCK TAKEN OVER)
  Complete-ServerLocks at the end of the action (in a finally): a server with an update still open
                       (Get-ServerUpdateOpenText: an install run noted, a reboot pending - Windows'
                       own flags or a software install that ended with 3010) keeps its lock as
                       "open"; any other loses it.  A lock taken fresh stays only where the action
                       did something: -Changed names those servers (the results of an install or a
                       removal), so a server the plan left alone, or an action stopped at a
                       confirmation, leaves no lock behind for a reboot that was pending before.
                       -Release: the action opens nothing itself - STAGE ONLY, a reboot, the agent
                       buttons.  A lock that was "open" before the action stays as it was
  Update-ServerLocksFromStatus  any window, at every look: an open lock whose server shows nothing
                       open in a status read after the lock was written is lifted - it has rebooted
  Checks, audits, reports and commands never ask for a lock.
MESSAGES  state\messages\<for window>~<time>-<from window>-<n>.json, there for seconds only
  Send-SessionMessage     one line of plain text (ConvertTo-MessageText: no line break, no control
                          character, 500 characters at most) to every other window that takes
                          messages (Get-MessageRecipients): one file each, written under another
                          name and renamed, so nobody reads half a file
  Receive-SessionMessages at every look the files named for this window are read and DELETED in
                          the same step.  The sender's name is the one its window is listed by,
                          not the one the file gives.  A file for a window that is gone is
                          removed a minute later by whichever window sees it.
  $Session.Talk           the conversation: a list in memory, and the only copy.  Not one line
                          goes to the log, the change log, the saved results or a report;
                          Clear-SessionMessages (Stop-ToolkitSession) drops it with the window.
  Update-MessageFlash     unread lines: the mark is gold and grey in turn and names who wrote,
                          the window's title and icon change with it (Get-ToolkitIcon -Alert) -
                          a timer of half a second that runs only meanwhile (Invoke-MessageTick)
  Set-SessionMessagesRead the page was opened or clicked into: the flash ends, and a note
                          without text (-Kind 'seen') ends it in this person's other windows
  Show-SessionsPage       the page behind the mark is a window that is NOT modal: it stays open
                          beside the consoles and opens while an action runs.  A modal one would
                          hold the action up until it closed (Test-GuiDialogAllowed).
  Test-MessagesOn         the box on the Settings tab (SessionMessages), and the window is listed.
                          Unticked while the window is open: its entry says so at the next look,
                          what waited unread stops flashing, and a line another window wrote
                          before it saw that is deleted unread (Remove-WaitingMessages).
ANOTHER WINDOW  for whoever has an action running and wants to go on working
  Start-ToolkitWindow     Start-Process of a new powershell.exe with Start-WinRMToolkit.ps1 of this
                          folder.  It inherits this one's account, rights and environment - the
                          execution policy of the session among it - so it starts as this one did;
                          the toolkit never elevates.  A second press within eight seconds starts
                          nothing; Confirm-ToolkitWindowStarted says in the log, ten seconds on,
                          when the new PowerShell has already ended.
  New-SessionMark         the New window button, left of the mark.  It is not one of the buttons
                          Invoke-GuiAction greys out while an action runs, and it never stands on
                          the console's title: too narrow a banner hides it (Set-NewWindowButtonPlace).
  Show-BusyOffer          what every "this has to wait for the running action" calls: the line in
                          the log, and a small window with Open another window and Close
                          (New-BusyOfferWindow).  NOT modal, for the reason above; one at a time;
                          Invoke-GuiAction closes it when the action ends (Close-BusyOffer).
  Test-NewWindowOffered   not on a copy for a server: neither the button nor the offer.
THE LOOK  Invoke-SessionTick, one WinForms timer, every SessionReadSeconds:
   1 the heartbeat, when due, when the window's activity changed or its Messages box was saved
   2 Update-SessionView: the two folders are listed and a file is read only when its time changed
   3 Update-ServerLocksFromStatus
   4 Import-OtherSessionResults: the time of state\servers\ says whether anything was written; the
     files are taken in (Import-ServerStates -Quiet, only those that changed) when the folder has
     been still for one look, never in the middle of an action - and not before the window has
     read the saved results itself behind "Loading last data" (Start-SessionResultsWatch, called
     when the window is on screen): until then every file is new, and a look during the start
     would read them all before there is a window to show them in
   5 Receive-SessionMessages: the messages folder is listed, a file for this window is taken in
   6 Update-SessionMarks, and ONE repaint of the console on screen when something it shows changed
SHARED FILES THAT NEEDED CARE  (Windows: a file that is open is not replaced, two handles opened for
  append both write at the end they found, and a file's time moves when a write BEGINS)
  state\servers\<server>.xml   Save-ServerState lays a file another window wrote over the table
                               first (the newer result of each collector wins; the rows worked
                               out before are forgotten and the console repaints), writes a
                               .part of its own and moves it - tried again while the other window
                               reads the file; Save-DirtyStates keeps the server marked until it
                               is written.  Two windows that wrote in the same moment: the one
                               whose results are missing sees that at its next look and writes
                               again with both (Test-StateNewerHere)
  settings\patch-runs.json     Save-InstallFlags opens it so that no other window can read or
                               write meanwhile, reads what it holds NOW, lays its one change over
                               that (-Set, -Remove; -AddMissing notes a run only where the file
                               holds none for its server) and writes through the same handle;
                               Get-InstallFlags reads it again when its time or size changed, and
                               keeps its table when the file is held at that instant.  A check
                               records a run only when its look could know it (B10, step 8)
  logs\Patcher-<date>.log      one writer at a time (others may read): a window that finds it
                               taken tries again, six times in a quarter of a second
  changes\change-log.csv       the same: a row is tried again, never dropped because two met
  state\sessions, state\locks  a file read in the middle of its write keeps its old content AND
                               its old time (Update-SessionView), so the next look reads it
Try it: open the toolkit twice.  $Session ; $Session.Others ; $Session.Locks ; Get-SessionMarkText
        Get-MessageToText ; Send-SessionMessage -Text 'hello' ; $Session.Talk
'@ }
    [pscustomobject]@{ Title = 'F11. Migration - the data of the folder of a previous version'; Source = 'Invoke-Migration'; Explain = @'
WHY (2.4)
  A new version arrives as a folder of its own.  What the site built up in the folder before it -
  lists, libraries, tailoring, standards, settings, results, the change log - was carried across by
  hand, file by file, with no word on what the new version makes of it.
lib\71-About-Migration.ps1 is the About tab's "Migrate from a previous version..." button
(Show-MigrationWindow; Test-MigrationOffered: not on a copy for a server).
FIVE RULES
  * the previous folder is only READ - nothing in it is changed, moved or deleted
  * nothing of it is RUN - Read-ToolkitConfigText takes its version from the TEXT of its
    lib\01-Config.ps1 (the parser; constants only); JSON, .psd1 and results files are read as data;
    no script and no file of lib\ is ever copied
  * only what is TICKED comes across, and a file it replaces is kept first:
    state\migration\<time>\replaced\<its path under this folder>  (Get-MigrationKeptPath)
  * what came is read AGAIN by this version (Invoke-MigrationRerun) - nothing the previous version
    had worked out about it is taken over
  * ONE STEP goes to the servers, after a Yes and a change record (THE SERVERS below); nothing
    else calls a server - what else needs one is listed (Get-MigrationTodo), never started
THE FOLDER  Get-MigrationSource: Ok / Reason, Version, Findings.  Refused: this copy's own folder, one
  inside or around it, no launcher with its lib\01-Config.ps1, a copy for a server (spoke.json), a
  newer version - and a version that cannot be read from the text of lib\01-Config.ps1, or is no
  version number: the folder has to show that it is the older one, it is never taken for one.
  Get-MigrationSuggestion fills the box: the folder beside this one that holds the newest older
  version.
THE COMPARISON  Get-MigrationPlan: one step per kind of data, each a list of items
  (New-MigrationItem): State New / Same / Differs, Tick, Kind, From, To, Bytes.  Get-MigrationTarget
  is the ONE table of where each kind lives here, so the comparison and the copy cannot disagree.
    Lists     Get-MigrationListItems      byte for byte; ticked when not here, when newer there, or
                                          when the list here names no server - never a file whose
                                          lines are mostly not server names for this version
    Patches   Get-MigrationPatchItems     same name and size = Same; the SHA-256 the previous
                                          version recorded rides along (Read-MigrationPatchNote)
    Software  Get-MigrationSoftwareItems  package entries field by field (Kind 'package'), then the
                                          files; a package that differs is NOT ticked
    Security  Get-MigrationSecurityItems  profile.json, tailoring.json; no tick for a file that
                                          cannot be read as JSON
    Soe       Get-MigrationSoeItems       soe\*.json, the same
    Settings  Get-MigrationSettingsItems  Kind 'settings' (Get-MigrationSettingsPlan), software-shown.json,
                                          applications.json, portals.json and tasks.json (the team's files
                                          of the Networks and Shared Links tabs and of Task Scheduler; no
                                          tick for one that is not JSON),
                                          Kind 'runs': the install runs still noted as open
    Results   Get-MigrationResultsItems   check by check: is a result there newer than the one here
                                          (Get-MigrationResultsNewer)
    History   Get-MigrationHistoryItems   Kind 'changelog' (no tick when it cannot be read as one);
                                          logs, reports and signing requests as Kind 'folder', not
                                          ticked, no script among them (Test-MigrationScriptName);
                                          a file of the same name that differs here is named
                                          (Test-MigrationSameFile) - "all here" is said only when
                                          nothing is missing and nothing differs
  Get-MigrationRoom adds up the ticked bytes per disk and holds them against what is free there;
  Get-MigrationSummary is the last step, and Fits = $false refuses the copy.
THE COPY  Invoke-Migration (below) calls Invoke-MigrationItem, which goes by Kind:
    file       Copy-MigrationFile: copied to <name>.migrating and its length checked; only THEN
               does the file here move to the kept folder and the new one take its name.  A copy
               that breaks off leaves this folder as it was.  A read-only mark is not carried over
    package    Add-MigrationPackage: ConvertTo-SoftwarePackageDraft, Test-SoftwarePackageDraft, then
               Add- or Update-SoftwarePackage -Remark; the catalogue as it was is kept once
    settings   Save-ToolkitSettings -Values <the plan>: each value through ConvertTo-SettingValue
               over this version's defaults - the Settings tab's writer, never the file itself
    runs       noted in settings\patch-runs.json (Save-InstallFlags -AddMissing): only for a
               server this copy has no run noted for at that moment
    changelog  Merge-MigrationChangeLog: the records that are not here, in order of time - written
               through a handle no other window can open, and only when the file is as long as
               it was when read (a row another window added meanwhile: read again, five times)
    folder     only the files that are not here; one that is here is never replaced
    results    last, once Get-PatchGroups has read the lists: Import-ResultsFile - the merge of the
               Import results button, the newer result of each check kept
  An item that fails gets the outcome Failed, and the rest goes on.  The settings count as applied
  only once their file is written (Save-ToolkitSettings stops when it cannot take its place).
AGAIN BY THIS VERSION  Invoke-MigrationRerun: rows of Result, Area, Item, Detail.  Should it or
  Get-MigrationTodo break off, the report still lists what was brought across, and says so.
    patch files  Get-PatchFileInfo: Vetted, Hash differs, Not trusted, Not read
    software     Get-SoftwarePackageFiles: Registered, Offered, Blocked, No package, Not offered
    lists        Read, Read in part, Not a list
    security     Not read (a file that is not JSON: this version's defaults are in use)
    tailoring    Read, No such check, No such scope, Review due
    SOE          Read, Read in part (an item of a type this version does not know), Not read
    settings     Applied, Not taken, Weaker, Worth knowing
THE SERVERS  Invoke-MigrationServerFolder, from Complete-MigrationInWindow once the lists are read
  again.  Get-MigrationServerFolder holds RemoteStaging of the previous lib\01-Config.ps1 (its
  text) against this copy's: where the previous one is RemoteStagingBefore and this copy keeps
  another folder, one question (both folders, the servers counted by list), Request-ChangeRecord
  ("Command (may change)"), the pre-action confirmations when CommandAskSafety is on, then
  Invoke-ServerCommand 'Remove-OldToolkitFolder' on every server of the lists (topic F8): a row
  for each server in change-log.csv, every answer on the Commands tab (Show-CommandRun).
  Get-MigrationFolderOutcome reads one answer - Removed, No old folder, In use, Not done, Left in
  part, Failed, No answer in time, No answer, Not called; Get-MigrationFolderRows makes one row
  for each outcome, a count and the first twelve names, for the report.  Not run, or not done on
  a server: a line of Left for the administrator.
THE REPORT  New-MigrationReportHtml: Left for the administrator, The previous folder on the
  servers by outcome (when that step ran), Read again by this version, Brought across, Not
  ticked: as it is here.  Save-MigrationReport writes reports\Migration-<time>.html.
THE WINDOW  New-MigrationWindow: $Gui['Migration'] holds Source, Steps, Index (one past the last step
  is the summary) and Run.  Show-MigrationStep paints the step, Save-MigrationTicks keeps its ticks
  on the items, a double-click opens the row in full (Show-MigrationItemDetails: the settings that
  change, the fields of a package that differ - Get-MigrationItemDetails), Start-MigrationCopy asks
  once and locks the window until the copy has ended;
  Complete-MigrationInWindow reads lists, libraries and results again (Initialize-ToolkitData),
  runs the step for the servers and opens the report.
Try it (it only reads):  $s = Get-MigrationSource -Path 'C:\airgap-winrm-toolkit v2.3'
        $p = Get-MigrationPlan -Source $s ; $p[0].Items | Format-Table Compared, Item, 'What differs'
        (Get-MigrationSummary -Steps $p).Room
'@ }

    [pscustomobject]@{ Title = 'F12. Task Scheduler - a script of the toolkit as a scheduled task'; Source = 'Invoke-TaskDeploy'; Explain = @'
lib\81-Commands-Tasks.ps1 is the "Task Scheduler..." button of the Commands tab
(Show-TaskSchedulerWindow).  A script of the toolkit's tasks\ folder goes to the servers ticked in
that window as a scheduled task that runs as SYSTEM.  No account and no password is involved.
Get-TaskCatalogue lists the tasks, each of a Kind: the two that ship ($TaskCatalogue) and the tasks
made with "Add task..." (Get-CustomTaskEntries):
  Windows events to syslog   tasks\Send-EventsToSyslog.ps1   Syslog: runs all the time - from the
                                                             moment it is deployed, and after every
                                                             start of the server
  Daily check                tasks\Run-DailyCheck.ps1        DailyCheck: once a day
  a task of one's own        tasks\Start-CustomTask.ps1      Custom: runs tasks\custom\<name>.ps1 by
                                                             its schedule
What follows is the task that sends events.  The two kinds that run at a time and end are at the
end of this topic.
ON THE SERVER  (RemoteTaskDeployScript)
  <staging>\tasks\<task>\    the script, config.json, deployed.txt (what was put there, by whom,
                             under which change, the SHA256 of each part), and the script's own
                             state.json and sender.log.  The staging folder lets in SYSTEM and
                             administrators only (RemoteStagingScript)
  \WinRMToolkitTasks\<task>  the task.  A folder of its own: a running task under \WinRMToolkit\
                             is an install or a software run to the status check
  <task>-<n>                 both, for a further destination (Get-TaskInstanceId): n is the Id the
                             destination has in settings\tasks.json.  Destination 1 has the bare
                             name, so a task deployed by version 2.5 is that of destination 1
  The task starts powershell.exe with
     -Command "& ([scriptblock]::Create([System.IO.File]::ReadAllText('<script>'))) -ConfigPath '<config>'"
  - the TEXT of the file, as the install tasks do, so an execution policy that refuses unsigned
  script files does not stand in its way.  Two triggers: at start-up, and again every five minutes
  (MultipleInstances IgnoreNew: a second copy is never started), so a script that has ended is
  started again.  The files are written, read back and their SHA256 held against what was sent;
  then the task is started and the block waits for the script's first state.json -
  "deployed and running; sending by tcp".
THE FOUR BLOCKS THAT RUN ON A SERVER
  RemoteTaskCheckScript    read-only: the task, the SHA256 of the script, of config.json and of
                           what the task starts, deployed.txt, state.json, the last warnings of
                           sender.log.  Lines, not objects (collector 'Tasks').  One call for
                           every task of a server: it also tells of a task <task>-<n> it was not
                           asked about, where the task or its files are there
  RemoteTaskDeployScript   a change (collector 'TaskChange')
  RemoteTaskControlScript  a change: start, stop (stopped AND disabled - left enabled, the
                           five-minute trigger would start it again), remove
  RemoteTaskProbeScript    read-only: the script itself, from its text, in a mode that writes
                           nothing - Estimate or TestConnection (collectors 'TaskEstimate' and
                           'TaskTest')
  The last three are called once for each destination, and a further destination keeps its answers
  under a collector name of its own (Get-TaskSuffix): 'TaskChange-2', 'TaskEstimate-2', 'TaskTest-2'.
WHO SENDS WHERE  Get-TaskRouting reads the destinations once for many servers; Get-TaskPlan says
  where one server sends to.  The most specific decides: the destinations that name the server;
  else those ticked for a group file that lists it; else those for every other server.  Wanted is
  the first $TaskDestinationsPerServer of them in the order of the list, Over the others.
  Get-TaskBatches turns servers into one batch for each destination - a call to the servers is
  made for each batch.
WHERE A SERVER STANDS  Get-TaskServerVerdict, from the answer to the check, for ONE task.  The
  first of these that is true decides: no answer; not read (the answer came without the full
  rights of an administrator); not deployed; changed on the server (a SHA256 is not what deployed.txt
  records, or the task no longer runs as SYSTEM); stopped; not running; not sending (state.json
  older than three minutes); not connected; UDP fallback; outdated (the script is not this
  toolkit's); settings differ (config.json is not what Get-TaskConfigJson makes of the settings
  now - the same settings always make the same text, so its SHA256 is the comparison); a log not
  read; in place.
  Get-TaskStanding is the server over all its destinations, and what the window, the report and
  the pages show.  With one destination and no other task on the server it is that task's verdict.
  Else: Not assigned (no destination is for the server); a failing task decides; Settings differ
  where a task is missing for a destination, or one is left from a destination that is not the
  server's any more; In place only when every task is.  Its Parts name each task with its
  destination, and the detail of a row names each destination.
BEFORE A DEPLOYMENT  Invoke-TaskDeploy (below), in this order:
  1  a destination is for the servers, and each such destination names a syslog server and has a
     category ticked; a server that no destination is for is left out
  2  Get-TaskScript: the script is there, is valid PowerShell, and Find-TaskRestartCommands finds
     nothing - a command named Restart-Computer, Stop-Computer, shutdown ..., the same word
     anywhere in the code outside a comment, a call of Windows that restarts (Win32Shutdown,
     ExitWindowsEx, .Reboot, the Reboot method by its name), a switch that asks for a restart
     (-Restart, -AutoReboot, /forcerestart), or wusa, msiexec or dism installing without
     /norestart in the same command; and its signature is not HashMismatch.  It is parsed,
     never run
  3  Get-ServerStatus: a server that does not answer is left out
  4  Trellix Solidcore enforcing, or not read (Get-SolidcoreInfo): those servers are named and
     need their own Yes.  The toolkit never changes the Solidcore mode
  5  Invoke-TaskProbe -Mode TestConnection for each destination (not for udp): the servers it
     fails on are named, with the destination, and need their own Yes
  6  Request-ChangeRecord (action "Scheduled task"), the Yes/No naming the servers, and the
     pre-action confirmations when CommandAskSafety is on
  Then Invoke-TaskChange -Steps: a step for each destination, and one that removes a task found
  for a destination that is not the server's any more (such a server is asked again before the
  question).  That step is the last and has AfterGood: it goes only to the servers the steps
  before it went well on, so a server whose new task did not get there keeps the one it has.
  Each step is one Invoke-Collector -NoStop (only the time limit ends it; a server it ended on
  reads "the change MAY HAVE BEEN MADE"); a server gets ONE change-log row with the outcome of
  each of its tasks, and on the server Application event 950 and change-log.txt.
  Invoke-TaskCheck follows by itself.  Invoke-TaskControl goes the same way: Stop and Remove to
  every task of this kind a server has, Start to those of its destinations
  (Get-TaskActionInstances).
THE WINDOW  New-TaskSchedulerForm: the tasks, the group files with how many of their servers stand
  where (Get-TaskGroupRows), and the servers of the group file that is selected
  (Update-TaskSchedulerServers), each with a tick box and with where the task stands on it - 3
  servers or 300, never a list of them all.  The buttons act on the servers ticked in the window:
  the ticks of the Commands tab do not count, and Set-TaskSchedulerGroup clears them when another
  group file is selected, so what is ticked is always in view.  The upper bar is in the order of
  the work - Settings..., what asks, Deploy and start, Start, Stop, Remove - and
  Update-TaskSchedulerButtons lets a button wait until a press makes sense: the connection test
  and the deployment need a syslog server, and Start, Stop and Remove a ticked server they apply
  to by its last check (Get-TaskActionServers).  A waiting button is pale (Set-ButtonFace
  -PaleWhenOff).  Invoke-TaskSchedulerAction sends Start, Stop and Remove only to the servers they
  apply to and says how many were passed over.  A double-click on a server opens its page
  (Get-TaskServerPageHtml); the report names every server (Export-TaskReport); a server's page on
  the Health tab has the same sections (Get-TaskDetailSections).  The three give a server the same
  state: each holds its answer against Get-TaskDeployShas, the script and the settings of now.
THE SETTINGS  settings\tasks.json through Read-TeamFile and Save-TeamFile (topic N4): the
  destinations of a task, in the order of the list.  Each has an Id that is never used again
  (NextId), a Name, who sends to it (Groups, Servers, Every = every other server) and its own
  settings: where to send, the format of a message, its limits, the ticked categories.
  Get-TaskDestinations reads them (ConvertTo-TaskDestinationList: a file of version 2.5, which
  holds one set of settings, is ONE destination with the Id 1 for every other server);
  Get-TaskSettings is one of them laid over $TaskSettingsDefaults.  Settings... opens the list
  (New-TaskDestinationsForm: the destinations, and the group files with where their servers send
  to - never a list of servers); its buttons act at once (Invoke-TaskDestinationsAction).
  Add destination... is two windows and one save: Request-TaskDestination hands back what the
  window of the new one held and saves nothing, and the Assign window that follows saves it with
  who sends to it (Save-TaskAssignForm) - Cancel in either leaves the list and NextId as they
  were.  The first destination of a list has no Assign window: Save-TaskDestination saves it for
  every server.  Every destination needs a syslog server: OK without one keeps its window open
  and says so (Get-TaskSettingsProblem).
  New-TaskAssignForm is who sends to one: the group files with a tick each, and the servers of
  the group file that is selected with a tick each and where each would send to
  (Update-TaskAssignSends).  OK is refused while any server would send to more than
  $TaskDestinationsPerServer (Get-TaskAssignProblem).  config.json on a server is the settings of
  one destination and no more (Get-TaskConfigJson): another name or other servers for it do not
  make a server's settings "differ".  New-TaskSettingsForm is the window of one destination, with
  a frame for each part - SYSLOG SERVER, MESSAGE
  FORMAT, LIMITS, EVENTS TO SEND - and two pages of its own (Show-TaskGuide): Format guide
  (Get-TaskFormatGuideHtml: the headers, the five forms, which form which SIEM product reads, and
  one event in each form - Get-TaskFormatExamples holds those lines as the script writes them) and
  Category guide (Get-TaskCategoryGuideHtml: where the categories come from, what ASD defaults
  ticks, the controls of the ASD ISM that name such events, every category).
WHAT IS SENT  data\syslog-events.psd1: categories of event queries (Log, Select, Suppress), 28 of
  them the queries of the Windows Event Forwarding subscriptions ASD publishes with its guidance
  "Windows event logging and forwarding" - a publication of its own, not the ISM.  The same file
  holds where ASD publishes the two (Guidance, Repository) and Controls: the controls of the ASD
  ISM whose text names a kind of event a category selects.  Get-SyslogReferences reads them and
  takes each control's text from the catalogue of the Security console (Get-IsmCatalogue).
  Get-SyslogLogEntries joins the ticked ones into ONE query list per event log
  (ConvertTo-SyslogQueryList: each query its own <Query>, so its Suppress leaves out events of its
  own Select only).  The Event Log service works the query out: the script never reads an event
  that no category selects.
THE SCRIPT  tasks\Send-EventsToSyslog.ps1 - Windows PowerShell 5.1 and the .NET Framework only.
  Start-SenderRun       one copy only (a mutex), then a pass over the logs every five seconds
  Invoke-SenderPass     per log: the records after the last one dealt with (state.json).  The
                        Windows log is the buffer: while no connection can be made, nothing moves
                        on.  Records gone before they were read are a gap, counted; events older
                        than 24 hours are counted and not sent.  A log never read gets its place
                        before the first connection is tried (Set-SenderFirstPlace).  After a
                        write that failed the place stands before the last write that went
                        through: those lines go again with the rest
  Format-SenderLines    the syslog header (RFC 5424 or RFC 3164) and the event in the form the
                        settings name (Body): json, keyvalue (name=value), snare (the line of a
                        Snare agent: MSWinEventLog and fourteen values, a tab before each), xml (the
                        event's XML, for Splunk's Windows add-on) or cef (for Cortex XSIAM and other
                        readers of CEF).  A line over the limit (8,000 bytes; by UDP UdpMaxBytes,
                        4,000 unless the settings say otherwise) loses its description, then its
                        longest values (Get-SenderShortLine, Get-SenderShortXml)
  Get-SenderAccountName the account of a Snare line: the name Windows gives for the SID of the
                        event, asked once for each SID and kept for an hour; a slow answer stops
                        the asking for a minute
  Open-SenderLink       tcp, tls (TLS 1.2; the certificate valid for the name, or the one whose
                        SHA256 is pinned) or udp; with UdpFallback three failed connections switch
                        to UDP until a later try gets through
  Send-SenderHeartbeat  a line of its own every ten minutes, with its counts
  The modes Estimate and TestConnection write nothing: they are what the two read-only buttons run.
SEC-LOG-01 (Security console) takes the task as evidence (Get-TaskForwardingEvidence): in place,
  connected by tcp or tls and reading the Security log = pass; sent by UDP = amber.  Every task
  of a server is looked at, and one that is connected is enough.
TASKS THAT RUN AT A TIME  lib\82-Commands-TimedTasks.ps1 - one scheduled task on a server, under
  the name of the task, with no destinations.  Get-TaskSchedule makes the schedule a server is
  given ('daily 06:00 30 90', 'every 120 10', 'start 0'); RemoteTaskDeployScript makes the trigger
  of it, and Windows ends a run at its limit.  Get-TimedTaskDeploy is what a deployment puts on a
  server now.  Complete-TimedTaskVerdict says where the task stands by its last check: Failing,
  Not running (a run that was due did not come), Outdated, Checks failed, Not run yet, In place.
  THE DAILY CHECK  Get-DailyCheckCollectors: the checks of a self-check (Get-SelfCheckSteps), each
    as its console sends it over WinRM - the script block and its arguments.  They go to the
    server as text in config.json (Get-DailyCheckConfigJson), so no copy of the toolkit is put
    there.  tasks\Run-DailyCheck.ps1 runs each as a job of its own and writes results.xml -
    again after every check, so a run that is ended from outside leaves the answers it had.
    RemoteDailyFetchScript reads that file and changes nothing.  Import-DailyCheckResults lays it
    over the table every console paints from: the newer result of each check wins
    (Merge-StateDocument), each with the moment the server ran it, reckoned from the server's own
    clock.  A reading of the network is added to what the server was seen with before
    (Merge-NetworkSeen).  The fetch follows every Check (Invoke-TaskCheck,
    Receive-DailyCheckResults) and, a moment after the window is up, runs by itself for the
    servers that have the task (Start-DailyCheckAutoFetch).
  A TASK OF ONE'S OWN  New-CustomTaskForm: a name, a schedule and a script.  Save-CustomTask keeps
    the script as tasks\custom\<name>.ps1 and the rest in settings\tasks.json.
    Get-CustomScriptProblem refuses a script that is not valid PowerShell or that restarts or
    shuts down a server (Find-TaskRestartCommands) - at the save, and again before a deployment.
    On a server tasks\Start-CustomTask.ps1 starts the script in a PowerShell of its own, only
    while its SHA256 is the one in config.json, keeps what it wrote (last-run.txt) and ends a run
    at its limit.
Try it (it only reads):
        Get-TaskCatalogue | Format-Table Id, Kind, Name, Script
        Get-DailyCheckCollectors | Format-Table Name, Only, TimeoutSec
        Get-TaskScript -Task (Get-TaskCatalogue)[0] | Format-List Version, Signature, Problems
        Get-TaskConfigJson -Settings (Get-TaskSettings)
        Get-TaskDestinationRows -Routing (Get-TaskRouting) | Format-Table -AutoSize
'@ }
)

function ConvertTo-TourValue {
    # A config value on one line (hashtables and arrays would otherwise print as their type name).
    param($Value)
    if ($Value -is [System.Collections.IDictionary]) { return (($Value.GetEnumerator() | ForEach-Object { '{0}={1}' -f $_.Key, $_.Value }) -join '; ') }
    # the confirmation steps (SafetyChecks): their names, on or off
    if ($Value -is [array]) { return ((@($Value) | ForEach-Object { if ($_ -is [System.Management.Automation.PSCustomObject] -and $_.PSObject.Properties['Name']) { '{0} ({1})' -f $_.Name, $(if ($_.Enabled) { 'on' } else { 'off' }) } else { [string]$_ } }) -join ', ') }
    return [string]$Value
}

function Get-CheckCatalogueText {
    # The checks of one console as a readable catalogue (rendered from $script:Checks).
    param([string]$Console)
    $sb = New-Object System.Text.StringBuilder
    $checks = @(Get-Checks -Console $Console)
    [void]$sb.AppendLine(('{0} checks for the {1} console' -f $checks.Count, $Console))
    foreach ($grp in ($checks | Group-Object Group)) {
        [void]$sb.AppendLine()
        [void]$sb.AppendLine(('== {0} ({1}) ==' -f $grp.Name.ToUpper(), $grp.Count))
        foreach ($chk in $grp.Group) {
            $ml = ''; if ($chk.ML -gt 0) { $ml = "ML$($chk.ML)" }
            [void]$sb.AppendLine(('{0,-11} {1}' -f $chk.Id, $chk.Title))
            [void]$sb.AppendLine(('            ISM: {0,-28} {1,-4} severity {2,-7} needs: {3}   applies: {4}' -f (($chk.Ism -join ' ') + ' '), $ml, $chk.Severity, (($chk.Needs -join ', ') + ' '), $chk.Applies))
            if ($chk.Why) { [void]$sb.AppendLine('            why: ' + $chk.Why) }
            if ($chk.Fix) { [void]$sb.AppendLine('            fix: ' + $chk.Fix) }
        }
    }
    return $sb.ToString()
}

function Get-SettingsKeyText {
    # Every key the Settings collector produces, read from the collector's own source.
    $src = ''
    $v = Get-Variable -Name 'RemoteSettingsScript' -Scope Script -ErrorAction SilentlyContinue
    if (-not $v) { $v = Get-Variable -Name 'RemoteSettingsScript' -ErrorAction SilentlyContinue }
    if (-not $v) { return '(RemoteSettingsScript is not loaded)' }
    $src = $v.Value.ToString()
    $fixed = @([regex]::Matches($src, "Add-S\s+'([^']+)'") | ForEach-Object { $_.Groups[1].Value })
    $dynamic = @([regex]::Matches($src, 'Add-S\s+"([^"]+)"') | ForEach-Object { $_.Groups[1].Value })
    $dynamic += @([regex]::Matches($src, "Add-S\s+\(([^)]+)\)") | ForEach-Object { $_.Groups[1].Value })
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine(('{0} fixed keys:' -f $fixed.Count))
    $col = 0
    foreach ($k in $fixed) {
        [void]$sb.Append(('  {0,-38}' -f $k))
        $col++
        if ($col % 3 -eq 0) { [void]$sb.AppendLine() }
    }
    if ($col % 3 -ne 0) { [void]$sb.AppendLine() }
    [void]$sb.AppendLine()
    [void]$sb.AppendLine(('{0} keys built in loops (the pattern, one key per item):' -f $dynamic.Count))
    foreach ($k in $dynamic) { [void]$sb.AppendLine('  ' + $k) }
    [void]$sb.AppendLine()
    [void]$sb.AppendLine('Plus, from the SecurityPolicy collector:  Audit:<subcategory>  Sec:<name>  Right:<privilege>  Reg:<leaf>  LegacyAudit:<category>')
    return $sb.ToString()
}

function Get-DataFileText {
    # The data\ catalogues with their dates, sizes and entry counts.
    $sb = New-Object System.Text.StringBuilder
    $folder = $script:Config.DataFolder
    if (-not (Test-Path -LiteralPath $folder)) { return "(data folder not found: $folder)" }
    foreach ($f in (Get-ChildItem -LiteralPath $folder -Filter '*.psd1' | Sort-Object Name)) {
        $d = Import-ToolData -Name $f.Name
        $asOf = ''; $parts = @()
        if ($d) {
            foreach ($key in ($d.Keys | Sort-Object)) {
                $val = $d[$key]
                if ($key -in 'AsOf', 'Generated') { $asOf = [string]$val; continue }
                if ($val -is [array]) { $parts += ('{0}: {1} entries' -f $key, $val.Count) }
                elseif ($val -is [System.Collections.IDictionary]) { $parts += ('{0}: {1} keys' -f $key, $val.Count) }
                elseif ($key -notin 'Source', 'Count') { $parts += ('{0} = {1}' -f $key, $val) }
            }
        } else { $parts += 'UNREADABLE - see the log' }
        [void]$sb.AppendLine(('{0,-24} {1,6} KB   as of {2,-12} {3}' -f $f.Name, [int]($f.Length / 1KB), $asOf, ($parts -join '; ')))
    }
    return $sb.ToString()
}

# ---------------------------------------------------------------------
#  The Code Tour as HTML: one page per topic (Get-CodeTourHtml) and the whole tour in one file (Export-CodeTourHtml)
# ---------------------------------------------------------------------
$script:CodeTourParts = [ordered]@{ A = 'Start here'; B = 'O/S Patching console'; S = 'Software console and change records'; C = 'The check engine'; D = 'Health console'; E = 'Security console'; N = 'Networks console'; P = 'Shared Links console'; F = 'GUI and fault finding' }

function Get-CodeTourPart {
    # 'B' for 'B12. ...' - the part a topic belongs to.
    param($Entry)
    if ([string]$Entry.Title -match '^([A-Z])\d') { return $Matches[1] }
    return 'A'
}

function ConvertTo-TourInline {
    # One line of prose: escaped, web addresses in code style so they are easy to copy.
    param([string]$Line)
    $safe = [System.Net.WebUtility]::HtmlEncode($Line)
    return ([regex]::Replace($safe, '(https?://[^\s<]+|[a-z0-9.\-]+\.(?:microsoft|gov)\.(?:com|au)[^\s<]*)', '<code>$1</code>'))
}

function ConvertTo-TourProseHtml {
    # A topic's explanation -> HTML.  The text is written for a fixed-width pane, so the rules are conservative:
    #   * a line in CAPITALS (a short heading, maybe with "(...)" or a trailing ":") becomes a heading;
    #     "CAPITALS  more text" becomes a heading with the rest as its subtitle
    #   * "CAPITALS: sentence" keeps its label in bold at the start of the paragraph
    #   * lines that are indented or laid out in columns (3+ spaces between words, tree lines) stay exactly as
    #     written, in a monospaced block - tables and lists keep their alignment
    #   * every other run of lines is one paragraph
    param([string]$Text)
    $html = New-Object System.Text.StringBuilder
    $para = New-Object System.Collections.Generic.List[string]
    $block = New-Object System.Collections.Generic.List[string]
    $st = @{ Para = $para; Block = $block; Html = $html }
    $flush = {
        if ($st.Para.Count -gt 0) {
            $first = $st.Para[0]; $label = ''
            if ($first -cmatch '^([A-Z][A-Z0-9 /\-]{3,}):\s+(.*)$') { $label = $Matches[1]; $st.Para[0] = $Matches[2] }
            $body = (@($st.Para) | ForEach-Object { ConvertTo-TourInline $_ }) -join ' '
            if ($label) { $body = '<b>' + [System.Net.WebUtility]::HtmlEncode($label) + ':</b> ' + $body }
            [void]$st.Html.AppendLine('<p>' + $body + '</p>')
            $st.Para.Clear()
        }
        if ($st.Block.Count -gt 0) {
            # drop the common indentation so a table does not start half-way across the page
            $minLead = 99
            foreach ($b in $st.Block) { if ($b.Trim()) { $lead = $b.Length - $b.TrimStart().Length; if ($lead -lt $minLead) { $minLead = $lead } } }
            if ($minLead -eq 99) { $minLead = 0 }
            $out = @($st.Block | ForEach-Object { if ($_.Length -ge $minLead) { [System.Net.WebUtility]::HtmlEncode($_.Substring($minLead)) } else { [System.Net.WebUtility]::HtmlEncode($_.TrimStart()) } })
            [void]$st.Html.AppendLine('<pre class="lay">' + ($out -join "`n") + '</pre>')
            $st.Block.Clear()
        }
    }
    # The tour text indents a section's body under its heading, so "indented" alone does not mean "table": a line is
    # laid out when it sits DEEPER than the first line of its section, is a list item, has a column gap or is a tree.
    $base = -1
    $all = @(($Text -replace "`r", '') -split "`n")
    for ($n = 0; $n -lt $all.Count; $n++) {
        $line = $all[$n].TrimEnd()
        if (-not $line.Trim()) { & $flush; continue }
        $t = $line.Trim()
        $lead = $line.Length - $line.TrimStart().Length
        if ($base -lt 0) { $base = $lead }
        $isList = ($t -match '^(\d+[\.\)]|\*|-)\s')
        $isLayout = ($lead -gt $base) -or $isList -or ($line -match '\S {3,}\S') -or ($t -match '^(\||'')--')
        # the tour's own heading style: a flush-left line, mostly in capitals, with the next line indented under it
        $nextLead = -1
        for ($k = $n + 1; $k -lt $all.Count; $k++) { if ($all[$k].Trim()) { $nextLead = $all[$k].Length - $all[$k].TrimStart().Length; break } }
        $letters = ($t -replace '[^A-Za-z]', '').Length; $capitals = ($t -creplace '[^A-Z]', '').Length
        if ($lead -eq 0 -and $nextLead -gt 0 -and -not $isList -and $t.Length -le 110 -and $letters -ge 4 -and ($capitals / $letters) -ge 0.4) {
            & $flush
            [void]$html.AppendLine('<h3>' + [System.Net.WebUtility]::HtmlEncode($t.TrimEnd(':')) + '</h3>')
            $base = -1
            continue
        }
        if (-not $isLayout -and $t.Length -le 110 -and $t -cmatch '^([A-Z][A-Z0-9 ,/''"\-\.]{4,}?[A-Z0-9"])(\s*\([^)]*\))?\s*[:?]?$') {
            & $flush
            [void]$html.AppendLine('<h3>' + [System.Net.WebUtility]::HtmlEncode($t.TrimEnd(':')) + '</h3>')
            $base = -1
            continue
        }
        if (-not $isLayout -and $t -cmatch '^([A-Z][A-Z0-9 /\-]{3,}?[A-Z0-9])\s{2,}(\S.*)$') {
            & $flush
            [void]$html.AppendLine('<h3>' + [System.Net.WebUtility]::HtmlEncode($Matches[1]) + ' <span class="sub">' + [System.Net.WebUtility]::HtmlEncode($Matches[2]) + '</span></h3>')
            $base = -1
            continue
        }
        if ($isLayout) {
            if ($para.Count -gt 0) { & $flush }
            $block.Add($line)
        } else {
            if ($block.Count -gt 0) { & $flush }
            $para.Add($line.Trim())
        }
    }
    & $flush
    return $html.ToString()
}

function ConvertTo-TourSourceHtml {
    # Source code with its comment lines in green; kept exactly as written.
    param([string]$Source)
    $out = foreach ($line in (($Source -replace "`r", '') -split "`n")) {
        $e = [System.Net.WebUtility]::HtmlEncode($line)
        if ($line -match '^\s*#') { '<span class="cm">' + $e + '</span>' } else { $e }
    }
    return ('<pre class="src">' + ($out -join "`n") + '</pre>')
}

function Get-CodeTourSource {
    # The live source (or the text rendered from the code) a topic shows, and its label; '' when it has none.
    param($Entry)
    $src = ''
    switch -Regex ($Entry.Source) {
        '^$'                 { $src = '' }
        '^Config$'           { $src = ($script:Config.GetEnumerator() | Sort-Object Name | ForEach-Object { '  {0,-32} = {1}' -f $_.Name, (ConvertTo-TourValue $_.Value) }) -join "`n" }
        '^Remote\w+Script$'  {
            $v = Get-Variable -Name $Entry.Source -Scope Script -ErrorAction SilentlyContinue
            if (-not $v) { $v = Get-Variable -Name $Entry.Source -ErrorAction SilentlyContinue }
            if ($v) { $src = '$script:' + $Entry.Source + ' = {' + $v.Value.ToString() + '}' } else { $src = "(variable $($Entry.Source) is not loaded)" }
        }
        '^Checks:(\w+)$'     { $src = Get-CheckCatalogueText -Console $Matches[1] }
        '^SettingsKeys$'     { $src = Get-SettingsKeyText }
        '^DataFiles$'        { $src = Get-DataFileText }
        default {
            $fn = Get-Command -Name $Entry.Source -CommandType Function -ErrorAction SilentlyContinue
            if ($fn) { $src = "function $($Entry.Source) {" + $fn.Definition + '}' } else { $src = "(function $($Entry.Source) is not loaded)" }
        }
    }
    $label = 'Live source'
    if ($Entry.Source -match '^(Checks:|SettingsKeys|DataFiles)') { $label = 'Rendered from the code' }
    return @{ Text = $src; Label = $label }
}

function Get-CodeTourBodyHtml {
    # The body of one topic page: picture (embedded, so the page works offline and saved on its own), the
    # explanation, then the live source.
    param($Entry)
    $sb = New-Object System.Text.StringBuilder
    if ($Entry.Image) {
        $path = Join-Path $script:RootFolder $Entry.Image
        if (Test-Path -LiteralPath $path) {
            $b64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($path))
            [void]$sb.AppendLine('<div class="pic"><img src="data:image/png;base64,' + $b64 + '" alt="' + [System.Net.WebUtility]::HtmlEncode($Entry.Image) + '"><div class="cap">' + [System.Net.WebUtility]::HtmlEncode($Entry.Image) + ' - "Open picture" above shows it full size</div></div>')
        } else {
            [void]$sb.AppendLine('<p class="warn">PICTURE NOT FOUND: ' + [System.Net.WebUtility]::HtmlEncode($path) + ' - copy the images\ folder of the toolkit back.</p>')
        }
    }
    [void]$sb.AppendLine('<div class="tour">' + (ConvertTo-TourProseHtml -Text ([string]$Entry.Explain)) + '</div>')
    $src = Get-CodeTourSource -Entry $Entry
    if ($src.Text) {
        [void]$sb.AppendLine('<h2>' + [System.Net.WebUtility]::HtmlEncode(('{0}: {1}' -f $src.Label, $Entry.Source)) + ' <span class="sub">read from memory when this page was drawn</span></h2>')
        [void]$sb.AppendLine((ConvertTo-TourSourceHtml -Source $src.Text))
    }
    return $sb.ToString()
}

function Get-CodeTourHtml {
    # One topic as a page for the Code Tour tab.
    param($Entry, [int]$Index = 0)
    $part = Get-CodeTourPart -Entry $Entry
    $sub = ('Code Tour - part {0}: {1} - topic {2} of {3}' -f $part, $script:CodeTourParts[$part], ($Index + 1), @($script:CodeTour).Count)
    return (New-DetailsHtml -Title ([string]$Entry.Title) -Subtitle $sub -Console 'Tour' -Sections @(@{ Heading = ''; Html = (Get-CodeTourBodyHtml -Entry $Entry) }))
}

function Export-CodeTourHtml {
    # The whole tour in one page: a contents list by part, then every topic with its picture and source.
    $toc = New-Object System.Text.StringBuilder
    $body = New-Object System.Text.StringBuilder
    $i = 0
    foreach ($key in $script:CodeTourParts.Keys) {
        [void]$toc.AppendLine('<h3>Part ' + $key + ' - ' + [System.Net.WebUtility]::HtmlEncode($script:CodeTourParts[$key]) + '</h3><ul>')
        for ($j = 0; $j -lt @($script:CodeTour).Count; $j++) {
            $e = $script:CodeTour[$j]
            if ((Get-CodeTourPart -Entry $e) -ne $key) { continue }
            [void]$toc.AppendLine('<li><a href="#t' + $j + '">' + [System.Net.WebUtility]::HtmlEncode([string]$e.Title) + '</a></li>')
        }
        [void]$toc.AppendLine('</ul>')
    }
    foreach ($e in $script:CodeTour) {
        [void]$body.AppendLine('<hr><h2 id="t' + $i + '">' + [System.Net.WebUtility]::HtmlEncode([string]$e.Title) + '</h2>')
        [void]$body.AppendLine((Get-CodeTourBodyHtml -Entry $e))
        [void]$body.AppendLine('<p class="top"><a href="#contents">back to the contents</a></p>')
        $i++
    }
    return (New-DetailsHtml -Title 'Code Tour - the whole tour' -Subtitle ('{0} topics in {1} parts; pictures and live source included' -f @($script:CodeTour).Count, $script:CodeTourParts.Count) -Console 'Tour' -Sections @(
        @{ Heading = ''; Html = ('<h2 id="contents">Contents</h2>' + $toc.ToString()) },
        @{ Heading = ''; Html = $body.ToString() }))
}
