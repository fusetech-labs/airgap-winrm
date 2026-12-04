# Changelog

All notable changes to this project are recorded here. The format follows Keep a Changelog
(https://keepachangelog.com/en/1.1.0/).

The Airgap Download Toolkit in `companion\`, for the side that has internet, carries a version number of its own; its
entries are headed *Download Toolkit*.

## [2.4.0] - 04/12/2026

### Added

- **Sessions: the windows on one toolkit folder see each other.** Several administrators log on to the one management
  server and start the same folder, and one administrator opens several windows for different groups. Every window is
  now listed in `state\sessions\` with a heartbeat, and every console shows a mark at the top right: each user, the
  number of windows and what they are doing (**you 2 | alice 1 busy | bob 1 idle**), with a light that blinks at every
  look at the shared folder and turns khaki when the folder cannot be read. A click opens the page of open windows
  and update locks. A window that ended without closing is recognised by its process and drops off the list. A window
  whose account may not write into the toolkit folder shows **NOT LISTED**: it still sees the others and leaves the
  servers they hold alone, but they do not see it. A log file that cannot be written is now reported once, with the
  reason itself, where every line repeated it.
- **The update lock.** A change that belongs to an update - PATCH IT!, STAGE ONLY, a software install, update or
  removal, a reboot, the Trellix Agent buttons - first takes the server's lock (`state\locks\`). The lock is kept
  while the update is open on the server: an install still running, a reboot still pending - Windows' own, or the
  restart a software install asked for. It is lifted when a status check shows nothing open any more - the server
  has rebooted - whichever window sees it. A server the action did nothing on gets its lock back when the action
  ends, as does a lock taken for STAGE ONLY, a reboot or the Trellix Agent buttons. Meanwhile:

  - the **In use** column of the O/S Patching and Software grids says who holds each server and why (**you: reboot
    pending**, **alice: Install**);
  - the same person carries on from any of their windows;
  - another person's update action leaves the server out, names the holder, and offers to take it over (default No,
    logged as **UPDATE LOCK TAKEN OVER**) - the way out when a lock was left behind by an error;
  - a window in the middle of an action on a server is not interrupted without that confirmation.

  Checks, audits, reports and the Commands console are never held back by a lock.
- **Results from another window arrive by themselves.** One timer looks at the time of three folders every few
  seconds and reads a file only when it changed: results another window wrote into `state\servers\` are taken in
  when they have settled, and the console on screen repaints once. A window's own save first lays a newer result of
  another window over its table, so neither takes the other's results away. Each window writes a results file under
  a name of its own and moves it into place, and two windows that save one server in the same moment end with both
  results in its file.
- **Messages between the administrators who have the toolkit open.** The *Sessions and update locks* window - a
  click on the mark - has a **Messages** part under its two tables: the conversation, a box to type in and **Send**.
  A line goes to every other window that is open at that moment. The window that gets it flashes until the line has
  been looked at: the mark is gold and grey in turn and reads **MESSAGE from alice**, and the window's title and its
  taskbar icon change with it; nothing takes the keyboard away. What is said is held in the memory of each window
  only - never in the log, the change log, the saved results or a report - and is gone when the window closes. On
  its way a line is a small file in `state\messages\` for the seconds until its window has read it, and is deleted
  in the same step. The window is no longer modal: it stays open beside the consoles and opens while an action
  runs. The *Sessions: messages* box on the Settings tab (`SessionMessages`, on) switches it off for a window; a
  window that is NOT LISTED takes no part.
- **New window: a second window of the toolkit without a second PowerShell to start by hand.** A **New window**
  button stands left of the mark on every console and is never greyed out. It starts the toolkit again from the same
  folder in a PowerShell of its own, the way this window was started: the same account and rights - the toolkit
  never elevates - and the same execution policy for the session. The new window is a session like any other, so the
  mark counts it and the update locks keep the two apart. Whenever something has to wait for a running action - a
  details page asked for in the middle of an install - a small window says what waits and offers **Open another
  window**; it is not modal, so the action goes on behind it, and it goes by itself when the action ends. The log
  line is written as before. A new PowerShell that ends within ten seconds is reported in the log. Not on a copy for
  a server.
- **The cumulative update first.** When the ticks would install something else on a server - a .NET update, say -
  while a cumulative update in `patches\` is ready for it, PATCH IT! says so before anything is asked and names both.
  The default answer is No; the administrator may go on, and the answer is in the log.
- **After a reboot the check runs by itself.** A server that **Reboot (ticked)** restarted - from the O/S Patching or
  the Software console - is looked for from 20 seconds after the request: its row says **restarting**, its WinRM port
  is tried every 10 seconds, and once it has been away and answers again the console's own check runs for it. One
  line in the log says what the restart left: the updates that waited for it installed, a reboot still pending or
  not - and, as an error, an update that was installed with success and is not on the server afterwards. The
  server's own boot time is the proof of the restart, so a server that still answers because it has not gone down
  yet is not taken for one that is back. Every button stays free meanwhile, and the check opens no credential
  prompt: a server whose port answers while the check does not get through is tried again after a pause that
  doubles each time. After 30 minutes without the restart the log says so. `RebootCheckAfterSec`,
  `RebootCheckEverySec` and `RebootWatchMin` in `lib\01-Config.ps1` (`RebootWatchMin = 0`: off).
- **Migrate from a previous version.** A new version arrives as a folder of its own; **Migrate from a previous
  version...** on the About tab brings the data of the folder before it across (`lib\71-About-Migration.ps1`).
  Choose the folder - the one beside this copy that holds the newest older version is offered - and **Compare**:
  one step each for the server lists, the patch library, the software library, the security profile and tailoring,
  the SOE standards, the settings and open install runs, the saved results, and the change log with the logs and
  reports. Every item is held against this copy - **Not here yet**, **Same** or **Differs**, with the date and size
  on both sides and what differs - and carries a tick; a double-click opens a row in full (which settings change,
  which fields of a package entry differ). Each step says how much its ticks copy and how much is free on the disk,
  and the copy is refused when it does not fit.

  - The previous folder is only read: nothing in it is changed, moved or deleted, and nothing of it is run. No
    script is copied.
  - Data goes from an older version to a newer one, never back: a folder that holds a newer version is refused, and
    so is one whose version cannot be read or is not a version number.
  - A file that replaces one here is copied only when ticked, and the file that was here is kept first in
    `state\migration\<time>\replaced\`.
  - A file this version cannot read - a profile or a standard that is not JSON, a change log that is not one, a
    list of something other than servers - is offered without a tick. A log or a report that is here is never
    replaced, and one of the same name that differs is named: the previous folder then holds the only copy of its
    own.
  - What came is read again by this version: patch files are vetted here and their SHA-256 held against the one
    the previous version had recorded, installers go through the software scan, the lists, tailoring and SOE
    standards through this version's readers. The settings are never copied as a file - each value goes through
    this version's rule for that setting and the Settings tab's own writer; package entries go through the
    catalogue's rules and writer; saved results are merged check by check, the newer result kept; change records
    that are not here are added in order of time.
  - No server is contacted. What needs the servers - a check of those whose results an older version collected,
    the install runs that were open - is listed in the report with what else is left for the administrator
    (values changed by hand in `lib\01-Config.ps1` or `data\`, product names only the previous catalogue protects
    from UNINSTALL, scripts that were signed there, copies for a server to write again). The report opens at the end and is saved as `reports\Migration-<time>.html`.

  Not on a copy for a server.

### Changed

- **One update per server per run is no longer a setting.** The plan always takes the first ready file per server - a
  separate servicing stack update, the cumulative update, other Windows files, then .NET - and the others wait for the
  next run ("waits - one update per server per run"). When more than one ticked update is ready for a server, a
  warning before the plan names what each server gets now and what waits; when the run has ended, the result window
  and the log (**STILL TO INSTALL**) name what waited and whether it is ready now or after the reboot - a servicing
  stack update leaves no reboot pending, so the cumulative update can follow at once. The `OnePatchPerRun` box is gone from the Settings tab; a saved
  `settings.json` that still names it is told so at start-up and the value is ignored. STAGE ONLY takes several files
  as before, and the Software console is unchanged.
- **Software console: a package that is not installed is no longer yellow.** Yellow now means something to act on:
  a package to update, or a reboot the server is waiting for. An **INSTALL** cell is white whatever the colour of its row, a row is not yellow
  because a package of the library is missing on the server, and a row is green when every package installed on it
  is current. The All packages cell reads "1 to update, 2 not installed" or "4 of 4 current, 7 not installed" where
  it read "3 to do (1 UPDATE, 2 INSTALL)"; the Software library window and the report no longer mark a package or a
  server amber for a package that is merely not installed. An installed product whose update waits for a task
  still running on the server counts as not current, and "none installed" is not said of a server that has the
  product of a blocked installer.
- **The open install runs, the day's log and the change log are shared.** `settings\patch-runs.json` is read again
  whenever another window changed it, and a window lays its own change over what the file holds at that moment, so
  each window shows the other's INSTALLING servers and neither drops the other's runs. A run that ended is
  recorded once, by the first window whose check finds it - never by a check that began before the run was noted -
  and the window that launched it counts the result in its own finish pop-up. The log file and the change log take
  one writer at a time, and a line or a row that finds the file taken is tried again. A log file another program
  holds open is tried once per line after the first, said once with that cause, and written again when it is free.
- **Security console, Controls page: no Light column, and the amber servers are named.** The Light column said what
  the Red, Amber, Green and Grey counts beside it say, and what the row's colour says; it is gone from the page and
  from the *By control* table and CSV of the Security report. The last column, **Servers red / amber**, now names
  the servers behind both counts, where it named the red ones only and left an amber row empty; the report carries
  the same column. The names stand without a word before them - the row's colour and the counts say whether they
  are red or amber - and only a row that has both says which is which: "srv-a, srv-b; amber: srv-c".
- **The same thing is no longer shown twice.** Health console, Group Policy page: the per-server list has no Light
  column (the row colour says it). Security console: the Servers page header no longer repeats the ISM release
  that the banner names on every page; a Tailoring cell reads "1 accepted, 1 downgrade" where it read "2 check(s):
  1 accepted, 1 downgrade", and counts a rule a check no longer needs as "1 not needed"; the box round the
  internet-facing list is headed *Internet-facing servers* only. SOE standards page: the line under the buttons no
  longer repeats the name shown in the Standard box. Commands console: the sentence beside Tick all / Untick all
  and the words after CHEAT SHEET are gone - the line under the cheat sheet and the banner say the same.
- **The README is a front page, and the manual is `MANUAL.md`.** `README.md` now says what the toolkit is, how to
  install it, how to move to a new version and what the two companion tools of the internet side are for - a few
  pages, two screenshots. Everything it held before, every console, button, check and setting, is in `MANUAL.md`;
  the messages and comments that named a section of the README name it there. A copy for a server carries both.
- **Two new Settings boxes**, *Sessions: show the other windows and honour update locks* (`ShareSessions`, on) and
  *Sessions: messages between the administrators who have it open* (`SessionMessages`, on). With the first off, a
  window works by itself as before 2.4, and switching it off is listed as a weakening; with the second off it
  neither sends nor gets a message.

### Fixed

- **An older cumulative update is no longer READY on a server that is past it.** The build a cumulative update brings
  (20348.5761, say) is now read from inside the file - the `.xml` of the older layout, the `update.mum` of the big cab
  in the Server 2022 layout - and cached with the file's other facts. A server at or above that build shows
  **Installed (build)** and is not sent the file. Before, this was known only for a KB listed in
  `data\product-patches.psd1`; any other older file was copied over, DISM spent minutes finding the package
  superseded, installed nothing and returned 0. The first start reads each cumulative update file once more.
- **An install that DISM ends with 0 without installing anything names both known causes.** The message said "the
  package is for another Windows build" for every such case. It now gives the build the server is on and both causes:
  a newer update on the server already contains this one, or the file is for another Windows build. 0x800F081E names
  "a newer update that replaces it is already installed" as a third cause.
- **A separate servicing stack update for Server 2016 goes before the cumulative update.** Server 2016 still gets its
  servicing stack update as a file of its own, and inside it names only its KB number, like any standalone fix. It
  was read as "other" and planned after the cumulative update it prepares for. It is now recognised by the mark its
  package carries (`selfUpdate` in the `update.mum` inside its cab), shows "servicing stack" in the patch list and goes
  first. The first start reads each file that was listed as "other" once more.
- **Server 2016: no download is asked for that does not exist.** A .NET Framework 4.8 update is **Not applicable** on
  a server that runs .NET 4.6.2, and the reason went on "download the update for 4.6.2". On Server 2016 the updates
  for .NET Framework 4.6.2 to 4.7.2 are part of the Windows cumulative update; the reason now says so.
- **A server listed by its IP address is a server of its own.** What is kept per server went by the first label of
  its name, and for an address that is its first number: 10.20.1.11 and 10.20.1.12 were both "10". They were warned
  about as one server listed twice, an install run noted on one counted for the other, the change log of one showed
  the rows of the other, and **Clear saved data** for one deleted the saved results of every server whose address
  began the same way. An address is now kept whole everywhere; a short name and its full name are still one server.
- **Save settings stops when its file cannot be written.** With `settings.json` held open by another program or
  marked read-only, the save was reported as done: the values applied to the open window and were gone at the next
  start. It now fails with the reason, and nothing is changed.
- **An update history the server cannot list is said as that.** Where the Windows Update agent counts thousands of
  entries and hands the newest back without a title, the server's page headed an empty table "the latest of 6982".
  It now says there is nothing to list and points to the Get-HotFix list above it.

## [2.3.0] - 2026-12-02

### Added

- **Domain controllers and the domain: ten health checks and 37 security checks, with no PowerShell module.** On a
  domain controller the Health check, the Security audit and the self-check run one more collector, *Directory*
  (`lib\48-Directory.ps1`). It reads the directory on the server it runs on through ADSI, the registry, WMI and
  `dcdiag.exe` - not the ActiveDirectory module, not any other - and writes nothing. On every other server the
  checks read *not a domain controller*, without a call.
  - **Every domain controller** (H-AD-01..05, SEC-ADC-01..04): dcdiag, inbound replication as the directory records
    it, SYSVOL and NETLOGON, the directory's services, the five operations master roles; LDAP signing (ISM-1929),
    the Print Spooler (ISM-1828), other server roles on a domain controller (ISM-1926), strong certificate mapping
    (ISM-1943).
  - **The domain, once, on its PDC emulator** (H-AD-06, 07, 09 and SEC-AD-01..29): the last backup, the RID pool, the
    functional level; Kerberos pre-authentication, reversible encryption, accounts without a password, userPassword,
    passwords in descriptions, service principal names (who has one, AES, duplicates), delegation, SID history, who
    owns the domain and whether those accounts are protected, cannot be delegated and are in use, inactive
    accounts, disabled accounts in groups, Pre-Windows 2000 Compatible Access, the machine account quota, SID
    filtering on trusts, the KRBTGT and built-in Administrator passwords, computer account passwords, who may
    replicate the directory's secrets (DCSync), write permissions of Domain Computers, passwords in Group Policy
    Preferences. 45 ISM controls are cited; the manual has the table.
  - **The forest, once, on the PDC emulator of its root domain** (H-AD-08, H-AD-10, SEC-AD-30..33): the time
    source, the Recycle Bin, certificate templates that let a requester name the subject of a logon certificate or
    that ordinary accounts may change, the published templates good for logon, the templates changed lately.
  - **A domain controller that refuses WinRM** is read by its own local copy: the self-check and the local window
    run the collector there, and the results file written to the hub carries the checks into the hub's consoles.
  - **On the Health tab** a domain controller's details page (double-click its row) says `dcdiag 29/29` at its head,
    with what else of its directory checks is red or amber, and lists dcdiag test by test (a failed one with what
    dcdiag printed), every inbound replication link, the role holders, the directory's services and the domain's
    domain controllers. The Health report has the same as three tables. The grid has no column for it: the
    directory checks count in the row's Red, Amber and Green like any other.
  - A read that fails, or that the collector's four minutes no longer allow, is Amber with the reason - never a
    pass. A sweep that returns more than `DirectoryMaxObjects` objects stops there, judges what it read and says
    *there may be more*; with nothing found up to there it is Amber too. A domain controller with results from before 2.3 shows the checks grey (*not collected yet*) until it is
    checked again.
  - Seven thresholds on the Settings tab: `DirectoryMaxObjects` (20000), `DirectoryReplicationMaxHours` (24),
    `DirectoryBackupMaxDays` (7), `DomainAccountInactiveDays` (45), `DomainAdminsMax` (5),
    `KrbtgtPasswordMaxAgeDays` (180), `ComputerPasswordMaxAgeDays` (30).
  - Not judged: what cannot be read from a server (ISM-1827, ISM-1833, ISM-1927, ISM-1928), and whether the
    reviews the ISM asks for took place - the checks give the list to review. The certification authority's own
    flags and web enrolment are read on the authority itself (the next entry).
- **Local users and groups: eight security checks and two health checks.** The Settings collector lists every local
  user account and local group of a server - through ADSI (the WinNT provider), so no PowerShell module is loaded -
  and the checks judge them. Not applicable on a domain controller; a list that could not be read is Amber, never a
  pass. The built-in Administrator has its own check, SEC-CRD-03, stricter from this version (see *Changed*).
  - SEC-ACC-01 Guest, DefaultAccount and WDAGUtilityAccount are disabled (ISM-0383); SEC-ACC-02 no enabled account
    may have an empty password (ISM-0421, ISM-1557, ISM-0422); SEC-ACC-03 and SEC-ACC-04 local administrator accounts and other local
    accounts not logged on for 45 days (ISM-1648, ISM-1404); SEC-ACC-05 shared local accounts on a domain member
    (ISM-0415); SEC-ACC-06 the password of any enabled local administrator account, whatever it is called, older
    than a year: not rotated (ISM-1685); SEC-ACC-07 who is in the
    privileged and remote-logon groups (ISM-1508, ISM-1852); SEC-ACC-08 group members left over from deleted accounts
    (ISM-0430).
  - Health: H-ACC-01 a local account locked out, or its password expired or about to; H-ACC-02 a service that runs
    as a local account which is gone, disabled or locked out, or whose password has expired.
  - Three thresholds on the Settings tab: `LocalAccountInactiveDays` (45), `LocalAdminPasswordMaxAgeDays` (365),
    `LocalPasswordExpiryWarnDays` (14).
- **The computer the toolkit runs on says when it was read without administrator rights.** That computer is read by
  the window itself, and a window not started with *Run as administrator* is refused the Security log, the policy
  results (RSoP), the audit policy, the user rights and a few settings there - whatever groups the account is in.
  The values showed as *not read* with a hint about the account's groups. Now the answer of every collector run on
  the computer itself carries the rights it was read with: the Health and Security rows begin with *NOT ALL READ
  (not run as administrator)*, the checks concerned (failed logons, lockouts, the collector's own errors, RSoP) name
  the reason, and every check writes one warning to the log. Every other server is read in full, as before. The same mark travels in the
  results file of a copy run on a server.
- **NOT ELEVATED, in the top right corner of every console**, while the window runs without administrator rights. A
  click opens a page: what is not read on the PC the toolkit runs on (the Security log, Group Policy results, the
  audit policy and user rights, some settings and features), what is not done there (installs and removals, the
  Trellix Agent services), whether that concerns the PC today - only when it is in a group file, or the window is
  the copy on a server - and how to start with the rights. A window that has them shows no mark.
- **SQL Server and Certificate Services: six health checks and 13 security checks, read from the server.** Every
  Health check, every Security audit and the self-check run one more collector, *Roles* (`lib\49-ServerRoles.ps1`),
  on every server. It reads the registry, the services, the access lists of folders, the Application log, the
  certificate store and the web server's configuration file - and writes nothing. No connection is made to a
  database instance. A server with neither role answers at once and its checks read *not applicable*.
  - **SQL Server** (H-SQL-01..03, SEC-SQL-01..07), per instance: the engine and Agent services; errors in the
    Application log, damaged pages in red; backups as that log records them; the accounts the services run as
    (ISM-1249, ISM-1250); how the instance listens (ISM-1247); Force Encryption and its certificate (ISM-1277);
    who may reach the data, log and backup folders (ISM-1256); a web server on the same machine (ISM-1269);
    Windows logons only (ISM-1260); logon auditing (ISM-1537). What is decided inside the instance - who is a
    sysadmin, `sa`, the server audit - is not read, and the checks say so.
  - **A certification authority** (H-CA-01..03, SEC-CA-01..06): the service, the next revocation list, its own
    certificate; `EDITF_ATTRIBUTESUBJECTALTNAME2` (ISM-1944); the provider that holds its key (ISM-1957); web
    enrolment with HTTPS and Extended Protection (ISM-2130); its audit filter (ISM-2132); who may manage it
    (ISM-1508); encrypted requests (ISM-1246). Read as the configuration of Certificate Services is documented:
    no certification authority was at hand, so try these on yours.
  - **Certificate templates**, with the domain's other checks: SEC-AD-32 lists the published templates good for
    logon (ISM-1947) and SEC-AD-33 the templates changed in the last 90 days, for the quarterly review (ISM-2131).
  - On the Health tab the server's page lists its instances, their services, folders, errors and backups, or its
    certification authority; the Health report has both as tables. One threshold on the Settings tab:
    `SqlBackupMaxDays` (7).
- **Software library: Remove package...** takes the selected package out of `data\software-packages.psd1` - no hand
  edit - and, asked separately, deletes its installer files from `software\`. The removed entry is written to the
  log; every other byte of the catalogue stays; nothing changes on a server.
- `data\known-apps.psd1` knows KeePass 2.x (2.62 of 2026-11-04, from the vendor's release list): an older copy reads
  **Behind** in the software inventory, where it read *not in known-apps.psd1*. KeePass 1.x is a line of its own
  and is not matched.
- Software console, registering an `.exe`: the form reads which setup program built the file - Inno Setup, a WiX
  bundle, InstallShield or NSIS - says so in its preview (*Built with*) and starts a new registration with that
  program's usual silent switches, instead of leaving the choice to the operator. Help on the Software tab and the
  manual have the table of setup programs, their marks and their switches.

### Changed

- **Tool tips are a few words.** Every tool tip of the window - buttons, headings, tick boxes, the page tabs of the
  Security console, the settings - is now at most 70 characters on one line, where some ran to a paragraph. What
  they explained is in the manual: the row colours of the Health grid, the pass rate, what unticking an
  internet-facing server writes. The tool tip of a setting ends with the setting's name.
- **The manual's ten screenshots are of version 2.3**: every console as it is now, taken from the running window with
  the results of a test fleet; the servers' names and the login are blurred, as before.
- **Health console: the button is now Scripts and tasks audit (ticked)**, and it is told apart from the checks beside
  it: the one plum button of the window, in bold. What it does is unchanged - read-only, the ticked servers, then
  the Scripts report.
- **VMware Tools: the version is the release, without the build number.** The catalogue read
  `VMware-tools-12.5.4-24964629-x64.exe` as 12.5.4.24964629; it now reads 12.5.4, so a server that has the release is
  never offered the same release again, whatever build number it records. Older servers are offered the update as
  before (**UPDATE -> 12.5.4**). A server whose installed version carries a build reads **Newer 12.5.4.24964629**
  beside a 12.5.4 file - green, nothing to do. A re-issued build of one release is no longer offered as an update;
  `data\software-packages.psd1` says how to count the build again. In a catalogue you keep from an earlier version,
  make the same change with **Edit...** beside the package: take the brackets off the build number in the pattern.
- **A setting that is not configured is judged by what Windows does then.** A Security row for a value nothing sets
  read "not configured - the OS default applies" and was always amber, which left open whether, say, any module
  logging takes place. The row now quotes the default (**PS.ModuleLogging not configured - Windows default: off;
  expected 1**) and the verdict follows it:

  - **Fail** where the default is a state the check fails when it is set outright: module logging, transcription,
    protected event logging and the command line in process events off; LM authentication level 3; no machine
    inactivity limit; the built-in Administrator outside Admin Approval Mode; AutoPlay on; removable storage allowed;
    LLMNR on; TLS 1.0 and 1.1 on (Windows Server 2016 to 2025); LSA protection off (Windows Server 2016 to 2022); the
    Diffie-Hellman minimum of 2048 bits at SECRET and above.
  - **Warn** where the default meets the expectation in part: script block logging (only the blocks Windows thinks
    suspicious are logged), autorun commands (Windows asks first), DEP.
  - **Pass**, as before, where the default is what is expected (SSL 3.0 off, an empty TrustedHosts list).

  A fleet that relies on defaults shows more red than it did. The defaults are the `Default` texts of
  `data\gpo-guidance.psd1`, the ones the GPO recommendations show; three were corrected (autorun commands, DEP on a
  server, the Windows versions that accept TLS 1.0 and 1.1). `data\security-settings.psd1` marks the failing ones
  with `Unset = 'Fail'`.
- **Audit rows say an expectation in words.** "expected eq 1", "expected ge 192" and "expected between 1-900" read
  "expected 1", "expected at least 192" and "expected 1 to 900" - in the rows, the Settings table and the reports. A
  user right names its well-known holders (**Guests**, **Administrators**) where it listed identifiers, and an
  empty expectation reads "expected empty".
- **TCP 445 is described as it is used.** The ports picture and the Code Tour (A2, A3) listed SMB as never used.
  That holds from this PC to a server - the tool never opens `\\server\C$`. The other way it is optional: the copy
  on a server marked `winrm: no` may read `patches\` and `software\` from, and write its results file to, a share
  of this PC. The picture's row now says so (*optional*, a `winrm: no` server to the operator PC), and the manual
  and the copy's `INSTRUCTIONS.txt` name the port. Carried by hand, the copy and its results file use no port.
- No installer restarts a server, also where the switches cannot say so: an `.exe` built with NSIS has no switch that
  holds back a restart, so it is refused whatever is typed in the argument boxes (**Blocked: file**, in the form and at
  every scan). Before, `/S /norestart` passed the check although the installer ignores `/norestart`. Take the
  vendor's `.msi`. The setup program is kept with the file's vetting.
- No removal restarts a server either. UNINSTALL runs an uninstaller only where the tool knows the switch that holds
  a restart back (MSI, Inno Setup, WiX bundles) and adds it. Any other uninstaller - NSIS, InstallShield and the
  rest - could restart the server by itself: its product now reads **by hand** in the Removal column and is never
  run, refused on the operator PC and again on the server. Before, such a product read **quiet (may restart)** and
  was removed after a warning. Remove it on the server in a reboot window.
- **SEC-CRD-03, the built-in Administrator: enabled is a failure, whatever the account is called.** The check passed
  a renamed account and only warned about an enabled one still named Administrator. A rename does not change which
  account it is - the same identifier on every Windows server - and the ISM has default accounts changed, disabled
  or removed (ISM-0383): local administration runs on an account of your own, any name, and the built-in one is
  disabled. The check now fails on an enabled built-in Administrator under any name and names the local
  administrator accounts used in its place. On a domain controller, where the account is the domain's break glass
  account, renamed is still enough. A server that passed on a rename fails until the account is disabled, or the
  check is tailored with a reason.

### Fixed

- **The buttons of the pop-up windows look like buttons.** The buttons at the foot of a pop-up window - the Software
  library, Register, the plan before an install, a change record, Copy for a server, code signing, the SOE and
  tailoring forms - were left to the Windows theme and could draw as bare text, like labels. They wear the flat face
  with an edge that the buttons of the consoles have; the pop-up windows of the Download Toolkit too.
- **Software library window: the buttons say what a press does.** *Most needed* is **Tick most to do**: it ticks the
  packages with the most servers to update or install, as many as the console shows. *Show ticked*, which read like a
  filter of the list, is **OK**: it shows the ticked packages in the console and closes the window. Each button has
  a tool tip, and the line of text beside them is gone.
- From the last code review before release:
  - **Compliance figures.** A finding whose text happened to hold the words *not read* was left out of the figures
    as if its value had not been read: SQL Server in mixed mode (SEC-SQL-06), a certification authority that records
    only part (SEC-CA-04). And local groups, or the members of Administrators, that did not come back counted as
    not compliant where they were not read (SEC-ACC-07, SEC-ACC-08, SEC-CRD-02). The texts now say what they mean.
  - **The log line of a Group Policy check** counted an extension's old failed result as *failing*, while the check
    and the page call it stale. It counts the two as they do.
  - **A self-check asked for the Directory alone** (`-Only Directory`), or one whose settings read failed, ended as
    a failed collector on a healthy server: the collector waited for another one to say whether the computer is a
    domain controller. The computer it runs on now says so itself; a server left out on the hub is named in the log.
  - **Local accounts on a domain controller.** Where the domain role could not be read, the Settings collector went
    on to list local accounts - on a domain controller that is every account of the domain. It lists nothing then
    and says why.
  - **Nearly everybody** (Everyone, Authenticated Users, Domain Users ...) was written out five times and the lists
    differed: INTERACTIVE and NETWORK counted for the local groups only. One list now, the same in every check.
  - An installer that cannot be read no longer has the vetting cache written again at every scan; Help on the
    Software tab names the library window's buttons as they are.
- **ISM citations, each read against the control's text** (ISM of September 2026). Every control a check or the
  manual names is in the catalogue, and the catalogue is ASD's spreadsheet line for line. One rule for all 180
  Security checks: a check cites a control only where the check's own result is evidence for that control. 23 checks
  cited one that does not meet it:
  - **A control about something else.** *SMB signing required* (SEC-OPT-13, SEC-OPT-14) cited ISM-1962, which is
    about SMB version 1; User Account Control (SEC-OPT-15..17) cited ISM-1584, about unprivileged users; the two
    logon rights (SEC-RGT-05, SEC-RGT-06) cited the privileged access control; the event log sizes (SEC-LOG-02..04)
    cited the 12-month retention control, which a size does not show. All cite the hardening control, ISM-1409, whose
    guidance their expected values come from. *Maximum password age*, a report (SEC-POL-06), cited the password
    length control and now cites ISM-1590, which says when a password is changed.
  - **Audit subcategories cite a logging control, not the control about the thing audited.** Account Lockout (was
    ISM-1403), Audit Policy Change (ISM-1815), Removable Storage and PNP Activity (ISM-1418), Computer Account
    Management and Other Account Management Events (ISM-1650, which names user accounts and security groups) cite
    ISM-0582.
  - **A pass that would have vouched for more than was read.** *Local Administrators group membership* (SEC-CRD-02)
    no longer cites ISM-0445, dedicated privileged accounts: the membership does not show that. The patch timeframe
    (SEC-PAT-01) cites the two timeframes it judges, two weeks and one month (ISM-1694, ISM-1695), and no longer
    the 48-hour controls (ISM-1877, ISM-1696), which need the vendor's rating; its text names them as not judged.
    *SQL Server listens only the ways it is used* (SEC-SQL-02) cites ISM-1247, unneeded functionality, in place of
    ISM-1272, which holds only where local access is all that is needed - not something the check can tell.
  - **Every classification.** *Every enabled account must have a password* (SEC-ACC-02, SEC-AD-03) cited only the
    length control for networks up to PROTECTED, so on a SECRET or TOP SECRET network the check went grey and such
    an account was not named. It cites the length control of every classification (ISM-0421, ISM-1557, ISM-0422).
  - *Vulnerability scanner used for online services and operating systems* (SEC-NA-06) cited the online services
    control only; ISM-1702, operating systems, is added.
  - **What it changes on screen.** SEC-AUD-09, SEC-AUD-10 and SEC-AUD-12 are no longer Essential Eight checks
    (they were ML2), nor are SEC-RGT-05 and SEC-RGT-06 (ML3); SEC-CRD-02 is ML3 where it was ML1. A failure of
    SEC-AUD-09, SEC-AUD-10, SEC-AUD-12 or SEC-RGT-05 is amber where it was red; SEC-CRD-02 stays red.
  - Three texts said more than their control: the lockout duration (ISM-1403 names no "15 minutes"), password
    complexity (ISM-2080 has no "when the length is 15 or more") and the patch timeframe shown with SEC-PAT-01.
- Health, *Trust with the domain* (H-GPO-03) on a domain controller that holds the PDC emulator role: the check was
  Amber, *the secure channel could not be tested*. That domain controller is the domain's end of every secure
  channel and has none of its own, and Windows answers the test there with *the specified domain either does not
  exist or could not be contacted*. The Group Policy collector no longer runs the test there, and the check reads
  *not applicable* - also for a result collected before this version. Any other domain controller is tested as
  before.
- Security, SEC-CRD-03 on a domain controller: the check read *built-in Administrator not read* (Amber), because a
  domain controller has no local accounts to read it from. It now judges the domain's built-in Administrator as the
  directory holds it, on the domain's PDC emulator; the other domain controllers say where it is judged.
- Four values that were never read, found by going through a full set of results:
  - **Group Policy, each extension's last result.** The list was empty on every server, so *every policy extension
    succeeded* was said of nothing and a failed extension could not be seen. Windows Server keeps the results under
    `Status\GPExtensions`, not where the collector looked; they are read from there now, with the time each
    extension last had policy to apply.
  - **SEC-OS-01, PowerShell 2.0 engine removed, passed on a blank.** The feature name asked for does not exist on a
    server, the answer was empty, and empty is not *Enabled*. The engine is now read from the server's roles and
    features, where it reads removed once .NET Framework 3.5 is gone; a state that cannot be read is *Unknown* -
    Amber, never a pass. A server that has the engine installed fails the check from now on.
  - **SEC-NET-05, WinRM TrustedHosts, read *not collected* wherever the list was empty** - the good case. `winrm`
    prints an empty list as the name alone; that is read as not configured, and the check passes.
  - **SEC-PLT-01, exploit protection, read *could not read* on Windows Server 2016**, which has no
    `Get-ProcessMitigation`. The collector falls back to the registry value that cmdlet reads: absent means nothing
    is set system-wide, the same answer the later versions give.
- A SQL Server instance whose name begins with PS (PSOFT, PSQL01) was missing from the inventory: the collector
  left out every registry value beginning with PS to drop the five properties PowerShell adds. They are left out by
  name now; the configuration points of an SOE standard had the same fault.
- Health, *Group Policy applies without errors*: a failed result that an extension left behind long before the last
  refresh - it has had nothing to apply since - is named in amber and no longer counts as failing today; a failure
  at the last refresh is red, as before.
- Software console, Register form: a file version of 4.6.9.0 beside an installed 4.6.7 drew the warning that the two
  are *written differently*. A trailing `.0` is not a difference (the two compare, and UPDATE was offered all along);
  the warning now leaves it out and keeps to real ones such as 2409 against 24.09.
- Software console: Wireshark, registered from its `.msi`, was offered as INSTALL on servers that already had it, and
  its row in the inventory list stayed *not in known-apps.psd1*. Three causes, each fixed:
  - **Match.** The Register form took Match from the installer's own product name, and a copy from the vendor's `.exe`
    installer is listed under another one (*Wireshark 4.4.2 x64* against *Wireshark*). The form now starts Match wide
    enough for the names the inventory lists the product under (`Wireshark*`), turns a version number in the name
    into `*` (*PuTTY release 0.85 (64-bit)*), never widens onto another product, offers that Match first in the list,
    and its preview names any such name Match leaves out.
  - **The software library is a reference for the currency verdict.** A product that a registered package covers is
    **Behind** while `software\` holds a newer installer and **Current** when it does not, whether or not
    `data\known-apps.psd1` names the product. Registering is enough; nothing is typed into the catalogue.
  - **An `.msi` that refuses the `.exe` installer's copy.** Wireshark's `.msi` carries a launch condition that names
    the copy its `.exe` installer leaves, and ends with error 1603 while that copy is there. The tool reads such a
    rule from the `.msi` itself (LaunchCondition, AppSearch, RegLocator), keeps it with the file's vetting, and the
    server's cell reads **Remove 4.4.2 first** instead of INSTALL or UPDATE: remove that copy, then INSTALL. The
    copy a Wireshark `.exe` leaves has an uninstaller the tool does not run (it reads **by hand**, see *Changed*),
    so it is removed on the server. The inventory row says the same, and the Register form lists the rule.

## Download Toolkit [1.1] - 2026-11-18

### Added

- **The simple companion** (`companion\simple\Simple-Companion.html`): one page for a browser, for an internet-side PC
  where the Download Toolkit cannot run - application control (AppLocker, WDAC and similar) holds PowerShell in
  ConstrainedLanguage mode, or scripts are blocked altogether. A browser is all it needs; nothing is installed.
  - A plain text file, `deployed-versions.txt` (`Name = version`, a note after `#`), holds what the site has
    deployed. The page opens it, remembers it and saves it in place (Microsoft Edge, Google Chrome); the file is
    git-ignored and `deployed-versions.example.txt` is the list to start from.
  - A **Settings** tab says what the site runs, as ticks - the Windows Server versions, the .NET Framework versions,
    SQL Server 2016 to 2025 and Management Studio, the software - and each tick adds or removes rows. Software of the
    site's own is added with the page it is published on and its release notes.
  - Every product links the place it is published: the Update Catalog searched for the product (no month in the
    search, so a month without a release still lists the earlier ones, newest first), Microsoft's release list, the
    vendor's page, the release notes. .NET Framework has a row for each .NET version, and its search names it.
  - **Latest at the source** and a **Status** column (*Up to date*, *Update*): **Check sources** reads the newest
    version where the vendor lets a page read its list (WinSCP, Wireshark, Notepad++, OpenSSH, Firefox ESR - the
    addresses and patterns of `data\products.psd1`); elsewhere it is typed in from the link.
  - **Check a file** compares a downloaded file with the deployed version (*Deployed*, *Newer*, *Older*). The version
    is read from the file name and from inside the file as its Properties show it (an `.msi`'s ProductVersion or the
    version in its Comments, an `.exe`'s Product version). The page works out the SHA256 and SHA1, compares the SHA1
    in an Update Catalog file name, reads the vendor's published SHA256 where a page may (**Read from the source**),
    and searches a vendor's whole list of hashes for the file's own (**Search the copied list**, a paste, or the
    list's file dropped on the row). A .NET Framework or SQL Server file on the row of another version is a
    *Wrong file*; a hash that does not match is a *Mismatch*.
- **Start from text**, for a PC whose execution policy refuses the unsigned launcher (*"... is not digitally
  signed"*) while the language mode is FullLanguage: the launcher is read and run as text, reads its building blocks
  the same way, says so in the log and on the About tab, and a task registered from such a session starts the same
  way. No elevation and no signing; `companion\README.md`, *Where PowerShell refuses the file*.
- Schedule tab: a *Problem* row when the task ended with 1 and the tool recorded no run after it started (PowerShell
  did not get to run the tool), and when the task starts the launcher as a file although the session had to be
  started from text.

### Changed

- The launcher's message in ConstrainedLanguage mode, its header, the About page and the manuals name the simple
  companion as the way to work on such a PC. `companion\README.md` has a table of which one to use.
- The main manual describes the internet side (*The internet side: the Download Toolkit and the simple companion*).

## Download Toolkit [1.0] - 2026-11-17

### Added

- First release of the Airgap Download Toolkit (`companion\Start-DownloadToolkit.ps1`): on the side that has
  internet it finds the newest appropriate Windows and .NET Framework cumulative updates in the Microsoft Update
  Catalog, VMware Tools and the software installed offline, fetches each file, checks it (size, the hash the source
  publishes, the Authenticode signature, a SHA256 of its own) and keeps the library in the folders the WinRM toolkit
  reads, by hand or as a scheduled task. It runs as an ordinary user. See `companion\README.md` and
  `companion\SOURCES.md`.

## [2.2.0] - 2026-11-08

### Added

- Saved results (`lib\14-State.ps1`): the last result of every collector is kept per server in `state\servers\` and
  shown again at the next start, so every console opens with what it knew. Each grid has a **Last checked** column
  with the date and time of the result it paints, the cell green, amber or red by age (`ResultFreshDays`,
  `ResultStaleDays` on the Settings tab). A check that fails keeps the last good result and says so; an action never
  acts on it. `KeepResults` turns the writing off, `ResultsKeepDays` prunes old files. The window opens first and
  reads the files behind a small *Loading last data* box that counts them off.
- A row claims only what its own check collected: one console's check fills part of another's table (every button
  collects the status and the inventory, a Health check the settings), and such a row now says **partial** in grey,
  names what is missing, carries no pass rate and counts for nothing on the dashboards. A check whose collector was
  never run is grey (no verdict) instead of amber. *Last checked* is the oldest of the collectors a row relies on.
- Every pop-up window wears a frame in a darker shade of the brand blue, like the main window.
- Licensing (`lib\47-Licensing.ps1`): every software check, Security audit and self-check also collects, read-only,
  the hardware the licensing models count on (sockets, cores, physical or virtual, a Hyper-V host's VMs), the OS
  edition, the activation state and channel of Windows (and Office) with the KMS host used, a KMS host's counts, an
  RD Licensing server's CAL key packs (installed, issued, available) and issued CALs, an RD Session Host's licensing
  mode, licence servers and grace days; SQL Server and Exchange editions come from the inventory. The **Software
  report** gains three sections: the licensing models (Windows Server per core or per processor, Standard's two VMs
  per core set, Datacenter, the per-VM option, Essentials; SQL Server per core or Server + CAL by edition; Exchange;
  RDS CALs; Office; volume or direct activation) with the count each is driven by, the totals of the servers shown
  (core licences needed by product among them) and one row per server; **Licensing (shown)** on the Software console
  opens the same as a page; four Security checks (SEC-LIC-01 to 04) light the Servers grid. The counting rules were
  checked against Microsoft's Product Terms and licensing guides; the report and the page list the references.
- Health console: **Scripts and tasks (ticked)** (`lib\31-Health-Scripts.ps1`) reads, on the ticked servers, every
  scheduled task outside `\Microsoft\` (state, author, account and run level, triggers in words, the action and the
  script it runs, last run and result) and every PowerShell script under the folders named on the Settings tab
  (every fixed drive when none), each parsed and never run: its functions, what it does, the scripts it calls, its
  signature; a password in clear, an encoded command, code downloaded and run, a folder every user can write to and
  a missing script are flagged. The walk is bounded: a folder it cannot read is one line, junctions are never
  followed, vendor folders (the profiles' module folders too) are skipped by rule, each script is analysed the
  moment it is found, and a time budget per server ends the walk with a PARTIAL note and every script listed
  complete. The result goes to `reports\Scripts-<date>.html` + CSV and the server's Health page, and is saved like
  every collector's; a rescan that fails keeps the earlier scan for the report, with a note in its Scan column.
- The Software report now carries every installed product of every server (an inventory, not only the registered
  packages) and a server inventory table (OS, build, .NET, SQL Server, Exchange, roles and features).
- A copy written by **Copy for a server** starts as the spoke by itself (its `settings\spoke.json` is marked), so a
  plain start of the launcher is enough on the server; its `INSTRUCTIONS.txt` is never read as a server list.
- A spoke reads the hub's vetting caches (`patches\_info`, `software\_info`) and trusts them, so its first load does
  not read every update file over the share, and it never writes into the hub's folders. The software vetting cache
  is keyed by the path under `software\` instead of the full path, so one cache serves the hub and its spokes.
- O/S Patching: the inventory always rides along with a status check (the tick box is gone). **Clear saved data
  (ticked)** forgets everything held on this PC for the ticked servers: every console's results and their
  `state\servers\` file; the servers are not touched.
- Servers the toolkit cannot reach over WinRM (a hardened domain controller): `; winrm: no` on the server's line (or
  `# winrm: no` for a whole group file) keeps every console and action away from it. A small green block at the right
  end of the O/S Patching toolbar serves them: **Mark winrm: no (ticked)** writes the entry for the ticked servers and
  takes it off again; **Copy for a server** writes one `state\server-copies\<server>-local-winrm\` per ticked marked
  server (every marked server when nothing is ticked), a ready-to-carry copy of the toolkit
  (scripts, catalogues, standards, pictures, settings; no patches, installers, server lists or results) with
  `settings\spoke.json` filled in with this toolkit's folders as the server sees them (`\\<this PC>\<drive>$\...`),
  `INSTRUCTIONS.txt` and, when asked, `Run-SelfCheck.ps1`; **Import results** takes a results file in. On the server,
  `Start-WinRMToolkit.ps1 -SelfCheck` writes its one results file, and a file written into the hub's
  `state\servers\` share is picked up at the next Reload.
- `Start-WinRMToolkit.ps1 -Spoke`: the window on a server the hub cannot reach, working on that computer only, from
  the hub's `patches\` and `software\` (asked for at start, kept in `settings\spoke.json`), its results file written
  where the hub reads it.

### Changed

- The box **Stop the Trellix Agent services first** (O/S Patching and Software tabs) starts unticked; tick it, or set
  `StopTrellixAgentForInstall` on the Settings tab, where the agent blocks installs.
- Security grid: the Light column is gone (the row colour says it) and so is the Class column (the class is on the
  server's page and in the reports). A server marked `winrm: no` has a grey name cell in every console.
- HTML reports and pages: no table carries a Light column any more (the row colour says it); the CSV files beside a
  report keep it for filtering. A click on a column heading sorts the table by that column, a second click the other
  way round. A wide table (the Scripts report's tasks and scripts) is laid out in fixed column widths: a date or a
  size never breaks, a path wraps inside its cell at a backslash, and the page shows a task's full name and a
  script's name and folder while the CSV keeps the path and every column. In the Scripts report a script file named
  in a task's Scripts cell or a script's Calls cell is a link that filters the page by that name.
- The licensing counting rules are headed lists of short points (Windows Server, Essentials, CALs, SQL Server,
  Exchange, RDS, KMS, Office, the agreement) in the Software report, on the Licensing page and on a server's page,
  instead of one paragraph.
- Software console: the inventory list shows every product at start (**Show all products** ticked); untick it for
  only the products needing attention.
- A `CHECKSUMS.txt` in the root folder (a checksum list written beside `patches\` and `software\`) is not read as a
  server list.
- Security console: the ISM release the checks are modelled on (September 2026) is named on the Servers page header
  and the Security profile page, on every server and control page and in every security report; it comes from the
  catalogue's `Release` field, so a catalogue built from a newer ISM carries its own release name.
- Security console: a repaint is several times faster with many servers (the Controls page, the GPO recommendations
  and the tailoring lookups index their rows once instead of scanning them for every check), and while any console
  repaints the status bar says so with a wait pointer.

### Fixed

- A software install or stage plan refuses a server whose latest check failed, as the O/S patch plan already did; the
  grid may still show the last good result, but nothing acts on it.
- **Clear saved data (ticked)** also removes a results file a self-check or a spoke wrote under the server's own name
  with its domain, so the forgotten data does not come back at the next start.
- A spoke whose results folder is the hub's share reads only its own file there, never prunes the share, and never
  creates patch or package folders under the hub's `patches\` and `software\`.
- `Start-WinRMToolkit.ps1 -SelfCheck` run inside a copy for a server uses the results folder the hub baked into the
  copy unless one is typed.
- A results file that could not be read (being written, a share hiccup) is read again at the next Reload instead of
  being treated as read and unchanged.
- A list setting on the Settings tab (the scripts scan's folders) takes any number of items; the length limit is per
  item.

## [2.1.0] - 2026-11-03

### Changed

- The repository moved from `rumblecipher/Offline-Updates` to `fusetech-labs/airgap-winrm`, and the product is now
  the Airgap WinRM Toolkit, published by Fusetech (https://fusetech.com.au). The source link in the About tab and
  the README point at the new repository.
- The toolkit is licensed under the PolyForm Noncommercial License 1.0.0 (see LICENSE and COMMERCIAL.md). Every
  published script now carries a licence header (Copyright Fusetech, SPDX-License-Identifier
  PolyForm-Noncommercial-1.0.0); the scripts need re-signing.
- Internal names are unchanged so existing deployments keep working: the `\WinRMToolkit\` task folder, the
  `OfflinePatcher` event source, `Start-WinRMToolkit.ps1`, the settings keys and the file layout.
- The window title ends "offline, over WinRM" instead of naming the port.
- Health grid: the Light column is gone (the row colour already says it), and every cell that stands for a check
  carries that check's own colour, so a green or amber cell shows inside a row that is red for another finding.
- SOE standards, Add by hand: the item form shows only the boxes the chosen type uses, offers a list wherever a
  value must match exactly (type, agents, setting keys, start types, states), fills a registry or file rule from the
  known configuration points, keeps what was typed when something is missing, and has a Help button.
- Support and licensing enquiries go to products@fusetech.com.au; the About tab shows it and the Fusetech website.

### Added

- LICENSE (PolyForm Noncommercial 1.0.0 with the required notice), COMMERCIAL.md (when a commercial licence is
  needed) and SECURITY.md (how to report a vulnerability).
- A trademark note at the foot of the README.
- The Fusetech look: a frame in the brand blue round the window, a window icon drawn at start-up (the logo's
  bolt on a blue square, no picture file to ship) and the same icon as the favicon of every HTML page.
