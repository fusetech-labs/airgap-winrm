# =====================================================================
#  90-Console-Networks.ps1  -  THE NETWORKS CONSOLE (network, host and application discovery)
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  One tab that shows how the servers of a group hang together: where each is on the network, what listens on it
#  and for whom, which servers talk to which, what goes outside the fleet, what Windows Firewall does with each
#  listening port - which servers are one application - and which hosts are known that no server list names yet.
#  On the left the views; at the top the table of the view; under it the rows behind the line selected there.
#    Servers            one row per server                      under it: its listening ports, each with its firewall verdict
#    Subnets            the subnets, and which call which       under it: the servers of the subnet, with their static routes
#    Listening ports    what listens across the servers         under it: the servers, each with its firewall verdict
#    Connections        server to server, as the checks saw     under it: the firewall rules at the ingress end that take in the caller
#    Outside the fleet  addresses no server shown has, by name  under it: the servers that talk to the address
#    Firewall           what each server's firewall lets in     under it: its listening ports by who may reach them, and its block lists
#    File shares        the folders the servers share, by path  under it: who was seen connected to the server's file sharing port
#    Hosts not in a list  known hosts no group file names       under it: the connections the readings saw with the host
#    Applications       the named ones, then the candidates     under it: the servers of the application, by tier
#      <an application> its ingress, inside it, its egress      under it: the firewall rules at the ingress end that take in the caller
#    Migration          (only when switched on in Settings)     the facts per server and the strategy recorded
#  The Network map (93-Networks-Map.ps1) draws the same data as one picture, in a window of its own.
#  The check (91-Networks-Reading.ps1) reads; nothing on a server is changed, nothing is sent between servers.
#  The applications and the migration facts are in 92-Networks-Applications.ps1; the hosts that are in no list, and
#  how they are added to a group file, in 94-Networks-Hosts.ps1.
# ---------------------------------------------------------------------
#  REVIEW RECORD  -  90-Console-Networks.ps1
#  New in version 2.5.  The console changes nothing on a server.  On this computer it writes the applications
#  file (92-Networks-Applications.ps1), a group file where hosts are added to one (94-Networks-Hosts.ps1), and
#  its report.
#  Full code review of version 2.5, 2026-12-11 (CR22, see CODE-REVIEW.md).  Changed here: on a server's page a
#  firewall profile that is not in force and a route that is not persistent say "no".
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : __________CF____________________   Date : ____________15-12-2026_____________
#  Verdict    : [X] Approved   [ ] Approved with comments   [ ] Changes required
#  Comments   :
#    -
# =====================================================================

function ConvertTo-GridColumns {
    # 'Server:190', 'Result:260*' -> the column list a grid takes (* = the column that takes the width left over)
    param([string[]]$Spec)
    return @(foreach ($s in $Spec) { $f = @($s -split ':'); $w = [string]$f[1]; @{ Name = $f[0]; Width = [int]($w.TrimEnd('*')); Fill = $w.EndsWith('*') } })
}

$script:NetworksCandidateNodes = 12   # so many candidates have a line of their own on the left; the table has them all
$script:NetworksRuleColumns = @('Rule:260', 'Action:60', 'Profile:110', 'Protocol:60', 'Local ports:90', 'Remote addresses:200', 'Program:200', 'Service:90', 'Comes from:90', 'Group:200*')
$script:NetworksViews = [ordered]@{
    Servers      = @{ Text = 'Servers'; Heading = 'SERVERS'; Columns = @('Server:190', 'Group:90', 'Last checked:105', 'Addresses:110', 'Subnet:115', 'Gateway:95', 'Listening:95', 'Fleet connections:110', 'Outside:55', 'Firewall:95', 'Applications:140', 'Result:260*')
                      DetailHeading = 'LISTENING PORTS'; DetailColumns = @('Port:55', 'Protocol:60', 'Service:170', 'Role:130', 'Software:230', 'Bound to:100', 'Account:160', 'Firewall:80', 'Ingress from:130', 'Ingress seen:85', 'Rules:300*') }
    Subnets      = @{ Text = 'Subnets'; Heading = 'SUBNETS'; Columns = @('Subnet:130', 'Servers:60', 'Hosts in no list:110', 'Gateway:110', 'Ingress from:330', 'Egress to:330', 'In two subnets:160', 'Static routes:200', 'Which:400*')
                      DetailHeading = 'SERVERS OF THE SUBNET'; DetailColumns = @('Server:200', 'Address:110', 'Adapter:130', 'Gateway:110', 'Static routes:220', 'Addressing:80', 'DNS servers:200', 'Other subnets:200*') }
    Ports       = @{ Text = 'Listening ports'; Heading = 'LISTENING PORTS'; Columns = @('Port:65', 'Protocol:60', 'Service:190', 'Role:140', 'Software:280', 'Servers:60', 'Ingress (fleet):95', 'Which:400*')
                      DetailHeading = 'SERVERS IT LISTENS ON'; DetailColumns = @('Server:200', 'Port:55', 'Bound to:100', 'Software:230', 'Account:160', 'Firewall:80', 'Ingress from:130', 'Rules:300*') }
    Connections  = @{ Text = 'Connections'; Heading = 'CONNECTIONS BETWEEN THE SERVERS'; Columns = @('Egress from:190', 'Program:200', 'Ingress to:190', 'Port:55', 'Service:170', 'Role:130', 'Listener:200', 'Readings:65', 'First seen:110', 'Last seen:110', 'Seen by:110*')
                      DetailHeading = 'FIREWALL AT THE INGRESS END'; DetailColumns = $script:NetworksRuleColumns }
    Outside      = @{ Text = 'Outside the fleet'; Heading = 'CONNECTIONS OUTSIDE THE FLEET'; Columns = @('Address:105', 'Name:235', 'Direction:65', 'Port:50', 'Service:125', 'Servers:55', 'Program:170', 'Readings:65', 'Last seen:110', 'Which:180*')
                      DetailHeading = 'SERVERS WITH THIS CONNECTION'; DetailColumns = @('Server:200', 'Direction:70', 'Address:120', 'Port:55', 'Service:150', 'Program:230', 'Readings:65', 'First seen:110', 'Last seen:110*') }
    Firewall     = @{ Text = 'Firewall'; Heading = 'WINDOWS FIREWALL IN FORCE'; Columns = @('Server:200', 'Profile in force:110', 'Firewall:65', 'Inbound default:130', 'Outbound default:130', 'Open to any address:125', 'Open to listed addresses:150', 'Blocked:60', 'Block lists:220', 'Rules in force:95', 'Local rules:200', 'Result:300*')
                      DetailHeading = 'WHAT THE FIREWALL LETS IN'; DetailColumns = @('Reach:240', 'Ports:95', 'Which:560', 'By:400*') }
    Shares       = @{ Text = 'File shares'; Heading = 'FILE SHARES'; Columns = @('Server:200', 'Share:170', 'UNC path:340', 'Folder:280', 'Description:300*')
                      DetailHeading = 'SEEN CONNECTED TO THE FILE SHARING PORT (TCP 445)'; DetailColumns = @('Caller:220', 'Name:280', 'Readings:65', 'First seen:110', 'Last seen:110*') }
    Hosts        = @{ Text = 'Hosts not in a list'; Heading = 'HOSTS NOT IN A SERVER LIST'; Columns = @('Host:190', 'Online:110', 'Kind:125', 'Operating system:245', 'Last logon:72', 'Account:58', 'Where:130*', 'Address:95', 'Seen by:70', 'Found in:115')
                      DetailHeading = 'CONNECTIONS THE READINGS SAW'; DetailColumns = @('Server:200', 'Direction:70', 'Address:120', 'Port:55', 'Service:150', 'Program:230', 'Readings:65', 'First seen:110', 'Last seen:110*') }
    Applications = @{ Text = 'Applications'; Heading = 'APPLICATIONS'; Columns = @('Application:200', 'Status:80', 'Servers:60', 'Tiers:200', 'Evidence:300', 'Linked with:320', 'Inside:55', 'Ingress (fleet):95', 'Egress (fleet):90', 'Ingress (outside):110', 'Egress (outside):105', 'Note:200', 'Changed:200', 'Which:300*')
                      DetailHeading = 'SERVERS OF THE APPLICATION'; DetailColumns = @('Server:200', 'Tier:90', 'Listens as:300', 'Addresses:110', 'Subnet:120', 'Ingress (inside):100', 'Egress (inside):95', 'File shares:220', 'Result:150*') }
    App          = @{ Text = ''; Heading = 'APPLICATION'; Columns = @('Where:120', 'Egress from:190', 'Program:200', 'Ingress to:190', 'Port:55', 'Service:170', 'Role:130', 'Readings:65', 'First seen:110', 'Last seen:110*')
                      DetailHeading = 'FIREWALL AT THE INGRESS END'; DetailColumns = $script:NetworksRuleColumns }
    Migration    = @{ Text = 'Migration'; Heading = 'MIGRATION: THE FACTS PER SERVER'; Columns = @('Server:190', 'Group:90', 'Application:160', 'Strategy:100', 'Tier:90', 'Operating system:220', 'Machine:180', 'Processors:75', 'Memory GB:80', 'Disk GB (used of size):140', 'SQL Server:160', 'Web sites:140', 'File shares:180', '.NET Framework:110', 'Products:65', 'Listens as:220', 'Depends on (fleet):260', 'Used by (fleet):180', 'Outside addresses:110', 'Strategy note:200', 'Not read yet:200*')
                      DetailHeading = 'CONNECTIONS OF THE SERVER'; DetailColumns = @('Egress from:190', 'Program:200', 'Ingress to:190', 'Port:55', 'Service:170', 'Role:130', 'Listener:200', 'Readings:65', 'First seen:110', 'Last seen:110*') }
}

function Get-NetworksViewColumns {
    # The columns of a view's table; the Applications table shows the strategy only while the Migration view is on
    param([string]$View, [switch]$Detail)
    $def = $script:NetworksViews[$View]
    if ($Detail) { return @(ConvertTo-GridColumns -Spec $def.DetailColumns) }
    $spec = @($def.Columns)
    if ($View -eq 'Applications' -and $script:Config.NetworksMigration) { $spec = @($spec | ForEach-Object { if ($_ -like 'Note:*') { 'Strategy:100' }; $_ }) }
    return @(ConvertTo-GridColumns -Spec $spec)
}

# ---------------------------------------------------------------------
#  WHAT IS SHOWN
# ---------------------------------------------------------------------
function Get-NetworksGroupRows {
    # (Server, Group) of the group the console shows
    if (-not $script:Gui['NetworksGroupCombo']) { return @() }
    return @(Get-GroupRows -Combo $script:Gui['NetworksGroupCombo'])
}

function Get-NetworksShownModel {
    return (Get-NetworksModel -Servers @(Get-NetworksGroupRows | ForEach-Object { $_.Server }))
}

function Get-NetworksView {
    # The view the tree has selected: @{ Key; App } (Key 'App' = the node of one application)
    $tree = $script:Gui['NetworksTree']
    $tag = 'Servers'; if ($tree -and $tree.SelectedNode -and $tree.SelectedNode.Tag) { $tag = [string]$tree.SelectedNode.Tag }
    if ($tag -like 'App:*') {
        $id = $tag.Substring(4)
        $app = @($script:Gui['NetworksApps'] | Where-Object { $_.Id -eq $id })[0]
        if ($app) { return @{ Key = 'App'; App = $app } }
        return @{ Key = 'Applications'; App = $null }
    }
    return @{ Key = $tag; App = $null }
}

