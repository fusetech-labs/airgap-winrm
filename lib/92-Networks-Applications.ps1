# =====================================================================
#  92-Networks-Applications.ps1  -  APPLICATIONS: WHICH SERVERS ARE ONE
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  An application is a set of servers with a name the administrators gave it.  The names are kept in one file for
#  everybody who uses this toolkit folder (applications.json beside the settings file); every save reads the file
#  first, so two administrators who each add one both keep theirs.
#  The Networks console writes up what the readings say may be an application, as a candidate for an administrator
#  to confirm: servers that connect to each other on a port that is not one nearly every server uses (a domain
#  controller, a file server, the monitoring), and a server that listens as a tier of an application - a web
#  server, a database - whether or not a connection to it was seen.  Each candidate says what it rests on.
#  A server's tier is what it listens as: Database, Web, or - with neither - Application.  The connections of an
#  application are those between its servers, those to and from other servers of the fleet, and those to and from
#  addresses outside it.
#  What joins an application to the servers outside it is said of it (Linked with): each server it calls or that
#  calls it on such a connection, and where that server is - in a named application, in a candidate, or in none.
#  A named application is to review while a server in no named application is linked with it and no administrator
#  has decided about that server yet: part of it, an application of its own, or left apart (the file keeps the
#  servers left apart).  A candidate that is linked with a named application can be confirmed as part of it.
#  The Migration view (off until it is switched on in Settings) lists, per server, the facts an assessment of a move
#  asks for, from what the other consoles have read, and the strategy the administrators recorded for the
#  application.  The toolkit records the choice; it does not make it.
#  The team files (applications.json, portals.json of the Shared Links console and tasks.json of Task Scheduler) are
#  read and written by Read-TeamFile and Save-TeamFile here, and so is each administrator's list of accounts
#  (05-WinRM.ps1, ACCOUNTS).
# ---------------------------------------------------------------------
#  REVIEW RECORD  -  92-Networks-Applications.ps1
#  New in version 2.5.  The applications file holds what the administrators named and decided, and nothing the
#  readings give by themselves: a candidate is worked out from the readings each time, and no strategy is
#  suggested - one is recorded.
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : ___________CF___________________   Date : ____________15-12-2026_____________
#  Verdict    : [X] Approved   [ ] Approved with comments   [ ] Changes required
#  Comments   :
#    -
# =====================================================================

# ---------------------------------------------------------------------
#  THE TEAM FILES
# ---------------------------------------------------------------------
function Get-TeamFilePath {
    # Where a team file is: the path set in 01-Config.ps1, or - nothing set - beside the settings file.  'Accounts' is
    # the list of the administrator this window runs as (Get-AccountsFilePath, 05-WinRM.ps1).
    param([Parameter(Mandatory = $true)][ValidateSet('Applications', 'Portals', 'Accounts', 'Tasks')][string]$Kind)
    if ($Kind -eq 'Accounts') { return (Get-AccountsFilePath) }
    $set = [string]$script:Config[$Kind + 'File']
    if ($set) { return $set }
    return (Join-Path (Split-Path -Path $script:Config.SettingsFile -Parent) ($Kind.ToLowerInvariant() + '.json'))
}

function Read-TeamFile {
    # The file as an object; $null when there is none yet.  It is read again only when it has changed on disk.  A file
    # that cannot be read (edited by hand and broken) is logged once and reads as none; the next save keeps it aside.
    # A list of accounts that cannot be read leaves the list of the window as it was (Sync-SavedAccounts, 05-WinRM.ps1).
    param([Parameter(Mandatory = $true)][string]$Kind)
    $path = Get-TeamFilePath -Kind $Kind
    if (-not $script:TeamFiles) { $script:TeamFiles = @{} }
    if (-not (Test-Path -LiteralPath $path)) { $script:TeamFiles[$path] = @{ Stamp = 'none'; Data = $null; Bad = $false }; return $null }
    $item = Get-Item -LiteralPath $path
    $stamp = '{0}|{1}' -f $item.LastWriteTimeUtc.Ticks, $item.Length
    $hit = $script:TeamFiles[$path]
    if ($hit -and $hit.Stamp -eq $stamp) { return $hit.Data }
    $data = $null; $bad = $false
    try {
        $text = [System.IO.File]::ReadAllText($path)
        if ($text.Trim()) { $data = ConvertFrom-Json -InputObject $text -ErrorAction Stop }
    } catch {
        $bad = $true
        Write-PatchLog ("{0} could not be read ({1}): {2}, and the next save keeps this file aside under another name" -f $path, (Get-ShortError $_), $(if ($Kind -eq 'Accounts') { 'the list of accounts in this window stays as it was' } else { 'it is shown as empty' })) 'WARN'
    }
    $script:TeamFiles[$path] = @{ Stamp = $stamp; Data = $data; Bad = $bad }
    return $data
}

