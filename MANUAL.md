# Airgap WinRM Toolkit - the manual

The reference: every console, button, check and setting. What the toolkit is, how to install it and how to move to
a new version are in `README.md` - start there.

A readable Windows PowerShell 5.1 tool with a Windows Forms window. Seven consoles (tabs) share one engine:
every action on a server is one WinRM connection to the servers in your group files on **TCP 5985** (or 5986 for
WinRM over HTTPS), nothing is ever downloaded, no agent or service is installed on any server (a software run uses
one-shot scheduled tasks, removed once their result is recorded; a task of Task Scheduler stays where an
administrator deploys it), and credentials are only ever requested in the foreground, in a window of the toolkit,
and kept in memory. Every change to a server asks for a change record first and keeps it with the server.

| Console | What it does | Changes a server? |
|---|---|---|
| **O/S Patching** | Reads the update files in `patches\`, asks every server for its build, hotfixes, update history, pending reboot, free disk, the Trellix Solidcore mode and the Trellix Agent services, shows **Installed / READY / Blocked: why** per server and file, and installs the ticked Windows and .NET updates after the plan, a change record and the pre-action confirmations (VMware snapshot, Trellix Solidcore Update Mode ... - set on the Settings tab). After a failure, **Analyse a failure** reads the server's own logs and says where it broke. Shows roles, software currency (Current / Behind / Stale / Ageing / End of life) and SQL / Exchange patch levels. | Yes: install and reboot |
| **Software** | Deploys and updates third-party software from a catalogue (data\software-packages.psd1, installers in software\), VMware Tools first, with the reboot suppressed so it is taken with the OS patches. Stages installers ahead of the window. Removes old or dormant products, never protected ones or what the server's SOE standard requires. | Yes: install, update, removal |
| **Health** | Automatic services not running, scheduled tasks with a failing last result, failed logons (4625) and account lockouts (4740), local accounts that are locked out or cannot log on any more, dormant software, disk, uptime, event-log errors, time sync, expiring certificates, memory, the agents every server should run. **Group Policy**: which GPOs apply where, failed policy extensions and errors, the last refresh, the trust with the domain. **SOE standards** you compose yourself and compare the fleet against. | No |
| **Security** | An ISM audit: audit policy and local security policy (auditpol, secedit), hardening settings, application control, antivirus and EDR, firewall, LAPS, local administrators, the local users and groups (Guest and the other default accounts, accounts nobody uses, old administrator passwords, who is in the privileged groups), logging, patch timeframes. **ASD Essentials**: the domain each server belongs to, the evidence the audit holds for each action, the audit's own rating of the actions its checks cover, the assessor's ratings and ASD's roll-up - or, switched on the security profile, the Essential Eight view with its maturity target. A **security profile** (classification, framework) plus per-server internet-facing marks on the group-file lines, **tailoring** (recorded risk decisions) and Red / Amber / Green / Grey lights per server and per control. **GPO recommendations**: what Group Policy is missing or sets too weakly, the value today, which GPO to put each setting in, and - checked on each server - whether applying it would break something in use (impact found / check first / no impact found). | No |
| **Networks** | Network, host and application discovery. How the servers hang together: adapters, subnets and routes, what listens on which port and the software behind it, the connections between the servers and to addresses outside the fleet (added up over the checks), what Windows Firewall lets in on each server, for each listening port the verdict and the rules behind it, and the folders each server shares with the path they are reached by. **Applications**: sets of servers you name, and the candidates the readings give for you to confirm, by tier (web, application, database), each with what links it to the servers outside it - a named one that a server in no named application is linked with is marked to review. **Hosts not in a list**: the servers and workstations the directory and the readings know that no group file names, each asked whether it is online and each with a page of what is known of it, to tick and add to a group or to a new one. A **Network map** in a window of its own - everything, a subnet, a server or an application, each leading to the next by a click, with the hosts in no list drawn in their subnets. A **Migration** view with the facts an assessment of a move asks for - not shown until it is switched on in Settings. | No |
| **Shared Links** | The team's links to the web consoles of the environment (hypervisor, hardware, storage, backup, security products, vendor support), each with its support details and its licences: how many, until when, where the key is kept - never a password or a key. **Find portals...** offers the web sites and portals the servers host, and the consoles of the hosts in no server list that the Networks console knows - its window can look for those hosts itself. **Remote Desktop** lists every server and starts a session to the one you click, as the account the toolkit has for it. | No. With the second tick of its window, **Find portals...** asks the hosts in no list for their web page; **Remote Desktop** starts the program of Windows, which logs you on to the server |
| **Commands** | One PowerShell command on the ticked servers, every server's answer underneath - for an investigation, one step at a time. A **cheat sheet** of one-line commands (services, processes, disks, event logs, software, reboots, network, accounts) puts a command in the box with its `<placeholder>` ready to type over. **Task Scheduler...** puts a script of the toolkit on the servers ticked in its own window as a scheduled task: Windows events sent to a syslog server, a daily check of the server by itself whose results the toolkit fetches, or a script of your own at the times you set. | Only a command that may change one, and a scheduled task deployed, started, stopped or removed: change record and confirmation first |

Long button and page names are shortened in this manual: **Report** stands for "Report (HTML + CSV)", **AUDIT** for
"AUDIT (ticked or all)", **Tailoring** for "Tailoring (risk
decisions)", and so on - the window shows the full text.

Every console but Commands has a **Report** button (Commands has **Save output...** instead): an HTML file (summary on top, data below, works offline) and CSV files
(data only). The **Code Tour** tab explains every part as a formatted page - the explanation, its live source code and twelve pictures - with a menu by part, Previous / Next, and "Save whole tour as HTML" for reading or printing outside the tool.
The **Settings** tab sets what the tool asks and records before a change - which products are in use (so which
confirmations pop up), the change management system, what a change record must hold and which actions need one -
plus the running log and the warning thresholds. The **About** tab shows the version, the GitHub link, this copy's
PowerShell set-up and the code signature of every script.

The window title and the O/S Patching banner carry the operator's name (`OperatorName`, default `sys-admin`; on the
Settings tab).

The toolkit itself never goes online. The update files and installers it works with are fetched on the side that has
internet, and `companion\` holds two helpers for that side: the **Airgap Download Toolkit**, which finds, fetches and
verifies them by itself, and the **simple companion**, one page for a browser, for a PC where PowerShell is held in
ConstrainedLanguage mode or scripts are blocked. See *The internet side* below.

## Folder layout

| Path | Purpose |
|---|---|
| `Start-WinRMToolkit.ps1` | The launcher. Sets the root folder, loads `lib\*.ps1` from an explicit list, opens the window. |
| `lib\01-Config.ps1` | The defaults (`$Config`): port, timeouts, thresholds, folders, patch types, console colours, confirmations, change rules. The Settings tab saves its changes over them. |
| `lib\02-Logging.ps1` | `Write-PatchLog`: writes to `logs\`, the console and the window, colour coded, with the operator identity. |
| `lib\03-Groups.ps1` | Parses the group `.txt` files and their `# class:`, `# soe:` and `# winrm:` directives. |
| `lib\04-Patches.ps1` | Scans `patches\<type>\`, reads the target build, signature and hash of every file; reads `patches\update-ratings.json`, what the vendor says of each cumulative update. |
| `lib\05-WinRM.ps1` | `Invoke-Collector` (the fan-out engine), status check, the accounts - each administrator's list, assigned to group files, domains, servers or every other server, the names saved in `settings\accounts\` - with their first logon and the credential prompt, `Test-WSMan`, the slice copy. |
| `lib\06-Install.ps1` | The plan, the pre-action confirmations, file staging, DISM install, progress, reboot. |
| `lib\07-Gui.ps1` | The window shell: coloured tabs, banners, toolbars, grids, tick lists, details window, the Code Tour tab. |
| `lib\08-CodeTour.ps1` | The training text. The check catalogues and the settings keys are rendered from the code. |
| `lib\09-Reports.ps1` | `Export-ConsoleReport`: HTML + CSV for every console. |
| `lib\10-Checks.ps1` | The check model (`New-Check`, `Invoke-Checks`), verdicts, lights, JSON and data-file readers. |
| `lib\11-ChangeLog.ps1` | The change record asked before every change (per the Settings tab), `changes\change-log.csv`, the Change log window. |
| `lib\12-Settings.ps1` | What the Settings tab may change, checked against its type; `settings\settings.json` laid over the defaults at start-up. |
| `lib\13-GroupPolicy.ps1` | The Group Policy collector (Health and Security): GPOs applied or filtered, extension results, errors, last refresh, secure channel, which GPO sets which value (RSoP). |
| `lib\14-State.ps1` | Saved results: every collector's last result per server in `state\servers\`, loaded at the next start; the **Last checked** cell and its age colours; the self-check (`-SelfCheck`) and the spoke (`-Spoke`) for a server the toolkit cannot reach over WinRM; Import results. See Saved results below. |
| `lib\15-Sessions.ps1` | Several windows on one toolkit folder: the list of open windows and their heartbeat (`state\sessions\`), the update lock of a server (`state\locks\`), the mark at the top right of every console and the New window button beside it, the results another window wrote, and the messages between the administrators who have the toolkit open. See Several windows, several administrators below. |
| `lib\20-Console-Patching.ps1` | The O/S Patching tab: grid, inventory, software currency, report, the Accounts window, the window an account is entered in. |
| `lib\21-Patching-Analysis.ps1` | The O/S Patching tab's **Analyse a failure**: the server's logs read after a failed install, weighed into findings and a timeline. |
| `lib\30-Console-Health.ps1` | The Health tab: collectors, twenty checks, the summary under the grid (processor, memory and disk dials, what needs attention), SOE standards, the Group Policy page. |
| `lib\31-Health-Scripts.ps1` | The Health tab's **Scripts and tasks audit (ticked)**: the scheduled tasks and PowerShell scripts of a server, read with a bounded walk and the parser, never run; the Scripts report. |
| `lib\40-Console-Security.ps1` | The Security tab: audit-policy collector, 187 checks (37 of them in `48-Directory.ps1`, 15 in `49-ServerRoles.ps1`), the patch timeframes and the record of the status checks behind them, profile, tailoring, seven views. |
| `lib\44-Security-Essentials.ps1` | The Security tab's ASD Essentials view: where a server belongs, the evidence for each action, the audit's own rating and the assessor's, ASD's roll-up, the assessment report. |
| `lib\45-Security-Gpo.ps1` | The Security tab's GPO recommendations: the impact checks run on the servers, the gap per setting, the GPO plan. |
| `lib\46-Security-Compliance.ps1` | The Security tab's compliance dashboard (the ASD Essentials or Essential Eight chart and the ISM chart, by group) and the executive summary report. |
| `lib\47-Licensing.ps1` | The Licensing collector (hardware, OS edition, Windows and Office activation, KMS hosts, RD Licensing CALs, RD Session Host licensing), the licensing models and totals of the Software report and the Licensing page, and the SEC-LIC checks. |
| `lib\48-Directory.ps1` | Domain controllers and the domain: the Directory collector (ADSI, the registry, WMI and `dcdiag.exe` on the domain controller itself - no PowerShell module), ten Health checks (H-AD) and 37 Security checks (SEC-ADC, SEC-AD), each with its ISM control. |
| `lib\49-ServerRoles.ps1` | SQL Server, Certificate Services and DNS Server: the Roles collector (the registry, the services, folder access lists, the Application log, the DnsServer commands of a DNS server - no connection to a database instance, no name looked up), six Health checks (H-SQL, H-CA) and 15 Security checks (SEC-SQL, SEC-CA, SEC-DNS), each with its ISM control. |
| `lib\50-Console-Software.ps1` | The Software tab: package vetting, verdicts, staging, install / update / removal as tasks on the server, report. |
| `lib\60-Console-Settings.ps1` | The Settings tab: confirmations, change records, the running log, thresholds. |
| `lib\70-Console-About.ps1` | The About tab: version, GitHub link, this copy, the code signature of every script. |
| `lib\71-About-Migration.ps1` | The About tab's **Migrate from a previous version...**: the folder of the version before compared with this one step by step, the ticked items copied, what a copy replaces kept, everything that came read again by this version, and - asked first - the folder of a version before 2.5 given up on the servers. See Migrating from a previous version below. |
| `lib\80-Console-Commands.ps1` | The Commands tab: one command on the ticked servers, the read-only check (`Get-CommandRisk`), the cheat sheet, and the toolkit's own command `Remove-OldToolkitFolder`. |
| `lib\81-Commands-Tasks.ps1` | The Commands tab's **Task Scheduler...**: a script of `tasks\` put on the servers ticked in its window as a scheduled task that runs as SYSTEM, its destinations and their settings (`settings\tasks.json`), who sends to which, where it stands on every server, the volume estimate, the connection test, report. See Task Scheduler below. |
| `lib\82-Commands-TimedTasks.ps1` | Task Scheduler's tasks that run at a time: the **Daily check** - its settings, the checks it is handed, the fetch of its results and how they are taken into the consoles - and the tasks made with **Add task...**: their window, their scripts in `tasks\custom\`, what is refused. See Task Scheduler below. |
| `lib\90-Console-Networks.ps1` | The Networks tab: its views (servers, subnets, listening ports, connections, outside the fleet, firewall, file shares, hosts not in a list, applications, migration), the application windows, the page of a server, report. |
| `lib\91-Networks-Reading.ps1` | The Network collector (adapters, routes, listening ports, the open connections and the program behind each, the addresses HTTP.sys answers, the IIS sites, the file shares, Windows Firewall as it is in force), the connections added up over the checks, the model every view of the Networks tab reads, the firewall verdict of a listening port and of one connection, and a server's firewall in a few rows. |
| `lib\92-Networks-Applications.ps1` | Applications: the sets of servers the administrators named (`settings\applications.json`), the candidates the readings give for confirmation, what links each to the servers outside it and which named ones are to review, tiers, the migration facts and the strategy recorded; the reader and writer of the files the team shares, and of each administrator's list of accounts. |
| `lib\93-Networks-Map.ps1` | The Network map: what a map holds (everything, a subnet, a server, an application), the hosts in no list as it draws them, where each box stands, the picture, and the window that leads from one map to the next. |
| `lib\94-Networks-Hosts.ps1` | Hosts that are in no server list: the computer accounts of the directory, the addresses the readings saw and the names DNS has for them, whether each host is online or a stale record, the page of one host, and how ticked hosts are added to a group file or to a new one. |
| `lib\95-Console-SharedLinks.ps1` | The Shared Links tab: the team's links with their support details and licences (`settings\portals.json`), the table of every link's support details and licences, **Find portals...** (what the servers host, and the consoles of the hosts in no list - with its two ticks, after looking for those hosts, and by the title of the web page each answers with), report. |
| `lib\96-SharedLinks-RemoteDesktop.ps1` | The **Remote Desktop** view of the Shared Links tab: every server of the group files, a click starts the Remote Desktop program of Windows for it as the account the toolkit has for that server; how the logon is handed to Windows for the start and taken back. |
| `settings\settings.json` | What the Settings tab saved (only what differs from the defaults); `software-shown.json` beside it, the packages the Software console shows; `applications.json` and `portals.json` beside it, what the team keeps on the Networks and Shared Links tabs; `tasks.json` beside it, the settings of the tasks of Task Scheduler and the tasks made with **Add task...**; `accounts\` beside it, each administrator's list of accounts - names only, never a password. Git-ignored. See `settings\README.txt`. |
| `data\*.psd1` | The catalogues that replace the internet: known apps, product patches, benign services, agents, SOE configuration points, expected security settings, the ISM catalogue, ASD Essentials and the checks that count for its actions, the Essential Eight maturity levels, the software packages, the Commands cheat sheet, the GPO guidance, the names and roles of ports and programs, the portals known by their program or service, the categories of Windows events the syslog task sends. See `data\README.txt`. |
| `tasks\*.ps1` | The scripts Task Scheduler puts on servers as scheduled tasks. Three ship: `Send-EventsToSyslog.ps1`, Windows events to a syslog server; `Run-DailyCheck.ps1`, the daily check; `Start-CustomTask.ps1`, which runs a task of your own. `tasks\custom\` holds the scripts of the tasks made with **Add task...** (git-ignored). They run on the servers they are deployed to; the toolkit never runs one itself. See `tasks\README.txt`. |
| `patches\Windows\`, `patches\DotNet\` | Updates the tool installs (cumulative updates, .NET). See `patches\README.txt`. |
| `patches\SQL\`, `patches\Exchange\`, `patches\Other\` | Updates the tool detects and reports only ("By hand"). |
| `patches\update-ratings.json` | What Microsoft says of each Windows cumulative update - the day it was released, how many of the vulnerabilities it fixes are rated critical or reported as exploited - written by the Download Toolkit on the internet side and carried across with the update files. The patch checks of the Security console read it. |
| `software\<package>\` | Installers for the Software tab, one folder per package. The installers are git-ignored, and so is `software\_info\` (the vetting cache). See `software\README.txt`. |
| `changes\change-log.csv` | Every install, removal, reboot, command that may change a server and change to a scheduled task, with its change reference. Git-ignored. |
| `soe\*.json` | Your SOE standards (composed in the Health tab, editable in Notepad). Git-ignored. |
| `security\profile.json`, `security\tailoring.json` | The security profile and the tailoring rules; `essentials-ratings.json` beside them, the assessor's ratings of the ASD Essentials actions, and `asset-discovery.json`, what the last Find hosts came to. Git-ignored. |
| `reports\` | One HTML and one or more CSV files per Report button press. Git-ignored. |
| `state\servers\` | One `<server>.xml` per server: the last result of every collector, written after each check and shown again at the next start. `state\server-copies\<server>-local-winrm\` are the ready-to-carry copies of the toolkit written for servers marked `winrm: no`. Git-ignored (host names, accounts, findings). |
| `state\migration\<time>\replaced\` | What a migration from a previous version replaced in this folder, each file as it was and under its own path. Git-ignored. |
| `logs\` | `Patcher-YYYYMMDD.log`, one file per day. Git-ignored. |
| `signing\` | Code-signing requests made on the About tab (`.req` for your certificate authority, `.txt` saying what to ask for). Git-ignored. |
| `images\*.png` | The twelve Code Tour pictures, and the screenshots of the consoles shown in this manual (`screen-*.png`). |
| `companion\` | The Airgap Download Toolkit, for the side that has internet: it fetches and verifies the update files and installers this toolkit installs. A tool of its own (`Start-DownloadToolkit.ps1`, version 1.2) with its own manual, `companion\README.md`. See The internet side. |
| `companion\simple\` | The simple companion: `Simple-Companion.html`, one page for a browser, for an internet-side PC where PowerShell is held in ConstrainedLanguage mode or scripts are blocked. |
| `Sign-Toolkit.ps1` | Signs the launcher, `lib\`, `tasks\` and itself with your code-signing certificate, or reports their signatures (`-Check`). See Code signing. |
| `README.md` | The front page: what the toolkit is, how to install it, how to move to a new version, the internet side. |
| `MANUAL.md` | This manual. |
| `README.txt` | Plain text, for when the tool will not start: how to launch it, unblock it and sign it with commands typed at the PowerShell prompt. |
| `PatchGroup-A/B/C.txt` | Sample server lists. One name per line, `#` for comments. |

## Running it

The tool runs from its files, so `.ps1` execution must be allowed on the machine that runs it:

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Start-WinRMToolkit.ps1
```

or right-click `Start-WinRMToolkit.ps1` and choose *Run with PowerShell*. Where the execution policy is AllSigned, or
application control trusts only signed scripts, sign the scripts first (see Code signing below). If application
control puts PowerShell into ConstrainedLanguage mode, the tool stops with a clear message, because WinForms cannot
run in that mode at all.

**Trust boundary.** Everything in this folder runs as you on every server. Keep the folder writable only by the
operators, never on an open share. The launcher loads an explicit list of `lib\` files and reports any extra `.ps1`
it finds there instead of running it. Reports, logs, SOE standards and the security files contain host names,
account names and findings; they are git-ignored on purpose.

**Functions only, no window** (fault finding, or to run one step by hand):

```powershell
$NoGui = $true
. .\Start-WinRMToolkit.ps1
Get-PatchGroups; Get-PatchFiles
Get-ServerStatus -ComputerName SRV-APP01
$Results['Status']['SRV-APP01'] | Format-List
Get-ServerHealth -ComputerName SRV-APP01
Invoke-Checks -Console Health -Server SRV-APP01 | Format-Table Id, Light, Evidence -Wrap
Show-ToolkitGui                         # open the window whenever you like
```

Run the tool as the account that is a local administrator on the target servers. It never elevates itself. The
Security console's `auditpol` and `secedit` collectors need that administrator right; without it their rows say so.
When the PC the tool runs on is itself in a group file, start PowerShell with *Run as administrator* first: that PC
is read by the window itself, and without it Windows refuses part of what the checks read there (see *Health*).
A window without those rights says so: **NOT ELEVATED** stands in the top right corner of every console. Click it
for the page of what is not read and not done on this PC, whether that concerns it today (it does only when the PC
is in a group file, or the window is the copy on a server), and how to start with the rights. Every other server is
read and worked on in full either way.
The PowerShell console stays open behind the window and shows the same log in colour.

## Code signing

Where PowerShell's execution policy is **AllSigned**, or application control (AppLocker or WDAC script rules, and
similar products) trusts only signed scripts, sign the toolkit with your organisation's code-signing certificate:

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Sign-Toolkit.ps1                          # lists your code-signing certificates
powershell.exe -ExecutionPolicy Bypass -File .\Sign-Toolkit.ps1 -Thumbprint <thumbprint>  # signs the tool's scripts
powershell.exe -ExecutionPolicy Bypass -File .\Sign-Toolkit.ps1 -Check                    # reports each signature, signs nothing
```

What was tested (2026-10-21, Windows PowerShell 5.1, execution policy AllSigned):

* **Only the `.ps1` files need a signature**: the launcher, `lib\` and `Sign-Toolkit.ps1` itself. The data files
  (`data\*.psd1`, read with `Import-PowerShellDataFile` or the parser), the JSON files the tool writes and the script
  blocks it sends to the servers are not checked by the execution policy. The Software tab can therefore still register
  packages in `data\software-packages.psd1` after signing, and nothing has to be signed on the servers.
* A signed copy runs exactly as before. Signing keeps every file ASCII.
* **Sign last.** Editing a signed file shows as `HashMismatch`; text added after the signature block shows as
  `NotSigned`. Either way an AllSigned policy refuses that file. Sign again after every update.
* **Trust** comes from the PCs that run the tool, usually by Group Policy: the issuing CA in Trusted Root Certification
  Authorities, and for AllSigned without a prompt the signing certificate in Trusted Publishers; for application
  control, a publisher rule for the certificate. A PC that does not trust the chain refuses the files with the
  misleading message "is not digitally signed" - `Sign-Toolkit.ps1 -Check`, or the About tab, shows the real status.
* **Timestamp.** Without one, the signatures stop being valid when the certificate expires. `-TimestampServer <url>`
  adds an RFC 3161 timestamp; that is the only network call the script can make, and only when you give it (an internal
  timestamp authority works). The toolkit itself never goes online.
* **On the servers.** Signing changes nothing there: the tool sends script blocks over WinRM, which the execution
  policy does not check. Not tested: a server whose application control runs remote sessions in ConstrainedLanguage.
  The remote scripts use .NET and COM calls that ConstrainedLanguage blocks, and signing the files on the operator PC
  does not change a server's language mode.
* **The scripts of `tasks\`**, those of `tasks\custom\` among them, are signed with the rest and listed on the About
  tab as loaded *on the servers*: this PC never runs them. A server's task starts one from its text, so the execution policy there does not ask for a
  signature. What the signature adds: **Deploy and start** refuses a script that was changed after it was signed.

The About tab lists the signature of every script: who signed it, until when, whether it carries a timestamp, and
whether this PC trusts it.

### From the About tab

If PowerShell asks before every script at the start, the About tab's **Loading the scripts on this PC** says why. It
shows what the next start will meet: the execution policy a Group Policy sets (it overrides the launch command's
`-ExecutionPolicy Bypass`) or an AllSigned set by hand (*Run with PowerShell* keeps that one; the command line does
not), the scripts that carry Windows' "downloaded from the internet" mark (a download, or every
file of a zip extracted from one), a folder on a network path in the Internet zone, and the signatures. The buttons sit
in that section of the page, so they scroll with the status they change. They act on this PC only, each after a Yes:

| Button | What it does |
|---|---|
| **Unblock the scripts** | Removes the "downloaded" mark from the tool's scripts. The files themselves do not change. |
| **Self-sign on this PC...** | Makes a code-signing certificate here (the key size and hash you choose, below; the key cannot be exported; valid 2 years) and puts it in Trusted Root Certification Authorities and Trusted Publishers: for every user of the PC when the tool runs as an administrator, otherwise for you (Windows asks you to confirm the root certificate). Then it signs every script and deletes the certificate's private key, so nothing else can ever be signed with it. Self-sign again after an update; the older toolkit certificates are taken out of the trust. |
| **Create a signing request...** | The managed way. The common name starts as `WinRM Toolkit code signing (<this PC>)`: the key never leaves this PC, so the name says which PC signs (your CA may put a name of its own in its place). A key made on this PC for you (not exportable) and `signing\code-signing-request-<time>.req` for your certificate authority, with a `.txt` saying what to ask for: code signing, the key size, the hash to sign the certificate with, the template if your CA names one, and the ISM controls of your classification with their verdicts. The tool sends nothing: you take the file to the CA. |
| **Install the CA certificate...** | The certificate the CA returned (`.cer`, `.crt`, `.p7b`), joined to the key made with the request, in your Personal store (`certreq -accept`). Where the CA's root is not trusted on this PC yet, it is joined to the request's key directly. A certificate that matches no request made here is refused. |
| **Sign with a certificate...** | Signs every script with a code-signing certificate whose key is on this PC. No timestamp (the tool never goes online): `Sign-Toolkit.ps1 -TimestampServer` takes an internal timestamp authority. |

**Key size and hash, against the ISM.** Self-sign, Create a signing request and Sign with a certificate show the
classification of the network (it starts at the Security profile's, and can be changed for this choice), the key size
and the certificate's hash, and the ISM controls that apply at that classification with a verdict each: green meets
the ISM's preference, amber the minimum only, red not met, grey not possible yet. The controls' own words, from
`data\ism-catalogue.psd1`, are shown in full underneath. Only the key sizes and hashes that meet the classification's
minimum are offered; the defaults are the ISM's preferences, RSA 3072 and SHA-384.

| Classification | Key (RSA) | Certificate hash | Controls |
|---|---|---|---|
| Non-classified, OFFICIAL, OFFICIAL: Sensitive, PROTECTED | 3072 (preferred), 4096, 2048 (minimum) | SHA-384 (preferred), SHA-512, SHA-256 (minimum) | ISM-0476, ISM-1766 |
| SECRET | 3072, 4096 | SHA-384, SHA-512, SHA-256 (minimum) | ISM-1765, ISM-1767 |
| TOP SECRET | 3072, 4096 | SHA-384, SHA-512 | ISM-1765, ISM-1768 |

At every level ISM-0477 (a separate key pair for signing) is met, because this key only signs. ISM-1917 (ML-DSA and
the other post-quantum algorithms by 2030) is not possible yet: Windows code signing has no post-quantum algorithm.

**Script signatures are always SHA-256.** Windows PowerShell 5.1 signs a `.ps1` with SHA-256 whatever hash it is asked
for (tested on Server 2019: a SHA-384 or SHA-512 request still writes SHA-256 into the signature). The dialogs show this
as fixed and judge it: it meets the minimum up to SECRET, and at TOP SECRET it does not meet ISM-1768. A choice with a
control not met asks a second time, No by default, and names a recorded risk decision.

A self-signed certificate is trusted on its own PC only: on another PC, self-sign there. Where a Group Policy sets
AllSigned, the unsigned tool cannot start to reach these buttons: sign it on a PC where it runs, with a certificate
from your CA that the target PC trusts, and copy the signed folder across.

## Group files

Any `*.txt` in the root folder whose lines are host names (letters, digits, dots, dashes) or `#` comments is a
group; the file name is the group name. Use FQDNs. A server line can carry its own settings after the name,
separated by semicolons, and comment lines of the same form set them for the whole group:

```
srv-web01.corp.local; soe: Web tier                      this server is compared with the "Web tier" SOE standard
srv-dmz01.corp.local; soe: DMZ; class: internet-facing   settings combine; a # comment may follow
srv-dc01.corp.local; winrm: no                           never called over WinRM: its results come from its own self-check (see Saved results)
srv-dc02.corp.local; essentials: identity, privileged    its ASD Essentials domains, in place of where the audit puts it (Security profile page)
# class: internet-facing      fallback for lines without their own class: the Security console applies the internet-facing rules
# soe: Web servers            fallback for lines without their own soe: the Health console compares them with that SOE standard
# winrm: no                   fallback for lines without their own winrm: no server of this file is called over WinRM
# essentials: critical        ASD Essentials domains of every server of this file, added to where the audit puts each
```

## Accounts

Every server is asked with your own Windows login unless an account of your list is for it. **Accounts...** on the
O/S Patching toolbar opens the list: it is yours alone - each administrator who shares the toolkit folder keeps their
own - and the names and what each account is for are saved in `settings\accounts\<domain>-<user>.json`, never a
password. A password is entered in the toolkit's own window **Account and password** - it opens in front of the
window that asked, which waits for it - and goes from its box straight into protected memory; it is kept in this
window's memory only: closing the toolkit forgets it, and the first check that needs it in a new window asks for it
once. It leaves that memory in one case
only: a Remote Desktop session started from the Shared Links tab hands the logon of that one server to Windows for
the start, and takes it back (Shared Links console, Remote Desktop).

An account is for group files, domains, servers by name, or every other server. Each of these belongs to one account
at most: given to another account, it leaves the one that had it. A server is asked with the most particular account
there is for it:

| Order | The account assigned to | Given by |
|---|---|---|
| 1 | the server, by name | **Assign...** (a server typed into its **Server** box, or the servers ticked on the O/S Patching tab), or the prompt that follows when the server refuses your login |
| 2 | the server's domain | **Assign...**, or the prompt that follows when Kerberos has no ticket for a server of another forest (Fault finding in one minute) |
| 3 | the server's group file - the first of its group files that has one | **Assign...** |
| 4 | every other server | **Assign...** |
| 5 | none: your Windows login | - |