function Get-NetworksPortRuleInfo {
    # The firewall at the ingress end of a connection: the rules that apply to the TCP port of the server AND take in
    # the caller (-From: a server shown, or an address), and the verdict for that caller in words.  Without -From:
    # the rules of the port, whoever calls.
    param($Model, [string]$Server, [int]$Port, [string]$From = '')
    $p = $null; if ($Server) { $p = $Model.Servers[$Server] }
    if (-not $p) { return @{ Rows = @(); Text = $(if ($Server) { 'no reading of ' + $Server } else { 'the ingress end is not a server shown' }) } }
    $l = $p.ListenerAt['TCP|' + $Port]
    if (-not $l) { return @{ Rows = @(); Text = ('nothing listened on TCP {0} of {1} at its last check' -f $Port, $Server) } }
    $addresses = @()
    if ($From) {
        $caller = $Model.Servers[$From]
        if ($caller) { $addresses = @($caller.Addresses | Where-Object { $_ -and $_ -notmatch ':' }) } elseif ($null -ne (ConvertTo-IPv4Number $From)) { $addresses = @($From) }
    }
    if ($addresses.Count -gt 0) {
        $c = Resolve-ConnectionFirewall -Parsed $p -Listener $l -Addresses $addresses -Who $From
        return @{ Rows = @(Get-NetworksRuleRows -Parsed $p -Listener $l -Rules $c.Rules); Text = ('{0} - {1}' -f $c.Verdict, $c.Text) }
    }
    $f = Get-ListenerFirewall -Parsed $p -Listener $l
    return @{ Rows = @(Get-NetworksRuleRows -Parsed $p -Listener $l); Text = ('{0}{1} - {2}' -f $f.Verdict, $(if ($f.From -and $f.Verdict -eq 'Allowed') { ' from ' + $f.From } else { '' }), $f.Text) }
}

function Get-NetworksSelectedApplication {
    # The application the buttons act on: the node's, the row's (Applications), or the named one of the row's server (Migration)
    $v = Get-NetworksView
    if ($v.Key -eq 'App') { return $v.App }
    $row = Get-GridSelectedRow -Grid $script:Gui['NetworksGrid']
    if (-not $row) { return $null }
    if ($v.Key -eq 'Applications') { return @($script:Gui['NetworksApps'] | Where-Object { $_.Id -eq $row.Key })[0] }
    if ($v.Key -eq 'Migration') { return @($script:Gui['NetworksApps'] | Where-Object { -not $_.Candidate -and $_.Servers -contains $row.Server })[0] }
    return $null
}

function Resolve-NetworksTreeWant {
    # The line of the tree to select again: the one selected before - or, where that was a candidate that is gone (its
    # servers changed, or it was confirmed), the application or candidate that has the most of its servers now
    param([string]$Want, [object[]]$Applications)
    if ($Want -notlike 'App:candidate:*') { return $Want }
    if (@($Applications | Where-Object { ('App:' + $_.Id) -eq $Want }).Count -gt 0) { return $Want }
    $was = @($Want.Substring(14).Split(',') | Where-Object { $_ })
    $best = $null; $most = 0
    foreach ($a in @($Applications)) {
        $n = @($a.Servers | Where-Object { $was -contains ([string]$_).ToLowerInvariant() }).Count
        if ($n -gt $most) { $best = $a; $most = $n }
    }
    if ($best) { return ('App:' + $best.Id) }
    return $Want
}

function Update-NetworksTree {
    # The views, and under Applications a node per application - the named ones, then the first candidates (all of
    # them are in the Applications table); the node that was selected stays selected (Resolve-NetworksTreeWant).
    # A named application to review says so, on the colour of something to act on.
    # "Hosts not in a list" stands out - bold, in a violet that goes with the console's colour: it is where an
    # administrator sees what the lists are missing.  (The tree's own font is the bold one and the other lines
    # carry the plain one - a tree measures every line with its own font, so a bold line in a plain tree is cut
    # short.)
    $tree = $script:Gui['NetworksTree']; if (-not $tree) { return }
    $plain = $script:Gui['NetworksTreePlain']
    $standOut = 'DarkViolet'   # the console's Indigo, lighter: Indigo itself reads as black in a line of text
    $want = 'Servers'; if ($tree.SelectedNode -and $tree.SelectedNode.Tag) { $want = [string]$tree.SelectedNode.Tag }
    $want = Resolve-NetworksTreeWant -Want $want -Applications @($script:Gui['NetworksApps'])
    $script:Gui['NetworksFilling'] = $true
    $tree.BeginUpdate()
    try {
        $tree.Nodes.Clear()
        $pick = $null
        foreach ($k in $script:NetworksViews.Keys) {
            if ($k -eq 'App') { continue }
            if ($k -eq 'Migration' -and -not $script:Config.NetworksMigration) { continue }
            $n = $tree.Nodes.Add([string]$script:NetworksViews[$k].Text); $n.Tag = $k
            if ($k -eq 'Hosts') { $n.ForeColor = [System.Drawing.Color]::FromName($standOut) } else { $n.NodeFont = $plain }
            if ($k -eq $want) { $pick = $n }
            if ($k -eq 'Applications') {
                $offered = 0
                foreach ($a in @($script:Gui['NetworksApps'])) {
                    if ($a.Candidate) { $offered++; if ($offered -gt $script:NetworksCandidateNodes -and ('App:' + $a.Id) -ne $want) { continue } }
                    $toReview = (-not $a.Candidate -and @($a.Review).Count -gt 0)
                    $c = $n.Nodes.Add($(if ($a.Candidate) { $a.Name + ' (candidate)' } elseif ($toReview) { $a.Name + ' (to review)' } else { $a.Name })); $c.Tag = 'App:' + $a.Id; $c.NodeFont = $plain
                    if ($a.Candidate) { $c.ForeColor = 'DimGray' } elseif ($toReview) { $c.BackColor = 'Khaki' }
                    if ($c.Tag -eq $want) { $pick = $c }
                }
                $n.Expand()
            }
        }
        if (-not $pick -and $want -like 'App:*') { $pick = @($tree.Nodes | Where-Object { $_.Tag -eq 'Applications' })[0] }
        if (-not $pick) { $pick = $tree.Nodes[0] }
        $tree.SelectedNode = $pick
    } finally { $tree.EndUpdate(); $script:Gui['NetworksFilling'] = $false }
}

function Set-NetworksHeading {
    param($Head, [string]$Title, [string]$Info)
    $Head.Title.Text = $Title; $Head.Info.Text = $Info
    $Head.Info.Left = $Head.Title.PreferredWidth + 18
}

function Set-NetworksGridView {
    # A grid gets the columns of another view: its sort goes with the old ones
    param($Grid, [string]$Signature, [object[]]$Columns)
    if ([string]$Grid.Tag -eq $Signature) { return }
    $script:GridSort.Remove($Grid.GetHashCode())
    Set-GridColumns -Grid $Grid -Columns $Columns
    $Grid.Tag = $Signature
}

function Set-NetworksTicks {
    # Tick all / Untick all act on the table with ticks that is on screen: the hosts in their view, else the servers
    param([bool]$Checked)
    if ((Get-NetworksView).Key -eq 'Hosts') { Set-GridChecks -Grid $script:Gui['NetworksHostGrid'] -Checked $Checked; Update-NetworksHostCount; return }
    Set-GridChecks -Grid $script:Gui['NetworksServerGrid'] -Checked $Checked; Update-NetworksServerCount
}

function Update-NetworksServerCount {
    $g = $script:Gui['NetworksServerGrid']; if (-not $g -or (Get-NetworksView).Key -ne 'Servers') { return }
    $read = @($g.Items | Where-Object { $_.SubItems.Count -gt 3 -and $_.SubItems[3].Text }).Count
    Set-NetworksHeading -Head $script:Gui['NetworksHead'] -Title 'SERVERS' -Info ('{0} shown, {1} ticked, {2} with a reading' -f $g.Items.Count, $g.CheckedItems.Count, $read)
}

function Update-NetworksView {
    # The table of the view selected on the left, then the rows behind its selected line
    $tree = $script:Gui['NetworksTree']; if (-not $tree) { return }
    $v = Get-NetworksView
    $model = $script:Gui['NetworksModelNow']; if (-not $model) { return }
    $apps = @($script:Gui['NetworksApps'])
    $isServers = ($v.Key -eq 'Servers'); $isHosts = ($v.Key -eq 'Hosts')
    $serverGrid = $script:Gui['NetworksServerGrid']; $grid = $script:Gui['NetworksGrid']; $hostGrid = $script:Gui['NetworksHostGrid']
    $serverGrid.Visible = $isServers; $hostGrid.Visible = $isHosts; $grid.Visible = (-not $isServers -and -not $isHosts)
    $script:Gui['NetworksAppBar'].Visible = ($v.Key -in 'Applications', 'App', 'Migration')
    $script:Gui['NetworksHostBar'].Visible = $isHosts
    if ($script:Gui['NetworksStrategyButton']) { $script:Gui['NetworksStrategyButton'].Visible = [bool]$script:Config.NetworksMigration }
    if ($isServers) { Update-NetworksServerCount; Update-NetworksDetail; return }
    if ($isHosts) {
        # a host is a candidate when no list has it: asked of the servers of every list, not only of the group shown
        Update-NetworksAddressNames   # the same names as the Outside the fleet view has
        $script:Gui['NetworksHostModel'] = Get-HostsModel
        Set-GridRows -Grid $hostGrid -Rows @(Get-HostCandidateRows -Model $script:Gui['NetworksHostModel'])
        Update-NetworksHostCount; Update-NetworksDetail; return
    }
    $rows = @()
    switch ($v.Key) {
        'Subnets'      { $rows = @(Get-NetworksSubnetRows -Model $model -Places (Get-NetworksMapHostPlaces -Model $model -Hosts (Get-NetworksMapHosts -Model $model))) }
        'Ports'        { $rows = @(Get-NetworksPortRows -Model $model) }
        'Connections'  { $rows = @(Get-NetworksConnectionRows -Model $model) }
        'Outside'      { Update-NetworksAddressNames; $rows = @(Get-NetworksOutsideRows -Model $model -Names (Get-SeenAddressNames)) }
        'Firewall'     { $rows = @(Get-NetworksFirewallRows -Model $model) }
        'Shares'       { $rows = @(Get-NetworksShareRows -Model $model) }
        'Applications' { $rows = @(Get-ApplicationRows -Model $model -Applications $apps -Migration:([bool]$script:Config.NetworksMigration)) }
        'App'          { $rows = @(Get-ApplicationConnectionRows -Model $model -Application $v.App) }
        'Migration'    { $rows = @(Get-MigrationFactRows -Model $model -GroupRows (Get-NetworksGroupRows) -Applications $apps) }
    }
    $was = $null; $wasKey = ''
    if ($grid.SelectedItems.Count -gt 0) {
        $was = $grid.SelectedItems[0].Text + '|' + $(if ($grid.SelectedItems[0].SubItems.Count -gt 1) { $grid.SelectedItems[0].SubItems[1].Text } else { '' })
        $wasRow = $grid.SelectedItems[0].Tag; if ($wasRow -and $wasRow.PSObject.Properties['Key']) { $wasKey = [string]$wasRow.Key }   # a row that has a key is found again by it
    }
    $signature = $v.Key + $(if ($v.Key -eq 'Applications' -and $script:Config.NetworksMigration) { '+strategy' } else { '' })
    $changedView = ([string]$grid.Tag -ne $signature)
    Set-NetworksGridView -Grid $grid -Signature $signature -Columns (Get-NetworksViewColumns -View $v.Key)
    Set-GridRows -Grid $grid -Rows $rows -CellColourProperty 'Cells'   # the Applications table colours the Status of one to review
    if ($was -and -not $changedView) {
        $again = $null
        if ($wasKey) { foreach ($it in $grid.Items) { if ($it.Tag -and $it.Tag.PSObject.Properties['Key'] -and [string]$it.Tag.Key -eq $wasKey) { $again = $it; break } } }
        if (-not $again) { foreach ($it in $grid.Items) { if (($it.Text + '|' + $(if ($it.SubItems.Count -gt 1) { $it.SubItems[1].Text } else { '' })) -eq $was) { $again = $it; break } } }
        if ($again) { $again.Selected = $true }
    }
    $heading = [string]$script:NetworksViews[$v.Key].Heading
    $info = ('{0} row(s)' -f $rows.Count)
    if ($v.Key -eq 'Shares') { $info = Get-NetworksShareInfo -Model $model }
    if ($v.Key -eq 'App') {
        $heading = 'APPLICATION: ' + $v.App.Name.ToUpperInvariant()
        $info = ('{0}, {1} server(s), {2} connection row(s)' -f (Get-ApplicationStatus -Application $v.App), @($v.App.Servers).Count, $rows.Count)
    }
    Set-NetworksHeading -Head $script:Gui['NetworksHead'] -Title $heading -Info $info
    Update-NetworksDetail
}

