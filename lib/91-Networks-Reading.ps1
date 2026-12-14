# =====================================================================
#  91-Networks-Reading.ps1  -  THE NETWORK COLLECTOR AND WHAT IS MADE OF IT
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  The Network collector reads, on each server and read-only: the adapters and their addresses, the IPv4 routes,
#  what listens on which port, the connections that are open at that moment, the program behind each of them (its
#  product, its services, its account), the web addresses HTTP.sys answers, the sites of the web server, the folders
#  the server shares, and the Windows Firewall as it is in force (profiles, and the rules that can apply to a port
#  that listens).
#  Nothing is sent between the servers and nothing stays running on them: one reading per check.  The connections
#  of every reading are added up in the saved results (Merge-NetworkSeen), so a link that is open only now and
#  then is there after a few checks.
#  From the readings of the servers shown the model is built here (Get-NetworksModel): which address is which
#  server, the subnets and who is in them, the connections between servers of the fleet - and from them which
#  subnets call which - and to addresses outside it, and for a listening port the firewall rules that apply to
#  it.  The Networks console (90-Console-Networks.ps1) shows it; the applications are in
#  92-Networks-Applications.ps1.
# ---------------------------------------------------------------------
#  REVIEW RECORD  -  91-Networks-Reading.ps1
#  New in version 2.5.  The script that runs on a server reads; it changes nothing there, leaves nothing running
#  and sends nothing from that server to another.
#  Full code review of version 2.5, 2026-12-11 (CR22, see CODE-REVIEW.md).  Changed here: CR22-05 an adapter whose
#  mask was not read, or is wider than /8, names no subnet of the fleet; CR22-09 the ports of the System process
#  carry its account; CR22-10 a web site that names no application pool carries the one of the defaults.
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : __________CF____________________   Date : ____________15-12-2026_____________
#  Verdict    : [X] Approved   [ ] Approved with comments   [ ] Changes required
#  Comments   :
#    -
# =====================================================================

# ---------------------------------------------------------------------
#  NETWORK collector - RUNS ON THE SERVER.  Lists are text lines with | between the fields:
#    Adapters     interface index|name|description|MAC|DHCP or static|address/prefix,...|gateways|DNS servers|DNS suffix
#    Routes       destination/prefix|next hop (0.0.0.0 = on the link)|interface index|metric|persistent or ''
#    Listeners    TCP or UDP|port|process id|any, or the addresses it is bound to
#    Connections  in or out|process id|port (in: the local port; out: the remote port)|remote address, or local|how many
#                 (in|process id|port|others:<addresses>|<connections> = the callers past the limit, as one row)
#    Processes    process id|name|path|company|product|description|version|service=display name,...|account|IIS pool
#    HttpUrls     address HTTP.sys answers|process ids of its request queue
#    Sites        site|id|protocol binding,...|application pool|folder|applications|starts by itself
#    Shares       share|folder|description - the shared folders; the administrative shares of Windows (C$, ADMIN$),
#                 printers and pipes are not kept
#    FwProfiles   profile|enabled|inbound default|outbound default|local rules apply
#    FwActive     adapter|interface index|network category (the profile in force there)
#    FwRules      name|group|direction|action|profiles|protocol|local ports|remote ports|local addresses|
#                 remote addresses|program|service|authentication|where the rule comes from
#  Of the rules in force only those are sent that can say something about a port that listens here: every rule
#  that blocks; every inbound rule for TCP, UDP or any protocol whose ports are "any", a keyword (RPC ...), a port
#  that listens or a range with one in it; and, where a profile blocks outgoing traffic by default, the outbound
#  rules.  A rule for one packaged app is never sent.  FwEnabledRules is how many are in force, FwRulesOther how
#  many were left out as saying nothing here, FwRulesCut how many more were over the limit.
# ---------------------------------------------------------------------
$script:RemoteNetworkScript = {
    param([int]$MaxRules = 600, [int]$MaxPeers = 300, [int]$MaxShares = 500)
    $ErrorActionPreference = 'Continue'
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $errors = New-Object System.Collections.Generic.List[string]
    function Get-Why($e) { $x = $e.Exception; while ($x.InnerException) { $x = $x.InnerException }; return (([string]$x.Message) -replace '\s+', ' ').Trim() }
    function Get-Field($v) { if ($v -is [array]) { $v = ($v -join ',') }; return (([string]$v) -replace '[|\r\n]+', ' ').Trim() }
    function Get-Prefix([string]$mask) { $n = 0; foreach ($o in ($mask -split '\.')) { $b = 0; if ([int]::TryParse($o, [ref]$b)) { while ($b -gt 0) { $n += ($b -band 1); $b = $b -shr 1 } } }; return $n }
    function Get-Address([string]$a) { $a = ($a -replace '%.*$', ''); if ($a -match '^::ffff:(\d+\.\d+\.\d+\.\d+)$') { return $Matches[1] }; return $a }
    # a long list (the addresses of a rule) as its first items and how many more there are
    function Get-ShortList($v, [int]$max = 12) { $items = @($v | ForEach-Object { [string]$_ } | Where-Object { $_ }); if ($items.Count -le $max) { return ($items -join ',') }; return ((($items | Select-Object -First $max) -join ',') + (',+{0} more' -f ($items.Count - $max))) }

    # ---- 1. the adapters that have an address ----
    $adapters = @(); $own = @{}
    try {
        $nics = @{}; foreach ($n in @(Get-CimInstance -ClassName Win32_NetworkAdapter -ErrorAction Stop)) { $nics[[int]$n.DeviceID] = $n }
        foreach ($a in @(Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = TRUE' -ErrorAction Stop | Sort-Object InterfaceIndex)) {
            $ips = @(); $addr = @($a.IPAddress); $sub = @($a.IPSubnet)
            for ($i = 0; $i -lt $addr.Count; $i++) {
                $ip = [string]$addr[$i]; $m = ''; if ($i -lt $sub.Count) { $m = [string]$sub[$i] }
                if (-not $ip) { continue }
                $own[(Get-Address $ip)] = $true
                if ($ip -match ':') { if ($ip -notmatch '^(?i)fe80') { $ips += ($ip + '/' + $m) } }   # the link-local address of every adapter is left out
                else { $ips += ($ip + '/' + (Get-Prefix $m)) }
            }
            $nic = $nics[[int]$a.Index]; $alias = ''; if ($nic) { $alias = [string]$nic.NetConnectionID }
            $adapters += ((@([int]$a.InterfaceIndex, $alias, $a.Description, $a.MACAddress, $(if ($a.DHCPEnabled) { 'DHCP' } else { 'static' }), ($ips -join ','), (@($a.DefaultIPGateway) -join ','), (@($a.DNSServerSearchOrder) -join ','), $a.DNSDomain) | ForEach-Object { Get-Field $_ }) -join '|')
        }
    } catch { $errors.Add('adapters: ' + (Get-Why $_)) }

    # ---- 2. the IPv4 routes (the computer's own and broadcast addresses, loopback and multicast left out) ----
    $routes = @()
    try {
        $persist = @{}
        try { foreach ($p in @(Get-CimInstance -ClassName Win32_IP4PersistedRouteTable -ErrorAction Stop)) { $persist[([string]$p.Destination + '/' + [string]$p.Mask + '>' + [string]$p.NextHop)] = $true } } catch { }
        foreach ($r in @(Get-CimInstance -ClassName Win32_IP4RouteTable -ErrorAction Stop)) {
            $d = [string]$r.Destination; $m = [string]$r.Mask; $h = [string]$r.NextHop
            if ($d -like '127.*' -or $d -like '224.*' -or $d -eq '255.255.255.255') { continue }
            if ($m -eq '255.255.255.255' -and ($h -eq '0.0.0.0' -or $own.ContainsKey($h))) { continue }
            $routes += ('{0}/{1}|{2}|{3}|{4}|{5}' -f $d, (Get-Prefix $m), $h, [int]$r.InterfaceIndex, [int]$r.Metric1, $(if ($persist.ContainsKey($d + '/' + $m + '>' + $h)) { 'persistent' } else { '' }))
        }
    } catch { $errors.Add('routes: ' + (Get-Why $_)) }

    # ---- 3. what listens, and the connections that are open now ----
    $listen = @(); $conn = @(); $pids = @{}; $tcpPorts = @{}; $udpPorts = @{}; $udpDynamic = 0; $connCut = 0
    try {
        $all = @(Get-NetTCPConnection -ErrorAction Stop)
        $byPort = @{}
        foreach ($c in $all) {
            if ([string]$c.State -ne 'Listen') { continue }
            $k = '{0}|{1}' -f [int]$c.LocalPort, [int]$c.OwningProcess
            if (-not $byPort.ContainsKey($k)) { $byPort[$k] = New-Object System.Collections.Generic.List[string] }
            $byPort[$k].Add((Get-Address ([string]$c.LocalAddress))); $tcpPorts[[int]$c.LocalPort] = $true
        }
        foreach ($k in @($byPort.Keys | Sort-Object { [int]($_ -split '\|')[0] })) {
            $f = $k -split '\|'; $addrs = @($byPort[$k] | Select-Object -Unique)
            $where = 'any'; if (@($addrs | Where-Object { $_ -eq '0.0.0.0' -or $_ -eq '::' }).Count -eq 0) { $where = ($addrs -join ',') }
            $listen += ('TCP|{0}|{1}|{2}' -f $f[0], $f[1], $where); $pids[[int]$f[1]] = $true
        }
        # a connection whose local port is one that listens here came in; any other went out.  One row per program,
        # port and remote address, with how many there are
        $agg = @{}
        foreach ($c in $all) {
            if ([string]$c.State -ne 'Established') { continue }
            $ra = Get-Address ([string]$c.RemoteAddress)
            if ($ra -like '127.*' -or $ra -eq '::1' -or $own.ContainsKey($ra)) { $ra = 'local' }
            $procId = [int]$c.OwningProcess
            if ($tcpPorts.ContainsKey([int]$c.LocalPort)) { $k = 'in|{0}|{1}|{2}' -f $procId, [int]$c.LocalPort, $ra } else { $k = 'out|{0}|{1}|{2}' -f $procId, [int]$c.RemotePort, $ra }
            $agg[$k] = 1 + [int]$agg[$k]
        }
        # what the server depends on goes first (every outgoing row, up to the limit), then the callers, the busiest
        # first; past the limit the rest of a port's callers are one row
        $rows = @(foreach ($k in $agg.Keys) { $f = $k -split '\|'; [pscustomobject]@{ Dir = $f[0]; ProcId = [int]$f[1]; Port = [int]$f[2]; Addr = $f[3]; Count = [int]$agg[$k] } })
        $out = @($rows | Where-Object { $_.Dir -eq 'out' } | Sort-Object @{ Expression = 'Count'; Descending = $true }, Addr, Port)
        $in = @($rows | Where-Object { $_.Dir -eq 'in' } | Sort-Object @{ Expression = 'Count'; Descending = $true }, Port, Addr)
        $keep = @($out | Select-Object -First $MaxPeers)
        $connCut = $out.Count - $keep.Count
        $rest = @{}; $n = 0
        foreach ($r in $in) {
            if ($n -lt $MaxPeers) { $keep += $r; $n++; continue }
            $k = '{0}|{1}' -f $r.ProcId, $r.Port
            if (-not $rest.ContainsKey($k)) { $rest[$k] = @(0, 0) }
            $rest[$k][0]++; $rest[$k][1] += $r.Count
        }
        foreach ($r in $keep) { $conn += ('{0}|{1}|{2}|{3}|{4}' -f $r.Dir, $r.ProcId, $r.Port, $r.Addr, $r.Count); $pids[$r.ProcId] = $true }
        foreach ($k in $rest.Keys) { $f = $k -split '\|'; $conn += ('in|{0}|{1}|others:{2}|{3}' -f $f[0], $f[1], $rest[$k][0], $rest[$k][1]); $pids[[int]$f[0]] = $true }
    } catch { $errors.Add('connections: ' + (Get-Why $_)) }
    try {
        # UDP: the ports below the dynamic range (a DNS server alone opens thousands above it); those are counted
        $byPort = @{}
        foreach ($u in @(Get-NetUDPEndpoint -ErrorAction Stop)) {
            if ([int]$u.LocalPort -ge 49152) { $udpDynamic++; continue }
            $k = '{0}|{1}' -f [int]$u.LocalPort, [int]$u.OwningProcess
            if (-not $byPort.ContainsKey($k)) { $byPort[$k] = New-Object System.Collections.Generic.List[string] }
            $byPort[$k].Add((Get-Address ([string]$u.LocalAddress))); $udpPorts[[int]$u.LocalPort] = $true
        }
        foreach ($k in @($byPort.Keys | Sort-Object { [int]($_ -split '\|')[0] })) {
            $f = $k -split '\|'; $addrs = @($byPort[$k] | Select-Object -Unique)
            $where = 'any'; if (@($addrs | Where-Object { $_ -eq '0.0.0.0' -or $_ -eq '::' }).Count -eq 0) { $where = ($addrs -join ',') }
            $listen += ('UDP|{0}|{1}|{2}' -f $f[0], $f[1], $where); $pids[[int]$f[1]] = $true
        }
    } catch { $errors.Add('udp: ' + (Get-Why $_)) }

    # ---- 4. the web addresses HTTP.sys answers: ports 80, 443, 5985 ... belong to "System", this says for whom ----
    $urls = @()
    try {
        $netsh = Join-Path $env:SystemRoot 'System32\netsh.exe'
        $text = @(& $netsh http show servicestate view=requestq 2>&1)
        if ($LASTEXITCODE -ne 0) { throw (($text | Select-Object -First 2) -join ' ') }
        $qPids = @()
        foreach ($line in $text) {
            $l = [string]$line
            if ($l -match '^\S') { $qPids = @(); continue }                             # the next request queue
            if ($l -match '^\s+(\d+)\s*$' -or $l -match '^\s+ID:\s*(\d+)\s*,') { $qPids += [int]$Matches[1]; continue }   # a process of the queue (Server 2022 writes "ID: 2848, image: ...")
            if ($l -match '^\s+(HTTPS?://\S+)\s*$') { $urls += ('{0}|{1}' -f (Get-Field $Matches[1]), ($qPids -join ',')); foreach ($q in $qPids) { $pids[$q] = $true } }
        }
        $urls = @($urls | Select-Object -Unique)
    } catch { $errors.Add('http.sys: ' + (Get-Why $_)) }

    # ---- 5. the processes behind them: the program, its product, its services, its account ----
    $procs = @()
    try {
        $svcByPid = @{}
        foreach ($s in @(Get-CimInstance -ClassName Win32_Service -Filter 'ProcessId > 0' -ErrorAction Stop)) {
            $id = [int]$s.ProcessId
            if (-not $svcByPid.ContainsKey($id)) { $svcByPid[$id] = [pscustomobject]@{ Names = (New-Object System.Collections.Generic.List[string]); Account = [string]$s.StartName } }
            $svcByPid[$id].Names.Add(((Get-Field $s.Name) -replace '[=,]', ' ') + '=' + ((Get-Field $s.DisplayName) -replace '[=,]', ' '))
        }
        foreach ($p in @(Get-CimInstance -ClassName Win32_Process -ErrorAction Stop)) {
            $id = [int]$p.ProcessId; if (-not $pids.ContainsKey($id)) { continue }
            $path = [string]$p.ExecutablePath; $company = ''; $product = ''; $desc = ''; $ver = ''
            if ($path) { try { $vi = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($path); $company = $vi.CompanyName; $product = $vi.ProductName; $desc = $vi.FileDescription; $ver = $vi.ProductVersion } catch { } }
            # of a web server's worker the application pool is kept - the name after -ap - and nothing else of its command line
            $pool = ''; if ([string]$p.Name -ieq 'w3wp.exe' -and [string]$p.CommandLine -match '-ap\s+"([^"]+)"') { $pool = $Matches[1] }
            $svc = ''; $acct = ''
            if ($svcByPid.ContainsKey($id)) { $svc = ($svcByPid[$id].Names -join ','); $acct = $svcByPid[$id].Account }
            if (-not $acct) { try { $o = Invoke-CimMethod -InputObject $p -MethodName GetOwner -ErrorAction Stop; if ($o -and $o.User) { $acct = ('{0}\{1}' -f $o.Domain, $o.User) } } catch { } }
            $procs += ((@($id, $p.Name, $path, $company, $product, $desc, $ver, $svc, $acct, $pool) | ForEach-Object { Get-Field $_ }) -join '|')
        }
    } catch { $errors.Add('processes: ' + (Get-Why $_)) }

    # ---- 6. the web server's sites, from its configuration file ----
    $sites = @()
    try {
        $cfgPath = Join-Path $env:windir 'System32\inetsrv\config\applicationHost.config'
        $cfgText = $null
        try { $cfgText = [System.IO.File]::ReadAllText($cfgPath) } catch [System.IO.FileNotFoundException] { } catch [System.IO.DirectoryNotFoundException] { }
        if ($cfgText) {
            $cfg = [xml]$cfgText
            # an application that names no pool takes the one of its site's defaults, else of the defaults of all sites
            $poolOfAll = ''; try { $poolOfAll = [string]$cfg.configuration.'system.applicationHost'.sites.applicationDefaults.applicationPool } catch { }
            foreach ($s in @($cfg.configuration.'system.applicationHost'.sites.site)) {
                if (-not $s) { continue }
                $binds = @(foreach ($b in @($s.bindings.binding)) { if ($b) { ('{0} {1}' -f [string]$b.protocol, [string]$b.bindingInformation) } })
                $root = @($s.application | Where-Object { [string]$_.path -eq '/' })[0]
                $pool = ''; $path = ''
                if ($root) { $pool = [string]$root.applicationPool; $vd = @($root.virtualDirectory | Where-Object { [string]$_.path -eq '/' })[0]; if ($vd) { $path = [string]$vd.physicalPath } }
                if (-not $pool) { try { $pool = [string]$s.applicationDefaults.applicationPool } catch { } }
                if (-not $pool) { $pool = $poolOfAll }
                $apps = @(foreach ($a in @($s.application)) { if ($a -and [string]$a.path -ne '/') { [string]$a.path } })
                $sites += ((@($s.name, $s.id, ($binds -join ','), $pool, $path, ($apps -join ','), $(if ([string]$s.serverAutoStart -eq 'false') { 'no' } else { 'yes' })) | ForEach-Object { Get-Field $_ }) -join '|')
            }
        }
    } catch { $errors.Add('web sites: ' + (Get-Why $_)) }

    # ---- 7. Windows Firewall as it is in force: the profiles, which of them applies, the rules that matter here ----
    $fwProfiles = @(); $fwActive = @(); $fwRules = @(); $fwTotal = 0; $fwOther = 0; $fwCut = 0
    try {
        foreach ($p in @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop)) { $fwProfiles += ('{0}|{1}|{2}|{3}|{4}' -f $p.Name, $p.Enabled, $p.DefaultInboundAction, $p.DefaultOutboundAction, $p.AllowLocalFirewallRules) }
    } catch { $errors.Add('firewall profiles: ' + (Get-Why $_)) }
    try { foreach ($c in @(Get-NetConnectionProfile -ErrorAction Stop)) { $fwActive += ('{0}|{1}|{2}' -f (Get-Field $c.InterfaceAlias), [int]$c.InterfaceIndex, $c.NetworkCategory) } } catch { $errors.Add('firewall profile in force: ' + (Get-Why $_)) }
    try {
        $rules = @(Get-NetFirewallRule -PolicyStore ActiveStore -Enabled True -ErrorAction Stop)
        # the conditions of every rule in one read each, joined by the rule's id (a read per rule takes minutes)
        $pf = @{}; foreach ($x in @(Get-NetFirewallPortFilter -PolicyStore ActiveStore -ErrorAction Stop)) { $pf[[string]$x.InstanceID] = $x }
        $af = @{}; foreach ($x in @(Get-NetFirewallApplicationFilter -PolicyStore ActiveStore -ErrorAction Stop)) { $af[[string]$x.InstanceID] = $x }
        $df = @{}; foreach ($x in @(Get-NetFirewallAddressFilter -PolicyStore ActiveStore -ErrorAction Stop)) { $df[[string]$x.InstanceID] = $x }
        $sf = @{}; foreach ($x in @(Get-NetFirewallServiceFilter -PolicyStore ActiveStore -ErrorAction Stop)) { $sf[[string]$x.InstanceID] = $x }
        $xf = @{}; foreach ($x in @(Get-NetFirewallSecurityFilter -PolicyStore ActiveStore -ErrorAction Stop)) { $xf[[string]$x.InstanceID] = $x }
        $blockOut = (@($fwProfiles | Where-Object { ($_ -split '\|')[3] -eq 'Block' }).Count -gt 0)
        foreach ($r in $rules) {
            $fwTotal++
            $id = [string]$r.InstanceID
            $p = $pf[$id]; $a = $af[$id]; $d = $df[$id]; $s = $sf[$id]; $x = $xf[$id]
            $dir = [string]$r.Direction; $act = [string]$r.Action
            $proto = ''; $lports = @(); if ($p) { $proto = [string]$p.Protocol; $lports = @($p.LocalPort | ForEach-Object { [string]$_ }) }
            if ($a -and [string]$a.Package) { $fwOther++; continue }    # a rule for one packaged app: it applies to nothing else
            $wanted = $false
            if ($act -eq 'Block') { $wanted = $true }
            elseif ($dir -eq 'Outbound') { $wanted = $blockOut }        # outgoing traffic is allowed unless a profile blocks it: then what allows it matters
            elseif ($proto -eq 'TCP' -or $proto -eq 'UDP' -or $proto -eq 'Any' -or $proto -eq '6' -or $proto -eq '17') {
                foreach ($lp in $lports) {
                    if ($lp -match '^\d+$') { if ((($proto -ne 'UDP' -and $proto -ne '17') -and $tcpPorts.ContainsKey([int]$lp)) -or (($proto -ne 'TCP' -and $proto -ne '6') -and $udpPorts.ContainsKey([int]$lp))) { $wanted = $true; break } }
                    elseif ($lp -match '^(\d+)-(\d+)$') { $lo = [int]$Matches[1]; $hi = [int]$Matches[2]; foreach ($q in @($tcpPorts.Keys) + @($udpPorts.Keys)) { if ($q -ge $lo -and $q -le $hi) { $wanted = $true; break } }; if ($wanted) { break } }
                    else { $wanted = $true; break }                     # Any, or a keyword (RPC, RPCEPMap ...)
                }
                if ($lports.Count -eq 0) { $wanted = $true }
            }
            if (-not $wanted) { $fwOther++; continue }
            if ($fwRules.Count -ge $MaxRules) { $fwCut++; continue }
            $program = ''; if ($a) { $program = [System.Environment]::ExpandEnvironmentVariables([string]$a.Program) }
            $fwRules += ((@(
                $r.DisplayName, $r.DisplayGroup, $dir, $act, (([string]$r.Profile) -replace '\s', ''), $proto, ($lports -join ','), $(if ($p) { Get-ShortList $p.RemotePort }),
                $(if ($d) { Get-ShortList $d.LocalAddress }), $(if ($d) { Get-ShortList $d.RemoteAddress 200 }), $program, $(if ($s) { $s.Service }), $(if ($x) { $x.Authentication }), $r.PolicyStoreSourceType
            ) | ForEach-Object { Get-Field $_ }) -join '|')
        }
    } catch { $errors.Add('firewall rules: ' + (Get-Why $_)) }

    # ---- 8. the folders the server shares ----
    $shares = @(); $sharesRead = $false; $sharesCut = 0
    try {
        foreach ($s in @(Get-CimInstance -ClassName Win32_Share -ErrorAction Stop | Sort-Object Name)) {
            if ([uint32]$s.Type -ne 0) { continue }                     # type 0 is a shared folder; an administrative share, a printer and a pipe have another type
            if ($shares.Count -ge $MaxShares) { $sharesCut++; continue }
            $shares += ((@($s.Name, $s.Path, $s.Description) | ForEach-Object { Get-Field $_ }) -join '|')
        }
        $sharesRead = $true
    } catch { $errors.Add('file shares: ' + (Get-Why $_)) }

    $fqdn = ''; $domain = ''
    try { $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop; $domain = [string]$cs.Domain; $fqdn = [string]$cs.DNSHostName; if ($cs.PartOfDomain -and $domain) { $fqdn = $fqdn + '.' + $domain } } catch { }
    [pscustomobject]@{
        Computer = $env:COMPUTERNAME; Fqdn = $fqdn; Domain = $domain
        Adapters = @($adapters); Routes = @($routes); Listeners = @($listen); UdpDynamic = $udpDynamic
        Connections = @($conn); ConnectionsCut = $connCut; Processes = @($procs); HttpUrls = @($urls); Sites = @($sites)
        FwProfiles = @($fwProfiles); FwActive = @($fwActive); FwRules = @($fwRules); FwEnabledRules = $fwTotal; FwRulesOther = $fwOther; FwRulesCut = $fwCut
        Shares = @($shares); SharesRead = $sharesRead; SharesCut = $sharesCut
        Errors = @($errors); Seconds = [math]::Round($watch.Elapsed.TotalSeconds, 1)
    }
}

