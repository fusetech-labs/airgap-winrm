@{
    # =================================================================
    #  syslog-events.psd1  -  which Windows events the task "Windows
    #  events to syslog" sends, for Task Scheduler on the Commands
    #  console.  Each category is a set of event queries (the kind an
    #  Event Forwarding subscription holds): Log = the event log, Select
    #  = the events to send, Suppress = events among them to leave out.
    #  On = ticked until an admin decides otherwise.  The ticked
    #  categories go to the servers with the task; an event that no
    #  ticked category selects is never read there.
    #
    #  Source = 'ASD': the queries of the Windows Event Forwarding
    #  subscriptions that the Australian Signals Directorate publishes
    #  with its guidance "Windows event logging and forwarding", each
    #  taken as it is written in the file named under File (its
    #  comments and line breaks left out), and On as that file has
    #  Enabled.  Some of them hold a path of a default installation;
    #  adjust those where yours differs.
    #  Guidance and Repository below are where ASD publishes the two.
    #  Source = 'Toolkit': added by this toolkit, not from ASD.
    #
    #  Controls: the controls of the ASD ISM whose text names a kind of
    #  event that a category selects.  Ism = the control, Categories =
    #  the Ids of those categories ('*' = every category), Note = what
    #  of the control no category selects, or what the events depend
    #  on.  The ISM does not name ASD's
    #  queries: a control goes in only where a query selects the events
    #  its text names.  The Category guide shows them with the text of
    #  data\ism-catalogue.psd1; hold them against that file after each
    #  ISM release.
    #
    #  Add your own: one more entry under Categories, with an Id of its
    #  own.  Test a query in Event Viewer first (Filter Current Log >
    #  XML); a log that a server does not have is passed over there.
    #
    #  The ASD queries are used under this licence:
    #
    #    Copyright 2017 Commonwealth of Australia
    #
    #    Redistribution and use in source and binary forms, with or without
    #    modification, are permitted provided that the following conditions
    #    are met:
    #
    #    1. Redistributions of source code must retain the above copyright
    #    notice, this list of conditions and the following disclaimer.
    #
    #    2. Redistributions in binary form must reproduce the above
    #    copyright notice, this list of conditions and the following
    #    disclaimer in the documentation and/or other materials provided
    #    with the distribution.
    #
    #    3. Neither the name of the copyright holder nor the names of its
    #    contributors may be used to endorse or promote products derived
    #    from this software without specific prior written permission.
    #
    #    THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND
    #    CONTRIBUTORS "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES,
    #    INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF
    #    MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
    #    DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS
    #    BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
    #    EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED
    #    TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
    #    DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
    #    ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR
    #    TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF
    #    THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF
    #    SUCH DAMAGE.
    # =================================================================
    AsOf = '2026-12-15'

    Guidance = 'https://www.cyber.gov.au/publication/windows-event-logging-and-forwarding'
    Repository = 'https://github.com/AustralianCyberSecurityCentre/windows_event_logging'

    Controls = @(
        @{ Ism = 'ISM-0582'; Categories = @('*'); Note = '' }
        @{ Ism = 'ISM-1509'; Categories = @('tk-special-logons', 'asd-account-logons'); Note = '' }
        @{ Ism = 'ISM-1566'; Categories = @('asd-account-logons'); Note = '' }
        @{ Ism = 'ISM-1623'; Categories = @('asd-windows-powershell-module', 'asd-windows-powershell-script-block', 'asd-windows-powershell-script-block-warnings')
           Note = 'A transcript is a file on the server, not an event: no category sends it.' }
        @{ Ism = 'ISM-1650'; Categories = @('asd-account-modifications'); Note = '' }
        @{ Ism = 'ISM-1660'; Categories = @('asd-applocker')
           Note = 'The query selects what AppLocker blocked, or would have blocked under audit. A program it allowed is not selected.' }
        @{ Ism = 'ISM-1830'; Categories = @('tk-dc-authentication', 'tk-directory-changes')
           Note = 'Of the servers the control names, the domain controller: both categories select what only it records.' }
        @{ Ism = 'ISM-1889'; Categories = @('asd-process-tracking', 'asd-sysmon-process')
           Note = 'Event 4688 of Process Tracking holds the command line where the server records it.' }
        @{ Ism = 'ISM-2129'; Categories = @('asd-wmi-auditing-local', 'asd-wmi-auditing-remote'); Note = '' }
    )

    Categories = @(
        @{ Id = 'asd-account-lockouts'; Name = 'Account Lockouts'; Source = 'ASD'; On = $true; File = 'account_lockouts_sub.xml'
           About = 'Records account lockout activity'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[(EventID=4740)]]' }
               @{ Log = 'Security'; Select = '*[System[(EventID=4767)]]' }
           ) }

        @{ Id = 'asd-account-logons'; Name = 'Account Logons'; Source = 'ASD'; On = $true; File = 'account_logons_sub.xml'
           About = 'Provides activity related to accounts logging in and out, including local and remote events.'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[(EventID=4624)]] and ( *[EventData[(Data[@Name=''LogonType''] =''2'')]] or (*[EventData[(Data[@Name=''LogonType''] =''3'')]] and *[EventData[(Data[@Name=''TargetUserSid'']!=''S-1-5-18'')]] and *[EventData[(Data[@Name=''TargetUserSid'']!=''S-1-5-19'')]] and *[EventData[(Data[@Name!=''TargetUserSid'']!=''S-1-5-20'')]]) or *[EventData[(Data[@Name=''LogonType''] =''8'')]] or *[EventData[(Data[@Name=''LogonType''] =''9'')]] or *[EventData[(Data[@Name=''LogonType''] =''10'')]] or *[EventData[(Data[@Name=''LogonType''] =''11'')]] )'
                  Suppress = '*[EventData[(Data[@Name=''TargetUserSid'']=''S-1-5-7'')]] or *[EventData[(Data[@Name=''AuthenticationPackageName'']=''Kerberos'')]]' }
               @{ Log = 'Security'; Select = '*[System[(EventID=4625)]]'
                  Suppress = '*[EventData[(Data[@Name=''Status'']=''0xC0000133'')]]' }
               @{ Log = 'Security'; Select = '*[System[(EventID=4634)]] and ( *[EventData[(Data[@Name=''LogonType''] =''2'')]] or *[EventData[(Data[@Name=''LogonType''] =''8'')]] or *[EventData[(Data[@Name=''LogonType''] =''9'')]] or *[EventData[(Data[@Name=''LogonType''] =''10'')]] or *[EventData[(Data[@Name=''LogonType''] =''11'')]] )'
                  Suppress = '*[EventData[(Data[@Name=''TargetUserSid''] = ''S-1-5-18'')]] or *[EventData[(Data[@Name=''TargetDomainName''] = ''Window Manager'')]]' }
               @{ Log = 'Security'; Select = '*[System[(EventID=4648)]]'
                  Suppress = '*[EventData[(Data[@Name=''ProcessName''] = ''C:\Windows\System32\taskhost.exe'')]] or *[EventData[(Data[@Name=''ProcessName''] = ''C:\Windows\System32\svchost.exe'')]] or *[EventData[(Data[@Name=''ProcessName''] = ''C:\Windows\System32\lsass.exe'')]] or *[EventData[(Data[@Name=''ProcessName''] = ''C:\Windows\System32\inetsrv\w3wp.exe'')]] or *[EventData[(Data[@Name=''ProcessName''] = ''C:\Windows\System32\winlogon.exe'')]] or *[EventData[(Data[@Name=''ProcessName''] = ''C:\Windows\System32\services.exe'')]]' }
           ) }

        @{ Id = 'asd-account-modifications'; Name = 'Account Modifications'; Source = 'ASD'; On = $true; File = 'account_modifications_sub.xml'
           About = 'Records creation and modification of accounts and groups'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[(EventID>=4720 and EventID<=4764 and EventID!=4740 and EventID!=4739)]]' }
           ) }

        @{ Id = 'asd-applocker'; Name = 'AppLocker'; Source = 'ASD'; On = $false; File = 'applocker_sub.xml'
           About = 'Provide visibility on programs blocked by application whitelisting'
           Queries = @(
               @{ Log = 'Microsoft-Windows-AppLocker/EXE and DLL'; Select = '*[System[(EventID=8003 or EventID=8004)]]' }
               @{ Log = 'Microsoft-Windows-AppLocker/MSI and Script'; Select = '*[System[(EventID=8006 or EventID=8007)]]' }
               @{ Log = 'Microsoft-Windows-AppLocker/Packaged app-Deployment'; Select = '*[System[(EventID=8024 or EventID=8025)]]' }
               @{ Log = 'Microsoft-Windows-AppLocker/Packaged app-Execution'; Select = '*[System[(EventID=8021 or EventID=8022)]]' }
           ) }

        @{ Id = 'asd-emet'; Name = 'EMET'; Source = 'ASD'; On = $false; File = 'emet_sub.xml'
           About = 'Records EMET events relating to mitigations that have been applied'
           Queries = @(
               @{ Log = 'Application'; Select = '*[System[Provider[@Name=''EMET''] and (EventID=1 or EventID=2 or EventID=42)]]' }
           ) }

        @{ Id = 'asd-event-forwarding-errors'; Name = 'Event Forwarding Errors'; Source = 'ASD'; On = $true; File = 'event_forwarding_errors_sub.xml'
           About = 'Forward errors related to event forwarding'
           Queries = @(
               @{ Log = 'Microsoft-Windows-Forwarding/Operational'; Select = '*[System[(Level=1 or Level=2 or Level=3)]]' }
               @{ Log = 'Microsoft-Windows-Forwarding/Operational'; Select = '*' }
               @{ Log = 'Security'; Select = '*[System[(EventID=521)]]' }
           ) }

        @{ Id = 'asd-event-log-cleared'; Name = 'Event Log Cleared'; Source = 'ASD'; On = $true; File = 'event_log_cleared_sub.xml'
           About = 'Records when Windows Event Log files have been cleared'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[(EventID=1102)]]' }
               @{ Log = 'System'; Select = '*[System[(EventID=104)]]' }
           ) }

        @{ Id = 'asd-file-share'; Name = 'File Share'; Source = 'ASD'; On = $true; File = 'file_share_sub.xml'
           About = 'Records creation, modification and access of file shares'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[(EventID=5140)]]'
                  Suppress = '*[EventData[Data[@Name=''ShareName'']=''\\*\IPC$'']] or *[EventData[Data[@Name=''ShareName'']=''\\*\SYSVOL'']]' }
               @{ Log = 'Security'; Select = '*[System[(EventID=5142)]]'
                  Suppress = '*[EventData[Data[@Name=''ShareName'']=''\\*\IPC$'']] or (*[EventData[Data[@Name=''ShareName'']=''\\*\C$'']] and *[EventData[Data[@Name=''ShareLocalPath'']= ''\??\C:\'']]) or (*[EventData[Data[@Name=''ShareName'']=''\\*\D$'']] and *[EventData[Data[@Name=''ShareLocalPath'']= ''\??\D:\'']]) or (*[EventData[Data[@Name=''ShareName'']=''\\*\E$'']] and *[EventData[Data[@Name=''ShareLocalPath'']= ''\??\E:\'']]) or *[EventData[Data[@Name=''ShareName'']=''\\*\ADMIN$'']] or *[EventData[Data[@Name=''ShareName'']=''\\*\print$'']]' }
               @{ Log = 'Security'; Select = '*[System[(EventID=5143 or EventID=5144)]]' }
           ) }

        @{ Id = 'asd-object-access-auditing'; Name = 'Object Access Auditing'; Source = 'ASD'; On = $true; File = 'object_access_auditing_sub.xml'
           About = 'Produces auditing of pre-existing Windows permissions of file paths, registry keys and processes'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[(EventID=4663)]] and *[EventData[Data[@Name=''ObjectType''] = ''Process'']] and ( *[EventData[band(Data[@Name=''AccessMask''], 42)]] or ( *[EventData[Data[@Name=''ProcessName''] != ''C:\Windows\System32\wbem\WmiPrvSE.exe'']] and *[EventData[Data[@Name=''ProcessName''] != ''C:\Windows\System32\lsass.exe'']] and *[EventData[Data[@Name=''ProcessName''] != ''C:\Windows\System32\csrss.exe'']] and *[EventData[Data[@Name=''ObjectName''] = ''\Device\HarddiskVolume2\Windows\System32\lsass.exe'']] and *[EventData[band(Data[@Name=''AccessMask''], 58)]]) )'
                  Suppress = '*[EventData[Data[@Name=''ProcessName''] = ''C:\Windows\System32\poqexec.exe'']]' }
               @{ Log = 'Security'; Select = '*[System[(EventID=4663)]] and ( (*[EventData[Data[@Name=''ObjectType''] = ''Key'']] and *[EventData[band(Data[@Name=''AccessMask''], 9240582)]] ) or (*[EventData[Data[@Name=''ObjectType''] = ''File'']] and *[EventData[band(Data[@Name=''AccessMask''], 9240646)]] ) )'
                  Suppress = '*[EventData[Data[@Name=''SubjectUserSid'']=''S-1-5-18'' or Data[@Name=''SubjectUserSid'']=''S-1-5-19'' or Data[@Name=''SubjectUserSid'']=''S-1-5-20'']]' }
               @{ Log = 'Security'; Select = '*[System[(EventID=4907)]]'
                  Suppress = '*[EventData[Data[@Name=''ProcessName''] = ''C:\Windows\System32\poqexec.exe'']]' }
               @{ Log = 'Security'; Select = '*[System[(EventID=4719 or EventID=4902 or EventID=4908 or EventID=4912 or EventID=4904 or EventID=4905)]]' }
           ) }

        @{ Id = 'asd-process-tracking'; Name = 'Process Tracking'; Source = 'ASD'; On = $false; File = 'process_tracking_sub.xml'
           About = 'Provide visibility of process creation and termination including command line arguments. It does not require Sysmon.'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[(EventID=4688 or EventID=4689)]]' }
           ) }

        @{ Id = 'asd-scheduled-tasks'; Name = 'Scheduled Tasks'; Source = 'ASD'; On = $true; File = 'scheduled_tasks_sub.xml'
           About = 'Records the creation and modifications of scheduled tasks'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[(EventID=4698 or EventID=4702 or EventID=4699 or EventID=4701 or EventID=4700)]]'
                  Suppress = '*[EventData[Data[@Name=''SubjectUserSid'']=''S-1-5-18'']] or *[EventData[Data[@Name=''SubjectUserSid'']=''S-1-5-19'']] or *[EventData[Data[@Name=''SubjectUserSid'']=''S-1-5-20'']]' }
           ) }

        @{ Id = 'asd-services'; Name = 'Services'; Source = 'ASD'; On = $true; File = 'services_sub.xml'
           About = 'Provides information about changes to services on the system'
           Queries = @(
               @{ Log = 'System'; Select = '*[System[(EventID=7045)]]' }
               @{ Log = 'Security'; Select = '*[System[(EventID=4697)]]' }
               @{ Log = 'Security'; Select = '*[System[(EventID=1100)]]' }
           ) }

        @{ Id = 'asd-sysmon-ctime'; Name = 'Sysmon - Creation Time'; Source = 'ASD'; On = $false; File = 'sysmon_ctime_sub.xml'
           About = 'Provides visibility of creation time modifications'
           Queries = @(
               @{ Log = 'Microsoft-Windows-Sysmon/Operational'; Select = '*[System[(EventID=2)]]' }
           ) }

        @{ Id = 'asd-sysmon-file'; Name = 'Sysmon - File Creation'; Source = 'ASD'; On = $false; File = 'sysmon_file_sub.xml'
           About = 'Provides visibility of created files and streams'
           Queries = @(
               @{ Log = 'Microsoft-Windows-Sysmon/Operational'; Select = '*[System[(EventID=11 or EventID=15)]]' }
           ) }

        @{ Id = 'asd-sysmon-image'; Name = 'Sysmon - Library Load'; Source = 'ASD'; On = $false; File = 'sysmon_image_sub.xml'
           About = 'Provides visibility of libraries/images being loaded'
           Queries = @(
               @{ Log = 'Microsoft-Windows-Sysmon/Operational'; Select = '*[System[(EventID=7)]]' }
           ) }

        @{ Id = 'asd-sysmon-networking'; Name = 'Sysmon - Networking'; Source = 'ASD'; On = $false; File = 'sysmon_networking_sub.xml'
           About = 'Provides visibility network connections'
           Queries = @(
               @{ Log = 'Microsoft-Windows-Sysmon/Operational'; Select = '*[System[(EventID=3)]]'
                  Suppress = '(*[EventData[Data[@Name=''Image''] = ''C:\Windows\System32\svchost.exe'' and Data[@Name=''DestinationPort'']=''5985'']]) or ( (*[EventData[ Data[@Name=''User''] = ''NT AUTHORITY\SYSTEM'' or Data[@Name=''User''] = ''NT AUTHORITY\LOCAL SERVICE'' or Data[@Name=''User''] = ''NT AUTHORITY\NETWORK SERVICE'' ]]) and (*[EventData[ Data[@Name=''DestinationPort'']=53 or Data[@Name=''DestinationPort'']=67 or Data[@Name=''DestinationPort'']=68 or Data[@Name=''DestinationPort'']=88 or Data[@Name=''DestinationPort'']=123 or Data[@Name=''DestinationPort'']=135 or Data[@Name=''DestinationPort'']=137 or Data[@Name=''DestinationPort'']=138 or Data[@Name=''DestinationPort'']=139 or Data[@Name=''DestinationPort'']=389 or Data[@Name=''DestinationPort'']=445 or Data[@Name=''DestinationPort'']=546 or Data[@Name=''DestinationPort'']=547 or Data[@Name=''DestinationPort'']=5355 or Data[@Name=''DestinationPort'']=1900 ]]) )' }
           ) }

        @{ Id = 'asd-sysmon-other'; Name = 'Sysmon - Other'; Source = 'ASD'; On = $false; File = 'sysmon_other_sub.xml'
           About = 'Provides visibility of driver loads, remote thread creation and process access, and sysmon configuration changes'
           Queries = @(
               @{ Log = 'Microsoft-Windows-Sysmon/Operational'; Select = '*[System[(EventID=4 or EventID=6 or EventID=8 or EventID=16)]]' }
           ) }

        @{ Id = 'asd-sysmon-pipe'; Name = 'Sysmon - Named Pipes'; Source = 'ASD'; On = $false; File = 'sysmon_pipe_sub.xml'
           About = 'Provides visibility of named pipes'
           Queries = @(
               @{ Log = 'Microsoft-Windows-Sysmon/Operational'; Select = '*[System[(EventID=17 or EventID=18)]]' }
           ) }

        @{ Id = 'asd-sysmon-process-access'; Name = 'Sysmon - Process Access'; Source = 'ASD'; On = $false; File = 'sysmon_process_access_sub.xml'
           About = 'Provides visibility of processes accessing other processes'
           Queries = @(
               @{ Log = 'Microsoft-Windows-Sysmon/Operational'; Select = '*[System[(EventID=10)]]'
                  Suppress = '*[EventData[Data[@Name=''GrantedAccess'']=''0x1410'']] and (*[EventData[Data[@Name=''TargetImage'']=''C:\Windows\system32\lsass.exe'']] or *[EventData[Data[@Name=''TargetImage'']=''C:\Windows\system32\winlogon.exe'']])' }
           ) }

        @{ Id = 'asd-sysmon-process'; Name = 'Sysmon - Process'; Source = 'ASD'; On = $false; File = 'sysmon_process_sub.xml'
           About = 'Provides visibility of process execution and termination'
           Queries = @(
               @{ Log = 'Microsoft-Windows-Sysmon/Operational'; Select = '*[System[(EventID=1 or EventID=5)]]' }
           ) }

        @{ Id = 'asd-sysmon-registry'; Name = 'Sysmon - Registry'; Source = 'ASD'; On = $false; File = 'sysmon_registry_sub.xml'
           About = 'Provides visibility of changes to the registry'
           Queries = @(
               @{ Log = 'Microsoft-Windows-Sysmon/Operational'; Select = '*[System[(EventID=12 or EventID=13)]]' }
           ) }

        @{ Id = 'asd-windows-error-reporting'; Name = 'Windows Error Reporting'; Source = 'ASD'; On = $true; File = 'windows_error_reporting_sub.xml'
           About = 'Records when applications crash which could be indicative of exploitation'
           Queries = @(
               @{ Log = 'Application'; Select = '*[System[Provider[@Name=''Windows Error Reporting''] and (EventID=1001 or EventID=1002)]]'
                  Suppress = '*[EventData[Data[position()=3] = ''MpTelemetry'' or Data[position()=3] = ''AEAPPINV2'' or Data[position()=3] = ''AEAPPINVW8'' or Data[position()=3] = ''WindowsUpdateFailure'' or Data[position()=3] = ''WindowsUpdateFailure2'' or Data[position()=3] = ''WindowsUpdateFailure3'' or Data[position()=3] = ''ScriptedDiagFailure'' or Data[position()=3] = ''NetworkDiagnosticsFrameworkV3'' or Data[position()=3] = ''ShellBrowserCancel'' or Data[position()=3] = ''VSSetup'' or Data[position()=3] = ''AppxDeploymentFailureBlue'' or Data[position()=3] = ''PnPDriverNotFound'' or Data[position()=3] = ''PnPGenericDriverFound'' or Data[position()=3] = ''RADAR_PRE_LEAK_64'' or Data[position()=3] = ''PDUWICA'' or Data[position()=3] = ''AppHangB1'' ]]' }
               @{ Log = 'Application'; Select = '*[System[Provider[@Name=''Windows Error Reporting''] and EventID=1000]]' }
           ) }

        @{ Id = 'asd-windows-powershell-engine'; Name = 'Windows PowerShell - Engine Startup'; Source = 'ASD'; On = $true; File = 'windows_powershell_engine_sub.xml'
           About = 'Provides visibility of when the PowerShell engine is used'
           Queries = @(
               @{ Log = 'Windows PowerShell'; Select = '*[System[EventID=400]]' }
           ) }

        @{ Id = 'asd-windows-powershell-module'; Name = 'Windows PowerShell - Module Logging'; Source = 'ASD'; On = $false; File = 'windows_powershell_module_sub.xml'
           About = 'Provides some visibility of PowerShell commands (version 3 and 4)'
           Queries = @(
               @{ Log = 'Microsoft-Windows-PowerShell/Operational'; Select = '*[System[EventID=4103]]' }
           ) }

        @{ Id = 'asd-windows-powershell-script-block'; Name = 'Windows PowerShell - Script Block Tracing (v5+)'; Source = 'ASD'; On = $false; File = 'windows_powershell_script_block_sub.xml'
           About = 'Provides visibility of all PowerShell execution (version 5+)'
           Queries = @(
               @{ Log = 'Microsoft-Windows-PowerShell/Operational'; Select = '*[System[EventID=4104]]'
                  Suppress = '*[EventData[Data[@Name=''ScriptBlockText'']=''prompt'']] or *[EventData[Data[@Name=''ScriptBlockText'']=''$global:?'']]' }
           ) }

        @{ Id = 'asd-windows-powershell-script-block-warnings'; Name = 'Windows PowerShell - Script Block Tracing warnings (v5+)'; Source = 'ASD'; On = $true; File = 'windows_powershell_script_block_warnings_sub.xml'
           About = 'Provides visibility of PowerShell execution when sensitive PowerShell functions are used (version 5.0+)'
           Queries = @(
               @{ Log = 'Microsoft-Windows-PowerShell/Operational'; Select = '*[System[EventID=4104 and Level!=5]]' }
           ) }

        @{ Id = 'asd-wmi-auditing-local'; Name = 'WMI Auditing - Local'; Source = 'ASD'; On = $false; File = 'wmi_auditing_local_sub.xml'
           About = 'Records local WMI activity'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[EventID=4662]] and *[EventData[Data[@Name=''ObjectServer''] = ''WMI'' and Data[@Name=''ObjectName'']=''root\cimv2'' and (Data[@Name=''AdditionalInfo'']=''Local Read (ExecQuery)'' or Data[@Name=''AdditionalInfo'']=''Local Read (CreateInstanceEnum)'' or Data[@Name=''AdditionalInfo'']=''Local Execute (ExecMethod)'' or Data[@Name=''AdditionalInfo'']=''Local Read Security (GetSecurityDescriptor)'' or Data[@Name=''AdditionalInfo'']=''Local Write Security (SetSecurityDescriptor)'' or Data[@Name=''AdditionalInfo'']=''Local Write Security (SetSD)'')]]'
                  Suppress = '*[EventData[band(Data[@Name=''AccessMask''], 32)]] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\cimv2:Select * from __ClassProviderRegistration'']] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\cimv2:references of {__Win32Provider.Name="WmiPerfClass"}'']] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\cimv2:references of {__Win32Provider.Name="CIMWin32"}'']] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\cimv2:references of {__Win32Provider.Name="WBEMCORE"}'']] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\cimv2:Select __RELPATH from Win32_Process'']] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\cimv2:Select ChassisTypes from Win32_SystemEnclosure'']]' }
               @{ Log = 'Security'; Select = '*[System[EventID=4662]] and *[EventData[Data[@Name=''ObjectServer''] = ''WMI'' and (Data[@Name=''ObjectName'']=''root\SecurityCenter'' or Data[@Name=''ObjectName'']=''root\SecurityCenter2'') and Data[@Name=''SubjectUserSid'']!=''S-1-5-19'' and (Data[@Name=''AdditionalInfo'']=''Local Read (ExecQuery)'' or Data[@Name=''AdditionalInfo'']=''Local Read (ExecNotificationQuery)'' or Data[@Name=''AdditionalInfo'']=''Local Read (CreateInstanceEnum)'' or Data[@Name=''AdditionalInfo'']=''Local Read Security (GetSecurityDescriptor)'' or Data[@Name=''AdditionalInfo'']=''Local Write Security (SetSecurityDescriptor)'' or Data[@Name=''AdditionalInfo'']=''Local Write Security (SetSD)'')]]'
                  Suppress = '*[EventData[band(Data[@Name=''AccessMask''], 32)]] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\SecurityCenter:Select * from __ClassProviderRegistration'']] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\SecurityCenter:Select * from __NAMESPACE'']] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\SecurityCenter2:Select * from __ClassProviderRegistration'']] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\SecurityCenter2:Select * from __NAMESPACE'']]' }
               @{ Log = 'Security'; Select = '*[System[EventID=4662]] and *[EventData[Data[@Name=''ObjectServer''] = ''WMI'' and Data[@Name=''ObjectName'']=''root\subscription'']]'
                  Suppress = '*[EventData[band(Data[@Name=''AccessMask''], 32)]]' }
               @{ Log = 'Security'; Select = '*[System[EventID=4662]] and *[EventData[Data[@Name=''ObjectServer''] = ''WMI'' and Data[@Name=''ObjectName'']=''root\default'' and (Data[@Name=''AdditionalInfo'']=''Local Read (ExecQuery)'' or Data[@Name=''AdditionalInfo'']=''Local Read (ExecNotificationQuery)'' or Data[@Name=''AdditionalInfo'']=''Local Read (CreateInstanceEnum)'' or Data[@Name=''AdditionalInfo'']=''Local Read Security (GetSecurityDescriptor)'' or Data[@Name=''AdditionalInfo'']=''Local Execute (ExecMethod)'' or Data[@Name=''AdditionalInfo'']=''Local Write (PutInstance)'' or Data[@Name=''AdditionalInfo'']=''Local Write Security (SetSecurityDescriptor)'' or Data[@Name=''AdditionalInfo'']=''Local Write Security (SetSD)'')]]'
                  Suppress = '*[EventData[band(Data[@Name=''AccessMask''], 32)]] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\default:Select * from __ClassProviderRegistration'']] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\default:Select * from __NAMESPACE'']]' }
           ) }

        @{ Id = 'asd-wmi-auditing-remote'; Name = 'WMI Auditing - Remote'; Source = 'ASD'; On = $true; File = 'wmi_auditing_remote_sub.xml'
           About = 'Records remote WMI activity'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[EventID=4662]] and *[EventData[Data[@Name=''ObjectServer''] = ''WMI'']] and *[EventData[band(Data[@Name=''AccessMask''], 32)]]'
                  Suppress = '*[EventData[Data[@Name=''AdditionalInfo2'']=''root\cimv2:Select * from __ClassProviderRegistration'']] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\cimv2:references of {__Win32Provider.Name="CIMWin32"}'']] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\cimv2:references of {__Win32Provider.Name="WmiPerfClass"}'']] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\cimv2:__Win32Provider.Name="WmiPerfClass"'']] or *[EventData[Data[@Name=''AdditionalInfo2'']=''root\cimv2:__win32provider.name="cimwin32"'']]' }
           ) }

        @{ Id = 'tk-toolkit-changes'; Name = 'Changes made with the toolkit'; Source = 'Toolkit'; On = $true
           About = 'The record this toolkit writes on a server for every change it makes there'
           Queries = @(
               @{ Log = 'Application'; Select = '*[System[Provider[@Name=''OfflinePatcher'']]]' }
           ) }

        @{ Id = 'tk-dc-authentication'; Name = 'Domain controller authentication'; Source = 'Toolkit'; On = $false
           About = 'Kerberos tickets asked for and refused and NTLM sign-ins checked, as a domain controller records them'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[(EventID=4768 or EventID=4769 or EventID=4771 or EventID=4776)]]' }
           ) }

        @{ Id = 'tk-directory-changes'; Name = 'Directory object changes'; Source = 'Toolkit'; On = $false
           About = 'Objects of the directory made, changed, moved, restored and deleted, as a domain controller records them'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[(EventID=5136 or EventID=5137 or EventID=5138 or EventID=5139 or EventID=5141)]]' }
           ) }

        @{ Id = 'tk-special-logons'; Name = 'Sign-ins with special privileges'; Source = 'Toolkit'; On = $false
           About = 'A sign-in that was given administrator-level privileges; the system account itself is left out'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[(EventID=4672)]]'
                  Suppress = '*[EventData[Data[@Name=''SubjectUserSid'']=''S-1-5-18'']]' }
           ) }

        @{ Id = 'tk-time-changes'; Name = 'System time changes'; Source = 'Toolkit'; On = $false
           About = 'The clock of the server was set'
           Queries = @(
               @{ Log = 'Security'; Select = '*[System[(EventID=4616)]]' }
           ) }

        @{ Id = 'tk-remote-desktop'; Name = 'Remote Desktop sessions'; Source = 'Toolkit'; On = $false
           About = 'A Remote Desktop session signed in, disconnected, reconnected or signed out, and the connection that was let in'
           Queries = @(
               @{ Log = 'Microsoft-Windows-TerminalServices-LocalSessionManager/Operational'; Select = '*[System[(EventID=21 or EventID=23 or EventID=24 or EventID=25)]]' }
               @{ Log = 'Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational'; Select = '*[System[(EventID=1149)]]' }
           ) }

        @{ Id = 'tk-defender'; Name = 'Microsoft Defender Antivirus'; Source = 'Toolkit'; On = $false
           About = 'Malware found and what was done about it, and protection switched off'
           Queries = @(
               @{ Log = 'Microsoft-Windows-Windows Defender/Operational'; Select = '*[System[(EventID=1006 or EventID=1007 or EventID=1008 or EventID=1015 or EventID=1116 or EventID=1117 or EventID=1118 or EventID=1119 or EventID=5001 or EventID=5010 or EventID=5012)]]' }
           ) }
    )
}