function Update-NetworksDetail {
    # The lower table: the rows behind the line selected in the upper one
    $detail = $script:Gui['NetworksDetail']; if (-not $detail) { return }
    $v = Get-NetworksView
    $model = $script:Gui['NetworksModelNow']; if (-not $model) { return }
    $grid = $script:Gui['NetworksGrid']; if ($v.Key -eq 'Servers') { $grid = $script:Gui['NetworksServerGrid'] } elseif ($v.Key -eq 'Hosts') { $grid = $script:Gui['NetworksHostGrid'] }
    $row = Get-GridSelectedRow -Grid $grid
    $heading = [string]$script:NetworksViews[$v.Key].DetailHeading; $info = ''
    $rows = @()
    if ($row) {
        switch ($v.Key) {
            'Servers'      { $rows = @(Get-NetworksListenerRows -Model $model -Server $row.Server); $heading += ': ' + $row.Server; $info = ('{0} row(s)' -f $rows.Count) }
            'Subnets'      { $rows = @(Get-NetworksSubnetMemberRows -Model $model -Subnet $row.Key); $heading += ': ' + $row.Subnet; $info = ('{0} row(s)' -f $rows.Count) }
            'Ports'        { $rows = @(Get-NetworksPortServerRows -Model $model -Key $row.Key); $heading += (': {0} {1}' -f $row.Protocol, $row.Port); $info = ('{0} row(s)' -f $rows.Count) }
            'Connections'  { $x = Get-NetworksPortRuleInfo -Model $model -Server $row.'Ingress to' -Port ([int]$row.Port) -From $row.'Egress from'; $rows = @($x.Rows); $heading += (': {0}, TCP {1}' -f $row.'Ingress to', $row.Port); $info = $x.Text }
            'Outside'      { $rows = @(Get-NetworksOutsideRows -Model $model -Key $row.Key); $heading += ': ' + $row.Address + $(if ($row.Name) { ' - ' + $row.Name } else { '' }); $info = ('{0} row(s)' -f $rows.Count) }
            'Firewall'     { $p = $model.Servers[$row.Server]; if ($p) { $rows = @(Get-NetworksFirewallReachRows -Parsed $p); $info = ('{0} listening port(s)' -f @($p.Listeners).Count) }; $heading += ': ' + $row.Server }
            'Shares'       { $rows = @(Get-NetworksShareCallerRows -Model $model -Server $row.Server -Names (Get-SeenAddressNames)); $heading += ': ' + $row.Server; $info = ('{0} row(s)' -f $rows.Count) }
            'Hosts'        { $rows = @(Get-HostConnectionRows -Model $script:Gui['NetworksHostModel'] -Addresses @($row.Addresses)); $heading += ': ' + $row.Host; $info = ('{0} row(s)' -f $rows.Count) }
            'Applications' { $app = @($script:Gui['NetworksApps'] | Where-Object { $_.Id -eq $row.Key })[0]; if ($app) { $rows = @(Get-ApplicationMemberRows -Model $model -Application $app) }; $heading += ': ' + $row.Application; $info = ('{0} row(s)' -f $rows.Count) }
            'App'          { $x = Get-NetworksPortRuleInfo -Model $model -Server $row.ToServer -Port ([int]$row.Port) -From $row.'Egress from'; $rows = @($x.Rows); $heading += (': {0}, TCP {1}' -f $row.'Ingress to', $row.Port); $info = $x.Text }
            'Migration'    { $rows = @(Get-NetworksConnectionRows -Model $model -Server $row.Server); $heading += ': ' + $row.Server; $info = ('{0} row(s)' -f $rows.Count) }
        }
    }
    Set-NetworksGridView -Grid $detail -Signature $v.Key -Columns (Get-NetworksViewColumns -View $v.Key -Detail)
    Set-GridRows -Grid $detail -Rows $rows
    Set-NetworksHeading -Head $script:Gui['NetworksDetailHead'] -Title $heading -Info $info
}

function Update-NetworksAddressNames {
    # The names of the addresses outside the fleet, for the views that show them: DNS is asked for those not asked yet
    # in this window (Update-HostAddressNames) - a few seconds at most, and never for a public address.
    $keep = [System.Windows.Forms.Cursor]::Current
    try {
        [System.Windows.Forms.Cursor]::Current = [System.Windows.Forms.Cursors]::WaitCursor
        $null = Update-HostAddressNames -Model (Get-HostsModel)
    } catch { Write-PatchLog ("The names of the addresses outside the fleet were not asked: {0}" -f (Get-ShortError $_)) 'WARN' }
    finally { [System.Windows.Forms.Cursor]::Current = $keep }
}

function Update-NetworksConsole {
    # The console from the saved readings: the model of the group shown, the applications, the server table, the view
    if (-not $script:Gui['NetworksTree']) { return }
    $groupRows = @(Get-NetworksGroupRows)
    $model = Get-NetworksModel -Servers @($groupRows | ForEach-Object { $_.Server })
    $script:Gui['NetworksModelNow'] = $model
    $apps = @(Get-ApplicationList -Model $model)
    $script:Gui['NetworksApps'] = $apps
    Update-NetworksTree
    Set-GridRows -Grid $script:Gui['NetworksServerGrid'] -Rows @(Get-NetworksServerRows -Model $model -GroupRows $groupRows -ApplicationsByServer (Get-ApplicationsByServer -Applications $apps)) -CellColourProperty 'Cells' -ToolTipProperty 'Tip'
    Update-NetworksView
}

# ---------------------------------------------------------------------
#  THE WINDOWS FOR AN APPLICATION
# ---------------------------------------------------------------------
function New-ApplicationEditorForm {
    # Name, note and servers of an application.  Returns its state: Form, Name, Note, List, Message, Id, Offered (the
    # servers it offers ticked or to review), and - for a candidate linked with named applications (-PartOf) -
    # NewChoice, PartChoice and PartBox: saved as a new application, or as part of the named one chosen.  Above the
    # servers, Facts says what the application is linked with; a server to review follows its own servers in the
    # list.  The form refuses OK while the name cannot be used or no server is ticked, and says why.
    param($Application = $null, [string[]]$Names = @(), [string[]]$Ticked = @(), [object[]]$PartOf = @())
    $dlg = New-ToolkitDialogForm
    $new = (-not $Application -or $Application.Candidate)
    $dlg.Text = $(if (-not $Application) { 'New application' } elseif ($Application.Candidate) { 'Confirm candidate: ' + $Application.Name } else { 'Application: ' + $Application.Name })
    $dlg.Size = New-Object System.Drawing.Size(640, 620); $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $l1 = New-Object System.Windows.Forms.Label; $l1.Text = 'Name:'; $l1.Location = New-Object System.Drawing.Point(16, 19); $l1.AutoSize = $true
    $name = New-Object System.Windows.Forms.TextBox; $name.Location = New-Object System.Drawing.Point(80, 16); $name.Width = 526; $name.MaxLength = 60
    $l2 = New-Object System.Windows.Forms.Label; $l2.Text = 'Note:'; $l2.Location = New-Object System.Drawing.Point(16, 51); $l2.AutoSize = $true
    $note = New-Object System.Windows.Forms.TextBox; $note.Location = New-Object System.Drawing.Point(80, 48); $note.Width = 526; $note.MaxLength = 200
    if ($Application) { $name.Text = [string]$Application.Name; $note.Text = [string]$Application.Note }
    $dlg.Controls.AddRange(@($l1, $name, $l2, $note))
    $review = @(); if ($Application -and -not $Application.Candidate) { $review = @($Application.Review) }
    $offerApps = @(); if ($Application -and $Application.Candidate) { $offerApps = @($PartOf | Where-Object { $_ }) }
    $top = 84
    $newChoice = $null; $partChoice = $null; $partBox = $null
    if ($offerApps.Count -gt 0) {
        $newChoice = New-Object System.Windows.Forms.RadioButton; $newChoice.Text = 'A new application'; $newChoice.Location = New-Object System.Drawing.Point(16, 84); $newChoice.AutoSize = $true; $newChoice.Checked = $true
        $partChoice = New-Object System.Windows.Forms.RadioButton; $partChoice.Text = 'Part of:'; $partChoice.Location = New-Object System.Drawing.Point(180, 84); $partChoice.AutoSize = $true
        $partBox = New-Object System.Windows.Forms.ComboBox; $partBox.Location = New-Object System.Drawing.Point(250, 81); $partBox.Width = 356; $partBox.DropDownStyle = 'DropDownList'
        foreach ($p in $offerApps) { [void]$partBox.Items.Add([string]$p.Name) }
        $partBox.SelectedIndex = 0
        $dlg.Controls.AddRange(@($newChoice, $partChoice, $partBox))
        $top = 114
    }
    $facts = $null
    $linked = ''; if ($Application) { $linked = Get-ApplicationLinkedText -Application $Application }
    if ($linked) {
        # as tall as its words: a long list of links is cut short (the table says it all), so the line to review shows
        if ($linked.Length -gt 400) { $linked = $linked.Substring(0, 397).TrimEnd() + '...' }
        $said = @('Linked with: ' + $linked)
        if ($review.Count -gt 0) { $said += 'To review: the linked servers in no named application are listed after its own. Tick one to add it; OK keeps the others apart.' }
        $facts = New-Object System.Windows.Forms.Label; $facts.Location = New-Object System.Drawing.Point(16, $top); $facts.Text = ($said -join "`r`n")
        $dlg.Controls.Add($facts)
        $facts.Size = New-Object System.Drawing.Size(590, [Math]::Min(160, $facts.GetPreferredSize((New-Object System.Drawing.Size(590, 0))).Height + 4))
        $top += $facts.Height + 6
    }
    $list = New-TickList -Title 'Servers of the application' -Width 590
    $list.Panel.Dock = 'None'; $list.Panel.Location = New-Object System.Drawing.Point(16, $top); $list.Panel.Size = New-Object System.Drawing.Size(590, (492 - $top))
    $all = @(Get-UniqueNames (@($Ticked) + @($review) + @($Names)))
    Set-TickListNames -State $list -Names $all
    foreach ($n in @($Ticked)) { $list.Ticks[$n] = $true }
    Update-TickListItems -State $list
    $msg = New-Object System.Windows.Forms.Label; $msg.Location = New-Object System.Drawing.Point(16, 500); $msg.Size = New-Object System.Drawing.Size(590, 20); $msg.ForeColor = 'DarkRed'
    $dlg.Controls.AddRange(@($list.Panel, $msg))
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'OK'; Result = 'OK'; Width = 90; Colour = 'LightGreen' }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $dlg.AcceptButton = $bar.Buttons[0]; $dlg.CancelButton = $bar.Buttons[1]; $dlg.ActiveControl = $name
    $offered = @(); if ($Application) { $offered = @(Get-UniqueNames (@($Application.Servers) + @($review))) }
    $state = @{ Form = $dlg; Name = $name; Note = $note; List = $list; Message = $msg; Id = $(if ($new) { '' } else { [string]$Application.Id }); Application = $Application
                AllNames = $all; Offered = $offered; PartOf = $offerApps; NewChoice = $newChoice; PartChoice = $partChoice; PartBox = $partBox; Facts = $facts }
    $dlg.Tag = $state
    if ($partBox) {
        foreach ($c in @($newChoice, $partChoice, $partBox)) { $c.Tag = $state }
        $newChoice.Add_CheckedChanged({ if ($this.Checked) { Set-ApplicationEditorTarget -State $this.Tag } })
        $partChoice.Add_CheckedChanged({ if ($this.Checked) { Set-ApplicationEditorTarget -State $this.Tag } })
        # choosing an application in the box chooses Part of
        $partBox.Add_SelectedIndexChanged({ $st = $this.Tag; if ($st.PartChoice.Checked) { Set-ApplicationEditorTarget -State $st } else { $st.PartChoice.Checked = $true } })
    }
    $dlg.Add_FormClosing({
        if ($this.DialogResult -ne 'OK') { return }
        $st = $this.Tag
        $problem = Get-ApplicationNameProblem -Name $st.Name.Text -Id $st.Id
        if (-not $problem -and @(Get-TickListChecked -State $st.List).Count -eq 0) { $problem = 'Tick at least one server.' }
        if ($problem) { $st.Message.Text = $problem; $_.Cancel = $true }
    })
    return $state
}