# ---------------------------------------------------------------------
#  THE COLLECTOR'S CALL, AND THE CONNECTIONS ADDED UP OVER TIME
# ---------------------------------------------------------------------
function Get-NetworkProgramLabel {
    # The name a program goes by in the connections kept over time: its file name; for a service host the services it
    # runs, for a web server's worker its application pool - a process id means nothing at the next check.
    param([string]$Name, [string]$Services = '', [string]$Pool = '')
    if (-not $Name) { return 'unknown' }
    if ($Pool) { return ('{0} ({1})' -f $Name, $Pool) }
    if ($Name -ieq 'svchost.exe' -and $Services) {
        $short = @($Services -split ',' | ForEach-Object { ($_ -split '=')[0].Trim() } | Where-Object { $_ } | Select-Object -First 2)
        if ($short.Count -gt 0) { return ('{0} ({1})' -f $Name, ($short -join '+')) }
    }
    return $Name
}

function Merge-NetworkSeen {
    # The connections a server has been seen with, this reading added to the earlier ones:
    #   in or out|program|port|remote address (or local, or others)|first seen|last seen|readings it was in|most at once
    # A row not seen for $KeepDays goes; of more than $MaxRows the ones seen last stay.
    # The check's own session is not a finding and is left out: a connection to $OwnPort (the WinRM port in use) from
    # one of $OwnAddresses (this computer's), and on this computer's own reading the connections process $OwnProcess
    # (this window) holds to that port.
    param([string[]]$Previous = @(), $Result, [datetime]$Now = (Get-Date), [int]$KeepDays = 90, [int]$MaxRows = 1000, [string[]]$OwnAddresses = @(), [int]$OwnPort = 0, [int]$OwnProcess = 0)
    $stamp = $Now.ToString('yyyy-MM-dd HH:mm')
    $map = [ordered]@{}
    foreach ($line in @($Previous)) {
        $f = @(([string]$line) -split '\|'); if ($f.Count -lt 8) { continue }
        if ($OwnPort -gt 0 -and $f[0] -eq 'in' -and $f[2] -eq [string]$OwnPort -and $OwnAddresses -contains $f[3]) { continue }
        $map[($f[0..3] -join '|')] = $f
    }
    $labels = @{}
    foreach ($p in @($Result.Processes)) { $f = @(([string]$p) -split '\|'); if ($f.Count -ge 10) { $labels[$f[0]] = Get-NetworkProgramLabel -Name $f[1] -Services $f[7] -Pool $f[9] } }
    $current = @{}
    foreach ($line in @($Result.Connections)) {
        $f = @(([string]$line) -split '\|'); if ($f.Count -lt 5) { continue }
        if ($OwnPort -gt 0 -and $f[2] -eq [string]$OwnPort) {
            if ($f[0] -eq 'in' -and $OwnAddresses -contains $f[3]) { continue }
            if ($f[0] -eq 'out' -and $OwnProcess -gt 0 -and $f[1] -eq [string]$OwnProcess) { continue }
        }
        $prog = [string]$labels[$f[1]]; if (-not $prog) { $prog = 'unknown' }
        $addr = $f[3]; if ($addr -like 'others:*') { $addr = 'others' }
        $key = '{0}|{1}|{2}|{3}' -f $f[0], $prog, $f[2], $addr
        $current[$key] = [int]$current[$key] + [int]$f[4]
    }
    foreach ($key in @($current.Keys)) {
        if ($map.Contains($key)) {
            $f = $map[$key]; $f[5] = $stamp; $f[6] = [string]([int]$f[6] + 1)
            if ([int]$current[$key] -gt [int]$f[7]) { $f[7] = [string]$current[$key] }
        } else { $map[$key] = @(@($key -split '\|') + @($stamp, $stamp, '1', [string]$current[$key])) }
    }
    $limit = $Now.AddDays(-[math]::Max(1, $KeepDays)).ToString('yyyy-MM-dd HH:mm')
    $rows = @($map.Values | Where-Object { [string]::CompareOrdinal([string]$_[5], $limit) -ge 0 })
    if ($rows.Count -gt $MaxRows) { $rows = @($rows | Sort-Object @{ Expression = { [string]$_[5] }; Descending = $true } | Select-Object -First $MaxRows) }
    return @($rows | ForEach-Object { $_ -join '|' })
}

function Get-ThisComputerIPv4 {
    # This computer's own IPv4 addresses, the loopback aside: the far end of a check's own session, as a server sees it
    $list = @()
    try {
        foreach ($nic in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
            foreach ($u in $nic.GetIPProperties().UnicastAddresses) {
                if ($u.Address.AddressFamily -eq 'InterNetwork' -and -not [System.Net.IPAddress]::IsLoopback($u.Address)) { $list += $u.Address.ToString() }
            }
        }
    } catch { }
    return @($list | Select-Object -Unique)
}