function Save-TeamFile {
    # Written beside the file first, then moved over it: a half-written file never replaces a good one.  A file that
    # could not be read is copied aside first (<name>.unreadable-<when>.json) - nobody's work is thrown away.
    param([Parameter(Mandatory = $true)][string]$Kind, [Parameter(Mandatory = $true)]$Document)
    $path = Get-TeamFilePath -Kind $Kind
    $folder = Split-Path -Path $path -Parent
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    $null = Read-TeamFile -Kind $Kind
    $hit = $script:TeamFiles[$path]
    if ($hit -and $hit.Bad -and (Test-Path -LiteralPath $path)) {
        $aside = Join-Path $folder ('{0}.unreadable-{1}.json' -f [System.IO.Path]::GetFileNameWithoutExtension($path), (Get-Date -Format 'yyyyMMdd-HHmmss'))
        Copy-Item -LiteralPath $path -Destination $aside -Force
        Write-PatchLog ("The file that could not be read was kept as {0}" -f $aside) 'WARN'
    }
    $part = $path + '.part'
    [System.IO.File]::WriteAllText($part, (ConvertTo-Json -InputObject $Document -Depth 8), (New-Object System.Text.UTF8Encoding $false))
    try { Move-Item -LiteralPath $part -Destination $path -Force -ErrorAction Stop }
    catch {
        $why = Get-ShortError $_
        Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
        throw ("the file could not be written ({0}): {1} - nothing was changed" -f $path, $why)
    }
    $script:TeamFiles.Remove($path)
}

# ---------------------------------------------------------------------
#  THE APPLICATIONS THE ADMINISTRATORS NAMED
# ---------------------------------------------------------------------
# The strategies of the Microsoft Cloud Adoption Framework ("Select your cloud migration strategies"), by name.
# What each means, and which fits, is the framework's and the assessor's - the toolkit keeps the one recorded.
$script:MigrationStrategies = @('Retire', 'Retain', 'Rehost', 'Replatform', 'Refactor', 'Rearchitect', 'Rebuild', 'Replace')
$script:ApplicationHubCallers = 10   # a port of one server that more servers than this call - or a server that calls more servers than this - is not what makes them one application

function ConvertTo-ApplicationRecord {
    # Reviewed: the servers an administrator left apart from it in its window (kept in the file).  LinkedWith and
    # Review are worked out from the readings (Set-ApplicationLinkedWith) and never saved.
    param($Item)
    return [pscustomobject]@{
        Id = [string]$Item.Id; Name = ([string]$Item.Name).Trim(); Servers = @(Get-UniqueNames @($Item.Servers | ForEach-Object { [string]$_ } | Where-Object { $_ }))
        Note = [string]$Item.Note; Strategy = [string]$Item.Strategy; StrategyNote = [string]$Item.StrategyNote; Changed = [string]$Item.Changed; ChangedBy = [string]$Item.ChangedBy; Candidate = $false; Evidence = ''
        Reviewed = @(Get-UniqueNames @($Item.Reviewed | ForEach-Object { [string]$_ } | Where-Object { $_ })); LinkedWith = @(); Review = @()
    }
}

function Get-SavedApplications {
    # The named applications, by name
    $file = Read-TeamFile -Kind 'Applications'
    if (-not $file) { return @() }
    return @(@(foreach ($a in @($file.Applications)) { if ($a -and $a.Id -and ([string]$a.Name).Trim()) { ConvertTo-ApplicationRecord -Item $a } }) | Sort-Object Name)
}

function Get-ApplicationNameProblem {
    # '' when the name can be used; otherwise what is wrong with it
    param([string]$Name, [string]$Id = '')
    $n = ([string]$Name).Trim()
    if (-not $n) { return 'Give the application a name.' }
    if ($n.Length -gt 60) { return 'The name is longer than 60 characters.' }
    if (@(Get-SavedApplications | Where-Object { $_.Name -ieq $n -and $_.Id -ne $Id }).Count -gt 0) { return ("There is an application named '{0}' already." -f $n) }
    return ''
}

function Save-ApplicationList {
    param([object[]]$Applications)
    $doc = [ordered]@{
        Tool = ('{0} {1}' -f $script:Config.ToolName, $script:Config.ToolVersion)
        Note = 'Written by the Networks tab: the applications the administrators named. Shared by everybody who uses this toolkit folder.'
        Applications = @(foreach ($a in @($Applications | Sort-Object Name)) {
            [ordered]@{ Id = $a.Id; Name = $a.Name; Servers = @($a.Servers); Reviewed = @($a.Reviewed); Note = $a.Note; Strategy = $a.Strategy; StrategyNote = $a.StrategyNote; Changed = $a.Changed; ChangedBy = $a.ChangedBy }
        })
    }
    Save-TeamFile -Kind 'Applications' -Document $doc
}

