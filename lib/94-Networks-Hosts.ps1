# =====================================================================
#  94-Networks-Hosts.ps1  -  HOSTS THAT ARE IN NO SERVER LIST YET
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  The "Hosts not in a list" view of the Networks console: the servers and workstations that are known and that no
#  group file names - candidates for a list.  They come from two places:
#    the directory   the computer accounts of every domain of the forest this computer is in, read by LDAP as the
#                    user of this window (Find hosts): name, operating system, the last logon the directory has
#                    replicated, whether the account is disabled, where it is.  The operating system says whether
#                    it is a server or a workstation.  A domain outside the forest is read too, where a listed
#                    server is in it or an account of the operator's list is assigned to it - with that account
#                    (Get-HostOtherDomains; ACCOUNTS in 05-WinRM.ps1).
#    the readings    the addresses the Network checks saw in a connection with a server of a list, that no server
#                    of a list has, in a private range or in a subnet of the fleet.  Find hosts asks DNS for the
#                    name of each; an address that has a name is lined up with its computer account.  Where DNS
#                    has no name for an address, it is asked the other way round: for the address of the names
#                    that are known - the listed servers without a reading, the accounts read.  An address that is
#                    still without a name is asked of the DNS of one listed server of each domain outside the
#                    forest, over WinRM: the DNS of another forest knows its own network (Update-HostNamesByServer).
#  Ticked hosts are added to a group file: one that is there, or a new one (Add to a group (ticked)).  A list
#  takes host names - letters, digits, dots, dashes - so an address that DNS has no name for, and an account whose
#  name has another character (an underscore), are shown and cannot be added.
#  The directory is asked, DNS is asked (DNS only - no NetBIOS, no LLMNR), the saved readings are read.  Then - while
#  the tick in the window of Find hosts is set - each host found is asked whether it is online: one ping, and one
#  connection to its WinRM port that is closed as soon as it is open.  No logon, nothing is read, nothing is
#  changed.  A host that does not answer and whose account has not logged on for 90 days is called a stale record.
#  Only an address in a private range or in a subnet of the fleet is asked: a public address never is.  A public
#  range that the network uses inside, named on the Settings tab, counts as a private range (Get-NetworksMapAddressKind).
#  Find hosts first says what it is about to do, and what in the server lists helps it find more (New-HostFindForm).
#  What was found is kept for as long as the window is open.  What it came to - when, by whom, which directories
#  were read, how many hosts are in no list - is written to security\asset-discovery.json (Save-HostDiscoveryRecord):
#  the Security console shows it as the record of a discovery that was compared with the server lists (SEC-AST-01).
#  A double-click on a host opens its page (Get-HostDetailsHtml): everything that is known of it, on one page.  The
#  Network map draws the hosts as well (93-Networks-Map.ps1).
# ---------------------------------------------------------------------
#  REVIEW RECORD  -  94-Networks-Hosts.ps1
#  New in version 2.5.  What is asked, and of whom: the directory by LDAP and DNS, from this computer; the DNS of
#  one listed server of a domain outside the forest, over WinRM; a host in no list only by the online check, while
#  its tick is set.  The password of an account goes from the memory of the window into the LDAP logon and nowhere
#  else.  What is written: a group file, and the record of a discovery (counts, and the names of the servers in no list).
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : __________CF____________________   Date : __________15-12-2026____________
#  Verdict    : [X] Approved   [ ] Approved with comments   [ ] Changes required
#  Comments   :
#    -
# =====================================================================

# What Find hosts read last: Read (when), Domains (asked and answered), Computers (the accounts), Problems (a domain
# that did not answer, and why), Cut (the limit was reached), Names (address -> the name DNS gave, '' = none), Asked
# (addresses), NamesAsked (names asked for their address), ByName (addresses named that way), NamesCut (its limit),
# Held (DNS was slow when a view asked by itself: no view asks again until Find hosts has), Online (the key of a
# host -> what it answered: Address, Ping, WinRM, Public), OnlineAsked (how many were sent something), OnlineCut (not
# all were), As (a domain outside the forest -> the account its directory was read with), ServerAsked (addresses
# asked of the DNS of a listed server), ByServer (addresses named that way), Through (those servers)
$script:HostDiscovery = @{ Read = $null; Domains = @(); Computers = @(); Problems = @(); Cut = $false; Names = @{}; Asked = 0; NamesAsked = 0; ByName = 0; NamesCut = $false; Held = $false; Online = @{}; OnlineAsked = 0; OnlineCut = $false; As = @{}; ServerAsked = 0; ByServer = 0; Through = @() }
# Computers: accounts read at most, over all domains.  SearchSec: how long one domain may take to answer.
# Addresses: for so many addresses DNS is asked (those most servers saw first).  DnsSec: for so long, all together.
# Names: so many known names are asked for their address, at most.  NameSec: for so long, all together.
# QuietSec: for so long a view may ask by itself, each way.
# Online: so many hosts are asked whether they are online, at most (in the order of the view: servers first).
# OnlineMs: how long one host has to answer.  OnlineBatch: so many are asked at the same moment.  OnlineSec: after
# so long no further host is asked.  StaleDays: no logon for so long, and no answer: a stale record.
$script:HostDiscoveryLimits = @{ Computers = 20000; SearchSec = 30; Addresses = 60; DnsSec = 12; Names = 2000; NameSec = 20; QuietSec = 5; Online = 2000; OnlineMs = 1500; OnlineBatch = 100; OnlineSec = 120; StaleDays = 90 }
$script:HostsModelCache = $null
$script:HostDnsCommand = $null    # is Resolve-DnsName there?  Asked once
$script:HostKindOrder = @('Server', 'Workstation', 'Domain controller', 'Cluster name', 'Other', 'Directory not read', 'Not in the directory', 'Address without a name')