function Get-ServerNetwork {
    # The Network collector on every server named.  A fresh answer takes over the connections the server was seen with
    # before, with this reading's added (Seen); an attempt that fails leaves the last good answer as it is.
    param([Parameter(Mandatory = $true)][string[]]$ComputerName)
    $names = @(Get-UniqueNames $ComputerName)
    $before = @{}
    foreach ($n in $names) { $old = Get-CollectorResult -Name 'Network' -Server $n; if ($old -and $old.PSObject.Properties['Seen']) { $before[$n] = @($old.Seen) } }
    $summary = {
        param($r)
        $fw = 'not read'; if (@($r.FwProfiles).Count -gt 0) { $fw = ('{0} rule(s) in force' -f $r.FwEnabledRules) }
        $note = ''; if (@($r.Errors).Count -gt 0) { $note = '; not read: ' + ((@($r.Errors) | ForEach-Object { ([string]$_ -split ':')[0] }) -join ', ') }
        return ('{0} adapter(s), {1} listening port(s), {2} connection row(s), {6} file share(s), firewall {3}, read in {4} s{5}' -f @($r.Adapters).Count, @($r.Listeners).Count, @($r.Connections).Count, $fw, $r.Seconds, $note, @($r.Shares).Count)
    }
    $results = Invoke-Collector -Name 'Network' -ScriptBlock $script:RemoteNetworkScript -ComputerName $names -ArgumentList @([int]$script:Config.NetworksMaxRules, [int]$script:Config.NetworksMaxPeers) -Summary $summary
    $now = Get-Date; $merged = @()
    $own = @(Get-ThisComputerIPv4)
    foreach ($n in $names) {
        $r = Get-CollectorResult -Name 'Network' -Server $n
        if (-not $r -or -not $r.Reachable -or $r.PSObject.Properties['Seen']) { continue }   # no answer, or the kept one: it has its Seen already
        $mine = 0; if ([string]$r.Computer -eq $env:COMPUTERNAME) { $mine = $PID }   # this computer's own reading: the sessions this window holds
        $seen = @(Merge-NetworkSeen -Previous @($before[$n]) -Result $r -Now $now -KeepDays ([int]$script:Config.NetworksKeepDays) -OwnAddresses $own -OwnPort ([int]$script:Config.WinRMPort) -OwnProcess $mine)
        $r | Add-Member -NotePropertyName Seen -NotePropertyValue $seen -Force
        $merged += $n
    }
    if ($merged.Count -gt 0) {
        Set-StateDirty -Server $merged
        if (-not $script:Gui['StateTimer']) { $null = Save-DirtyStates -All }
    }
    return $results
}

# ---------------------------------------------------------------------
#  ADDRESSES AND SUBNETS (IPv4)
# ---------------------------------------------------------------------
function ConvertTo-IPv4Number {
    # 10.1.2.3 -> a number, or $null when the text is not an IPv4 address
    param([string]$Address)
    if ([string]$Address -notmatch '^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$') { return $null }
    $a = [int]$Matches[1]; $b = [int]$Matches[2]; $c = [int]$Matches[3]; $d = [int]$Matches[4]
    if ($a -gt 255 -or $b -gt 255 -or $c -gt 255 -or $d -gt 255) { return $null }
    return ([long]$a * 16777216 + [long]$b * 65536 + [long]$c * 256 + [long]$d)
}

function ConvertFrom-IPv4Number {
    param([long]$Number)
    return ('{0}.{1}.{2}.{3}' -f [long][math]::Floor($Number / 16777216), ([long][math]::Floor($Number / 65536) % 256), ([long][math]::Floor($Number / 256) % 256), ($Number % 256))
}

function Get-IPv4Subnet {
    # The subnet an address with its prefix length is in: 10.1.2.37 / 24 -> 10.1.2.0/24 ('' when it is not IPv4)
    param([string]$Address, [int]$Prefix)
    $n = ConvertTo-IPv4Number $Address
    if ($null -eq $n -or $Prefix -lt 0 -or $Prefix -gt 32) { return '' }
    $size = [long][math]::Pow(2, 32 - $Prefix)
    return ('{0}/{1}' -f (ConvertFrom-IPv4Number ($n - ($n % $size))), $Prefix)
}

function Test-IPv4InSubnet {
    param([string]$Address, [string]$Subnet)
    $n = ConvertTo-IPv4Number $Address
    $f = @(([string]$Subnet) -split '/')
    if ($null -eq $n -or $f.Count -ne 2) { return $false }
    $base = ConvertTo-IPv4Number $f[0]; $prefix = 0
    if ($null -eq $base -or -not [int]::TryParse($f[1], [ref]$prefix) -or $prefix -lt 0 -or $prefix -gt 32) { return $false }
    $size = [long][math]::Pow(2, 32 - $prefix)
    return (($n - ($n % $size)) -eq $base)
}

function ConvertTo-IPv4Range {
    # '198.51.100.7/24' -> @{ Text = '198.51.100.0/24'; First; Last (as numbers) }: the range in its plain form, its
    # first address written.  An address alone is a range of one (/32).  Throws, saying why, when the text is not an
    # IPv4 range, or is one wider than /8: such a range takes in a good part of the internet.
    param([string]$Text)
    $t = ([string]$Text).Trim()
    $f = @($t -split '/'); $prefix = 32
    $n = ConvertTo-IPv4Number $f[0]
    if ($null -eq $n -or $f.Count -gt 2 -or ($f.Count -eq 2 -and $f[1] -notmatch '^\d{1,2}$')) { throw ("'{0}' is not an IPv4 range such as 198.51.100.0/24, or an address" -f $t) }
    if ($f.Count -eq 2) { $prefix = [int]$f[1] }
    if ($prefix -gt 32) { throw ("'{0}': a range is /32 at most" -f $t) }
    if ($prefix -lt 8) { throw ("'{0}' is wider than /8 - name the ranges used inside, /8 or narrower" -f $t) }
    $size = [long][math]::Pow(2, 32 - $prefix); $first = $n - ($n % $size)
    return @{ Text = ('{0}/{1}' -f (ConvertFrom-IPv4Number $first), $prefix); First = $first; Last = $first + $size - 1 }
}

function Get-SubnetSortKey {
    param([string]$Subnet)
    $f = @(([string]$Subnet) -split '/'); $n = ConvertTo-IPv4Number $f[0]
    if ($null -eq $n) { return ('z' + $Subnet) }
    return ('{0:d12}/{1:d2}' -f $n, [int]$f[1])
}

# ---------------------------------------------------------------------
#  WHAT A PORT OR A PROGRAM IS (data\network-roles.psd1)
# ---------------------------------------------------------------------
function Get-NetworkRoles {
    # The catalogue, with its ports by number: @{ Data; Ports = @{ 443 = lines }; Tiers; DynamicFrom }.  It is asked
    # for thousands of times while the readings of a fleet are parsed: the file is looked at once a second at most.
    $tick = [Environment]::TickCount
    if ($script:NetworkRoles -and $tick -ge $script:NetworkRolesAt -and ($tick - $script:NetworkRolesAt) -lt 1000) { return $script:NetworkRoles }
    $data = Import-ToolData -Name 'network-roles.psd1'
    $script:NetworkRolesAt = $tick
    if ($script:NetworkRoles -and [object]::ReferenceEquals($script:NetworkRoles.Data, $data)) { return $script:NetworkRoles }
    $ports = @{}; $tiers = @('Web', 'Application', 'Database'); $dynamic = 49152; $programs = @(); $otherwise = @()
    if ($data) {
        foreach ($p in @($data.Ports)) { $k = [int]$p.Port; if (-not $ports.ContainsKey($k)) { $ports[$k] = @() }; $ports[$k] += , $p }
        if (@($data.Tiers).Count -gt 0) { $tiers = @($data.Tiers | ForEach-Object { [string]$_ }) }
        if ($data.DynamicFrom) { $dynamic = [int]$data.DynamicFrom }
        $programs = @($data.Programs); $otherwise = @($data.OtherwisePrograms)
    }
    $script:NetworkRoles = @{ Data = $data; Ports = $ports; Tiers = $tiers; DynamicFrom = $dynamic; Programs = $programs; Otherwise = $otherwise; Known = @{} }
    $script:NetworkParsed = @{}; $script:NetworksModelCache = $null   # a changed catalogue names things anew
    return $script:NetworkRoles
}

function Get-NetworkService {
    # What listens there: @{ Name; Role; Shared; ServerRole }.  The port gives the name when the catalogue lists it; a program the
    # catalogue lists gives the role (a database on a port of its own is still a database) and, for a port that is
    # not listed, the name too.  Last come the programs that only say something when nothing else does (a service host).
    param([string]$Protocol = 'TCP', [int]$Port, [string]$Program = '')
    $roles = Get-NetworkRoles
    $file = ([string]$Program -replace '\s*\(.*$', '')
    $key = '{0}|{1}|{2}' -f $Protocol, $Port, $file.ToLowerInvariant()
    if ($roles.Known.ContainsKey($key)) { return $roles.Known[$key] }
    $roles.Known[$key] = Resolve-NetworkService -Catalogue $roles -Protocol $Protocol -Port $Port -Program $file
    return $roles.Known[$key]
}

function Resolve-NetworkService {
    # The catalogue's answer for one port and one program file; Get-NetworkService keeps it for the next time
    param($Catalogue, [string]$Protocol, [int]$Port, [string]$Program)
    $prog = $null; $line = $null
    if ($Program) { foreach ($p in $Catalogue.Programs) { if ($p -and $Program -like [string]$p.Program) { $prog = $p; break } } }
    foreach ($p in @($Catalogue.Ports[$Port])) {
        if (-not $p) { continue }
        if ($p.Protocol -and [string]$p.Protocol -ne $Protocol) { continue }
        $line = $p; break
    }
    if ($line -and $prog) { return @{ Name = [string]$line.Name; Role = [string]$prog.Role; Shared = [bool]$prog.Shared; ServerRole = ([bool]$line.ServerRole -or [bool]$prog.ServerRole) } }
    if ($line) { return @{ Name = [string]$line.Name; Role = [string]$line.Role; Shared = [bool]$line.Shared; ServerRole = [bool]$line.ServerRole } }
    if ($prog) { return @{ Name = [string]$prog.Name; Role = [string]$prog.Role; Shared = [bool]$prog.Shared; ServerRole = [bool]$prog.ServerRole } }
    if ($Program) { foreach ($p in $Catalogue.Otherwise) { if ($p -and $Program -like [string]$p.Program) { return @{ Name = [string]$p.Name; Role = [string]$p.Role; Shared = [bool]$p.Shared; ServerRole = $false } } } }
    return @{ Name = ''; Role = ''; Shared = $false; ServerRole = $false }
}

function Get-ProcessSoftware {
    # What a process is called in the tables: the application pool of a web server's worker; the service it runs;
    # for a program that runs several services its description (a service host has none worth showing: its
    # services are named); its product, its description, or - when none of that was read - its file name.
    param($Process)
    if (-not $Process) { return '' }
    if ([string]$Process.Name -ieq 'System') { return 'Windows (System)' }
    if ($Process.Pool) { return ('IIS application pool ' + $Process.Pool) }
    $svc = @($Process.Services)
    if ($svc.Count -eq 1) { return [string]$svc[0].Display }
    if ($svc.Count -gt 1) {
        $names = ((@($svc | Select-Object -First 2 | ForEach-Object { [string]$_.Display }) -join ', ') + $(if ($svc.Count -gt 2) { ' +{0} more' -f ($svc.Count - 2) } else { '' }))
        if ([string]$Process.Name -ieq 'svchost.exe') { return ('Service host: ' + $names) }
        if ($Process.Description) { return [string]$Process.Description }
        return ('{0} ({1})' -f $Process.Name, $names)
    }
    if ($Process.Product -and [string]$Process.Product -notmatch 'Windows.{0,4}Operating System') { return [string]$Process.Product }
    if ($Process.Description) { return [string]$Process.Description }
    return [string]$Process.Name
}