function Save-Application {
    # A new application (no -Id) or a changed one.  The file is read first: what another administrator saved meanwhile
    # stays.  -Strategy / -StrategyNote left out = as they were.  -Reviewed: servers the administrator looked at in the
    # application's window and left apart - added to those kept, so they are no longer to review.  Returns the record.
    param([string]$Id = '', [Parameter(Mandatory = $true)][string]$Name, [string[]]$Servers = @(), [string]$Note = '', $Strategy = $null, $StrategyNote = $null, [string[]]$Reviewed = @())
    $problem = Get-ApplicationNameProblem -Name $Name -Id $Id
    if ($problem) { throw $problem }
    $members = @(Get-UniqueNames @($Servers))
    if ($members.Count -eq 0) { throw 'An application needs at least one server.' }
    $all = @(Get-SavedApplications)
    $rec = $null; if ($Id) { $rec = @($all | Where-Object { $_.Id -eq $Id })[0] }
    $what = 'changed'
    if (-not $rec) {
        $rec = ConvertTo-ApplicationRecord -Item @{ Id = [guid]::NewGuid().ToString('N').Substring(0, 12); Name = $Name; Servers = $members }
        $all += $rec; $what = 'added'
    }
    $apart = @(Get-UniqueNames @($Reviewed | Where-Object { $_ -and $members -notcontains $_ -and @($rec.Reviewed) -notcontains $_ }))
    $rec.Name = $Name.Trim(); $rec.Servers = $members; $rec.Note = ([string]$Note).Trim()
    $rec.Reviewed = @(Get-UniqueNames (@($rec.Reviewed | Where-Object { $members -notcontains $_ }) + $apart))
    if ($null -ne $Strategy) { $rec.Strategy = [string]$Strategy }
    if ($null -ne $StrategyNote) { $rec.StrategyNote = ([string]$StrategyNote).Trim() }
    $rec.Changed = (Get-Date).ToString('yyyy-MM-dd HH:mm'); $rec.ChangedBy = Get-OperatorIdentity
    Save-ApplicationList -Applications $all
    Write-PatchLog ("APPLICATION {0} by {1}: '{2}' - {3} server(s): {4}{5}" -f $what, $rec.ChangedBy, $rec.Name, $members.Count, ($members -join ', '), $(if ($apart.Count -gt 0) { '; looked at and left apart: ' + ($apart -join ', ') } else { '' })) 'OK'
    return $rec
}

function Set-ApplicationStrategy {
    # The migration strategy recorded for a named application: one of $script:MigrationStrategies, or '' = not decided
    param([Parameter(Mandatory = $true)][string]$Id, [string]$Strategy = '', [string]$Note = '')
    if ($Strategy -and $script:MigrationStrategies -notcontains $Strategy) { throw ("'{0}' is not one of: {1}" -f $Strategy, ($script:MigrationStrategies -join ', ')) }
    $all = @(Get-SavedApplications)
    $rec = @($all | Where-Object { $_.Id -eq $Id })[0]
    if (-not $rec) { throw 'The application is no longer in the list (another administrator removed it).' }
    $rec.Strategy = $Strategy; $rec.StrategyNote = ([string]$Note).Trim()
    $rec.Changed = (Get-Date).ToString('yyyy-MM-dd HH:mm'); $rec.ChangedBy = Get-OperatorIdentity
    Save-ApplicationList -Applications $all
    Write-PatchLog ("APPLICATION '{0}': migration strategy recorded by {1}: {2}{3}" -f $rec.Name, $rec.ChangedBy, $(if ($Strategy) { $Strategy } else { 'not decided' }), $(if ($rec.StrategyNote) { ' - ' + $rec.StrategyNote } else { '' })) 'OK'
    return $rec
}

function Remove-Application {
    param([Parameter(Mandatory = $true)][string]$Id)
    $all = @(Get-SavedApplications)
    $rec = @($all | Where-Object { $_.Id -eq $Id })[0]
    if (-not $rec) { return $false }
    Save-ApplicationList -Applications @($all | Where-Object { $_.Id -ne $Id })
    Write-PatchLog ("APPLICATION removed by {0}: '{1}' ({2} server(s)) - the servers and their readings are untouched" -f (Get-OperatorIdentity), $rec.Name, @($rec.Servers).Count) 'OK'
    return $true
}

# ---------------------------------------------------------------------
#  THE CANDIDATES: WHAT THE READINGS SAY MAY BE AN APPLICATION
# ---------------------------------------------------------------------
function Get-ApplicationLinks {
    # The connections that can make two servers one application: between two servers shown, to a port that is not
    # one nearly every server uses (the catalogue's Shared), not to a port of one server that more than
    # $script:ApplicationHubCallers servers call - that is a service of the fleet, whatever it is called - and not
    # from a server that calls more than that many servers on such ports: a backup, a monitoring or a discovery
    # server serves the fleet, and would otherwise join everything it calls into one application.
    param($Model)
    $callers = @{}; $called = @{}
    foreach ($e in $Model.Edges) {
        $k = $e.To + '|' + $e.Port; if (-not $callers.ContainsKey($k)) { $callers[$k] = @{} }; $callers[$k][$e.From] = $true
        if (-not $e.Shared -and $e.From -ne $e.To) { if (-not $called.ContainsKey($e.From)) { $called[$e.From] = @{} }; $called[$e.From][$e.To] = $true }
    }
    return @(foreach ($e in $Model.Edges) { if (-not $e.Shared -and $e.From -ne $e.To -and $callers[$e.To + '|' + $e.Port].Count -le $script:ApplicationHubCallers -and $called[$e.From].Count -le $script:ApplicationHubCallers) { $e } })
}