# ---------------------------------------------------------------------
#  THE DIRECTORY
# ---------------------------------------------------------------------
function Get-HostDomainNames {
    # The DNS names of the domains of the forest this computer is in.  None: the computer is in no domain, or no
    # domain controller answered.
    try { return @([System.DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest().Domains | ForEach-Object { ([string]$_.Name).ToLower() }) } catch { }
    try { return @(([string][System.DirectoryServices.ActiveDirectory.Domain]::GetComputerDomain().Name).ToLower()) } catch { }
    return @()
}

function ConvertTo-HostWhere {
    # 'CN=WEB03,OU=Web,OU=Servers,DC=corp,DC=example' -> 'corp.example / Servers / Web': where the account is
    param([string]$DistinguishedName)
    $parts = @($DistinguishedName -split '(?<!\\),' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $domain = @(); $path = @()
    for ($i = 1; $i -lt $parts.Count; $i++) {
        $kv = @($parts[$i] -split '=', 2); if ($kv.Count -lt 2) { continue }
        $value = ($kv[1] -replace '\\(.)', '$1')
        if ($kv[0] -ieq 'DC') { $domain += $value } else { $path = @($value) + $path }
    }
    return ((@(($domain -join '.')) + $path | Where-Object { $_ }) -join ' / ')
}

function ConvertTo-HostRecord {
    # One computer account as the directory gives it (-Properties: attribute name in lower case -> its values) ->
    # Host (its DNS name, else its name), Kind, Os, LastLogon, Disabled, Where, Domain.
    #   Domain controller   the account says so (its kind of trust, or its primary group)
    #   Cluster name        the name of a failover cluster or of one of its roles: an account, not a computer
    #   Server, Workstation by the operating system the computer wrote into its account
    #   Other               anything else: another operating system, or an account no computer has joined yet
    param($Properties, [string]$Domain)
    $get = { param($n) if ($Properties.Contains($n) -and @($Properties[$n]).Count -gt 0) { @($Properties[$n])[0] } else { $null } }
    $name = ('' + (& $get 'name')).Trim(); $dns = ('' + (& $get 'dnshostname')).Trim().TrimEnd('.').ToLower()
    $os = ('' + (& $get 'operatingsystem')).Trim(); $version = ('' + (& $get 'operatingsystemversion')).Trim()
    $uac = 0; try { $uac = [int](& $get 'useraccountcontrol') } catch { $uac = 0 }
    $spn = @(); if ($Properties.Contains('serviceprincipalname')) { $spn = @($Properties['serviceprincipalname'] | ForEach-Object { [string]$_ }) }
    $last = $null
    $stamp = & $get 'lastlogontimestamp'
    if ($null -ne $stamp) { try { $ticks = [int64]$stamp; if ($ticks -gt 0) { $last = [datetime]::FromFileTimeUtc($ticks).ToLocalTime() } } catch { $last = $null } }
    $kind = 'Other'
    if (($uac -band 0x2000) -ne 0 -or ('' + (& $get 'primarygroupid')) -in '516', '521') { $kind = 'Domain controller' }
    elseif (@($spn | Where-Object { $_ -like 'MSClusterVirtualServer/*' }).Count -gt 0) { $kind = 'Cluster name' }
    elseif ($os -match 'Server') { $kind = 'Server' }
    elseif ($os -match '^Windows') { $kind = 'Workstation' }
    return [pscustomobject]@{
        Host = $(if ($dns) { $dns } else { $name.ToLower() }); Name = $name; Kind = $kind
        Os = $(if ($os -and $version -match '^\d') { '{0}, {1}' -f $os, $version } elseif ($os) { $os } else { 'not recorded' })
        LastLogon = $last; Disabled = (($uac -band 2) -ne 0); Where = (ConvertTo-HostWhere ('' + (& $get 'distinguishedname'))); Domain = $Domain
    }
}

function Read-HostDirectory {
    # The computer accounts of one domain, asked of a domain controller of that domain by LDAP: as the user of this
    # window, or with -Credential - an account of the operator's list, for a domain outside the forest of this
    # computer.  Its password goes from the memory of this window into the logon (signed and sealed) and nowhere
    # else.  Read only.  Returns @{ Domain; Computers; Cut (more accounts than -Most); Error }
    param([string]$Domain, [int]$Most = 20000, [int]$Seconds = 30, [System.Management.Automation.PSCredential]$Credential = $null)
    $out = @{ Domain = $Domain; Computers = @(); Cut = $false; Error = '' }
    $entry = $null; $searcher = $null; $found = $null
    try {
        if ($Credential) { $entry = New-Object System.DirectoryServices.DirectoryEntry(('LDAP://' + $Domain), [string]$Credential.UserName, $Credential.GetNetworkCredential().Password, ([System.DirectoryServices.AuthenticationTypes]'Secure, Sealing, Signing')) }
        else { $entry = New-Object System.DirectoryServices.DirectoryEntry ('LDAP://' + $Domain) }
        $searcher = New-Object System.DirectoryServices.DirectorySearcher $entry
        $searcher.Filter = '(objectCategory=computer)'; $searcher.PageSize = 500; $searcher.CacheResults = $false
        $searcher.ClientTimeout = [timespan]::FromSeconds($Seconds); $searcher.ServerPageTimeLimit = [timespan]::FromSeconds($Seconds)
        foreach ($p in 'name', 'dnshostname', 'operatingsystem', 'operatingsystemversion', 'lastlogontimestamp', 'useraccountcontrol', 'distinguishedname', 'serviceprincipalname', 'primarygroupid') { [void]$searcher.PropertiesToLoad.Add($p) }
        $found = $searcher.FindAll()
        $list = New-Object System.Collections.Generic.List[object]
        foreach ($r in $found) {
            if ($list.Count -ge $Most) { $out.Cut = $true; break }
            $list.Add((ConvertTo-HostRecord -Properties $r.Properties -Domain $Domain))
        }
        $out.Computers = $list.ToArray()
    } catch { $out.Error = Get-ShortError $_ }
    finally { if ($found) { $found.Dispose() }; if ($searcher) { $searcher.Dispose() }; if ($entry) { $entry.Dispose() } }
    return $out
}

function Test-HostDirectoryDomain {
    # Does the DNS of this computer name a domain controller for this domain - the record every Active Directory
    # domain has (_ldap._tcp.dc._msdcs.<domain>)?  $true, $false, or $null when DNS cannot be asked here.  The name
    # of a server may end in a DNS suffix that is no domain: there is no directory to ask then.
    param([string]$Domain)
    if ($null -eq $script:HostDnsCommand) { $script:HostDnsCommand = [bool](Get-Command Resolve-DnsName -ErrorAction SilentlyContinue) }
    if (-not $script:HostDnsCommand -or -not $Domain) { return $null }
    try { return [bool](@(Resolve-DnsName -Name ('_ldap._tcp.dc._msdcs.' + $Domain) -Type SRV -DnsOnly -QuickTimeout -ErrorAction Stop | Where-Object { $_.Type -eq 'SRV' }).Count -gt 0) } catch { return $false }
}

function Get-HostOtherDomains {
    # The domains outside the forest of this computer whose directory Find hosts asks too, and what there is to ask
    # each with.  Such a domain is one an account of the operator's list is assigned to (Accounts...), or the domain
    # of a listed server that is asked over WinRM: with an account of the list, or - a trust leads there - with the
    # current login, when the server answered its last check.  -Forest: the domains of the forest; a domain that is
    # one of them, or under one, is not another domain (none given: every domain is one).
    # Returns objects, by name: Domain; Assigned (an account is assigned to the domain itself); Accounts (the names
    # of the accounts to ask it with, in their order: the one assigned to the domain, then those its servers are
    # asked with); Login (a server of it that answers the current login, '' = none); Servers (its listed servers
    # that are asked over WinRM).
    param([string[]]$Forest = @())
    $inside = { param([string]$Name) foreach ($f in @($Forest)) { if ($f -and ($Name -eq [string]$f -or $Name.EndsWith('.' + [string]$f))) { return $true } }; return $false }
    Sync-SavedAccounts
    $by = @{}
    $entry = { param([string]$Name) if (-not $by.ContainsKey($Name)) { $by[$Name] = [pscustomobject]@{ Domain = $Name; Assigned = $false; Accounts = @(); Login = ''; Servers = @() } }; return $by[$Name] }
    $idx = Get-AccountIndex
    foreach ($k in @($idx.Domains.Keys)) {
        $d = [string]$k
        if (-not $d -or (& $inside $d)) { continue }
        $e = & $entry $d; $e.Assigned = $true; $e.Accounts = @([string]$idx.Domains[$k].Name)
    }
    foreach ($s in @(Get-AccountListedServers)) {
        $d = Get-ServerDnsDomain -ComputerName $s
        if (-not $d -or (& $inside $d)) { continue }
        $a = Get-ServerAccount -ComputerName $s
        if (-not $a.Key) {
            if (Test-ServerAnsweredLast -Name $s) { $e = & $entry $d; $e.Servers += [string]$s; if (-not $e.Login) { $e.Login = [string]$s } }
            continue
        }
        $e = & $entry $d; $e.Servers += [string]$s
        if ($e.Accounts -notcontains [string]$a.Name) { $e.Accounts += [string]$a.Name }
    }
    return @($by.Values | Sort-Object Domain)
}

function Get-HostDomainAccount {
    # What the directory of a domain outside the forest is asked with (-Other: one of Get-HostOtherDomains): the
    # first of its accounts whose password this window has and that was not refused in it; else the current login,
    # where a server of the domain answers it; else the password of its first account is asked for - once, in the
    # foreground, and not beside another action or from a search that runs by itself.  An account refused in this
    # window is not used (THE FIRST LOGON in 05-WinRM.ps1).
    # Returns @{ Account (its record in the list; $null = the current login); As (in words); Problem ('' = ask) }
    param($Other)
    $need = $null; $refused = $null; $refusedWho = ''
    foreach ($n in @($Other.Accounts)) {
        $rec = Get-SavedAccount -Name $n
        if (-not $rec) { continue }
        $t = Get-AccountTried -Key ([string]$rec.Id)
        if ($t -and $t.State -eq 'refused') { if (-not $refused) { $refused = $t; $refusedWho = [string]$rec.Name }; continue }
        if ($rec.Credential) { return @{ Account = $rec; As = [string]$rec.Name; Problem = '' } }
        if (-not $need) { $need = $rec }
    }
    if ($Other.Login) { return @{ Account = $null; As = 'the current login'; Problem = '' } }
    if ($need) {
        $held = [bool]($script:NoCredentialPrompt -or ($script:Gui -and $script:Gui['NestedBusy']))
        if (-not $held) {
            $got = Get-PatcherCredential -Account ([string]$need.Name) -Reason ('the password of {0}, to read the directory of {1}' -f $need.Name, $Other.Domain)
            if ($got -and $got.Credential) { return @{ Account = $got; As = [string]$got.Name; Problem = '' } }
        }
        return @{ Account = $null; As = ''; Problem = ('the password of {0} has not been entered in this window (Accounts...)' -f $need.Name) }
    }
    if ($refused) { return @{ Account = $null; As = ''; Problem = ('{0} was refused by {1} at {2} - enter its password again (Accounts...)' -f $refusedWho, $refused.Server, ([datetime]$refused.When).ToString('HH:mm')) } }
    return @{ Account = $null; As = ''; Problem = 'no account of the list is for it' }
}

function Resolve-HostAddressName {
    # The name DNS has for an address (its PTR record), asked of the DNS servers of this computer and of nothing
    # else: no NetBIOS, no LLMNR, nothing sent to the address itself.  '' when DNS has no name for it.
    param([string]$Address)
    if ($null -eq $script:HostDnsCommand) { $script:HostDnsCommand = [bool](Get-Command Resolve-DnsName -ErrorAction SilentlyContinue) }
    if (-not $script:HostDnsCommand) { return '' }
    try {
        $answers = @(Resolve-DnsName -Name $Address -Type PTR -DnsOnly -QuickTimeout -ErrorAction Stop | Where-Object { $_.NameHost })
        if ($answers.Count -gt 0) { $n = ([string]$answers[0].NameHost).Trim().TrimEnd('.').ToLower(); if (Test-LooksLikeHostname $n) { return $n } }
    } catch { return '' }
    return ''
}

function Resolve-HostNameAddresses {
    # The IPv4 addresses DNS has for a name (its A records), asked of the DNS servers of this computer and of
    # nothing else.  None when DNS does not have the name.
    param([string]$Name)
    if ($null -eq $script:HostDnsCommand) { $script:HostDnsCommand = [bool](Get-Command Resolve-DnsName -ErrorAction SilentlyContinue) }
    if (-not $script:HostDnsCommand -or -not $Name) { return @() }
    try { return @(Resolve-DnsName -Name $Name -Type A -DnsOnly -QuickTimeout -ErrorAction Stop | Where-Object { $_.Type -eq 'A' -and $_.IPAddress } | ForEach-Object { [string]$_.IPAddress }) } catch { return @() }
}

# ---------------------------------------------------------------------
#  THE READINGS
# ---------------------------------------------------------------------
function Get-HostsModel {
    # The model of the servers of every list, not only of the group the console shows: a host is a candidate when
    # no list has it.  It has a place of its own beside the model of the group shown, so that neither is worked out
    # again while the readings stay as they are.
    $names = @(foreach ($g in @($script:Groups)) { $g.Servers })
    $keep = $script:NetworksModelCache
    try {
        $script:NetworksModelCache = $script:HostsModelCache
        $script:HostsModelCache = Get-NetworksModel -Servers $names
        return $script:HostsModelCache
    } finally { $script:NetworksModelCache = $keep }
}

function Get-HostSeenAddresses {
    # The addresses the readings saw in a connection with a server of a list, that no server of a list has, and that
    # can be a host of this network: in a subnet of the fleet, or in a private range.  Each with the servers that saw
    # it; those most servers saw first.
    param($Model)
    $by = [ordered]@{}; $not = @{}
    if (-not $Model) { return @() }
    foreach ($o in @($Model.Outside)) {
        $a = [string]$o.Address
        if ($not.ContainsKey($a)) { continue }
        if (-not $by.Contains($a)) {
            if ((Get-NetworksMapAddressKind -Model $Model -Address $a).Kind -notin 'fleet', 'private') { $not[$a] = $true; continue }
            $by[$a] = [pscustomobject]@{ Address = $a; Servers = @(); Last = '' }
        }
        $x = $by[$a]
        if ($x.Servers -notcontains $o.Server) { $x.Servers += $o.Server }
        if ([string]::CompareOrdinal([string]$o.Last, $x.Last) -gt 0) { $x.Last = [string]$o.Last }
    }
    return @($by.Values | Sort-Object @{ Expression = { $_.Servers.Count }; Descending = $true }, @{ Expression = { ConvertTo-IPv4Number $_.Address } })
}

# ---------------------------------------------------------------------
#  FIND HOSTS
# ---------------------------------------------------------------------
function Find-NetworkHosts {
    # Asks the directory for its computer accounts - every domain of the forest as the login of this window, then
    # each domain outside the forest that a listed server is in or an account is assigned to, with that account
    # (Get-HostOtherDomains) - and DNS for the names of the addresses the readings saw: the DNS of this computer,
    # then, for an address still without a name, the DNS of a listed server of each such domain
    # (Update-HostNamesByServer).  What comes back replaces what was found before; a domain that does not answer is
    # named in Problems and in the log, and the others are read all the same.  -Online: then the hosts that are in no
    # list are asked whether they are online (Update-HostOnline) - the one step that sends something to a host.
    # Returns $script:HostDiscovery.
    param($Model = $null, [switch]$Online)
    $limits = $script:HostDiscoveryLimits
    $state = @{ Read = (Get-Date); Domains = @(); Computers = @(); Problems = @(); Cut = $false; Names = @{}; Asked = 0; NamesAsked = 0; ByName = 0; NamesCut = $false; Held = $false; Online = @{}; OnlineAsked = 0; OnlineCut = $false; As = @{}; ServerAsked = 0; ByServer = 0; Through = @() }
    $domains = @(Get-HostDomainNames)
    $others = @(Get-HostOtherDomains -Forest $domains)
    if ($domains.Count -eq 0) { $state.Problems += $(if ($others.Count -eq 0) { 'this computer is in no domain, or no domain controller answered: no directory was asked' } else { 'this computer is in no domain, or no domain controller answered: no directory was asked as the current login' }) }
    $all = New-Object System.Collections.Generic.List[object]
    foreach ($d in $domains) {
        $room = $limits.Computers - $all.Count
        if ($room -le 0) { $state.Cut = $true; break }
        $r = Read-HostDirectory -Domain $d -Most $room -Seconds $limits.SearchSec
        if ($r.Error) { $state.Problems += ('{0}: {1}' -f $d, $r.Error); Write-PatchLog ("Find hosts: the directory of {0} was not read: {1}" -f $d, $r.Error) 'WARN'; continue }
        $state.Domains += $d
        if ($r.Cut) { $state.Cut = $true }
        foreach ($c in @($r.Computers)) { $all.Add($c) }
    }
    foreach ($o in $others) {
        $d = [string]$o.Domain
        $room = $limits.Computers - $all.Count
        if ($room -le 0) { $state.Cut = $true; break }
        if ($false -eq (Test-HostDirectoryDomain -Domain $d)) {
            # no domain controller in DNS: a DNS suffix that is no domain - or, where an account is assigned to it, a domain this computer cannot find
            if ($o.Assigned) { $state.Problems += ('{0}: not read - the DNS of this computer names no domain controller for it' -f $d); Write-PatchLog ("Find hosts: the directory of {0} was not asked: the DNS of this computer names no domain controller for it" -f $d) 'WARN' }
            else { Write-PatchLog ("Find hosts: {0} - what the name of {1} ends in - has no domain controller in the DNS of this computer: no directory to ask" -f $d, (Format-NameList -Names @($o.Servers) -Max 3)) 'INFO' }
            continue
        }
        $use = Get-HostDomainAccount -Other $o
        if ($use.Problem) { $state.Problems += ('{0}: not read - {1}' -f $d, $use.Problem); Write-PatchLog ("Find hosts: the directory of {0} was not asked: {1}" -f $d, $use.Problem) 'WARN'; continue }
        $ask = @{ Domain = $d; Most = $room; Seconds = $limits.SearchSec }
        if ($use.Account) { $ask['Credential'] = $use.Account.Credential }
        $r = Read-HostDirectory @ask
        if ($r.Error) {
            $state.Problems += ('{0} (as {1}): {2}' -f $d, $use.As, $r.Error)
            Write-PatchLog ("Find hosts: the directory of {0} was not read as {1}: {2}" -f $d, $use.As, $r.Error) 'WARN'
            if ($use.Account) { $null = Register-AccountRefusal -Account $use.Account -By ('the directory of {0}' -f $d) -Reason ([string]$r.Error) }
            continue
        }
        $state.Domains += $d; $state.As[$d] = [string]$use.As
        if ($r.Cut) { $state.Cut = $true }
        foreach ($c in @($r.Computers)) { $all.Add($c) }
        Write-PatchLog ("Find hosts: the directory of {0} - outside the forest of this computer - was read as {1}: {2} computer account(s)" -f $d, $use.As, @($r.Computers).Count) 'OK'
    }
    $state.Computers = $all.ToArray()
    $script:HostDiscovery = $state
    $null = Update-HostAddressNames -Model $Model -All
    Update-HostNamesByServer -Model $Model -Others $others
    $onlineSaid = ''
    if ($Online) {
        Update-HostOnline -Model $Model
        $onlineSaid = '; online check: {0} host(s) asked with a ping and on port {1}, {2} answered{3}' -f $state.OnlineAsked, [int]$script:Config.WinRMPort, @($state.Online.Values | Where-Object { $_.Ping -or $_.WinRM }).Count, $(if ($state.OnlineCut) { ' (not all were asked: the limit was reached)' } else { '' })
    }
    $named = @($state.Names.Keys | Where-Object { $state.Names[$_] }).Count
    $byName = ''
    if ($state.NamesAsked -gt 0) { $byName = ' - {0} of them as the address of a known name ({1} name(s) asked{2})' -f $state.ByName, $state.NamesAsked, $(if ($state.NamesCut) { ', not all: the limit was reached' } else { '' }) }
    if ($state.ServerAsked -gt 0) { $byName += ' - {0} of them from the DNS of {1}, asked over WinRM for {2} address(es)' -f $state.ByServer, (@($state.Through) -join ', '), $state.ServerAsked }
    $asSaid = ''
    if ($state.As.Count -gt 0) { $asSaid = ' ({0})' -f (@($state.As.Keys | Sort-Object | ForEach-Object { '{0} as {1}' -f $_, $state.As[$_] }) -join ', ') }
    Write-PatchLog ("Find hosts by {0}: {1} computer account(s) read from {2} domain(s){8}{3}; DNS asked for {4} address(es) the readings saw, {5} have a name{6}{7}" -f (Get-OperatorIdentity), $state.Computers.Count, $state.Domains.Count, $(if ($state.Cut) { ' (the limit of {0} was reached: not all are listed)' -f $limits.Computers } else { '' }), $state.Asked, $named, $byName, $onlineSaid, $asSaid) $(if ($state.Problems.Count -gt 0) { 'WARN' } else { 'OK' })
    # the hosts found that can be a portal - an appliance, a console - are offered on the Shared Links tab (95-Console-SharedLinks.ps1)
    if ($Model -and (Get-Command Find-NetworkPortals -ErrorAction SilentlyContinue)) {
        $portals = @()
        try { $portals = @(Find-NetworkPortals -Model $Model | Where-Object { -not $_.Saved }) } catch { $portals = @() }
        if ($portals.Count -gt 0) { Write-PatchLog ("Find hosts: {0} address(es) of hosts in no list can be a portal ({1}) - Find portals... on the Shared Links tab offers them" -f $portals.Count, (Format-NameList -Names @($portals | ForEach-Object { [string]$_.Name }) -Max 5)) 'INFO' }
    }
    try { Save-HostDiscoveryRecord -Model $Model } catch { Write-PatchLog ("Find hosts: the record of this discovery could not be written: {0}" -f (Get-ShortError $_)) 'WARN' }
    return $state
}

# ---------------------------------------------------------------------
#  THE RECORD OF A DISCOVERY
# ---------------------------------------------------------------------
function Get-HostDiscoveryRecordPath { return (Join-Path $script:Config.SecurityFolder 'asset-discovery.json') }

function Get-HostDiscoveryRecord {
    # The record of the last Find hosts (Save-HostDiscoveryRecord), or $null when none has been written
    return (Read-CachedJson -Path (Get-HostDiscoveryRecordPath) -Default { $null })
}

function Save-HostDiscoveryRecord {
    # What a Find hosts came to, written for the Security console: Read (when), By, On, Domains (whose directory was
    # read), Problems (a directory that was not, and why), Cut (the limit was reached), Computers (accounts read), Seen
    # (addresses the readings saw that no listed server has), Listed (servers in the lists), NotListed (the hosts in
    # no list, counted by kind), Total (all of them), Servers (the names of the servers and domain controllers among
    # them that are in use: the account is enabled, and it logged on within StaleDays or its host answered the
    # online check - the first 200) and ServerCount.  One record: the next Find hosts replaces it.
    param($Model = $null)
    $state = $script:HostDiscovery
    if (-not $state -or -not $state.Read) { return }
    $candidates = @(Get-HostCandidates -Model $Model)
    $byKind = [ordered]@{}
    foreach ($kind in $script:HostKindOrder) { $of = @($candidates | Where-Object { $_.Kind -eq $kind }).Count; if ($of -gt 0) { $byKind[$kind] = $of } }
    $since = (Get-Date).AddDays(-[int]$script:HostDiscoveryLimits.StaleDays)
    $inUse = @(foreach ($c in $candidates) {
        if ($c.Kind -notin 'Server', 'Domain controller' -or $c.Disabled) { continue }
        $answer = $null; if ($state.Online -and $state.Online.ContainsKey([string]$c.Key)) { $answer = $state.Online[[string]$c.Key] }
        if (($c.LastLogon -and $c.LastLogon -ge $since) -or ($answer -and ($answer.Ping -or $answer.WinRM))) { [string]$c.Host }
    })
    $listed = @(foreach ($g in @($script:Groups)) { foreach ($s in @($g.Servers)) { ([string]$s).ToLower() } }) | Sort-Object -Unique
    $doc = [ordered]@{ Tool = ('{0} {1}' -f $script:Config.ToolName, $script:Config.ToolVersion); Read = $state.Read.ToString('yyyy-MM-dd HH:mm:ss'); By = (Get-OperatorIdentity); On = $env:COMPUTERNAME
        Domains = @($state.Domains); Problems = @($state.Problems); Cut = [bool]$state.Cut
        Computers = @($state.Computers).Count; Seen = @(Get-HostSeenAddresses -Model $Model).Count; Listed = @($listed).Count
        NotListed = $byKind; Total = $candidates.Count; Servers = @($inUse | Select-Object -First 200); ServerCount = $inUse.Count }
    Save-ToolJson -Object $doc -Path (Get-HostDiscoveryRecordPath)
}

function Update-HostAddressNames {
    # Asks DNS for the names of the addresses the readings saw - those that can be a host of this network, never a
    # public one (Get-HostSeenAddresses) - and keeps them in $script:HostDiscovery.Names: address -> name, '' = DNS
    # has none.  -All: every address anew, with the full limits (Find hosts).  Without: only the addresses not asked
    # yet in this window, and for a few seconds at most - what a view that shows the names calls, so that DNS is
    # asked once for an address.  Such a pass that runs into its limit sets Held: no view asks again until Find
    # hosts has - a view must not wait, time and again, on a DNS server that does not answer.
    # First the name of the address (its PTR record).  An address DNS has no name for - no reverse zone, no record -
    # may still be the address DNS gives for a name that is known.  So DNS is then asked the other way round: for the
    # address of the listed servers that have no reading, then of the accounts read, the one that logged on last
    # first - until every such address has its name, or the limit is reached.  The first name that has the address
    # keeps it: a listed server before an account, and of two accounts the one that logged on last (a record a
    # computer left behind is the older one).  Returns how many addresses were asked.
    param($Model, [switch]$All)
    $state = $script:HostDiscovery; $limits = $script:HostDiscoveryLimits
    if (-not $Model -or (-not $All -and $state.Held)) { return 0 }
    $todo = @(Get-HostSeenAddresses -Model $Model | Select-Object -First $limits.Addresses)
    if (-not $All) { $todo = @($todo | Where-Object { -not $state.Names.ContainsKey($_.Address) }) }
    if ($todo.Count -eq 0) { return 0 }
    $addressSec = $limits.DnsSec; $nameSec = $limits.NameSec
    if (-not $All) { $addressSec = $limits.QuietSec; $nameSec = $limits.QuietSec }
    $open = @{}; $asked = 0; $slow = $false
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    foreach ($a in $todo) {
        if ($watch.Elapsed.TotalSeconds -gt $addressSec) { $slow = $true; break }
        $found = [string](Resolve-HostAddressName -Address $a.Address)
        $state.Names[$a.Address] = $found; $state.Asked++; $asked++
        if (-not $found) { $open[$a.Address] = $true }
    }
    if ($open.Count -gt 0 -and ($All -or -not $slow)) {
        $ask = New-Object System.Collections.Generic.List[string]
        foreach ($n in @($Model.Names)) { if (-not $Model.Servers.Contains($n) -and $n -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { $ask.Add([string]$n) } }
        foreach ($c in @($state.Computers | Sort-Object @{ Expression = { if ($_.LastLogon) { $_.LastLogon } else { [datetime]::MinValue } }; Descending = $true })) { if ($c.Host) { $ask.Add([string]$c.Host) } }
        $watch.Restart(); $tried = 0
        foreach ($n in $ask) {
            if ($open.Count -eq 0) { break }
            if ($tried -ge $limits.Names -or $watch.Elapsed.TotalSeconds -gt $nameSec) { $state.NamesCut = $true; $slow = $true; break }
            $tried++; $state.NamesAsked++
            foreach ($a in @(Resolve-HostNameAddresses -Name $n)) {
                if ($a -and $open.ContainsKey($a)) { $state.Names[$a] = $n.ToLower(); $state.ByName++; $open.Remove($a) }
            }
        }
    }
    if (-not $All -and $slow) {
        $state.Held = $true
        Write-PatchLog ("Names of the addresses outside the fleet: DNS took longer than {0} s - it is not asked again by itself in this window; Find hosts (Networks, Hosts not in a list) asks again" -f $limits.QuietSec) 'WARN'
    }
    return $asked
}

# RUNS ON A LISTED SERVER (read only): asks the DNS servers of that server for the name of each address (its PTR
# record) - DNS only, no NetBIOS, no LLMNR, nothing is sent to the address itself.  One text line per address that
# has a name: address|name.  -Addresses: between semicolons.  After -Seconds no further address is asked.
$script:RemoteHostNamesScript = {
    param([string]$Addresses = '', [int]$Seconds = 12)
    $lines = @(); $err = ''; $asked = 0
    try {
        if (-not (Get-Command Resolve-DnsName -ErrorAction SilentlyContinue)) { throw 'Resolve-DnsName is not on this server' }
        $watch = [System.Diagnostics.Stopwatch]::StartNew()
        foreach ($a in @($Addresses -split ';' | Where-Object { $_ -match '^\d{1,3}(\.\d{1,3}){3}$' })) {
            if ($watch.Elapsed.TotalSeconds -gt $Seconds) { break }
            $asked++
            $got = @()
            try { $got = @(Resolve-DnsName -Name $a -Type PTR -DnsOnly -QuickTimeout -ErrorAction Stop | Where-Object { $_.NameHost }) } catch { $got = @() }   # no such record: no name
            if ($got.Count -gt 0) { $lines += ('{0}|{1}' -f $a, (([string]$got[0].NameHost).Trim().TrimEnd('.').ToLower() -replace '[|\r\n]', '')) }
        }
    } catch { $err = $_.Exception.Message }
    [pscustomobject]@{ Computer = $env:COMPUTERNAME; Lines = $lines; Asked = $asked; ReadError = $err }
}

function Read-HostNamesByServer {
    # Has listed servers ask THEIR DNS for the names of addresses (RemoteHostNamesScript): one WinRM call, each
    # server with the account it is asked with, read only.  Returns objects: Server; Names (address -> name: only
    # an address that was asked for, only what can be a host name); NotRead ('' or why).  The answer is of the
    # moment: it is not kept with the saved results.
    param([string[]]$ComputerName = @(), [string[]]$Addresses = @(), [int]$Seconds = 12)
    $servers = @(Get-UniqueNames $ComputerName)
    $wanted = @($Addresses | Where-Object { $_ -match '^\d{1,3}(\.\d{1,3}){3}$' })
    if ($servers.Count -eq 0 -or $wanted.Count -eq 0) { return @() }
    # this search's answers only: one from an earlier search must never stand in for a call that fails now
    if ($script:Results.ContainsKey('HostNames')) { foreach ($c in $servers) { $script:Results['HostNames'].Remove($c) } }
    $summary = { param($r) if ($r.ReadError) { 'its DNS could not be asked: ' + $r.ReadError } else { 'its DNS has a name for {0} of the {1} address(es) asked' -f @($r.Lines).Count, [int]$r.Asked } }
    $null = Invoke-Collector -Name 'HostNames' -ScriptBlock $script:RemoteHostNamesScript -ComputerName $servers -ArgumentList @(($wanted -join ';'), $Seconds) -TimeoutSec 60 -Summary $summary -NoRetry
    return @(foreach ($c in $servers) {
        $r = Get-CollectorResult -Name 'HostNames' -Server $c
        $why = ''; $names = @{}
        if (-not $r) { $why = 'no answer' } elseif (-not $r.Reachable) { $why = [string]$r.Error } elseif ($r.ReadError) { $why = [string]$r.ReadError }
        if (-not $why) {
            foreach ($line in @($r.Lines)) {
                $kv = @(([string]$line) -split '\|', 2)
                if ($kv.Count -eq 2 -and $wanted -contains $kv[0] -and -not $names.ContainsKey($kv[0]) -and (Test-LooksLikeHostname $kv[1]) -and $kv[1] -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { $names[$kv[0]] = $kv[1].ToLower() }
            }
        }
        [pscustomobject]@{ Server = [string]$c; Names = $names; NotRead = $why }
    })
}

function Get-HostNameServers {
    # One listed server of each domain outside the forest (-Others: Get-HostOtherDomains) to ask its own DNS: of the
    # servers of the domain that are asked over WinRM, one whose account can be used now - its password in this
    # window, not refused in it - and that answers: one that answered its last check first, else one that has a
    # Network reading.  A domain without such a server is not asked.  Returns objects: Server; Domain.
    param($Model, $Others = @())
    return @(foreach ($o in @($Others)) {
        $can = @(foreach ($s in @($o.Servers)) {
            $a = Get-ServerAccount -ComputerName $s
            if ($a.Need) { continue }
            $t = $null; if ($a.Key) { $t = Get-AccountTried -Key $a.Key }
            if ($t -and $t.State -eq 'refused') { continue }
            [string]$s
        })
        $pick = @(@($can | Where-Object { Test-ServerAnsweredLast -Name $_ }) + @($can | Where-Object { -not (Test-ServerAnsweredLast -Name $_) -and $Model -and $Model.Servers.Contains($_) }))
        if ($pick.Count -gt 0) { [pscustomobject]@{ Server = [string]$pick[0]; Domain = [string]$o.Domain } }
    })
}

function Update-HostNamesByServer {
    # The addresses the readings saw that the DNS of this computer has no name for, asked of the DNS of one listed
    # server of each domain outside the forest (Get-HostNameServers, Read-HostNamesByServer): the DNS of another
    # forest knows its own network, and this computer may not be able to ask it.  Find hosts only - a view never
    # asks a server.  A name found goes into $script:HostDiscovery.Names like one the DNS of this computer gave; of
    # two servers that name an address, the first has it.
    param($Model, $Others = @())
    $state = $script:HostDiscovery; $limits = $script:HostDiscoveryLimits
    if (-not $Model -or @($Others).Count -eq 0) { return }
    $open = @(Get-HostSeenAddresses -Model $Model | Select-Object -First $limits.Addresses | ForEach-Object { [string]$_.Address } | Where-Object { -not $state.Names[$_] })
    if ($open.Count -eq 0) { return }
    $ask = @(Get-HostNameServers -Model $Model -Others $Others)
    if ($ask.Count -eq 0) { return }
    $state.ServerAsked = $open.Count; $state.Through = @($ask | ForEach-Object { '{0} ({1})' -f $_.Server, $_.Domain })
    Write-PatchLog ("Find hosts: {0} address(es) the DNS of this computer has no name for - asking the DNS of {1}, over WinRM" -f $open.Count, (@($state.Through) -join ', ')) 'INFO'
    foreach ($r in @(Read-HostNamesByServer -ComputerName @($ask | ForEach-Object { $_.Server }) -Addresses $open -Seconds $limits.DnsSec)) {
        foreach ($a in @($r.Names.Keys)) { if (-not $state.Names[$a]) { $state.Names[[string]$a] = [string]$r.Names[$a]; $state.ByServer++ } }
    }
}

function Get-SeenAddressNames {
    # address -> name, for the addresses that no server SHOWN has.  A server of another list is known by its own
    # reading (the name its list has for it); any other address by what DNS gave (Update-HostAddressNames).
    $names = @{}
    $every = Get-HostsModel
    if ($every) { foreach ($k in @($every.Owner.Keys)) { $names[[string]$k] = [string]$every.Owner[$k] } }
    foreach ($k in @($script:HostDiscovery.Names.Keys)) { $n = [string]$script:HostDiscovery.Names[$k]; if ($n -and -not $names.ContainsKey($k)) { $names[[string]$k] = $n } }
    return $names
}

function Get-HostDiscoveryText {
    # One line on what the candidates rest on: when the directory was read and of which domains, or that it was not
    $d = $script:HostDiscovery
    if (-not $d.Read) { return 'directory not read' }
    $text = ('directory read {0}: {1} domain(s), {2} account(s)' -f $d.Read.ToString('yyyy-MM-dd HH:mm'), @($d.Domains).Count, @($d.Computers).Count)
    if ($d.Cut) { $text += ' (not all: the limit was reached)' }
    if ([int]$d.OnlineAsked -gt 0) { $text += ('; {0} of {1} asked are online{2}' -f @($d.Online.Values | Where-Object { $_.Ping -or $_.WinRM }).Count, [int]$d.OnlineAsked, $(if ($d.OnlineCut) { ' (not all were asked)' } else { '' })) }
    if (@($d.Problems).Count -gt 0) { $text += ('; not read: {0}' -f (@($d.Problems) -join '; ')) }
    return $text
}

# ---------------------------------------------------------------------
#  ONLINE OR NOT
# ---------------------------------------------------------------------
function Test-HostAddressesOnline {
    # Asks addresses whether a computer answers there: one ping each, and one connection to the WinRM port that is
    # closed as soon as it is open - no logon, nothing is read.  A batch at a time, every address of it at the same
    # moment, so a thousand hosts take a minute and not an hour; after -Seconds no further batch is started.
    # Returns address -> @{ Ping; WinRM }: an address that is not in the answer was not asked.
    param([string[]]$Addresses = @(), [int]$Port = 5985, [int]$TimeoutMs = 1500, [int]$Batch = 100, [int]$Seconds = 120)
    $out = @{}; $todo = @(); $known = @{}
    foreach ($a in @($Addresses)) {
        $ip = $null
        if (-not $a -or $known.ContainsKey([string]$a) -or -not [System.Net.IPAddress]::TryParse([string]$a, [ref]$ip)) { continue }
        if ($ip.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork) { continue }
        $known[[string]$a] = $true; $todo += [pscustomobject]@{ Address = [string]$a; Ip = $ip }
    }
    if ($Batch -lt 1) { $Batch = 1 }
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    for ($i = 0; $i -lt $todo.Count; $i += $Batch) {
        if ($watch.Elapsed.TotalSeconds -gt $Seconds) { break }
        $work = @(foreach ($t in @($todo | Select-Object -Skip $i -First $Batch)) {
            $w = @{ Address = $t.Address; Pinger = $null; PingTask = $null; Client = $null; ConnectTask = $null }
            try { $w.Pinger = New-Object System.Net.NetworkInformation.Ping; $w.PingTask = $w.Pinger.SendPingAsync($t.Ip, $TimeoutMs) } catch { $w.PingTask = $null }
            try { $w.Client = New-Object System.Net.Sockets.TcpClient; $w.ConnectTask = $w.Client.ConnectAsync($t.Ip, $Port) } catch { $w.ConnectTask = $null }
            $w
        })
        $tasks = @(foreach ($w in $work) { if ($w.PingTask) { $w.PingTask }; if ($w.ConnectTask) { $w.ConnectTask } })
        # a connection that is refused ends its task with an error: that is an answer too - no
        if ($tasks.Count -gt 0) { try { $null = [System.Threading.Tasks.Task]::WaitAll([System.Threading.Tasks.Task[]]$tasks, ($TimeoutMs + 500)) } catch { } }
        foreach ($w in $work) {
            $ping = $false; $winrm = $false
            try { if ($w.PingTask -and $w.PingTask.Status -eq 'RanToCompletion' -and $w.PingTask.Result.Status -eq 'Success') { $ping = $true } } catch { }
            try { if ($w.ConnectTask -and $w.ConnectTask.Status -eq 'RanToCompletion' -and $w.Client.Connected) { $winrm = $true } } catch { }
            try { if ($w.Client) { $w.Client.Close() } } catch { }
            try { if ($w.Pinger) { $w.Pinger.Dispose() } } catch { }
            $out[$w.Address] = @{ Ping = $ping; WinRM = $winrm }
        }
    }
    return $out
}

function Update-HostOnline {
    # Asks the hosts that are in no list whether they are online, and keeps the answers in $script:HostDiscovery
    # .Online: the key of the host -> @{ Address ('' = DNS has no address for the name); Ping; WinRM; Public }.  The
    # address is the one the readings saw, else the first one DNS has for the name that lies in a private range or
    # in a subnet of the fleet.  A public address is never asked: a name DNS gives nothing else for is kept with
    # Public set, and nothing is sent.  In the order of the view - servers first - and so many at most; a host that
    # was not looked at has no entry, and OnlineCut says that there are such.  OnlineAsked counts the hosts
    # something was sent to.
    param($Model)
    $state = $script:HostDiscovery; $limits = $script:HostDiscoveryLimits
    $state.Online = @{}; $state.OnlineAsked = 0; $state.OnlineCut = $false
    $candidates = @(Get-HostCandidates -Model $Model)
    if ($candidates.Count -gt $limits.Online) { $state.OnlineCut = $true; $candidates = @($candidates | Select-Object -First $limits.Online) }
    if ($candidates.Count -eq 0) { return }
    $addressOf = [ordered]@{}; $noAddress = 0; $public = 0
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    foreach ($c in $candidates) {
        $k = [string]$c.Key
        if (@($c.Addresses).Count -gt 0) { $addressOf[$k] = [string]@($c.Addresses)[0]; continue }
        if ($watch.Elapsed.TotalSeconds -gt $limits.OnlineSec) { $state.OnlineCut = $true; continue }
        $given = @(Resolve-HostNameAddresses -Name ([string]$c.Host))
        $inside = @($given | Where-Object { (Get-NetworksMapAddressKind -Model $Model -Address ([string]$_)).Kind -in 'fleet', 'private' })
        if ($inside.Count -gt 0) { $addressOf[$k] = [string]$inside[0] }
        elseif ($given.Count -gt 0) { $public++; $state.Online[$k] = @{ Address = [string]$given[0]; Ping = $false; WinRM = $false; Public = $true } }
        else { $noAddress++; $state.Online[$k] = @{ Address = ''; Ping = $false; WinRM = $false; Public = $false } }
    }
    $notAsked = @(); if ($noAddress -gt 0) { $notAsked += ('{0} without an address in DNS' -f $noAddress) }; if ($public -gt 0) { $notAsked += ('{0} with a public address' -f $public) }
    Write-PatchLog ("Find hosts: asking {0} host(s) that are in no list whether they are online - a ping, and a connection to port {1} that is closed at once{2}" -f $addressOf.Count, [int]$script:Config.WinRMPort, $(if ($notAsked.Count -gt 0) { '; not asked: ' + ($notAsked -join ', ') } else { '' })) 'INFO'
    if ($addressOf.Count -eq 0) { return }
    $answers = Test-HostAddressesOnline -Addresses @($addressOf.Values) -Port ([int]$script:Config.WinRMPort) -TimeoutMs $limits.OnlineMs -Batch $limits.OnlineBatch -Seconds $limits.OnlineSec
    foreach ($k in @($addressOf.Keys)) {
        $a = [string]$addressOf[$k]
        if ($answers.ContainsKey($a)) { $state.Online[$k] = @{ Address = $a; Ping = [bool]$answers[$a].Ping; WinRM = [bool]$answers[$a].WinRM; Public = $false }; $state.OnlineAsked++ }
        else { $state.OnlineCut = $true }
    }
}

function Get-HostOnlineText {
    # The Online column: what a host answered when Find hosts asked it.
    #   Yes: ping, WinRM      what answered - the ping, the WinRM port, or both
    #   No answer             DNS has an address for it, and neither answered: switched off, or a firewall on the way
    #   No address in DNS     DNS has no address for the name: nothing could be asked
    #   Not asked: public     DNS gives the name a public address and no other: nothing is sent to a public address
    #   Stale record          neither answered (or DNS has no address), AND the account has not logged on for more than
    #                         StaleDays: most likely the computer is gone and its account was left behind
    #   Not checked           Find hosts has not asked it
    param($Check = $null, $LastLogon = $null, [datetime]$Now = (Get-Date))
    if (-not $Check) { return 'Not checked' }
    $answered = @(); if ($Check.Ping) { $answered += 'ping' }; if ($Check.WinRM) { $answered += 'WinRM' }
    if ($answered.Count -gt 0) { return ('Yes: ' + ($answered -join ', ')) }
    if ($Check.Public) { return 'Not asked: public' }
    if ($LastLogon -and ($Now - [datetime]$LastLogon).TotalDays -gt [int]$script:HostDiscoveryLimits.StaleDays) { return 'Stale record' }
    if (-not $Check.Address) { return 'No address in DNS' }
    return 'No answer'
}

# ---------------------------------------------------------------------
#  THE CANDIDATES
# ---------------------------------------------------------------------
function Get-ListedHostNames {
    # Every name the group files hold, by its short name: label -> the names as written
    $map = @{}
    foreach ($g in @($script:Groups)) {
        foreach ($s in @($g.Servers)) {
            $label = Get-ServerLabel $s
            if (-not $map.ContainsKey($label)) { $map[$label] = @() }
            $map[$label] += [string]$s
        }
    }
    return $map
}

function Test-HostNameListed {
    # Is the host in a list?  Yes when a list has this very name, or its short name, or - the host known by its
    # short name only - any name that begins with it.  web01.a.example and web01.b.example are two hosts.
    param([string]$Name, [hashtable]$Listed)
    $label = Get-ServerLabel $Name
    if (-not $Listed.ContainsKey($label)) { return $false }
    if (-not $Name.Contains('.')) { return $true }
    foreach ($written in @($Listed[$label])) { if (-not $written.Contains('.') -or $written -ieq $Name) { return $true } }
    return $false
}

function Get-HostCandidates {
    # The hosts that are known and in no list: the computer accounts Find hosts read, then the addresses the
    # readings saw - each lined up with its account where DNS gave it a name, a row of its own where not.
    # Each: Key, Host, Kind, Os, LastLogon, Disabled, Where, Addresses, Servers (that saw it), Found, CanAdd
    param($Model = $null)
    $listed = Get-ListedHostNames
    $rows = [ordered]@{}
    foreach ($c in @($script:HostDiscovery.Computers)) {
        $key = ([string]$c.Host).ToLower()
        if (-not $key -or $rows.Contains($key) -or (Test-HostNameListed -Name $key -Listed $listed)) { continue }
        $rows[$key] = [pscustomobject]@{ Key = $key; Host = $key; Kind = [string]$c.Kind; Os = [string]$c.Os; LastLogon = $c.LastLogon; Disabled = $c.Disabled; Where = [string]$c.Where
            Addresses = @(); Servers = @(); Found = @('Directory'); CanAdd = (Test-LooksLikeHostname $key) }   # a name with an underscore is no host name for a list
    }
    foreach ($a in @(Get-HostSeenAddresses -Model $Model)) {
        if ($listed.ContainsKey($a.Address)) { continue }   # a list that names a server by its address
        $name = [string]$script:HostDiscovery.Names[$a.Address]
        $key = $a.Address
        if ($name) {
            if (Test-HostNameListed -Name $name -Listed $listed) { continue }   # a server of a list: its reading is missing, or does not have this address
            $key = $name
            if (-not $rows.Contains($key)) {
                # an account read under its short name only is the same host
                $short = Get-ServerLabel $name
                if ($rows.Contains($short)) { $key = $short }
            }
        }
        if (-not $rows.Contains($key)) {
            # a name DNS gave: what the host is, the directory says - once Find hosts has read it
            $rows[$key] = [pscustomobject]@{ Key = $key; Host = $key; Kind = $(if (-not $name) { 'Address without a name' } elseif ($script:HostDiscovery.Read) { 'Not in the directory' } else { 'Directory not read' }); Os = ''; LastLogon = $null; Disabled = $null; Where = ''
                Addresses = @(); Servers = @(); Found = @(); CanAdd = [bool]$name }
        }
        $row = $rows[$key]
        if ($row.Addresses -notcontains $a.Address) { $row.Addresses += $a.Address }
        foreach ($s in @($a.Servers)) { if ($row.Servers -notcontains $s) { $row.Servers += $s } }
        if ($row.Found -notcontains 'Readings') { $row.Found += 'Readings' }
    }
    $order = $script:HostKindOrder
    return @($rows.Values | Sort-Object @{ Expression = { $at = [array]::IndexOf($order, $_.Kind); if ($at -lt 0) { 99 } else { $at } } }, Host)
}

function Get-HostCandidateRows {
    # The candidates as the rows of the view and of the report.  Address: the addresses the readings saw, else the
    # one DNS gave for the name when Find hosts asked whether the host is online.  Addresses: those of the readings
    # alone - the connections under the view are looked up by them.
    param($Model = $null)
    return @(foreach ($c in @(Get-HostCandidates -Model $Model)) {
        $inDirectory = ($c.Found -contains 'Directory')
        $check = $null; if ($script:HostDiscovery.Online -and $script:HostDiscovery.Online.ContainsKey([string]$c.Key)) { $check = $script:HostDiscovery.Online[[string]$c.Key] }
        [pscustomobject]@{
            Host = $c.Host; Online = (Get-HostOnlineText -Check $check -LastLogon $c.LastLogon); Kind = $c.Kind; 'Operating system' = $c.Os
            'Last logon' = $(if ($c.LastLogon) { $c.LastLogon.ToString('yyyy-MM-dd') } elseif ($inDirectory) { 'never' } else { '' })
            Account = $(if (-not $inDirectory) { '' } elseif ($c.Disabled) { 'disabled' } else { 'enabled' })
            Where = $c.Where; Address = $(if (@($c.Addresses).Count -gt 0) { @($c.Addresses) -join ', ' } elseif ($check -and $check.Address) { [string]$check.Address } else { '' })
            'Seen by' = $(if (@($c.Servers).Count -gt 0) { '{0} server(s)' -f @($c.Servers).Count } else { '' })
            'Found in' = (@($c.Found) -join ', '); Key = $c.Key; CanAdd = $c.CanAdd; Addresses = @($c.Addresses)
        }
    })
}

function Get-HostConnectionRows {
    # The connections the readings saw with a candidate: the rows of the lower table of the view
    param($Model, [string[]]$Addresses = @())
    if (-not $Model -or @($Addresses).Count -eq 0) { return @() }
    return @(foreach ($o in @($Model.Outside | Where-Object { $Addresses -contains $_.Address })) {
        [pscustomobject]@{ Server = $o.Server; Direction = $(if ($o.Dir -eq 'out') { 'Egress' } else { 'Ingress' }); Address = $o.Address; Port = $o.Port; Service = $o.Service
            Program = (Get-ProgramSoftware -Model $Model -Server $o.Server -Program $o.Program); Readings = $o.Times; 'First seen' = $o.First; 'Last seen' = $o.Last }
    })
}

# ---------------------------------------------------------------------
#  THE PAGE OF ONE HOST (double-click)
# ---------------------------------------------------------------------
function Get-HostAddressPlace {
    # Where an address lies, in words: in which subnet of listed servers, else in which /24 of a private range (or of
    # a range the Settings tab names as used inside), else that it is a public address
    param($Model, [string]$Address)
    if (-not $Model) { return '' }
    $k = Get-NetworksMapAddressKind -Model $Model -Address $Address
    switch ([string]$k.Kind) {
        'fleet'   { return ('in {0}, a subnet of listed servers' -f $k.Net) }
        'private' { return ('in {0}, where no listed server is' -f $k.Net) }
        'public'  { return 'a public address' }
        'v6'      { return 'an IPv6 address' }
    }
    return ''
}

function Get-HostPortRows {
    # What the readings saw of a host, by port: first the ports listed servers call it on, then the ports of listed
    # servers that it calls - each with the servers at the other end, in how many readings, first and last seen
    param($Model, [string[]]$Addresses = @())
    if (-not $Model -or @($Addresses).Count -eq 0) { return @() }
    $by = [ordered]@{}
    foreach ($o in @($Model.Outside | Where-Object { $Addresses -contains $_.Address } | Sort-Object @{ Expression = { if ($_.Dir -eq 'out') { 0 } else { 1 } } }, @{ Expression = { [int]$_.Port } })) {
        $key = [string]$o.Dir + '|' + [int]$o.Port
        if (-not $by.Contains($key)) { $by[$key] = @{ Dir = [string]$o.Dir; Port = [int]$o.Port; Service = [string]$o.Service; Servers = @(); Times = 0; First = [string]$o.First; Last = [string]$o.Last } }
        $x = $by[$key]
        if ($x.Servers -notcontains $o.Server) { $x.Servers += $o.Server }
        if ([int]$o.Times -gt $x.Times) { $x.Times = [int]$o.Times }
        if ([string]::CompareOrdinal([string]$o.First, $x.First) -lt 0) { $x.First = [string]$o.First }
        if ([string]::CompareOrdinal([string]$o.Last, $x.Last) -gt 0) { $x.Last = [string]$o.Last }
    }
    return @(foreach ($x in $by.Values) {
        [pscustomobject]@{
            What = $(if ($x.Dir -eq 'out') { 'Listed servers call it' } else { 'It calls listed servers' }); Port = $x.Port; Service = $x.Service; Servers = @($x.Servers).Count
            Which = (Format-NameList -Names @($x.Servers | ForEach-Object { Get-ShortServerName ([string]$_) }) -Max 8); Readings = $x.Times; 'First seen' = $x.First; 'Last seen' = $x.Last
        }
    })
}

function Get-HostDetailsHtml {
    # The page of one host that is in no list: what the directory, DNS and the readings know of it - what it is, its
    # addresses and where they lie, whether it answered, which listed servers saw it and on which ports, and what
    # Find portals... offers for it.  -Key: its key among the candidates (Get-HostCandidates).  Nothing is asked
    # here: the page shows what Find hosts and the Network checks have read.
    param([string]$Key)
    $model = Get-HostsModel
    $c = $null; foreach ($x in @(Get-HostCandidates -Model $model)) { if ([string]$x.Key -eq $Key) { $c = $x; break } }
    if (-not $c) { return (New-DetailsHtml -Title "Host: $Key" -Console 'Networks' -Subtitle 'no longer among the hosts that are in no list') }
    $found = $script:HostDiscovery
    $check = $null; if ($found.Online -and $found.Online.ContainsKey([string]$c.Key)) { $check = $found.Online[[string]$c.Key] }
    $inDirectory = (@($c.Found) -contains 'Directory')
    $seen = @($c.Addresses | ForEach-Object { [string]$_ })
    $known = New-Object System.Collections.Generic.List[object]
    $say = { param([string]$Fact, [string]$Value) if ($Value) { $known.Add([pscustomobject]@{ Fact = $Fact; Value = $Value }) } }
    & $say 'Name' ([string]$c.Host)
    & $say 'Kind' ([string]$c.Kind)
    & $say 'Operating system' ([string]$c.Os)
    if ($inDirectory) {
        & $say 'In the directory' ([string]$c.Where)
        & $say 'Computer account' $(if ($c.Disabled) { 'disabled' } else { 'enabled' })
        $logon = 'never'
        if ($c.LastLogon) { $logon = ('{0} - {1} day(s) ago, as the directory replicates it' -f $c.LastLogon.ToString('yyyy-MM-dd'), [int][math]::Floor(((Get-Date) - [datetime]$c.LastLogon).TotalDays)) }
        & $say 'Last logon' $logon
    }
    elseif (-not $found.Read) { & $say 'In the directory' 'not known: the directory has not been read in this window (Find hosts...)' }
    elseif ($c.Kind -eq 'Address without a name') { & $say 'In the directory' 'not known: DNS has no name for the address, so no computer account can be lined up with it' }
    else { & $say 'In the directory' 'no computer account by this name in the domains read' }
    foreach ($a in $seen) { & $say 'Address the readings saw' ((@($a, (Get-HostAddressPlace -Model $model -Address $a)) | Where-Object { $_ }) -join ' - ') }
    $online = Get-HostOnlineText -Check $check -LastLogon $c.LastLogon
    if (-not $check) { $online = 'Not checked: Find hosts has not asked it' }
    else {
        if (-not $check.Address) { & $say 'Address in DNS' 'none: DNS has no address for the name' }
        elseif ($seen -notcontains [string]$check.Address) { & $say 'Address in DNS' ((@([string]$check.Address, (Get-HostAddressPlace -Model $model -Address ([string]$check.Address))) | Where-Object { $_ }) -join ' - ') }
        if ($check.Address -and -not $check.Public) { $online += (' - asked at {0}: ping {1}, WinRM port {2} {3}' -f $check.Address, $(if ($check.Ping) { 'answered' } else { 'not answered' }), [int]$script:Config.WinRMPort, $(if ($check.WinRM) { 'open' } else { 'not open' })) }
    }
    & $say 'Online' $online
    $by = @($c.Servers)
    & $say 'Seen by' $(if ($by.Count -gt 0) { '{0} listed server(s): {1}' -f $by.Count, (Format-NameList -Names @($by | ForEach-Object { Get-ShortServerName ([string]$_) }) -Max 12) } else { 'no listed server was seen connected to it' })
    & $say 'Found in' (@($c.Found) -join ', ')
    $can = 'yes'
    if (-not $c.CanAdd) { $can = $(if ($c.Kind -eq 'Address without a name') { 'no - an address needs a name in DNS first' } else { 'no - a server list takes host names: letters, digits, dots and dashes' }) }
    & $say 'Can be added to a list' $can
    $first = 'not known'; if ($seen.Count -gt 0) { $first = $seen -join ', ' } elseif ($check -and $check.Address) { $first = [string]$check.Address }
    $facts = @(@('Kind', [string]$c.Kind), @('Address', $first), @('Online', (Get-HostOnlineText -Check $check -LastLogon $c.LastLogon)), @('Found in', (@($c.Found) -join ', ')), @('Directory', $(if ($found.Read) { 'read ' + $found.Read.ToString('yyyy-MM-dd HH:mm') } else { 'not read' })))
    $sections = @(@{ Heading = 'What is known of it'; Rows = $known.ToArray(); Columns = @('Fact', 'Value'); Widths = @{ Fact = '22%'; Value = '78%' }
                     Note = 'From the directory and DNS as Find hosts read them in this window, and from the saved network readings of the listed servers.' })
    if ($seen.Count -gt 0) {
        $sections += @{ Heading = 'What the readings saw, by port'; Rows = @(Get-HostPortRows -Model $model -Addresses $seen); Columns = @('What', 'Port', 'Service', 'Servers', 'Which', 'Readings', 'First seen', 'Last seen')
                        Note = 'The connections listed servers had open with this host while their network was checked. One check is one moment: a port that was never in use during a check is not here.' }
        $sections += @{ Heading = 'Connections the readings saw'; Rows = @(Get-HostConnectionRows -Model $model -Addresses $seen); Columns = @('Server', 'Direction', 'Address', 'Port', 'Service', 'Program', 'Readings', 'First seen', 'Last seen')
                        Note = 'Ingress: the host called the server. Egress: the server called the host.' }
    }
    # what the Shared Links tab offers for this host as a portal, where that tab is loaded and has an offer
    if (Get-Command Find-NetworkPortals -ErrorAction SilentlyContinue) {
        $offers = @()
        try { $offers = @(Find-NetworkPortals -Model $model | Where-Object { [string]$_.Server -eq [string]$c.Host }) } catch { $offers = @() }
        if ($offers.Count -gt 0) {
            $sections += @{ Heading = 'Offered as a portal'; Rows = @($offers | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Address = $_.Url; Category = $_.Category; Found = $_.Found; Link = $(if ($_.Saved) { 'a link already' } else { 'not yet' }) } }); Columns = @('Name', 'Address', 'Category', 'Found', 'Link')
                            Note = 'What Find portals... on the Shared Links tab offers for this host.' }
        }
    }
    return (New-DetailsHtml -Title ('Host: ' + [string]$c.Host) -Subtitle 'in no server list - what the directory, DNS and the network readings know of it' -Console 'Networks' -Facts $facts -Sections $sections)
}

function Show-HostDetails {
    # The page of a host that is in no list, in the details window.  -Owner: the window it opens over - the map,
    # when a click on the map asked for it.
    param([string]$Key, $Owner = $null)
    if (-not $Key) { return }
    Show-DetailsWindow -Title ('Host: ' + $Key) -Html (Get-HostDetailsHtml -Key $Key) -Owner $Owner
}

# ---------------------------------------------------------------------
#  INTO A GROUP FILE
# ---------------------------------------------------------------------
function Get-GroupFileNameProblem {
    # Why a name cannot be the name of a new group ('' = it can).  The group is the file <name>.txt in the toolkit
    # folder, so the name has to be a file name, not the name of a manual, and not a group that is there.
    param([string]$Name)
    $n = ([string]$Name).Trim()
    if (-not $n) { return 'Give the new group a name.' }
    if ($n -notmatch '^[A-Za-z0-9]([A-Za-z0-9 _\-\.]{0,58}[A-Za-z0-9])?$') { return 'A group name is letters, digits, spaces, dashes, dots and underscores - 60 at most, a letter or a digit first and last.' }
    if ($n -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)') { return ("'{0}' cannot be the name of a file." -f $n) }
    if (-not (Test-GroupFileName -Name ($n + '.txt'))) { return ("'{0}' is the name of a manual, not of a group." -f $n) }
    if (@($script:Groups | Where-Object { $_.Name -ieq $n }).Count -gt 0 -or (Test-Path -LiteralPath (Join-Path $script:RootFolder ($n + '.txt')))) { return ("There is a group '{0}' already: choose it under Existing group." -f $n) }
    return ''
}

function Add-HostsToGroup {
    # Adds host names to a server list: the file of a group that is there (-Group), or a new file <name>.txt in the
    # toolkit folder (-NewGroup).  One name per line, at the end of the file; a file that is there keeps its encoding,
    # its line ends and every line it has.  A name the file has already - under either spelling - is left out.
    # Returns @{ Group; File; Added; Skipped; Created }.  The group files are not read again here.
    param([string[]]$Names, [string]$Group = '', [string]$NewGroup = '')
    if ($script:SpokeMode) { throw 'a spoke has one server, this computer: it has no group files to add to' }
    $wanted = @(Get-UniqueNames $Names)
    $bad = @($wanted | Where-Object { -not (Test-LooksLikeHostname $_) -or $_ -match '^\d{1,3}(\.\d{1,3}){3}$' })
    if ($bad.Count -gt 0) { throw ('not a host name: {0}' -f ($bad -join ', ')) }
    if ($wanted.Count -eq 0) { throw 'no host name to add' }
    if ($NewGroup) {
        $new = $NewGroup.Trim()
        $problem = Get-GroupFileNameProblem -Name $new
        if ($problem) { throw $problem }
        $file = Join-Path $script:RootFolder ($new + '.txt')
        [System.IO.File]::WriteAllLines($file, [string[]]$wanted, (New-Object System.Text.UTF8Encoding $false))
        Write-PatchLog ("Group '{0}' created by {1} from the Networks console: {2} host(s) in {3}: {4}" -f $new, (Get-OperatorIdentity), $wanted.Count, (Split-Path $file -Leaf), ($wanted -join ', ')) 'OK'
        return @{ Group = $new; File = $file; Added = $wanted; Skipped = @(); Created = $true }
    }
    $g = @($script:Groups | Where-Object { $_.Name -eq $Group })[0]
    if (-not $g -or -not $g.File) { throw ("there is no group '{0}'" -f $Group) }
    $have = @{}; foreach ($s in @($g.Servers)) { $label = Get-ServerLabel $s; if (-not $have.ContainsKey($label)) { $have[$label] = @() }; $have[$label] += [string]$s }
    $add = @($wanted | Where-Object { -not (Test-HostNameListed -Name $_ -Listed $have) })
    $skipped = @($wanted | Where-Object { $add -notcontains $_ })
    if ($add.Count -gt 0) {
        $enc = Get-TextFileEncoding -Path $g.File
        $text = [System.IO.File]::ReadAllText($g.File, $enc)
        $nl = "`r`n"; if ($text.Contains("`n") -and -not $text.Contains("`r`n")) { $nl = "`n" }
        $lead = ''; if ($text.Length -gt 0 -and -not $text.EndsWith("`n")) { $lead = $nl }
        [System.IO.File]::AppendAllText($g.File, ($lead + ($add -join $nl) + $nl), $enc)
    }
    Write-PatchLog ("Group '{0}': {1} host(s) added by {2} from the Networks console to {3}: {4}{5}" -f $g.Name, $add.Count, (Get-OperatorIdentity), (Split-Path $g.File -Leaf), $(if ($add.Count -gt 0) { $add -join ', ' } else { 'none' }), $(if ($skipped.Count -gt 0) { '; in the list already: ' + ($skipped -join ', ') } else { '' })) 'OK'
    return @{ Group = $g.Name; File = $g.File; Added = $add; Skipped = $skipped; Created = $false }
}

function New-HostGroupForm {
    # The window that asks where the ticked hosts go: a group that is there, or a new one.  Returns @{ Form; List;
    # Existing; Combo; New; Name; Message }; the form refuses OK while no group is chosen or the new name cannot be
    # used, and says why.
    param([string[]]$Names = @(), [string[]]$Groups = @())
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Add to a group'
    $dlg.Size = New-Object System.Drawing.Size(520, 470); $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $l1 = New-Object System.Windows.Forms.Label; $l1.Text = ('{0} host(s) to add:' -f @($Names).Count); $l1.Location = New-Object System.Drawing.Point(16, 14); $l1.AutoSize = $true
    $list = New-Object System.Windows.Forms.ListBox; $list.Location = New-Object System.Drawing.Point(16, 36); $list.Size = New-Object System.Drawing.Size(472, 200); $list.SelectionMode = 'None'; $list.IntegralHeight = $false
    foreach ($n in @($Names)) { [void]$list.Items.Add([string]$n) }
    $existing = New-Object System.Windows.Forms.RadioButton; $existing.Text = 'Existing group:'; $existing.Location = New-Object System.Drawing.Point(16, 252); $existing.AutoSize = $true
    $combo = New-Object System.Windows.Forms.ComboBox; $combo.Location = New-Object System.Drawing.Point(140, 250); $combo.Width = 348; $combo.DropDownStyle = 'DropDownList'
    foreach ($g in @($Groups)) { [void]$combo.Items.Add([string]$g) }
    $new = New-Object System.Windows.Forms.RadioButton; $new.Text = 'New group:'; $new.Location = New-Object System.Drawing.Point(16, 288); $new.AutoSize = $true
    $name = New-Object System.Windows.Forms.TextBox; $name.Location = New-Object System.Drawing.Point(140, 286); $name.Width = 300; $name.MaxLength = 60
    $ext = New-Object System.Windows.Forms.Label; $ext.Text = '.txt'; $ext.Location = New-Object System.Drawing.Point(444, 289); $ext.AutoSize = $true; $ext.ForeColor = 'DimGray'
    $msg = New-Object System.Windows.Forms.Label; $msg.Location = New-Object System.Drawing.Point(16, 324); $msg.Size = New-Object System.Drawing.Size(472, 36); $msg.ForeColor = 'DarkRed'
    $dlg.Controls.AddRange(@($l1, $list, $existing, $combo, $new, $name, $ext, $msg))
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'OK'; Result = 'OK'; Width = 90; Colour = 'LightGreen' }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $dlg.AcceptButton = $bar.Buttons[0]; $dlg.CancelButton = $bar.Buttons[1]
    $state = @{ Form = $dlg; List = $list; Existing = $existing; Combo = $combo; New = $new; Name = $name; Message = $msg }
    $dlg.Tag = $state
    $pick = {
        $st = $this.FindForm().Tag
        $st.Combo.Enabled = $st.Existing.Checked; $st.Name.Enabled = $st.New.Checked; $st.Message.Text = ''
    }
    $existing.Add_CheckedChanged($pick); $new.Add_CheckedChanged($pick)
    if ($combo.Items.Count -gt 0) { $combo.SelectedIndex = 0; $existing.Checked = $true; $name.Enabled = $false; $dlg.ActiveControl = $combo }
    else { $existing.Enabled = $false; $combo.Enabled = $false; $new.Checked = $true; $dlg.ActiveControl = $name }
    $dlg.Add_FormClosing({
        if ($this.DialogResult -ne 'OK') { return }
        $st = $this.Tag; $problem = ''
        if ($st.New.Checked) { $problem = Get-GroupFileNameProblem -Name $st.Name.Text }
        elseif (-not [string]$st.Combo.SelectedItem) { $problem = 'Choose a group.' }
        if ($problem) { $st.Message.Text = $problem; $_.Cancel = $true }
    })
    return $state
}

function Show-HostGroupDialog {
    # Returns @{ Group; NewGroup } - one of the two is set - or $null when the window was cancelled
    param([string[]]$Names)
    $st = New-HostGroupForm -Names $Names -Groups @($script:Groups | Where-Object { $_.File } | ForEach-Object { $_.Name })
    try {
        if ($st.Form.ShowDialog($script:Gui['Form']) -ne 'OK') { return $null }
        if ($st.New.Checked) { return @{ Group = ''; NewGroup = $st.Name.Text.Trim() } }
        return @{ Group = [string]$st.Combo.SelectedItem; NewGroup = '' }
    } finally { $st.Form.Dispose() }
}

# ---------------------------------------------------------------------
#  THE WINDOW OF FIND HOSTS
# ---------------------------------------------------------------------
function Get-HostFindText {
    # What the window of Find hosts says before anything is asked: the steps of the search in their order, the tick
    # for the one step that sends something to the hosts, and what in the server lists helps the search find more.
    # Help has the lines of what helps (Helps).
    $limits = $script:HostDiscoveryLimits
    return @{
        Steps = @(
            ('The directory. The computer accounts of every domain of the forest this computer is in are read by LDAP, as you ({0}) - {1} at most. A domain outside the forest - one a listed server is in, or an account is assigned to - is read with that account (Accounts...). Nothing in the directory is changed.' -f (Get-OperatorIdentity), ([int]$limits.Computers).ToString('N0', [System.Globalization.CultureInfo]::InvariantCulture)),
            'The readings. From the saved Network checks come the addresses that were in a connection with a listed server and that no listed server has - those in a private range, in a range the Settings tab names as used inside, or in a subnet of the fleet.',
            'DNS. It is asked for the name of each such address and, where it has none, for the address of the names that are known: a host without a reverse record is found under its name. An address still without a name is asked of the DNS of one listed server of each domain outside the forest, over WinRM.',
            'The lists. A host that a server list names already is left out. What is left are the hosts not in a list.',
            ('Online or not. Each host that is left is sent one ping, and one connection to its WinRM port ({0}) that is closed as soon as it is open - no logon. A public address is never asked, unless the Settings tab names its range as used inside. A host that does not answer, and whose account has not logged on for {1} days, is a stale record.' -f [int]$script:Config.WinRMPort, [int]$limits.StaleDays))
        Tick = 'Ask each host found whether it is online (step 5)'
        Helps = @(
            'Run Check network on the listed servers first, and again at another time of day: an address is found through a connection a listed server had open while it was checked.',
            'List the servers that many others talk to - domain controllers, name, file, monitoring, backup and management servers. Their connections lead to the most hosts.',
            'List at least one server of each subnet and of each application: a subnet whose hosts talk to no listed server is not in the readings, and a host in a public address range is asked whether it is online only when a listed server is in its subnet - or when the Settings tab (Networks) names the range as used inside.',
            'For the hosts of a domain outside the forest of this computer, list one of its servers and give it an account of that domain (Accounts...): the directory of the domain is read with that account, and the server asks its own DNS for the names.',
            'A host outside the directory - an appliance, a Linux server, a workgroup computer - is found through the readings only. A reverse record in DNS gives it its name.')
    }
}

function New-HostFindForm {
    # The window Find hosts opens first: what the search is about to do, step by step, a tick for the one step that
    # sends something to the hosts, and what in the server lists helps it find more.  Nothing is asked before OK.
    # Returns @{ Form; Online (the tick); Steps; Helps (their labels) }.
    $said = Get-HostFindText
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Find hosts'
    $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $bold = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
    $left = 18; $room = 620; $y = 16
    $dlg.ClientSize = New-Object System.Drawing.Size(($left + 24 + $room + $left), 400)
    $items = @(@{ Kind = 'Head'; Said = 'What Find hosts does' })
    $number = 0; foreach ($s in @($said.Steps)) { $number++; $items += @{ Kind = 'Step'; Mark = ('{0}.' -f $number); Said = [string]$s } }
    $items += @{ Kind = 'Tick'; Said = [string]$said.Tick }
    $items += @{ Kind = 'Head'; Said = 'What in the server lists helps it find more' }
    foreach ($s in @($said.Helps)) { $items += @{ Kind = 'Help'; Mark = '-'; Said = [string]$s } }
    $steps = @(); $helps = @(); $tick = $null
    foreach ($it in $items) {
        if ($it.Kind -eq 'Head') {
            if ($y -gt 16) { $y += 12 }
            $h = New-Object System.Windows.Forms.Label; $h.Text = $it.Said; $h.Font = $bold; $h.AutoSize = $true; $h.Location = New-Object System.Drawing.Point($left, $y)
            $dlg.Controls.Add($h); $y += 28; continue
        }
        if ($it.Kind -eq 'Tick') {
            $tick = New-Object System.Windows.Forms.CheckBox; $tick.Text = $it.Said; $tick.Checked = $true; $tick.AutoSize = $true; $tick.Location = New-Object System.Drawing.Point(($left + 24), ($y + 2))
            $dlg.Controls.Add($tick); $y += 30; continue
        }
        $m = New-Object System.Windows.Forms.Label; $m.Text = $it.Mark; $m.Font = $dlg.Font; $m.AutoSize = $true; $m.Location = New-Object System.Drawing.Point($left, $y)
        $l = New-Object System.Windows.Forms.Label; $l.Text = $it.Said; $l.Font = $dlg.Font; $l.AutoSize = $false
        $high = $l.GetPreferredSize((New-Object System.Drawing.Size($room, 0))).Height
        $l.Location = New-Object System.Drawing.Point(($left + 24), $y); $l.Size = New-Object System.Drawing.Size($room, $high)
        $dlg.Controls.AddRange(@($m, $l)); $y += $high + 6
        if ($it.Kind -eq 'Step') { $steps += $l } else { $helps += $l }
    }
    $dlg.ClientSize = New-Object System.Drawing.Size($dlg.ClientSize.Width, ($y + 8 + 44))
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'OK'; Result = 'OK'; Width = 90; Colour = 'LightSkyBlue' }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $dlg.AcceptButton = $bar.Buttons[0]; $dlg.CancelButton = $bar.Buttons[1]
    $state = @{ Form = $dlg; Online = $tick; Steps = $steps; Helps = $helps }
    $dlg.Tag = $state
    return $state
}