# ---------------------------------------------------------------------
#  ONE SERVER'S READING, PARSED (kept until the server is checked again)
# ---------------------------------------------------------------------
function ConvertFrom-NetworkResult {
    # Built for a fleet: no pipeline in the loops over processes, listeners and connections, and a process line that
    # reads the same on many servers (a Windows service host) is worked out once.
    param([string]$Server, $Result)
    $p = [pscustomobject]@{
        Server = $Server; Computer = [string]$Result.Computer; Fqdn = [string]$Result.Fqdn; Checked = $Result.Checked
        Adapters = @(); Addresses = @(); Subnets = @(); Gateways = @(); Routes = @(); Processes = @{}; SoftwareByProgram = @{}
        Listeners = @(); ListenerAt = @{}; Seen = @(); Sites = @(); Urls = @(); Errors = @($Result.Errors | ForEach-Object { [string]$_ } | Where-Object { $_ })
        UdpDynamic = [int]$Result.UdpDynamic; ConnectionsCut = [int]$Result.ConnectionsCut; Firewall = $null; FirewallSummary = $null; TierInfo = $null; Result = $Result
        Shares = @(); SharesRead = $false; SharesCut = 0
    }
    # the shared folders, each with the path it is reached by: the name the server has in its list, then the share.
    # SharesRead stays $false for a reading taken before the check read them, and for one that could not read them.
    if ($Result.PSObject.Properties['SharesRead']) {
        $p.SharesRead = [bool]$Result.SharesRead
        $cut = 0; if ([int]::TryParse([string]$Result.SharesCut, [ref]$cut)) { $p.SharesCut = $cut }
        $p.Shares = @(foreach ($line in @($Result.Shares)) {
            $f = @(([string]$line) -split '\|'); if ($f.Count -lt 3 -or -not $f[0]) { continue }
            [pscustomobject]@{ Name = $f[0]; Unc = ('\\{0}\{1}' -f $Server, $f[0]); Folder = $f[1]; Description = $f[2] }
        })
    }
    foreach ($line in @($Result.Adapters)) {
        $f = @(([string]$line) -split '\|'); if ($f.Count -lt 9) { continue }
        $addr = @(foreach ($a in @($f[5] -split ',' | Where-Object { $_ })) {
            $x = @($a -split '/'); $prefix = 0; [void][int]::TryParse([string]$x[1], [ref]$prefix)
            $v6 = ($x[0] -match ':')
            # a mask that was not read, or one wider than /8, names no subnet: every address would lie in it, and an
            # address in a subnet of the fleet is one Find hosts and Find portals may ask
            [pscustomobject]@{ Address = $x[0]; Prefix = $prefix; V6 = $v6; Subnet = $(if ($v6 -or $prefix -lt 8 -or $prefix -gt 32) { '' } else { Get-IPv4Subnet -Address $x[0] -Prefix $prefix }) }
        })
        $index = 0; [void][int]::TryParse($f[0], [ref]$index)
        $ad = [pscustomobject]@{ Index = $index; Name = $f[1]; Description = $f[2]; Mac = $f[3]; Addressing = $f[4]; Addresses = $addr; Gateways = @($f[6] -split ',' | Where-Object { $_ }); Dns = @($f[7] -split ',' | Where-Object { $_ }); Suffix = $f[8] }
        $p.Adapters += $ad
        foreach ($a in $addr) { $p.Addresses += $a.Address; if ($a.Subnet -and $a.Prefix -lt 32 -and $p.Subnets -notcontains $a.Subnet) { $p.Subnets += $a.Subnet } }
        foreach ($g in $ad.Gateways) { if ($p.Gateways -notcontains $g) { $p.Gateways += $g } }
    }
    foreach ($line in @($Result.Routes)) {
        $f = ([string]$line).Split('|'); if ($f.Count -lt 5) { continue }
        $d = $f[0].Split('/'); $prefix = 0; $if = 0; $metric = 0
        if ($d.Count -ne 2 -or -not [int]::TryParse($d[1], [ref]$prefix) -or $prefix -lt 0 -or $prefix -gt 32) { continue }
        $base = ConvertTo-IPv4Number $d[0]; if ($null -eq $base) { continue }
        [void][int]::TryParse($f[2], [ref]$if); [void][int]::TryParse($f[3], [ref]$metric)
        $kind = 'static'; if ($f[0] -eq '0.0.0.0/0') { $kind = 'default' } elseif ($f[1] -eq '0.0.0.0') { $kind = 'on-link' }
        $size = [long][math]::Pow(2, 32 - $prefix)   # Base and Size: is an address inside the route?  (n - n % Size) -eq Base
        $p.Routes += [pscustomobject]@{ Destination = $f[0]; NextHop = $f[1]; Interface = $if; Metric = $metric; Persistent = ($f[4] -eq 'persistent'); Kind = $kind; Prefix = $prefix; Base = ($base - ($base % $size)); Size = $size }
    }
    if (-not $script:NetworkProcessCache -or $script:NetworkProcessCache.Count -gt 20000) { $script:NetworkProcessCache = @{} }
    foreach ($line in @($Result.Processes)) {
        $text = [string]$line; $bar = $text.IndexOf('|'); if ($bar -lt 1) { continue }
        $id = 0; if (-not [int]::TryParse($text.Substring(0, $bar), [ref]$id)) { continue }
        $rest = $text.Substring($bar + 1)
        $proc = $script:NetworkProcessCache[$rest]
        if (-not $proc) {
            $f = $text.Split('|'); if ($f.Count -lt 10) { continue }
            $svc = @(foreach ($s in $f[7].Split(',')) { if (-not $s) { continue }; $x = $s.Split([char[]]'=', 2); $n = $x[0].Trim(); [pscustomobject]@{ Name = $n; Display = $(if ($x.Count -gt 1 -and $x[1].Trim()) { $x[1].Trim() } else { $n }) } })
            $proc = [pscustomobject]@{ Name = $f[1]; Path = $f[2]; Company = $f[3]; Product = $f[4]; Description = $f[5]; Version = $f[6]; Services = $svc; ServiceNames = @(foreach ($s in $svc) { $s.Name }); Account = $f[8]; Pool = $f[9]; Program = (Get-NetworkProgramLabel -Name $f[1] -Services $f[7] -Pool $f[9]); Software = '' }
            # Windows gives nobody the owner of its System process (process 4, the kernel: file sharing, HTTP.sys);
            # it runs as the system account
            if (-not $proc.Account -and $id -eq 4 -and [string]$proc.Name -eq 'System') { $proc.Account = 'NT AUTHORITY\SYSTEM' }
            $proc.Software = Get-ProcessSoftware -Process $proc
            $script:NetworkProcessCache[$rest] = $proc
        }
        $p.Processes[$id] = $proc
        if (-not $p.SoftwareByProgram.ContainsKey($proc.Program)) { $p.SoftwareByProgram[$proc.Program] = $proc.Software }
    }
    foreach ($line in @($Result.HttpUrls)) {
        $f = @(([string]$line) -split '\|'); if ($f.Count -lt 2) { continue }
        $port = 0; if ($f[0] -match '^(?i)https?://[^/:]+:(\d+)') { $port = [int]$Matches[1] }
        $p.Urls += [pscustomobject]@{ Url = $f[0]; Port = $port; Secure = ($f[0] -match '^(?i)https:'); Pids = @(foreach ($x in $f[1].Split(',')) { $n = 0; if ([int]::TryParse($x, [ref]$n)) { $n } }) }
    }
    foreach ($line in @($Result.Sites)) {
        $f = @(([string]$line) -split '\|'); if ($f.Count -lt 7) { continue }
        $binds = @(foreach ($b in @($f[2] -split ',' | Where-Object { $_ })) {
            if ($b -match '^(\S+)\s+(.*):(\d+):([^:]*)$') { [pscustomobject]@{ Protocol = $Matches[1]; Address = $Matches[2]; Port = [int]$Matches[3]; Host = $Matches[4] } }   # 'https *:443:host'; an IPv6 address has colons of its own
        })
        $p.Sites += [pscustomobject]@{ Name = $f[0]; Id = $f[1]; Bindings = $binds; BindingText = $f[2]; Pool = $f[3]; Folder = $f[4]; Applications = @($f[5] -split ',' | Where-Object { $_ }); AutoStart = $f[6] }
    }
    $roles = Get-NetworkRoles
    $listeners = New-Object System.Collections.Generic.List[object]
    foreach ($line in @($Result.Listeners)) {
        $f = ([string]$line).Split('|'); if ($f.Count -lt 4) { continue }
        $port = 0; $id = 0
        if (-not [int]::TryParse($f[1], [ref]$port)) { continue }
        [void][int]::TryParse($f[2], [ref]$id)
        $proc = $p.Processes[$id]
        # bound to the loopback address only: not reachable from the network
        $local = $false
        if ($f[3] -ne 'any') { $local = $true; foreach ($w in $f[3].Split(',')) { if ($w -and $w -notlike '127.*' -and $w -ne '::1') { $local = $false; break } } }
        $l = [pscustomobject]@{
            Protocol = $f[0]; Port = $port; Pid = $id; Where = $f[3]; Local = $local
            Program = $(if ($proc) { $proc.Program } else { 'unknown' }); ProcessName = $(if ($proc) { $proc.Name } else { '' }); Process = $proc
            Software = $(if ($proc) { $proc.Software } else { 'process ' + $f[2] + ' (not read)' }); Service = ''; Role = ''; Shared = $false; ServerRole = $false; Urls = @(); Sites = @(); Fw = $null
        }
        $lookup = $l.Program
        # a port of HTTP.sys ("System"): the programs whose web addresses it answers there, and the sites bound to it
        if ($l.Protocol -eq 'TCP' -and $l.ProcessName -ieq 'System') {
            $l.Urls = @(foreach ($u in $p.Urls) { if ($u.Port -eq $port) { $u } })
            $l.Sites = @(foreach ($s in $p.Sites) { $hit = $false; foreach ($b in $s.Bindings) { if ($b.Port -eq $port -and $b.Protocol -like 'http*') { $hit = $true; break } }; if ($hit) { $s } })
            $owners = @(foreach ($u in $l.Urls) { foreach ($x in $u.Pids) { $o = $p.Processes[$x]; if ($o) { $o } } })
            $names = @(); foreach ($o in $owners) { if ($names -notcontains $o.Software) { $names += $o.Software } }
            if ($l.Sites.Count -gt 0) {
                $first = @(); foreach ($s in $l.Sites) { if ($first.Count -lt 3) { $first += $s.Name } }
                $names = @('IIS: ' + ($first -join ', ') + $(if ($l.Sites.Count -gt 3) { ' +{0} more' -f ($l.Sites.Count - 3) } else { '' })) + @(foreach ($n in $names) { if ($n -notlike 'IIS application pool*') { $n } })
            }
            if ($names.Count -gt 0) { $l.Software = ($names -join '; ') } elseif ($l.Urls.Count -gt 0) { $l.Software = 'HTTP.sys (no program attached now)' }
            if ($owners.Count -gt 0) { $lookup = [string]$owners[0].Program } else { $lookup = '' }
        }
        # what the catalogue calls it (as Get-NetworkService does, without the call)
        $file = ([string]$lookup -replace '\s*\(.*$', '')
        $key = $l.Protocol + '|' + $port + '|' + $file.ToLowerInvariant()
        $svc = $roles.Known[$key]
        if (-not $svc) { $svc = Resolve-NetworkService -Catalogue $roles -Protocol $l.Protocol -Port $port -Program $file; $roles.Known[$key] = $svc }
        if (-not $svc.Name -and ($l.Urls.Count -gt 0 -or $l.Sites.Count -gt 0)) { $svc = @{ Name = ('HTTP ({0})' -f $port); Role = 'Web'; Shared = $false; ServerRole = $false } }
        $l.Service = $svc.Name; $l.Role = $svc.Role; $l.Shared = $svc.Shared; $l.ServerRole = [bool]$svc.ServerRole
        $listeners.Add($l)
        $key = $l.Protocol + '|' + $port
        if (-not $p.ListenerAt.ContainsKey($key) -or ($p.ListenerAt[$key].Local -and -not $local)) { $p.ListenerAt[$key] = $l }
    }
    $p.Listeners = $listeners.ToArray()
    $seen = New-Object System.Collections.Generic.List[object]
    foreach ($line in @($Result.Seen)) {
        $f = ([string]$line).Split('|'); if ($f.Count -lt 8) { continue }
        $port = 0; $times = 0; $most = 0
        if (-not [int]::TryParse($f[2], [ref]$port)) { continue }
        [void][int]::TryParse($f[6], [ref]$times); [void][int]::TryParse($f[7], [ref]$most)
        $seen.Add([pscustomobject]@{ Dir = $f[0]; Program = $f[1]; Port = $port; Address = $f[3]; First = $f[4]; Last = $f[5]; Times = $times; Most = $most })
    }
    $p.Seen = $seen.ToArray()
    $null = Get-NetworkFirewall -Parsed $p   # the profiles and the counts, here: a number that cannot be read stops this reading, not a table later
    return $p
}

function Get-NetworkParsed {
    # A server's last good reading, parsed once per reading; $null when there is none
    param([string]$Server)
    $r = Get-CollectorResult -Name 'Network' -Server $Server
    if (-not $r -or -not $r.Reachable) { return $null }
    $null = Get-NetworkRoles   # (a changed catalogue empties the cache below)
    if (-not $script:NetworkParsed) { $script:NetworkParsed = @{} }
    $hit = $script:NetworkParsed[$Server]
    if ($hit -and [object]::ReferenceEquals($hit.Result, $r) -and $hit.SeenCount -eq @($r.Seen).Count) { return $hit.Parsed }
    # a reading that cannot be understood (a results file damaged, or written by hand) counts as no reading: said once in
    # the log, and the server's row says "check again" - the other servers are shown all the same
    $parsed = $null
    try { $parsed = ConvertFrom-NetworkResult -Server $Server -Result $r }
    catch { Write-PatchLog ("The saved network reading of {0} could not be understood ({1}) - check its network again" -f $Server, (Get-ShortError $_)) 'WARN' }
    $script:NetworkParsed[$Server] = @{ Result = $r; SeenCount = @($r.Seen).Count; Parsed = $parsed }
    return $parsed
}

# ---------------------------------------------------------------------
#  THE MODEL: the servers shown, as one picture
# ---------------------------------------------------------------------
function Get-NetworksModel {
    # Servers  name -> parsed reading (only the servers that have one)        Names    every server asked for, in order
    # Owner    address -> the server that has it                              Subnets  in order: members, gateways
    # Edges    a connection between two servers of the fleet: From, To, Port, Programs (the callers), Times, First,
    #          Last, Most, ByCaller and ByListener (which end saw it), and of the port it goes to: Service, Role,
    #          Shared, Listener, ListenerProgram
    # Outside  a connection to or from an address no server shown has: Server, Dir, Address, Port, Program, Service ...
    # Local    a connection between two programs of one server, by the port it goes to
    # EdgesOf, OutsideOf   server -> its edges (either end) and its outside connections, for the tables of one server
    #          or one application
    param([string[]]$Servers)
    $names = @(Get-UniqueNames $Servers)
    $stamp = (@(foreach ($n in $names) { $r = Get-CollectorResult -Name 'Network' -Server $n; if ($r -and $r.Reachable) { '{0}={1}:{2}' -f $n, $r.Checked.Ticks, @($r.Seen).Count } else { $n + '=-' } }) -join ';')
    $null = Get-NetworkRoles
    if ($script:NetworksModelCache -and $script:NetworksModelCache.Stamp -eq $stamp) { return $script:NetworksModelCache }
    $parsed = [ordered]@{}
    foreach ($n in $names) { $p = Get-NetworkParsed -Server $n; if ($p) { $parsed[$n] = $p } }
    $owner = @{}
    foreach ($p in $parsed.Values) { foreach ($a in $p.Addresses) { if ($a -and -not $owner.ContainsKey($a)) { $owner[$a] = $p.Server } } }

    # ---- subnets ----
    $subnets = @{}
    foreach ($p in $parsed.Values) {
        foreach ($ad in $p.Adapters) {
            foreach ($a in $ad.Addresses) {
                if (-not $a.Subnet -or $a.Prefix -ge 32) { continue }
                if (-not $subnets.ContainsKey($a.Subnet)) { $subnets[$a.Subnet] = [pscustomobject]@{ Subnet = $a.Subnet; Members = (New-Object System.Collections.Generic.List[object]); Gateways = @() } }
                $sn = $subnets[$a.Subnet]
                $gw = @(foreach ($g in $ad.Gateways) { if (Test-IPv4InSubnet -Address $g -Subnet $a.Subnet) { $g } })
                $sn.Members.Add([pscustomobject]@{ Server = $p.Server; Address = $a.Address; Adapter = $ad; Gateways = $gw })
                foreach ($g in $gw) { if ($sn.Gateways -notcontains $g) { $sn.Gateways += $g } }
            }
        }
    }
    foreach ($sn in $subnets.Values) { $sn.Members = $sn.Members.ToArray() }
    $subnetList = @($subnets.Values | Sort-Object { Get-SubnetSortKey $_.Subnet })

    # ---- connections ----
    $edges = @{}; $outside = @{}; $local = New-Object System.Collections.Generic.List[object]
    foreach ($p in $parsed.Values) {
        foreach ($c in $p.Seen) {
            if ($c.Address -eq 'others') { continue }
            $peer = $null; if ($c.Address -ne 'local') { $peer = $owner[$c.Address] }
            if ($c.Address -eq 'local' -or $peer -eq $p.Server) {
                if ($c.Dir -eq 'out') { $local.Add([pscustomobject]@{ Server = $p.Server; Program = $c.Program; Port = $c.Port; First = $c.First; Last = $c.Last; Times = $c.Times; Most = $c.Most }) }
                continue
            }
            if ($peer) {
                if ($c.Dir -eq 'out') { $from = $p.Server; $to = $peer } else { $from = $peer; $to = $p.Server }
                $k = $from + '|' + $to + '|' + $c.Port
                $e = $edges[$k]
                if (-not $e) { $e = [pscustomobject]@{ From = $from; To = $to; Port = $c.Port; Programs = @(); Times = 0; First = $c.First; Last = $c.Last; Most = 0; ByCaller = $false; ByListener = $false; Service = ''; Role = ''; Shared = $false; Listener = ''; ListenerProgram = '' }; $edges[$k] = $e }
                if ($c.Dir -eq 'out') { $e.ByCaller = $true; if ($e.Programs -notcontains $c.Program) { $e.Programs += $c.Program } } else { $e.ByListener = $true }
                if ($c.Times -gt $e.Times) { $e.Times = $c.Times }
                if ($c.Most -gt $e.Most) { $e.Most = $c.Most }
                if ([string]::CompareOrdinal($c.First, $e.First) -lt 0) { $e.First = $c.First }
                if ([string]::CompareOrdinal($c.Last, $e.Last) -gt 0) { $e.Last = $c.Last }
                continue
            }
            $k = $p.Server + '|' + $c.Dir + '|' + $c.Address + '|' + $c.Port + '|' + $c.Program
            $outside[$k] = [pscustomobject]@{ Server = $p.Server; Dir = $c.Dir; Address = $c.Address; Port = $c.Port; Program = $c.Program; First = $c.First; Last = $c.Last; Times = $c.Times; Most = $c.Most; Service = ''; Role = ''; Shared = $false }
        }
    }
    foreach ($e in $edges.Values) {
        $l = $parsed[$e.To].ListenerAt['TCP|' + $e.Port]
        if ($l) { $e.Service = $l.Service; $e.Role = $l.Role; $e.Shared = $l.Shared; $e.Listener = $l.Software; $e.ListenerProgram = $l.Program }
        else { $svc = Get-NetworkService -Port $e.Port; $e.Service = $svc.Name; $e.Role = $svc.Role; $e.Shared = $svc.Shared }
    }
    foreach ($o in $outside.Values) {
        if ($o.Dir -eq 'in') { $l = $parsed[$o.Server].ListenerAt['TCP|' + $o.Port]; if ($l) { $o.Service = $l.Service; $o.Role = $l.Role; $o.Shared = $l.Shared; continue } }
        $svc = Get-NetworkService -Port $o.Port; $o.Service = $svc.Name; $o.Role = $svc.Role; $o.Shared = $svc.Shared
    }
    $edgeList = @($edges.Values | Sort-Object From, To, Port); $outsideList = @($outside.Values | Sort-Object Address, Port, Server)
    $edgesOf = @{}; $outsideOf = @{}
    foreach ($n in $parsed.Keys) { $edgesOf[$n] = New-Object System.Collections.Generic.List[object]; $outsideOf[$n] = New-Object System.Collections.Generic.List[object] }
    foreach ($e in $edgeList) { $edgesOf[$e.From].Add($e); if ($e.To -ne $e.From) { $edgesOf[$e.To].Add($e) } }
    foreach ($o in $outsideList) { $outsideOf[$o.Server].Add($o) }
    foreach ($n in @($edgesOf.Keys)) { $edgesOf[$n] = $edgesOf[$n].ToArray(); $outsideOf[$n] = $outsideOf[$n].ToArray() }   # arrays: @() of a generic list fails on PowerShell 5.1
    $model = [pscustomobject]@{
        Stamp = $stamp; Names = $names; Servers = $parsed; Owner = $owner; Subnets = $subnetList
        Edges = $edgeList; Outside = $outsideList; Local = $local.ToArray(); EdgesOf = $edgesOf; OutsideOf = $outsideOf
    }
    $script:NetworksModelCache = $model
    return $model
}

