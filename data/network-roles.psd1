@{
    # =================================================================
    #  network-roles.psd1  -  what a listening port or a program is, for
    #  the Networks console: the name of the service, the role it plays
    #  (Web, Application, Database ...) and whether nearly every server
    #  uses it (Shared = $true: a connection to it does not make two
    #  servers one application - a domain controller, a file server, the
    #  monitoring).  ServerRole = $true beside it: the service is what
    #  its server is there for (a domain controller, a name server), so
    #  it is named in what the server "listens as" all the same.
    #  The port gives the name when it is listed under Ports.  A program
    #  listed under Programs (by its file name, * stands for any
    #  characters) gives the role - a database on a port of its own is
    #  still a database - and, for a port that is not listed, the name
    #  too.  OtherwisePrograms is looked at last.  Protocol = 'UDP' or
    #  'TCP' narrows a port line to one protocol.
    #  Add your own: a line under Programs or under Ports.
    # =================================================================
    AsOf = '2026-12-09'

    # The roles drawn as the tiers of an application, in this order.  A server of an application with none of them
    # is drawn in the middle one.
    Tiers = @('Web', 'Application', 'Database')

    # A listening port from here on is an RPC endpoint or a program's own choice: it is named by its program.
    DynamicFrom = 49152

    Programs = @(
        @{ Program = 'sqlservr.exe';        Name = 'SQL Server';                   Role = 'Database' }
        @{ Program = 'msmdsrv.exe';         Name = 'SQL Server Analysis Services'; Role = 'Database' }
        @{ Program = 'oracle.exe';          Name = 'Oracle Database';              Role = 'Database' }
        @{ Program = 'tnslsnr.exe';         Name = 'Oracle listener';              Role = 'Database' }
        @{ Program = 'mysqld.exe';          Name = 'MySQL';                        Role = 'Database' }
        @{ Program = 'mariadbd.exe';        Name = 'MariaDB';                      Role = 'Database' }
        @{ Program = 'postgres.exe';        Name = 'PostgreSQL';                   Role = 'Database' }
        @{ Program = 'mongod.exe';          Name = 'MongoDB';                      Role = 'Database' }
        @{ Program = 'redis-server.exe';    Name = 'Redis';                        Role = 'Database' }
        @{ Program = 'w3wp.exe';            Name = 'IIS';                          Role = 'Web' }
        @{ Program = 'httpd.exe';           Name = 'Apache HTTP Server';           Role = 'Web' }
        @{ Program = 'nginx.exe';           Name = 'nginx';                        Role = 'Web' }
        @{ Program = 'tomcat*.exe';         Name = 'Apache Tomcat';                Role = 'Application' }
        @{ Program = 'java.exe';            Name = 'Java application';             Role = 'Application' }
        @{ Program = 'javaw.exe';           Name = 'Java application';             Role = 'Application' }
        @{ Program = 'node.exe';            Name = 'Node.js application';          Role = 'Application' }
        @{ Program = 'dotnet.exe';          Name = '.NET application';             Role = 'Application' }
        @{ Program = 'lsass.exe';           Name = 'Directory and logon (LSASS)';  Role = 'Directory';             Shared = $true }
        @{ Program = 'dns.exe';             Name = 'DNS Server';                   Role = 'Name resolution';       Shared = $true }
        @{ Program = 'dfsrs.exe';           Name = 'DFS Replication';              Role = 'File and print';        Shared = $true; ServerRole = $true }
        @{ Program = 'dfssvc.exe';          Name = 'DFS Namespace';                Role = 'File and print';        Shared = $true; ServerRole = $true }
        @{ Program = 'spoolsv.exe';         Name = 'Print Spooler';                Role = 'File and print';        Shared = $true }
        @{ Program = 'ismserv.exe';         Name = 'Intersite Messaging';          Role = 'Directory';             Shared = $true }
        @{ Program = 'certsrv.exe';         Name = 'Certificate Services';         Role = 'Certificates';          Shared = $true; ServerRole = $true }
        @{ Program = 'MsMpEng.exe';         Name = 'Microsoft Defender Antivirus'; Role = 'Protection';            Shared = $true }
        @{ Program = 'masvc.exe';           Name = 'Trellix Agent';                Role = 'Protection';            Shared = $true }
        @{ Program = 'macmnsvc.exe';        Name = 'Trellix Agent';                Role = 'Protection';            Shared = $true }
        @{ Program = 'zabbix_agent*.exe';   Name = 'Zabbix agent';                 Role = 'Monitoring';            Shared = $true }
        @{ Program = 'snmp.exe';            Name = 'SNMP Service';                 Role = 'Monitoring';            Shared = $true }
        @{ Program = 'MonitoringHost.exe';  Name = 'Operations Manager agent';     Role = 'Monitoring';            Shared = $true }
        @{ Program = 'HealthService.exe';   Name = 'Operations Manager agent';     Role = 'Monitoring';            Shared = $true }
        @{ Program = 'CcmExec.exe';         Name = 'Configuration Manager client'; Role = 'Patching';              Shared = $true }
        @{ Program = 'vmtoolsd.exe';        Name = 'VMware Tools';                 Role = 'Virtualisation';        Shared = $true }
    )

    # Looked up only when the port is not in the list below: a program that hosts many things (a Windows service host
    # on a port of the dynamic range is an RPC endpoint of Windows itself).
    OtherwisePrograms = @(
        @{ Program = 'svchost.exe';         Name = 'Windows service (RPC)';        Role = 'Windows management';    Shared = $true }
        @{ Program = 'wininit.exe';         Name = 'Windows start-up (RPC)';       Role = 'Windows management';    Shared = $true }
        @{ Program = 'services.exe';        Name = 'Service Control Manager (RPC)'; Role = 'Windows management';   Shared = $true }
        @{ Program = 'System';              Name = 'Windows (System)';             Role = 'Windows management';    Shared = $true }
    )

    Ports = @(
        @{ Port = 21;    Name = 'FTP';                         Role = 'File transfer' }
        @{ Port = 22;    Name = 'SSH';                         Role = 'Remote administration'; Shared = $true }
        @{ Port = 25;    Name = 'SMTP';                        Role = 'Mail' }
        @{ Port = 53;    Name = 'DNS';                         Role = 'Name resolution';       Shared = $true; ServerRole = $true }
        @{ Port = 67;    Name = 'DHCP server';                 Role = 'Addressing';            Shared = $true; ServerRole = $true; Protocol = 'UDP' }
        @{ Port = 68;    Name = 'DHCP client';                 Role = 'Addressing';            Shared = $true; Protocol = 'UDP' }
        @{ Port = 80;    Name = 'HTTP';                        Role = 'Web' }
        @{ Port = 88;    Name = 'Kerberos';                    Role = 'Directory';             Shared = $true; ServerRole = $true }
        @{ Port = 110;   Name = 'POP3';                        Role = 'Mail' }
        @{ Port = 123;   Name = 'NTP';                         Role = 'Time';                  Shared = $true; Protocol = 'UDP' }
        @{ Port = 135;   Name = 'RPC endpoint mapper';         Role = 'Windows management';    Shared = $true }
        @{ Port = 137;   Name = 'NetBIOS name service';        Role = 'File and print';        Shared = $true }
        @{ Port = 138;   Name = 'NetBIOS datagram';            Role = 'File and print';        Shared = $true }
        @{ Port = 139;   Name = 'NetBIOS session';             Role = 'File and print';        Shared = $true }
        @{ Port = 143;   Name = 'IMAP';                        Role = 'Mail' }
        @{ Port = 161;   Name = 'SNMP';                        Role = 'Monitoring';            Shared = $true }
        @{ Port = 389;   Name = 'LDAP';                        Role = 'Directory';             Shared = $true; ServerRole = $true }
        @{ Port = 443;   Name = 'HTTPS';                       Role = 'Web' }
        @{ Port = 445;   Name = 'SMB';                         Role = 'File and print';        Shared = $true }
        @{ Port = 464;   Name = 'Kerberos password change';    Role = 'Directory';             Shared = $true; ServerRole = $true }
        @{ Port = 500;   Name = 'IKE (IPsec)';                 Role = 'Network security';      Shared = $true }
        @{ Port = 514;   Name = 'Syslog';                      Role = 'Monitoring';            Shared = $true; ServerRole = $true }
        @{ Port = 587;   Name = 'SMTP submission';             Role = 'Mail' }
        @{ Port = 593;   Name = 'RPC over HTTP';               Role = 'Windows management';    Shared = $true }
        @{ Port = 636;   Name = 'LDAPS';                       Role = 'Directory';             Shared = $true; ServerRole = $true }
        @{ Port = 993;   Name = 'IMAPS';                       Role = 'Mail' }
        @{ Port = 995;   Name = 'POP3S';                       Role = 'Mail' }
        @{ Port = 1433;  Name = 'SQL Server';                  Role = 'Database' }
        @{ Port = 1434;  Name = 'SQL Server Browser';          Role = 'Database' }
        @{ Port = 1521;  Name = 'Oracle Database';             Role = 'Database' }
        @{ Port = 1801;  Name = 'Message Queuing (MSMQ)';      Role = 'Messaging' }
        @{ Port = 2049;  Name = 'NFS';                         Role = 'File and print';        Shared = $true; ServerRole = $true }
        @{ Port = 2383;  Name = 'SQL Server Analysis Services'; Role = 'Database' }
        @{ Port = 3268;  Name = 'Global catalogue';            Role = 'Directory';             Shared = $true; ServerRole = $true }
        @{ Port = 3269;  Name = 'Global catalogue (TLS)';      Role = 'Directory';             Shared = $true; ServerRole = $true }
        @{ Port = 3306;  Name = 'MySQL';                       Role = 'Database' }
        @{ Port = 3343;  Name = 'Failover cluster';            Role = 'Clustering' }
        @{ Port = 3389;  Name = 'Remote Desktop';              Role = 'Remote administration'; Shared = $true }
        @{ Port = 3702;  Name = 'WS-Discovery';                Role = 'Windows management';    Shared = $true; Protocol = 'UDP' }
        @{ Port = 4500;  Name = 'IPsec NAT traversal';         Role = 'Network security';      Shared = $true }
        @{ Port = 5022;  Name = 'SQL Server availability group'; Role = 'Database' }
        @{ Port = 5353;  Name = 'Multicast DNS';               Role = 'Name resolution';       Shared = $true }
        @{ Port = 5355;  Name = 'LLMNR';                       Role = 'Name resolution';       Shared = $true }
        @{ Port = 5357;  Name = 'Web Services for Devices';    Role = 'Windows management';    Shared = $true }
        @{ Port = 5432;  Name = 'PostgreSQL';                  Role = 'Database' }
        @{ Port = 5672;  Name = 'AMQP';                        Role = 'Messaging' }
        @{ Port = 5985;  Name = 'WinRM (HTTP)';                Role = 'Remote administration'; Shared = $true }
        @{ Port = 5986;  Name = 'WinRM (HTTPS)';               Role = 'Remote administration'; Shared = $true }
        @{ Port = 6379;  Name = 'Redis';                       Role = 'Database' }
        @{ Port = 8080;  Name = 'HTTP (8080)';                 Role = 'Web' }
        @{ Port = 8443;  Name = 'HTTPS (8443)';                Role = 'Web' }
        @{ Port = 8530;  Name = 'WSUS (HTTP)';                 Role = 'Patching';              Shared = $true; ServerRole = $true }
        @{ Port = 8531;  Name = 'WSUS (HTTPS)';                Role = 'Patching';              Shared = $true; ServerRole = $true }
        @{ Port = 9092;  Name = 'Kafka';                       Role = 'Messaging' }
        @{ Port = 9389;  Name = 'Active Directory Web Services'; Role = 'Directory';           Shared = $true; ServerRole = $true }
        @{ Port = 10050; Name = 'Zabbix agent';                Role = 'Monitoring';            Shared = $true }
        @{ Port = 10051; Name = 'Zabbix server';               Role = 'Monitoring';            Shared = $true; ServerRole = $true }
        @{ Port = 27017; Name = 'MongoDB';                     Role = 'Database' }
        @{ Port = 47001; Name = 'WinRM (local listener)';      Role = 'Remote administration'; Shared = $true }
        @{ Port = 61616; Name = 'ActiveMQ';                    Role = 'Messaging' }
    )
}