function Get-ServerTierInfo {
    # What a server listens as, from the ports that are its own and the ones the catalogue marks as what a server
    # is there for (a domain controller, a name server) - not the ones nearly every server has:
    # Tier (the catalogue's last tier - Database - when it listens as one, else its first - Web -, else the middle one),
    # Roles ('Database: SQL Server; Web: HTTPS') and Read ($false when the server has no reading).
    # Worked out once per reading (kept on the parsed reading, which goes when the server is checked again).
    param($Model, [string]$Server)
    $p = $Model.Servers[$Server]
    if ($p -and $p.TierInfo) { return $p.TierInfo }
    $tiers = @((Get-NetworkRoles).Tiers)
    $middle = [string]$tiers[[int][math]::Floor($tiers.Count / 2)]
    if (-not $p) { return [pscustomobject]@{ Tier = $middle; Roles = ''; Read = $false; ByRole = @{} } }
    $byRole = [ordered]@{}
    foreach ($l in @($p.Listeners | Sort-Object Port)) {
        if ($l.Local -or -not $l.Role -or ($l.Shared -and -not $l.ServerRole)) { continue }
        if (-not $byRole.Contains($l.Role)) { $byRole[$l.Role] = @() }
        if ($byRole[$l.Role] -notcontains $l.Service) { $byRole[$l.Role] += $l.Service }
    }
    $tier = $middle
    foreach ($t in @(@($tiers[-1]) + @($tiers | Select-Object -First ([math]::Max(0, $tiers.Count - 1))))) { if ($byRole.Contains($t)) { $tier = [string]$t; break } }
    $text = (@(foreach ($r in $byRole.Keys) { $first = @(); foreach ($x in $byRole[$r]) { if ($first.Count -lt 4) { $first += $x } }; '{0}: {1}' -f $r, (($first -join ', ') + $(if (@($byRole[$r]).Count -gt 4) { ' +{0} more' -f (@($byRole[$r]).Count - 4) } else { '' })) }) -join '; ')
    $p.TierInfo = [pscustomobject]@{ Tier = $tier; Roles = $text; Read = $true; ByRole = $byRole }
    return $p.TierInfo
}

function Get-CandidateApplications {
    # What the readings say may be an application, for an administrator to confirm.  None of its servers is in a
    # named application:
    #   - two or more servers that the links above join; Evidence says who calls whom, and on what
    #   - one server, joined to no other, that listens as a tier of an application (a web server, a database);
    #     Evidence says what it listens as, and its web sites
    # The name offered is the web site's when the servers have exactly one between them (not the one every web server
    # is born with), else the lead server's - its database server, else its web server, else the first - "and N more"
    # for a set.  A web site's name that two candidates would share, or that a named application has, is followed by
    # the lead server's.
    param($Model, [object[]]$Saved = @())
    $taken = @{}; foreach ($a in @($Saved)) { foreach ($s in @($a.Servers)) { $taken[$s] = $true } }
    $tiers = @((Get-NetworkRoles).Tiers)
    $parent = @{}; $why = @{}
    $find = { param($x) while ($parent[$x] -ne $x) { $parent[$x] = $parent[$parent[$x]]; $x = $parent[$x] }; $x }
    $links = @(Get-ApplicationLinks -Model $Model)
    foreach ($e in $links) {
        if ($taken.ContainsKey($e.From) -or $taken.ContainsKey($e.To)) { continue }
        foreach ($s in @($e.From, $e.To)) { if (-not $parent.ContainsKey($s)) { $parent[$s] = $s } }
        $a = & $find $e.From; $b = & $find $e.To
        if ($a -ne $b) { $parent[$a] = $b }
    }
    $sets = @{}
    foreach ($s in @($parent.Keys)) { $root = & $find $s; if (-not $sets.ContainsKey($root)) { $sets[$root] = @() }; $sets[$root] += $s }
    foreach ($e in $links) {
        if (-not $parent.ContainsKey($e.From) -or -not $parent.ContainsKey($e.To)) { continue }
        $root = & $find $e.From; if (-not $why.ContainsKey($root)) { $why[$root] = @() }
        $why[$root] += ('{0} calls {1} on {2}' -f (Get-ShortServerName $e.From), (Get-ShortServerName $e.To), (('{0} {1}' -f $e.Port, $e.Service).Trim()))
    }
    # a server on its own: it listens as a tier, and no link joins it to another
    foreach ($n in $Model.Servers.Keys) {
        if ($taken.ContainsKey($n) -or $parent.ContainsKey($n)) { continue }
        $t = Get-ServerTierInfo -Model $Model -Server $n
        $as = @(foreach ($x in $tiers) { if ($t.ByRole.Contains($x)) { $x } })
        if ($as.Count -eq 0) { continue }
        $sets[$n] = @($n)
        $why[$n] = @('listens as ' + (@(foreach ($x in $as) { '{0}: {1}' -f $x, ((@($t.ByRole[$x] | Select-Object -First 3) -join ', ') + $(if (@($t.ByRole[$x]).Count -gt 3) { ' +{0} more' -f (@($t.ByRole[$x]).Count - 3) } else { '' })) }) -join '; '))
    }
    $order = @{}; $i = 0; foreach ($n in $Model.Names) { $order[$n] = $i; $i++ }
    $plain = @{}
    $made = @(foreach ($root in $sets.Keys) {
        $members = @($sets[$root] | Sort-Object { [int]$order[$_] })
        $lead = $null
        foreach ($want in @($tiers[-1], $tiers[0])) { $lead = @($members | Where-Object { (Get-ServerTierInfo -Model $Model -Server $_).ByRole.Contains($want) })[0]; if ($lead) { break } }
        if (-not $lead) { $lead = $members[0] }
        $sites = @(foreach ($m in $members) { foreach ($s in @($Model.Servers[$m].Sites)) { if ($s.Name) { [string]$s.Name } } }) | Select-Object -Unique
        $own = @($sites | Where-Object { $_ -ne 'Default Web Site' })
        $name = Get-ShortServerName $lead
        if ($members.Count -gt 1) { $name = ('{0} and {1} more' -f $name, ($members.Count - 1)) }
        $id = 'candidate:' + ((@($members | Sort-Object) -join ',').ToLowerInvariant())
        $plain[$id] = $name
        if ($own.Count -eq 1) { $name = [string]$own[0] }
        $say = @($why[$root] | Select-Object -Unique)
        $text = ((@($say | Select-Object -First 4) -join '; ') + $(if ($say.Count -gt 4) { '; +{0} more' -f ($say.Count - 4) } else { '' }))
        if (@($sites).Count -gt 0) { $text += ('; web site(s): ' + ((@($sites | Select-Object -First 3) -join ', ') + $(if (@($sites).Count -gt 3) { ' +{0} more' -f (@($sites).Count - 3) } else { '' }))) }
        [pscustomobject]@{
            Id = $id; Name = $name; Servers = $members
            Note = ''; Strategy = ''; StrategyNote = ''; Changed = ''; ChangedBy = ''; Candidate = $true; Evidence = $text; Reviewed = @(); LinkedWith = @(); Review = @()
        }
    })
    $used = @{}
    foreach ($a in @($Saved)) { $used[([string]$a.Name).ToLowerInvariant()] = 2 }
    foreach ($c in $made) { $k = ([string]$c.Name).ToLowerInvariant(); $used[$k] = 1 + [int]$used[$k] }
    foreach ($c in $made) { if ([int]$used[([string]$c.Name).ToLowerInvariant()] -gt 1 -and $plain[$c.Id] -ne $c.Name) { $c.Name = ('{0}: {1}' -f $c.Name, $plain[$c.Id]) } }
    return @($made | Sort-Object Name, Id)
}