function Get-ProgramSoftware {
    # The name of a program of a server as the tables show it (the product or the services behind the file name)
    param($Model, [string]$Server, [string]$Program)
    $p = $Model.Servers[$Server]
    if ($p -and $p.SoftwareByProgram.ContainsKey($Program) -and $p.SoftwareByProgram[$Program]) { return [string]$p.SoftwareByProgram[$Program] }
    return $Program
}

# ---------------------------------------------------------------------
#  WINDOWS FIREWALL: the rules that apply to a port that listens
# ---------------------------------------------------------------------
function Get-NetworkFirewall {
    # A server's firewall reading, parsed when first asked for: Profiles (name -> Enabled, In, Out, LocalRules),
    # Active (the profiles in force) and whether the rules were read at all.  The rules themselves are parsed by
    # Get-NetworkFirewallRules, when a port's rules are asked for: a table of every server needs the profiles only.
    param($Parsed)
    if ($Parsed.Firewall) { return $Parsed.Firewall }
    $r = $Parsed.Result
    $fw = [pscustomobject]@{ Profiles = [ordered]@{}; Active = @(); Rules = @(); General = @(); ByPort = @{}; RulesParsed = $false; RulesRead = $true; Why = ''; Enabled = [int]$r.FwEnabledRules; Other = 0; Cut = [int]$r.FwRulesCut }
    if ($r.PSObject.Properties['FwRulesOther']) { $fw.Other = [int]$r.FwRulesOther }
    foreach ($line in @($r.FwProfiles)) {
        $f = @(([string]$line) -split '\|'); if ($f.Count -lt 5) { continue }
        $fw.Profiles[$f[0]] = [pscustomobject]@{ Name = $f[0]; Enabled = ($f[1] -eq 'True'); In = $f[2]; Out = $f[3]; LocalRules = $f[4] }
    }
    foreach ($line in @($r.FwActive)) {
        $f = @(([string]$line) -split '\|'); if ($f.Count -lt 3) { continue }
        $name = $f[2]; if ($name -eq 'DomainAuthenticated') { $name = 'Domain' }
        if ($name -and $fw.Active -notcontains $name) { $fw.Active += $name }
    }
    $why = @($Parsed.Errors | Where-Object { $_ -like 'firewall rules:*' })
    if ($why.Count -gt 0) { $fw.RulesRead = $false; $fw.Why = (([string]$why[0]) -replace '^firewall rules:\s*', '') }
    $Parsed.Firewall = $fw
    return $fw
}

function Get-NetworkFirewallRules {
    # The rules kept from a server's firewall, parsed once per reading.  The inbound ones are put where a port finds
    # them at once: ByPort ('TCP|445' -> the rules that name that port and nothing else but ports) and General (the
    # rules for any port, a range of ports or a keyword such as RPC).
    param($Parsed)
    $fw = Get-NetworkFirewall -Parsed $Parsed
    if ($fw.RulesParsed) { return $fw.Rules }
    $n = 0
    $rules = New-Object System.Collections.Generic.List[object]; $general = New-Object System.Collections.Generic.List[object]; $byPort = @{}
    foreach ($line in @($Parsed.Result.FwRules)) {
        $f = ([string]$line).Split('|'); if ($f.Count -lt 14) { continue }
        $proto = $f[5]; if ($proto -eq '6') { $proto = 'TCP' } elseif ($proto -eq '17') { $proto = 'UDP' }
        $profiles = @(foreach ($x in $f[4].Split(',')) { if ($x) { $x } })
        $ports = @(foreach ($x in $f[6].Split(',')) { if ($x) { $x } })
        $any = ($ports.Count -eq 0 -or $ports -contains 'Any')
        # Remote: the addresses the rule is for (none = any address).  Blanket: it names no port, no program and no
        # service, so it is a rule for every port - a block list when it blocks listed addresses.
        $remote = @(foreach ($x in $f[9].Split(',')) { $t = $x.Trim(); if ($t) { $t } })
        if ($remote -contains 'Any') { $remote = @() }
        $r = [pscustomobject]@{
            Index = $n; Name = $f[0]; Group = $f[1]; Direction = $f[2]; Action = $f[3]; Profiles = $profiles; AnyProfile = ($profiles -contains 'Any'); Protocol = $proto
            LocalPorts = $ports; PortsAny = $any; RemotePorts = $f[7]; LocalAddresses = $f[8]; RemoteAddresses = $f[9]; Remote = $remote; Scoped = ($remote.Count -gt 0)
            Program = $f[10]; ProgramLeaf = ($f[10] -replace '^.*[\\/]', ''); Service = $f[11]; Authentication = $f[12]; Source = $f[13]
            Blanket = (($any -or $proto -eq 'Any') -and (-not $f[10] -or $f[10] -eq 'Any') -and (-not $f[11] -or $f[11] -eq 'Any'))
        }
        $rules.Add($r); $n++
        if ($r.Direction -ne 'Inbound' -or $proto -notin 'Any', 'TCP', 'UDP') { continue }
        $numbers = $true; if ($any -or $proto -eq 'Any') { $numbers = $false } else { foreach ($x in $ports) { if ($x -notmatch '^\d+$') { $numbers = $false; break } } }
        if (-not $numbers) { $general.Add($r); continue }
        foreach ($x in $ports) { $k = $proto + '|' + [int]$x; if (-not $byPort.ContainsKey($k)) { $byPort[$k] = New-Object System.Collections.Generic.List[object] }; if (-not $byPort[$k].Contains($r)) { $byPort[$k].Add($r) } }
    }
    foreach ($k in @($byPort.Keys)) { $byPort[$k] = $byPort[$k].ToArray() }   # arrays: @() of a generic list fails on PowerShell 5.1
    $fw.Rules = $rules.ToArray(); $fw.General = $general.ToArray(); $fw.ByPort = $byPort
    $fw.RulesParsed = $true
    return $fw.Rules
}

function Test-FirewallRulePort {
    # Does a rule's list of local ports take in this port?  'yes', 'rpc' (the rule is for the dynamic RPC ports, and
    # this is a TCP port of that range) or 'no'.
    param([string[]]$Spec, [int]$Port, [string]$Protocol = 'TCP')
    if (@($Spec).Count -eq 0) { return 'yes' }
    $rpc = $false
    foreach ($s in @($Spec)) {
        if ($s -eq 'Any') { return 'yes' }
        if ($s -match '^\d+$') { if ([int]$s -eq $Port) { return 'yes' }; continue }
        if ($s -match '^(\d+)-(\d+)$') { if ($Port -ge [int]$Matches[1] -and $Port -le [int]$Matches[2]) { return 'yes' }; continue }
        if ($s -eq 'RPCEPMap') { if ($Port -eq 135 -and $Protocol -eq 'TCP') { return 'yes' }; continue }
        if ($s -eq 'RPC') { if ($Protocol -eq 'TCP' -and $Port -ge (Get-NetworkRoles).DynamicFrom) { $rpc = $true }; continue }
    }
    if ($rpc) { return 'rpc' }
    return 'no'
}

function Get-ListenerRules {
    # The inbound rules in force that apply to a listening port, under one profile: the protocol, the port, the
    # program and the service all fit.  Each comes back with How = 'port' or 'rpc'.
    param($Firewall, $Listener, [string]$ProfileName)
    $proc = $Listener.Process
    $out = @()
    $exact = $Firewall.ByPort[$Listener.Protocol + '|' + $Listener.Port]
    $candidates = $Firewall.General
    if ($exact) { $candidates = @($Firewall.General + $exact | Sort-Object Index) }   # in the order of the rules
    foreach ($r in $candidates) {
        if (-not $r.AnyProfile -and $r.Profiles -notcontains $ProfileName) { continue }
        if ($r.Protocol -ne 'Any' -and $r.Protocol -ne $Listener.Protocol) { continue }
        if ($r.Program -and $r.Program -ne 'Any') {
            if ($r.Program -eq 'System') { if ($Listener.ProcessName -ine 'System') { continue } }
            elseif ($proc -and $proc.Path) { if ($proc.Path -ine $r.Program) { continue } }
            elseif ($r.ProgramLeaf -ine $Listener.ProcessName) { continue }   # the program's path was not read: its file name decides
        }
        if ($r.Service -and $r.Service -ne 'Any') {
            $svc = @(); if ($proc) { $svc = @($proc.ServiceNames) }
            if ($r.Service -eq '*') { if ($svc.Count -eq 0) { continue } }
            elseif ($svc -notcontains $r.Service) { continue }
        }
        $how = 'port'
        if ($r.Protocol -ne 'Any' -and -not $r.PortsAny) { $m = Test-FirewallRulePort -Spec $r.LocalPorts -Port $Listener.Port -Protocol $Listener.Protocol; if ($m -eq 'no') { continue }; if ($m -eq 'rpc') { $how = 'rpc' } }
        $out += [pscustomobject]@{ Rule = $r; How = $how }
    }
    return $out
}

function Get-ListenerFirewall {
    # What Windows Firewall does with a listening port (Resolve-ListenerFirewall), worked out once per reading
    param($Parsed, $Listener)
    if ($Listener.Fw) { return $Listener.Fw }
    $Listener.Fw = Resolve-ListenerFirewall -Parsed $Parsed -Listener $Listener
    return $Listener.Fw
}

function Resolve-ListenerFirewall {
    # What Windows Firewall does with a listening port: Verdict (a word), From (who may connect), Rules (the rules
    # that apply, the blocking ones first), Text (the reasoning, for the page).
    #   Local only        bound to the loopback address: nothing reaches it from the network
    #   Firewall off      the profile in force is switched off
    #   Blocked           a block rule for every address applies, or no allow rule does and the default is to block
    #   Allowed           an allow rule applies (From says for which addresses), or the default is to allow
    #   Not read          the profiles or the rules were not read
    # A block list - a block rule for listed addresses that names no port, program or service - applies to every
    # port alike: it is not among a port's rules, and Get-ServerFirewallSummary says it once for the server.
    param($Parsed, $Listener)
    $empty = @()
    if ($Listener.Local) { return [pscustomobject]@{ Verdict = 'Local only'; From = 'this server only'; Rules = $empty; RuleNames = ''; Text = ('bound to {0}: not reachable from the network' -f $Listener.Where); ByRule = $false } }
    $fw = Get-NetworkFirewall -Parsed $Parsed
    if ($fw.Profiles.Count -eq 0) { return [pscustomobject]@{ Verdict = 'Not read'; From = ''; Rules = $empty; RuleNames = ''; Text = 'the firewall profiles were not read'; ByRule = $false } }
    $null = Get-NetworkFirewallRules -Parsed $Parsed
    $profiles =@(foreach ($a in $fw.Active) { if ($fw.Profiles.Contains($a)) { $a } })
    $assumed = $false
    if ($profiles.Count -eq 0) { $profiles = @($fw.Profiles.Keys); $assumed = $true }
    $states = @(); $rules = @(); $from = @(); $taken = @{}; $kinds = @{}
    foreach ($name in $profiles) {
        $prof = $fw.Profiles[$name]
        if (-not $prof.Enabled) { $states += , @($name, 'off'); $kinds['off'] = $true; continue }
        if (-not $fw.RulesRead) { $states += , @($name, 'unread'); $kinds['unread'] = $true; continue }
        $hit = @(Get-ListenerRules -Firewall $fw -Listener $Listener -ProfileName $name)
        $blockAll = $false; $allow = @()
        foreach ($h in $hit) {
            if ($h.Rule.Action -ne 'Block') { continue }
            # a block list (listed addresses, every port) is not a rule of this port: the server's summary says it once
            if ($h.Rule.Scoped -and $h.Rule.Blanket) { continue }
            if (-not $taken.ContainsKey($h.Rule.Index)) { $taken[$h.Rule.Index] = $true; $rules += $h }
            if (-not $h.Rule.Scoped) { $blockAll = $true }
        }
        foreach ($h in $hit) { if ($h.Rule.Action -eq 'Allow') { $allow += $h; if (-not $taken.ContainsKey($h.Rule.Index)) { $taken[$h.Rule.Index] = $true; $rules += $h } } }
        if ($blockAll) { $states += , @($name, 'blocked'); $kinds['blocked'] = $true; continue }
        if ($allow.Count -gt 0) {
            $states += , @($name, 'allowed'); $kinds['allowed'] = $true
            foreach ($a in $allow) { $ra = Get-FirewallAddressText -Rule $a.Rule -First 4; if ($from -notcontains $ra) { $from += $ra } }
            continue
        }
        if ($prof.In -eq 'Allow') { $states += , @($name, 'default-allow'); $kinds['default-allow'] = $true; $from += 'Any' } else { $states += , @($name, 'default-block'); $kinds['default-block'] = $true }
    }
    $verdict = 'Blocked'; $fromText = ''
    if ($kinds.ContainsKey('off')) { $verdict = 'Firewall off'; $fromText = 'any address' }
    elseif ($kinds.ContainsKey('allowed') -or $kinds.ContainsKey('default-allow')) {
        $verdict = 'Allowed'
        if ($from -contains 'Any') { $fromText = 'any address' }
        else { $first = @(); foreach ($x in $from) { if ($first.Count -lt 3) { $first += $x } }; $fromText = (($first -join '; ') + $(if ($from.Count -gt 3) { ' +{0} more' -f ($from.Count - 3) } else { '' })) }
    }
    elseif ($kinds.ContainsKey('unread')) { $verdict = 'Not read' }
    $say = @(foreach ($s in $states) {
        switch ($s[1]) {
            'off'           { '{0} profile: the firewall is off' -f $s[0] }
            'unread'        { '{0} profile: the rules were not read ({1})' -f $s[0], $fw.Why }
            'blocked'       { '{0} profile: a block rule for every address applies' -f $s[0] }
            'allowed'       { '{0} profile: an allow rule applies' -f $s[0] }
            'default-allow' { '{0} profile: no rule applies and inbound connections are allowed by default' -f $s[0] }
            default         { '{0} profile: no allow rule applies and inbound connections are blocked by default' -f $s[0] }
        }
    })
    if ($assumed) { $say += 'which profile is in force was not read: judged for every profile' }
    $rpc = $false; $ipsec = $false
    foreach ($h in $rules) { if ($h.How -eq 'rpc') { $rpc = $true }; if ($h.Rule.Authentication -and $h.Rule.Authentication -ne 'NotRequired') { $ipsec = $true } }
    if ($rpc) { $say += 'a rule for the dynamic RPC ports is taken to cover this port: it is in that range and the program and service fit' }
    if ($ipsec) { $say += 'a rule that applies asks for an authenticated connection (IPsec): only such connections pass it' }
    $names = @(); foreach ($h in $rules) { if ($names -notcontains $h.Rule.Name) { $names += $h.Rule.Name } }
    # ByRule: blocked because a block rule for every address applies - not because nothing lets it in
    return [pscustomobject]@{ Verdict = $verdict; From = $fromText; Rules = $rules; RuleNames = ($names -join '; '); Text = ($say -join '; '); ByRule = ($verdict -eq 'Blocked' -and $kinds.ContainsKey('blocked')) }
}

