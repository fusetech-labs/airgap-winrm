@{
    # =================================================================
    #  essentials-domains.psd1  -  which ASD Essentials domain a server
    #  belongs to, by what the toolkit knows of it.  Maintained BY HAND.
    #
    #  ASD Essentials sorts an organisation's assets into domains.  Five
    #  of them can hold a server: Boundary services, Identity services,
    #  Critical processes and services, Privileged environments and
    #  Business systems.  A server can be in more than one.
    #
    #  A rule puts a server in Domain when its Fact holds:
    #    Class               the class on its group-file line or the
    #                        group's directive is the text in Is
    #    DomainController    the server is a domain controller
    #    CertificationAuthority  the roles reading found a certification
    #                        authority on it
    #    ThisComputer        the toolkit runs on it
    #    Feature             the Windows feature named in Is is installed
    #                        (the name as Get-WindowsFeature gives it)
    #    Product             an installed product's name matches Is
    #                        (* stands for any text)
    #  Unless = '<fact>': the rule is skipped where that fact holds.
    #  Why is the phrase the pages show as the reason.
    #
    #  A server no rule places is in the Default domain, once its
    #  inventory has been read.  No rule names Critical processes and
    #  services: which servers carry the organisation's primary outcomes
    #  is the organisation's call, made per server or per group on the
    #  Security profile page.  What is set there for a server stands in
    #  place of these rules.
    # =================================================================
    AsOf = 'October 2026'            # the release of ASD Essentials whose domain texts the rules were read against

    Rules = @(
        # ---- Boundary services: assets at network boundaries, internet-facing services ----
        @{ Domain = 'Boundary'; Fact = 'Class'; Is = 'internet-facing'; Why = 'marked internet-facing' }
        @{ Domain = 'Boundary'; Fact = 'Feature'; Is = 'Web-Application-Proxy'; Why = 'Web Application Proxy' }
        @{ Domain = 'Boundary'; Fact = 'Feature'; Is = 'RDS-Gateway'; Why = 'Remote Desktop Gateway' }
        @{ Domain = 'Boundary'; Fact = 'Feature'; Is = 'DirectAccess-VPN'; Why = 'remote access (VPN) server' }

        # ---- Identity services: directories, authentication and authorisation services, credential stores ----
        @{ Domain = 'Identity'; Fact = 'DomainController'; Why = 'domain controller' }
        @{ Domain = 'Identity'; Fact = 'CertificationAuthority'; Why = 'certification authority' }
        @{ Domain = 'Identity'; Fact = 'Feature'; Is = 'ADFS-Federation'; Why = 'federation service (AD FS)' }
        @{ Domain = 'Identity'; Fact = 'Feature'; Is = 'NPAS'; Why = 'Network Policy Server' }
        @{ Domain = 'Identity'; Fact = 'Feature'; Is = 'ADLDS'; Why = 'Lightweight Directory Services' }
        @{ Domain = 'Identity'; Fact = 'Product'; Is = 'Microsoft Azure AD Connect*'; Why = 'directory synchronisation' }
        @{ Domain = 'Identity'; Fact = 'Product'; Is = 'Microsoft Entra Connect*'; Why = 'directory synchronisation' }

        # ---- Privileged environments: privileged activities, management services, administrative functions ----
        @{ Domain = 'Privileged'; Fact = 'ThisComputer'; Why = 'the toolkit runs here' }
        @{ Domain = 'Privileged'; Fact = 'Feature'; Is = 'UpdateServices'; Why = 'update server (WSUS)' }
        @{ Domain = 'Privileged'; Fact = 'Feature'; Is = 'Hyper-V'; Why = 'virtualisation host (Hyper-V)' }
        @{ Domain = 'Privileged'; Fact = 'Feature'; Is = 'GPMC'; Unless = 'DomainController'; Why = 'Group Policy Management' }
        @{ Domain = 'Privileged'; Fact = 'Product'; Is = 'Windows Admin Center'; Why = 'Windows Admin Center' }
        @{ Domain = 'Privileged'; Fact = 'Product'; Is = 'Veeam Backup & Replication*'; Why = 'backup server' }
        @{ Domain = 'Privileged'; Fact = 'Product'; Is = 'McAfee ePolicy Orchestrator*'; Why = 'endpoint security management' }
        @{ Domain = 'Privileged'; Fact = 'Product'; Is = 'Trellix ePolicy Orchestrator*'; Why = 'endpoint security management' }
    )

    # Where a server belongs that no rule places and whose inventory has been read.
    Default = 'Business'
}
