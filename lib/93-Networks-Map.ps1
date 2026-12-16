# =====================================================================
#  93-Networks-Map.ps1  -  THE NETWORK MAP (what the checks learnt, drawn)
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  One picture of how traffic runs: from the clients that connect to the servers, through the servers and what they
#  call among themselves, to what the fleet reaches outside itself.  It is drawn from the same readings as the
#  tables of the Networks console, top to bottom: who comes in (ingress), the servers, where they go (egress).
#  The window offers four maps and goes from one to another by a click on what is drawn:
#    Everything       the addresses outside the fleet that call in, every subnet with its gateway and its servers
#                     (web servers first, databases under them, the services of the fleet last), and the addresses
#                     outside the fleet that the servers call
#    A subnet         who calls into it, its servers, what they call
#    A server         who calls it, what listens on it and what its firewall does with each port, the programs
#                     that call out, and what they call
#    An application   who calls it, its servers by tier, what it calls
#  Two ticks leave out the addresses outside the fleet, and the services nearly every server uses (directory, name
#  resolution, file shares, monitoring - data\network-roles.psd1 marks them); those are drawn pale.
#  The hosts that are in no server list (94-Networks-Hosts.ps1) are on the maps too: one with an address in a subnet
#  of the servers shown stands in that subnet, under the servers, in a row of its own - and the stale records in a
#  row under that, grey.  Any other one is drawn where a server shown has a connection with it, under its name.  A
#  click on such a host opens its page.  The first tick leaves them out with the other addresses.
#  A map never draws more boxes than can be read: the busiest of a row first, the rest counted.
#  And nothing written lies in the way of what is drawn: the words of a band - its name, what is said of it, the
#  names of its rows - stand in a column of their own at its left, the arrows run among the boxes only, and an
#  arrow's own words are written only where nothing else is (else it carries a dot, and the line under the map says
#  the words).  Get-NetworksMapClashes checks a drawn picture against that.
#  Nothing here asks a server anything.
# ---------------------------------------------------------------------
#  REVIEW RECORD  -  93-Networks-Map.ps1
#  New in version 2.5.  A map is drawn from the model of 91-Networks-Reading.ps1 and the hosts of
#  94-Networks-Hosts.ps1 as they are in memory: drawing one asks no server and no host anything.
#  2026-12-16 (CR44, see CODE-REVIEW.md): the Network map window is no narrower than its top bar (850 px).
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : ___________CF___________________   Date : ____________15-12-2026_____________
#  Verdict    : [X] Approved   [ ] Approved with comments   [ ] Changes required
#  Comments   :
#    -
# =====================================================================

# ---------------------------------------------------------------------
#  DRAWING: the canvas and the tools every picture of the console uses
# ---------------------------------------------------------------------
$script:PictureInk = '#1F2933'; $script:PictureSoft = '#5A6B7B'; $script:PictureLine = '#8494A4'
$script:PictureTierFill = @('#DDE8F5', '#E8E8F0', '#EFE3D3')   # the tiers of an application, first to last
$script:PictureStaleFill = '#E4E7EA'                            # a host whose record is stale

function New-PictureCanvas {
    param([int]$Width, [int]$Height)
    $bmp = New-Object System.Drawing.Bitmap($Width, $Height)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'ClearTypeGridFit'
    $g.Clear([System.Drawing.Color]::White)
    return @{ Bitmap = $bmp; Graphics = $g }
}

function Get-PictureTools {
    # The fonts, pens and brushes a picture uses (disposed by Clear-PictureTools)
    $ink = [System.Drawing.ColorTranslator]::FromHtml($script:PictureInk); $soft = [System.Drawing.ColorTranslator]::FromHtml($script:PictureSoft); $line = [System.Drawing.ColorTranslator]::FromHtml($script:PictureLine)
    return @{
        Title = (New-Object System.Drawing.Font('Segoe UI', 13, [System.Drawing.FontStyle]::Bold)); Bold = (New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold))
        Text = (New-Object System.Drawing.Font('Segoe UI', 9)); Small = (New-Object System.Drawing.Font('Segoe UI', 8))
        Ink = (New-Object System.Drawing.SolidBrush($ink)); Soft = (New-Object System.Drawing.SolidBrush($soft)); White = (New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White))
        Edge = (New-Object System.Drawing.Pen($soft, 1)); Line = (New-Object System.Drawing.Pen($line, 1.6)); Bus = (New-Object System.Drawing.Pen($soft, 3)); Chip = (New-Object System.Drawing.Pen([System.Drawing.Color]::Silver, 1))
    }
}

function Clear-PictureTools { param($Tools) foreach ($k in @($Tools.Keys)) { try { $Tools[$k].Dispose() } catch { } } }

function Get-FittedText {
    # The text, or its beginning with ... when it is wider than the room it has
    param($Graphics, [string]$Text, $Font, [int]$Width)
    if ($Graphics.MeasureString($Text, $Font).Width -le $Width) { return $Text }
    $t = $Text
    while ($t.Length -gt 1 -and $Graphics.MeasureString($t + '...', $Font).Width -gt $Width) { $t = $t.Substring(0, $t.Length - 1) }
    return ($t.TrimEnd() + '...')
}

function Split-PictureLines {
    # A text as the lines that fit a width: broken between its words - and a word that is wider than a line inside
    # the word (after a dot, a hyphen, a slash, a backslash, a comma or a colon where it has one).  -Most: no more
    # lines than that; the last one then ends with ... for what is left over.
    param($Graphics, [string]$Text, $Font, [int]$Width, [int]$Most = 0)
    $lines = @(); $line = ''
    foreach ($word in @($Text -split '\s+' | Where-Object { $_ })) {
        $rest = [string]$word
        while ($rest) {
            $try = $rest; if ($line) { $try = $line + ' ' + $rest }
            if ($Graphics.MeasureString($try, $Font).Width -le $Width) { $line = $try; $rest = ''; continue }
            if ($line) { $lines += $line; $line = ''; continue }
            $n = [math]::Max(1, $rest.Length - 1)
            while ($n -gt 1 -and $Graphics.MeasureString($rest.Substring(0, $n), $Font).Width -gt $Width) { $n-- }
            $cut = $n
            for ($i = $n; $i -gt [int]($n / 2); $i--) { if ('.-/\,:'.IndexOf($rest[$i - 1]) -ge 0) { $cut = $i; break } }
            $lines += $rest.Substring(0, $cut); $rest = $rest.Substring($cut)
        }
    }
    if ($line) { $lines += $line }
    if ($Most -gt 0 -and $lines.Count -gt $Most) {
        $last = Get-FittedText -Graphics $Graphics -Text (@($lines | Select-Object -Skip ($Most - 1)) -join ' ') -Font $Font -Width $Width
        $lines = @(@($lines | Select-Object -First ($Most - 1)) + @($last))
    }
    return $lines
}

function ConvertTo-PictureHtml {
    # A drawn picture as part of a page: the PNG inside the page itself, so the page stays one file
    param($Bitmap, [string]$Caption = '')
    $ms = New-Object System.IO.MemoryStream
    try { $Bitmap.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png); $b64 = [Convert]::ToBase64String($ms.ToArray()) } finally { $ms.Dispose() }
    return ('<div class="pic"><img alt="{0}" src="data:image/png;base64,{1}"><div class="cap">{0}</div></div>' -f (ConvertTo-HtmlSafe $Caption), $b64)
}

# ---------------------------------------------------------------------
#  THE SCENE: what a map holds, before it has a place on the picture
#    Bands   top to bottom: who calls in, the servers (a band per subnet or per tier), who is called
#    Nodes   the boxes - a server, an address or a set of addresses outside the fleet, a listening port, a program
#    Edges   the arrows, one per pair of boxes, from the caller to the listener, with what it is for
# ---------------------------------------------------------------------
$script:NetworksMapScopes = @('Everything', 'A subnet', 'A server', 'An application')
# Titles: the width of the column that holds the words of a band; the boxes begin 20 pixels right of it
$script:NetworksMapMetrics = @{ NodeW = 164; NodeH = 54; GapX = 14; PerRow = 6; RowGap = 46; BandGap = 56; Titles = 186; Top = 86; Pad = 14; Single = 8 }
# the IPv4 ranges that are not public addresses: 10/8, 172.16/12, 192.168/16, 100.64/10, 169.254/16 (first and last, as numbers);
# the public ranges a network uses inside are named on the Settings tab (Get-NetworksInsideRanges)
$script:NetworksMapPrivate = @(@(167772160, 184549375), @(2886729728, 2887778303), @(3232235520, 3232301055), @(1681915904, 1686110207), @(2851995648, 2852061183))
$script:NetworksInsideCache = $null

function Add-NetworksMapBand {
    param($Scene, [string]$Key, [string]$Kind, [string]$Title, [string]$Sub = '', $Target = $null, [int]$Rows = 2, [string]$Empty = 'none seen')
    $made = [pscustomobject]@{ Key = $Key; Kind = $Kind; Title = $Title; Sub = $Sub; Target = $Target; Tip = ''; Rows = $Rows; Empty = $Empty; Gateway = $false; Lanes = @{}; LaneList = @(); Links = @(); Words = @(); X = 0; Y = 0; W = 0; Height = 0 }
    [void]$Scene.Bands.Add($made)
    return $made
}

function Add-NetworksMapNode {
    # A box of the map, once: asked for again, it is the same box
    # -LaneRows: how many rows the row of boxes it stands in may take (0 = as many as its band allows).  Pale: its
    # words are drawn soft (a stale record).  Full and Extra: the full name and what else the tip of a host says.
    param($Scene, $Band, [string]$Lane = '', [int]$LaneOrder = 0, [int]$LaneRows = 0, [string]$Id, [string]$Kind, [string]$Title, [string]$Line2 = '', [string]$Line3 = '', [string]$Tip = '', $Target = $null, [string]$Fill = '')
    if ($Scene.Nodes.Contains($Id)) { return $Scene.Nodes[$Id] }
    $key = '{0:d2}|{1}' -f $LaneOrder, $Lane
    if (-not $Band.Lanes.ContainsKey($key)) { $Band.Lanes[$key] = [pscustomobject]@{ Key = $key; Label = $Lane; Rows = $LaneRows; Nodes = (New-Object System.Collections.ArrayList); More = 0; Sizes = @(); MoreX = 0; MoreY = 0; MoreRow = -1 } }
    $made = [pscustomobject]@{
        Id = $Id; Kind = $Kind; Title = $Title; Line2 = $Line2; Line3 = $Line3; Tip = $Tip; Target = $Target; Fill = $Fill; Band = $Band; Pale = $false; Full = ''; Extra = ''
        Weight = 0; Says = (New-Object System.Collections.ArrayList); Members = (New-Object System.Collections.ArrayList); AddressKind = ''; X = 0; Y = 0; W = 0; H = 0; Row = 0
    }
    [void]$Band.Lanes[$key].Nodes.Add($made)
    $Scene.Nodes[$Id] = $made
    return $made
}

function Add-NetworksMapEdge {
    # An arrow from one box to another; a second connection between the same two is the same arrow, with one more
    # thing it is for.  It is pale (Shared) only while every connection on it is a service nearly every server uses.
    param($Scene, $From, $To, [string]$What = '', [bool]$Shared = $false, [int]$Times = 0, [string]$Last = '')
    if (-not $From -or -not $To) { return }
    $key = $From.Id + '>' + $To.Id
    $e = $null; if ($Scene.Edges.Contains($key)) { $e = $Scene.Edges[$key] }
    if (-not $e) { $e = [pscustomobject]@{ From = $From; To = $To; What = (New-Object System.Collections.ArrayList); Shared = $true; Times = 0; Last = ''; Count = 0; SideFrom = 'B'; SideTo = 'T'; XFrom = 0.0; XTo = 0.0; Parts = @() }; $Scene.Edges[$key] = $e }
    if ($What -and -not $e.What.Contains($What)) { [void]$e.What.Add($What) }
    if (-not $Shared) { $e.Shared = $false }
    if ($Times -gt $e.Times) { $e.Times = $Times }
    if ([string]::CompareOrdinal($Last, [string]$e.Last) -gt 0) { $e.Last = $Last }
    $e.Count++; $From.Weight++; $To.Weight++
    if ($What) { foreach ($n in @($From, $To)) { if ($n.Kind -in 'outside', 'host' -and -not $n.Says.Contains($What)) { [void]$n.Says.Add($What) } } }
}

function Get-NetworksMapPortText {
    # A port with its service; one Windows hands out anew at every start, or one its service's name says already, is
    # named by its service alone
    param([int]$Port, [string]$Service = '')
    if (-not $Service) { return [string]$Port }
    if ($Port -ge (Get-NetworkRoles).DynamicFrom -or $Service -match ('\b' + $Port + '\b')) { return $Service }
    return ('{0} {1}' -f $Port, $Service)
}

function Get-NetworksMapLane {
    # Where a server stands among the servers of a subnet, top to bottom: the tiers of an application in the order of
    # the catalogue; before the last tier the servers that listen as nothing the catalogue knows (they call, they are
    # not called for a service of their own); after it the servers that are a service of the fleet (a domain
    # controller, a name server, a file server).  Label, Order and Fill.
    param($Model, [string]$Server)
    $t = Get-ServerTierInfo -Model $Model -Server $Server
    $tiers = @((Get-NetworkRoles).Tiers); $last = $tiers.Count - 1
    if ($t.ByRole.Contains($t.Tier)) {
        $i = [math]::Max(0, [array]::IndexOf($tiers, [string]$t.Tier))
        return @{ Label = ([string]$t.Tier).ToUpperInvariant(); Order = $i * 10; Fill = [string]$script:PictureTierFill[[math]::Min($i, $script:PictureTierFill.Count - 1)] }
    }
    if ($t.ByRole.Count -gt 0) { return @{ Label = 'FLEET SERVICES'; Order = $last * 10 + 5; Fill = '#ECEEF0' } }
    return @{ Label = 'OTHER SERVERS'; Order = $last * 10 - 5; Fill = '#F7F8FA' }
}