function Get-ApplicationList {
    # The named applications, then the candidates - each with what links it to the servers outside it
    param($Model)
    $saved = @(Get-SavedApplications)
    $all = @($saved) + @(Get-CandidateApplications -Model $Model -Saved $saved)
    Set-ApplicationLinkedWith -Model $Model -Applications $all
    return $all
}

# ---------------------------------------------------------------------
#  LINKED WITH: WHAT JOINS AN APPLICATION TO THE SERVERS OUTSIDE IT
# ---------------------------------------------------------------------
function Set-ApplicationLinkedWith {
    # What joins each application to the servers outside it (LinkedWith), from the links of Get-ApplicationLinks: one
    # entry per server and direction - ingress (it calls the application) or egress (the application calls it) - with
    # what on (Ports) and where that server is (Kind): 'named' (Apps: the named applications it is in), 'candidate'
    # (Candidate: the one it is in) or 'none'.  A named application is to review (Review) for each server linked with
    # it that is in no named application and that an administrator has not left apart from it (Reviewed).  A server
    # put in a list after its application was named is the common case: it calls the application, or the
    # application calls it, and whether it belongs to it or is an application of its own is the administrator's call.
    param($Model, [object[]]$Applications)
    $namedOf = @{}; $candidateOf = @{}
    foreach ($a in @($Applications)) { foreach ($s in @($a.Servers)) { if ($a.Candidate) { $candidateOf[$s] = $a } else { if (-not $namedOf.ContainsKey($s)) { $namedOf[$s] = @() }; $namedOf[$s] += $a } } }
    $links = @(Get-ApplicationLinks -Model $Model)
    foreach ($a in @($Applications)) {
        $in = @{}; foreach ($s in @($a.Servers)) { $in[$s] = $true }
        $by = [ordered]@{}
        foreach ($e in $links) {
            $out = $in.ContainsKey($e.From); if ($out -eq $in.ContainsKey($e.To)) { continue }   # inside it, or none of its own
            $other = $(if ($out) { $e.To } else { $e.From })
            $k = $(if ($out) { 'egress|' } else { 'ingress|' }) + $other.ToLowerInvariant()
            if (-not $by.Contains($k)) {
                $apps = @($namedOf[$other] | Where-Object { $_ -and $_.Id -ne $a.Id })
                $kind = 'none'; if ($apps.Count -gt 0) { $kind = 'named' } elseif ($candidateOf.ContainsKey($other)) { $kind = 'candidate' }
                $by[$k] = [pscustomobject]@{ Direction = $(if ($out) { 'egress' } else { 'ingress' }); Server = $other; Ports = @(); Kind = $kind; Apps = $apps; Candidate = $candidateOf[$other] }
            }
            $what = ('{0} {1}' -f $e.Port, $e.Service).Trim(); if ($by[$k].Ports -notcontains $what) { $by[$k].Ports += $what }
        }
        # the servers in no named application first - they are what may need a decision - then ingress before egress
        $a.LinkedWith = @($by.Values | Sort-Object @{ Expression = { if ($_.Kind -eq 'named') { 1 } else { 0 } } }, @{ Expression = { if ($_.Direction -eq 'ingress') { 0 } else { 1 } } }, Server)
        $a.Review = @()
        if (-not $a.Candidate) { $a.Review = @(Get-UniqueNames @($a.LinkedWith | Where-Object { $_.Kind -ne 'named' -and @($a.Reviewed) -notcontains $_.Server } | ForEach-Object { [string]$_.Server })) }
    }
}

