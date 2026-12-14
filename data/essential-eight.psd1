@{
    # Generated on 2026-12-13 from: ASD ISM, sheet ''Controls - September 2026'' of System security plan annex template (September 2026).xlsx
    # The Essential Eight maturity levels as the ISM marked them, control by control, in the release named in AsOf: the
    # last one to carry them.  Later releases of the ISM mark no levels and have rescinded some of these controls; the
    # text here is the text of that release.  The Essential Eight view of the Security console reads this file.
    # Source material: Australian Signals Directorate, Information Security Manual (ISM), (c) Commonwealth of Australia,
    # licensed under Creative Commons Attribution 4.0 (https://www.cyber.gov.au/ism).
    # Changes made to the source text: transliterated to ASCII (typographic quotes, dashes and ellipses replaced).
    Source = 'ASD ISM, sheet ''Controls - September 2026'' of System security plan annex template (September 2026).xlsx'
    AsOf = 'September 2026'
    Generated = '2026-12-13'
    Count = 126
    Controls = @(
        @{ Id = 'ISM-0109'; ML = 3; Topic = 'Event log monitoring'; Text = 'Event logs from workstations are analysed in a timely manner to detect cyber security events.' }
        @{ Id = 'ISM-0123'; ML = 2; Topic = 'Reporting cyber security incidents'; Text = 'Cyber security incidents are reported to the chief information security officer, or one of their delegates, as soon as possible after they occur or are discovered.' }
        @{ Id = 'ISM-0140'; ML = 2; Topic = 'Reporting cyber security incidents to ASD'; Text = 'Cyber security incidents are reported to ASD as soon as possible after they occur or are discovered.' }
        @{ Id = 'ISM-0304'; ML = 3; Topic = 'Cessation of support'; Text = 'Applications other than office productivity suites, web browsers and their extensions, email clients, PDF applications, Adobe Flash Player, and security products that are no longer supported by vendors are removed.' }
        @{ Id = 'ISM-0445'; ML = 1; Topic = 'Privileged access to systems'; Text = 'Privileged human users are assigned a dedicated privileged user account to be used solely for duties requiring privileged access.' }
        @{ Id = 'ISM-0843'; ML = 1; Topic = 'Application control'; Text = 'Application control is implemented on workstations.' }
        @{ Id = 'ISM-0974'; ML = 2; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication is used to authenticate unprivileged human users of systems.' }
        @{ Id = 'ISM-1173'; ML = 2; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication is used to authenticate privileged human users of systems.' }
        @{ Id = 'ISM-1175'; ML = 1; Topic = 'Privileged access to systems'; Text = 'Privileged user accounts (excluding those explicitly authorised to access online services) are prevented from accessing the internet, email and web services.' }
        @{ Id = 'ISM-1228'; ML = 2; Topic = 'Event log monitoring'; Text = 'Cyber security events are analysed in a timely manner to identify cyber security incidents.' }
        @{ Id = 'ISM-1380'; ML = 1; Topic = 'Separate privileged operating environments'; Text = 'Privileged human users use separate privileged and unprivileged operating environments.' }
        @{ Id = 'ISM-1387'; ML = 2; Topic = 'Administrative infrastructure'; Text = 'Administrative activities are conducted through jump servers.' }
        @{ Id = 'ISM-1401'; ML = 1; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication uses either: something people have and something people know, or something people have that is unlocked by something people know or are.' }
        @{ Id = 'ISM-1407'; ML = 3; Topic = 'Operating system releases and versions'; Text = 'The latest release, or the previous release, of operating systems are used.' }
        @{ Id = 'ISM-1412'; ML = 2; Topic = 'Web browsers'; Text = 'Web browsers are hardened using ASD and vendor hardening guidance, with the most restrictive guidance taking precedence when conflicts occur.' }
        @{ Id = 'ISM-1485'; ML = 1; Topic = 'Web browsers'; Text = 'Web browsers do not process web advertisements from the internet.' }
        @{ Id = 'ISM-1486'; ML = 1; Topic = 'Web browsers'; Text = 'Web browsers do not process Java from the internet.' }
        @{ Id = 'ISM-1487'; ML = 3; Topic = 'Office productivity suites'; Text = 'Only privileged human users responsible for checking that Microsoft Office macros are free of malicious code can write to and modify content within Trusted Locations.' }
        @{ Id = 'ISM-1488'; ML = 1; Topic = 'Office productivity suites'; Text = 'Microsoft Office macros in files originating from the internet are blocked.' }
        @{ Id = 'ISM-1489'; ML = 1; Topic = 'Office productivity suites'; Text = 'Microsoft Office macro security settings cannot be changed by human users.' }
        @{ Id = 'ISM-1490'; ML = 2; Topic = 'Application control'; Text = 'Application control is implemented on internet-facing servers.' }
        @{ Id = 'ISM-1501'; ML = 1; Topic = 'Cessation of support'; Text = 'Operating systems that are no longer supported by vendors are replaced.' }
        @{ Id = 'ISM-1504'; ML = 1; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication is used to authenticate human users to their organisation''s online services that process, store or communicate their organisation''s sensitive data.' }
        @{ Id = 'ISM-1505'; ML = 3; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication is used to authenticate human users of data repositories.' }
        @{ Id = 'ISM-1507'; ML = 1; Topic = 'Privileged access to systems'; Text = 'Requests for privileged access to systems and their resources are validated when first requested.' }
        @{ Id = 'ISM-1508'; ML = 3; Topic = 'Privileged access to systems'; Text = 'Privileged access to systems and their resources is limited to only what is required for users to undertake their duties or functions.' }
        @{ Id = 'ISM-1509'; ML = 2; Topic = 'Privileged access to systems'; Text = 'Privileged access events are centrally logged.' }
        @{ Id = 'ISM-1511'; ML = 1; Topic = 'Performing and retaining backups'; Text = 'Backups of data, applications and settings are performed and retained in accordance with business criticality and business continuity requirements.' }
        @{ Id = 'ISM-1515'; ML = 1; Topic = 'Testing restoration of backups'; Text = 'Restoration of data, applications and settings from backups to a common point in time is tested as part of disaster recovery exercises.' }
        @{ Id = 'ISM-1542'; ML = 2; Topic = 'Office productivity suites'; Text = 'Microsoft Office is configured to prevent activation of Object Linking and Embedding packages.' }
        @{ Id = 'ISM-1544'; ML = 2; Topic = 'Application control'; Text = 'Microsoft''s recommended application blocklist is implemented.' }
        @{ Id = 'ISM-1582'; ML = 2; Topic = 'Application control'; Text = 'Application control rulesets are validated at least annually.' }
        @{ Id = 'ISM-1585'; ML = 1; Topic = 'Web browsers'; Text = 'Web browser security settings cannot be changed by human users.' }
        @{ Id = 'ISM-1621'; ML = 3; Topic = 'PowerShell'; Text = 'Windows PowerShell 2.0 is disabled or removed.' }
        @{ Id = 'ISM-1622'; ML = 3; Topic = 'PowerShell'; Text = 'PowerShell is configured to use Constrained Language Mode.' }
        @{ Id = 'ISM-1623'; ML = 2; Topic = 'PowerShell'; Text = 'PowerShell module logging, script block logging and transcription events are centrally logged.' }
        @{ Id = 'ISM-1647'; ML = 2; Topic = 'Suspension of access to systems'; Text = 'Privileged access to systems and their resources are disabled after 12 months unless revalidated.' }
        @{ Id = 'ISM-1648'; ML = 2; Topic = 'Suspension of access to systems'; Text = 'Privileged access to systems and their resources are disabled after 45 days of inactivity.' }
        @{ Id = 'ISM-1649'; ML = 3; Topic = 'Privileged access to systems'; Text = 'Just-in-time administration is used for the administration of systems and their resources.' }
        @{ Id = 'ISM-1650'; ML = 2; Topic = 'Privileged access to systems'; Text = 'Privileged user account and security group management events are centrally logged.' }
        @{ Id = 'ISM-1654'; ML = 1; Topic = 'Hardening operating system configurations'; Text = 'Internet Explorer 11 is disabled or removed.' }
        @{ Id = 'ISM-1655'; ML = 3; Topic = 'Hardening operating system configurations'; Text = '.NET Framework 3.5 (includes .NET 2.0 and 3.0) is disabled or removed.' }
        @{ Id = 'ISM-1656'; ML = 3; Topic = 'Application control'; Text = 'Application control is implemented on non-internet-facing servers.' }
        @{ Id = 'ISM-1657'; ML = 1; Topic = 'Application control'; Text = 'Application control restricts the execution of executables, libraries, scripts, installers, compiled HTML, HTML applications and control panel applets to an organisation-approved set.' }
        @{ Id = 'ISM-1658'; ML = 3; Topic = 'Application control'; Text = 'Application control restricts the execution of drivers to an organisation-approved set.' }
        @{ Id = 'ISM-1659'; ML = 3; Topic = 'Application control'; Text = 'Microsoft''s vulnerable driver blocklist is implemented.' }
        @{ Id = 'ISM-1660'; ML = 2; Topic = 'Application control'; Text = 'Allowed and blocked application control events are centrally logged.' }
        @{ Id = 'ISM-1667'; ML = 2; Topic = 'Office productivity suites'; Text = 'Microsoft Office is blocked from creating child processes.' }
        @{ Id = 'ISM-1668'; ML = 2; Topic = 'Office productivity suites'; Text = 'Microsoft Office is blocked from creating executable content.' }
        @{ Id = 'ISM-1669'; ML = 2; Topic = 'Office productivity suites'; Text = 'Microsoft Office is blocked from injecting code into other processes.' }
        @{ Id = 'ISM-1670'; ML = 2; Topic = 'Portable Document Format applications'; Text = 'PDF applications are blocked from creating child processes.' }
        @{ Id = 'ISM-1671'; ML = 1; Topic = 'Office productivity suites'; Text = 'Microsoft Office macros are disabled for human users that do not have a demonstrated business requirement.' }
        @{ Id = 'ISM-1672'; ML = 1; Topic = 'Office productivity suites'; Text = 'Microsoft Office macro antivirus scanning is enabled.' }
        @{ Id = 'ISM-1673'; ML = 2; Topic = 'Office productivity suites'; Text = 'Microsoft Office macros are blocked from making Win32 API calls.' }
        @{ Id = 'ISM-1674'; ML = 3; Topic = 'Office productivity suites'; Text = 'Only Microsoft Office macros running from within a sandboxed environment, a Trusted Location or that are digitally signed by a trusted publisher are allowed to execute.' }
        @{ Id = 'ISM-1675'; ML = 3; Topic = 'Office productivity suites'; Text = 'Microsoft Office macros digitally signed by an untrusted publisher cannot be enabled via the Message Bar or Backstage View.' }
        @{ Id = 'ISM-1676'; ML = 3; Topic = 'Office productivity suites'; Text = 'Microsoft Office''s list of trusted publishers is validated at least annually.' }
        @{ Id = 'ISM-1679'; ML = 1; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication is used to authenticate human users to third-party online services that process, store or communicate their organisation''s sensitive data.' }
        @{ Id = 'ISM-1680'; ML = 1; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication (where available) is used to authenticate human users to third-party online services that process, store or communicate their organisation''s non-sensitive data.' }
        @{ Id = 'ISM-1681'; ML = 1; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication is used to authenticate customers to online customer services that process, store or communicate sensitive customer data.' }
        @{ Id = 'ISM-1682'; ML = 2; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication used for authenticating human users of systems is phishing-resistant.' }
        @{ Id = 'ISM-1683'; ML = 2; Topic = 'Multi-factor authentication'; Text = 'Successful and unsuccessful multi-factor authentication events are centrally logged.' }
        @{ Id = 'ISM-1685'; ML = 2; Topic = 'Setting credentials for built-in Administrator accounts, break glass accounts, local administrator accounts and service accounts'; Text = 'Credentials for break glass accounts, local administrator accounts and service accounts are long, unique, unpredictable and managed.' }
        @{ Id = 'ISM-1686'; ML = 3; Topic = 'Protecting credentials'; Text = 'Credential Guard functionality is enabled.' }
        @{ Id = 'ISM-1687'; ML = 2; Topic = 'Separate privileged operating environments'; Text = 'Privileged operating environments are not virtualised within unprivileged operating environments.' }
        @{ Id = 'ISM-1688'; ML = 1; Topic = 'Separate privileged operating environments'; Text = 'Unprivileged user accounts cannot be used to log on to privileged operating environments.' }
        @{ Id = 'ISM-1689'; ML = 1; Topic = 'Separate privileged operating environments'; Text = 'Privileged user accounts (excluding local administrator accounts) cannot be used to log on to unprivileged operating environments.' }
        @{ Id = 'ISM-1690'; ML = 1; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in online services are applied within two weeks of release when vulnerabilities are assessed as non-critical by vendors and no working exploits exist.' }
        @{ Id = 'ISM-1691'; ML = 1; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in office productivity suites, web browsers and their extensions, email clients, PDF applications, and security products are applied within two weeks of release.' }
        @{ Id = 'ISM-1692'; ML = 3; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in office productivity suites, web browsers and their extensions, email clients, PDF applications, and security products are applied within 48 hours of release when vulnerabilities are assessed as critical by vendors or when working exploits exist.' }
        @{ Id = 'ISM-1693'; ML = 2; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in applications other than office productivity suites, web browsers and their extensions, email clients, PDF applications, and security products are applied within one month of release.' }
        @{ Id = 'ISM-1694'; ML = 1; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in operating systems of internet-facing servers and internet-facing network devices are applied within two weeks of release when vulnerabilities are assessed as non-critical by vendors and no working exploits exist.' }
        @{ Id = 'ISM-1695'; ML = 1; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in operating systems of workstations, non-internet-facing servers and non-internet-facing network devices are applied within one month of release.' }
        @{ Id = 'ISM-1696'; ML = 3; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in operating systems of workstations, non-internet-facing servers and non-internet-facing network devices are applied within 48 hours of release when vulnerabilities are assessed as critical by vendors or when working exploits exist.' }
        @{ Id = 'ISM-1697'; ML = 3; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in drivers are applied within one month of release when vulnerabilities are assessed as non-critical by vendors and no working exploits exist.' }
        @{ Id = 'ISM-1698'; ML = 1; Topic = 'Vulnerability scanning'; Text = 'A vulnerability scanner is used at least daily to identify missing patches or updates for vulnerabilities in online services.' }
        @{ Id = 'ISM-1699'; ML = 1; Topic = 'Vulnerability scanning'; Text = 'A vulnerability scanner is used at least weekly to identify missing patches or updates for vulnerabilities in office productivity suites, web browsers and their extensions, email clients, PDF applications, and security products.' }
        @{ Id = 'ISM-1700'; ML = 2; Topic = 'Vulnerability scanning'; Text = 'A vulnerability scanner is used at least fortnightly to identify missing patches or updates for vulnerabilities in applications other than office productivity suites, web browsers and their extensions, email clients, PDF applications, and security products.' }
        @{ Id = 'ISM-1701'; ML = 1; Topic = 'Vulnerability scanning'; Text = 'A vulnerability scanner is used at least daily to identify missing patches or updates for vulnerabilities in operating systems of internet-facing servers and internet-facing network devices.' }
        @{ Id = 'ISM-1702'; ML = 1; Topic = 'Vulnerability scanning'; Text = 'A vulnerability scanner is used at least fortnightly to identify missing patches or updates for vulnerabilities in operating systems of workstations, non-internet-facing servers and non-internet-facing network devices.' }
        @{ Id = 'ISM-1703'; ML = 3; Topic = 'Vulnerability scanning'; Text = 'A vulnerability scanner is used at least fortnightly to identify missing patches or updates for vulnerabilities in drivers.' }
        @{ Id = 'ISM-1704'; ML = 1; Topic = 'Cessation of support'; Text = 'Office productivity suites, web browsers and their extensions, email clients, PDF applications, Adobe Flash Player, and security products that are no longer supported by vendors are removed.' }
        @{ Id = 'ISM-1705'; ML = 2; Topic = 'Backup access'; Text = 'Privileged user accounts (excluding backup administrator accounts) cannot access backups belonging to other user accounts.' }
        @{ Id = 'ISM-1706'; ML = 3; Topic = 'Backup access'; Text = 'Privileged user accounts (excluding backup administrator accounts) cannot access their own backups.' }
        @{ Id = 'ISM-1707'; ML = 2; Topic = 'Backup modification and deletion'; Text = 'Privileged user accounts (excluding backup administrator accounts) are prevented from modifying and deleting backups.' }
        @{ Id = 'ISM-1708'; ML = 3; Topic = 'Backup modification and deletion'; Text = 'Backup administrator accounts are prevented from modifying and deleting backups during their retention period.' }
        @{ Id = 'ISM-1807'; ML = 1; Topic = 'Vulnerability scanning'; Text = 'An automated method of asset discovery is used at least fortnightly to support the detection of assets for subsequent vulnerability scanning activities.' }
        @{ Id = 'ISM-1808'; ML = 1; Topic = 'Vulnerability scanning'; Text = 'A vulnerability scanner with an up-to-date vulnerability database is used for vulnerability scanning activities.' }
        @{ Id = 'ISM-1810'; ML = 1; Topic = 'Performing and retaining backups'; Text = 'Backups of data, applications and settings are synchronised to enable restoration to a common point in time.' }
        @{ Id = 'ISM-1811'; ML = 1; Topic = 'Performing and retaining backups'; Text = 'Backups of data, applications and settings are retained in a secure and resilient manner.' }
        @{ Id = 'ISM-1812'; ML = 1; Topic = 'Backup access'; Text = 'Unprivileged user accounts cannot access backups belonging to other user accounts.' }
        @{ Id = 'ISM-1813'; ML = 3; Topic = 'Backup access'; Text = 'Unprivileged user accounts cannot access their own backups.' }
        @{ Id = 'ISM-1814'; ML = 1; Topic = 'Backup modification and deletion'; Text = 'Unprivileged user accounts are prevented from modifying and deleting backups.' }
        @{ Id = 'ISM-1815'; ML = 2; Topic = 'Centralised event logging facility'; Text = 'Event logs are protected from unauthorised modification and deletion.' }
        @{ Id = 'ISM-1819'; ML = 2; Topic = 'Enacting cyber security incident response plans'; Text = 'Following the identification of a cyber security incident, the cyber security incident response plan is enacted.' }
        @{ Id = 'ISM-1823'; ML = 2; Topic = 'Office productivity suites'; Text = 'Office productivity suite security settings cannot be changed by human users.' }
        @{ Id = 'ISM-1824'; ML = 2; Topic = 'Portable Document Format applications'; Text = 'PDF application security settings cannot be changed by human users.' }
        @{ Id = 'ISM-1859'; ML = 2; Topic = 'Office productivity suites'; Text = 'Office productivity suites are hardened using ASD and vendor hardening guidance, with the most restrictive guidance taking precedence when conflicts occur.' }
        @{ Id = 'ISM-1860'; ML = 2; Topic = 'Portable Document Format applications'; Text = 'PDF applications are hardened using ASD and vendor hardening guidance, with the most restrictive guidance taking precedence when conflicts occur.' }
        @{ Id = 'ISM-1861'; ML = 3; Topic = 'Protecting credentials'; Text = 'Local Security Authority protection functionality is enabled.' }
        @{ Id = 'ISM-1870'; ML = 1; Topic = 'Application control'; Text = 'Application control is applied to user profiles and temporary folders used by operating systems, web browsers and email clients.' }
        @{ Id = 'ISM-1871'; ML = 2; Topic = 'Application control'; Text = 'Application control is applied to all locations other than user profiles and temporary folders used by operating systems, web browsers and email clients.' }
        @{ Id = 'ISM-1872'; ML = 2; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication used for authenticating human users of online services is phishing-resistant.' }
        @{ Id = 'ISM-1873'; ML = 2; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication used for authenticating customers of online customer services provides a phishing-resistant option.' }
        @{ Id = 'ISM-1874'; ML = 3; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication used for authenticating customers of online customer services is phishing-resistant.' }
        @{ Id = 'ISM-1876'; ML = 1; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in online services are applied within 48 hours of release when vulnerabilities are assessed as critical by vendors or when working exploits exist.' }
        @{ Id = 'ISM-1877'; ML = 1; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in operating systems of internet-facing servers and internet-facing network devices are applied within 48 hours of release when vulnerabilities are assessed as critical by vendors or when working exploits exist.' }
        @{ Id = 'ISM-1879'; ML = 3; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in drivers are applied within 48 hours of release when vulnerabilities are assessed as critical by vendors or when working exploits exist.' }
        @{ Id = 'ISM-1883'; ML = 1; Topic = 'Privileged access to systems'; Text = 'Privileged user accounts explicitly authorised to access online services are strictly limited to only what is required for users to undertake their duties or functions.' }
        @{ Id = 'ISM-1889'; ML = 2; Topic = 'Command Shell'; Text = 'Command line process creation events are centrally logged.' }
        @{ Id = 'ISM-1890'; ML = 3; Topic = 'Office productivity suites'; Text = 'Microsoft Office macros are checked to ensure they are free of malicious code before being digitally signed or placed within Trusted Locations.' }
        @{ Id = 'ISM-1891'; ML = 3; Topic = 'Office productivity suites'; Text = 'Microsoft Office macros digitally signed by signatures other than V3 signatures cannot be enabled via the Message Bar or Backstage View.' }
        @{ Id = 'ISM-1892'; ML = 1; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication is used to authenticate human users to their organisation''s online customer services that process, store or communicate their organisation''s sensitive customer data.' }
        @{ Id = 'ISM-1893'; ML = 1; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication is used to authenticate human users to third-party online customer services that process, store or communicate their organisation''s sensitive customer data.' }
        @{ Id = 'ISM-1894'; ML = 3; Topic = 'Multi-factor authentication'; Text = 'Multi-factor authentication used for authenticating human users of data repositories is phishing-resistant.' }
        @{ Id = 'ISM-1896'; ML = 3; Topic = 'Hardening operating system configurations'; Text = 'Memory integrity functionality is enabled.' }
        @{ Id = 'ISM-1897'; ML = 3; Topic = 'Protecting credentials'; Text = 'Remote Credential Guard functionality is enabled.' }
        @{ Id = 'ISM-1898'; ML = 3; Topic = 'Separate privileged operating environments'; Text = 'Secure Admin Workstations are used in the performance of administrative activities.' }
        @{ Id = 'ISM-1900'; ML = 3; Topic = 'Vulnerability scanning'; Text = 'A vulnerability scanner is used at least fortnightly to identify missing patches or updates for vulnerabilities in firmware.' }
        @{ Id = 'ISM-1901'; ML = 3; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in office productivity suites, web browsers and their extensions, email clients, PDF applications, and security products are applied within two weeks of release when vulnerabilities are assessed as non-critical by vendors and no working exploits exist.' }
        @{ Id = 'ISM-1902'; ML = 3; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in operating systems of workstations, non-internet-facing servers and non-internet-facing network devices are applied within one month of release when vulnerabilities are assessed as non-critical by vendors and no working exploits exist.' }
        @{ Id = 'ISM-1903'; ML = 3; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in firmware are applied within 48 hours of release when vulnerabilities are assessed as critical by vendors or when working exploits exist.' }
        @{ Id = 'ISM-1904'; ML = 3; Topic = 'Mitigating known vulnerabilities'; Text = 'Patches, updates or other vendor mitigations for vulnerabilities in firmware are applied within one month of release when vulnerabilities are assessed as non-critical by vendors and no working exploits exist.' }
        @{ Id = 'ISM-1905'; ML = 1; Topic = 'Cessation of support'; Text = 'Online services that are no longer supported by vendors are removed.' }
        @{ Id = 'ISM-1906'; ML = 2; Topic = 'Event log monitoring'; Text = 'Event logs from internet-facing servers are analysed in a timely manner to detect cyber security events.' }
        @{ Id = 'ISM-1907'; ML = 3; Topic = 'Event log monitoring'; Text = 'Event logs from non-internet-facing servers are analysed in a timely manner to detect cyber security events.' }
    )
}