function Add-NetworksMapServerNode {
    # A server as a box: its name, what it listens as, its addresses.  -Side 'in' / 'out': the same server drawn among
    # the callers or among the called has a box of its own there.  A click on it goes to the map of the server.
    param($Scene, $Band, $Model, [string]$Server, [string]$Side = '', [string]$Lane = '', [int]$LaneOrder = 0, [string]$Fill = '')
    $id = 'srv:' + $Server + $(if ($Side) { ':' + $Side } else { '' })
    if ($Scene.Nodes.Contains($id)) { return $Scene.Nodes[$id] }
    $p = $Model.Servers[$Server]
    $t = Get-ServerTierInfo -Model $Model -Server $Server
    $addr = ''; if ($p) { $addr = (@(foreach ($ad in $p.Adapters) { foreach ($a in $ad.Addresses) { if (-not $a.V6) { $a.Address } } }) -join ', ') }
    $second = 'not checked'; if ($t.Read) { $second = 'listens as nothing of its own'; if ($t.Roles) { $second = [string]$t.Roles } }
    $colour = $Fill; if (-not $colour) { $colour = [string](Get-NetworksMapLane -Model $Model -Server $Server).Fill }
    if (-not $t.Read) { $colour = '#F2F2F2' }
    $target = $null; if ($p) { $target = @{ Scope = 'A server'; Item = $Server } }
    $full = $Server; if ($p -and $p.Fqdn) { $full = [string]$p.Fqdn }
    $tip = ((@($full, $addr, $second) | Where-Object { $_ }) -join '   -   ')
    return (Add-NetworksMapNode -Scene $Scene -Band $Band -Lane $Lane -LaneOrder $LaneOrder -Id $id -Kind 'server' -Title (Get-ShortServerName $Server) -Line2 $second -Line3 $addr -Tip $tip -Target $target -Fill $colour)
}

function Get-NetworksInsideRanges {
    # The public IPv4 ranges this network uses inside (Settings tab, Networks: NetworksInsideRanges) as First / Last
    # numbers - worked out again only when the setting changes
    $text = (@($script:Config.NetworksInsideRanges) -join ';')
    if ($script:NetworksInsideCache -and $script:NetworksInsideCache.Text -ceq $text) { return $script:NetworksInsideCache.Ranges }
    $ranges = @(foreach ($r in @($script:Config.NetworksInsideRanges)) { if ($r) { try { ConvertTo-IPv4Range $r } catch { } } })
    $script:NetworksInsideCache = @{ Text = $text; Ranges = $ranges }
    return $ranges
}

function Get-NetworksMapAddressKind {
    # What an address that no server shown has is: Kind 'fleet' (it lies in a subnet of the servers shown; Net says
    # which), 'private' (a private range, or a public range the Settings tab names as used inside; Net: its /24),
    # 'public', 'v6', or 'other' (a text that is no address).  Only a 'fleet' or 'private' address is ever asked
    # anything - DNS for its name, Find hosts whether its host is online.
    param($Model, [string]$Address)
    if ($Address -match ':') { return @{ Kind = 'v6'; Net = 'IPv6' } }
    $n = ConvertTo-IPv4Number $Address
    if ($null -eq $n) { return @{ Kind = 'other'; Net = 'other' } }
    foreach ($sn in $Model.Subnets) { if (Test-IPv4InSubnet -Address $Address -Subnet $sn.Subnet) { return @{ Kind = 'fleet'; Net = [string]$sn.Subnet } } }
    foreach ($r in $script:NetworksMapPrivate) { if ($n -ge $r[0] -and $n -le $r[1]) { return @{ Kind = 'private'; Net = (Get-IPv4Subnet -Address $Address -Prefix 24) } } }
    if (@($script:Config.NetworksInsideRanges).Count -gt 0) { foreach ($r in @(Get-NetworksInsideRanges)) { if ($n -ge $r.First -and $n -le $r.Last) { return @{ Kind = 'private'; Net = (Get-IPv4Subnet -Address $Address -Prefix 24) } } } }
    return @{ Kind = 'public'; Net = 'public' }
}

function Add-NetworksMapOutsideNode {
    # An address outside the fleet as a box - or, -Grouped, the box of its kind: the public addresses as one, the
    # private ones by /24, and by subnet the ones that lie in a subnet of the fleet and are not in the server list
    param($Scene, $Band, $Model, [string]$Side, [string]$Address, [bool]$Grouped = $false)
    $k = Get-NetworksMapAddressKind -Model $Model -Address $Address
    $id = 'out:' + $Side + ':' + $Address; $title = $Address
    if ($Grouped) {
        $id = 'out:' + $Side + ':net:' + $k.Net; $title = [string]$k.Net
        if ($k.Kind -eq 'public') { $title = 'Public addresses' } elseif ($k.Kind -eq 'v6') { $title = 'IPv6 addresses' } elseif ($k.Kind -eq 'other') { $title = 'Other addresses' }
    }
    $made = Add-NetworksMapNode -Scene $Scene -Band $Band -Id $id -Kind 'outside' -Title $title
    if (-not $made.Members.Contains($Address)) { [void]$made.Members.Add($Address) }
    $made.AddressKind = [string]$k.Kind
    if (-not $Grouped) {
        # an address with a name - a server of a list that is not shown, a host DNS names, a host in no list whose
        # address is known - is drawn under its name; a host that is in no list leads to its page, and is grey when
        # its record is stale
        $name = ''; if ($Scene.Names) { $name = [string]$Scene.Names[$Address] }
        $known = $null; if ($Scene.Hosts) { $known = $Scene.Hosts.ByAddress[$Address] }
        if (-not $name -and $known -and [string]$known.Full -ne $Address) { $name = [string]$known.Full }
        if ($name) { $made.Title = Get-ShortServerName $name; $made.Full = $name }
        if ($known) {
            $made.Target = @{ Scope = 'A host'; Item = [string]$known.Key }; $made.Extra = [string]$known.Says
            if ($known.Stale) { $made.Fill = [string]$script:PictureStaleFill; $made.Pale = $true }
        }
    }
    return $made
}