function Get-FirewallAddressCount {
    # How many addresses a rule's list names: the ones kept and the "+N more" the check left out
    param($Rule)
    $n = 0
    foreach ($a in @($Rule.Remote)) { if ($a -match '^\+(\d+) more$') { $n += [int]$Matches[1] } else { $n++ } }
    return $n
}

function Get-FirewallAddressText {
    # A rule's remote addresses as text for a table: 'Any'; else the list with a space after each comma, so that it
    # wraps in a cell.  -First: of a list longer than that, how many addresses it has, the first ones, and how many
    # more ('49 addresses: 203.0.113.5, 198.51.100.0/24 +47 more').
    param($Rule, [int]$First = 0)
    $kept = @($Rule.Remote | Where-Object { $_ -and $_ -notmatch '^\+\d+ more$' })
    $count = Get-FirewallAddressCount -Rule $Rule
    if ($count -eq 0) { return 'Any' }
    if ($First -gt 0 -and $count -gt $First) { return ('{0} addresses: {1} +{2} more' -f $count, (@($kept | Select-Object -First $First) -join ', '), ($count - [math]::Min($First, $kept.Count))) }
    return ((@($kept) -join ', ') + $(if ($count -gt $kept.Count) { ' +{0} more' -f ($count - $kept.Count) } else { '' }))
}

function Get-NetworksAddressListLines {
    # The rules of a server whose list of remote addresses is longer than a table cell shows (-Over), each with its
    # whole list, as lines for a page: the name of the rule, what it does, how many addresses, and all of them
    param($Parsed, [int]$Over = 6)
    return @(foreach ($r in @(Get-NetworkFirewallRules -Parsed $Parsed)) {
        $count = Get-FirewallAddressCount -Rule $r
        if ($count -le $Over) { continue }
        '{0} ({1}, {2}, {3} addresses): {4}' -f $r.Name, $r.Direction, $r.Action, $count, (Get-FirewallAddressText -Rule $r)
    })
}

function Test-FirewallRemoteAddress {
    # Does a rule's list of remote addresses take in this IPv4 address?  'yes', 'no', or 'unknown' - a keyword that
    # cannot be worked out from the reading (Internet, Intranet, DNS ...) or a list longer than the check keeps.
    param([string[]]$Spec, [string]$Address, $Parsed = $null)
    if (@($Spec).Count -eq 0) { return 'yes' }
    $n = ConvertTo-IPv4Number $Address
    if ($null -eq $n) { return 'unknown' }
    $unknown = $false
    foreach ($s in @($Spec)) {
        if ($s -eq 'Any') { return 'yes' }
        if ($s -match '^\+\d+ more$') { $unknown = $true; continue }
        if ($s -match ':') { continue }                                   # an IPv6 address or range
        if ($s -match '^\d+\.\d+\.\d+\.\d+$') { if ((ConvertTo-IPv4Number $s) -eq $n) { return 'yes' }; continue }
        if ($s -match '^(\d+\.\d+\.\d+\.\d+)-(\d+\.\d+\.\d+\.\d+)$') {
            $lo = ConvertTo-IPv4Number $Matches[1]; $hi = ConvertTo-IPv4Number $Matches[2]
            if ($null -ne $lo -and $null -ne $hi -and $n -ge $lo -and $n -le $hi) { return 'yes' }
            continue
        }
        if ($s -match '^(\d+\.\d+\.\d+\.\d+)/(\d+\.\d+\.\d+\.\d+|\d+)$') {
            $base = ConvertTo-IPv4Number $Matches[1]; $len = [string]$Matches[2]
            if ($null -eq $base) { continue }
            $prefix = -1
            if ($len.Contains('.')) { $mask = ConvertTo-IPv4Number $len; if ($null -ne $mask) { $prefix = 0; while ($mask -gt 0) { $prefix += [int]($mask % 2); $mask = [long][math]::Floor($mask / 2) } } }
            else { $prefix = [int]$len }
            if ($prefix -lt 0 -or $prefix -gt 32) { continue }
            $size = [long][math]::Pow(2, 32 - $prefix)
            if (($n - ($n % $size)) -eq ($base - ($base % $size))) { return 'yes' }
            continue
        }
        if ($s -eq 'LocalSubnet') {
            if (-not $Parsed) { $unknown = $true; continue }
            foreach ($sn in @($Parsed.Subnets)) { if (Test-IPv4InSubnet -Address $Address -Subnet $sn) { return 'yes' } }
            continue
        }
        if ($s -eq 'DefaultGateway') { if (-not $Parsed) { $unknown = $true } elseif (@($Parsed.Gateways) -contains $Address) { return 'yes' }; continue }
        $unknown = $true                                                  # DNS, DHCP, WINS, Internet, Intranet ...
    }
    if ($unknown) { return 'unknown' }
    return 'no'
}

function Get-FirewallProfilesInForce {
    # The profiles a server's firewall is judged under: the ones in force, or - which is in force not read - all
    param($Firewall)
    $names = @(foreach ($a in $Firewall.Active) { if ($Firewall.Profiles.Contains($a)) { $a } })
    if ($names.Count -eq 0) { $names = @($Firewall.Profiles.Keys) }
    return $names
}

function Resolve-ConnectionFirewall {
    # What Windows Firewall at the listening end does with ONE caller of a listening port: the rules that fit the
    # port and take in one of the caller's addresses - a block list is here only when the caller is on it.
    # Verdict, Rules (the blocking ones first) and Text.  A rule whose addresses cannot be compared (a keyword, a
    # list not kept in full) is counted in the text, not listed.
    param($Parsed, $Listener, [string[]]$Addresses, [string]$Who = '')
    $empty = @()
    $whoText = $Who; if (-not $whoText) { $whoText = (@($Addresses) -join ', ') }
    if ($Listener.Local) { return [pscustomobject]@{ Verdict = 'Local only'; Rules = $empty; Text = ('bound to {0}: not reachable from the network' -f $Listener.Where) } }
    $fw = Get-NetworkFirewall -Parsed $Parsed
    if ($fw.Profiles.Count -eq 0) { return [pscustomobject]@{ Verdict = 'Not read'; Rules = $empty; Text = 'the firewall profiles were not read' } }
    $null = Get-NetworkFirewallRules -Parsed $Parsed
    $block = @(); $allow = @(); $unsure = 0; $taken = @{}; $off = $false; $unread = $false; $defaultAllow = $false
    foreach ($name in @(Get-FirewallProfilesInForce -Firewall $fw)) {
        $prof = $fw.Profiles[$name]
        if (-not $prof.Enabled) { $off = $true; continue }
        if (-not $fw.RulesRead) { $unread = $true; continue }
        if ($prof.In -eq 'Allow') { $defaultAllow = $true }
        foreach ($h in @(Get-ListenerRules -Firewall $fw -Listener $Listener -ProfileName $name)) {
            if ($taken.ContainsKey($h.Rule.Index)) { continue }
            $fit = 'no'
            foreach ($a in @($Addresses)) { $m = Test-FirewallRemoteAddress -Spec $h.Rule.Remote -Address $a -Parsed $Parsed; if ($m -eq 'yes') { $fit = 'yes'; break }; if ($m -eq 'unknown') { $fit = 'unknown' } }
            if ($fit -eq 'no') { continue }
            $taken[$h.Rule.Index] = $true
            if ($fit -eq 'unknown') { $unsure++; continue }
            if ($h.Rule.Action -eq 'Block') { $block += $h } else { $allow += $h }
        }
    }
    $verdict = 'Blocked'; $why = ''
    if ($off) { $verdict = 'Firewall off'; $why = 'the firewall is off for the profile in force' }
    elseif ($unread) { $verdict = 'Not read'; $why = ('the rules were not read ({0})' -f $fw.Why) }
    elseif ($block.Count -gt 0) { $why = ('a block rule takes in {0}' -f $whoText) }
    elseif ($allow.Count -gt 0) { $verdict = 'Allowed'; $why = ('an allow rule takes in {0}' -f $whoText) }
    elseif ($defaultAllow) { $verdict = 'Allowed'; $why = ('no rule takes in {0} and inbound connections are allowed by default' -f $whoText) }
    else { $why = ('no allow rule takes in {0} and inbound connections are blocked by default' -f $whoText) }
    if ($unsure -gt 0) { $why += ('; {0} rule(s) for listed addresses could not be compared with it' -f $unsure) }
    return [pscustomobject]@{ Verdict = $verdict; Rules = @($block) + @($allow); Text = $why }
}

function Get-ServerFirewallSummary {
    # A server's firewall in a few lines, worked out once per reading:
    #   Groups  its listening ports by who may reach them - Reach ('Open to any address', 'Open to 10.1.0.0/16',
    #           'Blocked by a rule', 'Blocked: no rule lets it in', 'Local only' ...), Order, Ports (the listeners),
    #           Rules (the names of the rules that make it so: the allow rules of an open group, the block rules of
    #           'Blocked by a rule')
    #   Lists   the block lists in force: block rules for listed addresses that name no port, program or service
    #   Open, Listed, Blocked, LocalOnly   how many listening ports each
    param($Parsed)
    if ($Parsed.FirewallSummary) { return $Parsed.FirewallSummary }
    $fw = Get-NetworkFirewall -Parsed $Parsed
    $sum = [pscustomobject]@{ Groups = @(); Lists = @(); Open = 0; Listed = 0; Blocked = 0; LocalOnly = 0; Read = ($fw.Profiles.Count -gt 0) }
    if (-not $sum.Read) { $Parsed.FirewallSummary = $sum; return $sum }
    $null = Get-NetworkFirewallRules -Parsed $Parsed
    $groups = [ordered]@{}
    foreach ($l in @($Parsed.Listeners | Sort-Object Protocol, Port)) {
        $f = Get-ListenerFirewall -Parsed $Parsed -Listener $l
        $reach = 'Not read'; $order = 5; $action = ''
        switch ($f.Verdict) {
            'Allowed'      { $action = 'Allow'; if ($f.From -eq 'any address') { $reach = 'Open to any address'; $order = 0; $sum.Open++ } else { $reach = 'Open to ' + $f.From; $order = 1; $sum.Listed++ } }
            'Firewall off' { $reach = 'Open: the firewall is off'; $order = 0; $sum.Open++ }
            'Blocked'      { $sum.Blocked++; if ($f.ByRule) { $reach = 'Blocked by a rule'; $order = 2; $action = 'Block' } else { $reach = 'Blocked: no rule lets it in'; $order = 3 } }
            'Local only'   { $reach = 'Local only'; $order = 4; $sum.LocalOnly++ }
        }
        if (-not $groups.Contains($reach)) { $groups[$reach] = [pscustomobject]@{ Reach = $reach; Order = $order; Ports = (New-Object System.Collections.Generic.List[object]); Rules = (New-Object System.Collections.Generic.List[string]) } }
        $groups[$reach].Ports.Add($l)
        # the rules that make it so: a block rule for listed addresses on an open port is among the port's own rules
        foreach ($h in @($f.Rules)) {
            if (-not $h -or -not $action -or $h.Rule.Action -ne $action) { continue }
            if ($action -eq 'Block' -and $h.Rule.Scoped) { continue }
            if (-not $groups[$reach].Rules.Contains($h.Rule.Name)) { $groups[$reach].Rules.Add($h.Rule.Name) }
        }
    }
    $sum.Groups = @($groups.Values | Sort-Object Order, Reach)
    if ($fw.RulesRead) {
        $inForce = @(Get-FirewallProfilesInForce -Firewall $fw | Where-Object { $fw.Profiles[$_].Enabled })
        $sum.Lists = @(foreach ($r in $fw.General) {
            if ($r.Action -ne 'Block' -or -not $r.Blanket -or -not $r.Scoped) { continue }
            $applies = $r.AnyProfile; foreach ($n in $inForce) { if ($r.Profiles -contains $n) { $applies = $true } }
            if ($applies -and $inForce.Count -gt 0) { $r }
        })
    }
    $Parsed.FirewallSummary = $sum
    return $sum
}

function Get-FirewallPortsText {
    # 'TCP 443 HTTPS, TCP 1433 SQL Server ... +3 more, 7 dynamic port(s) (49152 and up)' - the ports Windows hands
    # out anew at every start are counted, not listed
    param([object[]]$Listeners, [int]$First = 10)
    $dynamic = (Get-NetworkRoles).DynamicFrom
    $named = @(); $high = 0
    foreach ($l in @($Listeners)) { if ($l.Port -ge $dynamic) { $high++ } else { $named += (('{0} {1} {2}' -f $l.Protocol, $l.Port, $l.Service).Trim()) } }
    $text = ((@($named | Select-Object -First $First) -join ', ') + $(if ($named.Count -gt $First) { ' +{0} more' -f ($named.Count - $First) } else { '' }))
    if ($high -gt 0) { $text = (@($text, ('{0} dynamic port(s) ({1} and up)' -f $high, $dynamic)) | Where-Object { $_ }) -join ', ' }
    return $text
}