function Show-HostFindDialog {
    # Returns @{ Online } - whether the hosts are to be asked - when OK was pressed, $null when the window was cancelled
    $st = New-HostFindForm
    try {
        if ($st.Form.ShowDialog($script:Gui['Form']) -ne 'OK') { return $null }
        return @{ Online = [bool]$st.Online.Checked }
    } finally { $st.Form.Dispose() }
}

# ---------------------------------------------------------------------
#  THE VIEW'S BUTTONS
# ---------------------------------------------------------------------
function Update-NetworksHostCount {
    # The line beside the heading of the view: how many hosts, how many ticked, what they rest on
    $g = $script:Gui['NetworksHostGrid']; if (-not $g -or (Get-NetworksView).Key -ne 'Hosts') { return }
    Set-NetworksHeading -Head $script:Gui['NetworksHead'] -Title ([string]$script:NetworksViews['Hosts'].Heading) -Info ('{0} host(s), {1} ticked - {2}' -f $g.Items.Count, $g.CheckedItems.Count, (Get-HostDiscoveryText))
}

function Invoke-NetworksHostAction {
    # Find hosts...: its window says what is about to be done; after OK the directory and DNS are asked, and - with
    # the tick of the window - the hosts found.  Add to a group (ticked): the ticked hosts go into a group file, the
    # lists are read again, and every console has the group.
    param([ValidateSet('Find', 'Add')][string]$What)
    if ($What -eq 'Find') {
        $go = Show-HostFindDialog
        if (-not $go) { return }
        $found = Find-NetworkHosts -Model (Get-HostsModel) -Online:([bool]$go.Online)
        if (@($found.Problems).Count -gt 0) { Show-GuiNotice ("Not everything was read:`n`n" + (@($found.Problems) -join "`n")) }
        return
    }
    $grid = $script:Gui['NetworksHostGrid']; if (-not $grid) { return }
    $ticked = @(foreach ($it in $grid.Items) { if ($it.Checked) { $it.Tag } })
    if ($ticked.Count -eq 0) { Show-GuiNotice 'Tick the hosts to add first.'; return }
    $names = @($ticked | Where-Object { $_.CanAdd } | ForEach-Object { [string]$_.Host })
    if ($names.Count -eq 0) { Show-GuiNotice 'None of the ticked rows can be added. A server list takes host names - letters, digits, dots and dashes: an address needs a name in DNS first.'; return }
    if ($script:SpokeMode) { Show-GuiNotice 'A spoke has one server, this computer: it has no group files to add to.'; return }
    $pick = Show-HostGroupDialog -Names $names
    if (-not $pick) { return }
    $done = Add-HostsToGroup -Names $names -Group $pick.Group -NewGroup $pick.NewGroup
    Set-GridChecks -Grid $grid -Checked $false
    Initialize-ToolkitData   # the lists are read again: every console has the group, and the hosts are candidates no longer
    $said = Get-HostAddNoticeText -Done $done -NotAdded @($ticked | Where-Object { -not $_.CanAdd } | ForEach-Object { [string]$_.Host })
    if ($said) { $null = Show-PatcherMessage -Text $said -Icon 'Information' }
}