The window lists the accounts - what each is for, how many servers of the group files it asks, whether its password
has been entered and how its first logon went - and, under them, the group files: how many servers each lists, the
accounts they are asked with, and the servers that wait (their account refused, or its password not entered), by how
many and the first few names. No server is listed otherwise, however many there are. **Add account...** asks for the account and its
password in the **Account and password** window and opens **Assign...** for it. In **Assign...** a server is given
to the account by name: type it into the **Server** box - a part of the name is enough while one server of the group
files has it - and press **Add server** (or Enter), or tick servers on the O/S Patching tab first and press
**Add servers (ticked)**. A name still in the box when **OK** is pressed is added first. **Enter password...** enters the password of the account selected;
**Remove** takes it out of the list; **Forget passwords** forgets every password this window holds and keeps the names.
**Accounts...** waits while another action runs in the toolkit window.

**The first logon.** An account logs on to one server first - one that answered its last check, where there is one -
with a call that reads only the server's name, before its other servers are asked: at once when its password is
entered or it is given servers in the window, otherwise at the next check. Refused there (a wrong password, or not an
administrator on that server: WinRM's words do not tell the two apart), it is not used again in this window: a
mistyped password costs one failed logon instead of one per server per check, and cannot lock the account out. Each
server it is for says why it was not asked; enter its password again to go on - the first logon then goes to another
of its servers before the one that refused it. A server whose WinRM port takes no connection is sent no logon, and
after a server that gives no answer the next one is tried, one at a time: an account that has not worked anywhere is
never sent to several servers at once. When none of them gives a verdict, none is asked in that check and each says
what it answered. Once an account has worked, a server that refuses it later is one where it is not an administrator.

**Nothing falls back.** A server whose account was refused, or has no password entered in this window, is not asked
with any other account. A check that runs by itself (the one after a reboot) and a check alongside a running install
open no prompt; such servers wait for the next check you start. A server's details page says which account it is
asked with and why (*Connects as*), and the log names the account on every WinRM line that uses one of its own.

## O/S Patching console

![The O/S Patching console](images/screen-os-patching.png)

*The O/S Patching console: one row per server with a column per update file, the software currency grid under it,
the update files and the action buttons on the right, and the running log at the foot of every console.*

### Patch folders

The tool creates five folders under `patches\` and scans them one level deep. Keep the Microsoft Update Catalog
file name; the KB number is read from it.

| Folder | Contents | The tool |
|---|---|---|
| `Windows\` | Cumulative updates, servicing stack updates (`.msu`, `.cab`) | reads the target build from inside the file, installs with DISM |
| `DotNet\` | .NET Framework cumulative updates | installs with DISM |
| `SQL\` | SQL Server CUs and GDRs | checks the signature, shows "By hand"; a server's page lists its SQL Server instances with their patch level |
| `Exchange\` | Exchange SUs and CUs | as above; a server's page shows its Exchange build |
| `Other\` | Anything else you want tracked | checks the signature, shows "By hand" |

### Day-to-day use

1. Edit `PatchGroup-A.txt` (and B, C) with one server per line. Add more `.txt` files for more groups.
2. Copy the month's `.msu` files into `patches\Windows\` (and `patches\DotNet\`).
3. Start the tool. Pick a group in the drop-down, press **Check status (all shown)**. The same press also reads the
   inventory, so it fills the Roles and Software columns and the software grid underneath. **Clear saved data (ticked)**
   forgets everything held on this PC for the ticked servers (every console's results and their `state\servers\` file);
   the servers are not touched and the next check fills the rows again.
4. Read the grid. Pink rows are pending a reboot and will be skipped. Grey rows did not answer (hover for the reason,
   or press **Test WinRM port (ticked)**). The **Help** button at the foot of the right-hand panel opens a page that
   shows an example of every row colour, column, KB cell and button and what to do about each.
5. Tick the servers (or **Tick all**) and tick the file(s) on the right. Optional, before the window: press
   **STAGE ONLY**. The files are copied to `C:\WinRMToolkit` on the ticked servers and verified; nothing is installed,
   the cells say READY (staged), and PATCH IT! later skips the copy - the window holds the install only. A copy goes
   where the install would, and also where only a reboot, servicing or the Solidcore mode blocks the install for now.
6. Press **PATCH IT!** You get: the plan, the change record, the snapshot question, the Solidcore Update Mode question, then a second status check
   (anything that changed while the pop-ups were open is dropped). With **Stop the Trellix Agent services first** ticked
   (it starts unticked) the two agent services are now set to Disabled and stopped on each server; a server where that fails
   is not installed (see The Trellix Agent services below). One update per server per run: the plan
   takes the first ready file and the others wait for the next run. The file is copied to one server at a time, and
   each server's install starts the moment its copy is verified, as a SYSTEM task on the server, so the installs
   overlap and carry on whatever happens to this window. With **Auto-check status** ticked the status bar counts the
   minutes and the servers are asked at the interval in the field (one summary line per check, one line per server
   every 5 minutes); untick it, or press **Let the servers go**, to come back later - the rows say INSTALLING until a
   status check records the results. While a run is watched every read-only button in every console still works;
   patching, reboot, reload and the account buttons stay locked until it finishes.
7. When it finishes, rows that need a reboot turn pink. Press **Reboot (ticked)** when the change window
   allows. It checks status first, leaves alone any server still INSTALLING, offers only the servers that are
   pending a reboot, asks separately about any others, asks again for any server whose Trellix Solidcore is not in
   Update Mode on reboot, asks for the change record, and a server refuses to reboot while DISM, expand.exe or one of
   the toolkit's own tasks is still running. The same reboot finishes any software update
   from the Software tab that returned 3010.
   After the change record the servers about to restart are asked who is logged on (`quser`, read-only). Nobody on
   any of them: the reboot goes ahead. Otherwise a window lists the console and Remote Desktop sessions, with three
   buttons. **Message, reboot in 60 s** sends the message in the box to every session on those servers and starts
   their restart 60 seconds later; a server nobody is on restarts as always. The message is offered ready to send -
   "Change CHG0012345: this server will be rebooted in 60 seconds. Please save your work." - and can be changed.
   **Reboot now** restarts every server as always, without a message. **Abort** sends no reboot, and the change log
   says so. A server that could not be asked counts as one with someone on it. The message appears as a message box
   in each session once the server has taken the restart - a restart Windows refuses is not announced - and the
   restart notice Windows shows carries the same words (`RebootGraceSec` in `lib\01-Config.ps1` sets the 60 seconds).
   Nothing has to be pressed afterwards: the row says **restarting**, the tool looks for WinRM on the server from 20
   seconds after the request, and once the server has been away and answers again it runs the check itself. One line
   in the log says what the restart left: the updates that waited for it installed (or, as an error, not on the server
   any more), a reboot still pending or not. The proof of the restart is the server's own boot time, so an answer
   from a server that has not gone down yet is not taken for it. The looks need no wait: every button stays free, and
   the check starts when no other action is running and no console is loading behind its box. It opens no credential
   prompt: a server that refuses the login is named in the log, and tried again after a pause that doubles each time.
   After 30 minutes without the restart being seen the log says so and the row waits for **Check status**
   (`RebootCheckAfterSec`, `RebootCheckEverySec`, `RebootWatchMin` in `lib\01-Config.ps1`; `RebootWatchMin = 0`
   switches it off).
8. When the servers are back: tick them and press **Start Trellix Agent (ticked)**. The agent services go back to
   Automatic and running, and the orange **Trellix Agent** cells clear at the next status check.
9. If an install failed, or the KB is READY again after the reboot: tick the server and press **Analyse a failure**.
   The page says where it broke (see Analyse a failure below).

A .NET Framework update (`patches\DotNet`, a file name with `-ndp481` or `-ndp48`) names no Windows build in its
outer files, only "Windows 10.0" and the .NET line; the tool reads the build from the `update.mum` inside its cab (the
parent editions, 20348 for Server 2022), so the list shows it as ".NET 4.8  Server 2022" and a server on another build
gets **Blocked: wrong OS** like any cumulative update. A server that runs another .NET line gets **Not applicable**
(the inventory says which line it runs: download the update for that one). On Server 2016 only .NET Framework 4.8
has an update file of its own: the updates for 4.6.2 to 4.7.2 are part of the Windows cumulative update, and the
reason given for such a server says so. DISM does not refuse a .NET rollup for the
wrong build: it installs the wrapper with every part skipped and returns 0, and `Get-HotFix` never lists the KB (seen
in the field, 2026-11). An install that ends with exit 0 and no reboot is therefore checked against `Get-HotFix` and
the servicing store, and reported FAILED with that reason when the KB is not there.

### Finding this month's patch

Do this on a machine that has internet, then copy the file into `patches\Windows\`.

1. **Get the KB number.** Search "Windows Server 2022 update history" or open the history hub at
   <https://support.microsoft.com/help/5005454>. The left-hand list is newest first, for example
   "September 8, 2026 - KB5122882 (OS Build 20348.5622)". The top entry without the word *Preview* is the current
   cumulative update. The OS Build number is what the grid's Build column shows. For numbers only, per Server
   version, use <https://learn.microsoft.com/windows/release-health/windows-server-release-info>.
2. **Download from the Microsoft Update Catalog.** Each history article has a *Microsoft Update Catalog* link under
   *How to get this update*, or open <https://www.catalog.update.microsoft.com> and search for the KB, e.g.
   `KB5122882`. Server 2022 is listed as *Cumulative Update for Microsoft server operating system version 21H2 for
   x64-based Systems*; Server 2025 is *version 24H2*. Click Download, keep the file name.
3. **Sanity checks.** The name starts with `windows10.0-kb` for 2022 (`windows11.0-kb` is 2025). The servicing
   stack update is bundled inside the 2022 cumulative update, so one file is enough. .NET Framework updates are
   separate KBs and go in `DotNet\`. Press **Reload lists + patches** and check the new column appears.
4. **Record it** in `data\product-patches.psd1` (KB, UBR, release date) so the Security console can judge the
   patch timeframe. The same page lists where to find SQL Server and Exchange builds.

The same text is behind the **Where do I get patches?** button and in the Code Tour. There it starts with the
picture of the two sides of the air gap and the two companion tools, which find, fetch and check these files on
the internet-side PC (see *The internet side*); **Open companion folder** on the window's bar opens `companion\`
in Explorer.

### How the install works (and why DISM)

`wusa.exe` refuses to run inside a WinRM session, so the tool does what Microsoft recommends for remote installs:

```
RemoteStagingScript   C:\WinRMToolkit\ must be a real folder owned by admins; ACL locked to SYSTEM + Administrators
Copy-FileToSession    file.msu -> C:\WinRMToolkit\   (224 KB slices with the default MaxEnvelopeSizekb, SHA256 verified)
RemoteInstallLaunchScript  writes install-<stamp>.ps1 (this run's files + the install body) and starts it as a one-shot SYSTEM task
RemoteInstallScript   (the body of that task) guards: nothing else servicing the box (not even another toolkit task; Windows Installer idle), no pending reboot, SHA256 re-checked, Microsoft signature
expand.exe -F:* file.msu C:\WinRMToolkit\extract-KBnnnnnnn-xxxxxx\
dism.exe /Online /Add-Package /PackagePath:<the .cab> /NoRestart /Quiet /LogPath:C:\WinRMToolkit\dism-KBnnnnnnn-xxxxxx.log
result-KBnnnnnnn-xxxxxx.txt, a line in C:\WinRMToolkit\change-log.txt and Application event 900 (source OfflinePatcher), with the change reference
run-<stamp>.txt       Started / Finished lines of the run - the tool reads it, with the result files, to finish its record
```

The copy is done in slices because every WinRM request has to fit inside the server's `MaxEnvelopeSizekb` (500 KB
by default). The tool reads that value on each server and sizes its slices to it (224 KB at the default); a 560 MB
update takes a few minutes on a LAN. `MaxEnvelopeSizekb` limits the size of one WinRM message, not network frames:
TCP still splits every message into normal-sized segments. The tool never changes it or suggests changing it - it is
the server owner's WinRM configuration.

| DISM exit | Meaning | Tool treats as |
|---|---|---|
| 0 | installed | success |
| 3010 | installed, reboot required | success, row goes pink |
| 0, but the KB is not in `Get-HotFix` or the servicing store afterwards | nothing was installed: a cumulative update older than the one the server holds (DISM takes it as nothing to do), or a .NET rollup for another Windows build (DISM installed its wrapper empty) | failure, with both reasons and the server's build |
| 0x800F081E | not applicable: wrong Windows line, missing prerequisite, or a newer update that replaces it is already installed | failure |
| 0x800F0922 | failed (pending reboot, missing SSU, full System Reserved partition) | failure, DISM log lines copied into our log |
| other | see `C:\WinRMToolkit\dism-KB*.log` and `C:\Windows\Logs\CBS\CBS.log` on the server | failure |

While DISM runs, its own log goes quiet for the whole install (10 to 30 minutes). At every check the tool reads
`C:\Windows\Logs\CBS\CBS.log` on each server and logs the CBS percentage and whether `dism.exe` and `TiWorker` are
still busy. After `InstallTimeoutMin` (120) the tool stops watching but nothing stops on the server: the run is a
task there, and the next status check records it. After a success the staged file is deleted; after a failure it is
left in place.

### Runs that outlive the session

The install does not depend on the tool staying open. PATCH IT! copies the file, then hands the install to the server
as a one-shot SYSTEM task (`\WinRMToolkit\OSPatch-<stamp>`) and notes the run in `settings\patch-runs.json`: server,
KBs, who, when, the change record. From that moment the row is cyan and the KB cell says **INSTALLING (n min)**, and
nothing else is installed on that server until the run is recorded. The note survives closing the tool, a lost
session and a PC reboot.

The **Auto-check status every N s** box above PATCH IT! decides what happens next. Ticked (the default,
`AutoCheckInstalls`), the tool asks the installing servers at that interval - the field can be changed while it runs,
its default is `ProgressEverySec` - and records each result as it lands, in the log, the change log and the finish
pop-up. The status bar shows **Let the servers go** to stop watching. Unticked, now or later, the tool comes back
at once; the servers finish on their own and **Check status (ticked)** records the results whenever you press it - in an
hour, tomorrow, from a fresh start of the tool. Ticking the box again watches the servers still INSTALLING again (once
the action running then has finished, if one is). With several windows open on the folder, a run is recorded once, by the
first window whose check finds it ended; the window that launched it counts that result in its own finish pop-up, and a
check that began before the run was noted leaves it for the next check. A result that failed, or a run that ended without one (the task is gone,
the server rebooted mid-way, the launch lost its answer), turns the row purple with **RUN UNKNOWN** and the finish
pop-up offers **Analyse a failure** at once; the analysis clears the purple note, and a later status check that finds
the run still going turns the row back to INSTALLING. **Reboot (ticked)** never reboots a server whose row says
INSTALLING, and on a long run each server reached more than five minutes after the last status check is checked once
more (Solidcore mode, pending reboot, disk) before its install starts. The task runs the script text through `powershell -Command`,
so a GPO execution policy does not stop it; the text sits in the admin-only staging folder.

### Trellix Solidcore, and one update per run

Trellix Solidcore (Application Control) enforces a whitelist. An update is applied in two halves: DISM stages it, then
`poqexec.exe` moves the files into place at the next boot. A Solidifier that is **Enabled** (enforcing) at that boot
denies the second half and the update is rolled back - the server boots without it and the grid shows the KB READY
again. The status check therefore runs `sadmin status` on every server that has Solidcore (the one command the CLI
still answers in lockdown) and shows the **Solidcore** column: the mode now and the mode **on reboot**, for example
`Update now, Update on reboot`. Anything but Update or Disabled on either, or a mode that could not be read (a missing
"on reboot" line included), gives
**Blocked: Solidcore** on every KB, and **Reboot (ticked)** names such servers and asks separately. The tool
reads the mode and never changes it - the Update Mode task in ePO does that. The guard is the
`RequireSolidcoreUpdateMode` box on the Settings tab (on by default); the pre-action confirmation
"Trellix Solidcore Update Mode" stays as the human's word on top of it.

**One update per server per run**, always: the plan takes the first ready file per server and lists the others as
"waits - one update per server per run". When more than one ticked update is ready for a server, PATCH IT! says so in
a warning of its own before the plan - which update each server gets now and which wait for the next run - and Cancel
stops there. When the run has ended, the result window and the log (**STILL TO INSTALL**) name each update that
waited on a server whose first one went in, with what the server's status says of it then: ready now - a servicing stack update leaves no reboot
pending, and the cumulative update can follow at once - or after the reboot. A second package installed on top of
the first one's pending reboot failed in the field. Until 2.3 this was a box on the Settings tab; from 2.4 it is not a choice. STAGE ONLY still copies
several files, and the Software console is not concerned.

**The cumulative update first.** Where the ticks would install something else on a server - a .NET update, say - while
a cumulative update in `patches\` is ready for it, ticked or not, PATCH IT! names both after the plan and asks. The
cumulative update carries the servicing stack and the drivers the other updates build on. The default answer is No;
Yes goes on and is logged with the name of whoever answered.

**Which file is first** is decided by what each package is, read from the manifest inside the file (the patch list
says "cumulative" or "servicing stack" after the size): a separate servicing stack update, then the cumulative update,
then any other Windows file, then .NET - never the smallest file first. A servicing stack update that comes as a file
of its own - Server 2016 still gets it that way - names only its KB number, like any standalone fix; it is recognised
by the mark its package carries inside the file, and goes first. A **Dynamic Update** (the "Safe OS" package the
catalogue lists beside each month's cumulative update, meant for installation media and the recovery environment)
shows **Blocked: dynamic update** and is never installed: on a running server it stages, and the reboot undoes it.
In the field one went first for being the smallest file and was rolled back, the servicing stack it needed being
inside the cumulative update still waiting. Delete such a file or move it to `patches\Other`.

### The Trellix Agent services

The second finding of the field test: the install only completed with the two Trellix Agent (ePO agent) services,
`masvc` "Trellix Agent Service" and `macmnsvc` "Trellix Agent Common Services", set to Disabled and stopped. The
cause is most likely an ATP policy, but the ePO server kept no log of what the agent did and the client reports
component status only, so the tool handles the two services itself - and nothing else of Trellix: the Solidcore mode
is read, never changed.

* **The column.** Every status check reads the two services and the **Trellix Agent** column (both consoles) shows
  `Running (Auto)`, `STOPPED (Disabled)` or `MIXED: ...` naming each service; empty = the agent is not on the server;
  `could not be read` = the services could not be listed (then the stop before an install is still attempted, and
  a server where it fails is not installed). Stopped, mixed or unread is a warning: the cell is orange, the log gets a WARN line, and a scan from the toolbar ends with a
  pop-up naming the servers - ePO hears nothing from them until the agent runs again. The Patching report keeps such
  a server off green and says so in its State.
* **The box.** **Stop the Trellix Agent services first** sits above PATCH IT! and above STAGE ONLY on the Software tab,
  unticked at start (`StopTrellixAgentForInstall` on the Settings tab: tick it there where the agent blocks installs).
  Ticked, PATCH IT! and INSTALL / UPDATE set the two services to Disabled and stop them on each server right after
  their second status check, under the install's own change record, before anything is copied. A server where that
  fails is not installed and its result row says why (fail closed); untick the box to install with the agent running.
  STAGE ONLY and UNINSTALL never touch the services.
* **The buttons.** **Start Trellix Agent (ticked)** and **Stop Trellix Agent (ticked)**, on both tabs, do it by hand:
  Start = Automatic and running (after the patching and the reboot), Stop = Disabled and stopped. Fresh status first;
  servers without the agent or already in that state are skipped, Start is refused while an OS patch run is still
  open on the server; then one Yes/No naming the servers (No is the default), the change record of the new action
  **Trellix Agent services** (change record or maintenance by default), the change, and a fresh status.
* **On the server.** Stop sets the start type to Disabled first, so nothing starts the services again at the boot,
  then stops them and waits up to 90 s each; Start sets Automatic on both first, then starts them. An "access is
  denied" is reported with the hint that the agent's self-protection may be on (an ePO policy). Each change writes
  Application event 940 and a line in `C:\WinRMToolkit\change-log.txt`. Reboot (ticked) names every rebooted
  server whose agent is disabled, and the install's finish pop-up counts them: start them when they are back.
* **Where Trellix is not used.** Untick **Trellix is used here** on the Settings tab (`TrellixInUse`). At once, the
  Solidcore and Trellix Agent columns, the **Stop the Trellix Agent services first** boxes and the Start / Stop Trellix
  Agent buttons go from both tabs (the panels close up), as do the agent warnings, the agent stop before an install,
  the Trellix pre-action confirmation, the Trellix lines of the server pages and the report, and their rows on the Help
  pages. The Settings page greys the settings that then do nothing. Switching it off is named as a weakening when you
  save - and if the last status check saw the Trellix Agent services stopped on a server (the tool stops them before an
  install), the preview names it: start them first, because the reminders go with the switch. The Solidcore guard stays: it acts only where Solidcore is found on a server, and its `Blocked: Solidcore`
  cell then says why.

### Analyse a failure

After a failed install, or when a KB shows READY again after the reboot, tick the server and press **Analyse a
failure (ticked)**. The tool reads the last `AnalysisHoursBack` hours (72) of the server's own evidence, read-only:
the tool's `result-*.txt` and `dism-*.log` files, `CBS.log` (every error line and every `poqexec`, startup, rollback
line), the Setup event log (per package: reached the Installed state, or failed, and when), the Windows Update history
with its HResult, the boots and shutdowns in the System log, the Solidcore log (every denied or blocked line with the
process and the feature that denied it, and the update-mode markers), the event-log entries of McAfee, Trellix,
Defender, CrowdStrike and the toolkit itself, and the state now (pending-reboot flags, `pending.xml`, `sadmin status`).

The page opens in the details window and is saved as `reports\Analysis-<server>-<stamp>.html` for the ticket. It leads
with **what the evidence says** - findings worst first, each with where it broke (the tool's run, at the boot, Trellix
Solidcore, a security product, Windows Update, the state now), the evidence line and the next step - then a timeline
of every dated line from every source, then each source as the server gave it. The rules that matter most: a package
that reached the Installed state and then failed for the same KB is **rolled back**; `poqexec.exe` lines with an error
are the pending operations failing at the boot, and `0x80070005` means a control denied them; a Solidcore line that
denies `poqexec`, `TrustedInstaller`, `TiWorker` or `dism` names the feature that fired - the line the ePO team needs; a
3010 result followed by a failure that mentions a pending reboot is the second file of one run refused by the first
one's reboot flag. The red and amber findings also go to the running log.

### Inventory and software currency

**Inventory (roles + software)** rides along with every status check: it reads installed products, roles and features, .NET, SQL Server instances (version,
patch level, edition), Exchange, services, processes and scheduled tasks. The grid gains Roles and Software columns,
and the software grid underneath shows every product with a verdict against `data\known-apps.psd1`, the software
library and the rest of the fleet: **Current**, **Behind** (a newer version is known, is in the library or runs
elsewhere), **Stale** (old install, nothing newer anywhere), **Ageing**, **End of life**, **Unknown**. A product that a
registered package of the Software console covers is judged against the newest installer in `software\`: registering
the package is enough, the catalogue need not name the product. A product neither of them knows is judged by age alone:
Stale after 6 months (updates are likely waiting) and Ageing after 12 (updates probably waiting, or the product is no
longer maintained, which is a cessation risk); both thresholds are on the Settings tab (Health warning thresholds). Keep the catalogue's dates
fresh by hand.

## Software console

![The Software console](images/screen-software.png)

*The Software console: a column per package shown (Installed, Newer, INSTALL, UPDATE -> version), the installed
software with its removal verdicts underneath, and the installer list on the right.*

Third-party software is handled the way OS patches are: a new version is staged ahead of the change window, installed
with the reboot **suppressed**, and the one reboot that finishes the OS patches finishes the software too. VMware Tools
is the first package: the tool deploys it instead of vCenter-managed upgrades. The same tab removes old or dormant
software.

### Packages and installer files

`data\software-packages.psd1` is the only place a command line comes from. Each package names:

| Field | What it decides |
|---|---|
| `Id` | the package's name in the tool, any text: its grid column, and its folder on the servers (`C:\WinRMToolkit\software\<Id>`, spaces as `_`) |
| `Folder` | its folder under `software\` on this PC, any name (spaces and sub-folders fine); without it the folder is the Id |
| `Match` | the DisplayName in the Uninstall registry, which answers "installed? which version?" |
| `FilePattern`, `VersionFrom`, `VersionRegex` | which files are installers, and where their version is read (file name, MSI ProductVersion, or the .exe's version) |
| `Installer` | `msi` (the tool adds `/qn /norestart REBOOT=ReallySuppress` and a log) or `exe` (the package's own arguments, which must suppress the reboot) |
| `Modes` | any of `Install` (not installed yet), `Update` (an older version is installed), `Uninstall`; without `Uninstall` the product is protected and UNINSTALL never removes it |
| `Requires` | hardware the package needs: `VMware*` means VMware virtual machines only |
| `Signers` | the Authenticode signer's organisation must be one of these |
| `AllowUnsigned` | `$true` lets a file without a signature through (written as `$true` / `$false`, never in quotes); a signed file that was changed afterwards (HashMismatch) is refused all the same |

VMware Tools: `Install` and `Update` only, VMware machines only, signed by VMware or Broadcom, never removed. The file
`VMware-tools-12.5.4-24964629-x64.exe` gives version `12.5.4`: the build number in the name is not part of the version, so a server that has the release is never offered it again (releases before 12.5 end `-x86_64.exe`; both are read). A commented MSI template sits under it, and
`ProtectedProducts` lists what UNINSTALL never touches; if the catalogue (or a server's SOE standard) cannot be read,
every product counts as protected until it can. Each installer is vetted before it can be ticked: a readable
version, a valid signature by an allowed signer, for an `.exe` arguments that suppress the reboot, and in no argument
field a switch that forces one (`REBOOT=` other than `R` / `ReallySuppress`, `/forcerestart`, `/promptrestart`). A file
that fails stays in the list with the reason and every cell for it reads **Blocked: file**. Hover an installer's row
for its SHA256.

**Adding a product (no hand editing).** Put its installer in any folder under `software\` (`software\Google Chrome\`,
`software\Vendor\Product\` - any name) and press **Reload lists + packages**. It appears in a yellow box under the
installer list as **\* NEW** with its folder name, file and size, and its own **Register...** button: a form filled from the file (product name, version
source, file pattern, the signer to trust, and the names the fleet's inventory has seen for Match) shows the exact
command lines and checks every field as you type; **Register** writes the entry at the end of the Packages list in
`data\software-packages.psd1` and leaves the rest of the file as it was. Install, Update and Uninstall start ticked;
untick Uninstall only for a product that must never be removed. Registration is a deliberate step, not automatic:
it decides which signer is trusted and what runs as SYSTEM on the servers. Later versions dropped into the same folder
are picked up by the file pattern. Other file types (.msp, .zip, .iso) are listed as not usable.

**The silent switches of an `.exe`.** An `.msi` needs none: Windows Installer runs it. An `.exe` is a setup program
of its own, and each kind has its own switches. The form reads the kind from the file, says so in its preview (*Built
with*), and starts a new registration with that kind's usual switches; where the vendor documents others, type those.

| Setup program | How the file shows it | Usual silent switches |
|---|---|---|
| Inno Setup | its manifest names `JR.Inno.Setup` | `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LOG={log}` |
| WiX / Burn bundle | the program has a `.wixburn` section | `/quiet /norestart /log {log}` |
| InstallShield with an MSI inside | its resources say InstallShield | `/s /v"/qn REBOOT=R /l*v {log}"` |
| NSIS (Nullsoft) | its manifest names `Nullsoft.NSIS.exehead` | none the tool accepts: silent with `/S`, but no switch holds back a restart - take the vendor's `.msi` |

No installer restarts a server; reboots come from the Reboot button only. So an NSIS `.exe` is refused whatever is typed
in the argument boxes (**Blocked: file**): a `/norestart` typed for it would be ignored by the installer and promise
what nothing delivers. A file that shows none of these marks is a launcher of the vendor's own or a self-extracting
archive: use the switches the vendor documents. The same table is behind **Help** on the Software tab.

**Match, and a copy from another installer.** Match is what says "installed": the name Programs and Features shows.
A copy from a vendor's `.exe` installer is often listed under another name than the `.msi` gives (**Wireshark 4.4.2
x64** against **Wireshark**), so the form starts Match wide enough for the names the inventory lists the product
under (`Wireshark*`), never wide enough to take in another product, and its preview warns when Match leaves one of
those names out - such a server would read INSTALL instead of UPDATE. An `.msi` does not take over the `.exe`
installer's copy: Windows Installer upgrades only what it installed itself. Some refuse to run over such a copy -
Wireshark's carries a launch condition that names it, and the tool reads the rule from the file. The others would go
in beside it: a second entry in Programs and Features for the same folder, where removing either takes the other's
files (the `.msi` of Notepad++ over a copy from its `.exe`). Either way the cell reads **Remove 4.4.2 first**, and
neither INSTALL nor UPDATE is offered. Remove that copy: tick it in the inventory list and **UNINSTALL** where its
Removal column offers it, by hand on the server where it reads **by hand** (the copy a Wireshark or Notepad++ `.exe`
leaves is such a one: see *Removing software*). Check again, then **INSTALL**. From then on the `.msi` updates its
own installs. An `.msi` that only starts another setup program - Firefox, Chrome, Edge - is not held back: that
program updates its own copy.

**Changing a registration.** Every row of the installer list has its own **Edit...** button: the same form, filled from
the package's entry. **Save changes** rewrites that entry only; its comments and any field the form does not show are
kept, and nothing else in the file changes.

**Downloading VMware Tools (no Broadcom account needed).** Every release is published openly at
`https://packages.vmware.com/tools/releases/<version>/windows/x64/`. For example, for VMware Tools 12.5.4 open
<https://packages.vmware.com/tools/releases/12.5.4/windows/x64/> and take `VMware-tools-12.5.4-24964629-x64.exe`; the
newest release is always under `https://packages.vmware.com/tools/releases/latest/windows/x64/`.

Check the release fits before deploying it. Broadcom keeps the two answers in different places:

* **ESXi hosts:** the release notes do not list ESXi versions; they point to the
  [Broadcom Product Interoperability Matrix](https://interopmatrix.broadcom.com) (VMware Tools against VMware vSphere ESXi).
  VMware Tools is upgraded independently of vSphere, but only the matrix says whether a release is supported on your hosts.
* **Windows:** the release notes of the release you deploy. For 12.5.4: 64-bit Windows from Windows 7 SP1 / Server 2008 R2
  SP1 on, with the Microsoft Visual C++ 2015-2022 Redistributable (x86 and x64) 14.40.33816 as a prerequisite. Minimum
  Tools per Windows Server version (Broadcom KB 313371): 2016 and 2019 10.1.0; 2022 10.3.5 (12.0.0 recommended); 2025
  11.3.0 (12.5.0 recommended). The Windows version must also be supported on the ESXi version (VMware Compatibility Guide).

The **Where do I get software?** button has the same steps and the vCenter setting that stops vSphere upgrading the
Tools itself. Its window starts with the picture of the two sides of the air gap and the two companion tools that
find, fetch and check the installers on the internet-side PC (see *The internet side*); **Open companion folder**
on its bar opens `companion\` in Explorer.

### Day-to-day use

1. Download the installer (see above) into its folder (`software\VMwareTools\`; a new product: any folder, then **Register**), keep its file name, and press **Reload lists + packages**.
2. Pick a group, press **Check software (all shown)**: status, inventory and the software state (hardware, staged installers,
   toolkit tasks, the server's own change record).
3. The grid has one column per package shown: **INSTALL** / **UPDATE -> version**, **Installed**, **Newer**,
   **N/A (hardware)**, **Blocked: file**, **Remove ... first**, **Task running**. "(staged)" means the installer is
   already on the server.
   Each cell is coloured on its own: green where that version (or a newer one) is installed, yellow where UPDATE
   would act, pink where the installer is blocked. An INSTALL cell is white in any row: a package need not be on every
   server, the button only offers it. The row is yellow when there is something to act on - a package to update, or a
   reboot the server is waiting for - and green when every package installed on it is current.
   A click on a column heading sorts the rows by that column, a second click turns the order round, a third puts the
   rows back in the order of the list. The order holds through the next check. Every grid in every console sorts
   this way.
   To update a package wherever it already is: tick its installer and switch **Tick to update** on - one of the two
   switches in the frame of the installer list, which can be switched once an installer is ticked. Exactly the
   servers with an older copy are ticked and every other row is unticked - **Tick all** would also put the package
   on the servers that never had it. With another installer ticked the servers are ticked afresh. The switch goes
   off by itself when the ticked rows are no longer those servers (a tick by hand, a check, an install) and leaves
   the ticks as they are; switched off by you, it unticks them. **Updates only** is switched on with it: the plan
   then skips a package on every server that does not have it, so with two installers ticked a server ticked for the
   update of one does not get a new install of the other. Switch it off where a new install is wanted; it is off at
   every start.
4. Optional, before the window: tick servers and the installer, press **STAGE ONLY**. The installer is copied to
   `C:\WinRMToolkit\software\<package>\` and verified; nothing is installed.
5. In the window: **INSTALL / UPDATE**. You get the plan, the change record, the pre-action confirmations (Settings
   tab), a fresh re-check, then the run. When it finishes, servers that returned 3010 need a reboot; take it with the
   OS patches through **Reboot (ticked)**. When a rebooted server is back, the software check runs for it by itself
   (see the O/S Patching steps above).

### A big library

The console shows at most `MaxSoftwareColumns` packages at once (6 by default; Settings tab, The Software console) -
as columns of the server grid and in the installer list - so a library of dozens of packages does not make the grid
unreadably wide or the list endless:

* **All packages**, a column right after WinRM whenever the library holds more packages than are shown, counts what
  every package would do on the server: "2 to update, 1 not installed" in yellow, "12 of 12 current" or "4 of 4
  current, 7 not installed" in green - current is counted over the packages the server has. Hover the row for the
  names. The row colour follows every package too.
* **Software library...** (above the installer list) lists every package with what its newest installer would do on
  the servers shown: how many to update, to install, already current, not checked, and the newest version deployed -
  yellow where the library holds a newer version than some servers have, green where it is current on every server
  that has it, red where the installer is blocked, grey where it is on no server; most to do first, with a filter. Tick the packages to show;
  **Tick most to do** ticks the ones with the most servers to update or install, as many as the console shows.
  **OK** shows the ticked packages in the console and closes the window; **Cancel** leaves the console as it was.
  The choice is kept in `settings\software-shown.json`.
* A tick on an installer of a package that is no longer shown is dropped: INSTALL never acts on a tick you cannot see.
* **Remove package...** in that window takes the selected package out of the library - no edit of
  `data\software-packages.psd1` by hand. It asks first, then asks separately whether the package's installer files
  under `software\` are to be deleted too (No keeps them; without a package they show as **\* NEW** again). The
  removed entry is written to the log, so a removal made by mistake can be pasted back. Nothing changes on a server:
  a product that is installed stays installed, and **UNINSTALL** is still the way to take it off a server. A package
  without Uninstall protects its product; the question says so when that protection would go with it.
* Verdicts are worked out once per server check and reused, so the All packages column and the library window stay
  quick with many packages and many servers. The report always covers every package.
* Each installer is vetted (SHA256, signature, version) once and the result kept in `software\_info\vetting-cache.json`
  (git-ignored), so a big library is not read in full at every start; the log names only new or blocked installers,
  plus one summary line. The cache is only a speed-up: before anything runs, the copy is checked against the SHA256
  and the server checks the staged file's SHA256 and signature itself.

### What happens on the server

Each item runs as a one-shot scheduled task (SYSTEM) in the `\WinRMToolkit\` task folder, not inside the WinRM
session. The VMware Tools installer replaces the network driver and drops the connection for a few seconds; the task
carries on and the tool reconnects. Before anything is queued the server refuses when a toolkit task is still running,
something is servicing (DISM, a busy TiWorker, Windows Update), Windows Installer is busy, or C: is short of space. Per
item it checks the SHA256, the signer, the hardware and the installed version again. Items run one at a time. Every
`SoftwarePollSec` (15 s) the tool collects finished items and starts the next. Exit 0, 3010 and 1641 count as success;
a failure shows the installer log's error lines. After `SoftwareTimeoutMin` (45) the items that never started are
withdrawn and a running one is reported UNKNOWN: it carries on. **Check** shows its state and exit code in the Toolkit
task column (an exit 3010 counts as a pending reboot). Once it has finished, the next status check (Check, or Check
status on the O/S Patching tab) adds its real result to `changes\change-log.csv` - only while the newest row for that
item is still the UNKNOWN, so once - and writes nothing on the server. The next software run on that server collects
the finished task into the server's own records - a result file under the run's own change reference and operator, so
an exit 3010 still counts as a pending reboot and a later status check still hands the exit code to this PC's change
log if no check ran in between - and removes the task. If the server does not answer when the time runs out, its
never-started items stay queued there and a new software run on that server is refused for up to 3 hours; the result
text names the task to remove by hand (Commands tab) when you cannot wait.

### Removing software

The bottom list shows the products of the ticked servers: every product at start (**Show all products** ticked);
unticked, only those needing attention (Behind, Stale, Ageing, End of life) or **dormant** (installed over
`DormantMonths` ago, nothing on the server running from its folder).
**Use** says what runs from a product's folder; **Removal** says whether the tool may remove it:

| Removal | Meaning |
|---|---|
| MSI | `msiexec /x {product code} /qn /norestart REBOOT=ReallySuppress` |
| quiet string | the product's own QuietUninstallString, with its no-restart switches added by the tool: msiexec `/norestart REBOOT=ReallySuppress`, Inno Setup (`unins000.exe`) `/NORESTART /SUPPRESSMSGBOXES`, WiX bundles `/norestart` |
| by hand | the tool will not remove it: no silent uninstall is known, or its uninstaller has no known no-restart switch (NSIS, InstallShield and others) and could restart the server by itself - such a one is never run. Remove it on the server (Programs and Features) in a reboot window |
| Protected | `ProtectedProducts`, or a package without `Uninstall` in its modes (VMware Tools) |
| SOE | the server's SOE standard requires it (a required software item, or a required agent's product) |

Tick products and press **UNINSTALL**: the plan, the change record, the pre-action confirmations, then a last
confirmation that names every product and flags the ones in use, then a re-check against a fresh inventory. A
removal counts as done only when the inventory read straight afterwards agrees: an uninstaller that exits 0 while
the product is still installed is reported **NOT REMOVED**.

The tick is the box at the left of a product's row, under **Server**. A row that is highlighted is not ticked:
with nothing ticked, **UNINSTALL** names the highlighted products and offers to tick them - **OK** ticks them and
goes on to the plan, **Cancel** leaves the list as it is. Where the tool removes none of the ticked products - each
reads **by hand**, **Protected** or **SOE**, or is gone - its pop-up says why, product by product.

**A removal never restarts a server.** The tool runs an uninstaller only where it knows the switch that holds a
restart back, and adds that switch; any other reads **by hand** and is not run, on the operator PC and again on the
server. The reboot is the operator's own step (**Reboot (ticked)**, its own change record). But an uninstaller often leaves something for the next start - a service marked for deletion, files
that were in use - so after any removal the server's Pending reboot reads **advised: removed <product>** until it
restarts. Advised is not required: nothing is blocked, the row is not pink, and Reboot (ticked) asks about these
servers separately, with No as the default. It clears itself at the next boot.

**What the uninstaller left behind.** Some uninstallers do not remove their own service or scheduled task (field case:
an Inno Setup uninstaller left its product's service registered, still there after a reboot). After a successful
removal the tool takes a fresh inventory and lists every service whose program, and every scheduled task whose action,
still points into the removed product's folder: in the log, in the change log (the result reads *left behind by the
uninstaller: ...*) and in the pop-up at the end. It deletes nothing itself. A service left like that is also flagged by
the Health check *Automatic services running* ("its program no longer exists"); remove it with `sc.exe delete <name>`
under a change record - the Commands tab runs it and records it.

### Licensing

Every software check also collects what the estate is licensed for, read-only: the hardware the licensing models
count on (sockets, cores, physical or virtual, a Hyper-V host's virtual machines) and the OS edition; the
activation state of Windows (and Office where installed) and its channel (KMS client, MAK, Active Directory,
retail, OEM, evaluation) with the KMS host used; on a KMS host the service's counts; on an RD Licensing server
every CAL key pack (installed, issued, available) and the issued CALs; on an RD Session Host the licensing mode,
the licence servers and the grace days left. SQL Server and Exchange editions come from the inventory. From that
the toolkit works out, per server and product, the licensing model that applies and the count it is driven by:
Windows Server per core (16 per server and 8 per processor at least, 2-core packs; Standard covers two VMs per
core set, Datacenter unlimited; the per-VM option for virtual machines), Essentials per server, 2012 R2 and
older per processor; SQL Server per core (4 per processor or VM at least) or Server + CAL by edition; Exchange
server + CALs; RDS CALs per user or device; Office per device or per Microsoft 365 user; and whether activation
is volume (KMS, Active Directory, MAK) or direct (retail, OEM). The **Software report** carries three sections:
the licensing models, the totals of the servers shown (physical and virtual, Hyper-V hosts and VMs, core licences
needed by product, Windows by state and channel, KMS hosts, RD Licensing servers and every CAL pack summed, RD
Session Hosts, SQL Server by edition, Exchange) and one row per server; the HTML prints to PDF from the browser.
**Licensing (shown)** opens the same as a page. The counting rules, checked against Microsoft's Product Terms and
licensing guides in November 2026, are headed lists of short points (Windows Server, Essentials, CALs, SQL Server,
Exchange, RDS, KMS, Office, the agreement) in the report, on the page and on a server's page; report and page end
with the references (Microsoft's pages, not reachable from an air-gapped network): the Windows Server licensing FAQ
and guide, the virtualization and core
licensing briefs, the Product Terms for Windows Server, SQL Server and Exchange, the SQL Server 2022 licensing guide,
the RDS CAL page and the KMS planning page. The agreement decides (Software Assurance, subscriptions, SPLA, licence
mobility, the Flexible Virtualization Benefit): verify with the reseller before buying or reconciling. The Security audit runs the collector too, for four checks on its Servers grid: SEC-LIC-01 Windows
activated (a grace period is amber), SEC-LIC-02 RD Session Host licensing configured (red: the 120-day grace ends
in refused connections), SEC-LIC-03 RD Licensing CALs available, none temporary, licence server activated,
SEC-LIC-04 KMS host activation threshold reached. Nothing is changed on any server.

## Change records

Before an OS patch install, a reboot, a software install, update or removal, a typed command that may change a
server (Commands tab), or a scheduled task deployed, started, stopped or removed (Task Scheduler), the tool asks for
the change it belongs to: the reference (a Jira key, a ServiceNow CHG number), the system, the approver, the window
and a note. It comes after the plan and before the pre-action confirmations; **Cancel** stops everything. The last
record is offered again, so one change window is typed once. The Settings tab decides:

* **the change management system** written into every record, so it is not picked each time;
* **what must be filled in** - the change reference by default; approver, window and notes can be required too;
* **per action** - *Change record required* (the default); *Change record, or maintenance*: the form gains a
  "Maintenance activity - no change required" tick, recorded as `MAINTENANCE` with no reference needed; or
  *Not recorded*: no form and no change-log row, the running log still has every step. STAGE ONLY in both consoles (a
  copy, nothing installed) is *Not recorded* by default; the Trellix Agent services buttons are *Change record, or
  maintenance* by default (the box before an install works under the install's own record).

Before the form opens the tool checks that `changes\change-log.csv` can take a row (Excel holds an open CSV locked):
if it cannot, nothing is changed and the pop-up says why.

The record is kept in two places so it stays with the servers:

* `changes\change-log.csv` on the operator PC, one row per server per action: approved, aborted, and every result,
  with the operator - for a result a later status check records, the operator who launched the run, whoever pressed
  Check. Shown on every server's details page, behind the **Change log** buttons, and in the Software report.
* On each server: the Application log (source `OfflinePatcher`, event 900 OS patch, 910 software, 920 reboot, whose
  shutdown comment carries the reference too, 930 command, 940 the Trellix Agent services, 950 a scheduled task) and
  `C:\WinRMToolkit\change-log.txt`, which only administrators can write.

## Health console

![The Health console](images/screen-health.png)

*The Health console: the checks per server, and under the grid the three dials and the Needs attention list.*

**Check health (ticked or all)** runs every collector at once: Status, Inventory, Health, Agents, Settings (over 120 facts per
server: OS, RDP, SMB, TLS, UAC, firewall, Defender, PowerShell logging, AppLocker, LAPS, the local users and groups,
event-log sizes and more), the
configuration points (registry values and config-file lines, see SOE standards below), Group Policy, the server's roles (SQL Server and Certificate Services, see *Database servers and certification authorities* below) and, on a domain
controller, the Directory collector (see *Domain controllers and the domain* below). The checks,
with their thresholds from `lib\01-Config.ps1`:

| Check | What it reads | Lights |
|---|---|---|
| Automatic services running | services with start type Automatic that are not running, minus `data\benign-services.psd1`; for each, whether its program still exists | Red if any; Amber when the only ones are services left behind by an uninstall (the program is gone - remove the service with `sc.exe delete`) |
| Scheduled tasks succeeded | tasks run within `TaskFailDays` whose last result is not in `TaskOkCodes`; a task that is running is not counted for a start Windows refused because it was already running (0x800710E0) | Amber if any |
| Failed logons (4625) | Security log, last `LogonFailWindowHours`, grouped by account and source | Amber at `LogonFailWarn`, Red at `LogonFailFail` |
| Account lockouts (4740) | Security log, same window | Amber if any |
| Local accounts: locked out, password expired | every enabled local user account (read through ADSI, no module loaded): locked out, password expired, or expiring within `LocalPasswordExpiryWarnDays` (14) | Amber if any; not applicable on a domain controller |
| Services on local accounts | every service that runs as a local user account, against the list of local users | Amber when the account is gone, disabled or locked out, or its password has expired: the service would not start again |
| Domain controller (H-AD-01..05) | on a domain controller: dcdiag, inbound replication, SYSVOL and NETLOGON, the directory's services, the five operations master roles | Red when a test, a replication link, a share, a service or a role holder fails; not applicable on any other server |
| SQL Server (H-SQL-01..03) | on a server with SQL Server, per instance and without connecting to it: its engine and Agent services, its errors in the Application log, its backups as that log records them (`SqlBackupMaxDays`, 7) | Red when an engine that starts by itself is down, on a damaged-page error (823, 824, 825) or a failed backup; Amber for other errors or no backup on record; not applicable on any other server |
| Certification authority (H-CA-01..03) | on a certification authority: Certificate Services running, the next revocation list not overdue, the authority's own certificate (named from six times `CertExpiryDays` on) | Red when the service is down, the list is overdue or the certificate has expired; not applicable on any other server |
| Domain (H-AD-06..10) | once per domain, on its PDC emulator: the last backup of the directory, the RID pool, the forest's time source, the domain functional level, the Recycle Bin | Red when the backup is older than the tombstone lifetime or the RID pool is nearly used up, else Amber |
| Dormant software | products installed longer ago than `DormantMonths` with no service, process or task using them | Amber, verify with the owner |
| Disk space | every fixed volume with a drive letter; one smaller than `DiskSmallVolumeGB` (2 GB - a recovery or system partition given a letter) is listed, not judged | Amber below `DiskWarnPercent` free, Red when also below `DiskFailGB` - a small volume is judged by its percentage, a large one is not red while it still holds the GB |
| Uptime and pending reboot | last boot, reboot flags | Amber over `UptimeWarnDays` or pending |
| Event-log errors | Error and Critical entries in System + Application within `EventWindowHours` | Amber over `EventErrorWarn` |
| Time synchronised | `w32tm /query /status /verbose`: source, phase offset, last sync | Red over `TimeOffsetFailSec` |
| Certificates | `Cert:\LocalMachine\My` expiring within `CertExpiryDays` | Amber when expiring, Red when already expired |
| Memory headroom | free physical memory; the three processes holding the most | Amber below `MemoryWarnPercent` (10%), Red below `MemoryFailPercent` (3%) |
| Processor load | the processor load, read once a second for `CpuSampleSeconds` (3) and averaged - a snapshot; the three processes that used the most over those seconds | Amber at `CpuWarnPercent` (80%), Red at `CpuFailPercent` (95%) |
| Hardware fit for patching | logical processors, memory, the processor model and clock, the machine model, and a one-thread speed score: four million integers sorted again and again for about a second on one processor, in millions sorted a second (a 3.2 GHz Xeon E5 v4 core scores about 12) | Amber below `MinLogicalProcessors` (4), `MinMemoryGB` (8) or `MinCpuScore` (6; 0 = shown, not judged). Microsoft's minimum installs Windows; it does not patch it in a sensible time |
| Group Policy applies without errors | every client-side extension's last result, and Group Policy errors and warnings in the System and Group Policy logs within `EventWindowHours` | Red on a failed extension or an error, Amber on warnings; not applicable on a workgroup server |
| Group Policy refreshed recently | the end of the last computer policy run | Amber over `GpoStaleHours` (24), Red over 7 x that |
| Trust with the domain | `Test-ComputerSecureChannel` | Red when the secure channel is broken; not applicable on the PDC emulator of a domain, which has no secure channel of its own to test |
| SOE standard | every rule of the standard the server's group names (see below) | Red when a required rule differs, Amber for optional ones, Grey when no standard applies |
| Collector errors | every query the Health collector could not run, with the reason | Amber |

Everything is read-only. A query that fails on a server (no right to read the Security log, for example) shows up
as a reason, never as a clean result. Double-click a server for every check with its evidence and fix.

**The computer the toolkit runs on** is read by the window itself, with the rights the window has. Started without
*Run as administrator*, Windows refuses it the Security log (failed logons, lockouts), the policy results (RSoP),
the audit policy, the user rights and a few settings - on that computer only; every other server is read in full
over WinRM. The **NOT ELEVATED** mark in the top right corner of the console says so while the window is open (click
it for the list); the row's Worst text then begins with *NOT ALL READ (not run as administrator)*, the checks concerned
name the reason, and the log says it at every check. Start the toolkit from a PowerShell opened with *Run as
administrator* to read them. The same holds for the copy run on a server that refuses WinRM.

A **domain controller** has no column of its own in the grid: its directory checks count in Red, Amber and Green like
any other. Double-click its row: the page says `dcdiag 29/29` (and names what else is red or amber) at its head, and
lists, after the checks, its place in the domain, dcdiag test by test (a failed one with what dcdiag printed), every
inbound replication link, the role holders, the directory's services and the domain's domain controllers. The Health
report carries the same as three tables.

The Group Policy part of a server's page lists each client-side extension (Security, Registry, Group Policy
Preferences ...) with its last result and when it last had policy to apply. *Check health* runs a status check first,
and a status check clears the toolkit's own finished patch tasks from the server, as every status check does. The grid's
Hardware and Speed columns show what each server runs on and how fast one of its processors is; CPU and RAM used show
the last reading next to the fullest disk. After a few checks the Speed column says what the fleet scores: set
`MinCpuScore` on the Settings tab at the line where patching became too slow (2 vCPUs on a 2 GHz host, scoring well
under 6, spent a whole patch window at 100% in the field).

### Scripts and scheduled tasks

**Scripts and tasks audit (ticked)** - the one plum button of the window, in bold, at the right of the Health
toolbar - answers "what runs on this server by itself, from where, and what does it do?" for
the ticked servers, then writes `reports\Scripts-<date>.html` (and CSV files). On each server, read-only:

* every scheduled task outside `\Microsoft\` and not the OS's own: state, author, the account and run level, each
  trigger in words, the action, the script it runs (a bare `.ps1`, `powershell -File`, or a batch file followed
  into the `.ps1` it calls), last run, last result, next run;
* every `.ps1` and `.psm1` under the folders named on the Settings tab (`ScriptSearchFolders`; empty = every fixed
  drive), parsed with PowerShell's own parser and never run: its functions, what it does (web requests, Active
  Directory, SQL, mail, files, services, remoting, credentials, cloud and more, from the commands it calls), the
  scripts it calls, its `.SYNOPSIS`, its signature;
* what to look at, in red or amber: a password written in clear (the line is named, never the value), an encoded
  command, code downloaded or decoded and run, a task that runs a script elevated from a folder every user can write
  to, a task whose script is missing. A script's folder being writable by every user is noted on its own row without
  a colour (a data drive's default rights make it common); the task that runs it from there is what lights up.

The walk is bounded so it neither stalls nor runs for ever: every folder is read in its own try (one it cannot read
is one line in the report, the walk carries on), junctions and symbolic links are never followed, `Windows`,
`Program Files`, `ProgramData\Microsoft`, `AppData`, the profiles' module folders and the like are skipped by rule
(`ScriptSearchSkip`), each script is analysed the moment it is found, and the time budget (`ScriptSearchSeconds`,
60 s per server) ends the walk, after which the report says PARTIAL and what was left (every script listed is
complete). The result is kept like every collector's and shown on the server's Health page; the button scans afresh
at every press (a Health check reads only the tasks with a failing last result, never scripts), and a rescan that
fails keeps the earlier scan for the report with a note in its Scan column. In the report, a click
on a column heading sorts the table, and a script file named in a task's Scripts cell or a script's Calls cell is a
link that puts the name into the filter box, so the script's own row is one click away; the page shows a task's
full name and a script's name and folder, the CSV files beside it keep the path and every column.

### Summary: processor, memory, disk and what needs attention

Below the server grid, behind a divider you can drag, the servers shown at a glance:

- **Three dials - Processor (% busy), Memory (% in use), Disk (% used of each server's fullest volume)** - from 0 to
  100%. The pale green, amber and red zones are the warning and critical thresholds of the Settings tab; every server is
  a dot in the colour its own check gave it (green within the thresholds, amber warning, red critical), so the dials and
  the grid always agree. The dark band inside each dial is the range from the lowest to the highest reading; the highest
  is in the middle with its server. Underneath: the range and average, and how many servers are within, warning,
  critical or without a reading; hover a dial for its thresholds in words. A disk is critical only when it is under
  `DiskFailGB` free as well as under the percentage, so the disk dial has no red zone - its red dots say which servers.
  Each server's dot is the volume its disk check is about: the one under the limits, else the fullest one judged; a
  recovery partition that was given a letter never moves it.
- **Needs attention** - one line per finding on the servers shown: every check that is red or amber on at least one
  server, plus the servers that could not be reached and those not checked yet. Critical first, then the findings on the
  most servers; checks that could not run at all are one line. Where names the servers, critical ones first - hover a
  line for all of them, however many. Double-click a line for every server it is on, what was found and how to fix it. The Health report lists the same, with every server named, and the ranges in its notes.

The processor figure is a few seconds averaged at the check: check again before acting on a single busy reading.

A row takes the colour of its worst check: red = a failure (services, logons, disk, memory, processor, time ...) or a
required SOE item that differs, amber = a warning, green = all clear, grey = not checked. Each cell that stands for a
check carries that check's own colour, so a green or amber cell shows inside a red row. In the SOE column *none* means
that no standard applies to the server (see *SOE standards*). Tool tips are a few words; this manual has the rest.

### Group Policy

The **Group Policy** page shows what applies on the servers shown. Top: one row per GPO - where it is linked, on how
many servers it applied and on which it did not (security filtering, a WMI filter, disabled - often deliberate, for
example a GPO meant for users); double-click for every server's status and the GPO's version there (a version that
differs means some servers have not refreshed). Bottom: one row per server - domain and site, the last refresh, the
policy extensions that failed, Group Policy errors and warnings, the secure channel - lit by the three checks above.
A server's details page lists its GPOs in the order they applied, each extension's last run and result, and the
errors. All of it is read from the server (the Group Policy state in the registry, the event logs,
`Test-ComputerSecureChannel`); nothing is refreshed or changed. Which GPO sets which security value - and what is
missing - is on the Security console's GPO recommendations page.

### SOE standards

An SOE standard is a list of rules, not a golden server, and the **SOE standards** page is only for composing them.
**New**, then **Add from server...** (pick from a checked server's software, services, agents, features, settings and
configuration points), **Add fleet agents** (the agents and versions most servers share), **Add by hand...** (a form:
pick the type and fill the boxes it shows - a list wherever the value must match exactly; for a registry or file rule
pick a known configuration point and type the expected value; its Help button explains every box), or tick
rows in the lower pane, **Pin from the reference server**: what one checked server has. **Show** picks the
**configuration points** it answers - the registry values and config-file lines an SOE deployment customises per
server, such as the WSUS server, the KMS host, the NTP source, the DNS suffix list, the event-forwarding collector, the
Zabbix, Splunk, NXLog and Trellix agent server addresses, SNMP contact and location, the page file and Defender
exclusions (the catalogue is `data\soe-config-points.psd1`, add your own; a point the server does not have, such as
the Zabbix file on a server without Zabbix, is left out, so the pane never reads as if the agent were there; the
"(all ...)" mode lists every point so a value can be typed) - or its installed **software** with versions, its
**agents**, **features**, **services** or **settings**. **Add to the standard (ticked)** turns each row into a rule: a
point becomes "every server must have this value" (wildcards and `re:<regex>` allowed), a product or agent ">= this
version", a service its start type and state. Nothing is ever executed on a server for this: the probe collector only
reads registry values and lines of files. Every addition, edit or removal is saved to `soe\<name>.json` at once.

Item types: software (name pattern + version rule), service (must run, start type), agent, feature, setting (a
Settings key with its expected value), registry and file (a configuration point with its expected value) and
forbidden (a product that must not be present).

The comparison runs with **Check health**, not from the SOE page: each server is held to the standard named on its
own line in the group file (`srv-web01.corp.local; soe: Web tier`), else the group's `# soe: <name>` line, else
`soe\default.json`. **Assign SOE standard...** (Health checks toolbar; ticked servers come pre-selected) and
**Assign to servers...** (SOE page) set it from a list and write the `; soe:` entry onto the server's line for you,
so the assignment persists and travels with the server list. Check
H-SOE-01 and the SOE column
show the result, the server's details page lists every rule with expected and actual value, and the Health report
carries the comparison for every server shown. The SOE page tells you which groups use the selected standard.

## Security console

![The Security console, Servers page](images/screen-security-servers.png)

*The Security console, Servers page: lights, counts, pass rate and tailoring per server, with the compliance
dashboard below.*

The checks are modelled on one release of the ISM, and the console says which: its banner reads "modelled on the
ISM of December 2026" on every page, the Security profile page adds the catalogue behind it, and every server page,
control page and security report carries it as a fact. The release comes from `data\ism-catalogue.psd1`; a newer ISM
means a new catalogue and code updates for the checks it adds or changes.

**AUDIT** runs the Status, Inventory, Agents, Settings, SecurityPolicy (`auditpol /get /category:* /r` and
`secedit /export`, both read-only, both needing an administrator) and Group Policy collectors - and, on a domain controller, the Directory collector, and on every server the Roles collector (SQL Server, Certificate Services, DNS Server) - and evaluates 187 checks, 186 of them in the ASD Essentials view (one belongs to the Essential Eight view alone):

* 89 expected values from `data\security-settings.psd1`: audit policy subcategories, account policy, security
  options, user rights, operating-system hardening, platform protection, PowerShell logging, removable media,
  event-log sizes, remote access (RDP, WinRM, TLS, LLMNR, NetBIOS). Each entry names the key, the operator, the
  expected value, the ISM control, the Essential Eight maturity level (shown in the Essential Eight view), the severity and the fix. A setting that
  nothing configures is judged by what Windows does then, and the row says what that is: `PS.ModuleLogging not
  configured - Windows default: off; expected 1`. Where the default is a state the check fails when it is set
  outright, the row is a Fail (module logging and transcription off, LLMNR on, TLS 1.0 on). Where the default meets
  the expectation only in part, or is not documented for certain, it is a Warn (script block logging: only the blocks
  Windows thinks suspicious are logged). Each setting is judged by itself: script block logging being on says
  nothing about module logging.
* 98 checks in code: 37 for domain controllers and the domain and 15 for database servers, certification authorities and DNS servers (their own sections below). The other 46: application control (AppLocker / WDAC) and its logging, antivirus and EDR agents, the firewall
  profiles, LAPS, local Administrators membership, the built-in Administrator account, the local users and groups
  (eight checks, below), services on plain domain accounts, event forwarding, the time service, OS support and
  release, Internet Explorer 11, the patch timeframes and their verification (*Patch timeframes* below), the record of Find hosts (SEC-AST-01, in the Networks chapter), the cryptography and radio
  checks for SECRET and above, Windows activation and Remote Desktop licensing, and seven controls that cannot be
  assessed from a server (SIEM, jump servers, privileged operating environments, software register, backups,
  vulnerability scanning) which stay Grey so they are not forgotten.

**Local users and groups.** The Settings collector lists every local user account and local group of a server and
the checks judge them. It reads them through ADSI (the WinNT provider): plain .NET, no PowerShell module is loaded.
A domain controller has no local accounts, so the checks are not applicable there; a list that could not be read is
Amber with the reason, never a pass.

| Check | What it looks for | ISM |
|---|---|---|
| SEC-CRD-03 | the built-in Administrator enabled - found by identifier, so its name does not matter: a renamed one is still the built-in account. Local administration runs on an account of your own | ISM-0383 |
| SEC-ACC-01 | Guest, DefaultAccount or WDAGUtilityAccount enabled (found by identifier, so a renamed one is found too) | ISM-0383 |
| SEC-ACC-02 | an enabled account marked "password not required": it may have an empty password | ISM-0421, ISM-1557, ISM-0422 |
| SEC-ACC-03 | an enabled local administrator account not logged on for `LocalAccountInactiveDays` (45) | ISM-1648 |
| SEC-ACC-04 | any other enabled local account not logged on for that long | ISM-1404 |
| SEC-ACC-05 | enabled local accounts without administrator rights on a domain member: shared accounts, each needs an owner | ISM-0415 |
| SEC-ACC-06 | the password of any enabled local administrator account, whatever it is called, older than `LocalAdminPasswordMaxAgeDays` (365): not rotated, so not a managed one | ISM-1685 |
| SEC-ACC-07 | Backup Operators, Power Users, Hyper-V Administrators and their like with members, or open to nearly everybody; who is in Remote Desktop Users and Remote Management Users | ISM-1508, ISM-1852 |
| SEC-ACC-08 | a group member shown only as an identifier: an account that no longer exists | ISM-0430 |

SEC-CRD-03 was there before, and is stricter from 2.3: an enabled built-in Administrator is a failure whatever it is
called, where a renamed one used to pass. The ISM has default accounts changed, disabled or removed (ISM-0383), and a
rename does not change which account it is. On a domain controller the account is the domain's break glass account,
and renamed is still enough there: a domain controller has no local accounts, so the check reads it from the
directory, on the domain's PDC emulator (the other domain controllers say where it is judged). Whether LAPS is configured is SEC-CRD-01. The thresholds are on the Settings tab.
An account kept on purpose - a break glass account, every domain user in Remote Desktop Users on a session host - is recorded in the
tailoring, with its reason and review date.

**Domain controllers and the domain.** On a domain controller the Health check and the Security audit run one more
collector, **Directory**. It reads the directory on the server it runs on with what every domain controller has:
ADSI (LDAP), the registry, WMI and `dcdiag.exe`. No PowerShell module is loaded - not the ActiveDirectory one, not
any other - and nothing is written. On any other server the 47 checks read *not a domain controller*. What it
read shows on the Health tab: double-click the domain controller for the dcdiag, replication, role and service
sections of its page; the Health report has the same as tables.

* **Every domain controller** is judged on its own: its dcdiag tests, its inbound replication (as the directory
  itself records it, partner by partner and partition by partition), SYSVOL and NETLOGON, the directory's services,
  the five operations master roles as this server knows them, LDAP signing, the Print Spooler, the other roles
  installed beside the directory, certificate mapping.
* **The domain is read and judged once**, on the domain controller that holds its **PDC emulator** role: accounts,
  groups, delegation, trusts, permissions, Group Policy Preferences. On the other domain controllers those checks
  read *judged once for the domain, on ...* and name it. Check the PDC emulator of each domain to get them.
* **The forest** - the Recycle Bin, the time source, the certificate templates the certification authorities
  publish - is judged on the PDC emulator of its root domain.
* **A domain controller that refuses WinRM** (`winrm: no`) is read by its own local copy of the toolkit, like every
  other collector: the self-check and the local window run Directory there, and the results file written into the
  hub's `state\servers\` share carries these checks into the hub's consoles (see *Saved results, servers without WinRM, the self-check and the spoke*).

| Check | What it looks for | ISM |
|---|---|---|
| H-AD-01 | dcdiag on the domain controller (the System event log test left out): every test passes. The three event log tests are Amber, the others Red | - |
| H-AD-02 | every inbound replication link: failures in a row, hours since the last success (`DirectoryReplicationMaxHours`, 24) | - |
| H-AD-03 | SYSVOL and NETLOGON shared, SYSVOL ready, DFS Replication normal; still on FRS is Amber | - |
| H-AD-04 | NTDS, Netlogon and the Kerberos key distribution centre running, and DNS, DFSR, W32Time, ADWS where they start by themselves | - |
| H-AD-05 | each of the five operations master roles has a holder that still exists | - |
| H-AD-06 | the directory's own record of the last backup of the domain partition (`DirectoryBackupMaxDays`, 7; Red beyond the tombstone lifetime) | - |
| H-AD-07 | the RID pool: Amber from 80 % issued, Red from 95 % | - |
| H-AD-08 | the PDC emulator of the forest root takes its time from named time servers, not from its own clock | - |
| H-AD-09 | the domain functional level is Windows Server 2012 R2 or later (Protected Users needs it) | - |
| H-AD-10 | the Active Directory Recycle Bin is enabled | - |
| SEC-ADC-01 | LDAP signing required on the domain controller (channel binding is shown beside it) | ISM-1929 |
| SEC-ADC-02 | the Print Spooler disabled on the domain controller | ISM-1828 |
| SEC-ADC-03 | other server roles on the domain controller (IIS, DHCP, a certification authority, Remote Desktop ...) | ISM-1926 |
| SEC-ADC-04 | strong certificate mapping enforced | ISM-1943 |
| SEC-AD-01 | enabled accounts that need no Kerberos pre-authentication | ISM-1836 |
| SEC-AD-02 | passwords stored with reversible encryption, by the policy or on an account | ISM-1840 |
| SEC-AD-03 | enabled accounts marked "password not required" | ISM-0421, ISM-1557, ISM-0422 |
| SEC-AD-04 | accounts with a value in userPassword or unixUserPassword | ISM-1838 |
| SEC-AD-05 | accounts whose description, notes or comment mention a password (to read) | ISM-1839 |
| SEC-AD-06 | user accounts that carry a service principal name (to confirm as service accounts) | ISM-1832, ISM-1932 |
| SEC-AD-07 | such accounts not set for AES | ISM-2010 |
| SEC-AD-08 | a service principal name registered on two accounts | ISM-1834 |
| SEC-AD-09 | user accounts trusted for unconstrained delegation (Red when one has no service principal name) | ISM-1843 |
| SEC-AD-10 | computers besides the domain controllers trusted for unconstrained delegation | ISM-1935 |
| SEC-AD-11 | computers besides the domain controllers trusted for delegation to services | ISM-1844 |
| SEC-AD-12 | accounts with a SID history | ISM-1936, ISM-1937 |
| SEC-AD-13 | how many enabled accounts are in Domain Admins, Enterprise Admins, Schema Admins and Administrators, members of members included (`DomainAdminsMax`, 5) | ISM-1939 |
| SEC-AD-14 | service accounts among them | ISM-1940 |
| SEC-AD-15 | computer accounts in a privileged group; the Domain Computers group nested in one | ISM-1941, ISM-1942 |
| SEC-AD-16 | privileged accounts not in Protected Users (the built-in Administrator, the break glass account, is left out) | ISM-1620 |
| SEC-AD-17 | privileged accounts that may be delegated | ISM-1835 |
| SEC-AD-18 | privileged accounts not logged on for `DomainAccountInactiveDays` (45) | ISM-1648 |
| SEC-AD-19 | any other enabled account not logged on for that long | ISM-1404 |
| SEC-AD-20 | disabled accounts that are still members of groups | ISM-1845 |
| SEC-AD-21 | user accounts, Everyone or Anonymous Logon in Pre-Windows 2000 Compatible Access | ISM-1846 |
| SEC-AD-22 | ms-DS-MachineAccountQuota above 0: every account may add computers | ISM-1841 |
| SEC-AD-23 | a trust to another forest without SID filtering | ISM-1931 |
| SEC-AD-24 | the KRBTGT password older than `KrbtgtPasswordMaxAgeDays` (180) | ISM-1847 |
| SEC-AD-25 | the domain's built-in Administrator password older than `LocalAdminPasswordMaxAgeDays` (365); Amber when the account is disabled | ISM-1953 |
| SEC-AD-26 | enabled computer accounts whose password is older than `ComputerPasswordMaxAgeDays` (30) | ISM-1955 |
| SEC-AD-27 | who may replicate the directory's secrets (DCSync) besides the domain controllers and the administrators' groups; Red for an account with a service principal name | ISM-1934, ISM-1933 |
| SEC-AD-28 | write permissions of the Domain Computers group on the domain, its organisational units, Builtin and AdminSDHolder | ISM-1938 |
| SEC-AD-29 | a password (cpassword) in a Group Policy Preferences file in SYSVOL | ISM-1829, ISM-1930 |
| SEC-AD-30 | a published certificate template that lets any account name the subject of a logon certificate, without approval | ISM-1945, ISM-1948 |
| SEC-AD-31 | a certificate template that Everyone, Authenticated Users, Domain Users or Domain Computers may change | ISM-1946 |
| SEC-AD-32 | the published certificate templates whose certificates are good for logon (client authentication, smart card logon, any purpose): a list to go through, Amber | ISM-1947 |
| SEC-AD-33 | the certificate templates changed in the last 90 days: the ones to review, Amber | ISM-2131 |

What to know before relying on them:

* **Rights.** dcdiag and the registry need an administrator of the domain controller. The directory reads work for
  any account that can read the domain, replication and the backup stamp included.
* **dcdiag over WinRM.** Two of its tests reach the operations masters. From a WinRM session that can fail for want
  of a second hop; the check then says so, and the local copy on the server settles it. Every other read stays on
  the server it runs on.
* **Time and size.** dcdiag takes about a minute. The domain may be any size: each sweep asks the domain controller
  for the objects that match - the accounts without pre-authentication, not every account - and reads at most
  `DirectoryMaxObjects` (20,000) of those. A sweep that stops there judges what it read and says so (*there may be
  more*); with nothing found up to there it is Amber, not a pass. One sweep, for duplicate service principal names,
  reads every object that has one, and every computer account does: in a domain of more than 20,000 computer
  accounts raise the setting. The collector allows itself four minutes and marks what it did not reach as not read -
  Amber, never a pass.
* **Your security monitoring** may report the sweeps as directory enumeration: every user, every service principal
  name, the permissions of the domain. They come from the domain controller itself, under the operator's account.
* **The last logon** the directory keeps is exact to within two weeks, so 45 days means 45 to 59.
* **Not judged:** what cannot be read from a server - dedicated administrator accounts (ISM-1827), least privilege
  (ISM-1833), who may log on to a domain controller and how its backups are kept (ISM-1927, ISM-1928). The
  certification authority's own flags and web enrolment (ISM-1944, ISM-2130) are read on the authority itself: see
  *Database servers and certification authorities* below. Where the ISM asks for a review
  every so many months (ISM-1843, ISM-1934, ISM-1937, ISM-2131) the check gives the list to review, not proof
  that it was reviewed.
* **A server in another language:** dcdiag's text is translated, so H-AD-01 reads *not understood* there (Amber).
  Everything else is read as numbers and names.

**Database servers, certification authorities and DNS servers.** Every Health check and every Security audit runs
one more collector on every server, **Roles**. It looks for three roles and reads each from the server itself: the
registry, the services, the access lists of folders, the Application log, the certificate store, the web server's
configuration file, and on a DNS server its own DnsServer commands. Nothing is written, no module is loaded, **no
connection is made to a database instance** and no name is looked up. A server with none of the roles answers at
once and its 21 checks read *not applicable*. A server that refuses WinRM is read by its own local copy, like every
other collector.

| Check | What it looks for | ISM |
|---|---|---|
| H-SQL-01 | each instance's engine running, and its Agent where it starts by itself; a service set to Disabled is left alone | - |
| H-SQL-02 | the instance's errors in the Application log within `EventWindowHours`; Red for damaged pages (errors 823, 824, 825) | - |
| H-SQL-03 | a database backup on record in the Application log within `SqlBackupMaxDays` (7); Red when a backup failed | - |
| SEC-SQL-01 | the engine and Agent run as accounts of their own: not LocalSystem, not a member of the local Administrators group | ISM-1249, ISM-1250 |
| SEC-SQL-02 | how each instance listens: Named Pipes on, or the SQL Server Browser running beside a lone default instance, is Amber | ISM-1247 |
| SEC-SQL-03 | Force Encryption on, with a certificate of the server's own that is valid, SHA-2 and at least 2048 bits | ISM-1277 |
| SEC-SQL-04 | the data, log and backup folders are closed to Everyone, Authenticated Users, Users and Domain Users | ISM-1256 |
| SEC-SQL-05 | no Web Server (IIS) role on a server that holds an instance | ISM-1269 |
| SEC-SQL-06 | Windows logons only; in mixed mode the check says that `sa` and the SQL logins are not read | ISM-1260 |
| SEC-SQL-07 | logon auditing: failed and successful; the default (failed only) is Amber, none is a failure | ISM-1537 |
| H-CA-01 | Certificate Services is running | - |
| H-CA-02 | the next revocation list is not overdue (and the next delta list, where delta lists are published) | - |
| H-CA-03 | the authority's own certificate: Amber from six times `CertExpiryDays` (180 days) before its end | - |
| SEC-CA-01 | `EDITF_ATTRIBUTESUBJECTALTNAME2` is not set on the authority | ISM-1944 |
| SEC-CA-02 | the authority's key is not held by one of Windows' own software providers | ISM-1957 |
| SEC-CA-03 | web enrolment is absent, or demands HTTPS with Extended Protection required | ISM-2130 |
| SEC-CA-04 | the authority's audit filter covers every kind of event, and the audit policy passes them on | ISM-2132 |
| SEC-CA-05 | who may manage the authority or issue and manage its certificates, besides the administrators | ISM-1508 |
| SEC-CA-06 | requests must come encrypted (`IF_ENFORCEENCRYPTICERTREQUEST`) | ISM-1246 |
| SEC-DNS-01 | the forward lookup zones the DNS server is the primary of are signed with DNSSEC; Amber while one is not | ISM-2231 |
| SEC-DNS-02 | a DNS server that resolves for others (recursion on) validates with DNSSEC: it holds an active trust anchor of the root zone | ISM-2232 |

What to know before relying on them:

* **Inside the instance is not read.** Who is a sysadmin, whether `sa` is disabled or renamed, what the logins'
  passwords are, which features are switched on, what the server audit covers, when each database was last backed
  up or checked: all of that needs a logon to the instance, and the toolkit makes none. The checks say so where it
  matters (SEC-SQL-06, SEC-SQL-07).
* **Backups are read from the Application log**, where SQL Server records each one (and each failure). An instance
  told not to log them (trace flag 3226), or a log that reaches back less than the days asked for, shows *no backup
  on record* - the check then says how far back the log reaches.
* **The key of a certification authority.** SEC-CA-02 fails on Windows' own software providers and names any other;
  that the other one is your hardware security module's is yours to confirm.
* **Certificate Services is read as its configuration is documented.** No certification authority was at hand when
  these checks were written: try them on yours, and compare what the server's page shows with the Certification
  Authority console.
* **Which zone is a principal domain is yours to say.** The ISM asks for the zones of an organisation's principal
  domains to be signed. SEC-DNS-01 lists the forward lookup zones the server is the primary of - not the reverse
  zones, not the `_msdcs` zone of a forest, not the zone of the trust anchors - and whether each is signed. A zone
  that is not a principal domain is recorded in the tailoring.
* **A DNS server that resolves for others.** SEC-DNS-02 is not applicable where recursion is off. It passes with an
  active trust anchor of the root zone. It is Amber where the server validates only below another zone, where its
  DNSSEC setting is off, and where it validates nothing itself and passes what it does not know to forwarders:
  whether those validate is not judged. It fails where recursion is on, nothing is validated and there is no
  forwarder. That a name whose validation fails is refused (ISM-2233) is not judged: no name is looked up.
* **A result saved before version 2.5** has no reading of the DNS server role: the two checks are Amber, *not
  read*, until the server is checked again.
* **Not judged:** whether an instance that only programs on the server itself use listens on the network at all
  (ISM-1272; the server's page shows where each instance listens), the network segment a database server sits in
  (ISM-1270, ISM-1271), development and production
  kept apart (ISM-1273, ISM-1274), the classification of a database's contents (ISM-0393), a database register
  (ISM-1243) and how software talks to a database (ISM-1275, ISM-1276, ISM-1278, ISM-1536).
* The grid has no column for a role. Double-click the server on the Health tab: the page lists its instances, their
  services, folders, errors and backups, its certification authority, or its DNS server with its zones; the Health
  report has a table for each role.

**Patch timeframes.** Five checks judge the cumulative updates of the operating system, by the build the status
check read from the server:

| Check | What it looks for | ISM |
|---|---|---|
| SEC-PAT-01 | the oldest cumulative update the server lacks has been out for no longer than two weeks, seven days on an internet-facing server | ISM-2190, ISM-2189 |
| SEC-PAT-02 | Essential Eight view only: one month, two weeks on an internet-facing server - the timeframes the ISM held until its December 2026 release | ISM-1695, ISM-1694 (rescinded) |
| SEC-PAT-03 | every update the server lacks, by what the vendor says of it: seven days where a vulnerability it fixes is rated critical, 48 hours where one is reported as exploited; 48 hours and 24 hours on an internet-facing server | ISM-2188, ISM-2186, ISM-2187, ISM-2185 |
| SEC-PAT-04 | the newest update the server has is verified: a status check read a build at or above the one the update brings. Amber while Windows servicing waits for a restart and the server is behind | ISM-2195 |
| SEC-PAT-05 | that update was read in effect within its own timeframe | ISM-2198 |

What to know before relying on them:

* **The time is counted from the day of release**, from the end of that day in the vendor's time (08:00 UTC of the
  next day): a server is not failed for hours it may not have had.
* **Which updates are known.** Two places name them. `patches\update-ratings.json` is written by the Download
  Toolkit on the internet side (*What Microsoft says of the update* in `companion\README.md`) and carried across
  with the update files: every cumulative update of the last months for a build, the day it was released, the build
  number it brings, and how many of the vulnerabilities it fixes Microsoft rates critical or reports as exploited.
  `data\product-patches.psd1` holds one entry per build, kept by hand; an update both name is taken from the
  carried file. A build neither names is *not assessable*, and the row says which place had nothing.
* **Without the vendor's rating** SEC-PAT-03 judges nothing and says so. An entry of `data\product-patches.psd1`
  can carry the rating by hand (`Critical`, `Exploited`, `Rated`).
* **The temporary mitigation** the ISM asks for where an update cannot go on in time is not judged, and an
  organisation's own assessment of a vulnerability is not read.
* **The record of the status checks.** Every status check notes, for each update known for the server's build,
  whether it read the update in effect or missing. The first check that read it in effect, and the last one before
  it that read it missing, stay with the server's saved results. SEC-PAT-05 passes when a status check read the
  update in effect within its timeframe, and fails only when a status check after the timeframe still read it
  missing. Where the checks on record cannot tell, the row says so: *not assessable* when no check before the
  first that read it in effect is on record, Amber when the timeframe ended between two checks. An update that
  was in effect before the first status check of version 2.5 has no earlier check on record. A reboot sent from
  the tool leaves the record as it is: the status check after the reboot goes on from it.
* **Where to see it.** The page of a server on the O/S Patching tab lists the cumulative updates known for its
  build: in effect or missing, what the vendor says of each, the first status check that read it in effect and the
  last that read it missing. The Security report has the table *Operating system updates*: every update of the
  builds its servers run, with how many servers have it and how many lack it.
* **Other products** - SQL Server, Exchange, third-party software - are not judged against a timeframe: the toolkit
  holds no day of release and no rating for their updates.

The **Security profile** page sets the classification (Non-classified, OFFICIAL, OFFICIAL: Sensitive, PROTECTED, SECRET, TOP SECRET;
it decides which ISM controls apply, the rest go Grey), the framework the console shows (ASD Essentials, or the
Essential Eight with its maturity target - see *ASD Essentials and the Essential Eight* below) and which servers face the internet (the application control check for internet-facing servers, the shorter patch timeframes): a tick per server, saved onto the server's line in its group file as `; class: internet-facing`. A server unticked there that its group file marks with `# class: internet-facing` gets `; class: member`; the Class column on the Servers page shows what is in force.

**Tailoring (risk decisions)** records exceptions the way OpenSCAP tailoring does: a rule names the check, the scope
(all, `group:<name>` or `server:<name>`), the action (**disable** = risk accepted, the row goes Grey with the reason;
**downgrade** = a Red becomes Amber; **threshold** = another expected value), the reason, who decided, the date and a
review date. A rule past its review date - or without a readable one - shows Amber with "REVIEW OVERDUE", and an overdue threshold no longer relaxes the check. When several rules match, the most specific scope wins (server, then group, then all). The file is `security\tailoring.json`.

![The Tailoring page](images/screen-security-tailoring.png)

*Tailoring (risk decisions): the rules in force, each with its scope, its reason, who decided and the review date.
**Add rule...** records a new one.*

Tailoring is visible where the results are: the **Servers** page has a **Tailoring** column ("2 accepted, 1 threshold; 1 review overdue"), and **Server config** with **Include tailoring** ticked (the default) names the rule in force in each cell ("[accepted]", "[threshold 10]"), shows tailored expected values, and counts servers that differ only by tailoring as different.

| Light | Meaning |
|---|---|
| Red | a failed High-severity control; in the Essential Eight view also a failure inside the maturity target (ML at or below it) |
| Amber | any other failure, every warning (including "not collected" with the reason), a downgraded Red, an overdue acceptance, a check that could not run |
| Green | pass |
| Grey | not applicable at this classification or for this server type, not assessable from the server, risk accepted |

The **pass rate** of a server is Green of (Red + Amber + Green): Grey rows are left out, and a value that could not
be read counts against it. The compliance figures under the grid count differently (see *Compliance dashboard and executive summary*): there
a risk-accepted control counts as compliant and an unread one is left out.

Seven pages, six in the Essential Eight view: **Servers** (one row per server with lights, counts, the pass rate and the top red controls; double-click for
every check with its evidence, the ISM wording and the fix; the compliance dashboard below it), **ASD Essentials** (the domains, the actions, their evidence and their ratings - below), **Controls** (one row per check across the servers
shown: how many of them are red, amber, green and grey for it, and in the last column the servers behind the Red and the Amber count; the row is coloured by the worst of them, so a red row names its red servers and an amber row its amber ones, and only a row that has both says which is which - "srv-a, srv-b; amber: srv-c"), **Server config** (one row per setting, one column per ticked server, every cell coloured by its verdict; tick the servers to compare, "Differences only" keeps the rows that differ, "Include tailoring" adds the risk decisions to the comparison), **GPO recommendations** (below), **Tailoring** and **Security profile** (classification, framework, the internet-facing tick per server, and the ASD Essentials domains of the servers). The report carries every page as a table - by server, by control, in the ASD Essentials view the actions with their ratings, the settings, the GPO recommendations, the tailoring rules in force - with the operating system updates as one more, and the profile in its notes.

![The Controls page](images/screen-security-controls.png)

*Controls: one row per check across the servers shown, with its ISM control, its ASD Essentials action (in the
Essential Eight view its maturity level), severity, the number of servers per light, and the servers that are red
or amber.*

![The Server config page](images/screen-security-server-config.png)

*Server config: one row per setting, one column per ticked server, every cell coloured by its verdict.*

### ASD Essentials and the Essential Eight

The console shows one framework at a time, and **Framework** on the Security profile page says which. The checks,
the ISM controls they cite and the tailoring are the same in both: the framework decides how the results are
summed up.

**ASD Essentials** is the view the console starts in. ASD Essentials for enterprise IT (October 2026,
`data\asd-essentials.psd1`) sets out 28 principles with 58 actions, and eight domains that the assets and
capabilities of an organisation fall into. Every action is rated in every domain it applies to - not assessed,
not effective, partially effective, fully effective - and the ratings roll up to a rating per principle and a
percentage per domain. The toolkit places the servers in their domains, lays out the evidence, rates the actions
its own checks cover, and keeps the record of the ratings an assessor gives.

* **Domains.** A server belongs to one or more of five technical domains: Boundary services, Identity services,
  Critical processes and services, Privileged environments, Business systems. The toolkit places each server by
  what the audit shows of it (`data\essentials-domains.psd1`): a domain controller, a certification authority or
  a federation server is an identity service; a server marked internet-facing, a Web Application Proxy or a
  Remote Desktop Gateway a boundary service; an update server, a virtualisation host, a backup or management
  server and the computer the toolkit runs on a privileged environment. A server no rule places is in Business
  systems, once its inventory has been read. No rule names Critical processes and services: which servers carry
  the organisation's primary outcomes is the organisation's call.
* **Tuning the domains.** The box **ASD Essentials domains** on the **Security profile** page lists every server
  with its domains and what placed it there. **Set domains (ticked)** works on the ticked servers - a
  double-click on one - and **Set for group...** on every server of a group file. The window has three choices:
  *Automatic*, *In these domains* and *In no technical domain*; for servers, *In these domains* starts from
  where they are now. What is set for a server stands in place of the rules and is kept on its group-file line
  (`; essentials: identity, privileged`, or `; essentials: none`). What is set for a group is added to what the
  audit shows of each of its servers and is kept as a directive of the file (`# essentials: critical`;
  `# essentials: none` leaves its servers in no technical domain). The two capability domains, Governance and
  culture and Visibility and response, apply across the others and take in every server. User devices holds
  workstations, which the toolkit does not manage: its actions can be rated, without evidence from here.
* **The page.** Above, the domains: the priority phase ASD gives each, its servers, how many of its principles
  stand at each rating, how many of the principles not yet assessed hold a rated action (**Part rated**), its
  percentage, how many of its actions are rated, and what the audit itself found, with the number of actions
  that have a statement in evidence. Below, the actions of the domain picked: where the action's principle
  stands (**Principle rating**), what the action asks, the ISM controls behind it, the evidence, what the audit
  makes of it (**Audit**), the statements of *fully effective* it holds in evidence (**In evidence**), and the
  rating in force with who gave it and when. A double-click on an action opens its page: what ASD asks, the
  rating in force and what the audit's own rests on, the statements in evidence per domain, the checks that
  count for it with their results on the servers of the domain and the indicator each speaks to, what the
  toolkit itself puts in place, ASD's indicators of good practice, and the controls ASD's guide names.
* **Evidence.** The result of a check counts for an action where `data\essentials-evidence.psd1` says so. Two
  things must hold: ASD's *Assessment evidence guide* names a control the check cites as a potential evidence
  source for the action - or a control of today's ISM stands where a rescinded one the guide names stood - and
  what the check reads on a server says something about the action. The cell counts over the audited servers of
  the domain: *12 met, 3 not met, 1 by tailoring, 2 not read - 4 check(s), 6 server(s)*. Many actions have no
  server evidence: they are about governance, people and process. Results from servers do not by themselves show
  that an action is effective across a domain.
* **ISM controls.** ASD's *Assessment evidence guide* names ISM controls for every action as potential evidence
  sources, and says of its list that it "is not intended to define the controls required to meet the intent of
  the actions". The ISM of December 2026 marks no control for ASD Essentials, as earlier releases marked the
  Essential Eight maturity levels. The column says how many of the controls the guide names for the action a
  check of the toolkit cites, and which: *3 of 5 cited: ISM-0383 ISM-1648 ISM-1260*. The action's page lists
  every control the guide names with the checks that cite it, and the assessment report the checks behind each
  action.
* **The toolkit itself.** Using the toolkit does part of what some actions ask, and it keeps records an assessor
  can read. For ten actions the Evidence cell says so after *toolkit:*, and the action's page under **The
  toolkit itself** - what the toolkit does, what is on record now, and what that leaves open: IT.IDE-01.1 (Find
  hosts: the hosts found, compared with the server lists), IT.IDE-01.2 (the server lists and the inventory on
  record), IT.PRO-04.1 (the expected values of the audit as a written baseline, with the tailoring rules),
  IT.PRO-04.3 (each security audit, with its date), IT.PRO-05.3 (the change log), IT.PRO-06.1 (the status checks,
  and the vendor's ratings carried across), IT.PRO-06.2 (the installs recorded), IT.PRO-06.3 (an update read in
  effect after its install), IT.PRO-13.3 (the scripts and tasks audit, which flags a password in clear) and
  IT.PRO-16.1 (the signature and the SHA-256 of every update file and installer). The list is the Toolkit table
  of `data\essentials-evidence.psd1`. It is evidence for whoever rates the action: no ISM control stands behind
  it, the audit's own rating never counts it, and a domain without a server of the toolkit shows none.
* **The audit's rating.** For eight actions the checks read what the action is about, and the audit gives a
  rating by itself, per domain, over the audited servers of the domain: IT.PRO-04.2 (configuration baselines
  deployed), IT.PRO-05.3 (administrative actions recorded), IT.PRO-06.2 (patches within their timeframes),
  IT.PRO-07.1 (only authorised software runs), IT.PRO-12.3 (minimum access and privileges), IT.PRO-13.1 (default
  and unused accounts), IT.PRO-13.5 (legacy authentication protocols) and IT.PRO-13.6 (unique credentials). It
  goes by ASD's indicators of good practice, and `data\essentials-evidence.psd1` says which statement a check
  speaks to. A *not effective* statement is taken to apply when results of its checks are short and none is met;
  a *partially effective* one when a result is short and no *not effective* statement accounts for it. A result
  accepted by tailoring counts as met, and so does an update that is not installed yet and still inside its
  timeframe. Where nothing is short the audit gives no rating and says *no gap found*. It **never rates an
  action fully effective**: its checks read part of what an action asks, and the action's page says what is left
  to the assessor. Every other action is the assessor's to rate.
* **Statements in evidence.** Some of ASD's statements of *fully effective* say what a check reads. Such a
  statement is in evidence for a domain when every result of the checks that speak to it is met on the audited
  servers of the domain: none short, none unread, none left unjudged. A result accepted by tailoring counts as
  met, and the action's page says so. The cell reads *FE-1* - the first of the action's statements - in green,
  or *FE-1 (11 of 12 servers)* where not every server of the domain is audited. Seven actions have such a
  statement: IT.DET-02.1 (FE-1: the time source of the logs), IT.PRO-04.2 (FE-1 to FE-3: the hardening values
  of the audit - the baseline applied, a technical assessment of it and the figures of its coverage),
  IT.PRO-05.3 (FE-1: audit logging of administrative actions), IT.PRO-07.1 (FE-1: execution restricted to
  authorised software), IT.PRO-13.1 (FE-2: default accounts), IT.PRO-13.5 (FE-1: legacy authentication
  protocols) and IT.PRO-13.6 (FE-1: unique credentials of local administrators).
  `data\essentials-evidence.psd1` names the statements with `Fe`. A statement in evidence is evidence for
  whoever rates the action and never a rating: the rating in force and the chart stay as they are, and the
  action's other statements are the assessor's to establish. A statement that asks for more than a result shows
  has no `Fe`: one audit does not show the timeframes of patching (IT.PRO-06.2) consistently met.
* **Rate action...** records the assessor's rating of the action picked, for its domain: the rating, its
  **Evidence** (the documents, systems and people looked at), its **Reason** - for a rating below fully
  effective, the gaps found - the name and the date. The window's *On record* line says what the audit and the
  toolkit hold for the action. ASD's *Assessment process guide* has a rating recorded "together with the
  evidence relied on and, for any action rated below fully effective, the specific gaps identified". A rating of
  partially or fully effective needs its evidence, and a rating of not effective or partially effective its
  reason. *Not effective* needs no evidence, as there may be none to name: where nothing is on record for the
  action in the domain, picking it writes the reason *No evidence exists.*, there to be changed. *Not assessed*
  needs neither. Where a statement of *fully effective* is in evidence for the action in the domain, the window
  names it on the line *In evidence*, and picking *partially effective* or *fully effective* writes it into an
  empty Evidence box, there to be added to; a rating that needs no evidence takes it back unless it was
  changed. Where something is missing, **OK** shows the box in colour and says what it lacks. A rating an
  assessor recorded stands in place of the audit's. Where the audit has rated the action and no rating is on
  record, the window opens on the audit's rating and its reason, with the audit as the evidence, to confirm or
  to change. **Remove rating** takes a record away, and the audit's own is in force again. The record is
  `security\essentials-ratings.json`.
* **Run survey...** walks through the actions an assessor rates, one question at a time: those of the domain
  picked above, or of every domain. A question is an action with a domain that has no rating in force, or that
  holds an answer an assessor recorded - in an earlier run, or with Rate action.... The survey opens on the first
  question still to answer, where the last run left off. The list at the head of the page names the question
  and pulls up any other: one answered before says so - *(answered)*, or *(answered for 2 of 6 domains)* - and
  opens on the answer on record, to be adjusted. A page names the action and what it asks, the ISM controls ASD
  names for it as potential evidence sources, and for each of its domains the servers, what the audit and the
  toolkit hold (*On record*), what the audit found, the statements in evidence and the rating in force. Beside each
  rating stand ASD's indicators of good practice for it, as examples of what fully, partially and not effective
  look like for this action. The answer is a rating with its evidence and its reason, by the rules of the rating
  window: *not effective* needs no evidence, and where nothing is on record for the domains the answer goes to,
  ticking it writes the reason *No evidence exists.* A rating that needs its evidence opens the empty Evidence
  box on the statements in evidence for the domain of the answer - for every domain at once, on those the
  domains with servers hold in common, with the domains named. With **Same answer for every domain** the answer
  goes to every domain of the action without an answer and, where an answer on record is pulled up, to every
  domain that holds the same one. A domain that holds another answer keeps it - the column *Takes the answer*
  says which domains the answer goes to - so no answer is replaced unseen. Without the switch
  the answer goes to the domain picked under **Answer for** - picking a domain shows the answer it holds - and
  the question comes again for the next domain still open with the answer still on the page, to change where
  that domain differs: by ASD's guide "the same action may receive different ratings across domains because the
  assets and risk context differ". A domain the audit alone has rated is never changed by the survey;
  Rate action... confirms or changes it. **Save and next** records the answer at once - in place of the answer
  the domain held, under the name and the date on the page - so a run can stop at any question and be taken up
  again later; where the answer lacks something, nothing is recorded and the box that is missing shows in
  colour. **Skip** leaves the action as it is, and **Back** shows the question before with its answer. The list
  of domains gives each rating in force with its day and who gave it.
* **The roll-up** follows ASD's rules, over the ratings in force. A principle takes the lowest rating among its
  actions in the domain: one action rated not effective makes the principle not effective; otherwise a principle
  with an action not yet assessed is not assessed. A domain's percentage is the sum of its principles' scores -
  not effective 0, partially effective 0.5, fully effective 1 - over the principles that apply to it, rounded
  down; it reads N/A while no principle of the domain is assessed. A domain in which one action is not effective
  and nothing else is assessed therefore reads 0%. An action rated partially effective shows in its principle
  only once every action of the principle is rated. Until then the principle is not assessed and *Part rated*
  counts it; the action's row says how far the principle has got (*Not assessed (1 of 3 rated)*), and the lower
  bar of the domain in the chart shows the action.
* **Assessment report...** writes `reports\Security-Essentials-<date>.html`, laid out for A4 landscape: the summary
  by priority phase and domain with its chart, then every domain with its principles, actions, ratings, the
  evidence given with each rating, reasons, the evidence on record and the statements in evidence, the actions
  the audit rates with what is left to the assessor, the statements of *fully effective* the checks speak to
  with the domains each is in evidence in, the checks and ISM controls behind the evidence, what the toolkit
  itself puts in place, the servers with their domains and what placed them, and how the figures are worked
  out.
* **Elsewhere in the console.** The Controls page names the action each check counts for (*Essentials action*).
  The first chart of the dashboard draws two bars for each domain - its principles by rating and, thinner, its
  actions by rating - and its table says where the servers of each group belong (*Identity 2, Business 5, not
  read yet 3*).

While the console works out the checks of three or more audited servers - the first time it is opened after the
saved results were read, after an audit, after a change to the profile, the tailoring or a data file - a box in
front of the window counts the servers off. What was worked out for a server is kept until something it was made
from changes: an audit of that server, the profile, the tailoring, a data file, a group file. A rating, a
report, a window closed with Cancel and the other consoles leave it alone.

**Essential Eight.** The ISM of December 2026 marks no Essential Eight maturity levels and has rescinded some of
the controls that carried them. The Essential Eight view keeps the levels as the ISM of September 2026 marked them
(`data\essential-eight.psd1`). In it the Controls page shows the maturity level of each check (**ML**), the
**maturity target** of the Security profile is in force - a failed check at or below it is Red - the first chart of
the dashboard is the Essential Eight donut, and SEC-PAT-02 judges the Essential Eight patch timeframes. The page
ASD Essentials and the box of the domains on the Security profile page are not shown.

### What the classification changes

![The Security profile page](images/screen-security-profile.png)

*Security profile: the classification of the network, the framework, the internet-facing tick per server, and the
ASD Essentials domains each server is placed in.*

The classification on the **Security profile** page decides which controls apply: every check cites ISM controls, and a
check whose controls the ISM does not ask for at that classification is grey ("not applicable"). Most of the 187 checks
apply from Non-classified upwards; the ones the ISM asks for on **SECRET** and **TOP SECRET** systems only come into force
there and are grey below:

| Check | SECRET | TOP SECRET |
|---|---|---|
| Minimum password length (single-factor) | 17 characters (ISM-1557) | 20 characters (ISM-0422); 15 below SECRET |
| Diffie-Hellman server minimum key length | 3072 bits (ISM-1759) | 3072 bits |
| Machine certificates' RSA keys | at least 3072 bits (ISM-1765) | at least 3072 bits |
| TLS cipher suites | SHA-256 or stronger, no NULL, RC4 or 3DES (ISM-1767) | AES-256 with SHA-384 only (ISM-1770, ISM-1768) |
| TLS elliptic curves | NIST P-256, P-384 or P-521 only (ISM-1761, ISM-1763) | NIST P-384 or P-521 only (ISM-1762, ISM-1764) |
| Wi-Fi or Bluetooth radio on the server | none (ISM-0225, ISM-0829) | none |

Their readings come from the Settings collector (`TLS.CipherSuites`, `TLS.EccCurves`, `TLS.DH.ServerMinKeyBitLength`,
`Certs.RsaMinBits`, `Wireless.*`, `Bluetooth.Devices`), so AUDIT reads them on every server; only the verdicts change
with the classification. The GPO recommendations page knows how each is set with Group Policy. The remaining
classification-specific ISM controls (cabling, facilities, media, personnel, cross-domain solutions) cannot be read from
a server and are not checks.

### Compliance dashboard and executive summary

Below the server grid on the **Servers** page, behind a divider you can drag, the dashboard shows how compliant the
servers shown are (the Group picker sets which), as two charts and a table. The first chart is the framework's:
in the ASD Essentials view the principles of each domain by rating, in the Essential Eight view a
donut of the controls at maturity level 1 up to the target on the Security profile. The second is **ISM**: every
control that applies at the network's classification. The table has the ISM figure for every group, and beside it
the domains of the group's servers or its Essential Eight figure (double-click a group to show it).

Every audited check of every server counts once, with tailoring taken into account:

| Counts as | When |
|---|---|
| Compliant (green) | the check passed |
| Compliant by tailoring (blue) | a recorded risk decision accepts the failure, or the check passed only against a tailored threshold |
| Not compliant (red) | the check failed or warned - also when the risk acceptance or threshold behind it is past its review date, and when a rule only downgrades it |
| Left out | not applicable at this classification or for this server, not assessable from a server (backups, SIEM ...), or the value could not be read (counted separately as "not read") |

The percentage is (compliant + compliant by tailoring) / everything counted, rounded down - 100% means every counted
control is met. **Executive summary report...** writes `reports\Security-Summary-<date>.html`, one file for a manager
or project manager: the two charts first with the headline in plain words - in the ASD Essentials view with the table of the domains under them - a card per group with its ISM chart, in the Essential Eight view with both charts
(lowest compliance first; with more than 24 groups the rest are in the table under the cards), the main gaps (the
controls not met on the most servers), the risk decisions behind the tailoring that reach these servers (who decided,
why, the review date, and whether it is still in force), how the figures are worked out, and a line per server with
every group it is in. The charts are inside the file, so it can be mailed as it is.

To keep it as a PDF, open it in a browser, **Print** and choose **Save as PDF** (or Microsoft Print to PDF). The pages
are laid out for A4 portrait: charts, group cards and table rows are never split across pages, table headings repeat on
every page, and a heading never sits alone at the foot of a page. If the colours are missing, tick **Background
graphics** in the print settings.

Any kind of deployment reads correctly: a single server, one group (its table row, no cards - the charts at the top are
that group), many groups, servers listed in more than one group (they count in each group and once in the totals, and
a tailoring rule for any of their groups applies), servers in no group, and groups not audited yet. A report for one
group also lists the groups it shares servers with, figured on the shared servers only.

### GPO recommendations

For every Security setting that has a Group Policy answer (`data\gpo-guidance.psd1`), on every audited server, the
page works out where it stands - read from the server's Resultant Set of Policy, which needs an administrator:

| Gap | Meaning |
|---|---|
| Missing from GPO | the server does not meet it and no GPO sets it |
| Weaker in GPO | a GPO sets it, to a value that does not meet it - "Set by now" names that GPO |
| Not enforced | the server meets it, but nothing keeps it so - a GPO would stop it drifting |
| Not compliant | it is not a Group Policy setting (a Windows feature, firmware, Group Policy Preferences), or the RSoP could not be read |
| Not read | the audit could not read the value (an administrator is needed): no recommendation until it is read |

Each row names the recommended GPO (one per area: "Server Baseline - Audit Policy", "- Security Options",
"- Network Protocols", "- Remote Access", "- Logging", "- Platform Protection", ...), where the setting is in the Group
Policy Management Editor, the value, and what could break. **Check impact (ticked or all)** then looks on each server
for signs that the impact would be felt - read-only, over the last `ImpactDays` (30) of the event logs:

| Setting | The impact check looks for |
|---|---|
| SMB1 off / removed | SMB1 sessions now, the SMB1 access audit log (when auditing is on), SMB1 connections from the server |
| SMB signing required | clients connected on SMB 1 / 2 (SMB 3.x clients sign), outgoing SMB 1 / 2 connections |
| LAN Manager level, NTLM session security, Credential Guard | LM / NTLMv1 logons in the Security log |
| Anonymous access restrictions | anonymous network logons |
| WinRM Basic / unencrypted off | Basic (clear-text) logons |
| TLS 1.0 / 1.1 / SSL 3.0 off | TLS services listening (HTTPS, LDAPS, SQL Server, WinRM HTTPS, mail) |
| NetBIOS off | connections on port 139, WINS servers configured |
| PowerShell 2.0 removed / .NET 3.5 removed | PowerShell 2.0 engine starts; programs running on .NET 2.0 - 3.5 |
| LSA protection | LSA packages that are not part of Windows |
| HVCI, Credential Guard | whether virtualization based security can run at all |
| ASR rules, application control | ASR and AppLocker audit hits ("would have blocked") |
| Lockout threshold, user rights, log sizes, firewall, RDP, removable storage, LAPS | accounts failing to log on, accounts that would lose a right, free space, listening ports, RDP logons, removable drives, use of the built-in Administrator |

The first column says the outcome in words, and only that cell is coloured:

| Impact | Meaning |
|---|---|
| Impact found (red) | current use found - SMB1 clients, NTLMv1 or Basic logons, ASR / AppLocker audit hits ...; Impact details names the servers and what was found. Keep those servers out of the GPO until it is resolved |
| Check first (amber) | a check could not tell (auditing off, nothing in audit mode), found something to review, or there is no automatic check |
| No impact found (blue) | no impact check found anything it would break on any server with the gap, or the server already complies |
| No impact expected (blue) | no check is needed: the guidance expects no (or a minor) impact - Impact details says what changes |
| Not checked / Not read (grey) | press Check impact; or the audit could not read the value (an administrator is needed) |
| Enforced (green) | a GPO already sets it - shown with "Show settings already enforced". Green only ever means "in place" |

The other columns: **Now** - the value on the servers today ("not set - Windows default: ..." when nothing sets it,
accounts by name for user rights, "(GPO: name)" when a GPO sets it; one line per distinct value with how many servers
have it), **Recommended value**, **Recommended GPO**, **Gaps** (missing / weaker / not enforced on how many),
**Impact details** and **Where** (the path in the Group Policy Management Editor). The rows are in the order of the
recommended GPOs; **GPO:** shows one GPO's settings at a time. Double-click a row for every server's value, status
and the answer of each impact check. **GPO plan...** groups the gaps into the recommended GPOs, each with the servers
it can go to and the ones to keep out, under the approach: one GPO per area linked to the servers' OU, a pilot first,
servers with an impact found kept out by security filtering (and recorded as a tailoring rule) until the dependency is
gone, a GPO edit raised as a change, AUDIT again afterwards. The tool changes no GPO and no server: it recommends. The
page, the server's details page and the Security report carry the same rows.

The ISM wording comes from `data\ism-catalogue.psd1`, generated offline from the
*System security plan annex template* spreadsheet published by the Australian Cyber Security Centre. Source
material: Australian Signals Directorate, Information Security Manual, (c) Commonwealth of Australia, licensed under
Creative Commons Attribution 4.0 (<https://www.cyber.gov.au/ism>). The file's `Release` names the ISM release it was
generated from (December 2026 in this version), and the Security console shows it on the Servers page header, the
Security profile page, every server and control page and every security report, so a rating is never read against
the wrong release. A new ISM release means a new catalogue and code updates for the checks it adds or changes; the
file is never edited by hand.

## Networks console

The tab opens under the heading *Network, Host and Application discovery*. It shows how the servers of a group
hang together: where each is on the network, what listens on it and for whom, which servers talk to which, what
goes outside the fleet, what Windows Firewall does with each listening port - which servers are one application -
and which hosts are known that no server list names yet. Read-only: nothing on a server is changed, and nothing is
sent from one server to another to test a path.

**Check network** (the ticked servers of the Servers view, all of them when none is ticked) runs the Network
collector (`lib\91-Networks-Reading.ps1`). On each server it reads the adapters and their addresses, the IPv4
routes, what listens on which port, the connections open at that moment, the program behind each of them (its
product, its services, its account), the web addresses HTTP.sys answers, the sites of the web server (IIS), the
folders it shares, and Windows Firewall as it is in force: the profiles, and the rules that can say something about a port that listens
there. Nothing is left running on the server. The reading is kept with the other saved results, and the self-check
of a server without WinRM takes it too.

One check is one moment. The connections of every check are added up, so a link that is open only now and then is
there after a few checks: **Readings** says in how many checks a connection was there, **First seen** and **Last
seen** say when. A server that has the **Daily check** of Task Scheduler adds a reading a day by itself. A connection that no check has seen for `NetworksKeepDays` (90 days, Settings tab) leaves the
tables. The connection of the check itself - from this computer to the remote management port of the server - is
left out. A server answers for itself only: an address that no server of the group shown has is listed under
Outside the fleet, so choose **(all groups)** to see the servers of every group as one fleet.

The views are on the left. The table of the view is at the top, and under it the rows behind the line selected
there:

| View | The table | Under it, for the selected line |
|---|---|---|
| Servers | One row per server: addresses, subnet, gateway, how much listens, its connections, its firewall. A double-click opens the server's page. | Its listening ports, each with what the firewall does with it |
| Subnets | The subnets the servers are in, with the gateways the servers use there. **Hosts in no list**: how many of the hosts that no group file names have an address in the subnet, and how many of those are stale records. **Ingress from**: the other subnets whose servers call servers of this one; **Egress to**: the ones its servers call - each with how many connections between servers were seen that way, the most first | The servers of the subnet, each with its static routes |
| Listening ports | What listens across the servers, by port and service. The ports Windows hands out anew at every start (49152 and up) are one row per service. | The servers it listens on, each with its firewall verdict |
| Connections | Server to server: the server a connection leaves (**Egress from**), the server and port it arrives at (**Ingress to**), in how many checks, first and last seen | The firewall at the ingress end for this caller: its verdict, and the rules for the port that take in the caller's address |
| Outside the fleet | Connections with addresses that no server shown has, each with its **Name** where one is known: **Ingress** = the address calls a server, **Egress** = a server calls the address | The servers that have the connection |
| Firewall | Per server, what its firewall lets in: the profile in force, the defaults, how many listening ports are open to any address, open to listed addresses only, or blocked, and its block lists | Its listening ports by who may reach them, with the rules behind each, then its block lists |
| File shares | The folders the servers share, a row per share: the path it is reached by (**UNC path**), the folder behind it, its description. A double-click opens the server's page. | Who was seen connected to the file sharing port (TCP 445) of the server |
| Hosts not in a list | The servers and workstations that are known and that no group file names: the computer accounts of the directory, and the addresses the readings saw, each with whether it is **Online**. A double-click opens the host's page. | The connections the readings saw with the host |
| Applications | The applications named here, then the candidates: what the readings say may be an application, with what that rests on (**Evidence**) and the servers outside it that it is linked with (**Linked with**) | The servers of the application, by tier |
| an application | Its connections in the order traffic takes: ingress from outside the fleet and from other servers of the fleet, inside the application, egress to other servers and to outside the fleet | The firewall at the ingress end for this caller |

Traffic is named by its direction at the server it is said of: **ingress** arrives at a listening port, **egress**
leaves for one. The rule tables keep Windows Firewall's own words, Inbound and Outbound.

**Name**, beside an address outside the fleet - in the view, on a server's page and in the report - says whose
address it is. A server of another group is named from its own reading. For any other address in a private range
or in a subnet of the fleet, DNS is asked for its name - DNS only, nothing goes to the address itself - once in a
window, and for a few seconds at most: where DNS is slow, the log says so and the rest is left to Find hosts.
A public address is never asked. A public range that your network uses inside counts as a private range once the
Settings tab names it (Networks, *Public ranges used inside this network*) - here, in Find hosts and on the map. An address without a reverse record gets its name once Find hosts (the view
Hosts not in a list) has read the directory, because DNS is then asked for the address of the names known there.

The **Firewall** column of a listening port is worked out from the rules in force on the server under its profile in
force - the drill-down beside it names the rules and the reasoning. It is what the server's own firewall does; a
firewall on the network between two servers is not known here.

| Value | It means |
|---|---|
| Allowed | An allow rule applies to the port, the program and the service behind it - **Ingress from** says for which addresses - or no rule applies and the profile allows inbound connections by default |
| Blocked | A block rule for every address applies, or no allow rule applies and the profile blocks inbound connections by default |
| Firewall off | The firewall is switched off for the profile in force |
| Local only | The port is bound to the loopback address: nothing reaches it from the network, whatever the firewall says |
| Not read | The profiles or the rules could not be read; the Result column and the server's page say why |

The **Firewall** view is the summary: a handful of rows per server instead of a rule per row. Its lower table
groups the listening ports of the selected server by who may reach them - open to any address, open to listed
addresses, blocked by a rule, blocked because no rule lets them in, local only - with the rules that make it so; the
ports Windows hands out anew at every start are counted, not listed. Every rule kept, with the ports it applies to,
is on the server's page (double-click the server) and in the report. A long list of remote addresses is said there
by its first six and how many there are: the server's page gives each such list whole under the table of the rules,
and the report's CSV has it in a column of its own, with the group of the rule.

A **block list** is a block rule for listed remote addresses that names no port, no program and no service - a
list of known bad addresses, for instance. It applies to every port alike, so it is not a rule of each port: the
Firewall view and the server's page say it once per server, with how many addresses it names. Under a connection,
the rules shown are those for the port that take in the caller's own address, so a block list is among them only
when the caller is on it. A rule whose addresses cannot be compared with the caller - a keyword such as Internet,
or a list longer than the check kept - is counted in the line above the rules, not listed.

Of a server's rules in force, those are kept that can say something about a port that listens there: every rule
that blocks, and the inbound rules for a listening port, for any port, or for the dynamic RPC ports - at most
`NetworksMaxRules` (600). Of the open connections at most `NetworksMaxPeers` (300) rows each way are kept per
reading; the callers past that are one row per port. Both are in `lib\01-Config.ps1`.

**File shares.** The check reads the folders a server shares from Windows (`Win32_Share`, the shared folders
only): the name of the share, the folder behind it and its description - 500 per server at most. The path a share
is reached by is the name the server has in its list, then the share: `\\server\share`. A share an administrator
made is listed whether or not its name ends in `$`; the administrative shares of Windows itself (`C$`, `ADMIN$`,
`IPC$`), printers and pipes are not. The shares of a server are also on its page, in the report with a CSV of
their own, in the column **File shares** of the servers of an application and - where the Migration view is
on - among the migration facts. A reading taken before the check read the shares says *not read yet* until the
server is checked again; the line beside the heading of the view counts those servers. The lower table of the
view lists who was seen connected to the file sharing port of the selected server (TCP 445). A connection is to
the file sharing of the server as a whole, so it does not say which share was used. The permissions of a share
are not read.

**Applications.** An application is a set of servers with a name. **New application...** names one from the ticked
servers of the Servers view, **Edit application...** changes its name, note and servers, **Remove application** takes
the name away - the servers and their readings stay. The names are kept in `settings\applications.json`, for
everybody who uses this toolkit folder; a save reads the file first, so two administrators who each name one both
keep theirs.

A **candidate** is what the readings say may be an application, written up for an administrator to confirm. One
kind is a set of servers that connect to each other on a port that is not one nearly every server uses (a domain
controller, a file server, the monitoring - `data\network-roles.psd1` marks those), not on a port of one server
that more than ten servers call, and not from a server that calls more than ten servers - a backup, a monitoring or
a discovery server serves the fleet, and would otherwise join everything it calls into one application. The other
is a single server that listens as a tier of an application - a web server, a database - whether or not a
connection to it was seen. **Evidence** says which, and with what: who calls whom on which port, what the server
listens as, its web sites. **Confirm candidate...** opens it with its servers ticked: give it its name, tick the
servers that belong to it, and it is a named application. A candidate that is not confirmed stays a candidate and
nothing is saved for it; a server of a named application is no longer offered.

**Linked with** says what joins an application to the servers outside it, on such a connection: each server that
calls it (ingress) or that it calls (egress), on what, and where that server is - in a named application, in a
candidate, or in no application. A server put in a list after its application was named is the common case: once
it has been checked it calls the application, or the application calls it, and it is a candidate of its own or in
no application at all. It may belong to the application, or be an application of its own that uses it - the
readings cannot tell which, so the toolkit says what links the two and leaves the call to you:

- The named application is **to review**: its **Status** says so on the colour of something to act on, and its line
  on the left reads "(to review)".
- **Confirm candidate...** of the candidate offers **Part of** beside **A new application**: Part of brings the named
  application it is linked with - its name, note and servers, with the candidate's servers ticked too - and OK adds
  them to it.
- **Edit application...** of the application to review lists the linked servers that are in no named application
  right after its own. Tick one to add it; OK keeps the others apart, and the application is no longer to review for
  them. `settings\applications.json` keeps the servers left apart (`Reviewed`), and the log names them.
- Named as an application of its own, the server is linked with the other as one application with another, and
  neither is to review.

The tier of a server of an application is what it listens as: Database when a database listens on it, else Web when
a web server does, else Application. What a port or a program is called, and its role, comes from
`data\network-roles.psd1` - add your own lines there.

**Hosts not in a list.** The view lists the servers and workstations that are known and that no group file names.
Whatever group is shown, a host is here only when no list has it. Among the views on the left its entry is the one
in bold: a server that is missing from the lists is checked, patched and reported by nobody.

**Find hosts...** first opens a window that says what it is about to do, step by step, and what in the server lists
helps it find more. Nothing is asked before **OK**.

1. **The directory.** The computer accounts of every domain of the forest this computer is in are read, by LDAP, as
   the user of the window. A domain outside the forest is read too, where a listed server is in it or an account is
   assigned to it in the Accounts window: with the account that server is asked with. Where the window does not
   have the password of that account yet, it is asked for once. The password goes into the logon to the directory
   and nowhere else. Nothing in the directory is changed.
2. **The readings.** From the saved Network checks come the addresses that were in a connection with a listed
   server and that no listed server has - those in a private range, in a range the Settings tab names as used
   inside, or in a subnet of the fleet.
3. **DNS.** It is asked for the name of each such address. Where DNS has no name for an address, it is asked the
   other way round: for the address of the names that are known - the listed servers that have no reading yet, then
   the computer accounts - so a host without a reverse record is found under its name all the same. An address
   that is still without a name is asked of the DNS of one listed server of each domain outside the forest, over
   WinRM: the DNS of another forest knows its own network, and this computer may not be able to ask it.
4. **The lists.** A host that a group file names already is left out.
5. **Online or not.** Each host that is left is sent one ping, and one connection to its WinRM port that is closed
   as soon as it is open: no logon, nothing is read, nothing is changed. It is the only step that sends anything to
   a host, and the window has a tick for it; without the tick nothing is sent to a host. A host is asked at an
   address in a private range, in a range the Settings tab names as used inside, or in a subnet of the fleet only:
   a public address is never asked.

What in the server lists helps Find hosts find more:

- Run **Check network (ticked or all)** on the listed servers first, and again at another time of day: an address
  is found through a connection a listed server had open while it was checked.
- List the servers that many others talk to - domain controllers, name, file, monitoring, backup and management
  servers. Their connections lead to the most hosts.
- List at least one server of each subnet and of each application: a subnet whose hosts talk to no listed server is
  not in the readings, and a host in a public address range is asked whether it is online only when a listed server
  is in its subnet - or when the Settings tab (Networks) names the range as used inside.
- For the hosts of a domain outside the forest of this computer, list one of its servers and give it an account of
  that domain (**Accounts...**): the directory of the domain is read with that account, and the server asks its own
  DNS for the names.
- A host outside the directory - an appliance, a Linux server, a workgroup computer - is found through the readings
  only. A reverse record in DNS gives it its name.

What was found stays for as long as the window is open; the line beside the heading says when the directory was
read, names a domain that did not answer, and says how many of the hosts asked are online.

A domain outside the forest is one that is neither a domain of the forest nor under one. Its directory is asked
only when the DNS of this computer names a domain controller for it: the name of a server may end in a DNS suffix
that is no domain. An account that the directory refuses is used no more in the window until its password is
entered again, as after a refused first logon to a server; the log says which domain was read as which account, and
a domain that could not be read is named, with the reason, when the search ends. A server of such a domain that is
asked with your own login - a trust leads there - has its domain read with your login, once the server has answered
a check.

| Kind | It is |
|---|---|
| Server, Workstation | By the operating system the computer wrote into its account |
| Domain controller | The account says so |
| Cluster name | The name of a failover cluster or of one of its roles: an account, not a computer |
| Other | Another operating system, or an account no computer has joined yet |
| Directory not read | A name DNS has for an address the readings saw; what it is, Find hosts will say |
| Not in the directory | A name DNS has for an address the readings saw, that the directory does not have |
| Address without a name | An address the readings saw that DNS has no name for, and gives for no name that is known |

| Online | It means |
|---|---|
| Yes: ping, WinRM | The host answered. The cell names what answered: the ping, the connection to its WinRM port, or both |
| No answer | Neither was answered. A firewall on the way gives the same picture as a host that is switched off |
| Stale record | Neither was answered, or DNS has no address for the name, and the account last logged on more than 90 days ago: most likely an account a computer left behind. An account that never logged on is not called stale |
| No address in DNS | DNS has no address for the name, so the host could not be asked |
| Not asked: public | DNS gives the name a public address and no other, and nothing is sent to a public address. Where your network uses such a range inside, name the range on the Settings tab (Networks) and run Find hosts again; a host of a subnet that a listed, checked server is in is asked as well |
| Not checked | Find hosts has not asked this host: the tick was not set, or the limit was reached |

**Last logon** is the one the directory replicates; it can be up to two weeks behind. From the readings come the
addresses that were in a connection with a server of a list, that no server of a list has, and that lie in a
private range, in a range the Settings tab names as used inside, or in a subnet of the fleet. An address DNS names is lined up with its computer account (**Found
in**: Directory, Readings). Where DNS gives one address for several names, the account that logged on last has it:
a record a computer left behind when it went is the older one. A host is in a list when a group file has its name,
or its short name; a server of a list that has no reading yet is known by its name only, so its address is listed
here only while DNS knows neither the name of the address nor the address of the name.

**Add to a group (ticked)** adds the ticked hosts to the file of a group that is there, or to a new group: a new
text file in the toolkit folder with the names and nothing else. The file of a group that is there keeps every line
it has, its encoding and its line ends, and a name it has already is left as it is. Then the lists are read again,
and every console has the group. A server list takes host names - letters, digits, dots and dashes - so an address
without a name, and an account whose name has another character, are shown and cannot be added: ticked with others,
they are left out, and a note says what was added and names what was not. **Tick all** and **Untick all** act on
the hosts while this view is shown. Neither Find hosts nor Add to a group (ticked) works while an install runs. At
most 20,000 accounts are read; DNS is asked for the name of the 60 addresses most servers saw, and for the address
of 2,000 names at most; 2,000 hosts at most are asked whether they are online, the servers first, and each has a
second and a half to answer (`lib\94-Networks-Hosts.ps1`).

**The record of a discovery.** When it ends, Find hosts writes what it came to into
`security\asset-discovery.json`: when it ran and by whom, the directories it read and any it could not, how many
computer accounts and addresses it went through, the hosts in no list by kind, and the names of the servers among
them that are in use - an enabled account that logged on within 90 days, or a host that answered. The next Find
hosts replaces the record. On the Security console SEC-AST-01 reads it (ISM-2171: the results of asset discovery
are recorded and reconciled with the asset registers): *not assessable* until Find hosts has run from this folder,
Amber while a server in use is in no list or a directory was not read. The record is one for the folder, so the
row reads the same on every server. It judges servers: a workstation or another device in no list is counted, and
how often a discovery runs is not judged.

A double-click on a host opens **its page**: its name and kind, its operating system, where its computer account
is and when it last logged on, the address the readings saw or the one DNS gave - each with the subnet it lies
in - what answered when Find hosts asked, and the listed servers that were seen connected to it. Where the
readings saw the host, the page goes on with the ports by which it and the listed servers call each other and
with every connection; and where **Find portals...** of the Shared Links tab has an offer for the host, with
that. The page shows what has been read: opening it asks nothing. The **Address** column of the view has the
address the readings saw, else the one DNS gave when Find hosts asked whether the host is online.

**Network map** draws what the checks have learnt as one picture, top to bottom: who calls in (ingress), the
servers, what they call (egress). An arrow goes from the caller to the listener and says what for. **Show:** chooses
the map:

| Show | The map |
|---|---|
| Everything | The addresses outside the fleet that call in, each subnet with its gateway and its servers, the addresses outside the fleet that are called |
| A subnet | Who calls into the subnet, its servers, what they call |
| A server | Who calls it, what listens on it with what its firewall does with each port, its programs that call out, what they call |
| An application | Who calls it, its servers by tier, what it calls. **Application map** opens here, on the selected application or candidate |

What is written of a band - its name, its gateway, how many servers, the names of its rows - stands in a column at
its left. The boxes and the arrows have the rest of the picture, so no heading lies in the way of an arrow, however
many arrows there are. What an arrow is for is written on it only where nothing else is; an arrow without room for
its words carries a dot, and the line at the bottom says the words while the mouse is on it.

A click on a server goes to the map of that server, a click on the name of a subnet to the map of that subnet,
and under the name of a server are the links to its subnets and its applications; **Back** returns one map at a
time. A double-click on a line of the Subnets view opens the map of that subnet. The line at the bottom says what
the mouse is over. In a subnet the servers stand by what they listen as - web, application, database, then the services of
the fleet such as a domain controller or a file server - so the picture reads from the clients at the top down to
the databases and the services everything depends on.

**Outside the fleet**, unticked, leaves out the addresses no server shown has. **Common services**, unticked, leaves
out the connections to services nearly every server uses; ticked, they are drawn pale. A row keeps its busiest
boxes and counts the rest (+N more), and many addresses outside the fleet are one box per kind: the public ones,
the private ones by /24 (with those of a range the Settings tab names as used inside), and those in a subnet of the
fleet that are not in the server list. **Save as PNG...**
keeps the map as it is drawn.

**The hosts in no list** are on the map as well, each with a broken edge. A host with an address in a subnet of
the servers shown stands in that subnet, under the servers, in the row HOSTS IN NO LIST; a stale record stands
in the row under it, STALE RECORDS, in grey. The heading of the subnet counts both. The map of everything keeps
one row of each and the map of a subnet two: a row holds the hosts in the most connections and counts the rest
(+N more), and the Hosts not in a list view has them all. A connection with such a host goes to its box. A host
whose address lies in no subnet of the servers shown is drawn only where a server shown has a connection with
it - among the callers or the called, under its name, with its address as the second line. The lines at the foot
of the map of everything say how many hosts are elsewhere, and how many have no address that is known and are
not drawn. A click on a host opens its page, and the map stays where it is.

A host is placed at the address the readings saw, else at the one DNS gave when Find hosts asked whether it is
online - never at a public one. It is grey only when its Online column says Stale record, so no host is grey
until Find hosts has run with its tick. The hosts are the ones the window knows: the addresses the readings
saw, and what Find hosts found for as long as the window is open. With **Outside the fleet** unticked no host is
drawn. In the report, the Subnets table and the maps count and draw the hosts the same way.

**Migration** is not shown unless it is asked for: tick *Cloud migration: show the facts view and the strategy
column* on the Settings tab (Networks). The Migration view then lists, per server, facts an assessment of a move
asks for, from what the consoles have read: operating system, machine, processors, memory, disk, SQL Server
instances, web sites, .NET Framework, what the server depends on and what depends on it; **Not read yet** names the
checks that have not run for it. A server that is in no named application has a tier only where it listens as one:
a domain controller has none, and **Listens as** says what it is. **Record strategy...** keeps the strategy chosen for a named application, with a
note: Retire, Retain, Rehost, Replatform, Refactor, Rearchitect, Rebuild, Replace, or not decided - the names of the
Microsoft Cloud Adoption Framework. The toolkit records the choice; it does not make it or suggest one.

**Report** writes every table of the console for the servers shown, with the map of everything and the map of each
application (the named ones, then the candidates; the first 20), as one page and a CSV per table. The hosts that
are in no list are one of the tables.

## Shared Links console

One set of links for the whole team: the consoles of the hypervisor, the hardware, the storage, the backup, the
security products, the vendors' support sites. What one administrator adds, every administrator who uses this
toolkit folder sees. A link can carry its support details - who to call, the account and the contract number, when
the contract ends - and its licences: how many, counted how, until when, and where the key is kept.

**No password and no licence key is kept here.** There is no box for one, and a text that looks like a licence key
is refused in every box: write where the key is kept instead. Everything is in `settings\portals.json`; a save
reads the file first, so two administrators who each add a link both keep theirs.

The links stand as buttons, a column per category. A press on the name of a link opens it in the default browser of
this computer and shows its support details and licences in the two tables below; the narrow **...** button beside
it shows them without opening the link. The toolkit itself makes no connection: it hands the address to the
browser. Only an address that starts with `https://` or `http://` and has no user name in it is kept or opened.

| Button | What it does |
|---|---|
| Find | Type a part of a name, an address, a vendor, an account number or a product: the links and the table show what has it. In the Remote Desktop view: a part of a server, a group or an account |
| Add link... | A new link: name, address and category - support details and licences as far as they are known |
| Find portals... | Offers the web sites and portals the servers of the groups host, from what the Network check of the Networks tab has read, and the consoles of the hosts in no server list that the Networks tab knows. The ticked ones become links. Nothing is sent to a server. The window has two ticks that find more, both unset when it opens: the first looks for the hosts in no list (the directory and DNS), the second asks those hosts for their web page. |
| Open, Open support portal | Opens the selected link, or the support portal recorded for it |
| Copy address | Puts the address of the selected link on the clipboard |
| Page of the link | The selected link with its support details and licences as one page, to read or print |
| Edit link..., Remove link | Changes the selected link, its support details and its licences - or takes it away, for everybody |
| Report | Every link as a list a browser can press, then the support details and the licences of every link as one table by end date; its CSV has the hours and the support portal of each link too |

On the left, under the categories, is **Support and licences**: one table of what every link carries. It has a
row for the support details of a link - who to call, the account number, and the contract with its end date where
there is one - and a row for each of its licences. What ends first is at the top; what has no end date comes
after. A line selected there is the selected link, so its hours, its support portal and everything else it has
are in the two tables below. The entry is written in bold, in the colour of the tab: a table, not a category of
links. The Status of a licence or a support contract:

| Status | It means |
|---|---|
| Expired | The end date has passed |
| Ends soon | The end date is within `PortalLicenceWarnDays` (60 days, Settings tab) |
| Current | The end date is further away than that |
| No end date | No end date is recorded: a licence that does not end, or one nobody has looked up yet |
| Date not understood | The end date in the file is not written year-month-day, like 2027-06-30: correct it with **Edit link...** |

**Find portals...** offers three kinds of address on the servers of the groups, from the readings the Networks
console keeps:

- the sites of a web server (IIS), with the host name of the site where it has one - over https where the site has it;
- the addresses HTTP.sys answers for another program than the web server (the addresses of Windows itself - remote
  management, device discovery - are left out);
- a program of its own that listens on a web port, and the products `data\portal-catalogue.psd1` knows by their
  program or service - add your own lines there.

A web site, and a product the catalogue knows, is ticked when it is offered; the others are for you to tick.

It offers the hosts that are in no server list too - an appliance, a Linux server, a management card - where the
Networks console knows them (its **Hosts not in a list** view):

| Offered by | When | Ticked |
|---|---|---|
| A port of a console | A listed server was seen to call the host on a port the catalogue knows as the port of a console: 5480 (the management of a VMware appliance), 8834 (Nessus), 9440 (Nutanix Prism), 8006 (Proxmox VE), 5601 (Kibana) | Yes |
| Its name, and the port | The catalogue knows the name of the host - `*vcsa*` or `*vcenter*` a vCenter, `nessus*` a Nessus scanner, `*-ilo` an iLO and so on - and a listed server was seen to call it on the port of that console | Yes |
| Its name alone | The catalogue knows the name, and no listed server was seen to call that port | No: for you to tick |
| A web port | A listed server was seen to call the host on a web port (80, 443, 8080, 8443) that has no offer above; the link is named "Web address, port ..." | No: for you to tick |

**Found** says which it was, after the words "host in no list". Nothing is sent to a host to find out what it
is, so a host known by its name alone is a suggestion: look at it before you tick it, and correct the address with
**Edit link...** where the console answers elsewhere. A workstation is never offered; a host known by its name
alone is not offered when its computer account is disabled, or has not logged on for 90 days and did not answer
when **Find hosts...** asked whether it is online. The hosts come from the readings and from **Find hosts...** of
the Networks tab, which reads the directory and DNS: the line beside the heading of the window says what they
rest on, and the log of Find hosts says how many of the hosts it found can be a portal. For an address the
Networks tab has not asked about yet, the DNS of this computer is asked for its name, as that tab does: a link is
offered under the name of a host where it has one. The names and the ports are the `Appliances` lines of
`data\portal-catalogue.psd1` - add your own. A portal nothing here knows - a vendor's site - is added with
**Add link...**.

The window opens whatever is known so far, because its two ticks find more. Where no server has a network
reading yet, the line beside its heading says so: **Check network** on the Networks tab comes first.

**The first tick of that window - "Look for hosts in no list first".** It is unset when the window opens. Set,
the window does what **Find hosts...** of the Networks tab does, without its online check: the computer accounts
of the directory are read, DNS is asked for the names of the addresses the readings saw, and the hosts that a
group file names are left out. Nothing is sent to a host. The window waits meanwhile, and then the list is made
again from what is known. It is done once in a window, and the tick stays set: what was found is known to the
Networks tab as well - its Hosts not in a list view, its map - for as long as the toolkit window is open. The
log says who looked. To have each host asked whether it is online, which tells a stale record from a host that
is there, use **Find hosts...** on the Networks tab.

**The second tick of that window - "Ask the hosts in no list for the title of their web page".** It is unset when the
window opens. Set, each host in no list is sent a connection to the ports the catalogue names (`PagePorts`: 443,
8443, 80, 8080, 5480, 8834, 9440, 8006, 5001, 3000, 5601, 8000), and a port that is open is asked for its first
page. No logon is sent and no cookie; over TLS the certificate of the host is not checked - an appliance signs its
own, and nothing secret is sent. Where the answer sends the reader on, it is followed on the same host only. The
window waits meanwhile: 500 hosts and 90 seconds at most, and the heading says when not all were asked. Then the
list is made again from what the hosts answered:

| The host answered with | Offered as | Ticked |
|---|---|---|
| A page whose title the catalogue knows a word of (`PageTitles`: vSphere, Nessus, iLO, GitLab ...) | The title of the page | Yes |
| A page with another title, on the port of a console the catalogue knows for the host | The title of the page | Yes |
| A page with another title | The title of the page, in the category Other | No: for you to tick |
| A page without a title, or no page in time from a port that answers over TLS | The name of the console where the catalogue knows the host by its name (ticked), else "Web address, port ..." | No, but for a host known by its name |
| An error, or the page of a web server nothing has been put on (`NotTitles`) | Not offered | - |
| Nothing on the port of the console its name stands for | The name of the console; **Found** says the port did not answer | No: for you to tick |

A workstation is not asked, nor a host DNS gives a public address only, nor a host that is most likely gone (its
account disabled, or not logged on for 90 days and no answer to **Find hosts...**). The log says who asked, how
many hosts, on which ports, and what answered. Nothing of the answers is kept after the window closes; take the
tick away and the list is as it was. Where the first tick is set after this one, the hosts are asked again: more
of them are known then. A title is text a host sends: it is shown as plain words, on one line, 40
characters at most.

### Remote Desktop

On the left, under **Support and licences**, is **Remote Desktop**: every server of the group files, a line each.
A click on a line - or Enter - starts the Remote Desktop program of Windows (`mstsc.exe`) for that server. **Find**
narrows the lines to a part of a server, a group or an account.

| Column | It says |
|---|---|
| Server, Group | The server as its group file names it, and the group files it is in |
| Connects as | The account the toolkit asks that server with: the one your list has for it (**Accounts...**), else your Windows login |
| Logon | What a click does with the logon - the table below |
| Port 3389 | What the last network reading of the Networks tab saw on the server: Listening, No listener, No reading yet |
| Started | When a session to the server was last started from this window |

| Logon | A click |
|---|---|
| Left to Windows | Your Windows login: nothing is handed over. Windows signs you on, or asks |
| Handed to Remote Desktop | This window holds the password of the account: the logon is handed to Windows for the start, as below |
| Password asked first | The password of the account has not been entered in this window: the toolkit asks for it, then hands the logon over. No password, no session |
| Left to Windows: account refused | The account was refused in this window: nothing is handed over until its password is entered again (**Accounts...**). Windows asks |
| This computer | No session is started to the computer the toolkit runs on |

**How the logon is handed over.** The Remote Desktop program takes a logon from one place only: the credential
store of Windows. For an account whose password the window holds, the toolkit puts the logon there for that one
start - with the call of Windows for it, never on a command line and never in a file - for your Windows session
only: it is not written to disk. It is taken back when the Remote Desktop program has gone, after 30 seconds, or
when the toolkit window closes, whichever comes first; if the toolkit is ended by force it is gone when you sign
out of Windows. For those seconds the logon is where the programs you run in your Windows session can read it.
This is the one place where a password leaves the memory of the toolkit window.

A logon you have saved for a server yourself is never changed: it is left as it is, and Windows uses it. Where
Windows does not take a saved logon for Remote Desktop, it asks for the password itself. Nothing is asked of a
server for this view, and no setting of a server or of this computer is changed. A server that listens for Remote
Desktop on another port than 3389 is not served. Every start is a line of the log - who, which server, as which
account, handed over or not - and so is the taking back (`lib\96-SharedLinks-RemoteDesktop.ps1`).

## Commands console

![The Commands console](images/screen-commands.png)

*The Commands console: the command, every server's answer underneath, the cheat sheet on the right, and
**Task Scheduler...** above the servers.*

For an investigation: type **one** PowerShell command, tick the servers, press Enter (or **Run (ticked servers)**),
and every server's answer appears underneath under its own heading - formatted on the server, as its own console would
show it, errors and warnings included. Read the answer, take what it shows into the next command: a service's program
path into `Test-Path`, a process Id into `Get-CimInstance Win32_Process`, a port's owning process into `Get-Process`.
The box remembers this session's commands (never saved to disk). **Save output...** writes the pane to a text file.

The **cheat sheet** on the right (behind a divider you can drag) holds one-line commands by topic: services, processes,
disks and files, event logs, software and updates, reboot and uptime, network, accounts and sessions, system. Pick one
for what it does; double-click it (or **Use this command**) to put it in the box with its first `<placeholder>`
selected, so typing replaces it. **Find** narrows the list. The entries are `data\command-cheatsheet.psd1`: add your
own there, one command each.

Before anything runs, `Get-CommandRisk` reads the command with the PowerShell parser - it is never run on the operator
PC - and the line under the box says what Run will do:

| Verdict | Which commands | What Run does |
|---|---|---|
| Read-only | `Get-` and `Test-` commands; the ones that only filter, sort, pick, measure, format or convert (`Where-Object`, `Select-Object`, `Format-Table` ...); tools known to only read, with their read-only arguments (`ipconfig /all`, `sc.exe qc`, `w32tm /query`, `netstat`, `quser`, `reg query` ...) | runs at once on the ticked servers (also while an install is running elsewhere) |
| May change | anything else: another verb (`Stop-`, `Set-`, `Restart-Service` ...), a tool or argument not known to be read-only (`sc.exe delete`, `ipconfig /release`), a method call other than the plain ones (`.Delete()`, `.Kill()`), `> file`, setting a property, a command whose name is worked out only when it runs (`& $x`), a tool argument worked out when it runs, a cast to anything but a plain value type (a cast runs a constructor: `[IO.StreamWriter]'file'` empties the file), setting `$env:`, `function:`, `alias:`, `$PSDefaultParameterValues` or a preference variable, and a `Win32_Product` query (reading it makes Windows Installer check and repair every MSI). Shown in dark red in the cheat sheet. | a change record (Settings tab, action *Command (may change)*), a Yes/No naming the command and the servers (No is the default), then the pre-action confirmations if the Settings tab says so; recorded like every change: the change log, and on each server event 930 and `C:\WinRMToolkit\change-log.txt` before and after |
| Refused | `Restart-Computer`, `shutdown` - a restart goes through **Reboot (ticked)**, which checks for servicing first; commands that wait for someone at the server's screen (`Read-Host`, `Get-Credential`, `Out-GridView`, `notepad`) | nothing |

The check lets through as read-only only what it can show to be read-only; everything else waits for the change
record and the confirmation. A command runs as your account in a WinRM session (no profile), is stopped after
`CommandTimeoutSec` (120 s), and each answer is cut at `CommandMaxOutputKB` (256 KB) - narrow it down with
`Select-Object -First 20` or `Where-Object`. Both are on the Settings tab. A read-only command can be given up on
(**Stop waiting**, or a server that has not answered `SilentServerSec` after its turn began); a command that may
change a server cannot - only the time limit ends it, and a server it ended on is marked "may have run": check it
before running the command again.

### The folder of a version before 2.5

From version 2.5 the toolkit keeps its folder on a server at `C:\WinRMToolkit` (`RemoteStaging` in
`lib\01-Config.ps1`); the versions before it kept `C:\PatchStaging`. Nothing moves by itself: 2.5 reads and writes
the new folder only, and the old one stays where an earlier version worked. The last section of the cheat sheet
deals with it:

| Command | What it does |
|---|---|
| `Test-Path 'C:\PatchStaging'` | True where a version before 2.5 left its folder. |
| `Get-ChildItem 'C:\PatchStaging' -Recurse` | What that folder holds. |
| `Remove-OldToolkitFolder` | Moves the records of the old folder into the new one, then deletes the old folder. |

`Remove-OldToolkitFolder` is a command of the toolkit's own, not of Windows: its definition is sent to the server
with the command, so a server knows it only when the toolkit sends it. It takes no argument - the two folders are
`RemoteStagingBefore` and `RemoteStaging` of `lib\01-Config.ps1` - and it is a command that may change a server: a
change record, the Yes/No, event 930 and the server's `change-log.txt`, as for any other. On each server:

- **Moved to `C:\WinRMToolkit`**, each to the same place under it: `change-log.txt`, whose lines are put in front of
  the lines the new file holds; the run and result files of installs and software runs (`run-*.txt`,
  `result-*.txt`, `task-*.txt`); the log files (`dism-*.log`, `software\sw-*.log`, the log of a task under
  `tasks\`). A file whose name is taken there keeps both: the one that came carries `-PatchStaging` in its name.
  A status check by 2.5 then still finds how an install ended that the earlier version started.
- **Deleted with the old folder:** everything else - update files and installers that were staged, unpacked
  updates, install scripts. 2.5 copies a file again when it is next needed.
- **Not done** while the old folder is in use: a one-shot task of the toolkit that starts from it runs or has not
  had its turn, or a program works from it (an install by `dism.exe`, an installer). The answer names what holds
  the folder, and nothing is moved or deleted; run the command again when that is over.
- **Left in part** where the old folder holds a junction or a symbolic link: the records are moved, the folder
  stays, and the answer says so. A link is never followed.

The answer starts with the outcome - `Removed`, `Nothing to do` (no old folder on that server) or `Left in part` -
and the server's own `change-log.txt` gets a line that says what became of the folder. **Migrate from a previous
version** offers to run the command on every server of the lists (see *Migrating from a previous version*).

### Task Scheduler

**Task Scheduler...** on the Commands tab puts a script of the toolkit's `tasks\` folder on servers as a scheduled
task. The task runs there as SYSTEM: no account is asked for and no password is kept. Two tasks ship with the
toolkit, and **Add task...** adds your own:

| Task | Script | Runs | What it does |
|---|---|---|---|
| Windows events to syslog | `tasks\Send-EventsToSyslog.ps1` | All the time: from the moment it is deployed, and after every start of the server | Sends the ticked categories of Windows events to a syslog server as they are written. A server may send to two syslog servers, each with categories of its own. |
| Daily check | `tasks\Run-DailyCheck.ps1` | Once a day, at the time of its settings | Runs the checks of every console on the server itself and keeps what they found in a file there. The toolkit fetches the file over WinRM. See *Daily check* below. |
| A task of your own | `tasks\custom\<name>.ps1`, run by `tasks\Start-CustomTask.ps1` | Every day at a time, every so many minutes, or at every start of the server | Runs a PowerShell script that is written or pasted in the window of **Add task...**, or inserted there from a file. See *Tasks of your own* below. |

The window lists the tasks - each with its version, its script, its signature and when it runs - the group files
with how many of their servers stand where, and the servers of the group file that is selected: each with a tick
box, where the task stands on it by its last check - the state in one coloured cell, and the detail - who deployed
it, and when the server was last checked. The task that is selected in the list is the one the group files, the
servers and the buttons are about. A double-click on a server opens its page. A server that was never asked says
Not checked. Where the task that sends events has more than one destination, its row says how many and the group
files say where their servers send to.

The servers are ticked in this window. The ticks of the Commands tab do not count here; the window opens on the
group file the Commands tab shows, with no server ticked, and the ticks go when another group file is selected, so
what is ticked is always in view.

The buttons of the upper bar are in the order of the work. A button waits, with a pale face, until a press makes
sense, and the line at the bottom of the window names the step that is missing:

1. Select the task. For the task that sends events, **Settings...** first: where to send - a syslog server, and
   the categories of events sent to it. That is a destination; the task may have several (*More than one
   destination*, below). Until a syslog server is named, **Test connection** and **Deploy and start** wait. The
   daily check and a task of your own need no settings before they are deployed.
2. Select a group file and tick the servers. **Check**, **Estimate volume** and **Test connection** only ask them;
   the last two are for the task that sends events.
3. **Deploy and start** puts the task on the ticked servers and starts it. Nothing more is needed: the row of each
   server then says In place, with what was sent or how its last run went.
4. **Start** is for a task that **Stop** has stopped, so it waits until such a server is ticked. For the daily
   check and a task of your own it also starts a run now, on a ticked server whose task is between two runs.
   **Stop** and **Remove** wait until a ticked server has the task. With several servers ticked, each goes only to
   those it applies to by their last check, and the window says how many were passed over.

| Button | What it does |
|---|---|
| **Settings...** | The destinations of the task, one row each, and the group files with where their servers send to. **Edit...** opens a destination: where to send, the format of a message, its limits and which categories of events are sent, in four frames: SYSLOG SERVER, MESSAGE FORMAT, LIMITS and EVENTS TO SEND. **Format guide** there says which form which SIEM product reads and what is set on its side; **Category guide** says where the categories come from, what **ASD defaults** ticks and which controls of the ASD ISM name such events. **Add destination...**, **Assign...** and **Remove** are for more than one destination. Saved for the whole team in `settings\tasks.json`; a server gets them with the next deployment. With the daily check selected: when it runs, and whether its results are fetched when the toolkit starts. With a task of your own selected: the window of that task. |
| **Check** | Asks the ticked servers how every task of the list stands: is it there, does it run, are its script and its settings those of this toolkit, does it send, how did its last run go. Where the daily check of a server has written results this toolkit has not taken in, they are fetched with it. Read-only. |
| **Estimate volume** | For the task that sends events. Counts on the ticked servers what each ticked category would have sent in the last 24 hours, and shows events and megabytes a day by category and by group file, with the busiest server of each category - and by destination where there are several. Read-only: nothing is put on a server and nothing is sent. |
| **Test connection** | For the task that sends events. Each ticked server makes one connection to each syslog server it sends to and closes it again. Nothing is sent. UDP has no connection to try. |
| **Deploy and start** | Puts the script and its settings on the ticked servers, registers the task and starts it. On a server that has the task already, the script and the settings are replaced and the task goes on where it stopped. A server that sends to two destinations gets a task for each. The daily check and a task of your own run once at the deployment, and from then on by their schedule. |
| **Start**, **Stop** | Stop stops and disables the task: it sends nothing, or does not run, until Start. Its files and its place in the event logs stay. Start enables and starts a task that was stopped. Stop means every task of this kind on a server; Start those of the server's destinations - a task that is left from a destination that is not the server's any more is not set going again. |
| **Remove** | Stops and unregisters the task and removes its folder from the server - every task of this kind the server has. With the folder go the results of the daily check, or what the runs of a task of your own wrote there. |
| **Report** | The task, its destinations where there are several, the group files, every server and the categories as a page, with a CSV file per table. For the daily check and a task of your own: the task and when it runs, the group files, and every server with its last run - for the daily check also the checks it runs. |
| **Add task...**, **Remove task** | Above the list of tasks. **Add task...** opens the window of a new task of your own; **Remove task** takes the selected one out of the list (*Tasks of your own*, below). |

**Deploy and start, Start, Stop and Remove change a server.** Each asks for a change record (Settings tab, action
*Scheduled task*, required by default) and a Yes/No naming the servers (No is the default), then the pre-action
confirmations where the Settings tab asks for them before a command that may change a server. Each is written to
the change log, and on the server to Application event 950 and `C:\WinRMToolkit\change-log.txt`. Such a call
cannot be given up on: only its time limit ends it, and a server it ended on is recorded as "the change MAY HAVE
BEEN MADE" - check it before trying again. A check of the same servers follows every change by itself.

Before a deployment, in this order:

1. A destination is for the ticked servers, and each such destination names a syslog server and has at least one
   category ticked. A ticked server that no destination is for is left out.
2. The script may be deployed. It is read with the PowerShell parser, never run on this PC, and refused when it is
   not valid PowerShell, when its code holds a restart or a shutdown of the server, or when it was changed after
   it was signed. A restart or a shutdown is: `Restart-Computer`, `Stop-Computer`, `shutdown` and the calls of
   Windows that do the same, as a command or anywhere else in the code outside a comment; the `Reboot` method
   asked for by its name; a switch that asks a command for a restart (`-Restart`, `-AutoReboot`,
   `/forcerestart`); and `wusa`, `msiexec`, or `dism` adding or removing a package or a feature, without
   `/norestart` in the same command - such an installer restarts the server by itself when a package asks for
   it. What a script puts together while it runs is not read.
3. A fresh status check: a server that does not answer is left out.
4. Where Trellix is in use: servers where Solidcore is enforcing, or where its mode could not be read, are named and
   need their own Yes - the script is a file Solidcore does not know, and it may refuse the script when the task
   starts. The toolkit never changes the Solidcore mode.
5. Each server tries one connection to each syslog server it is to send to (tcp and tls). Servers it fails on are
   named, with the destination, and need their own Yes: deployed all the same, the task keeps trying. No leaves
   such a server out altogether.
6. The change record and the confirmation. It names each destination with how many servers get it, and says where
   a task is removed with the deployment: one that is left on a server from a destination that is not the server's
   any more. Such a server is asked once more before the question, and the task goes last: a server on which the
   deployment did not go through keeps it.

The daily check and a task of your own have no destination: steps 1 and 5 are not theirs, and the confirmation
says what will run, and when.

What a deployment leaves on a server:

| Where | What |
|---|---|
| `C:\WinRMToolkit\tasks\EventsToSyslog\` | `Send-EventsToSyslog.ps1`; `config.json`, where to send and the event queries of the ticked categories; `deployed.txt`, what was put there, when, by whom and under which change, with the SHA256 of each part; and the script's own `state.json` (where it stands in each event log, what it has sent) and `sender.log`. The staging folder lets in SYSTEM and administrators only. |
| `\WinRMToolkitTasks\EventsToSyslog` | The scheduled task: SYSTEM, started when the server starts and looked at again every five minutes, so a script that has ended is started again. It starts PowerShell with the text of the script read from the file, as the install tasks do, so an execution policy that refuses unsigned script files does not stand in its way. |
| `C:\WinRMToolkit\tasks\EventsToSyslog-2\`, `\WinRMToolkitTasks\EventsToSyslog-2` | The same for a further destination: folder and task end with the number the destination has in `settings\tasks.json`. The destination the list began with has the names without a number; the number of a destination that was removed is not used again. |
| `C:\WinRMToolkit\tasks\DailyCheck\`, `\WinRMToolkitTasks\DailyCheck` | The daily check: `Run-DailyCheck.ps1`; `config.json`, the checks as text with their arguments, and when the task runs; `deployed.txt`; `results.xml`, what the last run found; `state.json`, how it went; `run.log`. The task: SYSTEM, every day at the time of the settings, a run ended at their limit. |
| `C:\WinRMToolkit\tasks\<name>\`, `\WinRMToolkitTasks\<name>` | A task of your own: `Start-CustomTask.ps1`; `<name>.ps1`, its script; `config.json`, the name and the SHA256 of the script, the limit of a run and the schedule; `deployed.txt`; `last-run.txt`, what the last run wrote; `state.json`, how it went; `run.log`, every run. The task: SYSTEM, by its schedule. |

The states, as the last check of each server found them:

| State | Meaning |
|---|---|
| In place | The task runs, its script and settings are those of this toolkit, and it is connected to the syslog server. For the daily check and a task of your own: the last run ended well and no run is overdue; the detail says when it ran, and for the daily check whether its results are in the consoles. |
| Outdated, Settings differ | The task runs with an earlier script, or with earlier settings - or the tasks on the server are not those of its destinations: one is missing, or one is left from a destination that is not the server's any more. Deploy and start puts that right. The daily check is Outdated where the server has an earlier script, or the checks and settings of an earlier deployment; a task of your own says Settings differ where the server has an earlier text of its script or an earlier schedule. |
| Checks failed | The daily check ran, and some of its checks gave no answer: the detail names them. What the others found is fetched as usual. |
| Failing | The last run of the daily check or of a task of your own did not end - it was stopped at its limit, or ended by Windows - or it ended with an error. The detail says which; the server's page has the end of the task's log. |
| Not run yet | The task is on the server and has not run: Start runs it now. |
| Not assigned | No destination is for this server. Where a task is still there, Remove takes it away. |
| Stopped, Not running | The task is disabled (Stop), or it is not running at the moment - Windows starts it again within five minutes. For the daily check and a task of your own, Not running is a run that was due and did not come: a task that runs every day has not started for more than 25 hours and the minutes of its spread and its limit, a task that runs every so many minutes for three times as long. |
| UDP fallback | The syslog server does not answer on TCP: the task sends by UDP meanwhile and goes back to TCP when it answers. |
| Log not read | The Event Log service refused the query of one event log. The other logs are sent. |
| Not read | The toolkit that read this computer was not started with "Run as administrator", or the account that asked a server is not an administrator on it. |
| Not connected | The task runs and cannot reach the syslog server. The events wait in the event logs. |
| Not sending | The task runs, and its script has stopped writing its state. |
| Changed on the server | The script, the settings or the task are not what was deployed, the files of the task are gone, or the task no longer runs as SYSTEM - or the script of a task of your own is not the file that was deployed, or is gone. Look at the server before deploying again. |
| No answer | The server did not answer the latest check. |

A server's page - a double-click on the server in this window, or on the Health tab - shows the task as its last
check found it, the event logs it reads with what was sent from each, the last estimate, the last connection test
and the last change - for each destination where the server sends to more than one. The daily check and each task
of your own that the server has follow: where it stands, when it runs, how its last run went, the end of its log
and the last change - for the daily check also which of its results this toolkit took in. Last, what else the
check found in the toolkit's folder of tasks on the server: a task that is no longer in the list. While no syslog
server is named and nothing of the task that sends events is on the server, the page says nothing of that task.

#### Windows events to syslog

**Which events.** The categories are `data\syslog-events.psd1`. Each is a set of event queries of the kind a Windows
Event Forwarding subscription holds: the event log, the events to send, and events among them to leave out. The
Event Log service works the queries out, so an event that no ticked category selects is never read by the script.
28 categories are the queries of the subscriptions the Australian Signals Directorate publishes with its guidance
*Windows event logging and forwarding*, ticked as ASD enables them: each subscription file says whether it is
enabled, and 13 of the 28 are. That guidance is a publication of its own. The queries are not part of the
Information Security Manual, and where the window, a page or a report names **ASD** as the source of a category,
it means that guidance. Seven categories were added by the toolkit; one of them is ticked, the events the
toolkit itself writes when it changes a server. **ASD defaults** puts all these ticks back, and **Category
guide** shows every category with its event logs, the subscription file it comes from and what it selects.
The guide also gives the addresses of ASD's guidance and of its subscription files, and under **ASD ISM controls**
the controls of the ISM whose text names a kind of event a category selects - event logging of Windows, privileged
and unprivileged access, account and group management, PowerShell, process creation, application control, WMI and
the domain controller - each with its text in the ISM release of the toolkit's catalogue and the categories that
select such events. That a category is sent is evidence for a control, not a rating of it: what a server records
and what the syslog server does with the events are not seen from the toolkit. The list is `Controls` in the same
file.
Add your own in that file. A log that a server does not have is passed over there. **Estimate volume** shows what
the ticks cost the syslog server before anything is deployed, and which category is the loud one. Its figures are
for a day: a log that holds fewer than 24 hours is scaled up from the hours it holds, and so is a count that was
not finished in the minute a server is given. A count that found nothing in that time is listed under **Not read**
as *not counted in the time allowed*, never as none.

**Where to.** A server name or address, a port (514) and a protocol. The events go from each server straight to the
syslog server; none passes the PC the toolkit runs on.

| Protocol | How it sends |
|---|---|
| tcp | One line per event over one connection, opened again when it breaks. Not encrypted. A break shows only at a later write: the events of the last moments before it may not have arrived. |
| udp | One datagram per event, cut to **UDP message at most** (4,000 bytes unless it is changed). Not encrypted, and nothing tells whether it arrived. |
| tls | As tcp, inside TLS 1.2. The certificate of the syslog server must be valid, on each server, for the name entered (the server name when none is), or be the one certificate whose SHA256 is entered. |

**UDP when it does not answer** (on by default, for tcp and tls): after three failed connections the task sends by
UDP, tries the connection again once a minute, and goes back to it when it answers. The window shows such a server
as *UDP fallback*.

**More than one destination.** **Settings...** lists the destinations of the task: for each its name, where it
sends to, the form of a message, how many categories are ticked, who it is for and how many servers that makes;
under them, the group files with where their servers send to. **Add destination...** opens the window of a new
one, then its Assign window. The destination is added when both are closed with **OK**; **Cancel** in either adds
nothing. A new destination is for no server until it is given some: **OK** in the Assign window with nothing
ticked adds it that way. Every destination needs a syslog server: **OK** without one keeps its window open and
says so. A destination is known by its name, or by its syslog server where it has none; two for the same syslog
server need a name to tell them apart.

**Assign...** says who sends to the selected destination. On the left are the group files, a tick box each:
ticked, every server of the file sends to it; under them, *Every other server*. Select a group file and its
servers are listed on the right, a tick box each: ticked, the destination names that server. Each row says where
its server sends to as the window stands, and each group file how many of its servers are named. The **Server**
box ticks a server by its name - a part of the name is enough while one server has it - and shows its group file.
A group file or a server may be given to more than one destination. The most specific decides where a
server sends to: the destinations that name the server; else those ticked for a group file that lists it; else
those for every other server. A group file that is to send to a second syslog server as well as the first is
ticked for both.

A server sends to two destinations at most. **OK** in the Assign window with a third for any server keeps the
window open and names the server. Where a change to the group files brings a third about later, the server sends
to the first two of the list, and its row says which is left out.

Each destination of a server is a scheduled task of its own there, with its own syslog server, ticked categories,
form of a message and limits, and its own place in each event log. A copy goes to each: an event that both select
is sent to both, and a syslog server that does not answer never holds up the other. Each task reads the event logs
for itself, so a server with two destinations reads them twice.

**Remove** takes a destination out of the list and changes nothing on a server: a server that has its task goes on
sending there. Its row says *Settings differ* until the next **Deploy and start** on that server - which removes
the task that is left once the task of its destination is there, and says so before it does - or *Not assigned*
where no destination is for the server any more: **Remove** in the Task Scheduler window takes the task away
there. The same holds for a server that a destination is no longer given to. The settings of version 2.5, one
syslog server for every server, are read as one destination for every other server; a server that has the task
stays *In place*.

**What a line looks like.** A syslog header - RFC 5424, or RFC 3164 for a server that takes only the older form -
and the event in the form picked under **The event as**. The header carries the time, the full name of the
computer, the provider and the event id; the severity follows the event's level, and for an audit event whether it
failed. Pick the form that the system reading the lines knows already:

| The event as | What a line holds | Who reads it |
|---|---|---|
| json | One JSON object: `EventID`, `Channel`, `Provider`, `RecordId`, `Level`, `Task`, `Opcode`, `Keywords`, `Computer`, `UserSid`, `ProcessId`, `Time`, and under `Data` every value the event carries, by its name | Any receiver that reads JSON |
| keyvalue | The same names and values as `name=value` pairs | A receiver that splits a line into pairs |
| snare | The line a Snare agent writes: `MSWinEventLog`, then fourteen values with a tab before each | A receiver with a parser for Snare lines |
| xml | The event's XML as Windows renders it, on one line | Splunk: the Splunk Add-on for Microsoft Windows reads this text under the source type `XmlWinEventLog` |
| cef | The Common Event Format of ArcSight: a header of seven parts, then `name=value` pairs | Cortex XSIAM, whose Syslog Collector reads CEF by itself; ArcSight; other receivers that read CEF |

By product, as **Format guide** in the settings window has it, with one event in each form:

| Product | The event as | On its side |
|---|---|---|
| Splunk | xml | The Splunk Add-on for Microsoft Windows, with the source type `XmlWinEventLog` set on the input. Splunk does not say how the add-on takes the syslog header in front of the XML. |
| Cortex XSIAM | cef | The Syslog Collector of the Broker VM, with the format CEF. It takes the syslog header off, makes a field of every key and puts the events in a dataset named after vendor and product. The rules Cortex ships for Windows events are written for its own agent and for Windows Event Collector. |
| Snare Central, or a parser for Snare lines | snare | A parser for Snare looks for `MSWinEventLog` and counts the values behind it. |
| Microsoft Sentinel | cef | A Linux log forwarder with the Azure Monitor Agent and the connector *Common Event Format (CEF) via AMA*: the events land in the table `CommonSecurityLog`. Any other form lands in the table `Syslog` as text. |
| IBM QRadar | snare | The log source type *Microsoft Windows Security Event Log* with the protocol Syslog, which IBM names for Snare and other third-party Windows agents. |
| ArcSight | cef | CEF is ArcSight's own format; vendor, product and the class of an event are written as ArcSight's own connector writes Windows events. |
| Another receiver | json or keyvalue | json where it reads JSON, keyvalue where it splits a line into pairs. The names are the toolkit's own: the fields are mapped there once. |

The description Event Viewer shows can be added (**Add the description of the event**); it makes a line much longer
and costs the server more work for every event. One logon in each form - each is one line, shortened here:

```text
json      <110>1 2026-12-14T03:21:07.123456Z app01.corp.example Microsoft-Windows-Security-Auditing 624 4624 -
          {"EventID":4624,"Channel":"Security","Provider":"Microsoft-Windows-Security-Auditing","RecordId":812345,
          "Level":"Audit Success", ... ,"Data":{"TargetUserName":"svc-backup","LogonType":"3", ... }}

keyvalue  <110>1 2026-12-14T03:21:07.123456Z app01.corp.example Microsoft-Windows-Security-Auditing 624 4624 -
          EventID=4624 Channel=Security ... Level="Audit Success" ... TargetUserName=svc-backup LogonType=3 ...

snare     <110>Dec 14 14:21:07 app01.corp.example MSWinEventLog<tab>1<tab>Security<tab>812345<tab>
          Mon Dec 14 14:21:07 2026<tab>4624<tab>Microsoft-Windows-Security-Auditing<tab>N/A<tab>N/A<tab>
          Success Audit<tab>app01.corp.example<tab>Logon<tab><tab>An account was successfully logged on. ...
          <tab>812345

xml       <110>1 2026-12-14T03:21:07.123456Z app01.corp.example Microsoft-Windows-Security-Auditing 624 4624 -
          <Event xmlns='http://schemas.microsoft.com/win/2004/08/events/event'><System> ...
          <EventID>4624</EventID> ... <Channel>Security</Channel> ... </System><EventData>
          <Data Name='TargetUserName'>svc-backup</Data><Data Name='LogonType'>3</Data> ... </EventData></Event>

cef       <110>1 2026-12-14T03:21:07.123456Z app01.corp.example Microsoft-Windows-Security-Auditing 624 4624 -
          CEF:0|Microsoft|Microsoft Windows||Microsoft-Windows-Security-Auditing:4624|Logon|3|rt=1797218467123
          externalId=4624 cat=Security dvchost=app01.corp.example dvcpid=624 outcome=success ...
          TargetUserName=svc-backup LogonType=3 ...
```

* **snare** has a header of its own - the time, the full name of the computer, `MSWinEventLog` - so the header
  that is picked does not apply, and the description is always read: it is the last value but one. The values in
  their order: criticality (0 to 4), log, record number, time, event id, provider, account, kind of account, kind
  of event, computer, category, data (empty), description, record number. Both times are the server's own time.
  The account is the name Windows gives for the SID the event carries (`CORP\name`): Windows is asked once for
  each SID - for a domain account it asks a domain controller - and the answer is kept for an hour. A SID that
  has no account is written as it is. An event that carries no SID says `N/A`; that is so for most events of the
  Security log, whose accounts are among their values and in the description. The kind of account is always
  `N/A`. The other forms keep the SID (`UserSid`).
* **xml** keeps the event as it is; a line break or a tab inside a value is written as a character reference.
  With the description, a `RenderingInfo` element holds it, as in an event that was forwarded with its text.
  Splunk does not know by itself what arrives at a network input: the source type is set on the input there.
* **cef** names Microsoft and Microsoft Windows as vendor and product, the provider and the event id as the class
  of the event, the category as its name, and a severity of 1, 3, 5, 7 or 9. Then `rt` (the time in milliseconds
  since 1970), `externalId` (the event id), `cat` (the log), `dvchost`, `dvcpid`, `outcome` for an audit event,
  `Provider`, `RecordId`, `Level`, `Task`, `Opcode`, `Keywords`, `UserSid`, and every value of the event under its
  own name; the description, when it is added, is `msg`. Such a name begins with a capital letter and holds
  letters, digits and `_` only; one the line holds already gets a number behind it (`Level2`). A value that is
  empty is left out. With an RFC 3164 header, `CEF:` follows the name of the computer.

Each form follows what its vendor publishes; none was tried against the product it is meant for. What a SIEM makes
of the lines - its fields, its ready-made rules - is to be looked at there before the form is relied on.

Lines are sent as UTF-8. A json or keyvalue line holds ASCII only, any other character as `\uXXXX`; the other three
keep such a character as it is. A line of more than 8,000 bytes - by UDP of more than **UDP message at most**,
4,000 bytes unless it is changed (480 to 8,000) - loses its description first, then its longest values are cut,
and it says so: `Truncated` in a json, keyvalue or cef line, `...[truncated]` at the end of a cut value in xml.
In a snare line only the description is cut, and `<truncated N bytes>` ends it. An event's XML is the longest of
the five forms: one that is still too long loses its last values, and a comment in their place says how many
(`<!--truncated: 13 values left out-->`). A logon event's XML, around 2,000 bytes, fits in 4,000 and not in
1,400. The limit by UDP also holds while a tcp or tls task has fallen back to UDP. A datagram of more than about
1,400 bytes travels in parts on an Ethernet network; where something on the way does not let the parts through,
1,400 as the limit keeps every message in one piece, cut where it is longer.

**Nothing is lost while the syslog server is away.** The script keeps, per event log, the number of the last record
it dealt with; the Windows event log is the buffer. While no connection can be made nothing moves on, and the events
are sent when it is back. Two limits keep an outage from ending in a flood: at most 200 events a second are sent
(**Events a second at most**), and an event older than 24 hours is counted and not sent. Records that left a log
before they were read are counted as a gap, shown on the server's page. On a server the task first starts on, only
what is written from then on is sent - also while the syslog server cannot be reached yet - unless **Older events
at the first start (hours)** says how far to go back. A connection that breaks while events are being sent shows
at a later write only: the lines of the last write that went through are sent again with the rest, so the syslog
server may hold those few twice.

**Heartbeat.** Every ten minutes the task sends a line of its own with its counts. A syslog server that hears
nothing from a server for longer knows that the task there has stopped. The line has the form of the others: as
a snare line and as xml its log and its provider are `Send-EventsToSyslog`, and as cef it names the toolkit and
that script, not Windows, as vendor and product.

**The Security console.** SEC-LOG-01 (security events forwarded to a central facility) passes on the task's
evidence when no Event Forwarding subscription and no forwarding agent is found: the last check found the task in
place, connected by tcp or tls, and reading the Security log. Sent by UDP it is amber: nothing tells whether an
event arrives. Where a server sends to more than one destination, one such task that is connected is enough, and
the evidence names each syslog server a task is connected to.

#### Daily check

**What it does.** Once a day the task runs, on the server itself and over no network, the checks the consoles run
over WinRM: status, inventory, software, health, agents, settings, the configuration points of the SOE standard
where it names some, security policy, Group Policy, licensing, server roles and the network reading - and, on a
domain controller, the directory. They are the same checks, with the settings of the toolkit that deployed the
task: the deployment hands them to the script in its `config.json`, so no copy of the toolkit is put on a server.
The checks only read. Each runs by itself, for ten minutes at most (the directory eight): one that fails or does
not end takes no other with it, and the row of the server then says *Checks failed* with their names.

**Where the results go.** They stay on the server, in `results.xml` in the folder of the task: the server sends
nothing anywhere. The file is written again after every check of a run, so a run that is stopped at its limit, or
that ends with a shutdown of the server, leaves the answers it had. The toolkit fetches the file over WinRM - with every **Check** in this window, and by itself a
moment after the toolkit starts, from the servers that have the task by their last check. The fetch at the start
is an action of the window like any other: the buttons wait meanwhile, **Stop waiting** ends it, and it asks for
no account - a server the account in use cannot read is left for the next **Check**. The switch **Fetch the
results when the toolkit starts** in **Settings...** turns it off, and a copy of the toolkit that runs as the
spoke never does it. What is fetched goes into the table every console paints from, each check with the moment
the server ran it - reckoned from the server's own clock at the fetch, so a clock that is wrong there does not
move it. The newer result of each check wins: a check made from a console since the run stays. A file that was
taken in is not fetched a second time. The file is read as data, never run, and one that was written on another
computer is refused.

**The Networks console** adds up the connections of every check (see *Networks console*). The reading a daily
check brings counts like any other: a server with the task adds a reading a day, so a connection that is open only
now and then is found without a press of a button.

**Settings...** with the daily check selected: the time of day, by the clock of each server; the minutes the
start is spread over - each server starts at a moment of its own within them; the minutes after which a run is
stopped; and the switch for the fetch at the start. They are saved for the whole team in `settings\tasks.json`. A
server keeps the time and the checks it was given until the next **Deploy and start**, and its row says *Outdated*
meanwhile - after a change of these settings, of a setting one of the checks reads (Settings tab, the SOE
standard), or of the toolkit's version. A run that was due while the server was off starts when it is up again.

A server marked `winrm: no` is not given the task: nothing is sent to such a server. Its own self-check does the
same work there (see *Saved results, servers without WinRM, the self-check and the spoke*).

#### Tasks of your own

**Add task...** opens the window of a new task: its name, what it is for, when it runs, and its script - written
or pasted into the box, or put there from a file with **Insert file...**. **Check script** reads the script with
the PowerShell parser and never runs it. **OK** saves the task for the whole team: the script as
`tasks\custom\<name>.ps1` in the toolkit folder, the rest in `settings\tasks.json`. The task is then a row of the
list like the two that ship: select it, tick the servers, **Deploy and start**. **Settings...** with such a task
selected opens the same window on it. Its name stays as it is: it is the name of the scheduled task and of its
folder on the servers.

| Box | What it takes |
|---|---|
| Name | 3 to 40 letters, digits, `-` or `_`, beginning with a letter. Not a name that begins like a task of the toolkit (`EventsToSyslog`, `DailyCheck`), and not one that ends with `-` and a number. |
| What it is for | A line for the list of tasks, 120 characters at most. |
| Runs | *every day at* a time of day, by the clock of each server; *every (minutes)*, 5 to 1440; or *at every start of the server*. |
| Stop a run after (minutes) | 0 to 1440; 0 is no limit. A run that goes on for longer is ended, with everything it started. |
| Script | 256 KB at most. Refused when it is not valid PowerShell, or when its code holds a restart or a shutdown of the server (step 2 of *Before a deployment* lists what counts: an installer of Windows needs `/norestart` in its command) - when the task is saved, and again before every deployment. |

**On a server** the script runs as SYSTEM, in a PowerShell of its own that `Start-CustomTask.ps1` starts from the
text of the script. Whatever it writes - output, warnings, errors - is kept in `last-run.txt` in the folder of the
task, and `run.log` keeps every run with the last 40 lines of what it wrote. A run has failed, and the row of the
server says *Failing*, when the script ends with an exit code other than 0 (`exit 3`), when it stops at an error
(`throw`, or any error under `$ErrorActionPreference = 'Stop'`), or when it is stopped at its limit. An error the
script writes and goes on from does not fail the run: it is in `last-run.txt`. The script is started only while
it is the file that was deployed: its SHA256 is in the `config.json` of the task, and a file that reads otherwise
is not started - the row of the server then says *Changed on the server*. A start while a run is still going
ends at once.

**A change** of the script or of the schedule reaches a server with the next **Deploy and start**; its row says
*Settings differ* until then. Signing (`Sign-Toolkit.ps1`) adds to the text of a script, so the servers that have
it say *Settings differ* afterwards and are deployed again. A script that was changed after it was signed - in
the window of the task too - is refused until it is signed again, like every script of `tasks\`.

**Remove task** takes the selected task out of the list after a Yes. Its script stays in `tasks\custom\`. The
button waits while a server has the task by its last check: **Remove** takes it off the servers first. A task
that is on a server and not in the list is named on the page of that server; **Add task...** with the same name
brings it back into the list.

`tasks\custom\` and `settings\tasks.json` are the team's own and git-ignored. Whoever can write to them decides
what runs as SYSTEM on the servers such a task is deployed to - as with every script of the toolkit folder.
`CustomTasksFolder` in `lib\01-Config.ps1` names another folder for the scripts.

## Settings console

One page, saved together with **Save settings** into `settings\settings.json` (git-ignored; only what differs from the
defaults in `lib\01-Config.ps1`). Save first lists every change, and names the ones that weaken a safeguard - then
*No* is the default answer. Every saved change is written to the log with who made it. **Undo unsaved changes** shows
the settings in use again; **Restore defaults...** fills the page with the defaults (saved only with Save settings).

| Box | What it sets |
|---|---|
| Before any change: the pre-action confirmations | One row per product or task in use here - VMware snapshot and Trellix Solidcore Update Mode by default, Airlock offered but off. Each ticked row is a Yes/No pop-up naming the servers, asked in the list's order before every OS patch install, software install / update and removal (and before a command that may change a server, when The Commands console box says so); No stops the change. Add step, Remove step, Move up / down. |
| Change records | The change management system (filled in every time), the fields that must be filled in, and per action: change record required / change record or maintenance / not recorded (see Change records). |
| The running log and the log files | Whether the window shows the command (CMD) and reasoning (WHY) lines - the log file always has them - its size, and how many days of log files to keep (0 = all; applied when you save and at every start). |
| Warnings and safety limits | Free space that refuses or warns, how long an OS patch install is watched, whether it is watched at all after PATCH IT! (`AutoCheckInstalls`, the box on the tab), PendingFileRenameOperations as a pending reboot, staging clean-up, the Trellix Solidcore guard (`RequireSolidcoreUpdateMode`), whether this window shares its session with the others (`ShareSessions`, see Several windows, several administrators) and whether it sends and gets their messages (`SessionMessages`), how long a check waits for a server that does not answer (`SilentServerSec`, 180 s: the server shows as unreachable with that reason and the others carry on - a down or wedged server, or one the account gets no answer from, no longer holds a 35-server check for ten minutes; a check with a limit of its own, such as Impact, gives each server that long instead; never applied to an install), whether Trellix is used here at all (`TrellixInUse`: off takes its columns, boxes, buttons, warnings and confirmation away), whether the Trellix Agent services box starts ticked (`StopTrellixAgentForInstall`, off by default), the operator name. |
| The Software console | The software install timeout, and how many packages it shows at once (see A big library). |
| The Commands console | How long a command may run, how much of each server's answer is kept, and whether a command that may change a server also asks the pre-action confirmations (off by default: it always asks for the change record and its own confirmation). The changes of Task Scheduler follow the same switch. |
| Health warning thresholds | The thresholds of the Health checks (disk, memory, processor and its sample length, uptime, event log, failed logons, scheduled-task failures, certificates, time, dormant and unknown software, Group Policy refresh, and the hardware line: logical processors, memory and the one-thread speed score a server should have). |
| The Security console: GPO recommendations | How far back the impact checks look in the event logs (`ImpactDays`). |
| The Networks console | How long a connection that no check has seen again stays in the tables (`NetworksKeepDays`, 90 days), whether the Migration view and the strategy of an application are shown (`NetworksMigration`, off by default), and the public address ranges your network uses inside (`NetworksInsideRanges`, none by default): ranges such as 198.51.100.0/24, or single addresses, with `;` between, /8 or narrower. An address in one counts as a private one - DNS is asked for its name, Find hosts may ask its host whether it is online, and the map draws it with the private ones. |
| The Shared Links console | Within how many days a licence or a support contract counts as ending soon (`PortalLicenceWarnDays`, 60 days). |

Not on the page, by design: the integrity guards `RequireValidSignature` and `AllowUnknownTargetBuild`, the WinRM port
and the session open timeout, the folders, the query windows and intervals (`LogonFailWindowHours`, `MaxEvents`, `SoftwarePollSec`,
`ProgressEverySec`, `ProgressDetailEveryMin`, `MaxRsopSettings`, `AnalysisHoursBack`, `RebootCheckAfterSec`, `RebootCheckEverySec`,
`RebootWatchMin`, `RebootGraceSec`, `NetworksMaxRules`, `NetworksMaxPeers`), the default SOE standard name and the fleet caps -
those change in `lib\01-Config.ps1` only. A hand edit of `settings.json` that does not
fit its setting is skipped at start-up with a warning in the log, and the default stays.

## About

![The About tab](images/screen-about.png)

*The About tab, from its top: the version, this copy's folder and the account it runs as, what the toolkit is, and
the consoles. Further down it shows how the scripts load on this PC and the code signature of every script.*

The About tab shows the version, the author and the support address (**Copy support email** puts it on the
clipboard), the source code link (<https://github.com/fusetech-labs/airgap-winrm>; **Copy GitHub link** puts it on the
clipboard - the tool itself never opens it or sends mail), the consoles, this copy's folder, PowerShell version,
language mode and execution policy, where the settings and logs are, and the code signature of every script.

### Migrating from a previous version

A new version arrives as a folder of its own - `C:\airgap-winrm-toolkit v2.5\` beside
`C:\airgap-winrm-toolkit v2.4\`, say. **Migrate from a previous version...** on the About tab brings what a site
built up in the previous folder into this one: the server lists, the patch library, the software library, the
security profile and tailoring, the SOE standards, the settings, the applications and the links the team keeps,
the saved results and the change log (`lib\71-About-Migration.ps1`). It is not offered on a copy for a server.

Five rules hold throughout:

- **The previous folder is only read.** Nothing in it is changed, moved or deleted, so it still starts as before.
- **Nothing of it is run.** Its version is read from the text of its `lib\01-Config.ps1`, its files are read as
  data. No script and no file of `lib\` is copied.
- **Only what is ticked comes across.** Where a ticked item replaces a file here, the file that was here is first
  kept in `state\migration\<time>\replaced\`, under its own path.
- **This version reads everything again.** What the previous version had worked out about its data - the vetting of
  a patch file, say - is not taken over.
- **One step goes to the servers, and it asks first.** Where the previous version kept another folder on the
  servers, the migration offers to run `Remove-OldToolkitFolder` on them (*Afterwards*, below). Nothing else
  contacts a server: what else needs the servers is listed at the end and never started.

**The folder.** The box starts with the toolkit folder beside this one that holds the newest older version; type
another or use **Browse...**, then **Compare**. Refused, each with its reason: this copy's own folder, a folder
inside it or around it, a folder that is not a toolkit folder, a copy for a server, a version newer than this
one, and a folder whose version cannot be read or is not a version number - data goes from an older version to a
newer one, never back, and a folder has to show that it is the older one. The line under the box gives the version found and what is worth knowing first: the same version as this copy,
windows of the previous version that still look open, other windows that have this copy open.

**The steps.** One step per kind of data that the previous folder holds. Every row says in its first cell how the
item compares with this copy - **Not here yet**, **Same** (green: in place already, it takes no tick) or
**Differs** - then the date and size on both sides and what differs. The heading counts them and says what the
ticks of the step need: *Ticked: 11 (14.2 GB to copy; 80.0 GB free on D:\)*. A double-click on a row opens it in
full: the settings that change here and those that weaken a safeguard, the fields of a package entry side by side,
the servers only one of two lists names, the tailoring rules, the applications and the links of the team's files.
**Tick all**, **Untick all**, **Back** and **Next**
move through the steps; nothing is copied before the last one.

| Step | What is offered | Ticked to start with | How it comes across | Read again by this version |
|---|---|---|---|---|
| Server lists | Every group `.txt` file of the root folder | A list that is not here; of two that differ, the newer one - and always when the list here names no server (the samples). Never a file with more lines that are not server names than lines that are | The file | The lists are read: servers counted, lines that are not server names for this version |
| Patch library | Every file under `patches\` (not the vetting cache, not a download in progress) | A file that is not here. Same name and size is **Same** | Copied, never moved | Each `.msu` and `.cab` is vetted by this version - target, signature, SHA-256 - and the hash held against the one the previous version had recorded |
| Software library | The packages of the previous `data\software-packages.psd1`, and every file under `software\` | A package this catalogue lacks. A package that **Differs** is not ticked: a new version may ship a corrected entry | A package through this version's rules for an entry and its own writer, with a comment line saying where it came from; the files copied | The software scan: which package offers each installer, its signature, what is blocked, what no package claims |
| Security profile and tailoring | `security\profile.json`, `security\tailoring.json` | Not here, or newer there. Never a file that cannot be read as JSON | The file | Classification and target; tailoring rules that name a check this version does not have, a group or server no list names, or are past their review date |
| SOE standards | `soe\*.json` | Not here, or newer there. Never a file that cannot be read as JSON | The file | Each standard through this version's reader; items of a type it does not know |
| Settings and open install runs | `settings\settings.json`, `software-shown.json`, the team's `applications.json`, `portals.json` and `tasks.json`, each administrator's list of accounts (`accounts\`), the install runs the previous version still notes as open | The settings when this copy has saved none, or older ones; a team file or a list of accounts that is not here, or newer there - never one that cannot be read as JSON; the runs not noted here | The settings never as a file: each value goes through this version's rule for that setting and is saved by the Settings tab's own writer. The team's files and the lists of accounts as files. A run is noted only where this copy notes none for its server | What was not taken (not a setting of this version, a value that does not fit), what weakens a safeguard against the settings in use; the applications and the links as this version reads them - applications that name a server no list here names, links that hold no web address |
| Saved results | `state\servers\<server>.xml` | A server without results here; a server with a newer result there | Never copied over what is here: taken in the way **Import results** does, check by check the newer result is kept | - |
| Change log, logs and reports | `changes\change-log.csv`; `logs\`, `reports\`, `signing\` | The change log, when it can be read as one. Logs, reports and signing requests are not | Change records that are not here are added in order of time, nothing here is removed. Of the others only files that are not here: one that is here is never replaced, and one of the same name that differs is named in the row and in the report | - |

Never brought across: the scripts, the catalogues in `data\` (apart from the package entries above),
`settings\spoke.json`, the vetting caches, and the sessions, locks and copies for a server under `state\`.

**The copy.** The last step shows per step what is ticked, how much there is to copy and how many files it
replaces here, with the room on the disk it goes to. Where that is **not enough room**, **Copy the ticked items**
stays grey. A press asks once, naming both folders. A file is copied beside its place and its length checked
before it takes its name, so a copy that breaks off leaves this folder as it was; an item that fails is reported
and the rest goes on. A read-only mark on a file is not carried over. The window cannot be closed while it copies.

**Afterwards** the lists, the libraries and the saved results are read again as **Reload lists + patches** reads
them.

**The folder on the servers.** Where the previous version kept its folder on the servers at `C:\PatchStaging` -
every version before 2.5 - the migration then asks whether to run `Remove-OldToolkitFolder` on the servers of the
lists (*The folder of a version before 2.5*, Commands console). The question names both folders and counts the
servers by list. Answered **Yes**, a change record is asked for (action *Command (may change)*), then the
pre-action confirmations if the Settings tab asks them for commands, and the command runs on every server of the
lists the way the Commands tab runs it: recorded on each server, one row per server in the change log, every
answer in the output pane of the Commands tab. A server marked `winrm: no` is not called. Answered **No**, or
without a change record, nothing is sent to a server, and the folder is a line of what is left for the
administrator. There is no question where both versions keep the same folder.

**The report** opens last. It is saved as `reports\Migration-<time>.html`; the log carries the start, the outcome
and each point left for the administrator under `MIGRATION`. The report has up to five parts:

- **Left for the administrator** - what needs the servers, or a hand. Listed, never started:
  - servers whose results an older version collected: the check buttons of each console to run on them;
  - install runs the previous version had open: a status check on those servers records how each ended;
  - settings that changed: those the servers are asked with apply from the next check;
  - values of `lib\01-Config.ps1` that differ from the previous version's and are not on the Settings tab, and
    files of `data\` that differ: this version's are in use, so a change made by hand there has to be made here again;
  - product names the previous software catalogue protects from UNINSTALL and this one does not
    (`ProtectedProducts`): one added by hand there is added here by hand;
  - logs and reports of the same name that differ here: the previous folder holds the only copy of its own, so that
    folder is kept, or the files are copied by hand under another name;
  - scripts that carried a code signature there and carry none here;
  - copies for a server written from the previous folder: each still works from that folder, so they are written again;
  - other windows that have this copy open: they read lists and settings at their start;
  - the folder the previous version kept on the servers: where `Remove-OldToolkitFolder` was not run, the servers
    it was not done on, and a task of Task Scheduler that still starts from the old folder.
- **The previous folder on the servers, by outcome** - only when the command was run. One row for each outcome,
  with how many servers gave it and the first twelve of them by name: **Removed**, **No old folder**, **In use**,
  **Not done**, **Left in part**, **Failed**, **No answer in time**, **No answer**, **Not called**.
- **Read again by this version** - one row per item, as the table above says.
- **Brought across** - every ticked item with its outcome, and where the file it replaced is kept.
- **Not ticked: as it is here** - what differed and was left.

Compare the same folder again at any time: what was brought across reads **Same**.

## Reports

Each Report button writes `reports\<Console>-<yyyyMMdd-HHmmss>.html` (banner in the console colour, operator and time,
notes, the summary table, one table per section, a filter box, a click on a column heading to sort, inline CSS) and
one CSV per section (UTF-8 with BOM,
data only; a cell that starts with `=`, `+`, `-`, `@` or a tab is prefixed with an apostrophe so Excel never runs it as a
formula - unless the cell is just a number, such as -0.5). Reports contain host names, the local Administrators membership, the name of the renamed built-in
Administrator, the account strings from failed logons, the WinRM account's user name when an account is set for all
servers, and findings: treat them as internal.

## Several windows, several administrators

Several administrators log on to the one management server and start the same toolkit folder, and one administrator
often has several windows open, one per group of servers. From 2.4 the windows see each other through small files in
the folder they share (`lib\15-Sessions.ps1`); nothing is sent anywhere and no server is asked.

**One folder for everyone.** The windows see each other only when they are started from the same folder: one copy of
the toolkit on the management server - `C:\airgap-winrm-toolkit v2.5\`, say - that every administrator starts, each
with the right to change files in it. Copies in separate folders share nothing, neither sessions nor locks. That
holds for a new version in a folder of its own too: everyone moves to it together, and the About tab brings the
data of the previous folder across (Migrating from a previous version, above).

**Who is here.** Every window lists itself in `state\sessions\` and rewrites a heartbeat every ten seconds. The mark
at the top right of every console shows each user, the number of their windows and what they are doing - **you 2 |
alice 1 busy | bob 1 idle** - and, when servers are being updated, how many locks are yours and how many are
others'. Its light blinks at every look at the shared folder; khaki means the folder could not be read or written. A
click opens the *Sessions and update locks* window: the open windows, the update locks and, under them, the messages
(below). The window stays open beside the consoles for as long as it is wanted, and it opens while an action runs. A
window that ended without closing (the Task Manager, an error) is recognised by its process and drops off the list.

A window whose account may not write into the toolkit folder - one that is not elevated, in a folder only
administrators may change - shows **NOT LISTED** in khaki at the front of the mark. It still sees the other windows,
their locks and their results, and leaves a server another person holds alone; but the others do not see it, and it
writes no lock for what it updates. The log says so once, as it does for the log file it could not write.

| State | Meaning |
|---|---|
| active | the window was in front within the last five minutes |
| idle 12 min | it has not been in front for that long |
| busy | an action is running in it (the page names the action) |
| not responding | no action is running and its heartbeat is late |

**Another window.** While an action runs in a window, what changes something waits for it. **New window**, left of
the mark on every console, starts a second window of the toolkit to go on working in: a PowerShell of its own, from
the same folder, started the way this one was - the same account and rights (the toolkit never elevates), the same
execution policy for the session. It takes some seconds to appear, as the first did, and it is a session like any
other: the mark counts it (**you 2**) and the update locks keep the two apart. Accounts set in one window stay in
that window. The button is never greyed out; in a window too narrow to hold it beside the console's title it is not
shown.

The same is offered whenever something has to wait for the running action - a details page asked for in the middle
of an install, say. A small window names what waits and for which action, with **Open another window** and
**Close**. It holds nothing up: the action goes on behind it, and it goes by itself when the action ends. The line
in the log is written as before. Should the new PowerShell end at once - the scripts refused by a policy, say - the
log of the window that started it says so ten seconds later. A copy for a server has neither the button nor the
offer.

**The update lock.** A change that belongs to an update takes the lock of each server first: PATCH IT!, STAGE ONLY,
INSTALL / UPDATE, UNINSTALL, Reboot (ticked) and the Trellix Agent buttons, in both consoles. The lock stays while
the update is open on the server - an install still running, a reboot still pending, whether Windows asks for it or
a software install ended with "restart needed" - and is lifted when a status check shows nothing open any more: the
server has rebooted. Any window that reads that status lifts it. A server the action did nothing on - held back by
the plan, or stopped at a confirmation - gets its lock back when the action ends, and so does a lock taken for STAGE
ONLY, a reboot or the Trellix Agent buttons. A lock that an earlier update left open stays through all of these.

* The **In use** column of the O/S Patching and Software grids, third from the left, says who holds a server and why:
  **you: reboot pending**, **you (other window): Install**, **alice: installing KB5131085**. It is rewritten in place
  the moment a lock is taken or lifted, in every window, the one that runs the action included.
* The same person carries on from any of their windows: the lock moves to the window that acts.
* Another person's update action leaves a held server out and goes on with the rest. A pop-up names the holder and
  asks whether to take the servers over; the default answer is No. A take-over is logged as **UPDATE LOCK TAKEN
  OVER** with both names. It is the way out when a lock was left behind by an error, and the only way past a window
  that is in the middle of an action on the server.
* Checks, audits, reports and the Commands console are never held back by a lock.

**What another window found.** Results another window writes into `state\servers\` are taken in by themselves: a
timer looks at the time of three folders every three seconds and reads a file only when it changed. Results of a
running check arrive a few at a time, so they are taken in when the folder has been still for a moment, and the
console on screen repaints once; nothing is taken in while this window is in the middle of an action, nor at the
start before the window has read the saved results itself behind its "Loading last data" box. The open
install runs (`settings\patch-runs.json`) are one file for every window: each reads it again when it changed and
lays its own change over what the file holds at that moment, so INSTALLING shows in every window and no window
drops another's run. The log of the day and the change log take one writer at a time, and a line or a row that
finds the file taken is tried again. Two windows that save one server's results in the same moment end with both
results in its file.

**Messages.** The administrators who have the toolkit open can write each other a line. The *Sessions and update
locks* window has a **Messages** part under its two tables: the conversation, a box to type in, and **Send** (or
Enter). A line goes to every other window that is open at that moment - the line above the conversation says to
whom, **to alice (2 windows), bob** - and to nobody who opens the toolkit later. It is plain text, one line, at
most 500 characters.

A window that gets a line flashes until the line has been looked at: its mark is gold and grey in turn and reads
**MESSAGE from alice**, and the window's title and its icon change with it, so the taskbar shows it for a window
that is behind others or minimised. Nothing takes the keyboard away from what the administrator is doing. A click on
the mark opens the window and ends the flash - in that person's other windows too; when the window is already open,
a click into it does the same.

What is said is kept in the memory of each window and nowhere else: not in the log, the change log, the saved
results or a report, and **Save as HTML...** writes the two tables only. When the toolkit's window closes, its
conversation is gone. On its way a line is a small file in `state\messages\`, one per window it is for, for the
seconds until that window has read it - normally within three, within one while that window has the messages open;
a window in the middle of a long step reads it when the step lets it. The file is deleted in the same step as it is
read. A line still waiting for a window that closes is deleted with it, and one for a window that ended without
closing is removed a minute later by the next window that looks. During those seconds whoever may read the toolkit
folder can read the file: a line is a note between colleagues, not the place for a password.

A window that is NOT LISTED takes no part. The *Sessions: messages* box on the Settings tab (`SessionMessages`, on
by default) switches messages off: at once for the window that saves it, for the others at their next start or
Reload. A window with messages off neither sends nor gets a line, and the others do not write to it; what waited
unread in it stops flashing, and a line another window wrote before it saw the change is deleted unread.

The *Sessions* box on the Settings tab (`ShareSessions`, on by default) switches all of this off for a window: it is
then not listed, sees no locks and works by itself. A spoke never lists itself.

Not shared: the log window of each session (the log file of the day holds every window's lines, in the order they
were written), ticks, and what is typed into a console. Settings, group files and tailoring are read at start and at
Reload, as before.

## Saved results, servers without WinRM, the self-check and the spoke

Every console paints from one table: the last result of every collector for every server. That table is now kept
on disk, one `state\servers\<server>.xml` per server (written with `Export-Clixml` after each check, a few files at
a time between clicks, and read back with `Import-Clixml`, which only ever builds property bags), so every console
shows at the next start what it knew when the window closed. The window opens first and reads the files behind a
small *Loading last data* box that counts them off, so a big fleet never holds the window back. Each grid has a
**Last checked** column with the date
and time of the result it paints, the cell green while the result is at most `ResultFreshDays` old (1), amber up to
`ResultStaleDays` (3), red beyond; the tooltip says the age. A check that fails keeps the last good result and its
age: the WinRM cell says FAILED in grey on the O/S Patching and Software grids, the Worst or Top red text says it
first on Health and Security, and nothing is acted on until a check succeeds (an install, a reboot or a plan treats
such a server as unreachable). `KeepResults` on the Settings tab turns the writing off; `ResultsKeepDays` deletes a
file no check has written for that long. The files hold host names, account names and findings: `state\` is
git-ignored and for the operators only.

**A row claims only what its own check collected.** Every check button also collects the status and the inventory,
and a Health check collects the settings an audit reads, so one console's check fills part of another's table. Such
a row says **partial** in grey (the WinRM cell on Software, the Worst or Top red text on Health and Security), names
what was never collected and the button that collects it, counts for nothing on the dashboards and carries no pass
rate; what was collected stays visible. A check whose collector was never run gets no verdict, shown grey, instead
of an amber error. *Last checked* on a row is the oldest of the collectors the row relies on, so a row is never
fresher than its weakest input.

**A server the toolkit cannot reach over WinRM** (a hardened domain controller that refuses remote PowerShell while
RDP works) is marked in its group file: `srv-dc01.corp.local; winrm: no`, or `# winrm: no` at the top of a file for
all of them. **Mark winrm: no (ticked)** on the O/S Patching toolbar writes that entry on the ticked servers' lines
for you (and takes it off again when every ticked server already carries it); the lists are re-read at once. No console
or action ever calls such a server: *Check status (all shown)*, a Health check or a Security audit of every row
skips it with a line in the log, and an install, a reboot or a command leaves it out; the WinRM cell says
`self-check` and its name cell is grey in every console. It checks itself:

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Start-WinRMToolkit.ps1 -SelfCheck -ResultsFolder \\hub\AirgapToolkit\state\servers
```

run on the server, in a copy of the toolkit folder (`lib\`, `data\`, `settings\`, `soe\` and `security\` are enough
for a check), runs every collector there, over no network, and writes one results file, `<computer>.xml`. Written
into this toolkit's `state\servers\` share, it is picked up at the next *Reload*; carried over by hand, **Import
results** (O/S Patching tab) takes one or more such files into every console, the newer result per collector winning.
**Copy for a server** (the small green block at the right end of the O/S Patching toolbar, with *Mark winrm: no*
and *Import results*) writes one copy per ticked server marked `winrm: no` (every marked server when nothing is
ticked), each in `state\server-copies\<server>-local-winrm\`: a
ready-to-carry copy of this toolkit with its scripts,
catalogues, SOE and security standards, pictures and settings, and without its patches, installers, server lists
and results. The dialog offers this toolkit's folder and its `state\servers\` as the server will see them, through
this PC's administrative share (`\\<this PC>\<drive>$\...`); the answers go into the copy's `settings\spoke.json`,
so the spoke's start on the server offers them. `INSTRUCTIONS.txt` in the copy has the steps, and the box *Include
the self-check script* adds `Run-SelfCheck.ps1`, a two-line launcher of the self-check with the results folder
baked in, plus a `schtasks` line for a nightly run. The self-check's exit code is 0 when every collector answered
and the file was written, so a scheduled task can report it. Nothing flows into such a server over WinRM: results
flow out, like log forwarding. Where the copy uses a share of this PC - to write its results file, or to read
`patches\` and `software\` - that is SMB, TCP 445, from the server to this PC: the one port of the toolkit besides
WinRM, and optional. Carry the copy and its results file by hand and no port is used at all. This PC never opens SMB
to a server.

**The spoke.** To patch such a server as well, run the window on it:

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Start-WinRMToolkit.ps1 -Spoke
```

A copy written by *Copy for a server* knows what it is and starts as the spoke by itself, so a plain start of the
launcher (or *Run with PowerShell*) is enough there, with the folders already filled in. The start asks for the hub
folder (this toolkit's folder as a share or a copy, holding `patches\` and `software\`) and the results folder (this
toolkit's `state\servers\` share, or empty for the copy's own), keeps the answers in `settings\spoke.json` and offers
them again next time. The server list is then the computer itself; every check,
install and reboot runs locally, from the hub's patch and installer files; the results file goes where the hub
reads it. Logs, reports and the change log stay in the copy, so bring the change log back when the site keeps one
record. The hub's vetting caches (`patches\_info`, `software\_info`) are read and trusted, so the first load on the
server does not read every update file over the share; what the copy vets itself it keeps under its own root and
never writes into the hub's folders. The window title says SPOKE and the computer's name.

## The internet side: the Download Toolkit and the simple companion

The update files in `patches\` and the installers in `software\` come from the internet, and this toolkit never goes
there. `companion\` is for the PC that does. It holds two things, and which one is used depends on what that PC lets
PowerShell do.

* **The Airgap Download Toolkit** (`companion\Start-DownloadToolkit.ps1`) is the full tool, for a PC where PowerShell
  scripts run. It finds the newest appropriate update of every product - the Windows and .NET Framework cumulative
  updates of the builds the site runs, VMware Tools, the software installed offline - fetches each file, checks it
  (size, the hash the source publishes, the Authenticode signature, a SHA256 of its own) and keeps the library in the
  very folders this toolkit reads, by hand or as a scheduled task. It runs as an ordinary user: nothing is installed,
  nothing asks for elevation. Where the execution policy refuses the unsigned file it can be started from text.
* **The simple companion** (`companion\simple\Simple-Companion.html`) is for a PC where that tool cannot run:
  application control (AppLocker, WDAC and similar) holds PowerShell in ConstrainedLanguage mode, or scripts are
  blocked altogether. It is one page, opened in a browser, and a browser is all it needs. It keeps a plain text file
  of the versions the site has deployed, links every product to the place it is published (the Update Catalog
  searched for the product, the vendor's page), says whether the source has something newer, and checks each file
  fetched by hand: its version, from its name and from inside the file, against the deployed one, and its SHA256
  against what the source publishes. Finding and fetching by itself, and the schedule, stay with the full tool.

Both are described in `companion\README.md`. Either way the files arrive in `patches\` and `software\` as if they
had been placed by hand: **Reload lists + patches** shows them, and this toolkit vets every file again before it
installs it.

![Across the air gap](images/12-across-the-air-gap.png)

The same picture and the two tools open the windows of **Where do I get patches?** and **Where do I get
software?**.

## Keeping the catalogues current without internet

Every file in `data\` carries an *AsOf* date and names the vendor page it was filled from. Refresh them by hand on a
machine with internet, copy the file over, and the verdicts follow. `data\README.txt` describes every field. The
files are PowerShell data files (values only, never executed); the ISM catalogue is read by the tool's own reader
because PowerShell's loader gives up on files that large.

## Fault finding in one minute

* Every action logs the exact command it ran as a `[CMD]` line. Paste it into a console to reproduce by hand.
* `[WHY]` lines explain the reasoning before each step. (The Settings tab can leave both out of the window; the log
  file in `logs\` always has them.)
* Double-click any server row in any console for a scrollable details window.
* A grey row in any console: hover for the reason; full text in the log. "collector not available" means that
  collector was never run for the server or failed; press the tab's Check / Audit button.
* The port answers and RDP works, but every check says "Access is denied" whatever credentials you give: a hardened
  server (a domain controller under a security baseline) that refuses remote PowerShell. The toolkit cannot fix that
  from outside; mark the server `winrm: no` in its group file and let it check itself (see Saved results above).
* A server of another forest - one your forest has no trust with - fails with "Kerberos authentication: Cannot find
  the computer", although its name resolves and it answers: Kerberos gives your login no ticket there, however well
  the name resolves. The log says so, and the toolkit asks once for an account of that server's domain, written
  `domain\user` with the domain's DNS name, or `user@domain`. The account joins your list, assigned to that domain:
  used for the servers of that domain only - every other server is asked as before - and those servers are asked
  again. Kerberos then asks a domain controller of that domain itself, so this PC must find one in DNS and reach it;
  nothing is added to `TrustedHosts`. Closing the window forgets the password, as **Forget passwords** in
  **Accounts...** does; the name stays in your list. The change records on those servers name you, as on every other;
  the toolkit's log names the account on each WinRM line that used it.
* Rows that say "not asked - CORP\x (...) was refused by SRV01": the first logon of that account was refused (see
  Accounts). A wrong password: **Enter password...** in **Accounts...**. Not an administrator on SRV01 alone: assign
  SRV01 another account, then enter the password of the first again and check the others - its first logon then goes
  to another of its servers before SRV01.
* A coloured row whose WinRM cell says FAILED in grey, or whose Worst / Top red text starts "LATEST CHECK FAILED":
  the server did not answer this time; the row shows the last good result, the Last checked cell says how old it is,
  and nothing is acted on until a check succeeds.
* Many Amber rows saying "was not collected (auditpol returned no rows ...)": the account is not an administrator
  on the server. Set an administrator's account (Accounts) and audit again.
* On WinRM over HTTPS (`WinRMPort` 5986), a grey row whose reason says "unknown certificate authority" or "does not
  match the CN": the listener's certificate is not trusted by the toolkit PC, or does not carry the name written in
  the group file. The tool skips no certificate check, by design.
* A grey row whose reason says "no answer within 180 s of its turn - given up": the server is down, wedged, or the
  account gets no answer from it, and the check moved on without it (`SilentServerSec` on the Settings tab). Test
  the server with **Test WinRM port (ticked)**, then set an account or fix the server; the other servers were not
  held up. **Stop waiting** on the status bar gives up on every silent server at once.
* The install said "Installed (exit 0)" but the status check still says READY and `Get-HotFix` does not list the KB:
  a .NET rollup for another Windows build (the Server 2022 file on a Server 2019 box). DISM installs its wrapper with
  every part skipped and calls that success. The build is now read from inside the rollup's cab, so such a file shows
  **Blocked: wrong OS**; and an exit 0 without a reboot is checked against `Get-HotFix` afterwards and reported FAILED
  when the KB is not there. Get the rollup for the server's build.
* A cumulative update shows **Installed (build)** on a server that never had that KB installed: the server is on a
  newer cumulative update, which contains it. The build a cumulative update brings is read from inside the file
  (20348.5761, say) and compared with the server's build; a server at or above it has nothing to gain from the file.
  Sent anyway, DISM spends minutes on it, finds the package superseded, installs nothing and returns 0.
* "Data file unreadable" or "Could not read ... as JSON" in the log: a hand-edited file in `data\`, `soe\` or
  `security\` has a syntax error; the log names the file and the line. The tool keeps running with defaults.
* The **Code Tour** tab has a troubleshooting checklist (topic F3) and how to extend the tool (F4).

## Known limits

- **Non-English servers.** The collectors read registry values, cmdlets and event ids, which do not depend on the
  server's language, and they read the time service and the Administrators group in a language-neutral way. The audit
  policy is the exception: `auditpol /get /r` prints its column names and subcategory names in the server's language, so
  on a non-English server the audit-policy checks read "not collected" with the reason. If such servers are in scope, say
  so: reading the subcategory GUIDs instead is the fix. The look at who is logged on before a reboot knows a server
  nobody is on by the English sentence of `quser`: a non-English server with nobody on it is listed as one whose
  sessions could not be read, with that sentence as the reason, and the window with its three buttons opens.
- **Row colours.** The server grids of the O/S Patching, Software, Security and Commands consoles colour the whole
  row by the server's worst finding (no Light column: the row colour says it). The Health grid colours the row by the
  worst check and each check's own cell by that check's light, so a green or amber cell shows inside a row that is red
  for another finding (the Server, Group, Checked and Worst cells keep the row colour). The newer lists (GPO
  recommendations, Needs attention, the compliance tables) say the outcome as a word in the first column and colour
  that cell only.
- **Task Scheduler.** Not tried on a server where Trellix Solidcore is enforcing (**Deploy and start** names such
  servers and asks first), nor on one whose application control holds PowerShell in ConstrainedLanguage: the script
  uses .NET calls that mode blocks. **Estimate volume** counts the events; the load of the task on a server that
  writes thousands of events a second was not measured - nor that of two tasks, which a server with two
  destinations has: each reads the event logs for itself. The daily check and the script that runs a task of your
  own were run on one computer as their task starts them, as the user who tried them. Not tried: the deployment
  of either to a server over WinRM - the `config.json` of the daily check is about 225 KB - and a run as SYSTEM,
  where the checks of a console run as the account that asked.

## Requirements

### Large fleets

Every list is built for hundreds of servers. Server pickers are typed, not scrolled: the tailoring scope is a kind
(all, group, server) plus a type-ahead box, and the SOE reference and picker boxes suggest names as you type. Tick
lists (Server config, internet-facing servers, the SOE assignment window) have a filter box and keep their ticks while
you filter. The O/S Patching software grid shows the ticked servers (else every server shown), only products needing
attention unless "Show all verdicts" is on, and never more than 1,500 rows; software verdicts for the whole fleet are
computed once per data change. An HTML report table is cut at 5,000 rows while the CSV beside it keeps every row, and
the log window drops its oldest half past 1.5 MB (the log file keeps everything). The caps live in `lib\01-Config.ps1`.

* Windows PowerShell 5.1 on the machine running the tool.
* WinRM reachable on TCP 5985 on the targets, with the operator's account in the local Administrators group.
* No other port is needed. What goes beyond it is optional, and each is started by you: a server marked
  `winrm: no` whose own copy of the toolkit uses a share of this PC reaches it over SMB, TCP 445 (see *Saved results,
  servers without WinRM, the self-check and the spoke*); a link or Remote Desktop of the Shared Links tab; the
  ticked steps of **Find hosts...** and **Find portals...**; and the connection a deployed syslog task makes from its
  server to the syslog server.
* **The toolkit PC itself** can be in a group file too (its name, its FQDN or `localhost`). The tool recognises it and
  runs every step for it here - the checks as a local background job, the staging copy as a plain file copy, the
  install launch, the Trellix Agent services and the reboot in its own process - with no WinRM call to itself, so the
  toolkit PC needs no listener and the account needs no loopback rights. The status check says so once in the log.
  Two things follow from the restart taking the toolkit down with it: **Reboot (ticked)** names the computer as
  this one in its usual question, sends it last with a 60 s countdown instead of 10 (`shutdown /a` cancels it), and
  the log file and the change log are written before it fires. Start the toolkit again when the computer is back -
  the open run is on record, and the next status check finishes it.
* **WinRM over HTTPS.** Where the servers have an HTTPS listener, set `WinRMPort = 5986` in `lib\01-Config.ps1` (it is
  not on the Settings tab; 5985 stays the default). Every call - the status checks, the install sessions, the reboot,
  the Trellix Agent buttons, **Test WinRM port** - then goes with `-UseSSL`, and the certificate is checked the normal
  way: the listener's certificate must chain to a certificate authority the toolkit PC trusts and carry the server's
  name as written in the group file (one more reason for FQDNs). Nothing is skipped - no `SkipCACheck`, no
  `SkipCNCheck` - so a certificate problem shows as an error in the log, never as a silent fallback. The window title,
  the About tab and the CMD lines in the log say which port and transport are in use.
* Built for Windows Server 2022; Server 2019 and 2025 files are recognised and matched to the right servers. The
  target build is read from inside every patch file with `expand.exe` (offline, cached in `patches\_info\`) and
  compared with each server's build: 14393 = 2016, 17763 = 2019, 20348 = 2022, 26100 = 2025. A file for another build
  shows **Blocked: wrong OS**; DISM refuses a wrong cumulative update anyway (0x800F081E). A wrong .NET rollup it takes
  as an empty wrapper (exit 0), so its build is read from the `update.mum` inside its cab and the install checks
  afterwards that the KB is on the server. A cumulative update also gives the build it brings (read from the same
  place); a server at or above that build shows **Installed (build)** and is not sent the file. Where a file does not
  give it, a `WindowsHistory` entry in `data\product-patches.psd1` does the same job.
* Every patch file must be Authenticode-signed by Microsoft (checked on the operator PC and again on the server).
  Every software installer must be signed by a signer its package names (`Signers`), checked twice the same way.
* Use FQDNs in the group files. An IP address forces NTLM and would need `TrustedHosts`; never set that to `*`. A
  server of another forest needs no `TrustedHosts` either: it takes an account of its own domain (Fault finding in one
  minute).
* No internet access needed anywhere.

## Editing the code

Keep it simple on purpose: no modules, no classes, no runspaces. Restart the tool after changing a `.ps1` file.
Write `} else {` and `} catch {` on one line (one style throughout). Keep every file ASCII: PowerShell 5.1 reads a file without a BOM as ANSI, so a curly quote from a web
page breaks it. Check tests are plain
script blocks, never closures, because a closure cannot see the toolkit's functions. Remember that PowerShell
variable names are case-insensitive: `$s` and `$S` in one function are the same variable.

## Code review

`CODE-REVIEW.md` records the independent reviews (version 1: 34 findings; version 2: 38 and then 64 findings across correctness,
security and operational safety; version 2.3: 18 findings, then 16 on its ISM citations and pop-up windows, and 9 at
the last review before release; version 2.4: 31 findings, most of them on several windows sharing one folder, the
check after a reboot and the migration; version 2.5: 10 findings, most of them on the accounts and their first logon
and on the Networks console, then 8 at the review before release, most of them on the record of the status checks
and on the syslog task - each with what was done). It is kept with the author's working copy and is not part of
the published repository, which is why the REVIEW RECORD blocks refer to it as an internal record. Every `.ps1` starts
with such a block, with space for the human reviewer's name, date, verdict and comments. Fill those in by hand and keep
them in the files.

---

Not affiliated with or endorsed by Microsoft or Trellix. WinRM, Windows, Trellix and Solidcore are trademarks of their
respective owners.