function Get-NetworksMapHosts {
    # The hosts that are in no server list, as the maps draw them: the candidates of the Hosts not in a list view
    # (Get-HostCandidates) that have an address - one the readings saw, else the one Find hosts asked the host at,
    # never a public one.  Each: Key, Name (the short name, or the address of a host without one), Full, Kind, Os,
    # Addresses, Online (the words of the Online column), Stale (those words are "Stale record"), Line (the second
    # line of its box), Says (what its tip adds).  Returns @{ Hosts; ByAddress (address -> host); NoAddress (how many
    # have no address that is known: they cannot be placed) }.  Nothing is asked here.
    param($Model)
    $out = @{ Hosts = @(); ByAddress = @{}; NoAddress = 0 }
    if (-not $Model -or -not (Get-Command Get-HostCandidates -ErrorAction SilentlyContinue)) { return $out }
    $found = $script:HostDiscovery
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($c in @(Get-HostCandidates -Model (Get-HostsModel))) {
        $key = [string]$c.Key
        $check = $null; if ($found.Online -and $found.Online.ContainsKey($key)) { $check = $found.Online[$key] }
        $addresses = @($c.Addresses | ForEach-Object { [string]$_ })
        if ($addresses.Count -eq 0 -and $check -and $check.Address -and -not $check.Public) { $addresses = @([string]$check.Address) }
        if ($addresses.Count -eq 0) { $out.NoAddress++; continue }
        $online = Get-HostOnlineText -Check $check -LastLogon $c.LastLogon
        $name = [string]$c.Host; if ($name -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { $name = Get-ShortServerName $name }
        $line = [string]$c.Kind
        if ($line -eq 'Address without a name') { $line = 'no name in DNS' } elseif ($line -eq 'Directory not read') { $line = 'named by DNS' }
        $says = ((@([string]$c.Kind, [string]$c.Os, $(if ($online -ne 'Not checked') { 'online: ' + $online } else { '' })) | Where-Object { $_ }) -join ', ')
        $made = [pscustomobject]@{ Key = $key; Name = $name; Full = [string]$c.Host; Kind = [string]$c.Kind; Os = [string]$c.Os; Addresses = $addresses; Online = $online; Stale = ($online -eq 'Stale record'); Line = $line; Says = $says }
        $list.Add($made)
        foreach ($a in $addresses) { if (-not $out.ByAddress.ContainsKey($a)) { $out.ByAddress[$a] = $made } }
    }
    $out.Hosts = $list.ToArray()
    return $out
}

function Get-NetworksMapHostPlaces {
    # Where the hosts in no list stand among the servers shown: BySubnet (subnet -> the hosts with an address in it;
    # a host with addresses in two subnets stands in the first) and Elsewhere (how many have no address in a subnet
    # of the servers shown)
    param($Model, $Hosts)
    $by = @{}; $elsewhere = 0
    if ($Hosts) {
        foreach ($h in @($Hosts.Hosts)) {
            $at = ''
            foreach ($a in @($h.Addresses)) { $k = Get-NetworksMapAddressKind -Model $Model -Address ([string]$a); if ($k.Kind -eq 'fleet') { $at = [string]$k.Net; break } }
            if (-not $at) { $elsewhere++; continue }
            if (-not $by.ContainsKey($at)) { $by[$at] = New-Object System.Collections.ArrayList }
            [void]$by[$at].Add($h)
        }
    }
    return @{ BySubnet = $by; Elsewhere = $elsewhere }
}

function Get-NetworksMapHostCountText {
    # 'N host(s) in no list', and how many of them are stale records - '' when the subnet has none
    param($Places, [string]$Subnet)
    if (-not $Places -or -not $Places.BySubnet.ContainsKey($Subnet)) { return '' }
    $list = @($Places.BySubnet[$Subnet]); $stale = @($list | Where-Object { $_.Stale }).Count
    return ('{0} host(s) in no list{1}' -f $list.Count, $(if ($stale -gt 0) { ', {0} stale' -f $stale } else { '' }))
}

function Add-NetworksMapHostNodes {
    # The hosts in no list that have an address in a subnet, as boxes of its band, under its servers: a row of those
    # that are there, and under it a row of the stale records, grey.  Each row holds -Rows rows of boxes at most: the
    # ones in the most connections first, the rest counted.  An arrow of a connection with such a host goes to its
    # box (the scene keeps address -> box in HostAt).
    param($Scene, $Band, [string]$Subnet, [int]$Rows = 1)
    if (-not $Scene.Places -or -not $Scene.Places.BySubnet.ContainsKey($Subnet)) { return }
    $order = (@((Get-NetworkRoles).Tiers).Count - 1) * 10 + 7
    foreach ($h in @($Scene.Places.BySubnet[$Subnet])) {
        $lane = 'HOSTS IN NO LIST'; $at = $order; $fill = '#FFFFFF'
        if ($h.Stale) { $lane = 'STALE RECORDS'; $at = $order + 1; $fill = [string]$script:PictureStaleFill }
        $tip = ((@([string]$h.Full, (@($h.Addresses) -join ', '), 'in no server list', [string]$h.Says) | Where-Object { $_ }) -join '   -   ')
        $n = Add-NetworksMapNode -Scene $Scene -Band $Band -Lane $lane -LaneOrder $at -LaneRows $Rows -Id ('host:' + $h.Key) -Kind 'host' -Title ([string]$h.Name) -Line2 ([string]$h.Line) -Line3 (@($h.Addresses) -join ', ') -Tip $tip -Target @{ Scope = 'A host'; Item = [string]$h.Key } -Fill $fill
        $n.Pale = [bool]$h.Stale; $n.Full = [string]$h.Full
        foreach ($a in @($h.Addresses)) { if (-not $Scene.HostAt.ContainsKey([string]$a)) { $Scene.HostAt[[string]$a] = $n } }
    }
}

function Add-NetworksMapFlows {
    # The connections of a set of servers (-Place: server -> its box) as arrows: between two of the set; from a
    # server of the fleet that is not of the set (its box goes into -BandIn) or to one (-BandOut); and - with
    # -Outside - from and to the addresses that no server shown has.  -Common $false leaves out the services nearly
    # every server uses.
    param($Scene, $Model, [hashtable]$Place, $BandIn, $BandOut, [bool]$Outside = $true, [bool]$Common = $true)
    $done = @{}
    foreach ($s in @($Place.Keys)) {
        if (-not $Model.EdgesOf.ContainsKey($s)) { continue }
        foreach ($e in $Model.EdgesOf[$s]) {
            $k = $e.From + '|' + $e.To + '|' + $e.Port; if ($done.ContainsKey($k)) { continue }; $done[$k] = $true
            if ($e.Shared -and -not $Common) { continue }
            $a = $Place[$e.From]; $b = $Place[$e.To]
            if (-not $a -and $BandIn) { $a = Add-NetworksMapServerNode -Scene $Scene -Band $BandIn -Model $Model -Server $e.From -Side 'in' }
            if (-not $b -and $BandOut) { $b = Add-NetworksMapServerNode -Scene $Scene -Band $BandOut -Model $Model -Server $e.To -Side 'out' }
            Add-NetworksMapEdge -Scene $Scene -From $a -To $b -What (Get-NetworksMapPortText -Port $e.Port -Service $e.Service) -Shared ([bool]$e.Shared) -Times ([int]$e.Times) -Last ([string]$e.Last)
        }
    }
    if (-not $Outside -or -not $BandIn -or -not $BandOut) { return }
    $rows = @(foreach ($s in @($Place.Keys)) { if ($Model.OutsideOf.ContainsKey($s)) { foreach ($o in $Model.OutsideOf[$s]) { if ($Common -or -not $o.Shared) { $o } } } })
    $single = [int]$script:NetworksMapMetrics.Single
    # a host in no list that stands in a subnet drawn here has its box there: its connections go to that box
    $boxed = $Scene.HostAt
    $loose = @($rows | Where-Object { -not $boxed.ContainsKey([string]$_.Address) })
    $groupIn = (@($loose | Where-Object { $_.Dir -eq 'in' } | ForEach-Object { $_.Address } | Select-Object -Unique).Count -gt $single)
    $groupOut = (@($loose | Where-Object { $_.Dir -ne 'in' } | ForEach-Object { $_.Address } | Select-Object -Unique).Count -gt $single)
    foreach ($o in $rows) {
        $what = Get-NetworksMapPortText -Port $o.Port -Service $o.Service
        $n = $boxed[[string]$o.Address]
        if ($o.Dir -eq 'in') {
            if (-not $n) { $n = Add-NetworksMapOutsideNode -Scene $Scene -Band $BandIn -Model $Model -Side 'in' -Address $o.Address -Grouped $groupIn }
            Add-NetworksMapEdge -Scene $Scene -From $n -To $Place[$o.Server] -What $what -Shared ([bool]$o.Shared) -Times ([int]$o.Times) -Last ([string]$o.Last)
        } else {
            if (-not $n) { $n = Add-NetworksMapOutsideNode -Scene $Scene -Band $BandOut -Model $Model -Side 'out' -Address $o.Address -Grouped $groupOut }
            Add-NetworksMapEdge -Scene $Scene -From $Place[$o.Server] -To $n -What $what -Shared ([bool]$o.Shared) -Times ([int]$o.Times) -Last ([string]$o.Last)
        }
    }
}

function Get-NetworksMapSubnetText {
    # A subnet's line under its name: its gateway, how many servers, its static routes
    param($Model, $Subnet)
    $count = @($Subnet.Members | ForEach-Object { $_.Server } | Select-Object -Unique).Count
    $text = 'no gateway on these servers'; if (@($Subnet.Gateways).Count -gt 0) { $text = 'gateway ' + (@($Subnet.Gateways) -join ', ') }
    $text += ('   -   {0} server(s)' -f $count)
    $static = @(foreach ($m in @($Subnet.Members | ForEach-Object { $_.Server } | Select-Object -Unique)) { foreach ($r in @($Model.Servers[$m].Routes | Where-Object { $_.Kind -eq 'static' })) { '{0} via {1}' -f $r.Destination, $r.NextHop } }) | Select-Object -Unique
    if (@($static).Count -gt 0) { $text += ('   -   static route: ' + (@($static | Select-Object -First 2) -join '; ') + $(if (@($static).Count -gt 2) { ' +{0} more' -f (@($static).Count - 2) } else { '' })) }
    return $text
}

function Add-NetworksMapEverything {
    # Every subnet of the servers shown with its servers, between the addresses outside the fleet that call in (top)
    # and the ones that are called (bottom).  A server with addresses in two subnets is drawn in the first.  The
    # subnets with web servers come first, the ones that hold only services of the fleet last.
    param($Scene, $Model, [bool]$Outside = $true, [bool]$Common = $true)
    $Scene.Title = 'Network map: everything'; $Scene.Rail = $true
    $Scene.Subtitle = ('{0} server(s) with a reading, {1} subnet(s)' -f $Model.Servers.Count, @($Model.Subnets).Count)
    $bandIn = $null; $bandOut = $null
    if ($Outside) { $bandIn = Add-NetworksMapBand -Scene $Scene -Key 'in' -Kind 'in' -Title 'INGRESS: ADDRESSES OUTSIDE THE FLEET THAT CALL IN' }
    $first = @{}; foreach ($sn in $Model.Subnets) { foreach ($m in $sn.Members) { if (-not $first.ContainsKey($m.Server)) { $first[$m.Server] = [string]$sn.Subnet } } }
    $lanes = @{}; foreach ($n in $Model.Servers.Keys) { $lanes[$n] = Get-NetworksMapLane -Model $Model -Server $n }
    $order = @(@(foreach ($sn in $Model.Subnets) {
        $mine = @(foreach ($n in $Model.Servers.Keys) { if ($first[$n] -eq $sn.Subnet) { $n } })
        $rank = 99; foreach ($n in $mine) { if ($lanes[$n].Order -lt $rank) { $rank = [int]$lanes[$n].Order } }
        [pscustomobject]@{ Subnet = $sn; Mine = $mine; Rank = $rank; Key = (Get-SubnetSortKey $sn.Subnet) }
    }) | Sort-Object Rank, Key)
    $place = @{}
    foreach ($o in $order) {
        $sn = $o.Subnet
        $sub = Get-NetworksMapSubnetText -Model $Model -Subnet $sn
        $more = Get-NetworksMapHostCountText -Places $Scene.Places -Subnet ([string]$sn.Subnet); if ($more) { $sub += '   -   ' + $more }
        $here = @($sn.Members | ForEach-Object { Get-ShortServerName $_.Server } | Select-Object -Unique)
        $elsewhere = ('{0}{1}: drawn in another of {2} subnets' -f (@($here | Select-Object -First 6) -join ', '), $(if ($here.Count -gt 6) { ' +{0} more' -f ($here.Count - 6) } else { '' }), $(if ($here.Count -eq 1) { 'its' } else { 'their' }))
        $band = Add-NetworksMapBand -Scene $Scene -Key ('subnet:' + $sn.Subnet) -Kind 'subnet' -Title ('SUBNET ' + $sn.Subnet) -Sub $sub -Target @{ Scope = 'A subnet'; Item = [string]$sn.Subnet } -Rows 2 -Empty $elsewhere
        $band.Gateway = (@($sn.Gateways).Count -gt 0); $band.Tip = ('subnet {0}   -   {1}' -f $sn.Subnet, $sub)
        foreach ($n in $o.Mine) { $place[$n] = Add-NetworksMapServerNode -Scene $Scene -Band $band -Model $Model -Server $n -Lane $lanes[$n].Label -LaneOrder $lanes[$n].Order -Fill $lanes[$n].Fill }
        Add-NetworksMapHostNodes -Scene $Scene -Band $band -Subnet ([string]$sn.Subnet) -Rows 1
    }
    $loose = @(foreach ($n in $Model.Servers.Keys) { if (-not $first.ContainsKey($n)) { $n } })
    if ($loose.Count -gt 0) {
        $band = Add-NetworksMapBand -Scene $Scene -Key 'nosubnet' -Kind 'subnet' -Title 'NO SUBNET READ' -Sub ('{0} server(s)' -f $loose.Count) -Rows 2
        foreach ($n in $loose) { $place[$n] = Add-NetworksMapServerNode -Scene $Scene -Band $band -Model $Model -Server $n -Lane $lanes[$n].Label -LaneOrder $lanes[$n].Order -Fill $lanes[$n].Fill }
    }
    if ($Outside) { $bandOut = Add-NetworksMapBand -Scene $Scene -Key 'out' -Kind 'out' -Title 'EGRESS: ADDRESSES OUTSIDE THE FLEET THAT ARE CALLED' }
    Add-NetworksMapFlows -Scene $Scene -Model $Model -Place $place -BandIn $bandIn -BandOut $bandOut -Outside $Outside -Common $Common
    $unread = @($Model.Names | Where-Object { -not $Model.Servers.Contains($_) }).Count
    if ($unread -gt 0) { $Scene.Notes += ('{0} server(s) shown have no reading and are not drawn' -f $unread) }
    if ($Scene.Places -and $Scene.Hosts) {
        $apart = [int]$Scene.Places.Elsewhere; $unplaced = [int]$Scene.Hosts.NoAddress
        if ($apart -gt 0) { $Scene.Notes += ('{0} host(s) in no list have no address in a subnet of the servers shown: each is drawn where a server shown has a connection with it' -f $apart) }
        if ($unplaced -gt 0) { $Scene.Notes += ('{0} host(s) in no list have no address that is known and are not drawn: the Hosts not in a list view has them' -f $unplaced) }
    }
}

function Add-NetworksMapSubnet {
    # One subnet: who calls into it, its servers, what they call
    param($Scene, $Model, [string]$Subnet, [bool]$Outside = $true, [bool]$Common = $true)
    $sn = $null; foreach ($x in $Model.Subnets) { if ($x.Subnet -eq $Subnet) { $sn = $x } }
    if (-not $sn) { $Scene.Title = 'Network map: subnet ' + $Subnet; $Scene.Message = ('The subnet {0} is not among the servers shown.' -f $Subnet); return }
    $Scene.Title = 'Network map: subnet ' + $Subnet; $Scene.Rail = $true
    $Scene.Subtitle = 'who calls into the subnet, its servers, what they call'
    $bandIn = Add-NetworksMapBand -Scene $Scene -Key 'in' -Kind 'in' -Title 'INGRESS: WHO CALLS INTO THE SUBNET'
    $sub = Get-NetworksMapSubnetText -Model $Model -Subnet $sn
    $more = Get-NetworksMapHostCountText -Places $Scene.Places -Subnet $Subnet; if ($more) { $sub += '   -   ' + $more }
    $band = Add-NetworksMapBand -Scene $Scene -Key ('subnet:' + $Subnet) -Kind 'subnet' -Title ('SUBNET ' + $Subnet) -Sub $sub -Rows 4
    $band.Gateway = (@($sn.Gateways).Count -gt 0)
    $bandOut = Add-NetworksMapBand -Scene $Scene -Key 'out' -Kind 'out' -Title 'EGRESS: WHAT THE SUBNET CALLS'
    $place = @{}
    foreach ($m in @($sn.Members | Sort-Object { ConvertTo-IPv4Number $_.Address })) {
        if ($place.ContainsKey($m.Server)) { continue }
        $lane = Get-NetworksMapLane -Model $Model -Server $m.Server
        $place[$m.Server] = Add-NetworksMapServerNode -Scene $Scene -Band $band -Model $Model -Server $m.Server -Lane $lane.Label -LaneOrder $lane.Order -Fill $lane.Fill
    }
    Add-NetworksMapHostNodes -Scene $Scene -Band $band -Subnet $Subnet -Rows 2
    Add-NetworksMapFlows -Scene $Scene -Model $Model -Place $place -BandIn $bandIn -BandOut $bandOut -Outside $Outside -Common $Common
}

function Add-NetworksMapApplication {
    # One application, named or a candidate: who calls it, its servers by tier, what it calls
    param($Scene, $Model, [object[]]$Applications = @(), [string]$Id, [bool]$Outside = $true, [bool]$Common = $true)
    $app = $null; foreach ($a in @($Applications)) { if ($a.Id -eq $Id) { $app = $a; break } }
    if (-not $app) { $Scene.Title = 'Network map: application'; $Scene.Message = 'The application is no longer in the list.'; return }
    $Scene.Title = 'Network map: application ' + $app.Name
    $Scene.Subtitle = ('{0}, {1} server(s): who calls it, its servers by tier, what it calls' -f $(if ($app.Candidate) { 'candidate' } else { 'named' }), @($app.Servers).Count)
    $tiers = @((Get-NetworkRoles).Tiers)
    $bandIn = Add-NetworksMapBand -Scene $Scene -Key 'in' -Kind 'in' -Title 'INGRESS: WHO CALLS THE APPLICATION'
    $place = @{}; $i = 0
    foreach ($tn in $tiers) {
        $mine = @(foreach ($s in @($app.Servers)) { if ((Get-ServerTierInfo -Model $Model -Server $s).Tier -eq $tn) { $s } })
        if ($mine.Count -gt 0) {
            $band = Add-NetworksMapBand -Scene $Scene -Key ('tier:' + $tn) -Kind 'tier' -Title (([string]$tn).ToUpperInvariant() + ' TIER') -Sub ('{0} server(s)' -f $mine.Count) -Rows 3
            foreach ($s in $mine) { $place[$s] = Add-NetworksMapServerNode -Scene $Scene -Band $band -Model $Model -Server $s -Fill ([string]$script:PictureTierFill[[math]::Min($i, $script:PictureTierFill.Count - 1)]) }
        }
        $i++
    }
    $bandOut = Add-NetworksMapBand -Scene $Scene -Key 'out' -Kind 'out' -Title 'EGRESS: WHAT THE APPLICATION CALLS'
    Add-NetworksMapFlows -Scene $Scene -Model $Model -Place $place -BandIn $bandIn -BandOut $bandOut -Outside $Outside -Common $Common
}

function Add-NetworksMapListenerNode {
    # A listening port of the server as a box: what listens there, and what the server's own firewall does with it
    param($Scene, $Band, $Parsed, [int]$Port, [string]$Protocol = 'TCP', [string]$Service = '')
    $id = 'lst:' + $Protocol + '|' + $Port
    if ($Scene.Nodes.Contains($id)) { return $Scene.Nodes[$id] }
    $l = $Parsed.ListenerAt[$Protocol + '|' + $Port]
    if (-not $l) {
        $title = ('{0} {1} {2}' -f $Protocol, $Port, $Service).Trim()
        return (Add-NetworksMapNode -Scene $Scene -Band $Band -Lane 'LISTENS' -LaneOrder 0 -Id $id -Kind 'listener' -Title $title -Line2 'nothing listened at the last check' -Tip ($title + '   -   a connection was seen; nothing listened there at the last check') -Fill '#F2F2F2')
    }
    $f = Get-ListenerFirewall -Parsed $Parsed -Listener $l
    $reach = [string]$f.Verdict; if ($f.Verdict -eq 'Allowed' -and $f.From) { $reach = 'Allowed from ' + $f.From }
    $title = ('{0} {1} {2}' -f $l.Protocol, $l.Port, $l.Service).Trim()
    $tip = ('{0}   -   {1}   -   firewall: {2} ({3})' -f $title, $l.Software, $reach, $f.Text)
    return (Add-NetworksMapNode -Scene $Scene -Band $Band -Lane 'LISTENS' -LaneOrder 0 -Id $id -Kind 'listener' -Title $title -Line2 ([string]$l.Software) -Line3 ('firewall: ' + $reach) -Tip $tip -Fill ([string]$script:PictureTierFill[0]))
}

function Add-NetworksMapProgramNode {
    # A program of the server that calls out, as a box.  No program: the other end saw the connection, this end did not.
    param($Scene, $Band, $Model, [string]$Server, [string]$Program = '')
    $id = 'prg:' + $Program
    if ($Scene.Nodes.Contains($id)) { return $Scene.Nodes[$id] }
    if (-not $Program) { return (Add-NetworksMapNode -Scene $Scene -Band $Band -Lane 'CALLS OUT' -LaneOrder 1 -Id $id -Kind 'program' -Title 'A program of this server' -Line2 'seen at the other end only' -Tip 'seen by the listening end; this server''s check missed the program' -Fill '#F7F8FA') }
    $name = Get-ProgramSoftware -Model $Model -Server $Server -Program $Program
    $second = ''; if ($name -ne $Program) { $second = $Program }
    return (Add-NetworksMapNode -Scene $Scene -Band $Band -Lane 'CALLS OUT' -LaneOrder 1 -Id $id -Kind 'program' -Title $name -Line2 $second -Tip ((@($name, $second) | Where-Object { $_ }) -join '   -   ') -Fill '#F7F8FA')
}

function Add-NetworksMapServer {
    # One server: who calls it; in the middle what listens on it (each port with what its firewall does with it) and
    # under that the programs that call out; then what they call.  The heading leads on to its subnets and to the
    # applications it is in.
    param($Scene, $Model, [object[]]$Applications = @(), [string]$Server, [bool]$Outside = $true, [bool]$Common = $true)
    $p = $Model.Servers[$Server]
    $Scene.Title = 'Network map: server ' + (Get-ShortServerName $Server)
    if (-not $p) { $Scene.Message = ('There is no reading of {0}: check its network first.' -f $Server); return }
    $Scene.Subtitle = 'who calls it, what listens on it, the programs that call out, what they call'
    $addr = (@(foreach ($ad in $p.Adapters) { foreach ($a in $ad.Addresses) { if (-not $a.V6) { $a.Address } } }) -join ', ')
    $full = $Server; if ($p.Fqdn) { $full = [string]$p.Fqdn }
    $bandIn = Add-NetworksMapBand -Scene $Scene -Key 'in' -Kind 'in' -Title 'INGRESS: WHO CALLS THE SERVER'
    $band = Add-NetworksMapBand -Scene $Scene -Key 'server' -Kind 'server' -Title $full.ToUpperInvariant() -Sub ('{0}   -   firewall {1}' -f $addr, (Get-FirewallSummaryText -Parsed $p)) -Rows 2 -Empty 'nothing of its own listens, and it was not seen calling out'
    $links = @(foreach ($sn in @($p.Subnets)) { @{ Text = 'subnet ' + $sn; Target = @{ Scope = 'A subnet'; Item = [string]$sn }; Tip = 'the map of subnet ' + $sn } })
    foreach ($a in @($Applications)) { if (@($a.Servers) -contains $Server) { $links += @{ Text = 'application ' + $a.Name; Target = @{ Scope = 'An application'; Item = [string]$a.Id }; Tip = 'the map of the application ' + $a.Name } } }
    $band.Links = $links
    $bandOut = Add-NetworksMapBand -Scene $Scene -Key 'out' -Kind 'out' -Title 'EGRESS: WHAT THE SERVER CALLS'
    # what the server is there for: the ports that are its own, whoever calls (TCP before UDP; a service once)
    $dynamic = [int](Get-NetworkRoles).DynamicFrom; $had = @{}
    foreach ($l in @($p.Listeners | Sort-Object Protocol, Port)) {
        if ($l.Local -or -not $l.Role -or ($l.Shared -and -not $l.ServerRole) -or $l.Port -ge $dynamic) { continue }
        $k = [string]$l.Service; if (-not $k) { $k = [string]$l.Port }
        if ($had.ContainsKey($k)) { continue }; $had[$k] = $true
        $null = Add-NetworksMapListenerNode -Scene $Scene -Band $band -Parsed $p -Port $l.Port -Protocol $l.Protocol
    }
    if ($Model.EdgesOf.ContainsKey($Server)) {
        foreach ($e in $Model.EdgesOf[$Server]) {
            if ($e.Shared -and -not $Common) { continue }
            $what = Get-NetworksMapPortText -Port $e.Port -Service $e.Service
            if ($e.To -eq $Server) {
                $from = Add-NetworksMapServerNode -Scene $Scene -Band $bandIn -Model $Model -Server $e.From -Side 'in'
                $to = Add-NetworksMapListenerNode -Scene $Scene -Band $band -Parsed $p -Port $e.Port -Service $e.Service
                Add-NetworksMapEdge -Scene $Scene -From $from -To $to -What $what -Shared ([bool]$e.Shared) -Times ([int]$e.Times) -Last ([string]$e.Last)
            }
            if ($e.From -eq $Server) {
                $to = Add-NetworksMapServerNode -Scene $Scene -Band $bandOut -Model $Model -Server $e.To -Side 'out'
                $programs = @($e.Programs); if ($programs.Count -eq 0) { $programs = @('') }
                foreach ($x in $programs) {
                    $from = Add-NetworksMapProgramNode -Scene $Scene -Band $band -Model $Model -Server $Server -Program ([string]$x)
                    Add-NetworksMapEdge -Scene $Scene -From $from -To $to -What $what -Shared ([bool]$e.Shared) -Times ([int]$e.Times) -Last ([string]$e.Last)
                }
            }
        }
    }
    # one program of the server calling another on a port of the server itself
    foreach ($c in @($Model.Local | Where-Object { $_.Server -eq $Server })) {
        $l = $p.ListenerAt['TCP|' + $c.Port]
        $svc = $null; if (-not $l) { $svc = Get-NetworkService -Port $c.Port }
        $shared = $(if ($l) { [bool]$l.Shared } else { [bool]$svc.Shared })
        if ($shared -and -not $Common) { continue }
        $from = Add-NetworksMapProgramNode -Scene $Scene -Band $band -Model $Model -Server $Server -Program ([string]$c.Program)
        $to = Add-NetworksMapListenerNode -Scene $Scene -Band $band -Parsed $p -Port $c.Port -Service $(if ($l) { [string]$l.Service } else { [string]$svc.Name })
        Add-NetworksMapEdge -Scene $Scene -From $from -To $to -What (Get-NetworksMapPortText -Port $c.Port -Service $(if ($l) { [string]$l.Service } else { [string]$svc.Name })) -Shared $shared -Times ([int]$c.Times) -Last ([string]$c.Last)
    }
    if (-not $Outside) { return }
    $rows = @(); if ($Model.OutsideOf.ContainsKey($Server)) { $rows = @(foreach ($o in $Model.OutsideOf[$Server]) { if ($Common -or -not $o.Shared) { $o } }) }
    $single = [int]$script:NetworksMapMetrics.Single
    $groupIn = (@($rows | Where-Object { $_.Dir -eq 'in' } | ForEach-Object { $_.Address } | Select-Object -Unique).Count -gt $single)
    $groupOut = (@($rows | Where-Object { $_.Dir -ne 'in' } | ForEach-Object { $_.Address } | Select-Object -Unique).Count -gt $single)
    foreach ($o in $rows) {
        $what = Get-NetworksMapPortText -Port $o.Port -Service $o.Service
        if ($o.Dir -eq 'in') {
            $from = Add-NetworksMapOutsideNode -Scene $Scene -Band $bandIn -Model $Model -Side 'in' -Address $o.Address -Grouped $groupIn
            $to = Add-NetworksMapListenerNode -Scene $Scene -Band $band -Parsed $p -Port $o.Port -Service $o.Service
        } else {
            $from = Add-NetworksMapProgramNode -Scene $Scene -Band $band -Model $Model -Server $Server -Program ([string]$o.Program)
            $to = Add-NetworksMapOutsideNode -Scene $Scene -Band $bandOut -Model $Model -Side 'out' -Address $o.Address -Grouped $groupOut
        }
        Add-NetworksMapEdge -Scene $Scene -From $from -To $to -What $what -Shared ([bool]$o.Shared) -Times ([int]$o.Times) -Last ([string]$o.Last)
    }
    # the callers past the limit of the check: counted there, not kept one by one
    foreach ($c in $p.Seen) {
        if ($c.Address -ne 'others' -or $c.Dir -ne 'in') { continue }
        $l = $p.ListenerAt['TCP|' + $c.Port]
        if ($l -and $l.Shared -and -not $Common) { continue }
        $from = Add-NetworksMapNode -Scene $Scene -Band $bandIn -Id 'out:in:others' -Kind 'outside' -Title 'More callers' -Tip 'callers past the limit of the check: counted, not kept one by one'
        $from.AddressKind = 'others'
        $to = Add-NetworksMapListenerNode -Scene $Scene -Band $band -Parsed $p -Port $c.Port -Service $(if ($l) { [string]$l.Service } else { '' })
        Add-NetworksMapEdge -Scene $Scene -From $from -To $to -What (Get-NetworksMapPortText -Port $c.Port -Service $(if ($l) { [string]$l.Service } else { '' })) -Shared $(if ($l) { [bool]$l.Shared } else { $false }) -Times ([int]$c.Times) -Last ([string]$c.Last)
        if ([int]$c.Most -gt [int]$from.Weight) { $from.Weight = [int]$c.Most }
    }
}

function Get-NetworksMapOneRow {
    # The servers of a subnet, few enough for one row: its lanes then stand side by side, and the row is named after
    # them in that order.  The space between two lanes - or -1 when the lanes stand under each other (one lane, boxes
    # counted and not drawn, or more boxes than a row holds)
    param($Band)
    $m = $script:NetworksMapMetrics
    $lanes = @($Band.Lanes.Values)
    if ($Band.Kind -ne 'subnet' -or $lanes.Count -lt 2) { return -1 }
    $total = 0
    foreach ($lane in $lanes) { if ($lane.More -gt 0) { return -1 }; $total += @($lane.Nodes).Count }
    $room = ($m.PerRow - $total) * ($m.NodeW + $m.GapX)
    $between = [int][math]::Min(24, [math]::Floor($room / ($lanes.Count - 1)))
    if ($between -lt 10) { return -1 }
    return $between
}

function Complete-NetworksMapScene {
    # The scene made ready to draw: a row keeps its busiest boxes and counts the rest; an arrow to a box that is not
    # drawn is counted; a caller or a called box left without an arrow goes; the callers and the called stand above
    # and below the boxes they connect to; and a box of addresses says how many they are and what for.
    param($Scene)
    $perRow = [int]$script:NetworksMapMetrics.PerRow
    foreach ($band in $Scene.Bands) {
        foreach ($key in @($band.Lanes.Keys)) {
            $lane = $band.Lanes[$key]
            $list = @($lane.Nodes)
            $cap = $perRow * [int]$band.Rows
            if ([int]$lane.Rows -gt 0) { $cap = $perRow * [int]$lane.Rows }
            if ($list.Count -gt $cap -or $band.Kind -in 'in', 'out') { $list = @($list | Sort-Object @{ Expression = { [int]$_.Weight }; Descending = $true }, Title) }
            if ($list.Count -gt $cap) {
                foreach ($n in @($list | Select-Object -Skip ($cap - 1))) { $Scene.Nodes.Remove($n.Id) }
                $lane.More = $list.Count - ($cap - 1); $list = @($list | Select-Object -First ($cap - 1))
            }
            $lane.Nodes = $list
        }
    }
    foreach ($key in @($Scene.Edges.Keys)) {
        $e = $Scene.Edges[$key]
        if (-not $Scene.Nodes.Contains($e.From.Id) -or -not $Scene.Nodes.Contains($e.To.Id)) { $Scene.Edges.Remove($key); $Scene.Dropped += [int]$e.Count }
    }
    $live = @{}; foreach ($e in $Scene.Edges.Values) { $live[$e.From.Id] = $true; $live[$e.To.Id] = $true }
    # where a box stands in its row, 0 to 1: the callers and the called are put in the order of the boxes they connect to
    $spot = @{}
    foreach ($band in $Scene.Bands) {
        if ($band.Kind -in 'in', 'out') { continue }
        if ((Get-NetworksMapOneRow -Band $band) -ge 0) {
            $all = @(foreach ($lane in @($band.Lanes.Values | Sort-Object Key)) { foreach ($n in $lane.Nodes) { $n } }); $i = 0
            foreach ($n in $all) { $spot[$n.Id] = ($i + 0.5) / $all.Count; $i++ }
            continue
        }
        foreach ($lane in $band.Lanes.Values) { $i = 0; foreach ($n in $lane.Nodes) { $inRow = [math]::Min($perRow, $lane.Nodes.Count - [int][math]::Floor($i / $perRow) * $perRow); $spot[$n.Id] = (($i % $perRow) + 0.5) / [math]::Max(1, $inRow); $i++ } }
    }
    $pull = @{}
    foreach ($e in $Scene.Edges.Values) {
        foreach ($pair in @(@($e.From, $e.To), @($e.To, $e.From))) {
            if ($pair[0].Band.Kind -notin 'in', 'out' -or -not $spot.ContainsKey($pair[1].Id)) { continue }
            if (-not $pull.ContainsKey($pair[0].Id)) { $pull[$pair[0].Id] = @(0.0, 0) }
            $pull[$pair[0].Id][0] += [double]$spot[$pair[1].Id]; $pull[$pair[0].Id][1]++
        }
    }
    foreach ($band in @($Scene.Bands)) {
        if ($band.Kind -in 'in', 'out') {
            foreach ($key in @($band.Lanes.Keys)) {
                $lane = $band.Lanes[$key]
                $keep = @(foreach ($n in $lane.Nodes) { if ($live.ContainsKey($n.Id)) { $n } else { $Scene.Nodes.Remove($n.Id) } })
                $sorted = @($keep | Sort-Object { if ($pull.ContainsKey($_.Id)) { $pull[$_.Id][0] / $pull[$_.Id][1] } else { 0.5 } })
                # more than one row of them: rows of nearly equal length, each spread over the whole width - the first
                # box goes to the first row, the second to the next - and the count of the rest ends the last row
                $cells = $sorted.Count; if ($lane.More -gt 0) { $cells++ }
                $lines = [int][math]::Ceiling($cells / [double]$perRow)
                if ($lines -gt 1) {
                    $sizes = @(); $rest = $cells
                    for ($r = 0; $r -lt $lines; $r++) { $take = [int][math]::Ceiling($rest / [double]($lines - $r)); $sizes += $take; $rest -= $take }
                    $room = @(foreach ($size in $sizes) { [int]$size }); if ($lane.More -gt 0) { $room[$lines - 1]-- }
                    $byRow = @(); for ($r = 0; $r -lt $lines; $r++) { $byRow += , (New-Object System.Collections.ArrayList) }
                    $r = 0
                    foreach ($n in $sorted) {
                        $tried = 0; while ($byRow[$r].Count -ge $room[$r] -and $tried -lt $lines) { $r = ($r + 1) % $lines; $tried++ }
                        [void]$byRow[$r].Add($n); $r = ($r + 1) % $lines
                    }
                    $sorted = @(foreach ($list in $byRow) { foreach ($n in $list) { $n } })
                    $lane.Sizes = $sizes
                }
                $lane.Nodes = $sorted
                if ($lane.Nodes.Count -eq 0 -and $lane.More -eq 0) { $band.Lanes.Remove($key) }
            }
        }
        $band.LaneList = @($band.Lanes.Values | Sort-Object Key)
    }
    foreach ($n in $Scene.Nodes.Values) {
        if ($n.Kind -eq 'host') {
            # a host in its subnet: its tip says what the arrows to it are for as well
            if ($n.Says.Count -gt 0) { $n.Tip = ([string]$n.Tip + '   -   ' + ((@($n.Says | Select-Object -First 8)) -join ', ')) }
            continue
        }
        if ($n.Kind -ne 'outside') { continue }
        $count = $n.Members.Count
        $what = $(switch ($n.AddressKind) { 'fleet' { 'not in the server list' } 'public' { 'public address' } 'v6' { 'IPv6 address' } default { 'outside the fleet' } })
        $named = [bool]$n.Full
        if ($n.AddressKind -eq 'others') { $n.Line2 = 'counted, not kept one by one' }
        elseif ($n.Id -like 'out:*:net:*') { $n.Line2 = $(if ($n.AddressKind -eq 'fleet') { '{0} not in the server list' -f $count } else { '{0} address(es)' -f $count }) }
        elseif ($named) { $n.Line2 = [string]$n.Members[0] }      # drawn under its name: the address is its second line
        else { $n.Line2 = $what }
        $n.Line3 = ((@($n.Says | Select-Object -First 3) -join ', ') + $(if ($n.Says.Count -gt 3) { ' +{0}' -f ($n.Says.Count - 3) } else { '' }))
        $listed = ''; if ($count -gt 1) { $listed = ((@($n.Members | Select-Object -First 8) -join ', ') + $(if ($count -gt 8) { ' +{0} more' -f ($count - 8) } else { '' })) }
        $first = [string]$n.Title; $second = [string]$n.Line2
        if ($named) { $first = [string]$n.Full; $second = ('{0}, {1}' -f $n.Line2, $what) }
        if ($n.AddressKind -ne 'others') { $n.Tip = ((@($first, $second, [string]$n.Extra, $listed, ((@($n.Says | Select-Object -First 8)) -join ', ')) | Where-Object { $_ }) -join '   -   ') }
    }
    $drawn = 0; foreach ($e in $Scene.Edges.Values) { $drawn += [int]$e.Count }
    $servers = @($Scene.Nodes.Values | Where-Object { $_.Kind -eq 'server' } | ForEach-Object { $_.Title } | Select-Object -Unique).Count
    if ($Scene.Scope -eq 'A server') { $servers++ }      # the server the map is of is its middle band, not a box
    $Scene.Summary = ('{0} server(s) and {1} connection(s) drawn' -f $servers, $drawn)
    $others = @($Scene.Nodes.Values | Where-Object { $_.Kind -eq 'host' }).Count
    if ($others -gt 0) { $Scene.Summary = ('{0} server(s), {1} host(s) in no list and {2} connection(s) drawn' -f $servers, $others, $drawn) }
    if ($Scene.Dropped -gt 0) { $Scene.Notes += ('{0} connection(s) go to boxes that are counted, not drawn: the tables list them all' -f $Scene.Dropped) }
}

function New-NetworksMapScene {
    # What one map holds.  -Scope: one of $script:NetworksMapScopes; -Item: the subnet, the server, or the Id of the
    # application.  -Outside $false: without the addresses outside the fleet; -Common $false: without the services
    # nearly every server uses.
    # -Hosts: the hosts in no list (Get-NetworksMapHosts), where the caller has them already - a window draws many
    # maps from one reading of them.  They are drawn with the addresses outside the fleet, so not without -Outside.
    param($Model, [object[]]$Applications = @(), [string]$Scope = 'Everything', [string]$Item = '', [bool]$Outside = $true, [bool]$Common = $true, $Hosts = $null)
    $made = [pscustomobject]@{
        Scope = $Scope; Item = $Item; Title = 'Network map'; Subtitle = ''; Rail = $false; Message = ''; Summary = ''
        Bands = (New-Object System.Collections.ArrayList); Nodes = [ordered]@{}; Edges = [ordered]@{}; Notes = @(); Dropped = 0
        Hits = (New-Object System.Collections.ArrayList); Labels = (New-Object System.Collections.ArrayList); AreaX = 0; Width = 0; Height = 0
        Hosts = $null; Places = $null; HostAt = @{}; Names = @{}
    }
    if ($Model.Servers.Count -eq 0) { $made.Message = 'No server shown has a reading yet: press Check network.'; return $made }
    if ($Outside) {
        if (-not $Hosts) { $Hosts = Get-NetworksMapHosts -Model $Model }
        $made.Hosts = $Hosts; $made.Places = Get-NetworksMapHostPlaces -Model $Model -Hosts $Hosts
        if (Get-Command Get-SeenAddressNames -ErrorAction SilentlyContinue) { $made.Names = Get-SeenAddressNames }
    }
    switch ($Scope) {
        'A subnet'       { $null = Add-NetworksMapSubnet -Scene $made -Model $Model -Subnet $Item -Outside $Outside -Common $Common }
        'A server'       { $null = Add-NetworksMapServer -Scene $made -Model $Model -Applications $Applications -Server $Item -Outside $Outside -Common $Common }
        'An application' { $null = Add-NetworksMapApplication -Scene $made -Model $Model -Applications $Applications -Id $Item -Outside $Outside -Common $Common }
        default          { $null = Add-NetworksMapEverything -Scene $made -Model $Model -Outside $Outside -Common $Common }
    }
    if (-not $made.Message) { $null = Complete-NetworksMapScene -Scene $made }
    return $made
}

function Get-NetworksMapItems {
    # What the second box of the window offers for a scope: Text (shown) and Value (the map's -Item)
    param($Model, [object[]]$Applications = @(), [string]$Scope)
    if ($Scope -eq 'A subnet') { return @(foreach ($sn in $Model.Subnets) { [pscustomobject]@{ Text = [string]$sn.Subnet; Value = [string]$sn.Subnet } }) }
    if ($Scope -eq 'A server') { return @(foreach ($n in $Model.Servers.Keys) { [pscustomobject]@{ Text = [string]$n; Value = [string]$n } }) }
    if ($Scope -eq 'An application') { return @(foreach ($a in @($Applications)) { [pscustomobject]@{ Text = $(if ($a.Candidate) { [string]$a.Name + ' (candidate)' } else { [string]$a.Name }); Value = [string]$a.Id } }) }
    return @()
}

# ---------------------------------------------------------------------
#  THE PICTURE: everything gets its place, then the scene is drawn, and a drawn picture can be checked
# ---------------------------------------------------------------------
function Add-NetworksMapRowName {
    # The name of a row of boxes, written in the column of the band's words: level with the row, and under the words
    # that stand there already (-From).  What comes back is where the next words may begin.
    param($Graphics, $Font, $Words, [string]$Text, [int]$X, [int]$Room, [int]$RowY, [int]$RowH, [int]$From)
    if (-not $Text) { return $From }
    $lines = @(Split-PictureLines -Graphics $Graphics -Text $Text -Font $Font -Width $Room -Most 4)
    $at = [math]::Max($From, $RowY + [int](($RowH - 13 * $lines.Count) / 2))
    foreach ($line in $lines) {
        $size = $Graphics.MeasureString([string]$line, $Font)
        [void]$Words.Add(@{ Text = [string]$line; Style = 'lane'; X = $X; Y = $at; W = [int][math]::Ceiling($size.Width); H = 12; Target = $null; Tip = '' })
        $at += 13
    }
    return ($at + 2)
}

function Set-NetworksMapLayout {
    # Where everything stands.  A band has two parts.  On its left a column for its words and for nothing else: its
    # name, what is said of it, where it leads, the names of its rows - each broken into lines that fit the column
    # ($band.Words: Text, Style, X, Y, W, H; Target and Tip where a click leads on).  Right of the column the boxes,
    # in rows, a row centred ($Scene.AreaX is where they begin).  The arrows are drawn among the boxes and nowhere
    # else (New-NetworksMapPicture), so no word of a band can lie in the way of an arrow or a box, however long it is
    # and however many arrows there are.  A band is as high as its rows or its words, whichever need more.
    # Row counts the rows from the top: an arrow leaves a box downward when its end is in a later row.
    param($Scene)
    $m = $script:NetworksMapMetrics
    $left = 30; if ($Scene.Rail) { $left = 66 }
    $inner = $m.PerRow * ($m.NodeW + $m.GapX) - $m.GapX
    $area = $left + $m.Titles + 20
    $Scene.AreaX = $area
    $Scene.Width = $area + $inner + 20 + 28
    $room = $m.Titles - 18
    $c = New-PictureCanvas -Width 8 -Height 8; $g = $c.Graphics; $t = Get-PictureTools
    try {
        $y = [int]$m.Top; $row = 0
        foreach ($band in $Scene.Bands) {
            $framed = ($band.Kind -notin 'in', 'out')
            $band.X = $left; $band.Y = $y; $band.W = $area + $inner + 20 - $left
            # ---- the words of the band, top to bottom in its column ----
            $words = New-Object System.Collections.ArrayList
            $tx = $left + 10; $ty = $y + 7
            foreach ($line in @(Split-PictureLines -Graphics $g -Text ([string]$band.Title) -Font $t.Bold -Width $room -Most 4)) {
                $size = $g.MeasureString([string]$line, $t.Bold)
                [void]$words.Add(@{ Text = [string]$line; Style = 'title'; X = $tx; Y = $ty; W = [int][math]::Ceiling($size.Width); H = 15; Target = $band.Target; Tip = [string]$band.Tip })
                $ty += 16
            }
            foreach ($part in @(([string]$band.Sub) -split '\s{3}-\s{3}' | Where-Object { $_ })) {
                foreach ($line in @(Split-PictureLines -Graphics $g -Text ([string]$part) -Font $t.Text -Width $room -Most 3)) {
                    $size = $g.MeasureString([string]$line, $t.Text)
                    [void]$words.Add(@{ Text = [string]$line; Style = 'sub'; X = $tx; Y = $ty; W = [int][math]::Ceiling($size.Width); H = 14; Target = $null; Tip = '' })
                    $ty += 15
                }
            }
            foreach ($l in @($band.Links)) {
                $line = Get-FittedText -Graphics $g -Text ([string]$l.Text) -Font $t.Text -Width $room
                $size = $g.MeasureString([string]$line, $t.Text)
                [void]$words.Add(@{ Text = [string]$line; Style = 'link'; X = $tx; Y = $ty; W = [int][math]::Ceiling($size.Width); H = 14; Target = $l.Target; Tip = [string]$l.Tip })
                $ty += 15
            }
            if ($band.LaneList.Count -eq 0) {
                foreach ($line in @(Split-PictureLines -Graphics $g -Text ([string]$band.Empty) -Font $t.Text -Width $room -Most 4)) {
                    $size = $g.MeasureString([string]$line, $t.Text)
                    [void]$words.Add(@{ Text = [string]$line; Style = 'sub'; X = $tx; Y = $ty; W = [int][math]::Ceiling($size.Width); H = 14; Target = $null; Tip = '' })
                    $ty += 15
                }
            }
            $ty += 6
            # ---- its rows of boxes: the first begins where its name, level with it, stands clear of the words above ----
            $ry = $y + $m.Pad
            if (@($band.LaneList | Where-Object { $_.Label }).Count -gt 0) { $ry = [math]::Max($ry, $ty - [int](($m.NodeH - 13) / 2)) }
            $any = $false
            $between = Get-NetworksMapOneRow -Band $band
            if ($between -ge 0) {
                # one row: the lanes side by side, and their names, in that order, as the name of the row
                $count = 0; foreach ($lane in $band.LaneList) { $count += $lane.Nodes.Count }
                $x = $area + [int](($inner - ($count * ($m.NodeW + $m.GapX) - $m.GapX + ($band.LaneList.Count - 1) * $between)) / 2)
                foreach ($lane in $band.LaneList) {
                    foreach ($n in $lane.Nodes) { $n.X = $x; $n.Y = $ry; $n.W = [int]$m.NodeW; $n.H = [int]$m.NodeH; $n.Row = $row; $x += $m.NodeW + $m.GapX }
                    $x += $between
                }
                $names = (@($band.LaneList | ForEach-Object { [string]$_.Label } | Where-Object { $_ }) -join ', ')
                $ty = Add-NetworksMapRowName -Graphics $g -Font $t.Small -Words $words -Text $names -X $tx -Room $room -RowY $ry -RowH $m.NodeH -From $ty
                $row++; $ry += $m.NodeH + $m.RowGap; $any = $true
            }
            foreach ($lane in $band.LaneList) {
                if ($between -ge 0) { break }
                $ty = Add-NetworksMapRowName -Graphics $g -Font $t.Small -Words $words -Text ([string]$lane.Label) -X $tx -Room $room -RowY $ry -RowH $m.NodeH -From $ty
                $cells = $lane.Nodes.Count; if ($lane.More -gt 0) { $cells++ }
                $sizes = @($lane.Sizes)
                if ($sizes.Count -eq 0) { $rest = $cells; while ($rest -gt 0) { $take = [math]::Min([int]$m.PerRow, $rest); $sizes += $take; $rest -= $take } }
                $i = 0; $turn = 0
                foreach ($count in $sizes) {
                    $x = $area + [int](($inner - ($count * ($m.NodeW + $m.GapX) - $m.GapX)) / 2)
                    # two rows of the same length stand half a box apart: an arrow from the far row meets a gap of the near one
                    if ($sizes.Count -gt 1 -and $count -lt $m.PerRow -and @($sizes | Select-Object -Unique).Count -eq 1) { $shift = [int](($m.NodeW + $m.GapX) / 4); if ($turn % 2 -eq 1) { $x += $shift } else { $x -= $shift } }
                    for ($k = 0; $k -lt $count; $k++) {
                        if (($i + $k) -lt $lane.Nodes.Count) { $n = $lane.Nodes[$i + $k]; $n.X = $x; $n.Y = $ry; $n.W = [int]$m.NodeW; $n.H = [int]$m.NodeH; $n.Row = $row }
                        else { $lane.MoreX = $x; $lane.MoreY = $ry; $lane.MoreRow = $row }
                        $x += $m.NodeW + $m.GapX
                    }
                    $i += $count; $turn++; $row++; $ry += $m.NodeH + $m.RowGap; $any = $true
                }
            }
            # under the last row of a framed band there is room for the arrows between two boxes of that row
            $end = $ty + 4
            if ($any) { $end = [math]::Max($end, $ry - $m.RowGap + $(if ($framed) { 34 } else { 12 })) }
            $band.Words = $words
            $band.Height = $end - $y
            $y = $end + $m.BandGap
        }
        $Scene.Height = $y - $m.BandGap + 30 + 16 * @($Scene.Notes).Count + 30
        if ($Scene.Message -or $Scene.Bands.Count -eq 0) { $Scene.Height = 170 }
    } finally { Clear-PictureTools -Tools $t; $g.Dispose(); $c.Bitmap.Dispose() }
}

function Get-NetworksMapWay {
    # Where an arrow passes the rows of boxes that lie between its two ends: for each such row (Row) the X of a gap
    # between two boxes, or beside the row, nearest to the straight line - with where the row begins (Top) and ends
    # (End) on the arrow's way, a little clear of the boxes.  Nothing for an arrow between neighbouring rows.
    param([hashtable]$Rows, [int]$FromRow, [int]$ToRow, [double]$X0, [double]$Y0, [double]$X3, [double]$Y3)
    if ([math]::Abs($ToRow - $FromRow) -lt 2) { return }
    $step = 1; if ($ToRow -lt $FromRow) { $step = -1 }
    for ($r = $FromRow + $step; $r -ne $ToRow; $r += $step) {
        if (-not $Rows.ContainsKey($r)) { continue }
        $rw = $Rows[$r]
        $at = $X0; if ($Y3 -ne $Y0) { $at = $X0 + ($X3 - $X0) * ((($rw.Top + $rw.End) / 2.0) - $Y0) / ($Y3 - $Y0) }
        $cells = @($rw.Cells | Sort-Object { $_[0] })
        $inside = $false
        foreach ($c in $cells) { if ($at -gt ($c[0] - 6) -and $at -lt ($c[0] + $c[1] + 6)) { $inside = $true; break } }
        if ($inside) {
            $gaps = @([double]($cells[0][0] - 10))
            for ($i = 1; $i -lt $cells.Count; $i++) { $gaps += [double](($cells[$i - 1][0] + $cells[$i - 1][1] + $cells[$i][0]) / 2.0) }
            $gaps += [double]($cells[$cells.Count - 1][0] + $cells[$cells.Count - 1][1] + 10)
            $best = $gaps[0]; foreach ($gap in $gaps) { if ([math]::Abs($gap - $at) -lt [math]::Abs($best - $at)) { $best = $gap } }
            $at = $best
        }
        @{ Row = $r; X = [double]$at; Top = ($rw.Top - 6); End = ($rw.End + 6) }
    }
}

function Test-NetworksMapFree {
    # Is a place on the picture free for words?  No words stand there already (-Placed: by stripe of 48 pixels, the
    # rectangles X, Y, W, H in it), no box of a row lies there (-Rows: Top, End and the Cells - X and W - of each),
    # and it does not lie across the upper or lower edge of a framed band (-Edges: the Y of each).
    param([double]$X, [double]$Y, [double]$W, [double]$H, [hashtable]$Placed, [hashtable]$Rows, [double[]]$Edges = @())
    foreach ($edge in $Edges) { if ($edge -gt ($Y - 3) -and $edge -lt ($Y + $H + 3)) { return $false } }
    $last = [int][math]::Floor(($Y + $H) / 48)
    for ($s = [int][math]::Floor($Y / 48); $s -le $last; $s++) {
        if (-not $Placed.ContainsKey($s)) { continue }
        foreach ($r in $Placed[$s]) { if ($X -lt ($r[0] + $r[2]) -and ($X + $W) -gt $r[0] -and $Y -lt ($r[1] + $r[3]) -and ($Y + $H) -gt $r[1]) { return $false } }
    }
    foreach ($rk in $Rows.Keys) {
        $rw = $Rows[$rk]; if ($Y -ge ($rw.End + 2) -or ($Y + $H) -le ($rw.Top - 2)) { continue }
        foreach ($cell in $rw.Cells) { if ($X -lt ($cell[0] + $cell[1] + 2) -and ($X + $W) -gt ($cell[0] - 2)) { return $false } }
    }
    return $true
}

function New-NetworksMapPicture {
    # The scene as a picture.  It fills $Scene.Hits: what lies where (X, Y, W, H), what it says while the mouse is
    # over it (Tip) and where a click on it leads (Target: Scope and Item; none = nowhere).
    # What keeps a picture readable, whatever the readings hold:
    #   - the words of a band stand in the band's column, where no arrow and no box comes (Set-NetworksMapLayout)
    #   - an arrow runs among the boxes only: between two rows nothing lies in its way, and past a row of boxes it
    #     runs through a gap between two of them (Get-NetworksMapWay)
    #   - the words of an arrow are written only where nothing else is - no box, no other arrow's words, no edge of
    #     a band; where there is no such place the arrow carries a dot, and its words are said while the mouse is on it
    # Get-NetworksMapClashes checks a drawn picture against these.
    param($Scene)
    if ($Scene.Width -le 0) { Set-NetworksMapLayout -Scene $Scene }
    $c = New-PictureCanvas -Width $Scene.Width -Height $Scene.Height; $g = $c.Graphics; $t = Get-PictureTools
    $Scene.Hits.Clear(); $Scene.Labels.Clear()
    $own = New-Object System.Collections.ArrayList   # the pens, brushes and fonts of this picture alone
    try {
        $g.DrawString((Get-FittedText -Graphics $g -Text $Scene.Title -Font $t.Title -Width ($Scene.Width - 56)), $t.Title, $t.Ink, [single]28, [single]12)
        if ($Scene.Subtitle) { $g.DrawString((Get-FittedText -Graphics $g -Text $Scene.Subtitle -Font $t.Text -Width ($Scene.Width - 60)), $t.Text, $t.Soft, [single]30, [single]38) }
        if ($Scene.Message) { $g.DrawString($Scene.Message, $t.Text, $t.Ink, [single]30, [single]84); return $c.Bitmap }
        $link = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]'Bold, Underline'); [void]$own.Add($link)
        $linkSmall = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Underline); [void]$own.Add($linkSmall)
        $frame = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml('#FAFBFC')); [void]$own.Add($frame)
        $paleBrush = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml('#AEB9C4')); [void]$own.Add($paleBrush)
        $rule = New-Object System.Drawing.Pen([System.Drawing.ColorTranslator]::FromHtml('#DCE2E8'), 1); [void]$own.Add($rule)

        # ---- the routed network the subnets hang from ----
        if ($Scene.Rail -and $Scene.Bands.Count -gt 0) {
            $railX = 30; $railTop = $Scene.Bands[0].Y + 15; $railEnd = $Scene.Bands[$Scene.Bands.Count - 1].Y + 15
            $g.DrawLine($t.Bus, [single]$railX, [single]$railTop, [single]$railX, [single]$railEnd)
            $g.DrawString('routed network', $t.Small, $t.Soft, [single]($railX - 16), [single]($railTop - 31))
            foreach ($band in $Scene.Bands) {
                $at = $band.Y + 15
                $g.DrawLine($t.Line, [single]$railX, [single]$at, [single]($band.X - 1), [single]$at)
                if ($band.Gateway) { $g.FillEllipse($t.Soft, [single]($railX + 12), [single]($at - 5), [single]10, [single]10) }
            }
        }

        # ---- the bands: the frame, and the words in their column, which no arrow enters ----
        $titles = [int]$script:NetworksMapMetrics.Titles
        foreach ($band in $Scene.Bands) {
            $framed = ($band.Kind -notin 'in', 'out')
            if ($framed) {
                $rect = New-Object System.Drawing.Rectangle($band.X, $band.Y, $band.W, $band.Height); $g.FillRectangle($frame, $rect); $g.DrawRectangle($t.Edge, $rect)
                $g.DrawLine($rule, [single]($band.X + $titles), [single]($band.Y + 1), [single]($band.X + $titles), [single]($band.Y + $band.Height - 1))
            }
            foreach ($w in @($band.Words)) {
                $font = $t.Text; $brush = $t.Soft
                switch ([string]$w.Style) {
                    'title' { $font = $t.Bold; if ($w.Target) { $font = $link }; if ($framed) { $brush = $t.Ink } }
                    'link'  { $font = $linkSmall; $brush = $t.Ink }
                    'lane'  { $font = $t.Small }
                }
                $g.DrawString([string]$w.Text, $font, $brush, [single]$w.X, [single]$w.Y)
                if ($w.Target) { [void]$Scene.Hits.Add(@{ X = [int]$w.X; Y = [int]$w.Y; W = [int]$w.W; H = [int]$w.H; Tip = [string]$w.Tip; Target = $w.Target }) }
            }
        }

        # ---- the arrows: where each leaves its box and where it arrives, spread along the edge of the box ----
        $ends = @{}
        foreach ($e in $Scene.Edges.Values) {
            $e.SideFrom = 'B'; $e.SideTo = 'B'
            if ($e.From.Row -lt $e.To.Row) { $e.SideTo = 'T' } elseif ($e.From.Row -gt $e.To.Row) { $e.SideFrom = 'T' }
            foreach ($x in @(@($e.From, $e.SideFrom, $e.To, 'XFrom'), @($e.To, $e.SideTo, $e.From, 'XTo'))) {
                $k = $x[0].Id + '|' + $x[1]
                if (-not $ends.ContainsKey($k)) { $ends[$k] = New-Object System.Collections.ArrayList }
                [void]$ends[$k].Add(@{ Edge = $e; Node = $x[0]; Other = ($x[2].X + $x[2].W / 2); Slot = $x[3] })
            }
        }
        foreach ($k in @($ends.Keys)) {
            $list = @($ends[$k] | Sort-Object { $_.Other }); $i = 0
            foreach ($it in $list) { $it.Edge.($it.Slot) = [double]($it.Node.X + $it.Node.W * (0.12 + 0.76 * ($i + 0.5) / $list.Count)); $i++ }
        }
        # the rows of boxes: where each begins and ends, and the boxes (and the count of the ones not drawn) in it
        $rows = @{}
        $width = [int]$script:NetworksMapMetrics.NodeW; $height = [int]$script:NetworksMapMetrics.NodeH
        foreach ($n in $Scene.Nodes.Values) {
            if (-not $rows.ContainsKey($n.Row)) { $rows[$n.Row] = @{ Top = $n.Y; End = $n.Y + $n.H; Cells = (New-Object System.Collections.ArrayList) } }
            [void]$rows[$n.Row].Cells.Add(@([int]$n.X, [int]$n.W))
        }
        foreach ($band in $Scene.Bands) {
            foreach ($lane in $band.LaneList) {
                if ($lane.More -le 0 -or $lane.MoreRow -lt 0) { continue }
                if (-not $rows.ContainsKey($lane.MoreRow)) { $rows[$lane.MoreRow] = @{ Top = $lane.MoreY; End = $lane.MoreY + $height; Cells = (New-Object System.Collections.ArrayList) } }
                [void]$rows[$lane.MoreRow].Cells.Add(@([int]$lane.MoreX, $width))
            }
        }
        $capStrong = New-Object System.Drawing.Drawing2D.AdjustableArrowCap(4.5, 5.5); $capPale = New-Object System.Drawing.Drawing2D.AdjustableArrowCap(4, 5)
        $strong = New-Object System.Drawing.Pen([System.Drawing.ColorTranslator]::FromHtml('#4A5A6A'), 1.6); $strong.CustomEndCap = $capStrong
        $pale = New-Object System.Drawing.Pen([System.Drawing.ColorTranslator]::FromHtml('#AEB9C4'), 1.2); $pale.CustomEndCap = $capPale
        foreach ($x in @($strong, $pale, $capStrong, $capPale)) { [void]$own.Add($x) }
        $through = @{}
        foreach ($e in @($Scene.Edges.Values | Sort-Object { [int](-not $_.Shared) })) {     # the pale ones first: the others lie over them
            $a = $e.From; $b = $e.To; $x0 = [double]$e.XFrom; $x3 = [double]$e.XTo
            # the pieces of the arrow, each leaving and arriving upright: the X and Y of its start, the Y of its first
            # handle, the X of its end, the Y of its second handle, the Y of its end - and whether it is the straight
            # run past a row of boxes.  A piece never leaves the span between its two X.
            $parts = New-Object System.Collections.ArrayList
            if ($e.SideFrom -eq 'B' -and $e.SideTo -eq 'B') {
                $y0 = [double]($a.Y + $a.H); $y3 = [double]($b.Y + $b.H + 2); $d = [math]::Min(27, 12 + [math]::Abs($x3 - $x0) * 0.05) * 1.33
                [void]$parts.Add(@($x0, $y0, ($y0 + $d), $x3, ($y3 + $d), $y3, $false))
            } else {
                $dir = 1; $y0 = [double]($a.Y + $a.H); $y3 = [double]($b.Y - 2)
                if ($e.SideFrom -eq 'T') { $dir = -1; $y0 = [double]$a.Y; $y3 = [double]($b.Y + $b.H + 2) }
                $cx = $x0; $cy = $y0
                foreach ($w in @(Get-NetworksMapWay -Rows $rows -FromRow $a.Row -ToRow $b.Row -X0 $x0 -Y0 $y0 -X3 $x3 -Y3 $y3)) {
                    # past a row of boxes the arrow runs upright through a gap, a little beside the arrows already in it
                    $k = ('{0}|{1}' -f $w.Row, [int]$w.X); $use = 0; if ($through.ContainsKey($k)) { $use = [int]$through[$k] }; $through[$k] = $use + 1
                    $gx = [double]$w.X + @(0, -3, 3, -5, 5)[$use % 5]
                    $enter = [double]$w.Top; $leave = [double]$w.End; if ($dir -lt 0) { $enter = [double]$w.End; $leave = [double]$w.Top }
                    $d = $dir * [math]::Max(10, [math]::Abs($enter - $cy) * 0.5)
                    [void]$parts.Add(@($cx, $cy, ($cy + $d), $gx, ($enter - $d), $enter, $false))
                    [void]$parts.Add(@($gx, $enter, $enter, $gx, $leave, $leave, $true))
                    $cx = $gx; $cy = $leave
                }
                $least = 22; if ($parts.Count -gt 0) { $least = 10 }
                $d = $dir * [math]::Max($least, [math]::Abs($y3 - $cy) * 0.5)
                [void]$parts.Add(@($cx, $cy, ($cy + $d), $x3, ($y3 - $d), $y3, $false))
            }
            $pen = $strong; if ($e.Shared) { $pen = $pale }
            $path = New-Object System.Drawing.Drawing2D.GraphicsPath
            foreach ($p in $parts) { $path.AddBezier([single]$p[0], [single]$p[1], [single]$p[0], [single]$p[2], [single]$p[3], [single]$p[4], [single]$p[3], [single]$p[5]) }
            $g.DrawPath($pen, $path); $path.Dispose()
            $e.Parts = $parts.ToArray()
        }

        # ---- what each arrow is for: its words on the arrow, on a ground of their own, in a place where nothing else
        #      is - or a dot.  A box that is a listening port says it already; the same words into the same box are
        #      written once; a pale arrow is named in a small map only, the same words from the same box once.  The
        #      arrows that are not pale choose their place first. ----
        $placed = @{}; $said = @{}
        $edges = @(foreach ($band in $Scene.Bands) { if ($band.Kind -notin 'in', 'out') { [double]$band.Y; [double]($band.Y + $band.Height) } })
        $few = ($Scene.Edges.Count -le 16)
        $minX = $Scene.AreaX - 12; $maxX = $Scene.Width - 10
        foreach ($e in @($Scene.Edges.Values | Sort-Object { [int][bool]$_.Shared })) {
            $a = $e.From; $b = $e.To
            $curves = @($e.Parts | Where-Object { -not $_[6] } | Sort-Object { - [math]::Abs($_[5] - $_[1]) })
            $text = ''
            if ($e.What.Count -gt 0 -and $b.Kind -ne 'listener') { $text = ((@($e.What | Select-Object -First 2) -join ', ') + $(if ($e.What.Count -gt 2) { ' +{0}' -f ($e.What.Count - 2) } else { '' })) }
            $k = $b.Id + '|' + $text; $k2 = $a.Id + '|' + $text
            if ($text -and ($said.ContainsKey($k) -or ($e.Shared -and (-not $few -or $said.ContainsKey($k2))))) { $text = '' }
            $spot = $null; $lw = 8; $lh = 8
            if ($text) {
                $sz = $g.MeasureString($text, $t.Small); $lw = [int][math]::Ceiling($sz.Width); $lh = [int][math]::Ceiling($sz.Height)
                # on the arrow first - its longest curve, then the others - and only then beside its longest curve
                $tries = New-Object System.Collections.ArrayList
                $nth = 0
                foreach ($p in $curves) {
                    foreach ($at in $(if ($nth -eq 0) { @(0.5, 0.42, 0.58, 0.34, 0.66, 0.26, 0.74, 0.18, 0.82) } else { @(0.5, 0.3, 0.7) })) { [void]$tries.Add(@($p, $at, 0)) }
                    $nth++; if ($nth -ge 3) { break }
                }
                foreach ($side in @(1, -1)) { foreach ($at in @(0.5, 0.36, 0.64, 0.25, 0.75)) { [void]$tries.Add(@($curves[0], $at, $side)) } }
                foreach ($try in $tries) {
                    $p = $try[0]; $at = [double]$try[1]; $u = 1 - $at
                    $px = ($u * $u * $u + 3 * $u * $u * $at) * $p[0] + (3 * $u * $at * $at + $at * $at * $at) * $p[3]
                    $py = $u * $u * $u * $p[1] + 3 * $u * $u * $at * $p[2] + 3 * $u * $at * $at * $p[4] + $at * $at * $at * $p[5]
                    $lx = $px - $lw / 2; if ($try[2] -gt 0) { $lx = $px + 6 } elseif ($try[2] -lt 0) { $lx = $px - $lw - 6 }
                    $ly = $py - $lh / 2
                    if ($lx -lt $minX -or ($lx + $lw) -gt $maxX) { continue }
                    if (Test-NetworksMapFree -X ($lx - 4) -Y ($ly - 1) -W ($lw + 8) -H ($lh + 2) -Placed $placed -Rows $rows -Edges $edges) { $spot = @($lx, $ly); break }
                }
                if (-not $spot) { $text = ''; $lw = 8; $lh = 8 }
            }
            if ($text) { $said[$k] = $true; if ($e.Shared) { $said[$k2] = $true } }
            else {
                $p = $curves[0]
                foreach ($at in @(0.5, 0.36, 0.64, 0.25, 0.75)) {
                    $u = 1 - $at
                    $px = ($u * $u * $u + 3 * $u * $u * $at) * $p[0] + (3 * $u * $at * $at + $at * $at * $at) * $p[3]
                    $py = $u * $u * $u * $p[1] + 3 * $u * $u * $at * $p[2] + 3 * $u * $at * $at * $p[4] + $at * $at * $at * $p[5]
                    if (-not $spot) { $spot = @(($px - 4), ($py - 4)) }
                    if (Test-NetworksMapFree -X ($px - 5) -Y ($py - 5) -W 10 -H 10 -Placed $placed -Rows $rows) { $spot = @(($px - 4), ($py - 4)); break }
                }
            }
            $rect = @(($spot[0] - 4), ($spot[1] - 1), ($lw + 8), ($lh + 2))
            $last = [int][math]::Floor(($rect[1] + $rect[3]) / 48)
            for ($s = [int][math]::Floor($rect[1] / 48); $s -le $last; $s++) { if (-not $placed.ContainsKey($s)) { $placed[$s] = New-Object System.Collections.ArrayList }; [void]$placed[$s].Add($rect) }
            $tip = ('{0} -> {1}:   {2}   -   seen in {3} check(s), last {4}' -f $a.Title, $b.Title, ((@($e.What | Select-Object -First 8) -join ', ') + $(if ($e.What.Count -gt 8) { ' +{0} more' -f ($e.What.Count - 8) } else { '' })), $e.Times, $e.Last)
            # the ground the words stand on: that of the band they lie in, or of the picture
            $within = $false
            for ($i = 0; $i -lt $edges.Count; $i += 2) { if ($spot[1] -ge $edges[$i] -and ($spot[1] + $lh) -le $edges[$i + 1]) { $within = $true; break } }
            [void]$Scene.Labels.Add(@{ Text = $text; X = $spot[0]; Y = $spot[1]; W = $lw; H = $lh; Shared = [bool]$e.Shared; Tip = $tip; Framed = $within })
        }

        # ---- the boxes, over the ends of the arrows ----
        $dash = New-Object System.Drawing.Pen([System.Drawing.ColorTranslator]::FromHtml($script:PictureSoft), 1); $dash.DashStyle = 'Dash'; [void]$own.Add($dash)
        foreach ($n in $Scene.Nodes.Values) {
            $rect = New-Object System.Drawing.Rectangle($n.X, $n.Y, $n.W, $n.H)
            $fill = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml($(if ($n.Fill) { [string]$n.Fill } else { '#FFFFFF' })))
            $g.FillRectangle($fill, $rect); $fill.Dispose()
            $pen = $t.Edge; if ($n.Kind -in 'outside', 'host') { $pen = $dash }
            $g.DrawRectangle($pen, $rect)
            $ink = $t.Ink; if ($n.Pale) { $ink = $t.Soft }
            $g.DrawString((Get-FittedText -Graphics $g -Text ([string]$n.Title) -Font $t.Bold -Width ($n.W - 12)), $t.Bold, $ink, [single]($n.X + 6), [single]($n.Y + 4))
            if ($n.Line2) { $g.DrawString((Get-FittedText -Graphics $g -Text ([string]$n.Line2) -Font $t.Small -Width ($n.W - 12)), $t.Small, $ink, [single]($n.X + 6), [single]($n.Y + 21)) }
            if ($n.Line3) { $g.DrawString((Get-FittedText -Graphics $g -Text ([string]$n.Line3) -Font $t.Small -Width ($n.W - 12)), $t.Small, $t.Soft, [single]($n.X + 6), [single]($n.Y + 36)) }
            [void]$Scene.Hits.Add(@{ X = $n.X; Y = $n.Y; W = $n.W; H = $n.H; Tip = [string]$n.Tip; Target = $n.Target })
        }
        foreach ($band in $Scene.Bands) {
            foreach ($lane in $band.LaneList) {
                if ($lane.More -le 0) { continue }
                $g.DrawString(('+{0} more' -f $lane.More), $t.Text, $t.Soft, [single]($lane.MoreX + 8), [single]($lane.MoreY + 18))
                [void]$Scene.Hits.Add(@{ X = $lane.MoreX; Y = $lane.MoreY; W = [int]$script:NetworksMapMetrics.NodeW; H = [int]$script:NetworksMapMetrics.NodeH; Tip = ('{0} more, not drawn: the busiest come first; the tables list all' -f $lane.More); Target = $null })
            }
        }

        # ---- what the arrows are for, over the arrows ----
        foreach ($l in $Scene.Labels) {
            if ($l.Text) {
                $g.FillRectangle($(if ($l.Framed) { $frame } else { $t.White }), [single]$l.X, [single]$l.Y, [single]$l.W, [single]$l.H)
                $g.DrawString([string]$l.Text, $t.Small, $(if ($l.Shared) { $t.Soft } else { $t.Ink }), [single]$l.X, [single]$l.Y)
            } else { $g.FillEllipse($(if ($l.Shared) { $paleBrush } else { $t.Soft }), [single]($l.X + 1), [single]($l.Y + 1), [single]6, [single]6) }
            [void]$Scene.Hits.Add(@{ X = [int]$l.X - 2; Y = [int]$l.Y - 2; W = [int]$l.W + 4; H = [int]$l.H + 4; Tip = [string]$l.Tip; Target = $null })
        }

        $y = $Scene.Height - 24 - 16 * @($Scene.Notes).Count
        foreach ($note in @($Scene.Notes)) { $g.DrawString((Get-FittedText -Graphics $g -Text ([string]$note) -Font $t.Small -Width ($Scene.Width - 56)), $t.Small, $t.Soft, [single]28, [single]$y); $y += 16 }
        $g.DrawString((Get-FittedText -Graphics $g -Text ('an arrow goes from the caller to the listener; a pale one is a service nearly every server uses   -   drawn ' + (Get-Date).ToString('yyyy-MM-dd HH:mm') + ' from what the checks saw') -Font $t.Small -Width ($Scene.Width - 56)), $t.Small, $t.Soft, [single]28, [single]$y)
    } finally { foreach ($x in $own) { try { $x.Dispose() } catch { } }; Clear-PictureTools -Tools $t; $g.Dispose() }
    return $c.Bitmap
}