function Get-ApplicationLinkedText {
    # LinkedWith in words - "ingress from app09 (a candidate): 1433 SQL Server; egress to sql01 (application Shop): ..."
    # - the first -First entries, the others counted
    param($Application, [int]$First = 3)
    $all = @($Application.LinkedWith)
    $said = @(foreach ($l in @($all | Select-Object -First $First)) {
        $where = $(switch ($l.Kind) { 'named' { $(if (@($l.Apps).Count -gt 1) { 'applications ' } else { 'application ' }) + (@($l.Apps | ForEach-Object { $_.Name }) -join ', ') } 'candidate' { 'a candidate' } default { 'in no application' } })
        '{0} {1} {2} ({3}): {4}' -f $l.Direction, $(if ($l.Direction -eq 'ingress') { 'from' } else { 'to' }), (Get-ShortServerName $l.Server), $where, (@($l.Ports) -join ', ')
    })
    return (($said -join '; ') + $(if ($all.Count -gt $First) { '; +{0} more' -f ($all.Count - $First) } else { '' }))
}

function Get-ApplicationStatus {
    # 'candidate'; 'to review' - a named application that a server in no named application is linked with; or 'named'
    param($Application)
    if ($Application.Candidate) { return 'candidate' }
    if (@($Application.Review).Count -gt 0) { return 'to review' }
    return 'named'
}

function Get-ApplicationPartOf {
    # The named applications a candidate is linked with: what Confirm candidate... offers it to be part of
    param($Application)
    $had = @{}
    return @(foreach ($l in @($Application.LinkedWith)) { foreach ($x in @($l.Apps)) { if ($x -and -not $had.ContainsKey($x.Id)) { $had[$x.Id] = $true; $x } } })
}

function Get-ApplicationsByServer {
    # server -> the names of the named applications it is in (the Servers table; a candidate is not shown there)
    param([object[]]$Applications)
    $map = @{}
    foreach ($a in @($Applications)) { if ($a.Candidate) { continue }; foreach ($s in @($a.Servers)) { if (-not $map.ContainsKey($s)) { $map[$s] = @() }; $map[$s] += $a.Name } }
    return $map
}

# ---------------------------------------------------------------------
#  THE ROWS OF THE TABLES
# ---------------------------------------------------------------------
function Get-ApplicationConnectionRows {
    # An application's connections, as its ingress and its egress: from addresses outside the fleet to its servers
    # (ingress, outside), from other servers of the fleet (ingress, fleet), between its own servers (inside), from
    # its servers to others of the fleet (egress, fleet) and to addresses outside the fleet (egress, outside).
    param($Model, $Application)
    $in = @{}; foreach ($s in @($Application.Servers)) { $in[$s] = $true }
    $rows = @(); $had = @{}
    foreach ($s in @($Application.Servers)) {
        if (-not $Model.EdgesOf.ContainsKey($s)) { continue }
        foreach ($e in $Model.EdgesOf[$s]) {
            $k = $e.From + '|' + $e.To + '|' + $e.Port; if ($had.ContainsKey($k)) { continue }; $had[$k] = $true   # an edge inside the application is in the list of both its ends
            $a = $in.ContainsKey($e.From); $b = $in.ContainsKey($e.To)
            $where = 'inside'; if ($a -and -not $b) { $where = 'egress (fleet)' } elseif ($b -and -not $a) { $where = 'ingress (fleet)' }
            $sw = @(); $from = $Model.Servers[$e.From]
            foreach ($x in $e.Programs) { $n = $x; if ($from -and $from.SoftwareByProgram[$x]) { $n = [string]$from.SoftwareByProgram[$x] }; if ($sw -notcontains $n) { $sw += $n } }
            $rows += [pscustomobject]@{
                Where = $where; 'Egress from' = $e.From; Program = ($sw -join '; ')
                'Ingress to' = $e.To; Port = $e.Port; Service = $e.Service; Role = $e.Role; Listener = $e.Listener; Readings = $e.Times; 'First seen' = $e.First; 'Last seen' = $e.Last; ToServer = $e.To; FromServer = $e.From; Order = $(switch ($where) { 'ingress (fleet)' { 1 } 'inside' { 2 } default { 3 } })
            }
        }
    }
    foreach ($s in @($Application.Servers)) {
        if (-not $Model.OutsideOf.ContainsKey($s)) { continue }
        foreach ($o in $Model.OutsideOf[$s]) {
            $sw = Get-ProgramSoftware -Model $Model -Server $o.Server -Program $o.Program
            if ($o.Dir -eq 'out') { $rows += [pscustomobject]@{ Where = 'egress (outside)'; 'Egress from' = $o.Server; Program = $sw; 'Ingress to' = $o.Address; Port = $o.Port; Service = $o.Service; Role = $o.Role; Listener = ''; Readings = $o.Times; 'First seen' = $o.First; 'Last seen' = $o.Last; ToServer = ''; FromServer = $o.Server; Order = 4 } }
            else { $rows += [pscustomobject]@{ Where = 'ingress (outside)'; 'Egress from' = $o.Address; Program = ''; 'Ingress to' = $o.Server; Port = $o.Port; Service = $o.Service; Role = $o.Role; Listener = $sw; Readings = $o.Times; 'First seen' = $o.First; 'Last seen' = $o.Last; ToServer = $o.Server; FromServer = ''; Order = 0 } }
        }
    }
    if ($rows.Count -lt 2) { return $rows }
    return @($rows | Sort-Object Order, 'Egress from', 'Ingress to', Port)
}

