@{
    # =================================================================
    #  essentials-evidence.psd1  -  which ASD Essentials action the result
    #  of a Security check is evidence for.  Maintained BY HAND.
    #
    #  ASD's "Assessment evidence guide for enterprise IT" names, for every
    #  action, ISM controls as potential evidence sources
    #  (data\asd-essentials.psd1 holds that list).  A check counts for an
    #  action only when both hold:
    #    - the check cites a control the guide names for that action - or a
    #      control of a later ISM release that stands where a rescinded one
    #      named by the guide stood (the Successors table), and
    #    - what the check reads on a server says something about the action.
    #      Shows says what - and what it does not read.
    #  A cited control the guide names, left out for every action, is in
    #  NotUsed with the reason.  A control the guide names for several
    #  actions counts only for those listed here.
    #
    #  The guide says of its list: "The list is not intended to define the
    #  controls required to meet the intent of the actions."  The checks
    #  are evidence for whoever rates the action.
    #
    #  THE AUDIT'S OWN RATING.  For the actions listed in Rated the audit
    #  gives a rating itself, by ASD's indicators of good practice (the NE
    #  and PE statements of an action in data\asd-essentials.psd1, counted
    #  from 1).  An evidence row of such an action names the statements
    #  the results of its checks speak to:
    #    Ne = n   "not effective" statement n applies when no result of the
    #             checks that name it is met on the audited servers of the
    #             domain;
    #    Pe = n   "partially effective" statement n applies when some of
    #             their results are met and some are not - and, on a row
    #             without Ne, as soon as one is not.
    #  A row without Ne and Pe is evidence only: no statement says what
    #  its check reads.
    #  The audit never rates an action fully effective.  Open says what
    #  the action asks beyond what the checks read; that part is the
    #  assessor's.  An action is not in Rated where its checks read one
    #  corner of it, or something beside it.
    #
    #  STATEMENTS IN EVIDENCE.  A row of any action - rated by the audit
    #  or not - can name the "fully effective" statements (FE, counted
    #  from 1) that say what its check reads:
    #    Fe = n   statement n is in evidence for a domain when every
    #             result of the checks that name it is met on the audited
    #             servers of the domain: none short, none unread, none
    #             left unjudged.
    #  Several numbers on a row are the statements those results show
    #  together: hardening values met on every server are the baseline
    #  applied, its deployment validated by a technical assessment - the
    #  audit - and the figures of its coverage.
    #  A statement in evidence is shown, and offered as the evidence of a
    #  rating the assessor gives.  It is no rating itself: the other
    #  statements of the action are the assessor's to establish.  A row
    #  gets no Fe where the statement asks for more than a result can
    #  show - "consistently met" is not read from one audit.
    #  Amber = '...' on a row: an amber result of its checks is not a gap
    #  but the state named - an update not yet installed and still inside
    #  its timeframe - and counts with the results that are met.
    # =================================================================
    AsOf = 'October 2026'            # the guide this table was read against
    IsmRelease = 'December 2026'     # the ISM release the checks cite

    Evidence = @(
        # ---- Govern ----
        @{ Control = 'ISM-1501'; Action = 'IT.GOV-14.1'; Shows = 'Which servers run an operating system the vendor no longer supports. How the risk of such a server is treated is not read.' }

        # ---- Identify ----
        @{ Control = 'ISM-1493'; Action = 'IT.IDE-01.2'; Shows = 'Nothing is read from the server: the check is the place to record where the software register is kept.' }

        # ---- Protect: secure system lifecycle ----
        @{ Control = 'ISM-0380'; Action = 'IT.PRO-01.1'; Shows = 'Whether a component the server does not need is still installed.' }

        # ---- Protect: identity, credential and access management ----
        @{ Control = 'ISM-0383'; Action = 'IT.PRO-13.1'; Ne = 2; Pe = 2; Fe = 2; Shows = 'Whether the default accounts of Windows are disabled.' }
        @{ Control = 'ISM-1260'; Action = 'IT.PRO-13.1'; Ne = 2; Pe = 2; Fe = 2; Shows = 'Whether a server application still accepts its built-in logon.' }
        @{ Control = 'ISM-1648'; Action = 'IT.PRO-13.1'; Pe = 3; Shows = 'Whether a privileged account has gone unused for more than 45 days and is still enabled.' }
        @{ Control = 'ISM-1957'; Action = 'IT.PRO-13.2'; Shows = 'Whether the private key of a certification authority is held by a hardware security module.' }
        @{ Control = 'ISM-1055'; Action = 'IT.PRO-13.5'; Ne = 3; Pe = 3; Fe = 1; Shows = 'Whether the server''s settings refuse LAN Manager and NTLM version 1.' }
        @{ Control = 'ISM-1685'; Action = 'IT.PRO-13.6'; Ne = 2; Pe = 1; Fe = 1; Shows = 'Whether the local administrator password is managed for each server on its own.' }

        # ---- Protect: least privilege access ----
        @{ Control = 'ISM-1508'; Action = 'IT.PRO-12.3'; Ne = 1; Pe = 1; Shows = 'Who holds the privileged rights and group memberships on the server.' }
        @{ Control = 'ISM-1852'; Action = 'IT.PRO-12.3'; Ne = 1; Pe = 1; Shows = 'Who is in the local groups that allow a remote logon.' }
        @{ Control = 'ISM-1249'; Action = 'IT.PRO-12.3'; Ne = 1; Pe = 1; Shows = 'Whether a server application runs as an account of its own without administrator rights.' }

        # ---- Protect: secure administration ----
        @{ Control = 'ISM-1380'; Action = 'IT.PRO-05.1'; Shows = 'Nothing is read from the server: the check is the place to record how privileged users are kept in a privileged environment.' }
        @{ Control = 'ISM-1387'; Action = 'IT.PRO-05.1'; Shows = 'Nothing is read from the server: the check is the place to record that administration goes through jump servers.' }
        @{ Control = 'ISM-1509'; Action = 'IT.PRO-05.3'; Ne = 1; Pe = 1; Fe = 1; Shows = 'Whether the server records privileged logons and the use of sensitive privileges.' }
        @{ Control = 'ISM-1650'; Action = 'IT.PRO-05.3'; Ne = 1; Pe = 1; Fe = 1; Shows = 'Whether the server records changes to accounts and security groups.' }

        # ---- Protect: secure configuration management ----
        @{ Control = 'ISM-1409'; Action = 'IT.PRO-04.1'; Shows = 'Which hardening settings are in effect on the server. The written baseline and its approval are not read.' }
        @{ Control = 'ISM-1409'; Action = 'IT.PRO-04.2'; Ne = 1; Pe = 3; Fe = @(1, 2, 3); Shows = 'Whether the hardening settings are in place on the server.' }
        @{ Control = 'ISM-1622'; Action = 'IT.PRO-04.1'; Shows = 'Whether PowerShell runs in Constrained Language Mode for users. The written baseline and its approval are not read.' }
        @{ Control = 'ISM-1622'; Action = 'IT.PRO-04.2'; Ne = 1; Pe = 3; Fe = @(1, 2, 3); Shows = 'Whether PowerShell runs in Constrained Language Mode for users.' }
        @{ Control = 'ISM-1246'; Action = 'IT.PRO-04.2'; Ne = 1; Pe = 3; Fe = @(1, 2, 3); Shows = 'Whether a hardening setting of a server application is in place.' }
        @{ Control = 'ISM-1621'; Action = 'IT.PRO-04.1'; Shows = 'Whether the PowerShell 2.0 engine is removed. The written baseline and its approval are not read.' }
        @{ Control = 'ISM-1654'; Action = 'IT.PRO-04.1'; Shows = 'Whether Internet Explorer 11 is disabled or removed. The written baseline and its approval are not read.' }
        @{ Control = 'ISM-1655'; Action = 'IT.PRO-04.1'; Shows = 'Whether .NET Framework 3.5 is removed. The written baseline and its approval are not read.' }
        @{ Control = 'ISM-1686'; Action = 'IT.PRO-04.1'; Shows = 'Whether Credential Guard is running. The written baseline and its approval are not read.' }
        @{ Control = 'ISM-1861'; Action = 'IT.PRO-04.1'; Shows = 'Whether Local Security Authority protection is on. The written baseline and its approval are not read.' }
        @{ Control = 'ISM-1896'; Action = 'IT.PRO-04.1'; Shows = 'Whether memory integrity is on. The written baseline and its approval are not read.' }

        # ---- Protect: vulnerability management ----
        @{ Control = 'ISM-2202'; Action = 'IT.PRO-06.1'; Shows = 'Nothing is read from the server: the check is the place to record the vulnerability scanner and how often it runs.' }
        @{ Control = 'ISM-2203'; Action = 'IT.PRO-06.1'; Shows = 'Nothing is read from the server: the check is the place to record the vulnerability scanner and how often it runs.' }
        @{ Control = 'ISM-2189'; Action = 'IT.PRO-06.2'; Ne = 2; Pe = 1; Amber = 'within the timeframe'; Shows = 'Whether the newest cumulative update of Windows is installed, and how long it has been out. Other software is not read.' }
        @{ Control = 'ISM-2190'; Action = 'IT.PRO-06.2'; Ne = 2; Pe = 1; Amber = 'within the timeframe'; Shows = 'Whether the newest cumulative update of Windows is installed, and how long it has been out. Other software is not read.' }

        # ---- Protect: trustworthy software ----
        @{ Control = 'ISM-1490'; Action = 'IT.PRO-07.1'; Ne = 1; Pe = 1; Fe = 1; Shows = 'Whether application control is enforced on an internet-facing server.' }
        @{ Control = 'ISM-1656'; Action = 'IT.PRO-07.1'; Ne = 1; Pe = 1; Fe = 1; Shows = 'Whether application control is enforced on the server.' }
        @{ Control = 'ISM-1657'; Action = 'IT.PRO-07.1'; Fe = 1; Shows = 'Whether application control covers scripts and installers as well as programs.' }

        # ---- Protect: backups ----
        @{ Control = 'ISM-1511'; Action = 'IT.PRO-10.1'; Shows = 'Nothing is read from the server: the check is the place to record how backups are taken and kept.' }

        # ---- Detect ----
        @{ Control = 'ISM-1405'; Action = 'IT.DET-01.3'; Shows = 'Nothing is read from the server: the check is the place to record the central logging facility.' }
        @{ Control = 'ISM-1623'; Action = 'IT.DET-01.2'; Shows = 'Whether the server produces the PowerShell events. Whether they reach a central store is not read by this check.' }
        @{ Control = 'ISM-1660'; Action = 'IT.DET-01.2'; Shows = 'Whether the server produces application control events. Whether they reach a central store is not read by this check.' }
        @{ Control = 'ISM-1889'; Action = 'IT.DET-01.2'; Shows = 'Whether the server records process creation with its command line. Whether the events reach a central store is not read by this check.' }
        @{ Control = 'ISM-0988'; Action = 'IT.DET-02.1'; Fe = 1; Shows = 'Whether the server takes its time from the domain or a time server.' }
    )

    # The actions the audit rates by itself, and what each asks beyond what the checks read.
    Rated = @(
        @{ Action = 'IT.PRO-04.2'; Open = 'That the values checked are the baseline the organisation approved, and the baselines of what is not a Windows server.' }
        @{ Action = 'IT.PRO-05.3'; Open = 'Administrative platforms that are not Windows servers, and whether the events hold the user, the time and the target.' }
        @{ Action = 'IT.PRO-06.2'; Open = 'Updates of other software than Windows, the timeframes the organisation set for itself, and the record of exceptions.' }
        @{ Action = 'IT.PRO-07.1'; Open = 'The list of approved software and its review, how integrity is verified, and the record of exceptions.' }
        @{ Action = 'IT.PRO-12.3'; Open = 'What each account may do beyond the rights and groups of a server, and separate accounts for privileged and day-to-day work.' }
        @{ Action = 'IT.PRO-13.1'; Open = 'The review of accounts within the organisation''s period, and the accounts of systems other than these servers.' }
        @{ Action = 'IT.PRO-13.5'; Open = 'The assessment of which legacy protocols are in use, protocols other than LAN Manager and NTLM, and the record of exceptions.' }
        @{ Action = 'IT.PRO-13.6'; Open = 'Service, machine and privileged account credentials: the checks read the local administrator password only.' }
    )

    # A control of the ISM release in IsmRelease that stands where a rescinded control named by the guide stood.  The
    # pairing is this toolkit's reading of the two texts - neither the ISM nor the guide states it - and every page
    # that shows it says so.
    Successors = @(
        @{ Control = 'ISM-2189'; Replaces = 'ISM-1694'; Why = 'Both set the time to patch an internet-facing server where the vulnerability is non-critical and no exploit exists: two weeks then, seven days now.' }
        @{ Control = 'ISM-2190'; Replaces = 'ISM-1902'; Why = 'Both set the time to patch a server that is not internet-facing where the vulnerability is non-critical and no exploit exists: one month then, two weeks now.' }
        @{ Control = 'ISM-2202'; Replaces = 'ISM-1701'; Why = 'Both ask for a vulnerability scanner used at least daily on internet-facing servers.' }
        @{ Control = 'ISM-2203'; Replaces = 'ISM-1702'; Why = 'Both ask for a vulnerability scanner on servers that are not internet-facing: at least fortnightly then, weekly now.' }
    )

    # Cited controls the guide names that count for no action here, and why.
    NotUsed = @(
        @{ Control = 'ISM-1619'; Why = 'The guide names it for IT.PRO-12.3 (minimum access and privileges). The check reads what kind of account a service runs as, not what the account may do.' }
        @{ Control = 'ISM-1953'; Why = 'The guide names it for IT.PRO-13.6 (credentials unique per system or account). The check reads the age of the password, not whether it is unique.' }
    )

    # WHAT THE TOOLKIT ITSELF PUTS IN PLACE.  Using the toolkit does part of what some actions ask, and it keeps
    # records an assessor can read.  A row: Action, Fact (the record read for it - a reading of
    # Get-EssentialsToolkitFact, 44-Security-Essentials.ps1), Does (what the toolkit does that bears on the action)
    # and Not (what of the action that leaves open).  The rows are evidence for whoever rates the action: no ISM
    # control stands behind them, and the audit's own rating never counts them.  An action is listed only where
    # one of ASD's indicators of good practice speaks of what the toolkit does.
    Toolkit = @(
        @{ Action = 'IT.IDE-01.1'; Fact = 'Discovery'; Does = 'Find hosts (Networks console) reads the computer accounts of the directory and the addresses the servers saw on the network, compares them with the server lists and records what is in no list.'; Not = 'It runs when an admin starts it, not on a schedule, and it sees a host only through its computer account, its DNS name or a connection a listed server saw. That the mechanism is approved is the organisation''s to show.' }
        @{ Action = 'IT.IDE-01.2'; Fact = 'Inventory'; Does = 'The server lists name every server managed from here. The inventory check reads the installed products, the Windows features, the services and the scheduled tasks of each, and keeps the result with its date.'; Not = 'Identities, credentials and data assets are not recorded, nor anything that is not a listed Windows server. The record is as current as the last check.' }
        @{ Action = 'IT.PRO-16.1'; Fact = 'UpdateFiles'; Does = 'An update file is installed only when its signature is valid and Microsoft''s, and its SHA-256 is compared on the server after the copy and again before the install. An installer of the software library is refused unless its signature is valid and from the signer its package names; the outcome for each file is shown in the console and written to the log.'; Not = 'Software that reaches a server another way is not covered. A package can be set to accept an installer without a signature: that exception is the organisation''s to record.' }
        @{ Action = 'IT.PRO-05.3'; Fact = 'ChangeLog'; Does = 'Every change made through the toolkit - an update install, a software install or removal, a restart, a typed command that may change a server - is written to the change log with the admin, the time, the server, the item, the change reference and the result, and to the Application log of the server itself.'; Not = 'Only what is done through the toolkit, and only the actions the Settings tab says are recorded. A change made at the server or with another tool is in the server''s own logs.' }
        @{ Action = 'IT.PRO-04.1'; Fact = 'Baseline'; Does = 'The expected values of the security audit are a written baseline: every setting with the value expected and the control it serves (data\security-settings.psd1). A tailoring rule that changes one carries its reason, who allowed it, the date and a review date.'; Not = 'That the organisation approved these values as its baseline is the organisation''s to show. Nothing but a Windows server has a baseline here.' }
        @{ Action = 'IT.PRO-04.3'; Fact = 'Audit'; Does = 'A security audit reads the settings of each server and compares them with the expected values. Every run is kept with its date, and a value that has moved away shows as not met at the next run.'; Not = 'An audit runs when an admin starts it: the toolkit schedules nothing and watches nothing in between. How a drift is treated and closed is not recorded here.' }
        @{ Action = 'IT.PRO-06.1'; Fact = 'Status'; Does = 'A status check compares the build of each server with the newest Windows cumulative update of the library and names the updates it lacks; the security audit reads configuration weaknesses the same repeatable way.'; Not = 'This is not a vulnerability scanner: no vulnerability database is read, and software other than Windows is compared only with the installers of the software library.' }
        @{ Action = 'IT.PRO-06.1'; Fact = 'Ratings'; Does = 'The Download Toolkit reads Microsoft''s Security Update Guide for each Windows cumulative update it fetches - how many vulnerabilities it fixes, how many the vendor rates critical or reports as exploited - and carries that across with the files. The patch checks set the timeframe of an update by it.'; Not = 'Windows cumulative updates only: the advisories of other vendors are not read.' }
        @{ Action = 'IT.PRO-06.2'; Fact = 'Installs'; Does = 'The toolkit is how updates reach these servers: it copies the update files over WinRM, installs them and records each install in the change log.'; Not = 'It installs what an admin ticks, when the admin starts it. Nothing is applied automatically and no server is restarted by itself.' }
        @{ Action = 'IT.PRO-06.3'; Fact = 'Verified'; Does = 'After an install and its restart, the next status check reads the update in effect on the server. When that was first read is kept, with the last check that still read the server below it.'; Not = 'Windows cumulative updates only. Risk thresholds, other vulnerabilities and compensating controls are not tracked here.' }
        @{ Action = 'IT.PRO-13.3'; Fact = 'Scripts'; Does = 'The scripts and tasks audit (Health console) reads the PowerShell scripts of each server - those its scheduled tasks run and those in the folders searched - and flags a password written in clear: the line, never the value.'; Not = 'PowerShell scripts on the listed servers only: no codebase, file share or collaboration platform is scanned, and nothing is rotated or revoked from here.' }
    )
}