function Set-ApplicationEditorTarget {
    # The window of a candidate: a new application - the candidate's name and servers - or part of the named application
    # chosen: its name, note and servers, with the candidate's servers ticked too.  A server offered and left unticked
    # is kept apart from it at OK (Save-ApplicationEditor).
    param($State)
    $cand = $State.Application
    $ticked = @($cand.Servers); $State.Id = ''; $State.Name.Text = [string]$cand.Name; $State.Note.Text = ''
    if ($State.PartChoice -and $State.PartChoice.Checked -and $State.PartBox.SelectedIndex -ge 0) {
        $to = @($State.PartOf)[$State.PartBox.SelectedIndex]
        $ticked = @(Get-UniqueNames (@($to.Servers) + @($cand.Servers))); $State.Id = [string]$to.Id; $State.Name.Text = [string]$to.Name; $State.Note.Text = [string]$to.Note
    }
    Set-TickListNames -State $State.List -Names @(Get-UniqueNames (@($ticked) + @($State.AllNames)))
    foreach ($n in @($State.List.Names)) { $State.List.Ticks[$n] = ($ticked -contains $n) }
    Update-TickListItems -State $State.List
    $State.Offered = $ticked; $State.Message.Text = ''
}

function Save-ApplicationEditor {
    # What OK in the application's window saves: the servers ticked.  A server the window offered - one of its own, a
    # server to review, the candidate's - that is not ticked was looked at and left apart: it is no longer to review.
    param($State)
    $ticked = @(Get-TickListChecked -State $State.List)
    $apart = @($State.Offered | Where-Object { $ticked -notcontains $_ })
    return (Save-Application -Id $State.Id -Name $State.Name.Text -Servers $ticked -Note $State.Note.Text -Reviewed $apart)
}

function Show-ApplicationEditor {
    # Returns the saved record, or $null when the window was cancelled
    param($Application = $null, [string[]]$Names = @(), [string[]]$Ticked = @(), [object[]]$PartOf = @())
    $st = New-ApplicationEditorForm -Application $Application -Names $Names -Ticked $Ticked -PartOf $PartOf
    try {
        if ($st.Form.ShowDialog($script:Gui['Form']) -ne 'OK') { return $null }
        return (Save-ApplicationEditor -State $st)
    } finally { $st.Form.Dispose() }
}

function New-MigrationStrategyForm {
    # The strategy recorded for a named application, and a note on why.  Returns @{ Form; Combo; Note }
    param($Application)
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Migration strategy: ' + $Application.Name
    $dlg.Size = New-Object System.Drawing.Size(520, 290); $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $l1 = New-Object System.Windows.Forms.Label; $l1.Text = 'Strategy:'; $l1.Location = New-Object System.Drawing.Point(16, 19); $l1.AutoSize = $true
    $combo = New-Object System.Windows.Forms.ComboBox; $combo.Location = New-Object System.Drawing.Point(90, 16); $combo.Width = 220; $combo.DropDownStyle = 'DropDownList'
    [void]$combo.Items.Add('not decided'); foreach ($s in $script:MigrationStrategies) { [void]$combo.Items.Add($s) }
    $combo.SelectedItem = $(if ($Application.Strategy -and $script:MigrationStrategies -contains $Application.Strategy) { [string]$Application.Strategy } else { 'not decided' })
    $l2 = New-Object System.Windows.Forms.Label; $l2.Text = 'Note:'; $l2.Location = New-Object System.Drawing.Point(16, 54); $l2.AutoSize = $true
    $note = New-Object System.Windows.Forms.TextBox; $note.Location = New-Object System.Drawing.Point(90, 51); $note.Size = New-Object System.Drawing.Size(396, 130); $note.Multiline = $true; $note.MaxLength = 400; $note.ScrollBars = 'Vertical'
    $note.Text = [string]$Application.StrategyNote
    $dlg.Controls.AddRange(@($l1, $combo, $l2, $note))
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'OK'; Result = 'OK'; Width = 90; Colour = 'LightGreen' }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $dlg.CancelButton = $bar.Buttons[1]; $dlg.ActiveControl = $combo
    return @{ Form = $dlg; Combo = $combo; Note = $note }
}

function Show-MigrationStrategyDialog {
    param($Application)
    $st = New-MigrationStrategyForm -Application $Application
    try {
        if ($st.Form.ShowDialog($script:Gui['Form']) -ne 'OK') { return $null }
        $pick = [string]$st.Combo.SelectedItem; if ($pick -eq 'not decided') { $pick = '' }
        return (Set-ApplicationStrategy -Id $Application.Id -Strategy $pick -Note $st.Note.Text)
    } finally { $st.Form.Dispose() }
}

function Invoke-NetworksApplicationAction {
    # The buttons above the Applications table: New, Confirm (a candidate becomes a named application), Edit, Remove,
    # Map, Strategy
    param([ValidateSet('New', 'Confirm', 'Edit', 'Remove', 'Map', 'Strategy')][string]$What)
    $model = $script:Gui['NetworksModelNow']; if (-not $model) { return }
    $names = @(Get-NetworksGroupRows | ForEach-Object { $_.Server })
    $app = Get-NetworksSelectedApplication
    if ($What -ne 'New' -and -not $app) { Show-GuiNotice 'Select an application first: a row of the Applications table, or its name on the left.'; return }
    if (-not (Test-GuiDialogAllowed 'That window')) { return }
    switch ($What) {
        'New'      { $ticked = @(Get-GridChecked -Grid $script:Gui['NetworksServerGrid']); $null = Show-ApplicationEditor -Names $names -Ticked $ticked }
        'Confirm'  {
            if (-not $app.Candidate) { Show-GuiNotice ("'{0}' is a named application already: Edit application... changes it." -f $app.Name); return }
            $null = Show-ApplicationEditor -Application $app -Names $names -Ticked @($app.Servers) -PartOf @(Get-ApplicationPartOf -Application $app)
        }
        'Edit'     {
            if ($app.Candidate) { Show-GuiNotice 'A candidate is not in the list yet: Confirm candidate... names it, with the servers you tick.'; return }
            $null = Show-ApplicationEditor -Application $app -Names $names -Ticked @($app.Servers)
        }
        'Remove'   {
            if ($app.Candidate) { Show-GuiNotice 'A candidate is not saved, so there is nothing to remove. It goes from the list when its servers are in a named application.'; return }
            if ((Show-PatcherMessage -Text ("Remove the application '{0}' from the list?`n`nOnly the name goes: the servers and their readings stay as they are." -f $app.Name) -Title 'Remove application' -Buttons 'YesNo') -ne 'Yes') { return }
            $null = Remove-Application -Id $app.Id
        }
        'Map'      { Show-NetworksMap -Scope 'An application' -Item ([string]$app.Id) }
        'Strategy' {
            if ($app.Candidate) { Show-GuiNotice 'Confirm the candidate first (Confirm candidate...): a strategy is recorded for a named application.'; return }
            $null = Show-MigrationStrategyDialog -Application $app
        }
    }
}