function Get-ApplicationMemberRows {
    # The servers of an application: tier, what each listens as, where it is, how it is connected inside the application
    param($Model, $Application)
    $in = @{}; foreach ($s in @($Application.Servers)) { $in[$s] = $true }
    $calls = @{}; $called = @{}
    foreach ($s in @($Application.Servers)) {
        if (-not $Model.EdgesOf.ContainsKey($s)) { continue }
        foreach ($e in $Model.EdgesOf[$s]) { if ($e.From -eq $s -and $in.ContainsKey($e.To)) { $calls[$e.From] = 1 + [int]$calls[$e.From]; $called[$e.To] = 1 + [int]$called[$e.To] } }
    }
    return @(foreach ($s in @($Application.Servers)) {
        $t = Get-ServerTierInfo -Model $Model -Server $s
        $p = $Model.Servers[$s]
        [pscustomobject]@{
            Server = $s; Tier = $(if ($t.Read) { $t.Tier } else { '' }); 'Listens as' = $t.Roles
            Addresses = $(if ($p) { (@(foreach ($ad in $p.Adapters) { foreach ($a in $ad.Addresses) { if (-not $a.V6) { $a.Address } } }) -join ', ') } else { '' })
            Subnet = $(if ($p) { $p.Subnets -join ', ' } else { '' }); 'Ingress (inside)' = $(if ($p) { [string][int]$called[$s] } else { '' }); 'Egress (inside)' = $(if ($p) { [string][int]$calls[$s] } else { '' })
            'File shares' = (Get-ServerSharesText -Parsed $p)
            Result = $(if ($p) { '' } elseif ($Model.Names -contains $s) { 'not checked' } else { 'not in the group shown' })
        }
    })
}

function Get-ApplicationRows {
    # The Applications table: one row per application - the named ones, then the candidates with what each rests on;
    # Linked with says what joins each to the servers outside it, and the Status of one to review is the cell to act on
    param($Model, [object[]]$Applications, [switch]$Migration)
    $tiers = @((Get-NetworkRoles).Tiers)
    return @(foreach ($a in @($Applications)) {
        $count = @{}; foreach ($s in @($a.Servers)) { $t = Get-ServerTierInfo -Model $Model -Server $s; if ($t.Read) { $count[$t.Tier] = 1 + [int]$count[$t.Tier] } }
        $n = @{ 'inside' = 0; 'ingress (fleet)' = 0; 'egress (fleet)' = 0; 'ingress (outside)' = 0; 'egress (outside)' = 0 }
        foreach ($c in @(Get-ApplicationConnectionRows -Model $Model -Application $a)) { $n[$c.Where]++ }
        $status = Get-ApplicationStatus -Application $a
        $o = [ordered]@{
            Application = $a.Name; Status = $status; Servers = @($a.Servers).Count
            Tiers = ((@(foreach ($t in $tiers) { if ($count[$t]) { '{0} {1}' -f $count[$t], $t } })) -join ', '); Evidence = [string]$a.Evidence; 'Linked with' = (Get-ApplicationLinkedText -Application $a)
            Inside = $n['inside']; 'Ingress (fleet)' = $n['ingress (fleet)']; 'Egress (fleet)' = $n['egress (fleet)']; 'Ingress (outside)' = $n['ingress (outside)']; 'Egress (outside)' = $n['egress (outside)']
        }
        if ($Migration) { $o['Strategy'] = $(if ($a.Candidate) { '' } elseif ($a.Strategy) { $a.Strategy } else { 'not decided' }) }
        $o['Note'] = $a.Note; $o['Changed'] = $(if ($a.Changed) { '{0} by {1}' -f $a.Changed, $a.ChangedBy } else { '' }); $o['Which'] = (@($a.Servers) -join ', '); $o['Key'] = $a.Id
        $o['Cells'] = $(if ($status -eq 'to review') { @{ Status = 'Khaki' } } else { @{} })
        [pscustomobject]$o
    })
}