function Get-NetworksFirewallReachRows {
    # What one server's firewall lets in, as rows: its listening ports by who may reach them, then its block lists
    param($Parsed)
    $sum = Get-ServerFirewallSummary -Parsed $Parsed
    $fw = Get-NetworkFirewall -Parsed $Parsed
    $rows = @(foreach ($g in $sum.Groups) {
        $by = ''
        if ($g.Rules.Count -gt 0) { $by = ((@($g.Rules | Select-Object -First 4) -join '; ') + $(if ($g.Rules.Count -gt 4) { ' +{0} more' -f ($g.Rules.Count - 4) } else { '' })) }
        elseif ($g.Reach -like 'Blocked:*') { $by = 'no allow rule applies and inbound connections are blocked by default' }
        elseif ($g.Reach -eq 'Local only') { $by = 'bound to the loopback address' }
        elseif ($g.Reach -like 'Open to any*') { $by = 'no rule applies and inbound connections are allowed by default' }
        elseif ($g.Reach -like 'Open:*') { $by = 'the profile in force is switched off' }
        elseif ($g.Reach -eq 'Not read') { $by = $fw.Why }
        [pscustomobject]@{ Reach = $g.Reach; Ports = [string]$g.Ports.Count; Which = (Get-FirewallPortsText -Listeners $g.Ports.ToArray()); By = $by; Server = $Parsed.Server }
    })
    foreach ($r in $sum.Lists) {
        $shown = @($r.Remote | Where-Object { $_ -notmatch '^\+\d+ more$' })
        $count = Get-FirewallAddressCount -Rule $r
        $rows += [pscustomobject]@{
            Reach = 'Block list'; Ports = $(if ($r.Protocol -eq 'Any') { 'every port' } else { 'every {0} port' -f $r.Protocol })
            Which = ('{0} address(es): {1}{2}' -f $count, (@($shown | Select-Object -First 6) -join ', '), $(if ($count -gt 6) { ' +{0} more' -f ($count - 6) } else { '' }))
            By = ('{0} ({1})' -f $r.Name, $(if ($r.Source -eq 'GroupPolicy') { 'Group Policy' } else { [string]$r.Source })); Server = $Parsed.Server
        }
    }
    return $rows
}

function Get-NetworksRuleRows {
    # The rules that apply to one listening port of a server, as rows.  -Rules: these instead (the ones that take in
    # one caller, from Resolve-ConnectionFirewall).
    param($Parsed, $Listener, $Rules = $null)
    $f = $null; if ($null -eq $Rules) { $f = Get-ListenerFirewall -Parsed $Parsed -Listener $Listener; $Rules = $f.Rules }
    return @(foreach ($h in @($Rules)) {
        if (-not $h) { continue }
        $r = $h.Rule
        [pscustomobject]@{
            Rule = $r.Name; Action = $r.Action; Profile = ($r.Profiles -join ', '); Protocol = $r.Protocol; 'Local ports' = ($r.LocalPorts -join ', ')
            'Remote addresses' = (Get-FirewallAddressText -Rule $r -First 6); Program = $r.Program; Service = $r.Service; 'Comes from' = $r.Source; Group = $r.Group
        }
    })
}

function Get-NetworksServerRuleRows {
    # Every rule kept from a server's firewall, each with the listening ports of the server it applies to.  'Remote
    # addresses' is what a page shows - of a long list the first six and how many more; 'Remote addresses (all)'
    # is the whole list, for the CSV of the report.
    param($Parsed)
    $applies = @{}
    foreach ($l in @($Parsed.Listeners | Where-Object { -not $_.Local } | Sort-Object Protocol, Port)) {
        foreach ($h in @((Get-ListenerFirewall -Parsed $Parsed -Listener $l).Rules)) {
            if (-not $h) { continue }
            if (-not $applies.ContainsKey($h.Rule.Index)) { $applies[$h.Rule.Index] = @() }
            $applies[$h.Rule.Index] += ('{0} {1}' -f $l.Protocol, $l.Port)
        }
    }
    return @(foreach ($r in @(Get-NetworkFirewallRules -Parsed $Parsed)) {
        $ports = @($applies[$r.Index] | Where-Object { $_ })
        $to = ((@($ports | Select-Object -First 8) -join ', ') + $(if ($ports.Count -gt 8) { ' +{0} more' -f ($ports.Count - 8) } else { '' }))
        if ($r.Direction -eq 'Inbound' -and $r.Blanket -and $r.Scoped -and $r.Action -eq 'Block') { $to = $(if ($r.Protocol -eq 'Any') { 'every port (a block list)' } else { 'every {0} port (a block list)' -f $r.Protocol }) }
        [pscustomobject]@{
            Rule = $r.Name; Direction = $r.Direction; Action = $r.Action; Profile = ($r.Profiles -join ', '); Protocol = $r.Protocol; 'Local ports' = ($r.LocalPorts -join ', ')
            'Remote addresses' = (Get-FirewallAddressText -Rule $r -First 6); Program = $r.Program; Service = $r.Service; 'Comes from' = $r.Source; Group = $r.Group
            'Applies to' = $to; 'Remote addresses (all)' = (Get-FirewallAddressText -Rule $r)
        }
    })
}

# ---------------------------------------------------------------------
#  THE ROWS OF THE TABLES
# ---------------------------------------------------------------------
function Get-NetworksCounts {
    # Per server: how many connections it has with servers of the fleet (to, from) and with addresses outside it
    param($Model)
    $c = @{}
    foreach ($n in $Model.Servers.Keys) { $c[$n] = @{ To = 0; From = 0; Outside = 0 } }
    foreach ($e in $Model.Edges) { if ($c[$e.From]) { $c[$e.From].To++ }; if ($c[$e.To]) { $c[$e.To].From++ } }
    foreach ($o in $Model.Outside) { if ($c[$o.Server]) { $c[$o.Server].Outside++ } }
    return $c
}

function Get-FirewallSummaryText {
    # "Domain: on" - the profile in force and whether the firewall is on there; several adapters, several profiles
    param($Parsed)
    $fw = Get-NetworkFirewall -Parsed $Parsed
    if ($fw.Profiles.Count -eq 0) { return 'not read' }
    $names = @(foreach ($a in $fw.Active) { if ($fw.Profiles.Contains($a)) { $a } })
    if ($names.Count -eq 0) { $names = @($fw.Profiles.Keys) }
    return ((@(foreach ($n in $names) { $n + ': ' + $(if ($fw.Profiles[$n].Enabled) { 'on' } else { 'off' }) })) -join ', ')
}

function Get-NetworksServerRows {
    # The Servers table: one row per server of the group, read or not
    param($Model, [object[]]$GroupRows, [hashtable]$ApplicationsByServer = @{})
    $counts = Get-NetworksCounts -Model $Model
    $rows = New-Object System.Collections.Generic.List[object]
    foreach ($gr in @($GroupRows)) {
        $name = [string]$gr.Server
        $o = [ordered]@{ Server = $name; Group = [string]$gr.Group; 'Last checked' = ''; Addresses = ''; Subnet = ''; Gateway = ''; Listening = ''; 'Fleet connections' = ''; Outside = ''; Firewall = ''; Applications = ''; Result = ''; Cells = @{}; Tip = '' }
        $r = Get-CollectorResult -Name 'Network' -Server $name
        $off = Test-RemoteDisabled -Name $name
        if ($off) { $o.Cells['Server'] = 'LightGray' }
        if (-not $r) {
            $o.Result = 'not checked'; if ($off) { $o.Result = "not checked - marked 'winrm: no': import its self-check results (O/S Patching tab)" }
            $rows.Add([pscustomobject]$o); continue
        }
        $o.'Last checked' = Format-LastChecked $r.Checked; $o.Cells['Last checked'] = Get-ResultAgeColour $r.Checked
        if (-not $r.Reachable) { $o.Result = 'unreachable: ' + $r.Error; $o.Tip = $o.Result; $rows.Add([pscustomobject]$o); continue }
        $p = $Model.Servers[$name]
        if (-not $p) { $o.Result = 'the saved reading could not be understood - check its network again'; $o.Tip = $o.Result; $rows.Add([pscustomobject]$o); continue }
        $v4 = @(foreach ($ad in $p.Adapters) { foreach ($a in $ad.Addresses) { if (-not $a.V6) { $a.Address } } })
        $o.Addresses = ($v4 -join ', '); $o.Subnet = ($p.Subnets -join ', '); $o.Gateway = ($p.Gateways -join ', ')
        $tcp = 0; $udp = 0; foreach ($l in $p.Listeners) { if (-not $l.Local) { if ($l.Protocol -eq 'TCP') { $tcp++ } elseif ($l.Protocol -eq 'UDP') { $udp++ } } }
        $o.Listening = ('{0} TCP, {1} UDP' -f $tcp, $udp)
        $c = $counts[$name]
        if ($c) { $o.'Fleet connections' = ('{0} ingress, {1} egress' -f $c.From, $c.To); $o.Outside = [string]$c.Outside }
        $o.Firewall = Get-FirewallSummaryText -Parsed $p
        if ($ApplicationsByServer.ContainsKey($name)) { $o.Applications = (@($ApplicationsByServer[$name]) -join ', ') }
        $say = @()
        $failed = Get-ResultFailure $r
        if ($failed) { $say += ('LATEST CHECK FAILED at ' + (Format-LastChecked $r.LastAttempt) + ': ' + $failed + ' - the row shows the check of ' + (Format-LastChecked $r.Checked)) }
        if ($p.Errors.Count -gt 0) { $say += ('not read: ' + ((@(foreach ($x in $p.Errors) { ([string]$x -split ':')[0] })) -join ', ') + $(if (Get-UnelevatedNote -Result $r) { ' (not run as administrator)' } else { '' })) }
        if ($p.ConnectionsCut -gt 0) { $say += ('{0} more outgoing connection row(s) than the limit were not kept' -f $p.ConnectionsCut) }
        $o.Result = ($say -join '; '); $o.Tip = $o.Result
        $rows.Add([pscustomobject]$o)
    }
    return $rows.ToArray()
}

function Get-NetworksListenerRows {
    # The listening ports of one server, each with what the firewall does with it
    param($Model, [string]$Server)
    $p = $Model.Servers[$Server]; if (-not $p) { return @() }
    $callers = @{}
    foreach ($c in $p.Seen) { if ($c.Dir -eq 'in') { $k = [string]$c.Port; if (-not $callers.ContainsKey($k)) { $callers[$k] = 0 }; if ($c.Address -eq 'others') { $callers[$k] += $c.Most } else { $callers[$k]++ } } }
    return @(foreach ($l in @($p.Listeners | Sort-Object Protocol, Port)) {
        $f = Get-ListenerFirewall -Parsed $p -Listener $l
        [pscustomobject]@{
            Port = $l.Port; Protocol = $l.Protocol; Software = $l.Software; Service = $l.Service; Role = $l.Role; 'Bound to' = $l.Where; Program = $l.Program
            Account = $(if ($l.Process) { $l.Process.Account } else { '' }); Firewall = $f.Verdict; 'Ingress from' = $f.From; 'Ingress seen' = $(if ($l.Protocol -eq 'TCP') { [string][int]$callers[[string]$l.Port] } else { '' })
            Rules = [string]$f.RuleNames; Reasoning = $f.Text; Server = $Server; Listener = $l
        }
    })
}

function Get-ServerStaticRoutes {
    # A server's routes other than its default route and the subnets it is on, as 'destination via next hop'
    param($Parsed)
    if (-not $Parsed) { return @() }
    return @(foreach ($r in $Parsed.Routes) { if ($r.Kind -eq 'static') { '{0} via {1}' -f $r.Destination, $r.NextHop } })
}

function Get-NetworksSubnetRows {
    # A row per subnet: its servers and the gateways they use there, the servers that are in another subnet too, the
    # static routes its servers have - and the other subnets whose servers call its servers (Ingress from) and
    # that its servers call (Egress to), each with how many connections between servers were seen that way
    # (Get-NetworksSubnetPairs), the most first.  -Places: where the hosts that are in no list stand
    # (Get-NetworksMapHostPlaces) - with it a subnet says how many of them have an address in it, and how many of
    # those are stale records.
    param($Model, $Places = $null)
    $pairs = Get-NetworksSubnetPairs -Model $Model
    $into = @{}; $outOf = @{}
    foreach ($k in $pairs.Keys) {
        $f = ([string]$k).Split('>')
        if (-not $outOf.ContainsKey($f[0])) { $outOf[$f[0]] = New-Object System.Collections.Generic.List[object] }
        if (-not $into.ContainsKey($f[1])) { $into[$f[1]] = New-Object System.Collections.Generic.List[object] }
        $outOf[$f[0]].Add([pscustomobject]@{ Subnet = $f[1]; Count = [int]$pairs[$k] })
        $into[$f[1]].Add([pscustomobject]@{ Subnet = $f[0]; Count = [int]$pairs[$k] })
    }
    $say = {
        param($List)
        if (-not $List) { return '' }
        $sorted = @($List.ToArray() | Sort-Object @{ Expression = 'Count'; Descending = $true }, @{ Expression = { Get-SubnetSortKey $_.Subnet } })
        return ((@($sorted | ForEach-Object { '{0} ({1})' -f $_.Subnet, $_.Count })) -join ', ')
    }
    return @(foreach ($sn in $Model.Subnets) {
        $servers = @($sn.Members | ForEach-Object { $_.Server } | Select-Object -Unique)
        $multi = @($servers | Where-Object { @($Model.Servers[$_].Subnets).Count -gt 1 })
        $static = @(foreach ($s in $servers) { Get-ServerStaticRoutes -Parsed $Model.Servers[$s] }) | Select-Object -Unique
        $others = ''
        if ($Places -and $Places.BySubnet.ContainsKey([string]$sn.Subnet)) {
            $here = @($Places.BySubnet[[string]$sn.Subnet]); $stale = @($here | Where-Object { $_.Stale }).Count
            $others = [string]$here.Count; if ($stale -gt 0) { $others += (' ({0} stale)' -f $stale) }
        }
        [pscustomobject]@{ Subnet = $sn.Subnet; Servers = $servers.Count; 'Hosts in no list' = $others; Gateway = ($sn.Gateways -join ', '); 'Ingress from' = (& $say $into[$sn.Subnet]); 'Egress to' = (& $say $outOf[$sn.Subnet]); 'In two subnets' = ($multi -join ', '); 'Static routes' = (@($static) -join '; '); Which = ($servers -join ', '); Key = $sn.Subnet }
    })
}

function Get-NetworksSubnetMemberRows {
    param($Model, [string]$Subnet)
    $sn = @($Model.Subnets | Where-Object { $_.Subnet -eq $Subnet })[0]; if (-not $sn) { return @() }
    return @(foreach ($m in @($sn.Members | Sort-Object { ConvertTo-IPv4Number $_.Address })) {
        [pscustomobject]@{ Server = $m.Server; Address = $m.Address; Adapter = $(if ($m.Adapter.Name) { $m.Adapter.Name } else { $m.Adapter.Description }); Gateway = ($m.Adapter.Gateways -join ', '); 'Static routes' = (@(Get-ServerStaticRoutes -Parsed $Model.Servers[$m.Server]) -join '; '); Addressing = $m.Adapter.Addressing; 'DNS servers' = ($m.Adapter.Dns -join ', '); 'Other subnets' = (@($Model.Servers[$m.Server].Subnets | Where-Object { $_ -ne $Subnet }) -join ', ') }
    })
}

function Get-NetworksSubnetPairs {
    # 'subnet of the caller>subnet of the listener' -> how many connections between servers were seen going that way.
    # Two servers that share a subnet talk on that link: such a connection crosses nothing and is not counted.
    param($Model)
    $pairs = @{}
    foreach ($e in $Model.Edges) {
        $fs = $Model.Servers[$e.From].Subnets; $ts = $Model.Servers[$e.To].Subnets
        $same = $false; foreach ($a in $fs) { if ($ts -contains $a) { $same = $true; break } }
        if ($same) { continue }
        foreach ($a in $fs) { foreach ($b in $ts) { $k = $a + '>' + $b; $pairs[$k] = 1 + [int]$pairs[$k] } }
    }
    return $pairs
}

function Get-NetworksPortKey {
    # The row of the Listening ports table a listener belongs to: protocol, port and service - and for a port of the
    # dynamic range the protocol and the service only (Windows hands those ports out anew at every start).
    param($Listener)
    if ($Listener.Port -ge (Get-NetworkRoles).DynamicFrom) { return ('{0}|dynamic|{1}' -f $Listener.Protocol, $Listener.Service) }
    return ('{0}|{1:d5}|{2}' -f $Listener.Protocol, $Listener.Port, $Listener.Service)
}