function Get-PictureOverlaps {
    # The pairs of rectangles (Text, X, Y, W, H) that lie over each other: of one list with itself, or - with -Other -
    # each of the list with each of the other.  One line of words per pair.
    param($Items, $Other = $null)
    $same = ($null -eq $Other); if ($same) { $Other = $Items }
    $out = @()
    for ($i = 0; $i -lt $Items.Count; $i++) {
        $a = $Items[$i]; $from = 0; if ($same) { $from = $i + 1 }
        for ($j = $from; $j -lt $Other.Count; $j++) {
            $b = $Other[$j]
            if ($a.X -lt ($b.X + $b.W) -and ($a.X + $a.W) -gt $b.X -and $a.Y -lt ($b.Y + $b.H) -and ($a.Y + $a.H) -gt $b.Y) { $out += ("'{0}' lies over '{1}'" -f $a.Text, $b.Text) }
        }
    }
    return $out
}

function Get-NetworksMapClashes {
    # The check of a picture that has been drawn (New-NetworksMapPicture): what lies where it should not, a line of
    # words for each - and nothing when the picture is as it is meant to be.
    #   - a word of a band outside the band's column or outside the band, or over another word
    #   - an arrow through the column of the words, or through a box that is not one of its two ends
    #   - the words of an arrow over a box, over other words, across the edge of a band, or in the column of a
    #     band's words
    #   - a box over another box, outside its band, or in the column of the words
    #   - anything that leaves the picture
    param($Scene)
    $found = New-Object System.Collections.ArrayList
    $titles = [int]$script:NetworksMapMetrics.Titles
    $words = New-Object System.Collections.ArrayList; $boxes = New-Object System.Collections.ArrayList; $marks = New-Object System.Collections.ArrayList
    foreach ($band in $Scene.Bands) {
        $framed = ($band.Kind -notin 'in', 'out')
        foreach ($w in @($band.Words)) {
            if ($w.X -lt $band.X -or ($w.X + $w.W) -gt ($band.X + $titles - 2)) { [void]$found.Add(("the words '{0}' leave the column of the band '{1}'" -f $w.Text, $band.Title)) }
            if ($w.Y -lt $band.Y -or ($framed -and ($w.Y + $w.H) -gt ($band.Y + $band.Height))) { [void]$found.Add(("the words '{0}' leave the band '{1}'" -f $w.Text, $band.Title)) }
            [void]$words.Add(@{ Text = [string]$w.Text; X = [double]$w.X; Y = [double]$w.Y; W = [double]$w.W; H = [double]$w.H })
        }
        foreach ($lane in $band.LaneList) {
            if ($lane.More -gt 0 -and $lane.MoreRow -ge 0) { [void]$boxes.Add(@{ Text = ('+{0} more' -f $lane.More); Id = ''; Row = [int]$lane.MoreRow; Band = $band; X = [double]$lane.MoreX; Y = [double]$lane.MoreY; W = [double]$script:NetworksMapMetrics.NodeW; H = [double]$script:NetworksMapMetrics.NodeH }) }
        }
    }
    foreach ($n in $Scene.Nodes.Values) { [void]$boxes.Add(@{ Text = [string]$n.Title; Id = [string]$n.Id; Row = [int]$n.Row; Band = $n.Band; X = [double]$n.X; Y = [double]$n.Y; W = [double]$n.W; H = [double]$n.H }) }
    foreach ($b in $boxes) {
        if ($b.X -lt $Scene.AreaX) { [void]$found.Add(("the box '{0}' stands in the column of the words" -f $b.Text)) }
        if (($b.X + $b.W) -gt ($b.Band.X + $b.Band.W) -or $b.Y -lt $b.Band.Y -or ($b.Y + $b.H) -gt ($b.Band.Y + $b.Band.Height)) { [void]$found.Add(("the box '{0}' leaves the band '{1}'" -f $b.Text, $b.Band.Title)) }
    }
    foreach ($l in $Scene.Labels) {
        if (-not $l.Text) { continue }
        if ($l.X -lt ($Scene.AreaX - 14)) { [void]$found.Add(("the words '{0}' of an arrow stand in the column of the words" -f $l.Text)) }
        foreach ($band in $Scene.Bands) {
            if ($band.Kind -in 'in', 'out') { continue }
            foreach ($edge in @($band.Y, ($band.Y + $band.Height))) { if ($edge -gt $l.Y -and $edge -lt ($l.Y + $l.H)) { [void]$found.Add(("the words '{0}' of an arrow lie across an edge of the band '{1}'" -f $l.Text, $band.Title)) } }
        }
        [void]$marks.Add(@{ Text = [string]$l.Text; X = [double]$l.X; Y = [double]$l.Y; W = [double]$l.W; H = [double]$l.H })
    }
    foreach ($x in @(Get-PictureOverlaps -Items $words)) { [void]$found.Add($x) }
    foreach ($x in @(Get-PictureOverlaps -Items $boxes)) { [void]$found.Add($x) }
    foreach ($x in @(Get-PictureOverlaps -Items $marks)) { [void]$found.Add($x) }
    foreach ($x in @(Get-PictureOverlaps -Items $marks -Other $boxes)) { [void]$found.Add($x) }
    foreach ($x in @(Get-PictureOverlaps -Items $marks -Other $words)) { [void]$found.Add($x) }
    foreach ($x in @($words) + @($boxes) + @($marks)) {
        if ($x.X -lt 0 -or $x.Y -lt 0 -or ($x.X + $x.W) -gt $Scene.Width -or ($x.Y + $x.H) -gt $Scene.Height) { [void]$found.Add(("'{0}' leaves the picture" -f $x.Text)) }
    }
    # the arrows, point by point along each of their pieces
    $byRow = @{}
    foreach ($b in $boxes) { if (-not $byRow.ContainsKey($b.Row)) { $byRow[$b.Row] = New-Object System.Collections.ArrayList }; [void]$byRow[$b.Row].Add($b) }
    foreach ($e in $Scene.Edges.Values) {
        $name = ('{0} -> {1}' -f $e.From.Title, $e.To.Title); $told = @{}
        foreach ($p in @($e.Parts)) {
            for ($i = 0; $i -le 12; $i++) {
                $at = $i / 12.0; $u = 1 - $at
                $px = ($u * $u * $u + 3 * $u * $u * $at) * $p[0] + (3 * $u * $at * $at + $at * $at * $at) * $p[3]
                $py = $u * $u * $u * $p[1] + 3 * $u * $u * $at * $p[2] + 3 * $u * $at * $at * $p[4] + $at * $at * $at * $p[5]
                $say = ''
                if ($px -lt ($Scene.AreaX - 16)) { $say = ('the arrow {0} passes through the column of the words' -f $name) }
                elseif ($px -lt 0 -or $py -lt 0 -or $px -gt $Scene.Width -or $py -gt $Scene.Height) { $say = ('the arrow {0} leaves the picture' -f $name) }
                if ($say -and -not $told.ContainsKey($say)) { $told[$say] = $true; [void]$found.Add($say) }
                foreach ($rk in $byRow.Keys) {
                    foreach ($b in $byRow[$rk]) {
                        if ($py -le ($b.Y + 1) -or $py -ge ($b.Y + $b.H - 1)) { break }          # the boxes of a row stand at one height
                        if ($b.Id -and ($b.Id -eq $e.From.Id -or $b.Id -eq $e.To.Id)) { continue }
                        if ($px -gt ($b.X + 1) -and $px -lt ($b.X + $b.W - 1)) {
                            $say = ("the arrow {0} passes through the box '{1}'" -f $name, $b.Text)
                            if (-not $told.ContainsKey($say)) { $told[$say] = $true; [void]$found.Add($say) }
                        }
                    }
                }
            }
        }
    }
    return @($found)
}