# ---------------------------------------------------------------------
#  THE PAGE OF ONE SERVER (double-click)
# ---------------------------------------------------------------------
function Get-NetworksDetailsHtml {
    param([string]$Server)
    $r = Get-CollectorResult -Name 'Network' -Server $Server
    if (-not $r) { return (New-DetailsHtml -Title "Network: $Server" -Console 'Networks' -Subtitle 'not checked yet - press "Check network (ticked or all)"') }
    if (-not $r.Reachable) { return (New-DetailsHtml -Title "Network: $Server" -Console 'Networks' -Subtitle ('unreachable: ' + $r.Error)) }
    $names = @(Get-NetworksGroupRows | ForEach-Object { $_.Server }); if ($names -notcontains $Server) { $names += $Server }
    $model = Get-NetworksModel -Servers $names
    $p = $model.Servers[$Server]
    $null = Update-HostAddressNames -Model (Get-HostsModel)   # the names of the addresses outside the fleet: asked once
    $fw = Get-NetworkFirewall -Parsed $p
    $apps = @(Get-SavedApplications | Where-Object { $_.Servers -contains $Server } | ForEach-Object { $_.Name })
    $facts = @(
        @('Checked', $r.Checked.ToString('yyyy-MM-dd HH:mm:ss')), @('Computer', $(if ($p.Fqdn) { $p.Fqdn } else { $p.Computer })),
        @('Addresses', ((@($p.Addresses) -join ', '))), @('Subnets', (@($p.Subnets) -join ', ')), @('Gateway', (@($p.Gateways) -join ', ')),
        @('Firewall', (Get-FirewallSummaryText -Parsed $p)), @('File shares', (Get-ServerSharesText -Parsed $p)), @('Applications', $(if ($apps.Count -gt 0) { $apps -join ', ' } else { 'none named' })))
    $rights = Get-UnelevatedNote -Result $r
    if ($rights) { $facts += , @('Rights', $rights) }
    $listeners = @(Get-NetworksListenerRows -Model $model -Server $Server)
    $profiles = @(foreach ($k in $fw.Profiles.Keys) { $x = $fw.Profiles[$k]; [pscustomobject]@{ Profile = $x.Name; Firewall = $(if ($x.Enabled) { 'on' } else { 'off' }); 'Inbound default' = $x.In; 'Outbound default' = $x.Out; 'Local rules' = $(if ([string]$x.LocalRules -eq 'False') { 'ignored (Group Policy only)' } else { 'apply' }); 'In force' = $(if ($fw.Active -contains $x.Name) { 'yes' } else { 'no' }) } })
    $rules = @(Get-NetworksServerRuleRows -Parsed $p)
    $lists = @(Get-NetworksAddressListLines -Parsed $p)
    $ruleNote = $(if (-not $fw.RulesRead) { 'The rules were not read: ' + $fw.Why } else { ('{0} rule(s) are in force on the server. Kept are those that can say something about a port that listens here: every rule that blocks, and the inbound rules for a listening port, for any port, or for the dynamic RPC ports. {1} other rule(s) are for other ports or for packaged apps{2}.' -f $fw.Enabled, $fw.Other, $(if ($fw.Cut -gt 0) { '; ' + $fw.Cut + ' more than the limit were not kept' } else { '' })) })
    $local = @($model.Local | Where-Object { $_.Server -eq $Server } | ForEach-Object { $l = $p.ListenerAt['TCP|' + $_.Port]; [pscustomobject]@{ Program = (Get-ProgramSoftware -Model $model -Server $Server -Program $_.Program); 'To port' = $_.Port; Listener = $(if ($l) { $l.Software } else { '' }); Service = $(if ($l) { $l.Service } else { '' }); Readings = $_.Times; 'First seen' = $_.First; 'Last seen' = $_.Last } })
    $adapters = @($p.Adapters | ForEach-Object { [pscustomobject]@{ Adapter = $(if ($_.Name) { $_.Name } else { $_.Description }); Description = $_.Description; MAC = $_.Mac; Addressing = $_.Addressing; Addresses = (@($_.Addresses | ForEach-Object { '{0}/{1}' -f $_.Address, $_.Prefix }) -join ', '); Gateway = ($_.Gateways -join ', '); 'DNS servers' = ($_.Dns -join ', '); 'DNS suffix' = $_.Suffix } })
    $routes = @($p.Routes | Sort-Object Prefix, Destination | ForEach-Object { [pscustomobject]@{ Destination = $_.Destination; 'Next hop' = $(if ($_.NextHop -eq '0.0.0.0') { 'on the link' } else { $_.NextHop }); Kind = $_.Kind; Metric = $_.Metric; Persistent = $(if ($_.Persistent) { 'yes' } else { 'no' }); Interface = $_.Interface } })
    $sites = @($p.Sites | ForEach-Object { [pscustomobject]@{ Site = $_.Name; Bindings = $_.BindingText; 'Application pool' = $_.Pool; Folder = $_.Folder; Applications = ($_.Applications -join ', '); 'Starts by itself' = $_.AutoStart } })
    $urls = @($p.Urls | ForEach-Object { $u = $_; [pscustomobject]@{ Address = $u.Url; Program = ((@($u.Pids | ForEach-Object { $o = $p.Processes[$_]; if ($o) { $o.Software } }) | Select-Object -Unique) -join '; ') } })
    $shareNote = 'The folders shared on this server, each with the path it is reached by. The administrative shares of Windows (C$, ADMIN$), printers and pipes are not listed.'
    if (-not $p.SharesRead) { $shareNote = 'Not read yet: this reading was taken before the check read the file shares, or it could not read them (see Not read below). Check the network of this server again.' }
    elseif ($p.SharesCut -gt 0) { $shareNote += (' {0} more share(s) than the check keeps are not listed.' -f $p.SharesCut) }
    $sections = @(
        @{ Heading = 'Windows Firewall: what it lets in'; Rows = @(Get-NetworksFirewallReachRows -Parsed $p); Columns = @('Reach', 'Ports', 'Which', 'By'); Note = 'The listening ports by who may reach them under the profile in force, then the block lists: a block rule for listed addresses that names no port, program or service applies to every port alike, and is said here once. Worked out from the rules, not tested from the network.' },
        @{ Heading = 'Listening ports'; Rows = $listeners; Columns = @('Port', 'Protocol', 'Service', 'Role', 'Software', 'Bound to', 'Program', 'Account', 'Firewall', 'Ingress from', 'Ingress seen', 'Rules', 'Reasoning'); Note = ('Firewall: what Windows Firewall does with a connection to the port under the profile in force - worked out from the rules, not tested from the network. Rules: the rules for this port, its program or its service; a block list is not among them. UDP ports from {0} on are counted, not listed: {1}.' -f (Get-NetworkRoles).DynamicFrom, $p.UdpDynamic)
           Widths = @{ Port = '5%'; Protocol = '6%'; Service = '8%'; Role = '9%'; Software = '9%'; 'Bound to' = '7%'; Program = '10%'; Account = '8%'; Firewall = '6%'; 'Ingress from' = '7%'; 'Ingress seen' = '6%'; Rules = '8%'; Reasoning = '11%' }; SoftBreak = @('Program', 'Account') },
        @{ Heading = 'Windows Firewall: the profiles'; Rows = $profiles; Columns = @('Profile', 'Firewall', 'Inbound default', 'Outbound default', 'Local rules', 'In force') },
        @{ Heading = 'Windows Firewall: the rules kept'; Rows = $rules; Columns = @('Rule', 'Direction', 'Action', 'Profile', 'Protocol', 'Local ports', 'Remote addresses', 'Program', 'Service', 'Comes from', 'Applies to'); Note = $ruleNote
           Widths = @{ Rule = '15%'; Direction = '7%'; Action = '6%'; Profile = '7%'; Protocol = '7%'; 'Local ports' = '7%'; 'Remote addresses' = '18%'; Program = '10%'; Service = '7%'; 'Comes from' = '8%'; 'Applies to' = '8%' }; SoftBreak = @('Program'); NoWrap = @('Direction', 'Action', 'Protocol') },   # the widths add up to 100: the table is as wide as the page, whatever a cell holds
        @{ Heading = 'Windows Firewall: the long address lists'; Lines = $lists; Note = 'The rules whose list of remote addresses is longer than the table above shows, each with its whole list.' },
        @{ Heading = 'Connections with servers of the fleet'; Rows = @(Get-NetworksConnectionRows -Model $model -Server $Server); Columns = @('Egress from', 'Program', 'Ingress to', 'Port', 'Service', 'Role', 'Listener', 'Readings', 'First seen', 'Last seen', 'Seen by'); Note = ('What the checks saw open at the moment they ran, added up over the last {0} days. Readings = in how many checks the connection was there.' -f $script:Config.NetworksKeepDays) },
        @{ Heading = 'Connections with addresses outside the fleet'; Rows = @(Get-NetworksOutsideRows -Model $model -Server $Server -Names (Get-SeenAddressNames)); Columns = @('Direction', 'Address', 'Name', 'Port', 'Service', 'Program', 'Readings', 'First seen', 'Last seen'); Note = 'An address that no server of the group shown has. A server of another group is such an address until its group is shown with this one ((all groups)). Name: the server of another group, else the name DNS has for an address of this network - a public address is not asked.' },
        @{ Heading = 'Connections inside the server'; Rows = $local; Columns = @('Program', 'To port', 'Listener', 'Service', 'Readings', 'First seen', 'Last seen') },
        @{ Heading = 'Adapters'; Rows = $adapters; Columns = @('Adapter', 'Description', 'MAC', 'Addressing', 'Addresses', 'Gateway', 'DNS servers', 'DNS suffix') },
        @{ Heading = 'Routes (IPv4)'; Rows = $routes; Columns = @('Destination', 'Next hop', 'Kind', 'Metric', 'Persistent', 'Interface') },
        @{ Heading = 'Web sites (IIS)'; Rows = $sites; Columns = @('Site', 'Bindings', 'Application pool', 'Folder', 'Applications', 'Starts by itself') },
        @{ Heading = 'Web addresses HTTP.sys answers'; Rows = $urls; Columns = @('Address', 'Program') },
        @{ Heading = 'File shares'; Rows = @(Get-NetworksShareRows -Model $model -Server $Server); Columns = @('Share', 'UNC path', 'Folder', 'Description'); Note = $shareNote },
        @{ Heading = 'Not read'; Lines = @($p.Errors); Note = 'What the Network collector could not read on this server.' })
    if ($lists.Count -eq 0) { $sections = @($sections | Where-Object { $_.Heading -ne 'Windows Firewall: the long address lists' }) }   # a heading only where a list is that long
    return (New-DetailsHtml -Title "Network: $Server" -Subtitle 'what listens, for whom, and what the firewall does with it - then the connections, the adapters and the routes' -Console 'Networks' -Facts $facts -Sections $sections)
}