# ---------------------------------------------------------------------
#  MIGRATION: the facts per server, and the strategy recorded for its application
# ---------------------------------------------------------------------
function Get-MigrationFactRows {
    # One row per server shown: what the consoles have read that an assessment of a move asks for.  A value is empty
    # when its check has not run; 'Not read yet' names those checks.
    param($Model, [object[]]$GroupRows, [object[]]$Applications)
    $appOf = @{}
    foreach ($a in @($Applications)) { if ($a.Candidate) { continue }; foreach ($s in @($a.Servers)) { if (-not $appOf.ContainsKey($s)) { $appOf[$s] = @() }; $appOf[$s] += $a } }
    $uses = @{}; $usedBy = @{}
    foreach ($e in $Model.Edges) {
        if (-not $uses.ContainsKey($e.From)) { $uses[$e.From] = [ordered]@{} }
        if (-not $uses[$e.From].Contains($e.To)) { $uses[$e.From][$e.To] = @() }
        $what = $(if ($e.Service) { $e.Service } else { [string]$e.Port }); if ($uses[$e.From][$e.To] -notcontains $what) { $uses[$e.From][$e.To] += $what }
        if (-not $usedBy.ContainsKey($e.To)) { $usedBy[$e.To] = @() }
        if ($usedBy[$e.To] -notcontains $e.From) { $usedBy[$e.To] += $e.From }
    }
    $outside = @{}; foreach ($o in $Model.Outside) { if (-not $outside.ContainsKey($o.Server)) { $outside[$o.Server] = @{} }; $outside[$o.Server][$o.Address] = $true }
    return @(foreach ($gr in @($GroupRows)) {
        $s = [string]$gr.Server
        $apps = @(); if ($appOf.ContainsKey($s)) { $apps = @($appOf[$s]) }
        $status = Get-CollectorResult -Name 'Status' -Server $s; $health = Get-CollectorResult -Name 'Health' -Server $s; $inv = Get-CollectorResult -Name 'Inventory' -Server $s
        $p = $Model.Servers[$s]
        $missing = @()
        $os = ''; $machine = ''
        if ($status -and $status.Reachable) { $os = [string]$status.Caption; $machine = (('{0} {1}' -f [string]$status.Manufacturer, [string]$status.Model).Trim()) } else { $missing += 'status (O/S Patching)' }
        $cpu = ''; $mem = ''; $disk = ''
        if ($health -and $health.Reachable) {
            $cpu = [string]$health.CpuCount; $mem = [string]$health.MemoryTotalGB
            $size = 0.0; $free = 0.0; $any = $false
            foreach ($d in @(ConvertFrom-PipeLines -Lines $health.Disks -Columns @('Drive', 'Size', 'Free', 'Pct'))) { $a = ConvertTo-HealthNumber $d.Size; $b = ConvertTo-HealthNumber $d.Free; if ($null -ne $a -and $null -ne $b) { $size += $a; $free += $b; $any = $true } }
            if ($any) { $disk = ('{0} of {1}' -f [int][math]::Round($size - $free), [int][math]::Round($size)) }
        } else { $missing += 'health (Health)' }
        $sql = ''; $net = ''; $products = ''
        if ($inv -and $inv.Reachable) {
            # an instance is kept as 'instance|version|patch level|edition'; the patch level is the build that runs
            $sql = (@(foreach ($i in @($inv.SqlInstances)) {
                $f = ([string]$i).Split('|')
                if ($f.Count -ge 4) { (@($f[0], $(if ($f[2]) { $f[2] } else { $f[1] }), $f[3]) | Where-Object { $_ }) -join ' ' } elseif ([string]$i) { [string]$i }
            }) -join '; ')
            if (-not $sql) { $sql = 'none' }
            $net = [string]$inv.NetFramework; $products = [string]$inv.ProductCount
        } else { $missing += 'inventory (O/S Patching)' }
        $tier = ''; $listens = ''; $sites = ''
        # the tier is said where the server listens as one, or stands in a named application (drawn in the middle one
        # there): a domain controller in no application has no tier, and 'Listens as' says what it is
        if ($p) { $t = Get-ServerTierInfo -Model $Model -Server $s; if ($t.ByRole.Contains($t.Tier) -or $apps.Count -gt 0) { $tier = $t.Tier }; $listens = $t.Roles; $sites = (@($p.Sites | ForEach-Object { $_.Name }) -join '; '); if (-not $sites) { $sites = 'none' } } else { $missing += 'network (Networks)' }
        # a server with a reading and no connection to or from the fleet says so; without a reading the two stay empty
        $dep = ''; if ($uses.ContainsKey($s)) { $dep = (@(foreach ($to in $uses[$s].Keys) { '{0} ({1})' -f (Get-ShortServerName $to), ($uses[$s][$to] -join ', ') }) -join '; ') } elseif ($p) { $dep = 'none seen' }
        $callers = ''; if ($usedBy.ContainsKey($s)) { $callers = (@($usedBy[$s] | ForEach-Object { Get-ShortServerName $_ }) -join ', ') } elseif ($p) { $callers = 'none seen' }
        [pscustomobject]@{
            Server = $s; Group = [string]$gr.Group; Application = (@($apps | ForEach-Object { $_.Name }) -join ', ')
            Strategy = $(if ($apps.Count -eq 0) { '' } else { (@($apps | ForEach-Object { if ($_.Strategy) { $_.Strategy } else { 'not decided' } } | Select-Object -Unique) -join ', ') })
            Tier = $tier; 'Operating system' = $os; Machine = $machine; Processors = $cpu; 'Memory GB' = $mem; 'Disk GB (used of size)' = $disk
            'SQL Server' = $sql; 'Web sites' = $sites; 'File shares' = (Get-ServerSharesText -Parsed $p); '.NET Framework' = $net; Products = $products; 'Listens as' = $listens
            'Depends on (fleet)' = $dep; 'Used by (fleet)' = $callers
            'Outside addresses' = $(if (-not $p) { '' } elseif ($outside.ContainsKey($s)) { [string]$outside[$s].Count } else { '0' })
            'Strategy note' = (@($apps | Where-Object { $_.StrategyNote } | ForEach-Object { $_.StrategyNote }) -join '; ')
            'Not read yet' = ($missing -join ', ')
        }
    })
}