function New-NetworksMapBitmap {
    # One map as a picture (the report takes it): the scene, laid out and drawn
    param($Model, [object[]]$Applications = @(), [string]$Scope = 'Everything', [string]$Item = '', $Hosts = $null)
    $made = New-NetworksMapScene -Model $Model -Applications $Applications -Scope $Scope -Item $Item -Hosts $Hosts
    Set-NetworksMapLayout -Scene $made
    return (New-NetworksMapPicture -Scene $made)
}

function Get-NetworksMapHit {
    # What of the map lies at a point: the last thing drawn there (a box lies over its band) - $null when nothing does
    param($Scene, [int]$PointX, [int]$PointY)
    if (-not $Scene) { return $null }
    for ($i = $Scene.Hits.Count - 1; $i -ge 0; $i--) {
        $h = $Scene.Hits[$i]
        if ($PointX -ge $h.X -and $PointX -lt ($h.X + $h.W) -and $PointY -ge $h.Y -and $PointY -lt ($h.Y + $h.H)) { return $h }
    }
    return $null
}

# ---------------------------------------------------------------------
#  THE WINDOW
# ---------------------------------------------------------------------
function Update-NetworksMapForm {
    # The window draws the map it stands on anew
    param($State)
    $made = New-NetworksMapScene -Model $State.Model -Applications $State.Apps -Scope $State.Scope -Item $State.Item -Outside ([bool]$State.Outside) -Common ([bool]$State.Common) -Hosts $State.Hosts
    Set-NetworksMapLayout -Scene $made
    $bmp = New-NetworksMapPicture -Scene $made
    $old = $State.Pic.Image
    $State.Pic.Image = $bmp; $State.Scene = $made
    if ($old) { $old.Dispose() }
    $State.Pane.AutoScrollPosition = New-Object System.Drawing.Point(0, 0)
    $State.Back.Enabled = ($State.History.Count -gt 0)
    $State.Status.Text = [string]$made.Summary
}