# ---------------------------------------------------------------------
#  THE REPORT
# ---------------------------------------------------------------------
function Export-NetworksReport {
    $groupRows = @(Get-NetworksGroupRows)
    $model = Get-NetworksModel -Servers @($groupRows | ForEach-Object { $_.Server })
    $apps = @(Get-ApplicationList -Model $model)
    $summary = @(Get-NetworksServerRows -Model $model -GroupRows $groupRows -ApplicationsByServer (Get-ApplicationsByServer -Applications $apps))
    $members = @(foreach ($sn in $model.Subnets) { foreach ($m in @(Get-NetworksSubnetMemberRows -Model $model -Subnet $sn.Subnet)) { $m | Add-Member -NotePropertyName Subnet -NotePropertyValue $sn.Subnet -PassThru } })
    $listeners = @(foreach ($s in $model.Servers.Keys) { Get-NetworksListenerRows -Model $model -Server $s })
    $rules = @(foreach ($s in $model.Servers.Keys) { foreach ($x in @(Get-NetworksServerRuleRows -Parsed $model.Servers[$s])) { $x | Add-Member -NotePropertyName Server -NotePropertyValue $s -PassThru } })
    $null = Update-HostAddressNames -Model (Get-HostsModel)   # the names of the addresses outside the fleet: asked once
    $seenNames = Get-SeenAddressNames
    $outside = @(foreach ($s in $model.Servers.Keys) { Get-NetworksOutsideRows -Model $model -Server $s -Names $seenNames })
    $appMembers = @(foreach ($a in $apps) { foreach ($m in @(Get-ApplicationMemberRows -Model $model -Application $a)) { $m | Add-Member -NotePropertyName Application -NotePropertyValue $a.Name -PassThru } })
    $appConn = @(foreach ($a in $apps) { foreach ($m in @(Get-ApplicationConnectionRows -Model $model -Application $a)) { $m | Add-Member -NotePropertyName Application -NotePropertyValue $a.Name -PassThru } })
    $notes = @(
        ('Connections are what each check saw open at the moment it ran, added up over the checks of the last {0} days. A link that was never open during a check is not here; one check is one moment.' -f $script:Config.NetworksKeepDays),
        'Firewall verdicts are worked out from the rules in force on each server under its profile in force. Nothing was sent between the servers to test them. A block list - a block rule for listed addresses that names no port, program or service - is said once per server, not as a rule of every port.',
        'A candidate is what the readings say may be an application: Evidence says what it rests on. It is not in the list of applications until an administrator confirms it.',
        ('Hosts not in a server list: the computer accounts of the directory, and the addresses the readings saw in a private range (or one the Settings tab names as used inside) or a subnet of the fleet, that no group file names - whatever group is shown ({0}). Online: what the host answered when Find hosts asked it - a ping, and a connection to its WinRM port. What Find hosts read is kept for as long as the window is open: a report made in another window has the addresses the readings saw, and not the accounts of the directory. The maps draw these hosts too - in their subnet, the stale records grey.' -f (Get-HostDiscoveryText)),
        ('File shares: {0}. A share is listed with the path it is reached by - the name the server has in its list, then the share; the administrative shares of Windows (C$, ADMIN$), printers and pipes are not read.' -f (Get-NetworksShareInfo -Model $model)),
        ('{0} server(s) shown, {1} with a reading; {2} subnet(s); {3} connection(s) between servers shown; {4} connection row(s) outside the fleet; {5} application(s) named, {6} candidate(s).' -f $groupRows.Count, $model.Servers.Count, $model.Subnets.Count, $model.Edges.Count, $model.Outside.Count, @($apps | Where-Object { -not $_.Candidate }).Count, @($apps | Where-Object { $_.Candidate }).Count))
    $reach = @(foreach ($s in $model.Servers.Keys) { Get-NetworksFirewallReachRows -Parsed $model.Servers[$s] })
    $sections = @()
    $others = Get-NetworksMapHosts -Model $model      # the hosts in no list: read once for the maps and the Subnets table
    $bmp = New-NetworksMapBitmap -Model $model -Applications $apps -Hosts $others
    try { $sections += @{ Name = 'Network map: everything'; Html = (ConvertTo-PictureHtml -Bitmap $bmp -Caption 'From the addresses outside the fleet that call in, through the subnets and their servers - with the hosts that are in no server list - to the addresses outside the fleet that are called') } } finally { $bmp.Dispose() }
    $sections += @{ Name = 'Subnets'; Rows = @(Get-NetworksSubnetRows -Model $model -Places (Get-NetworksMapHostPlaces -Model $model -Hosts $others)); Columns = @('Subnet', 'Servers', 'Hosts in no list', 'Gateway', 'Ingress from', 'Egress to', 'In two subnets', 'Static routes', 'Which') }
    $sections += @{ Name = 'Subnet members'; Rows = $members; Columns = @('Subnet', 'Server', 'Address', 'Adapter', 'Gateway', 'Static routes', 'Addressing', 'DNS servers', 'Other subnets') }
    $sections += @{ Name = 'Listening ports across the servers'; Rows = @(Get-NetworksPortRows -Model $model); Columns = @('Port', 'Protocol', 'Service', 'Role', 'Software', 'Servers', 'Ingress (fleet)', 'Which') }
    $sections += @{ Name = 'Listening ports by server'; Rows = $listeners; Columns = @('Server', 'Port', 'Protocol', 'Service', 'Role', 'Software', 'Bound to', 'Program', 'Account', 'Firewall', 'Ingress from', 'Ingress seen', 'Rules', 'Reasoning')
                    Widths = @{ Server = '10%'; Port = '4%'; Protocol = '5%'; Service = '7%'; Role = '8%'; Software = '8%'; 'Bound to' = '6%'; Program = '9%'; Account = '8%'; Firewall = '5%'; 'Ingress from' = '7%'; 'Ingress seen' = '5%'; Rules = '8%'; Reasoning = '10%' }; SoftBreak = @('Server', 'Program', 'Account') }
    $sections += @{ Name = 'Windows Firewall in force'; Rows = @(Get-NetworksFirewallRows -Model $model); Columns = @('Server', 'Profile in force', 'Firewall', 'Inbound default', 'Outbound default', 'Open to any address', 'Open to listed addresses', 'Blocked', 'Block lists', 'Rules in force', 'Local rules', 'Result') }
    $sections += @{ Name = 'What each firewall lets in'; Rows = $reach; Columns = @('Server', 'Reach', 'Ports', 'Which', 'By') }
    # the page: the columns that fit it, a long list of addresses by its first six; the CSV: these, the rule's group and the whole list
    $ruleColumns = @('Server', 'Rule', 'Direction', 'Action', 'Profile', 'Protocol', 'Local ports', 'Remote addresses', 'Program', 'Service', 'Comes from', 'Applies to')
    $sections += @{ Name = 'Firewall rules kept'; Rows = $rules; Columns = @($ruleColumns + @('Group', 'Remote addresses (all)')); PageColumns = $ruleColumns
                    Widths = @{ Server = '10%'; Rule = '14%'; Direction = '6%'; Action = '5%'; Profile = '6%'; Protocol = '6%'; 'Local ports' = '7%'; 'Remote addresses' = '17%'; Program = '10%'; Service = '6%'; 'Comes from' = '7%'; 'Applies to' = '6%' }; SoftBreak = @('Server', 'Program'); NoWrap = @('Direction', 'Action', 'Protocol') }
    $sections += @{ Name = 'File shares'; Rows = @(Get-NetworksShareRows -Model $model); Columns = @('Server', 'Share', 'UNC path', 'Folder', 'Description') }
    $sections += @{ Name = 'Connections between the servers'; Rows = @(Get-NetworksConnectionRows -Model $model); Columns = @('Egress from', 'Program', 'Ingress to', 'Port', 'Service', 'Role', 'Listener', 'Readings', 'First seen', 'Last seen', 'Seen by') }
    $sections += @{ Name = 'Connections outside the fleet'; Rows = $outside; Columns = @('Server', 'Direction', 'Address', 'Name', 'Port', 'Service', 'Program', 'Readings', 'First seen', 'Last seen') }
    $sections += @{ Name = 'Hosts not in a server list'; Rows = @(Get-HostCandidateRows -Model (Get-HostsModel)); Columns = @('Host', 'Online', 'Kind', 'Operating system', 'Last logon', 'Account', 'Where', 'Address', 'Seen by', 'Found in') }
    $sections += @{ Name = 'Applications'; Rows = @(Get-ApplicationRows -Model $model -Applications $apps -Migration:([bool]$script:Config.NetworksMigration)); Columns = @(@('Application', 'Status', 'Servers', 'Tiers', 'Evidence', 'Linked with', 'Inside', 'Ingress (fleet)', 'Egress (fleet)', 'Ingress (outside)', 'Egress (outside)') + $(if ($script:Config.NetworksMigration) { @('Strategy') } else { @() }) + @('Note', 'Changed', 'Which')) }
    $sections += @{ Name = 'Application servers'; Rows = $appMembers; Columns = @('Application', 'Server', 'Tier', 'Listens as', 'Addresses', 'Subnet', 'Ingress (inside)', 'Egress (inside)', 'File shares', 'Result') }
    $sections += @{ Name = 'Application connections'; Rows = $appConn; Columns = @('Application', 'Where', 'Egress from', 'Program', 'Ingress to', 'Port', 'Service', 'Role', 'Readings', 'First seen', 'Last seen') }
    # the map of each application: the named ones first, then the candidates
    $drawn = 0
    foreach ($a in $apps) {
        if ($drawn -ge 20) { $notes += ('The maps of the first 20 applications are in this page; the others are drawn from the console (Application map).'); break }
        $bmp = New-NetworksMapBitmap -Model $model -Applications $apps -Scope 'An application' -Item ([string]$a.Id) -Hosts $others
        try { $sections += @{ Name = ($(if ($a.Candidate) { 'Candidate: ' } else { 'Application: ' }) + $a.Name); Html = (ConvertTo-PictureHtml -Bitmap $bmp -Caption ('Who calls ' + $a.Name + ', its servers by tier, what it calls')) } } finally { $bmp.Dispose() }
        $drawn++
    }
    if ($script:Config.NetworksMigration) {
        $sections += @{ Name = 'Migration facts'; Rows = @(Get-MigrationFactRows -Model $model -GroupRows $groupRows -Applications $apps); Columns = @('Server', 'Group', 'Application', 'Strategy', 'Tier', 'Operating system', 'Machine', 'Processors', 'Memory GB', 'Disk GB (used of size)', 'SQL Server', 'Web sites', 'File shares', '.NET Framework', 'Products', 'Listens as', 'Depends on (fleet)', 'Used by (fleet)', 'Outside addresses', 'Strategy note', 'Not read yet') }
    }
    return (Export-ConsoleReport -Console 'Networks' -Title 'Networks and applications' -Summary $summary -SummaryColumns @('Server', 'Group', 'Last checked', 'Addresses', 'Subnet', 'Gateway', 'Listening', 'Fleet connections', 'Outside', 'Firewall', 'Applications', 'Result') -Notes $notes -Sections $sections)
}

