data\  -  the catalogues the consoles read
=================================================================

Every file here is a PowerShell data file (.psd1): values only, never code.
Edit them in Notepad; the tool re-reads a file when it changes (the one
exception is security-settings.psd1: its entries become checks when the tool
starts, so restart after editing it).  Keep them ASCII (no typographic quotes -
PowerShell treats them as string delimiters).

The toolkit never goes online.  The files kept by hand carry an "AsOf" date
(benign-services.psd1 has none): refresh them from the vendor pages named
inside, then update AsOf.  The generated files name their release.

File                   What it holds                                  Used by
---------------------  ---------------------------------------------  ----------------
known-apps.psd1        third-party products: Match pattern, Latest    O/S Patching console
                       version, release cadence, end-of-life mark,    (Software grid:
                       note.  "Current / Behind / Stale / End of       Current, Behind,
                       life" verdicts come from here.                  Stale, Ageing, EOL)

product-patches.psd1   Windows: the latest cumulative update per      O/S Patching console
                       build (KB, UBR, release date) and the end of   and Security
                       support date.  Fill in the builds left blank   SEC-OS-07,
                       from the vendor history pages.  DotNet,        SEC-PAT-01 to -05
                       DotNetRuntime, Sql and Exchange are tables
                       for your own notes: no console reads them.  A
                       Windows entry may say what the vendor says of
                       the update (Critical, Exploited = $true or
                       $false; Rated = the day that was read): with
                       them SEC-PAT-03 judges the shorter timeframes.
                       Where the Download Toolkit's file
                       patches\update-ratings.json has come across,
                       the checks read its updates as well - every
                       cumulative update of a build, with what
                       Microsoft says of each; an update both name
                       is taken from that file.
                       WindowsHistory (optional): earlier months'
                       KB + UBR, so a server already past an older
                       file shows "Installed (build)", not READY.

benign-services.psd1   automatic services that are allowed to be      Health console
                       stopped (trigger-started, on-demand), the      H-SVC-01,
                       scheduled-task result codes that mean "fine",  H-TSK-01,
                       and products ignored by the dormant-software   H-SW-01
                       check.  Service entries may use wildcards
                       (GoogleUpdaterService*, CDPUserSvc_*).

soe-agents.psd1        the agents looked for on every server and how  Health (agents),
                       each is recognised: name, service names, exe,  SOE standards,
                       product match.  Add your own (SIEM forwarder,  Security SEC-AV,
                       EDR, backup agent).                            SEC-LOG-01

security-settings.psd1 the EXPECTED value of every setting the        Security console
                       Security console checks one-for-one: audit     (89 data-driven
                       policy subcategories, account policy, security checks)
                       options, user rights, hardening registry keys.
                       Fields: Id, Group, Title, Key, Op, Expected,
                       Ism, ML, Severity, Fix, [Applies],
                       [NotConfiguredOk], [Unset], [UnsetOn],
                       [ExpectedAt] (the value at a classification:
                       @{ S = '17'; TS = '20' }).
                       ML = the lowest Essential Eight level among the
                       controls cited (essential-eight.psd1).  Tune
                       with the console's tailoring rather than by
                       weakening this file.

ism-catalogue.psd1     GENERATED - do not edit.  Every ISM control:   Security console
                       Id, Section, Topic, Rev, Updated, the          (ISM wording in
                       classification columns NC / OS / P / S / TS,   details and
                       and the control text, generated from the ISM   reports; which
                       annex spreadsheet; its header names the        controls apply at
                       release.                                       your classification)
                       Source: Australian Signals Directorate, Information Security Manual,
                       (c) Commonwealth of Australia, licensed under Creative Commons
                       Attribution 4.0 (https://www.cyber.gov.au/ism).

essential-eight.psd1   GENERATED - do not edit.  The controls the     Security console
                       ISM marked with an Essential Eight maturity    (the Essential
                       level, as its last release to carry the        Eight view: the ML
                       levels had them: Id, ML, Topic, Text.  Its     column, the target,
                       header names that release.  Same source and    the text of a
                       licence as the ISM catalogue.                  rescinded control)

asd-essentials.psd1    GENERATED - do not edit.  ASD Essentials for   Security console
                       enterprise IT: the eight Domains, the          (the ASD Essentials
                       Principles, and the Actions with the domains   view: domains,
                       each applies to, ASD's indicators of good      actions, the rating
                       practice (NE, PE, FE) and the controls its     window, the
                       evidence guide names (Ism, E8).                assessment report)
                       Source: Australian Signals Directorate, ASD Essentials for
                       enterprise IT, (c) Commonwealth of Australia, licensed under
                       Creative Commons Attribution 4.0 (https://www.cyber.gov.au).

essentials-evidence.psd1  which check counts as evidence for which    Security console
                       action of ASD Essentials.  Evidence: Control   (the Evidence,
                       (an ISM control a check cites), Action, Shows  Audit and In
                       (what the check's result says about the        evidence columns,
                       action), for the audit's own rating Ne and     an action's page,
                       Pe (the statement of ASD's indicators the      the Essentials
                       check speaks to), and Fe (the statements of    action column)
                       "fully effective" its result is evidence
                       for, shown as in evidence where every result
                       is met).  Rated: the actions the
                       audit rates, each with what is left to the
                       assessor (Open).  Successors: a control of
                       today's ISM that stands where a rescinded one
                       stood which ASD's guide still names (Control,
                       Replaces, Why).  NotUsed: a control the guide
                       names that is left out, and why.  Toolkit: what
                       the toolkit itself puts in place for an action
                       (Action, Fact - the record read for it - Does,
                       Not: what that leaves open).

essentials-domains.psd1  which ASD Essentials domain a server belongs  Security console
                       to, by what the audit shows of it.  Rules:      (the box of the
                       Domain, Fact (Class, DomainController,          domains on the
                       CertificationAuthority, ThisComputer, Feature,  Security profile
                       Product), Is (the class, the feature or the     page, the domains
                       product name; * = any text), Unless, Why (the   of the ASD
                       phrase the pages show).  Default: the domain    Essentials view)
                       of a server no rule places.

soe-config-points.psd1 the configuration points an SOE deployment              Health console
                       customises per server: WSUS server, KMS host, NTP      (SOE standards
                       source, DNS suffixes, event-forwarding collector,      page, "Check
                       SNMP contact, page file, Defender exclusions, the      health" reads
                       Zabbix / Splunk / NXLog / Trellix agent server         every point)
                       addresses.  Fields: Name, Type (registry | file),
                       Path, Key (value name; * = all; file setting; or
                       re:<regex>), Note.  Read-only probes - a point can
                       only make the tool READ a value.  Add your own.

software-packages.psd1 what the Software console may deploy, update or    Software console
                       remove, and exactly how: Id, Folder (under         (installer vetting,
                       software\; the Id when left out), Name, Match      verdicts, the command
                       (Uninstall DisplayName), FilePattern, VersionFrom  line on the server,
                       / VersionRegex, Installer (msi | exe), Arguments   what UNINSTALL may
                       (msi) or InstallArguments / UpdateArguments (exe;  remove)
                       {log} = the installer log, {file} = the staged
                       file; an exe must suppress the reboot), Modes
                       (Install / Update / Uninstall), Requires (hardware,
                       e.g. VMware*), Signers (the O= of the Authenticode
                       signer starts with one of these), AllowUnsigned,
                       Note.  ProtectedProducts: what UNINSTALL never
                       removes.  Ships with VMware Tools, a commented MSI
                       template and the packages registered so far.

command-cheatsheet.psd1 the Commands console's cheat sheet: Sections,    Commands console
                       each with a Name and Commands (Command + What).   (the cheat sheet
                       ONE command per entry - its answer feeds the      on the right)
                       next one, no chains.  <name>, <path> ... are
                       placeholders, selected when the command is put
                       in the box.  Whether a command may change a
                       server is worked out by the tool, not written
                       here.  Add your own.

syslog-events.psd1     which Windows events the task "Windows events  Commands console
                       to syslog" sends.  Categories: each a set of   (Task Scheduler:
                       event queries (Queries: Log, Select and,       Settings, Estimate
                       where some are left out, Suppress) with an     volume, the task's
                       Id, a Name, About, Source (ASD: a              config.json on a
                       subscription of the Australian Signals         server)
                       Directorate's guidance "Windows event logging
                       and forwarding", named under File; Toolkit:
                       added by this toolkit) and On (ticked until an
                       administrator decides otherwise).  The ASD
                       queries are used under the licence printed in
                       the file.  Add your own; test a query in Event
                       Viewer first.  Guidance and Repository: where
                       ASD publishes the two.  Controls: the controls
                       of the ASD ISM whose text names a kind of event
                       a category selects, for the Category guide.

gpo-guidance.psd1      how to close each Security gap with Group      Security console
                       Policy.  Gpos: the GPOs recommended, one per   (GPO recommendations
                       area.  Settings: per check Id (Check) - the    page, GPO plan,
                       GPO, the path in the Group Policy Management   report)
                       Editor, the value, Default (what Windows does
                       when nothing sets it, shown as "not set - ..."),
                       Rsop (how to recognise the setting
                       in a server's Resultant Set of Policy: R: an
                       administrative template, V: a security option,
                       S: account policy, U: a user right, D: advanced
                       audit), Impact (what could break), Expect
                       (None / Low / Review when no impact check
                       answers) and Probes (the impact checks run on
                       the server - their names are in
                       lib\45-Security-Gpo.ps1, $ImpactProbes).

network-roles.psd1     what a listening port or a program is called   Networks console
                       and the role it plays (Web, Application,       (the Service and
                       Database ...).  Ports: a port by its number;   Role columns, the
                       Programs: a program by its file name (* for    tiers, candidate
                       any characters) - a database on a port of      applications) and
                       its own is still a database.  Shared = $true:  "Find portals" of
                       nearly every server uses it, so a connection   the Shared Links console
                       to it does not make two servers one
                       application.  ServerRole = $true: it is what
                       its server is there for all the same.  Tiers:
                       the roles drawn as the tiers of an
                       application.  Add your own.

portal-catalogue.psd1  Categories: the categories a link can be put   Shared Links console
                       in.  Known: web consoles named by their web    (the categories,
                       site or application in IIS, their program or   "Find portals...")
                       their service, narrowed by Port where one is
                       given - the Name, Category and Vendor of the
                       link, and where it helps the Scheme and the
                       Path of the sign-in page.  NotPortals and
                       NotSites: addresses and web sites that are
                       never offered.  Appliances: the consoles of
                       what is no server of the lists - an appliance,
                       a Linux server, a management card - named by
                       the short name of the host (Host) or by the
                       port a listed server was seen to call it on
                       (SeenPort).  PagePorts, PageTitles, NotTitles:
                       for the second tick of the window - the ports
                       a host in no list is asked on for its web
                       page, the words of a title that say whose
                       console it is, the titles that say nothing.
                       Add your own.

Keys the checks read (Settings and SecurityPolicy collectors)
-------------------------------------------------------------
  Audit:<subcategory>    auditpol /get /category:* /r      e.g. Audit:Logon = Success and Failure
  Sec:<name>             secedit [System Access]           e.g. Sec:LockoutBadCount = 5
  Right:<privilege>      secedit [Privilege Rights]        e.g. Right:SeDebugPrivilege = *S-1-5-32-544
  Reg:<leaf>             secedit [Registry Values]
  LegacyAudit:<category> secedit [Event Audit]            the nine legacy categories
  everything else        the Settings collector (registry values, cmdlets, features)
                         - the full key list is in the Code Tour under "Settings keys".

Operators in security-settings.psd1
-----------------------------------
  eq  ne                the same text / another text (case ignored)
  ge  le                at least / at most (compared as numbers)
  between               Expected '1-900'
  in                    Expected 'a;b;c'
  contains              substring
  subset                every entry of the actual list is in Expected ('a;b')
  match                 regular expression
  report                show the value, never fail

A value that was not collected gives a Warn, never a Pass.  A value that was read and
is not configured is judged by what Windows does then: a Pass with NotConfiguredOk =
$true, a Fail with Unset = 'Fail' (UnsetOn = '<regex>': only on a Windows whose name
matches), else a Warn - with the default, where gpo-guidance.psd1 gives one.

Size note: PowerShell's own data-file loader gives up at roughly 2,000 values in one
file.  The toolkit reads bigger files (the ISM catalogue) through its own reader
(Import-DataFileSafely in lib\10-Checks.ps1), which applies the same values-only rule.