function Set-NetworksMapScope {
    # The window goes to another map: -Scope and what of it (-Item; none, or one that is not there = the first there
    # is).  The map it leaves is kept for Back, unless -NoHistory.
    param($State, [string]$Scope, [string]$Item = '', [switch]$NoHistory)
    if ($script:NetworksMapScopes -notcontains $Scope) { $Scope = 'Everything' }
    $items = @(Get-NetworksMapItems -Model $State.Model -Applications $State.Apps -Scope $Scope)
    $values = @(foreach ($x in $items) { [string]$x.Value })
    $at = -1; for ($i = 0; $i -lt $values.Count; $i++) { if ($values[$i] -eq $Item) { $at = $i; break } }
    if ($at -lt 0 -and $values.Count -gt 0) { $at = 0 }
    $Item = ''; if ($at -ge 0) { $Item = $values[$at] }
    if (-not $NoHistory -and $State.Scope -and ($State.Scope -ne $Scope -or $State.Item -ne $Item)) { [void]$State.History.Add(@{ Scope = [string]$State.Scope; Item = [string]$State.Item }) }
    $State.Scope = $Scope; $State.Item = $Item
    $State.Filling = $true
    try {
        $State.ScopeBox.SelectedItem = $Scope
        $State.ItemBox.BeginUpdate(); $State.ItemBox.Items.Clear()
        foreach ($x in $items) { [void]$State.ItemBox.Items.Add([string]$x.Text) }
        $State.ItemBox.EndUpdate()
        $State.ItemValues = $values; $State.ItemBox.Enabled = ($values.Count -gt 0)
        if ($at -ge 0) { $State.ItemBox.SelectedIndex = $at }
    } finally { $State.Filling = $false }
    Update-NetworksMapForm -State $State
}