function Get-NetworksPortRows {
    # What listens across the servers shown: one row per protocol, port and service
    param($Model)
    $dynamic = (Get-NetworkRoles).DynamicFrom
    $groups = @{}; $at = @{}
    foreach ($p in $Model.Servers.Values) {
        foreach ($l in $p.Listeners) {
            if ($l.Local) { continue }
            if ($l.Port -ge $dynamic) { $k = $l.Protocol + '|dynamic|' + $l.Service } else { $k = $l.Protocol + '|' + $l.Port.ToString('d5') + '|' + $l.Service }   # (Get-NetworksPortKey)
            $g = $groups[$k]
            if (-not $g) { $g = [pscustomobject]@{ Protocol = $l.Protocol; Port = $l.Port; Dynamic = ($l.Port -ge $dynamic); Service = $l.Service; Role = $l.Role; Software = @(); SoftwareHad = @{}; Servers = (New-Object System.Collections.Generic.List[string]); Had = @{} }; $groups[$k] = $g }
            if (-not $g.Had.ContainsKey($p.Server)) { $g.Had[$p.Server] = $true; $g.Servers.Add($p.Server) }
            if (-not $g.SoftwareHad.ContainsKey($l.Software)) { $g.SoftwareHad[$l.Software] = $true; $g.Software += $l.Software }
            if ($l.Protocol -eq 'TCP') { $at[$p.Server + '|' + $l.Port] = $k }
        }
    }
    $callers = @{}
    foreach ($e in $Model.Edges) { $k = $at[$e.To + '|' + $e.Port]; if ($k) { $callers[$k] = 1 + [int]$callers[$k] } }
    return @(foreach ($k in @($groups.Keys | Sort-Object { $f = @($_ -split '\|', 3); '{0}|{1}|{2}' -f $f[0], $(if ($f[1] -eq 'dynamic') { '99999' } else { $f[1] }), $f[2] })) {
        $g = $groups[$k]
        $first = @(); foreach ($s in $g.Software) { if ($first.Count -lt 3) { $first += $s } }
        [pscustomobject]@{
            Port = $(if ($g.Dynamic) { '{0}+' -f $dynamic } else { [string]$g.Port }); Protocol = $g.Protocol; Service = $g.Service; Role = $g.Role
            Software = (($first -join '; ') + $(if ($g.Software.Count -gt 3) { ' +{0} more' -f ($g.Software.Count - 3) } else { '' }))
            Servers = $g.Servers.Count; 'Ingress (fleet)' = $(if ($g.Protocol -eq 'TCP') { [string][int]$callers[$k] } else { '' }); Which = ($g.Servers -join ', '); Key = $k
        }
    })
}

function Get-NetworksPortServerRows {
    # The servers behind one row of the Listening ports table, each with what its firewall does with the port
    param($Model, [string]$Key)
    $dynamic = (Get-NetworkRoles).DynamicFrom
    return @(foreach ($p in $Model.Servers.Values) {
        $mine = @(foreach ($l in $p.Listeners) {
            if ($l.Local) { continue }
            if ($l.Port -ge $dynamic) { $k = $l.Protocol + '|dynamic|' + $l.Service } else { $k = $l.Protocol + '|' + $l.Port.ToString('d5') + '|' + $l.Service }   # (Get-NetworksPortKey)
            if ($k -eq $Key) { $l }
        })
        if ($mine.Count -gt 1) { $mine = @($mine | Sort-Object Port) }
        foreach ($l in $mine) {
            $f = Get-ListenerFirewall -Parsed $p -Listener $l
            [pscustomobject]@{ Server = $p.Server; Port = $l.Port; 'Bound to' = $l.Where; Software = $l.Software; Program = $l.Program; Account = $(if ($l.Process) { $l.Process.Account } else { '' }); Firewall = $f.Verdict; 'Ingress from' = $f.From; Rules = [string]$f.RuleNames }
        }
    })
}

function Get-NetworksConnectionRows {
    # The connections between servers of the fleet.  -Server: only those of one server; -Among: only those among these.
    param($Model, [string]$Server = '', [string[]]$Among = $null)
    $edges = $Model.Edges
    if ($Server) { $edges = @(); if ($Model.EdgesOf.ContainsKey($Server)) { $edges = $Model.EdgesOf[$Server] } }
    if ($null -ne $Among) { $in = @{}; foreach ($a in $Among) { $in[$a] = $true }; $edges = @(foreach ($e in $edges) { if ($in.ContainsKey($e.From) -and $in.ContainsKey($e.To)) { $e } }) }
    return @(foreach ($e in $edges) {
        $by = 'the ingress end'; if ($e.ByCaller -and $e.ByListener) { $by = 'both ends' } elseif ($e.ByCaller) { $by = 'the egress end' }
        $sw = @(); $from = $Model.Servers[$e.From]
        foreach ($x in $e.Programs) { $n = $x; if ($from -and $from.SoftwareByProgram[$x]) { $n = [string]$from.SoftwareByProgram[$x] }; if ($sw -notcontains $n) { $sw += $n } }
        [pscustomobject]@{
            'Egress from' = $e.From; Program = ($sw -join '; ')
            'Ingress to' = $e.To; Port = $e.Port; Service = $e.Service; Role = $e.Role; Listener = $e.Listener
            'Readings' = $e.Times; 'First seen' = $e.First; 'Last seen' = $e.Last; 'Seen by' = $by; Edge = $e
        }
    })
}

function Get-NetworksOutsideRows {
    # The connections to and from addresses that no server shown has.  -Server: one server's; otherwise one row per
    # address, direction and port with the servers that have it.  -Names: address -> the name known for it (a server
    # of another list, or what DNS gave - Get-SeenAddressNames); the Name of a row is empty where none is known.
    param($Model, [string]$Server = '', [string]$Key = '', [hashtable]$Names = @{})
    if ($Server -or $Key) {
        $list = $Model.Outside
        if ($Server) { $list = @(); if ($Model.OutsideOf.ContainsKey($Server)) { $list = $Model.OutsideOf[$Server] } }
        if ($Key) { $list = @($list | Where-Object { ('{0}|{1}|{2}' -f $_.Address, $_.Dir, $_.Port) -eq $Key }) }
        return @(foreach ($o in $list) {
            [pscustomobject]@{ Server = $o.Server; Direction = $(if ($o.Dir -eq 'out') { 'Egress' } else { 'Ingress' }); Address = $o.Address; Name = [string]$Names[[string]$o.Address]; Port = $o.Port; Service = $o.Service; Program = (Get-ProgramSoftware -Model $Model -Server $o.Server -Program $o.Program); Readings = $o.Times; 'First seen' = $o.First; 'Last seen' = $o.Last }
        })
    }
    $groups = [ordered]@{}
    foreach ($o in $Model.Outside) {
        $k = '{0}|{1}|{2}' -f $o.Address, $o.Dir, $o.Port
        if (-not $groups.Contains($k)) { $groups[$k] = [pscustomobject]@{ Address = $o.Address; Dir = $o.Dir; Port = $o.Port; Service = $o.Service; Servers = @(); Programs = @(); Times = 0; Last = $o.Last } }
        $g = $groups[$k]
        if ($g.Servers -notcontains $o.Server) { $g.Servers += $o.Server }
        $sw = Get-ProgramSoftware -Model $Model -Server $o.Server -Program $o.Program
        if ($g.Programs -notcontains $sw) { $g.Programs += $sw }
        if ($o.Times -gt $g.Times) { $g.Times = $o.Times }
        if ([string]::CompareOrdinal($o.Last, $g.Last) -gt 0) { $g.Last = $o.Last }
    }
    return @(foreach ($k in $groups.Keys) {
        $g = $groups[$k]
        [pscustomobject]@{ Address = $g.Address; Name = [string]$Names[[string]$g.Address]; Direction = $(if ($g.Dir -eq 'out') { 'Egress' } else { 'Ingress' }); Port = $g.Port; Service = $g.Service; Servers = $g.Servers.Count; Program = ((@($g.Programs | Select-Object -First 2) -join '; ') + $(if ($g.Programs.Count -gt 2) { ' +{0} more' -f ($g.Programs.Count - 2) } else { '' })); Readings = $g.Times; 'Last seen' = $g.Last; Which = ($g.Servers -join ', '); Key = $k }
    })
}

function Get-ServerSharesText {
    # The file shares of one server in a few words: their names, 'none', or 'not read yet' - its reading was taken
    # before the check read them, or could not read them.  '' without a reading.
    param($Parsed, [int]$Most = 6)
    if (-not $Parsed) { return '' }
    if (-not $Parsed.SharesRead) { return 'not read yet' }
    $names = @($Parsed.Shares | ForEach-Object { [string]$_.Name })
    if ($names.Count -eq 0) { return 'none' }
    return ((@($names | Select-Object -First $Most) -join ', ') + $(if ($names.Count -gt $Most) { ' +{0} more' -f ($names.Count - $Most) } else { '' }))
}

function Get-NetworksShareRows {
    # The folders the servers shown share: a row per share, with the path it is reached by.  -Server: one server's.
    param($Model, [string]$Server = '')
    $list = @($Model.Servers.Values); if ($Server) { $list = @($Model.Servers[$Server] | Where-Object { $_ }) }
    return @(foreach ($p in $list) {
        foreach ($s in @($p.Shares)) { [pscustomobject]@{ Server = $p.Server; Share = $s.Name; 'UNC path' = $s.Unc; Folder = $s.Folder; Description = $s.Description; Key = $s.Unc } }
    })
}

function Get-NetworksShareInfo {
    # The line beside the heading of the File shares view: how many shares on how many servers, and how many servers
    # have a reading without them - taken before the check read them, or one that could not
    param($Model)
    $shares = 0; $with = 0; $unread = 0; $cut = 0
    foreach ($p in $Model.Servers.Values) {
        if (-not $p.SharesRead) { $unread++; continue }
        if (@($p.Shares).Count -gt 0) { $with++; $shares += @($p.Shares).Count }
        if ($p.SharesCut -gt 0) { $cut++ }
    }
    $text = ('{0} share(s) on {1} server(s)' -f $shares, $with)
    if ($unread -gt 0) { $text += ('; {0} server(s) not read yet - check their network again' -f $unread) }
    if ($cut -gt 0) { $text += ('; {0} server(s) have more shares than the check keeps' -f $cut) }
    return $text
}

function Get-NetworksShareCallerRows {
    # Who was seen connected to the file sharing port (TCP 445) of a server: the servers shown by name, any other
    # address with the name known for it (-Names).  Such a connection is to the file sharing of the server as a whole:
    # the readings do not say which share it was for.
    param($Model, [string]$Server, [hashtable]$Names = @{})
    $rows = [ordered]@{}
    if ($Model.EdgesOf.ContainsKey($Server)) {
        foreach ($e in $Model.EdgesOf[$Server]) {
            if ($e.To -ne $Server -or [int]$e.Port -ne 445) { continue }
            $rows[[string]$e.From] = [pscustomobject]@{ Caller = [string]$e.From; Name = ''; Readings = [int]$e.Times; 'First seen' = [string]$e.First; 'Last seen' = [string]$e.Last }
        }
    }
    if ($Model.OutsideOf.ContainsKey($Server)) {
        foreach ($o in $Model.OutsideOf[$Server]) {
            if ($o.Dir -ne 'in' -or [int]$o.Port -ne 445) { continue }
            $a = [string]$o.Address
            if (-not $rows.Contains($a)) { $rows[$a] = [pscustomobject]@{ Caller = $a; Name = [string]$Names[$a]; Readings = [int]$o.Times; 'First seen' = [string]$o.First; 'Last seen' = [string]$o.Last }; continue }
            $x = $rows[$a]
            if ([int]$o.Times -gt $x.Readings) { $x.Readings = [int]$o.Times }
            if ([string]::CompareOrdinal([string]$o.First, $x.'First seen') -lt 0) { $x.'First seen' = [string]$o.First }
            if ([string]::CompareOrdinal([string]$o.Last, $x.'Last seen') -gt 0) { $x.'Last seen' = [string]$o.Last }
        }
    }
    return @($rows.Values)
}

function Get-NetworksFirewallRows {
    # One row per server: the firewall as it is in force, and what it lets in - how many listening ports are open to
    # any address, open to listed addresses only, or blocked, and the block lists (Get-ServerFirewallSummary)
    param($Model)
    return @(foreach ($p in $Model.Servers.Values) {
        $fw = Get-NetworkFirewall -Parsed $p
        $names = @($fw.Active | Where-Object { $fw.Profiles.Contains($_) })
        $o = [ordered]@{ Server = $p.Server; 'Profile in force' = $(if ($names.Count -gt 0) { $names -join ', ' } elseif ($fw.Profiles.Count -gt 0) { 'not read' } else { '' }); Firewall = ''; 'Inbound default' = ''; 'Outbound default' = ''; 'Open to any address' = ''; 'Open to listed addresses' = ''; Blocked = ''; 'Block lists' = ''; 'Rules in force' = ''; 'Local rules' = ''; Result = '' }
        if ($fw.Profiles.Count -eq 0) { $o.Firewall = 'not read'; $o.Result = ((@($p.Errors | Where-Object { $_ -like 'firewall*' })) -join '; '); [pscustomobject]$o; continue }
        $sum = Get-ServerFirewallSummary -Parsed $p
        $o.'Open to any address' = [string]$sum.Open; $o.'Open to listed addresses' = [string]$sum.Listed; $o.Blocked = [string]$sum.Blocked
        $o.'Block lists' = $(if ($fw.RulesRead) { if ($sum.Lists.Count -eq 0) { 'none' } else { (@($sum.Lists | ForEach-Object { '{0} ({1} addresses)' -f $_.Name, (Get-FirewallAddressCount -Rule $_) }) -join '; ') } } else { '' })
        $use = $names; if ($use.Count -eq 0) { $use = @($fw.Profiles.Keys) }
        $o.Firewall = ((@($use | ForEach-Object { $(if ($fw.Profiles[$_].Enabled) { 'on' } else { 'off' }) }) | Select-Object -Unique) -join ', ')
        $word = { param($v) if ($v -eq 'NotConfigured') { 'Block (not configured)' } else { [string]$v } }
        $o.'Inbound default' = ((@($use | ForEach-Object { & $word $fw.Profiles[$_].In }) | Select-Object -Unique) -join ', ')
        $o.'Outbound default' = ((@($use | ForEach-Object { $v = $fw.Profiles[$_].Out; if ($v -eq 'NotConfigured') { 'Allow (not configured)' } else { [string]$v } }) | Select-Object -Unique) -join ', ')
        $o.'Local rules' = ((@($use | ForEach-Object { $v = [string]$fw.Profiles[$_].LocalRules; if ($v -eq 'False') { 'ignored (Group Policy only)' } else { 'apply' } }) | Select-Object -Unique) -join ', ')
        if ($fw.RulesRead) { $o.'Rules in force' = [string]$fw.Enabled } else { $o.'Rules in force' = 'not read'; $o.Result = 'the rules were not read: ' + $fw.Why }
        if ($fw.Cut -gt 0) { $o.Result = ('{0} more rule(s) than the limit were not kept' -f $fw.Cut) }
        [pscustomobject]$o
    })
}