# ---------------------------------------------------------------------
#  HELP
# ---------------------------------------------------------------------
function Get-NetworksHelpHtml {
    $sections = @()
    $sections += @{ Heading = 'What the check reads'; Lines = @(
        'Check network reads, on each server and read-only: the adapters and their addresses, the IPv4 routes, what listens on which port, the connections open at that moment, the program behind each (its product, its services, its account), the web addresses HTTP.sys answers, the sites of the web server, the folders the server shares, and Windows Firewall as it is in force.',
        'Nothing is sent between the servers and nothing is left running on them. One check is one moment: the connections of every check are added up in the saved results, so a link that is open only now and then is there after a few checks.',
        ('A connection that was not seen again for {0} days goes from the list (Settings tab, Networks).' -f $script:Config.NetworksKeepDays),
        'The connection of the check itself - from this computer to the remote management port of the server - is left out.',
        'A server answers for itself only. A connection to an address that no server of the group shown has is listed under Outside the fleet - choose (all groups) to see the servers of every group as one fleet.') }
    $sections += @{ Heading = 'The views'; Html = (New-HelpTable -Headers @('View', 'The table', 'Under it, for the selected line') -Rows @(
        @((Get-HelpCell 'Servers'), 'One row per server: addresses, subnet, gateway, how much listens, its connections, its firewall. Double-click a server for its page.', 'Its listening ports, each with what the firewall does with it'),
        @((Get-HelpCell 'Subnets'), 'The subnets the servers are in, with the gateways the servers use there. Hosts in no list: how many of the hosts that no group file names have an address in the subnet, and how many of those are stale records. Ingress from: the other subnets whose servers call servers of this one; Egress to: the ones its servers call - each with how many connections between servers were seen that way, the most first.', 'The servers of the subnet, each with its static routes'),
        @((Get-HelpCell 'Listening ports'), 'What listens across the servers, by port and service. The ports Windows hands out anew at every start (49152 and up) are one row per service.', 'The servers it listens on, each with its firewall verdict'),
        @((Get-HelpCell 'Connections'), 'Server to server: the server a connection leaves (Egress from), the server and port it arrives at (Ingress to), in how many checks, first and last seen.', 'The firewall at the ingress end for this caller: its verdict, and the rules for the port that take in the caller''s address'),
        @((Get-HelpCell 'Outside the fleet'), 'Connections with addresses that no server shown has: Ingress = the address calls a server, Egress = a server calls the address. Name: the server of another group, else the name DNS has for an address of this network - asked by itself, once; a public address is not asked.', 'The servers that have the connection'),
        @((Get-HelpCell 'Firewall'), 'Per server, what its firewall lets in: the profile in force, the defaults, how many listening ports are open to any address, open to listed addresses only, or blocked, and its block lists.', 'Its listening ports by who may reach them, with the rules behind each, then its block lists'),
        @((Get-HelpCell 'File shares'), 'The folders the servers share, a row per share: the path it is reached by (UNC path), the folder behind it, its description. The administrative shares of Windows (C$, ADMIN$), printers and pipes are not listed. A server checked before the check read the shares has none here until it is checked again - the line beside the heading counts those. Double-click a row for the page of the server.', 'Who was seen connected to the file sharing port (TCP 445) of the server: a connection is to the file sharing as a whole, not to one share'),
        @((Get-HelpCell 'Hosts not in a list'), 'The servers and workstations that are known and that no group file names: the computer accounts of the directory, and the addresses the readings saw. Whatever group is shown, a host is here only when no list has it. Double-click a host for its page: what it is, its addresses and where they lie, whether it answered, which listed servers saw it and on which ports.', 'The connections the readings saw with the host'),
        @((Get-HelpCell 'Applications'), 'The applications named here, then the candidates: what the readings say may be an application, with what that rests on (Evidence) and the servers outside it that it is linked with (Linked with).', 'The servers of the application, by tier'),
        @((Get-HelpCell 'an application'), 'Its connections in the order traffic takes: ingress from outside the fleet and from other servers of the fleet, inside the application, egress to other servers and to outside the fleet.', 'The firewall at the ingress end for this caller'))) }
    $sections += @{ Heading = 'The Firewall column of a listening port'; Note = 'Worked out from the rules in force on the server under its profile in force. It is what the server''s own firewall does - a firewall on the network between two servers is not known here.'; Html = (New-HelpTable -Headers @('Value', 'It means') -Rows @(
        @((Get-HelpCell 'Allowed'), 'An allow rule applies to the port, the program and the service behind it - Ingress from says for which addresses - or no rule applies and the profile allows inbound connections by default.'),
        @((Get-HelpCell 'Blocked'), 'A block rule for every address applies, or no allow rule applies and the profile blocks inbound connections by default.'),
        @((Get-HelpCell 'Firewall off'), 'The firewall is switched off for the profile in force.'),
        @((Get-HelpCell 'Local only'), 'The port is bound to the loopback address: nothing reaches it from the network, whatever the firewall says.'),
        @((Get-HelpCell 'Not read'), 'The profiles or the rules could not be read (the Result column and the server''s page say why).'))) }
    $sections += @{ Heading = 'Block lists, and the rules of one connection'; Lines = @(
        'A block list is a block rule for listed remote addresses that names no port, no program and no service. It applies to every port alike, so it is not listed as a rule of each port: the Firewall view and the server''s page say it once per server, with how many addresses it names.',
        'Under a connection, the rules shown are those for the port that take in the caller''s own address. A block list is among them only when the caller is on it. A rule whose addresses cannot be compared with the caller - a keyword such as Internet, or a list longer than the check keeps - is counted in the line above the rules, not listed.',
        'Every rule kept, with the ports it applies to, is on the server''s page (double-click the server) and in the report.') }
    $sections += @{ Heading = 'The Network map'; Lines = @(
        'Network map draws what the checks have learnt as one picture, top to bottom: who calls in (ingress), the servers, what they call (egress). An arrow goes from the caller to the listener and says what for.',
        'Show: chooses the map. Everything - the addresses outside the fleet that call in, each subnet with its gateway and its servers, the addresses outside the fleet that are called. A subnet - who calls into it, its servers, what they call. A server - who calls it, what listens on it with what its firewall does with each port, its programs that call out, what they call. An application - who calls it, its servers by tier, what it calls.',
        'What is written of a band - its name, its gateway, how many servers, the names of its rows - stands in a column at its left; the boxes and the arrows have the rest, so no heading lies in the way of an arrow however many there are.',
        'A click on a server goes to the map of that server; a click on the name of a subnet to the map of that subnet; under the name of a server are the links to its subnets and its applications. Back returns. The line at the bottom says what the mouse is over.',
        'The hosts that are in no server list are on the map as well, with a broken edge. One with an address in a subnet of the servers shown stands in that subnet under the servers, in the row HOSTS IN NO LIST; a stale record stands in the row under it, STALE RECORDS, grey. A row holds the hosts in the most connections and counts the rest (+N more) - the Hosts not in a list view has them all. A host elsewhere is drawn where a server shown has a connection with it, under its name where DNS has one. A click on a host opens its page. A host without an address that is known cannot be placed: the line under the map counts those. Find hosts... adds the hosts of the directory; without it the map has the addresses the readings saw.',
        'In a subnet the servers stand by what they listen as: the tiers of an application first (web, application, database), with the servers that listen as nothing of their own before the last tier, then the servers that are a service of the fleet (a domain controller, a name server, a file server) - side by side while one row holds them all, else a row each. An arrow that has to pass a row of boxes runs through a gap between them.',
        'Outside the fleet, unticked, leaves out the addresses no server shown has, and the hosts in no list with them. Common services, unticked, leaves out the connections to services nearly every server uses (data\network-roles.psd1 marks them); ticked, they are drawn pale.',
        'A row holds as many boxes as can be read: the busiest first, the rest counted (+N more). Many addresses outside the fleet are drawn as one box per kind: the public ones, the private ones by /24 (with those of a range the Settings tab names as used inside), and those in a subnet of the fleet that are not in the server list. What an arrow is for is written on it once per box it leads to, and only where nothing else is; the other arrows carry a dot, and the line at the bottom says what each is for.',
        'Save as PNG... keeps the map as it is drawn. The report holds the map of everything and the map of each application.') }
    $sections += @{ Heading = 'Hosts not in a list'; Lines = @(
        'Find hosts asks the directory for its computer accounts - every domain of the forest this computer is in, by LDAP, as the user of this window - and DNS for the name of each address the readings saw. Where DNS has no name for an address, it is asked for the address of the names that are known - the listed servers without a reading, the computer accounts - so a host without a reverse record is found under its name. Nothing is changed in the directory. What was found stays for as long as the window is open; the line beside the heading says when the directory was read.',
        'A domain outside the forest of this computer is read too, where a listed server is in it or an account is assigned to it (Accounts...): with the account that server is asked with - its password is asked for where this window does not have it yet - or with your login, where a server of the domain answers it. An address the DNS of this computer has no name for is then asked of the DNS of one listed server of each such domain, over WinRM: the DNS of another forest knows its own network. The log says which domain was read as which account. A domain that could not be read is named, with the reason, when the search ends.',
        ('Find hosts... first says what it is about to do, and nothing is asked before OK. With the tick of that window set, each host found is then asked whether it is online: one ping, and one connection to its WinRM port ({0}) that is closed as soon as it is open - no logon, nothing is read, nothing is changed. Without the tick nothing is sent to a host. At most {1} hosts are asked, the servers first, and only at an address in a private range, in a range the Settings tab names as used inside (Networks), or in a subnet of the fleet: a public address is never asked.' -f [int]$script:Config.WinRMPort, ([int]$script:HostDiscoveryLimits.Online).ToString('N0', [System.Globalization.CultureInfo]::InvariantCulture)),
        ('Online says what answered - "Yes: ping, WinRM", or one of the two. "No answer": DNS has an address for the host and neither answered - it is switched off, or a firewall is on the way. "No address in DNS": nothing could be asked. "Not asked: public": DNS gives the name a public address and no other - where the network uses that range inside, name it on the Settings tab (Networks). "Stale record": no answer, or no address in DNS, and the account has not logged on for more than {0} days - most likely the computer is gone and its account was left behind. "Not checked": Find hosts has not asked it. A host that answers on the WinRM port is one this toolkit can reach once it is in a list.' -f [int]$script:HostDiscoveryLimits.StaleDays),
        'Kind says what the account is: a Server or a Workstation by the operating system the computer wrote into its account, a Domain controller, a Cluster name (the name of a failover cluster or of one of its roles - an account, not a computer), or Other (another operating system, or an account no computer has joined yet). Last logon is the one the directory replicates: it can be up to two weeks behind.',
        'From the readings come the addresses that were in a connection with a server of a list, that no server of a list has, and that lie in a private range, in a range the Settings tab names as used inside, or in a subnet of the fleet. An address DNS has a name for is lined up with its computer account (Found in: Directory, Readings); a name the directory does not have is Not in the directory; an address DNS has no name for is shown as it is, and cannot be added - a server list takes host names (letters, digits, dots, dashes), so neither can an account whose name has another character, such as an underscore.',
        'A host is in a list when a group file has its name, or its short name. A server of a list that has no reading yet is known by its name only: its address may be listed here until DNS names it or its check has run.',
        'Add to a group (ticked) adds the ticked hosts to the file of a group that is there, or to a new group - a new text file in the toolkit folder, with the names and nothing else. The file of a group that is there keeps every line it has; a name it has already is left as it is. Then the lists are read again, and every console has the group.') }
    $sections += @{ Heading = 'What helps Find hosts find more'; Lines = @((Get-HostFindText).Helps) }
    $sections += @{ Heading = 'Applications'; Lines = @(
        'An application is a set of servers with a name. New application... names one from the ticked servers; Edit application... changes it. The names are kept in settings\applications.json for everybody who uses this toolkit folder.',
        ('A candidate is what the readings say may be an application, written up for you to confirm. One kind is a set of servers that connect to each other on a port that is not one nearly every server uses (data\network-roles.psd1 marks those: a domain controller, a file server, the monitoring), not on a port of one server that more than {0} servers call, and not from a server that calls more than {0} servers - a backup, a monitoring or a discovery server serves the fleet. The other is a single server that listens as a tier of an application - a web server, a database - whether or not a connection to it was seen. Evidence says which, and with what.' -f $script:ApplicationHubCallers),
        'Linked with says what joins an application to the servers outside it, on such a connection: each server that calls it (ingress) or that it calls (egress), on what, and where that server is - in a named application, in a candidate, or in no application.',
        'Confirm candidate... opens it with its servers ticked: give it its name, tick the servers that belong to it, and it is a named application. Where the candidate is linked with a named application, the window offers Part of as well: the servers ticked are added to that application. A candidate that is not confirmed stays a candidate; nothing is saved for it. A server of a named application is no longer offered as a candidate.',
        'A named application is to review while a server in no named application is linked with it - most often a server put in a list after the application was named: it may belong to the application, or be an application of its own that uses it. Make it part of the application, name it as an application of its own, or open the application with Edit application... and leave it unticked: OK keeps it apart, and the application is no longer to review for it. The file keeps the servers left apart, and the log names them.',
        'The tier of a server of an application is what it listens as: Database when a database listens on it, else Web when a web server does, else Application.',
        '"Listens as" names the ports that are a server''s own. A port nearly every server has open is left out, unless it is what the server is there for: the directory on a domain controller, name resolution on a name server.',
        'What a port or a program is called, and its role, comes from data\network-roles.psd1 - add your own lines there.') }
    if ($script:Config.NetworksMigration) {
        $sections += @{ Heading = 'Migration'; Lines = @(
            'The Migration view lists, per server, facts an assessment of a move asks for, from what the consoles have read: operating system, machine, processors, memory, disk, SQL Server instances, web sites, what it depends on and what depends on it. "Not read yet" names the checks that have not run for the server. A server that is in no named application has a tier only where it listens as one - a domain controller has none, and "Listens as" says what it is.',
            ('Record strategy... keeps the strategy chosen for a named application, with a note: {0}, or not decided. The names are those of the Microsoft Cloud Adoption Framework. The toolkit records the choice; it does not make it.' -f ($script:MigrationStrategies -join ', ')),
            'The view is switched on and off on the Settings tab (Networks).') }
    }
    $sections += @{ Heading = 'The buttons'; Html = (New-HelpTable -Headers @('Button', 'What it does') -Rows @(
        @((Get-HelpButton 'Check network (ticked or all)' 'lightskyblue'), 'The Network check on the ticked servers of the Servers view - all of them when none is ticked. Read-only; works during an install.'),
        @((Get-HelpButton 'Network map'), 'Opens the map of everything for the servers shown (see The Network map).'),
        @((Get-HelpButton 'Application map'), 'Opens the map on the selected application, named or candidate.'),
        @((Get-HelpButton 'Confirm candidate...'), 'Names the selected candidate as an application, with the servers you tick - or adds them to a named application it is linked with (Part of).'),
        @(((Get-HelpButton 'New application...') + ' ' + (Get-HelpButton 'Edit application...') + ' ' + (Get-HelpButton 'Remove application')), 'Name a set of servers, change it, or take the name away. Nothing touches a server.'),
        @((Get-HelpButton 'Find hosts...' 'lightskyblue'), 'Hosts not in a list: says what it is about to do, then asks the directory for its computer accounts, DNS for the names of the addresses the readings saw, and - if you leave the tick - each host found whether it is online. Not while an install runs.'),
        @((Get-HelpButton 'Add to a group (ticked)'), 'Hosts not in a list: adds the ticked hosts to a group file, or to a new one.'),
        @(((Get-HelpButton 'Tick all') + ' ' + (Get-HelpButton 'Untick all')), 'The hosts in the Hosts not in a list view; in every other view, the servers of the Servers view.'),
        @((Get-HelpButton 'Report (HTML + CSV)'), 'Every table of the console for the servers shown, with the map of everything and the map of each application, as one page and a CSV per table.'))) }
    return (New-DetailsHtml -Title 'Help: the Networks console' -Subtitle 'how the servers hang together: network, listening ports, connections, firewall, hosts not in a list, applications' -Console 'Networks' -Sections $sections)
}