function Get-HostAddNoticeText {
    # What is said after Add to a group (ticked) when not every ticked row went in: what was added, then by name
    # what was not, and why.  '' when every ticked row was added - the log has the line, the list has the hosts.
    param($Done, [string[]]$NotAdded = @())
    $skipped = @($Done.Skipped | Where-Object { $_ }); $refused = @($NotAdded | Where-Object { $_ }); $added = @($Done.Added | Where-Object { $_ })
    if ($skipped.Count -eq 0 -and $refused.Count -eq 0) { return '' }
    $list = { param([string[]]$Items) if ($Items.Count -le 12) { $Items -join ', ' } else { '{0} and {1} more' -f (@($Items | Select-Object -First 12) -join ', '), ($Items.Count - 12) } }
    $said = @()
    if ($added.Count -eq 0) { $said += ("Nothing was added to '{0}'." -f $Done.Group) }
    elseif ($Done.Created) { $said += ("Group '{0}' created with: {1}." -f $Done.Group, (& $list $added)) }
    else { $said += ("Added to '{0}': {1}." -f $Done.Group, (& $list $added)) }
    if ($refused.Count -gt 0) { $said += ('Not added - a server list takes host names (letters, digits, dots and dashes): {0}.' -f (& $list $refused)) }
    if ($skipped.Count -gt 0) { $said += ('In the list already, left as they are: {0}.' -f (& $list $skipped)) }
    return ($said -join "`n`n")
}