function Invoke-NetworksMapClick {
    # A click on the map: on a server, on the heading of a subnet, or on what a heading leads to, the window goes
    # there - $true when it went somewhere.  On a host that is in no list its page opens, and the map stays.
    param($State, [int]$PointX, [int]$PointY)
    $hit = Get-NetworksMapHit -Scene $State.Scene -PointX $PointX -PointY $PointY
    if (-not $hit -or -not $hit.Target) { return $false }
    if ([string]$hit.Target.Scope -eq 'A host') { Show-HostDetails -Key ([string]$hit.Target.Item) -Owner $State.Form; return $false }
    Set-NetworksMapScope -State $State -Scope ([string]$hit.Target.Scope) -Item ([string]$hit.Target.Item)
    return $true
}

function Invoke-NetworksMapBack {
    # Back to the map the window showed before this one
    param($State)
    if ($State.History.Count -eq 0) { return }
    $last = $State.History[$State.History.Count - 1]
    $State.History.RemoveAt($State.History.Count - 1)
    Set-NetworksMapScope -State $State -Scope ([string]$last.Scope) -Item ([string]$last.Item) -NoHistory
}

function New-NetworksMapForm {
    # The Network map window, built and not shown: what to show and of what, the two ticks, the map in a pane that
    # scrolls, and Back, Save as PNG..., Close.  All it needs later is in the form's Tag, which is what comes back.
    param($Model, [object[]]$Applications = @(), [string]$Scope = 'Everything', [string]$Item = '')
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Network map'; $dlg.StartPosition = 'CenterParent'; $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $wide = 1440; $high = 880
    try { $owner = $script:Gui['Form']; if ($owner -and -not $owner.IsDisposed) { $area = [System.Windows.Forms.Screen]::FromControl($owner).WorkingArea; $wide = [math]::Min($wide, $area.Width - 40); $high = [math]::Min($high, $area.Height - 40) } } catch { }
    # no narrower than its top bar: the second tick ends 810 px in
    $dlg.Size = New-Object System.Drawing.Size([math]::Max(850, $wide), [math]::Max(460, $high)); $dlg.MinimumSize = New-Object System.Drawing.Size(850, 460)
    $top = New-Object System.Windows.Forms.Panel; $top.Dock = 'Top'; $top.Height = 42
    $l1 = New-Object System.Windows.Forms.Label; $l1.Text = 'Show:'; $l1.Location = New-Object System.Drawing.Point(12, 13); $l1.AutoSize = $true
    $scopeBox = New-Object System.Windows.Forms.ComboBox; $scopeBox.Location = New-Object System.Drawing.Point(56, 9); $scopeBox.Width = 150; $scopeBox.DropDownStyle = 'DropDownList'
    foreach ($x in $script:NetworksMapScopes) { [void]$scopeBox.Items.Add($x) }
    $itemBox = New-Object System.Windows.Forms.ComboBox; $itemBox.Location = New-Object System.Drawing.Point(214, 9); $itemBox.Width = 320; $itemBox.DropDownStyle = 'DropDownList'; $itemBox.DropDownHeight = 420
    $outBox = New-Object System.Windows.Forms.CheckBox; $outBox.Text = 'Outside the fleet'; $outBox.Location = New-Object System.Drawing.Point(552, 11); $outBox.AutoSize = $true; $outBox.Checked = $true
    $commonBox = New-Object System.Windows.Forms.CheckBox; $commonBox.Text = 'Common services'; $commonBox.Location = New-Object System.Drawing.Point(690, 11); $commonBox.AutoSize = $true; $commonBox.Checked = $true
    if ($script:Gui -and $script:Gui['Tips']) {
        $script:Gui['Tips'].SetToolTip($outBox, 'Addresses no server shown has, and hosts in no list')
        $script:Gui['Tips'].SetToolTip($commonBox, 'Directory, name resolution, file shares, monitoring')
    }
    $top.Controls.AddRange(@($l1, $scopeBox, $itemBox, $outBox, $commonBox))
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'Back'; Width = 80; Tip = 'The map shown before this one' }, @{ Text = 'Save as PNG...'; Width = 130 }, @{ Text = 'Close'; Result = 'Cancel'; Width = 90 }) -Height 44
    $status = New-Object System.Windows.Forms.Label; $status.Location = New-Object System.Drawing.Point(12, 14); $status.Size = New-Object System.Drawing.Size(([math]::Max(100, $bar.Panel.Width - 350)), 18)
    $status.Anchor = 'Top, Left, Right'; $status.AutoEllipsis = $true; $status.ForeColor = 'DimGray'
    $bar.Panel.Controls.Add($status)
    $pane = New-Object System.Windows.Forms.Panel; $pane.Dock = 'Fill'; $pane.AutoScroll = $true; $pane.BackColor = 'White'
    $pic = New-Object System.Windows.Forms.PictureBox; $pic.SizeMode = 'AutoSize'; $pic.Location = New-Object System.Drawing.Point(8, 8)
    $pane.Controls.Add($pic)
    $dlg.Controls.Add($top); $dlg.Controls.Add($pane); $pane.BringToFront()
    $dlg.CancelButton = $bar.Buttons[2]
    $state = @{
        Form = $dlg; Model = $Model; Apps = @($Applications); Scope = ''; Item = ''; Outside = $true; Common = $true; History = (New-Object System.Collections.ArrayList); Scene = $null
        Hosts = (Get-NetworksMapHosts -Model $Model)      # read once: every map of the window draws the same hosts
        Pic = $pic; Pane = $pane; ScopeBox = $scopeBox; ItemBox = $itemBox; ItemValues = @(); Status = $status; Back = $bar.Buttons[0]; Filling = $false
    }
    $dlg.Tag = $state
    $scopeBox.Add_SelectedIndexChanged({
        $f = $this.FindForm(); if (-not $f -or -not $f.Tag -or $f.Tag.Filling) { return }
        try { Set-NetworksMapScope -State $f.Tag -Scope ([string]$this.SelectedItem) } catch { Write-PatchLog ("The network map could not be drawn: {0}" -f (Get-ShortError $_)) 'ERROR' }
    })
    $itemBox.Add_SelectedIndexChanged({
        $f = $this.FindForm(); if (-not $f -or -not $f.Tag -or $f.Tag.Filling) { return }
        $st = $f.Tag; $i = [int]$this.SelectedIndex; if ($i -lt 0 -or $i -ge @($st.ItemValues).Count) { return }
        try { Set-NetworksMapScope -State $st -Scope ([string]$st.Scope) -Item ([string]$st.ItemValues[$i]) } catch { Write-PatchLog ("The network map could not be drawn: {0}" -f (Get-ShortError $_)) 'ERROR' }
    })
    $outBox.Add_CheckedChanged({
        $f = $this.FindForm(); if (-not $f -or -not $f.Tag -or $f.Tag.Filling) { return }
        $f.Tag.Outside = [bool]$this.Checked
        try { Update-NetworksMapForm -State $f.Tag } catch { Write-PatchLog ("The network map could not be drawn: {0}" -f (Get-ShortError $_)) 'ERROR' }
    })
    $commonBox.Add_CheckedChanged({
        $f = $this.FindForm(); if (-not $f -or -not $f.Tag -or $f.Tag.Filling) { return }
        $f.Tag.Common = [bool]$this.Checked
        try { Update-NetworksMapForm -State $f.Tag } catch { Write-PatchLog ("The network map could not be drawn: {0}" -f (Get-ShortError $_)) 'ERROR' }
    })
    $pic.Add_MouseMove({
        $f = $this.FindForm(); if (-not $f -or -not $f.Tag -or -not $f.Tag.Scene) { return }
        $hit = Get-NetworksMapHit -Scene $f.Tag.Scene -PointX $_.X -PointY $_.Y
        $say = [string]$f.Tag.Scene.Summary; $hand = $false
        if ($hit) { if ($hit.Tip) { $say = [string]$hit.Tip }; $hand = [bool]$hit.Target }
        if ($f.Tag.Status.Text -ne $say) { $f.Tag.Status.Text = $say }
        $want = [System.Windows.Forms.Cursors]::Default; if ($hand) { $want = [System.Windows.Forms.Cursors]::Hand }
        if ($this.Cursor -ne $want) { $this.Cursor = $want }
    })
    $pic.Add_MouseClick({
        $f = $this.FindForm(); if (-not $f -or -not $f.Tag -or $_.Button -ne 'Left') { return }
        try { $null = Invoke-NetworksMapClick -State $f.Tag -PointX $_.X -PointY $_.Y } catch { Write-PatchLog ("The network map could not be drawn: {0}" -f (Get-ShortError $_)) 'ERROR' }
    })
    $bar.Buttons[0].Add_Click({
        $f = $this.FindForm(); if (-not $f -or -not $f.Tag) { return }
        try { Invoke-NetworksMapBack -State $f.Tag } catch { Write-PatchLog ("The network map could not be drawn: {0}" -f (Get-ShortError $_)) 'ERROR' }
    })
    $bar.Buttons[1].Add_Click({
        $f = $this.FindForm(); if (-not $f -or -not $f.Tag -or -not $f.Tag.Pic.Image) { return }
        try {
            if (-not (Test-Path -LiteralPath $script:Config.ReportFolder)) { New-Item -ItemType Directory -Path $script:Config.ReportFolder -Force | Out-Null }
            $save = New-Object System.Windows.Forms.SaveFileDialog
            try {
                $save.Title = 'Save this map'; $save.Filter = 'PNG picture (*.png)|*.png'; $save.DefaultExt = 'png'; $save.AddExtension = $true; $save.OverwritePrompt = $true
                $save.InitialDirectory = $script:Config.ReportFolder
                $save.FileName = ((([string]$f.Tag.Scene.Title) -replace '[^A-Za-z0-9]+', '-').Trim('-')) + '-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.png'
                if ($save.ShowDialog($f) -eq 'OK') { $f.Tag.Pic.Image.Save($save.FileName, [System.Drawing.Imaging.ImageFormat]::Png); Write-PatchLog "Saved: $($save.FileName)" 'OK' }
            } finally { $save.Dispose() }
        } catch { Write-PatchLog "The map was not saved: $(Get-ShortError $_)" 'ERROR' }
    })
    Set-NetworksMapScope -State $state -Scope $Scope -Item $Item -NoHistory
    return $state
}

function Show-NetworksMap {
    # The Network map of the servers the console shows.  -Scope and -Item: the map it opens on.
    param([string]$Scope = 'Everything', [string]$Item = '')
    $model = $script:Gui['NetworksModelNow']; if (-not $model) { $model = Get-NetworksShownModel }
    $st = New-NetworksMapForm -Model $model -Applications @($script:Gui['NetworksApps']) -Scope $Scope -Item $Item
    try { [void]$st.Form.ShowDialog($script:Gui['Form']) }
    finally { $img = $st.Pic.Image; $st.Pic.Image = $null; if ($img) { $img.Dispose() }; $st.Form.Dispose() }
}