# ---------------------------------------------------------------------
#  THE TAB
# ---------------------------------------------------------------------
function New-NetworksConsole {
    param($Tabs)
    $tab = Register-ConsoleTab -Tabs $Tabs -Console 'Networks' -Text 'Networks'

    # Fill control first, then the docked edges (WinForms docks the last-added control first).
    $split = New-Object System.Windows.Forms.SplitContainer
    $split.Dock = 'Fill'; $split.Orientation = 'Vertical'; $split.FixedPanel = 'Panel1'
    $tab.Controls.Add($split)
    $script:Gui['NetworksSplit'] = $split

    # ---- the views (left) ----
    $tree = New-Object System.Windows.Forms.TreeView
    $tree.Dock = 'Fill'; $tree.HideSelection = $false; $tree.ShowLines = $true; $tree.FullRowSelect = $false
    # bold is the tree's own font, for the one line that stands out; the other lines carry the plain one (Update-NetworksTree)
    $tree.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold); $script:Gui['NetworksTreePlain'] = New-Object System.Drawing.Font('Segoe UI', 9.5)
    $tree.Add_AfterSelect({ if ($script:Gui['NetworksFilling']) { return }; try { Update-NetworksView } catch { Write-PatchLog ("The Networks view could not be shown: {0}" -f (Get-ShortError $_)) 'ERROR' } })
    $treeHead = New-GridHeader -Heading 'VIEWS'
    $split.Panel1.Controls.Add($tree); $split.Panel1.Controls.Add($treeHead.Panel); $tree.BringToFront()
    $script:Gui['NetworksTree'] = $tree

    # ---- the table of the view (top) and the rows behind its selected line (bottom) ----
    $inner = New-Object System.Windows.Forms.SplitContainer
    $inner.Dock = 'Fill'; $inner.Orientation = 'Horizontal'
    $split.Panel2.Controls.Add($inner)
    $script:Gui['NetworksInner'] = $inner

    $serverGrid = New-ConsoleGrid -Columns (Get-NetworksViewColumns -View 'Servers')
    # a tick by hand is counted at once; rows added or ticked by the tool raise a tick event each, and are counted once after
    $serverGrid.Add_ItemChecked({ if ($script:GridSorting -or $script:GridProgrammatic) { return }; Update-NetworksServerCount })
    $serverGrid.Add_SelectedIndexChanged({ if ($script:Gui['NetworksFilling']) { return }; try { Update-NetworksDetail } catch { Write-PatchLog ("The listening ports could not be shown: {0}" -f (Get-ShortError $_)) 'ERROR' } })
    $serverGrid.Add_DoubleClick({
        if ($script:Gui['Busy']) { Show-BusyOffer 'Busy - details are available again when the current action finishes'; return }
        if ($this.SelectedItems.Count -gt 0) { $n = $this.SelectedItems[0].Text; Show-DetailsWindow -Title "Network: $n" -Html (Get-NetworksDetailsHtml -Server $n) }
    })
    $grid = New-ConsoleGrid -Columns (Get-NetworksViewColumns -View 'Subnets') -NoCheckBoxes
    $grid.Tag = 'Subnets'; $grid.Visible = $false
    $grid.Add_SelectedIndexChanged({ if ($script:Gui['NetworksFilling']) { return }; try { Update-NetworksDetail } catch { Write-PatchLog ("The rows behind the selected line could not be shown: {0}" -f (Get-ShortError $_)) 'ERROR' } })
    $grid.Add_DoubleClick({
        # a line with a server: its page; an application: its line on the left (a candidate past the first ones gets
        # its line now); a subnet: its map
        if ($this.SelectedItems.Count -eq 0) { return }
        $row = $this.SelectedItems[0].Tag; $v = Get-NetworksView
        if ($v.Key -eq 'Applications') {
            $want = 'App:' + $row.Key; $found = $null; $parent = $null
            foreach ($n in $script:Gui['NetworksTree'].Nodes) { if ($n.Tag -eq 'Applications') { $parent = $n }; foreach ($c in $n.Nodes) { if ($c.Tag -eq $want) { $found = $c } } }
            if (-not $found -and $parent) { $found = $parent.Nodes.Add([string]$row.Application + ' (candidate)'); $found.Tag = $want; $found.ForeColor = 'DimGray'; $found.NodeFont = $script:Gui['NetworksTreePlain'] }
            if ($found) { $script:Gui['NetworksTree'].SelectedNode = $found }
            return
        }
        if ($v.Key -eq 'Subnets') {
            Invoke-GuiAction -Name 'Network map' -ReadOnly -Action {
                if (-not (Test-GuiDialogAllowed 'The map')) { return }
                $sel = Get-GridSelectedRow -Grid $script:Gui['NetworksGrid']
                if ($sel) { Show-NetworksMap -Scope 'A subnet' -Item ([string]$sel.Key) }
            }
            return
        }
        if ($v.Key -in 'Firewall', 'Shares', 'Migration') {
            if ($script:Gui['Busy']) { Show-BusyOffer 'Busy - details are available again when the current action finishes'; return }
            Show-DetailsWindow -Title ('Network: ' + $row.Server) -Html (Get-NetworksDetailsHtml -Server $row.Server)
        }
    })
    # the hosts that are in no list: a table with ticks of its own, and its two buttons (94-Networks-Hosts.ps1)
    $hostGrid = New-ConsoleGrid -Columns (Get-NetworksViewColumns -View 'Hosts')
    $hostGrid.Visible = $false
    $hostGrid.Add_ItemChecked({ if ($script:GridSorting -or $script:GridProgrammatic) { return }; Update-NetworksHostCount })
    $hostGrid.Add_SelectedIndexChanged({ if ($script:Gui['NetworksFilling']) { return }; try { Update-NetworksDetail } catch { Write-PatchLog ("The connections of the host could not be shown: {0}" -f (Get-ShortError $_)) 'ERROR' } })
    $hostGrid.Add_DoubleClick({
        if ($script:Gui['Busy']) { Show-BusyOffer 'Busy - details are available again when the current action finishes'; return }
        if ($this.SelectedItems.Count -gt 0) { Show-HostDetails -Key ([string]$this.SelectedItems[0].Tag.Key) }
    })
    $hostBar = New-Object System.Windows.Forms.Panel; $hostBar.Dock = 'Top'; $hostBar.Height = 38; $hostBar.Visible = $false
    $hostBar.Controls.Add((New-GuiButton -Text 'Find hosts...' -X 6 -Y 5 -W 100 -H 28 -Colour 'LightSkyBlue' -Tip 'Says what it will do; then the directory, DNS, and who is online' -OnClick { Invoke-GuiAction -Name 'Find hosts' -Action { Invoke-NetworksHostAction -What 'Find' } }))
    $hostBar.Controls.Add((New-GuiButton -Text 'Add to a group (ticked)' -X 111 -Y 5 -W 160 -H 28 -Tip 'Adds the ticked hosts to a group file, or to a new one' -OnClick { Invoke-GuiAction -Name 'Add hosts to a group' -Action { Invoke-NetworksHostAction -What 'Add' } }))
    $head = New-GridHeader -Heading 'SERVERS' -Detail ''
    $appBar = New-Object System.Windows.Forms.Panel; $appBar.Dock = 'Top'; $appBar.Height = 38; $appBar.Visible = $false
    $appBar.Controls.Add((New-GuiButton -Text 'New application...' -X 6 -Y 5 -W 130 -H 28 -Tip 'Names the ticked servers of the Servers view as an application' -OnClick { Invoke-GuiAction -Name 'New application' -Action { Invoke-NetworksApplicationAction -What 'New' } }))
    $appBar.Controls.Add((New-GuiButton -Text 'Confirm candidate...' -X 141 -Y 5 -W 140 -H 28 -Tip 'Names the selected candidate, or makes it part of an application' -OnClick { Invoke-GuiAction -Name 'Confirm candidate' -Action { Invoke-NetworksApplicationAction -What 'Confirm' } }))
    $appBar.Controls.Add((New-GuiButton -Text 'Edit application...' -X 286 -Y 5 -W 130 -H 28 -Tip 'Name, note and servers of a named application' -OnClick { Invoke-GuiAction -Name 'Edit application' -Action { Invoke-NetworksApplicationAction -What 'Edit' } }))
    $appBar.Controls.Add((New-GuiButton -Text 'Remove application' -X 421 -Y 5 -W 135 -H 28 -Tip 'Takes the name away; the servers and their readings stay' -OnClick { Invoke-GuiAction -Name 'Remove application' -Action { Invoke-NetworksApplicationAction -What 'Remove' } }))
    $appBar.Controls.Add((New-GuiButton -Text 'Application map' -X 561 -Y 5 -W 120 -H 28 -ReadOnly -Tip 'The selected application as a map: ingress, tiers, egress' -OnClick { Invoke-GuiAction -Name 'Application map' -ReadOnly -Action { Invoke-NetworksApplicationAction -What 'Map' } }))
    $strategy = New-GuiButton -Text 'Record strategy...' -X 686 -Y 5 -W 130 -H 28 -Tip 'The migration strategy chosen for the selected application' -OnClick { Invoke-GuiAction -Name 'Record migration strategy' -Action { Invoke-NetworksApplicationAction -What 'Strategy' } }
    $appBar.Controls.Add($strategy); $script:Gui['NetworksStrategyButton'] = $strategy
    $inner.Panel1.Controls.Add($serverGrid); $inner.Panel1.Controls.Add($grid); $inner.Panel1.Controls.Add($hostGrid); $inner.Panel1.Controls.Add($appBar); $inner.Panel1.Controls.Add($hostBar); $inner.Panel1.Controls.Add($head.Panel)
    $serverGrid.BringToFront(); $grid.BringToFront(); $hostGrid.BringToFront()
    $script:Gui['NetworksServerGrid'] = $serverGrid; $script:Gui['NetworksGrid'] = $grid; $script:Gui['NetworksHead'] = $head; $script:Gui['NetworksAppBar'] = $appBar
    $script:Gui['NetworksHostGrid'] = $hostGrid; $script:Gui['NetworksHostBar'] = $hostBar

    $detail = New-ConsoleGrid -Columns (Get-NetworksViewColumns -View 'Servers' -Detail) -NoCheckBoxes
    $detail.Tag = 'Servers'
    $detailHead = New-GridHeader -Heading 'LISTENING PORTS' -Detail ''
    $inner.Panel2.Controls.Add($detail); $inner.Panel2.Controls.Add($detailHead.Panel); $detail.BringToFront()
    $script:Gui['NetworksDetail'] = $detail; $script:Gui['NetworksDetailHead'] = $detailHead

    # ---- toolbar ----  (its last button ends at 1055: the narrowest window leaves the tab 1070 wide)
    $toolbar = New-ConsoleToolbar -Tab $tab
    $combo = New-GroupPicker -Toolbar $toolbar -OnChange { try { Update-NetworksConsole } catch { Write-PatchLog ("The Networks console could not be shown: {0}" -f (Get-ShortError $_)) 'ERROR' } }
    $script:Gui['NetworksGroupCombo'] = $combo
    $toolbar.Controls.Add((New-GuiButton -Text 'Check network (ticked or all)' -X 235 -Y 8 -W 190 -Colour 'LightSkyBlue' -ReadOnly -Tip 'Reads the network of the ticked servers (all if none ticked)' -OnClick {
        Invoke-GuiAction -Name 'Network check' -ReadOnly -Action {
            $servers = @(Get-GridChecked -Grid $script:Gui['NetworksServerGrid'])
            if ($servers.Count -eq 0) { $servers = @(Get-GridAllKeys -Grid $script:Gui['NetworksServerGrid']) }
            if ($servers.Count -eq 0) { Show-GuiNotice 'No servers in the list.'; return }
            Get-ServerNetwork -ComputerName $servers | Out-Null
        }
    }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Tick all' -X 430 -Y 8 -W 70 -ReadOnly -OnClick { Set-NetworksTicks -Checked $true }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Untick all' -X 505 -Y 8 -W 70 -ReadOnly -OnClick { Set-NetworksTicks -Checked $false }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Network map' -X 580 -Y 8 -W 110 -ReadOnly -Tip 'The network as a picture: everything, a subnet, a server' -OnClick {
        Invoke-GuiAction -Name 'Network map' -ReadOnly -Action {
            if (-not (Test-GuiDialogAllowed 'The map')) { return }
            Show-NetworksMap
        }
    }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Report (HTML + CSV)' -X 695 -Y 8 -W 140 -ReadOnly -Tip 'Every table of the servers shown, with the maps' -OnClick {
        Invoke-GuiAction -Name 'Networks report' -NoRepaint -ReadOnly -Action { Show-ReportDone -Report (Export-NetworksReport) }
    }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Open reports folder' -X 840 -Y 8 -W 140 -ReadOnly -OnClick { Invoke-GuiAction -Name 'Open reports folder' -NoRepaint -ReadOnly -Action { Open-ReportFolder } }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Help' -X 985 -Y 8 -W 70 -ReadOnly -OnClick { Invoke-GuiAction -Name 'Networks help' -ReadOnly -Action { Show-ConsoleHelp -Console 'Networks' -Html (Get-NetworksHelpHtml) } }))

    $script:Gui['NetworksBanner'] = New-ConsoleBanner -Tab $tab -Console 'Networks' -Title 'NETWORK, HOST AND APPLICATION DISCOVERY' -Subtitle 'what listens, who talks to whom, the firewall - read-only'
    $split.BringToFront()
    $script:Gui['NetworksApps'] = @()
    $script:Gui['OnFirstShow']['Networks'] = {
        try { $script:Gui['NetworksSplit'].SplitterDistance = 230 } catch { }
        try { $s = $script:Gui['NetworksInner']; if ($s.Height -gt 300) { $s.SplitterDistance = [int]($s.Height * 0.52) } } catch { }
    }
    Register-ConsoleRefresher -Console 'Networks' -Refresh { Update-NetworksConsole }
}
