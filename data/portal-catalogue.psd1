@{
    # =================================================================
    #  portal-catalogue.psd1  -  for the Shared Links console: the categories
    #  a link can be put in, and what "Find portals..." makes of the web
    #  addresses the Network check has read and of the hosts the Networks
    #  console knows that are in no server list.
    #  NotPortals : addresses HTTP.sys answers for Windows itself (remote
    #               management, device discovery): never offered.
    #  NotSites   : web sites of IIS that are no portal: never offered.
    #  Known      : a product named by ONE of
    #                 Site        = the name of its web site in IIS
    #                 Application = its application under a web site
    #                 Program     = the file name of its program
    #                 Service     = the display name of its service
    #               (* stands for any characters), and narrowed by
    #                 Port        = only on this port
    #               It gives the Name, the Category and the Vendor of the
    #               link, and where it helps the Scheme (http or https)
    #               and the Path of the sign-in page.  A known product is
    #               ticked when it is offered.
    #  Appliances : the web console of what is NOT a server of the lists -
    #               an appliance, a Linux server, a management card - for
    #               the hosts the Networks console knows and no list names.
    #               A line names ONE of
    #                 SeenPort = the port a listed server was seen to call
    #                            the host on: that port is the console
    #                 Host     = the short name of the host (* stands for
    #                            any characters; several may be given)
    #               and gives the Name, the Category and the Vendor of the
    #               link, and where it helps the Scheme (https unless http
    #               is given), the Port of the console (a Host line: the
    #               port every browser assumes unless one is given) and the
    #               Path.  A host known by a port the readings saw is
    #               ticked when it is offered; one known by its name alone
    #               is for you to tick.  Nothing is sent to a host.
    #               The lines are read from the top and the first that
    #               fits is taken.  The management cards stand first: the
    #               name of a card often carries the name of the host it
    #               sits in, and that name would fit the line of the host.
    #  For the second tick of the window of "Find portals..." - the one
    #  step that asks a host in no list something: a connection to each of
    #  the ports below and, where one is open, its first page ("GET /", no
    #  logon).
    #  PagePorts  : the ports a host is asked on, in this order (twenty at
    #               most).  Take a port out and no host is asked on it;
    #               leave 443 alone and one connection per host is made.
    #  PageTitles : words in the title of a page (* stands for any
    #               characters) that say whose console it is: they give the
    #               Category and the Vendor.  The link is named by the
    #               title itself, and is ticked when it is offered.
    #  NotTitles  : titles that say nothing - the page of a web server
    #               nothing has been put on, an error: never offered.
    #  Add your own: a line under Known, Appliances or PageTitles, or a
    #  name under Categories.
    # =================================================================
    AsOf = '2026-12-15'

    Categories = @('Virtualisation', 'Hardware', 'Storage', 'Backup', 'Security', 'Monitoring', 'Network', 'Directory and identity', 'Databases', 'Applications', 'Vendor support', 'Other')

    NotPortals = @(
        '*/wsman/*'                                         # Windows Remote Management (5985, 5986, 47001)
        '*:5357/*'                                          # Web Services for Devices
        '*:5358/*'
        '*:2869/*'                                          # SSDP device discovery
        '*:3387/rdp/*'                                      # Remote Desktop Services
        '*:10243/*'                                         # media sharing
        '*:10245/*'
        '*:10246/*'
        '*:10247/*'
        '*/Temporary_Listen_Addresses/*'                    # the address Windows Communication Foundation reserves
        '*/116B50EB-ECE2-41ac-8429-9F9E963361B7/*'          # BranchCache
        '*/sra_{*}/*'                                       # the SSTP VPN of Routing and Remote Access
    )

    NotSites = @(
        'WSUS Administration'                               # the update service's own site: used by servers, not by people
    )

    Known = @(
        # ---- web sites and applications of IIS ----
        @{ Site = 'VeeamBackup';               Name = 'Veeam Backup Enterprise Manager';         Category = 'Backup';                 Vendor = 'Veeam' }
        @{ Application = '/CertSrv';           Name = 'Certification Authority Web Enrollment';  Category = 'Directory and identity'; Vendor = 'Microsoft' }
        @{ Application = '/RDWeb';             Name = 'Remote Desktop Web Access';               Category = 'Applications';           Vendor = 'Microsoft' }
        @{ Application = '/owa';               Name = 'Outlook on the web';                      Category = 'Applications';           Vendor = 'Microsoft' }
        @{ Application = '/ecp';               Name = 'Exchange admin center';                   Category = 'Applications';           Vendor = 'Microsoft' }
        # ---- by service ----
        @{ Service = '*ePolicy Orchestrator*Application Server*'; Port = 8443; Name = 'Trellix ePolicy Orchestrator'; Category = 'Security';   Vendor = 'Trellix';   Scheme = 'https'; Path = '/core/orionSplashScreen.do' }
        @{ Service = 'Windows Admin Center*';                    Name = 'Windows Admin Center';                    Category = 'Applications'; Vendor = 'Microsoft'; Scheme = 'https' }
        @{ Service = 'SQL Server Reporting Services*';           Name = 'SQL Server Reporting Services';           Category = 'Databases';    Vendor = 'Microsoft'; Path = '/Reports' }
        @{ Service = 'Power BI Report Server*';                  Name = 'Power BI Report Server';                  Category = 'Databases';    Vendor = 'Microsoft'; Path = '/Reports' }
        @{ Service = 'PRTG Core Server*';          Port = 443;   Name = 'PRTG Network Monitor';                    Category = 'Monitoring';   Vendor = 'Paessler';  Scheme = 'https' }
        # ---- by program ----
        @{ Program = 'dsm_om_connsvc*.exe';        Port = 1311;  Name = 'Dell OpenManage Server Administrator';    Category = 'Hardware';     Vendor = 'Dell';      Scheme = 'https' }
        @{ Program = 'hpsmhd.exe';                 Port = 2381;  Name = 'HPE System Management Homepage';          Category = 'Hardware';     Vendor = 'HPE';       Scheme = 'https' }
        @{ Program = 'nessusd.exe';                Port = 8834;  Name = 'Nessus';                                  Category = 'Security';     Vendor = 'Tenable';   Scheme = 'https' }
        @{ Program = 'splunkd.exe';                Port = 8000;  Name = 'Splunk Web';                              Category = 'Monitoring';   Vendor = 'Splunk' }
        @{ Program = 'grafana*.exe';               Port = 3000;  Name = 'Grafana';                                 Category = 'Monitoring';   Vendor = 'Grafana Labs' }
    )

    Appliances = @(
        # ---- by a port a listed server was seen to call the host on ----
        @{ SeenPort = 5480; Name = 'VMware appliance management';   Category = 'Virtualisation'; Vendor = 'VMware' }
        @{ SeenPort = 8834; Name = 'Nessus';                        Category = 'Security';       Vendor = 'Tenable' }
        @{ SeenPort = 9440; Name = 'Nutanix Prism';                 Category = 'Virtualisation'; Vendor = 'Nutanix' }
        @{ SeenPort = 8006; Name = 'Proxmox VE';                    Category = 'Virtualisation'; Vendor = 'Proxmox' }
        @{ SeenPort = 5601; Name = 'Kibana';                        Category = 'Monitoring';     Vendor = 'Elastic';      Scheme = 'http' }
        # ---- by the name of the host: the management cards first (esx01-idrac, ilo-pve02 are cards) ----
        @{ Host = @('ilo-*', '*-ilo', '*-ilo[0-9]*');       Name = 'HPE iLO';                       Category = 'Hardware';       Vendor = 'HPE' }
        @{ Host = @('idrac-*', '*-idrac', '*-idrac[0-9]*'); Name = 'Dell iDRAC';                    Category = 'Hardware';       Vendor = 'Dell' }
        # ---- virtualisation ----
        @{ Host = @('*vcsa*', '*vcenter*');                 Name = 'VMware vCenter Server';         Category = 'Virtualisation'; Vendor = 'VMware';  Path = '/ui/' }
        @{ Host = @('esx*', '*-esx*');                      Name = 'VMware ESXi Host Client';       Category = 'Virtualisation'; Vendor = 'VMware';  Path = '/ui/' }
        @{ Host = @('nsx*');                                Name = 'VMware NSX Manager';            Category = 'Virtualisation'; Vendor = 'VMware' }
        @{ Host = @('sddc*');                               Name = 'VMware SDDC Manager';           Category = 'Virtualisation'; Vendor = 'VMware' }
        @{ Host = @('vrops*');                              Name = 'VMware Aria Operations';        Category = 'Monitoring';     Vendor = 'VMware' }
        @{ Host = @('pve*', 'proxmox*');      Port = 8006;  Name = 'Proxmox VE';                    Category = 'Virtualisation'; Vendor = 'Proxmox' }
        @{ Host = @('prism*');                Port = 9440;  Name = 'Nutanix Prism';                 Category = 'Virtualisation'; Vendor = 'Nutanix' }
        # ---- hardware ----
        @{ Host = @('oneview*', '*-oneview');               Name = 'HPE OneView';                   Category = 'Hardware';       Vendor = 'HPE' }
        @{ Host = @('openmanage*');                         Name = 'Dell OpenManage Enterprise';    Category = 'Hardware';       Vendor = 'Dell' }
        # ---- security ----
        @{ Host = @('nessus*');               Port = 8834;  Name = 'Nessus';                        Category = 'Security';       Vendor = 'Tenable' }
        @{ Host = @('tenable*', 'securitycenter*');         Name = 'Tenable Security Center';       Category = 'Security';       Vendor = 'Tenable' }
        @{ Host = @('epo*', '*-epo');         Port = 8443;  Name = 'Trellix ePolicy Orchestrator';  Category = 'Security';       Vendor = 'Trellix'; Path = '/core/orionSplashScreen.do' }
        # ---- storage ----
        @{ Host = @('synology*');             Port = 5001;  Name = 'Synology DSM';                  Category = 'Storage';        Vendor = 'Synology' }
        @{ Host = @('qnap*');                               Name = 'QNAP QTS';                      Category = 'Storage';        Vendor = 'QNAP' }
        @{ Host = @('truenas*');                            Name = 'TrueNAS';                       Category = 'Storage';        Vendor = 'iXsystems' }
        @{ Host = @('nas[0-9]*', 'nas-*', '*-nas', '*_nas', '*-nas[0-9]*'); Name = 'Network storage'; Category = 'Storage' }
        # ---- monitoring ----
        @{ Host = @('grafana*');              Port = 3000;  Name = 'Grafana';                       Category = 'Monitoring';     Vendor = 'Grafana Labs'; Scheme = 'http' }
        @{ Host = @('kibana*');               Port = 5601;  Name = 'Kibana';                        Category = 'Monitoring';     Vendor = 'Elastic';      Scheme = 'http' }
        @{ Host = @('splunk*');               Port = 8000;  Name = 'Splunk Web';                    Category = 'Monitoring';     Vendor = 'Splunk';       Scheme = 'http' }
        # ---- network ----
        @{ Host = @('pfsense*');                            Name = 'pfSense';                       Category = 'Network';        Vendor = 'Netgate' }
        @{ Host = @('opnsense*');                           Name = 'OPNsense';                      Category = 'Network';        Vendor = 'Deciso' }
        @{ Host = @('fortigate*');                          Name = 'FortiGate';                     Category = 'Network';        Vendor = 'Fortinet' }
        @{ Host = @('panorama*');                           Name = 'Panorama';                      Category = 'Network';        Vendor = 'Palo Alto Networks' }
        # ---- applications ----
        @{ Host = @('gitlab*');                             Name = 'GitLab';                        Category = 'Applications';   Vendor = 'GitLab' }
        @{ Host = @('jenkins*');              Port = 8080;  Name = 'Jenkins';                       Category = 'Applications';   Scheme = 'http' }
    )

    # ---- the tick of "Find portals...": what a host in no list is asked ----
    PagePorts = @(443, 8443, 80, 8080, 5480, 8834, 9440, 8006, 5001, 3000, 5601, 8000)

    PageTitles = @(
        @{ Title = @('*vSphere*', '*vCenter*', '*ESXi*', '*VMware*');  Category = 'Virtualisation'; Vendor = 'VMware' }
        @{ Title = @('*Proxmox*');                                    Category = 'Virtualisation'; Vendor = 'Proxmox' }
        @{ Title = @('*Nutanix*', '*Prism*');                         Category = 'Virtualisation'; Vendor = 'Nutanix' }
        @{ Title = @('*Integrated Lights-Out*', 'iLO*', '*OneView*'); Category = 'Hardware';       Vendor = 'HPE' }
        @{ Title = @('*iDRAC*', '*OpenManage*');                      Category = 'Hardware';       Vendor = 'Dell' }
        @{ Title = @('*Nessus*', '*Tenable*');                        Category = 'Security';       Vendor = 'Tenable' }
        @{ Title = @('*ePolicy Orchestrator*', '*Trellix*');          Category = 'Security';       Vendor = 'Trellix' }
        @{ Title = @('*Synology*', '*DiskStation*');                  Category = 'Storage';        Vendor = 'Synology' }
        @{ Title = @('*QNAP*');                                       Category = 'Storage';        Vendor = 'QNAP' }
        @{ Title = @('*TrueNAS*');                                    Category = 'Storage';        Vendor = 'iXsystems' }
        @{ Title = @('*Veeam*');                                      Category = 'Backup';         Vendor = 'Veeam' }
        @{ Title = @('*Grafana*');                                    Category = 'Monitoring';     Vendor = 'Grafana Labs' }
        @{ Title = @('*Kibana*', 'Elastic*');                         Category = 'Monitoring';     Vendor = 'Elastic' }
        @{ Title = @('*Splunk*');                                     Category = 'Monitoring';     Vendor = 'Splunk' }
        @{ Title = @('*Zabbix*');                                     Category = 'Monitoring';     Vendor = 'Zabbix' }
        @{ Title = @('*Nagios*');                                     Category = 'Monitoring';     Vendor = 'Nagios' }
        @{ Title = @('*PRTG*');                                       Category = 'Monitoring';     Vendor = 'Paessler' }
        @{ Title = @('*pfSense*');                                    Category = 'Network';        Vendor = 'Netgate' }
        @{ Title = @('*OPNsense*');                                   Category = 'Network';        Vendor = 'Deciso' }
        @{ Title = @('*FortiGate*');                                  Category = 'Network';        Vendor = 'Fortinet' }
        @{ Title = @('*GitLab*');                                     Category = 'Applications';   Vendor = 'GitLab' }
        @{ Title = @('*Jenkins*');                                    Category = 'Applications' }
    )

    NotTitles = @(
        'IIS Windows*'                                      # the page of a web server nothing has been put on
        'Internet Information Services*'
        'Welcome to nginx*'
        'Apache2 * Default Page*'
        'Test Page for *'
        'Index of *'
        '[1-5][0-9][0-9]'                                   # an error, said as its number: "404", "403 - Forbidden"
        '[1-5][0-9][0-9] *'
        'Not Found'
        'Forbidden'
        'Bad Request'
        'Unauthorized'
        'Access Denied'
        'Service Unavailable'
        'Error'
        'Object moved'                                      # a page that only sends the reader on
        'Document Moved'
        'Redirecting*'
        'Loading*'
    )
}
