# =====================================================================
#  44-Security-Essentials.ps1  -  THE ASD ESSENTIALS VIEW OF THE SECURITY CONSOLE
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  ASD Essentials for enterprise IT sets out principles, each with actions,
#  and eight domains an organisation's assets and capabilities fall into.
#  Every action is rated in every domain it applies to - not assessed, not
#  effective, partially effective, fully effective - and the ratings roll
#  up to a rating per principle and a percentage per domain.
#  (data\asd-essentials.psd1 holds the domains, principles, actions and
#  ASD's indicators of good practice.)
#
#  What this file adds to the Security console when the profile's framework
#  is ASD Essentials:
#    DOMAINS     a server belongs to one or more of the five technical domains
#                a server can be in.  The toolkit places it by what the audit
#                shows of it (data\essentials-domains.psd1: a domain
#                controller is an identity service, an internet-facing server
#                a boundary service) and in Business systems where no rule
#                places it.  An entry for the group ("# essentials: critical")
#                adds to that; an entry on the server's own line
#                ("; essentials: identity, privileged") stands in place of it.
#                Both are set on the Security profile page.  The two
#                capability domains take in every server; User devices holds
#                none.
#    EVIDENCE    the result of a Security check counts for an action where
#                data\essentials-evidence.psd1 says so: ASD's evidence guide
#                names a control the check cites, and what the check reads
#                says something about the action.  Counted over the audited
#                servers of the domain.
#    RATINGS     for the actions data\essentials-evidence.psd1 lists as rated
#                the audit gives a rating itself, by ASD's indicators of good
#                practice: not effective or partially effective, never fully
#                effective.  An assessor records a rating with a reason; the
#                name and the date are kept with it
#                (security\essentials-ratings.json), and it stands in place
#                of the audit's.
#    ROLL-UP     ASD's rules: a principle takes the lowest rating of its
#                actions in the domain; a domain's percentage is the sum of
#                its principles' scores (0, 0.5, 1) over the principles that
#                apply to it.
#  The page "ASD Essentials" shows the domains above the actions; the
#  assessment report writes the summary and the detail to one HTML file.
#  Nothing here talks to a server: it reads the audit already made.
# ---------------------------------------------------------------------
#  REVIEW RECORD  -  44-Security-Essentials.ps1
#  New in version 2.5.
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : __________CF____________________   Date : __________15-12-2026____________
#  Verdict    : [X] Approved   [ ] Approved with comments   [ ] Changes required
#  Comments   :
#    -
# =====================================================================

# The four ratings, lowest first, with the words ASD uses for them; the colours of the chart and of the report.
$script:EssentialsRatings = [ordered]@{ NotAssessed = 'Not assessed'; NotEffective = 'Not effective'; PartiallyEffective = 'Partially effective'; FullyEffective = 'Fully effective' }
$script:EssentialsRatingColours = [ordered]@{ FullyEffective = '#2E8B57'; PartiallyEffective = '#D9A441'; NotEffective = '#C0392B'; NotAssessed = '#C9CDD2' }
$script:EssentialsNoEvidence = 'No evidence exists.'   # the reason offered for "not effective" where nothing is on record
$script:EssentialsRatingLights = @{ FullyEffective = 'Green'; PartiallyEffective = 'Amber'; NotEffective = 'Red'; NotAssessed = 'Grey' }
# The technical domains a server can be put in.  User devices is for workstations, which the toolkit does not manage.
$script:EssentialsServerDomains = @('Boundary', 'Identity', 'Critical', 'Privileged', 'Business')

# ---------------------------------------------------------------------
#  The data: ASD's framework, and the table that says which check counts for which action
# ---------------------------------------------------------------------
function Get-AsdEssentials {
    # data\asd-essentials.psd1 as lookup tables: Domains, DomainByKey, Principles, PrincipleById, Actions, ActionById,
    # ActionsByDomain (key -> its actions, in ASD's order), PrinciplesByDomain (key -> the ids of the principles that
    # have an action there), ActionsOfPrinciple ("<domain>|<principle>" -> the actions of that principle that apply
    # there).  Rebuilt only when the file changes.
    $d = Import-ToolData -Name 'asd-essentials.psd1'
    if ($script:AsdEssentials -and [object]::ReferenceEquals($script:AsdEssentialsSource, $d)) { return $script:AsdEssentials }
    $m = @{ AsOf = 'no data'; IsmVersion = ''; Source = ''; Domains = @(); DomainByKey = @{}; Principles = @(); PrincipleById = @{}; Actions = @(); ActionById = @{}; ActionsByDomain = @{}; PrinciplesByDomain = @{}; ActionsOfPrinciple = @{} }
    if ($d) {
        $m.AsOf = [string]$d.AsOf; $m.IsmVersion = [string]$d.IsmVersion; $m.Source = [string]$d.Source
        $m.Domains = @($d.Domains); $m.Principles = @($d.Principles); $m.Actions = @($d.Actions)
        foreach ($dom in $m.Domains) { $m.DomainByKey[[string]$dom.Key] = $dom; $m.ActionsByDomain[[string]$dom.Key] = @(); $m.PrinciplesByDomain[[string]$dom.Key] = @() }
        foreach ($p in $m.Principles) { $m.PrincipleById[[string]$p.Id] = $p }
        foreach ($a in $m.Actions) {
            $m.ActionById[[string]$a.Id] = $a
            foreach ($k in @($a.Domains)) {
                if (-not $m.ActionsByDomain.ContainsKey([string]$k)) { continue }
                $m.ActionsByDomain[[string]$k] = @($m.ActionsByDomain[[string]$k]) + $a
                $both = '{0}|{1}' -f [string]$k, [string]$a.Principle
                if (-not $m.ActionsOfPrinciple.ContainsKey($both)) { $m.ActionsOfPrinciple[$both] = @() }
                $m.ActionsOfPrinciple[$both] = @($m.ActionsOfPrinciple[$both]) + $a
                if (@($m.PrinciplesByDomain[[string]$k]) -notcontains [string]$a.Principle) { $m.PrinciplesByDomain[[string]$k] = @($m.PrinciplesByDomain[[string]$k]) + [string]$a.Principle }
            }
        }
    }
    $script:AsdEssentials = $m; $script:AsdEssentialsSource = $d
    return $m
}

function Get-EssentialsEvidenceMap {
    # data\essentials-evidence.psd1 as lookup tables: ByControl (control -> its entries), Successor (control -> the
    # entry naming the rescinded control it stands for), NotUsed (control -> why), Rated (action -> what it asks beyond
    # what the checks read: the actions the audit rates by itself), Toolkit (action -> the rows that say what the
    # toolkit itself puts in place for it).  Rebuilt only when the file changes.
    $d = Import-ToolData -Name 'essentials-evidence.psd1'
    if ($script:EssentialsEvidenceMap -and [object]::ReferenceEquals($script:EssentialsEvidenceSource, $d)) { return $script:EssentialsEvidenceMap }
    $m = @{ AsOf = ''; ByControl = @{}; Successor = @{}; NotUsed = @{}; Rated = @{}; Toolkit = @{}; Entries = @() }
    if ($d) {
        $m.AsOf = [string]$d.AsOf; $m.Entries = @($d.Evidence)
        foreach ($e in @($d.Evidence)) { $c = [string]$e.Control; if (-not $m.ByControl.ContainsKey($c)) { $m.ByControl[$c] = @() }; $m.ByControl[$c] = @($m.ByControl[$c]) + $e }
        foreach ($s in @($d.Successors)) { $m.Successor[[string]$s.Control] = $s }
        foreach ($u in @($d.NotUsed)) { $m.NotUsed[[string]$u.Control] = [string]$u.Why }
        foreach ($r in @($d.Rated)) { if ($r -and $r.Action) { $m.Rated[[string]$r.Action] = [string]$r.Open } }
        foreach ($own in @($d.Toolkit)) { if ($own -and $own.Action) { $act = [string]$own.Action; if (-not $m.Toolkit.ContainsKey($act)) { $m.Toolkit[$act] = @() }; $m.Toolkit[$act] = @($m.Toolkit[$act]) + $own } }
    }
    $script:EssentialsEvidenceMap = $m; $script:EssentialsEvidenceSource = $d
    return $m
}

function Get-EssentialsCheckIndex {
    # Which Security check counts for which action: ByCheck (check id -> entries) and ByAction (action id -> entries).
    # An entry: Check (the check), Action, Controls (the cited controls that put it there), Shows, Replaces (the
    # rescinded controls those stand for, where the pairing runs through the Successors table), and for the audit's
    # own rating Ne and Pe (the number of ASD's "not effective" and "partially effective" statement the check speaks
    # to; 0 = none), Amber (what an amber result of the check means where that is not a gap) and Fe (the numbers of
    # the "fully effective" statements that say what the check reads; none for most).  A check counts once for an
    # action, however many of its controls lead there.
    $map = Get-EssentialsEvidenceMap
    $count = @($script:Checks).Count
    if ($script:EssentialsCheckIndex -and [object]::ReferenceEquals($script:EssentialsCheckIndexSource, $map) -and $script:EssentialsCheckIndexCount -eq $count) { return $script:EssentialsCheckIndex }
    $byCheck = @{}; $byAction = @{}
    foreach ($chk in @(Get-Checks -Console 'Security')) {
        $mine = [ordered]@{}
        foreach ($ctl in @($chk.Ism)) {
            $list = $map.ByControl[[string]$ctl]
            if (-not $list) { continue }
            foreach ($e in @($list)) {
                $act = [string]$e.Action
                if (-not $mine.Contains($act)) { $mine[$act] = @{ Check = $chk; Action = $act; Controls = @(); Shows = [string]$e.Shows; Replaces = @(); Ne = 0; Pe = 0; Amber = ''; Fe = @() } }
                $mine[$act].Controls = @($mine[$act].Controls) + [string]$ctl
                if ([int]$e.Ne -gt 0 -and $mine[$act].Ne -eq 0) { $mine[$act].Ne = [int]$e.Ne }
                if ([int]$e.Pe -gt 0 -and $mine[$act].Pe -eq 0) { $mine[$act].Pe = [int]$e.Pe }
                if ($e.Amber -and -not $mine[$act].Amber) { $mine[$act].Amber = [string]$e.Amber }
                foreach ($fe in @($e.Fe)) { if ([int]$fe -gt 0 -and @($mine[$act].Fe) -notcontains [int]$fe) { $mine[$act].Fe = @($mine[$act].Fe) + [int]$fe } }
                $suc = $map.Successor[[string]$ctl]
                if ($suc) { $mine[$act].Replaces = @($mine[$act].Replaces) + [string]$suc.Replaces }
            }
        }
        if ($mine.Count -eq 0) { continue }
        $byCheck[[string]$chk.Id] = @($mine.Values)
        foreach ($entry in @($mine.Values)) { $act = [string]$entry.Action; if (-not $byAction.ContainsKey($act)) { $byAction[$act] = @() }; $byAction[$act] = @($byAction[$act]) + $entry }
    }
    $script:EssentialsCheckIndex = @{ ByCheck = $byCheck; ByAction = $byAction }
    $script:EssentialsCheckIndexSource = $map; $script:EssentialsCheckIndexCount = $count
    return $script:EssentialsCheckIndex
}

function Get-CheckEssentialsActions {
    # The actions one check counts for, as text for a cell: "IT.PRO-04.1 IT.PRO-04.2", or '' when it counts for none.
    param([string]$Id)
    $list = (Get-EssentialsCheckIndex).ByCheck[$Id]
    if (-not $list) { return '' }
    return ((@($list) | ForEach-Object { [string]$_.Action }) -join ' ')
}

# ---------------------------------------------------------------------
#  Domains: where a server belongs
# ---------------------------------------------------------------------
function ConvertTo-EssentialsDomainKeys {
    # "identity, Privileged environments" -> Identity, Privileged: the keys or the full names, any case, in ASD's order.
    # A word that names no domain a server can be in is left out.
    param([string]$Text)
    $m = Get-AsdEssentials
    # a fleet has a handful of these texts and hundreds of servers: each text is worked out once per loaded data file
    if (-not $script:EssentialsDomainKeyMemo -or -not [object]::ReferenceEquals($script:EssentialsDomainKeyMemo.Model, $m)) { $script:EssentialsDomainKeyMemo = @{ Model = $m; Keys = @{} } }
    $memo = $script:EssentialsDomainKeyMemo.Keys
    if ($memo.ContainsKey([string]$Text)) { return @($memo[[string]$Text]) }
    $want = @{}
    foreach ($tok in @(([string]$Text) -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })) {
        foreach ($k in $script:EssentialsServerDomains) {
            $dom = $m.DomainByKey[$k]
            if ($tok -ieq $k -or ($dom -and $tok -ieq [string]$dom.Name)) { $want[$k] = $true }
        }
    }
    $keys = @($script:EssentialsServerDomains | Where-Object { $want.ContainsKey($_) })
    $memo[[string]$Text] = $keys
    return $keys
}

function Test-EssentialsNoDomain {
    # "none": the entry that says a server, or the servers of a group, belong to no technical domain.
    param([string]$Text)
    return (([string]$Text).Trim() -ieq 'none')
}

function ConvertTo-EssentialsEntry {
    # An entry the way the toolkit writes it: "identity, privileged", "none", or '' for no entry (and for one that
    # names no domain).
    param([string]$Text)
    if (Test-EssentialsNoDomain -Text $Text) { return 'none' }
    return ((@(ConvertTo-EssentialsDomainKeys -Text $Text) | ForEach-Object { $_.ToLower() }) -join ', ')
}

function Get-EssentialsDomainRules {
    # data\essentials-domains.psd1 as @{ Rules; Default }: the rules that place a server by what is known of it, and
    # the domain of a server no rule places.  A rule for a domain a server cannot be in is left out.  Rebuilt only
    # when the file changes.
    $d = Import-ToolData -Name 'essentials-domains.psd1'
    if ($script:EssentialsDomainRules -and [object]::ReferenceEquals($script:EssentialsDomainRulesSource, $d)) { return $script:EssentialsDomainRules }
    $m = @{ Rules = @(); Default = '' }
    if ($d) {
        $m.Rules = @(@($d.Rules) | Where-Object { $_ -and $script:EssentialsServerDomains -contains [string]$_.Domain })
        if ($script:EssentialsServerDomains -contains [string]$d.Default) { $m.Default = [string]$d.Default }
    }
    $script:EssentialsDomainRules = $m; $script:EssentialsDomainRulesSource = $d
    return $m
}

function Get-ServerDomainFacts {
    # What the toolkit knows of a server that a rule can go by: Class (the class in force), DomainController ('Yes',
    # 'No', '' = not known), CertificationAuthority (the roles reading found one), ThisComputer, Features (the name of
    # an installed Windows feature -> $true), Products (the names of the installed products), and Read - the
    # inventory was read, so a rule on a feature or a product could be judged.  Plain loops: it runs once for every
    # server of the fleet.
    param([string]$Server)
    $f = @{ Class = [string](Get-ServerClass -Name $Server); DomainController = [string](Test-DomainControllerKnown -Server $Server); CertificationAuthority = $false; ThisComputer = [bool](Test-ThisComputer -Name $Server); Features = @{}; Products = @(); Read = $false }
    $roles = Get-CollectorResult -Name 'Roles' -Server $Server
    if ($roles -and $roles.Reachable) { foreach ($l in @($roles.Lines)) { if ([string]$l -eq 'CA.Read=OK') { $f.CertificationAuthority = $true; break } } }
    $inv = Get-CollectorResult -Name 'Inventory' -Server $Server
    if ($inv -and $inv.Reachable) {
        $seen = $false; $failed = $false
        foreach ($l in @($inv.Features)) {
            $line = [string]$l
            if (-not $line) { continue }
            $seen = $true
            if ($line.StartsWith('ERROR|', [System.StringComparison]::OrdinalIgnoreCase)) { $failed = $true; break }
            $cut = $line.IndexOf('|')
            if ($cut -ge 0) { $line = $line.Substring(0, $cut) }
            $f.Features[$line] = $true
        }
        $f.Read = ($seen -and -not $failed)
        if (-not $f.Read) { $f.Features = @{} }
        $names = New-Object System.Collections.Generic.List[string]
        foreach ($p in @($inv.Products)) {
            $product = [string]$p
            $cut = $product.IndexOf('|')
            if ($cut -ge 0) { $product = $product.Substring(0, $cut) }
            if ($product) { $names.Add($product) }
        }
        $f.Products = $names.ToArray()
    }
    return $f
}

function Test-EssentialsDomainFact {
    # Does one fact hold for a server?  -Fact and -Is as a rule of data\essentials-domains.psd1 writes them; -Facts
    # from Get-ServerDomainFacts.  A fact the file does not know holds for no server.
    param([hashtable]$Facts, [string]$Fact, [string]$Is = '')
    switch ($Fact) {
        'Class' { return [bool]($Is -and [string]$Facts.Class -ieq $Is) }
        'DomainController' { return ([string]$Facts.DomainController -eq 'Yes') }
        'CertificationAuthority' { return [bool]$Facts.CertificationAuthority }
        'ThisComputer' { return [bool]$Facts.ThisComputer }
        'Feature' { return [bool]($Is -and $Facts.Features.ContainsKey($Is)) }
        'Product' { return [bool]($Is -and @(@($Facts.Products) -like $Is).Count -gt 0) }
    }
    return $false
}

function Get-EssentialsAuditDomains {
    # The domains the rules give a server, by what the audit shows of it: Keys (in ASD's order), Why (key -> the
    # phrases of the rules that put it there), Read (its inventory was read) and Default (the domain of a server no
    # rule places).
    param([string]$Server)
    $rules = Get-EssentialsDomainRules
    $facts = Get-ServerDomainFacts -Server $Server
    $why = @{}
    foreach ($r in @($rules.Rules)) {
        if (-not (Test-EssentialsDomainFact -Facts $facts -Fact ([string]$r.Fact) -Is ([string]$r.Is))) { continue }
        if ($r.Unless -and (Test-EssentialsDomainFact -Facts $facts -Fact ([string]$r.Unless))) { continue }
        $k = [string]$r.Domain
        if (-not $why.ContainsKey($k)) { $why[$k] = @() }
        if (@($why[$k]) -notcontains [string]$r.Why) { $why[$k] = @($why[$k]) + [string]$r.Why }
    }
    $keys = @(foreach ($d in $script:EssentialsServerDomains) { if ($why.ContainsKey($d)) { $d } })
    return @{ Keys = $keys; Why = $why; Read = [bool]$facts.Read; Default = [string]$rules.Default }
}

function Get-ServerDomainInfo {
    # Where a server belongs, and by what:
    #   its own entry on the group-file line ("; essentials: identity, privileged"; "none" = in no technical domain)
    #   stands alone where there is one;
    #   else what the rules make of the server (Get-EssentialsAuditDomains) together with the entry of its group
    #   ("# essentials: critical") - and a group's "none" leaves its servers in no technical domain;
    #   else, for a server whose inventory was read, the default domain of the rules file.
    # Returns Server, Domains (keys in ASD's order), By ('server', 'group', 'audit', 'group + audit', 'default',
    # 'not read'), From (the same in words for a cell: "audit: domain controller"), Own and Group (the two entries as
    # the file holds them) and GroupName.  Kept in the check-row cache under "Domains|<server>": it goes with the
    # server's rows when its results change, and whenever an entry is written (Save-EssentialsDomainChoice).
    param([string]$Name)
    if (-not $script:CheckRowCache) { $script:CheckRowCache = @{} }
    $key = 'Domains|' + $Name
    if ($script:CheckRowCache.ContainsKey($key)) { return $script:CheckRowCache[$key] }
    $own = ''; $grp = ''; $grpName = ''
    $g = Get-ServerGroup -Name $Name
    if ($g) {
        $grpName = [string]$g.Name
        if ($g.PSObject.Properties['Attributes'] -and $g.Attributes) { $a = $g.Attributes[([string]$Name).ToLower()]; if ($a -and $a['essentials']) { $own = [string]$a['essentials'] } }
        if ($g.PSObject.Properties['Essentials']) { $grp = [string]$g.Essentials }
    }
    $info = [pscustomobject]@{ Server = $Name; Domains = @(); By = ''; From = ''; Own = $own; Group = $grp; GroupName = $grpName }
    $ownKeys = @(); if ($own.Trim()) { $ownKeys = @(ConvertTo-EssentialsDomainKeys -Text $own) }
    if ($ownKeys.Count -gt 0 -or (Test-EssentialsNoDomain -Text $own)) {
        $info.Domains = $ownKeys; $info.By = 'server'; $info.From = 'set for the server'
    } elseif (Test-EssentialsNoDomain -Text $grp) {
        $info.By = 'group'; $info.From = ('set for the group {0}' -f $grpName)
    } else {
        $audit = Get-EssentialsAuditDomains -Server $Name
        $grpKeys = @(); if ($grp.Trim()) { $grpKeys = @(ConvertTo-EssentialsDomainKeys -Text $grp) }
        $keys = @(foreach ($d in $script:EssentialsServerDomains) { if ($grpKeys -contains $d -or @($audit.Keys) -contains $d) { $d } })
        $reasons = @(); foreach ($k in @($audit.Keys)) { foreach ($w in @($audit.Why[$k])) { if ($reasons -notcontains $w) { $reasons += $w } } }
        if ($keys.Count -gt 0) {
            $info.Domains = $keys
            if ($grpKeys.Count -gt 0 -and $reasons.Count -gt 0) { $info.By = 'group + audit'; $info.From = ('group {0}; audit: {1}' -f $grpName, ($reasons -join ', ')) }
            elseif ($grpKeys.Count -gt 0) { $info.By = 'group'; $info.From = ('set for the group {0}' -f $grpName) }
            else { $info.By = 'audit'; $info.From = ('audit: ' + ($reasons -join ', ')) }
        }
        elseif ($audit.Read -and $audit.Default) { $info.Domains = @([string]$audit.Default); $info.By = 'default'; $info.From = 'default: no rule places it' }
        else { $info.By = 'not read'; $info.From = 'not read yet' }
    }
    $script:CheckRowCache[$key] = $info
    return $info
}

function Get-ServerDomains {
    # The technical domains a server is in (Get-ServerDomainInfo), as keys in ASD's order.  None = in no technical domain.
    param([string]$Name)
    return @((Get-ServerDomainInfo -Name $Name).Domains)
}

function Get-EssentialsDomainCell {
    # A server's domains for a cell: "Identity, Privileged"; "none" where an entry says so; "-" for a server that is
    # not read yet.
    param($Info)
    if (@($Info.Domains).Count -gt 0) { return (@($Info.Domains) -join ', ') }
    if ([string]$Info.By -eq 'not read') { return '-' }
    return 'none'
}

function Save-EssentialsDomainChoice {
    # Writes one choice for the servers named (the "; essentials:" entry on each one's group-file line) or, with
    # -Group, for a group (the file's "# essentials:" directive) - only where the entry differs:
    #   -Mode Automatic   the entry goes: the rules and the group's entry place the server
    #   -Mode Domains     the domains of -Domains
    #   -Mode None        "none": in no technical domain
    # The group files written are read again in place, and where their servers were placed is forgotten.  No check
    # reads the entry, so the rows worked out for the servers stay.  Returns the number of entries written.
    param([string[]]$Servers = @(), [string]$Group = '', [string]$Mode = 'Automatic', [string[]]$Domains = @())
    if ($Mode -notin 'Automatic', 'Domains', 'None') { throw "'$Mode' is not a choice (Automatic, Domains, None)" }
    $keys = @($script:EssentialsServerDomains | Where-Object { @($Domains) -contains $_ })
    if ($Mode -eq 'Domains' -and $keys.Count -eq 0) { throw 'no domain a server can be in was named' }
    $want = ''
    if ($Mode -eq 'None') { $want = 'none' } elseif ($Mode -eq 'Domains') { $want = ((@($keys) | ForEach-Object { $_.ToLower() }) -join ', ') }
    $files = @(); $changed = 0
    if ($Group) {
        $g = @(@($script:Groups) | Where-Object { [string]$_.Name -eq $Group })[0]
        if (-not $g -or -not $g.File) { throw "group '$Group' has no group file" }
        $have = ''; if ($g.PSObject.Properties['Essentials']) { $have = [string]$g.Essentials }
        if ((ConvertTo-EssentialsEntry -Text $have) -ne $want -or ($have.Trim() -and -not $want)) {
            Set-GroupDirective -File ([string]$g.File) -Key 'essentials' -Value $want
            $files += [string]$g.File; $changed++
        }
    } else {
        foreach ($s in @(Get-UniqueNames @($Servers))) {
            $info = Get-ServerDomainInfo -Name $s
            if ((ConvertTo-EssentialsEntry -Text ([string]$info.Own)) -eq $want -and -not ((-not $want) -and ([string]$info.Own).Trim())) { continue }
            try {
                Set-ServerAttribute -Server $s -Key 'essentials' -Value $want
                $changed++
                $g = Get-ServerGroup -Name $s; if ($g -and $g.File) { $files += [string]$g.File }
            } catch { Write-PatchLog "$s - the essentials entry was not written: $(Get-ShortError $_)" 'ERROR' }
        }
    }
    if ($changed -gt 0) {
        Update-GroupsFromFiles -Files $files
        if ($script:CheckRowCache) { foreach ($k in @($script:CheckRowCache.Keys)) { if ([string]$k -like 'Domains|*') { $script:CheckRowCache.Remove($k) } } }
        $what = 'automatic'; if ($want) { $what = $want }
        Write-PatchLog ("ASD Essentials domain set by {0}: {1} for {2}" -f (Get-OperatorIdentity), $what, $(if ($Group) { 'the group ' + $Group } else { '{0} server line(s)' -f $changed })) 'OK'
    }
    return $changed
}

function Get-EssentialsDomainServers {
    # Domain key -> the servers in it, out of the servers given.  The two capability domains apply across the technical
    # ones and take every server; User devices takes none.  'None' holds the servers in no technical domain.
    param([string[]]$Servers)
    $all = @(@($Servers) | Where-Object { $_ })
    $domains = @((Get-AsdEssentials).Domains)
    $lists = @{ None = (New-Object System.Collections.Generic.List[string]) }
    foreach ($d in $domains) { $lists[[string]$d.Key] = (New-Object System.Collections.Generic.List[string]) }
    foreach ($s in $all) {
        $keys = @(Get-ServerDomains -Name $s)
        if ($keys.Count -eq 0) { $lists['None'].Add($s); continue }
        foreach ($k in $keys) { $lists[$k].Add($s) }
    }
    $out = @{}
    foreach ($k in @($lists.Keys)) { $out[$k] = $lists[$k].ToArray() }
    foreach ($d in $domains) { if ([string]$d.Kind -eq 'Capability') { $out[[string]$d.Key] = $all } }
    return $out
}

# ---------------------------------------------------------------------
#  Evidence: the audit's results, counted for an action over a set of servers
# ---------------------------------------------------------------------
function New-EssentialsCounts { return @{ Compliant = 0; Accepted = 0; Within = 0; NonCompliant = 0; NotRead = 0; NotJudged = 0; Outside = 0; Groups = @{}; Fe = @{} } }

function Get-EssentialsUnjudgedClass {
    # A row that is not assessable: 'Outside' for a check that reads nothing on a server, 'NotJudged' for one that does.
    param($Check)
    if (@($Check.Needs).Count -gt 0) { return 'NotJudged' }
    return 'Outside'
}

function Get-ServerEssentialsEvidence {
    # One audited server: action id -> @{ Compliant; Accepted; Within; NonCompliant; NotRead; NotJudged; Outside; Groups; Fe }.
    # The classes are those of the compliance figures (46-Security-Compliance.ps1), and three more:
    #   Within      an amber result of a check whose evidence row says what amber means (an update not yet installed
    #               and still inside its timeframe): not a gap
    #   Outside     a row that is not assessable, of a check that reads nothing on a server (its evidence is kept elsewhere)
    #   NotJudged   a row that is not assessable, of a check that read the server and could not judge it (its
    #               reference data does not cover the server)
    # A row that does not apply to the server is not counted.
    # Groups serves the audit's own rating: "<Ne>|<Pe>" (the statements a check speaks to) -> @{ Short; Met }, the
    # results not met and those met, accepted by tailoring or within, of the checks that name a statement.
    # Fe serves the statements in evidence (Get-EssentialsInEvidence): the number of a "fully effective" statement
    # -> @{ Met; Accepted; Short; Unread }, the results of the checks that name it - met or within, accepted by
    # tailoring, not met, and not read or not judged.
    # Kept in the check-row cache under "Essentials|<server>", so it goes whenever the server's rows go.
    param([string]$Server)
    if (-not $script:CheckRowCache) { $script:CheckRowCache = @{} }
    $key = 'Essentials|' + $Server
    if ($script:CheckRowCache.ContainsKey($key)) { return $script:CheckRowCache[$key] }
    $byCheck = (Get-EssentialsCheckIndex).ByCheck
    $out = @{}
    foreach ($r in @(Get-SecurityRows -Server $Server)) {
        $hits = $byCheck[[string]$r.Id]
        if (-not $hits) { continue }
        $class = Get-ComplianceClass -Row $r
        if ($class -eq 'Excluded') { if ([string]$r.Verdict -ne 'NotAssessable') { continue }; $class = Get-EssentialsUnjudgedClass -Check @($hits)[0].Check }
        foreach ($h in @($hits)) {
            $act = [string]$h.Action
            if (-not $out.ContainsKey($act)) { $out[$act] = New-EssentialsCounts }
            $mine = $class
            if ($mine -eq 'NonCompliant' -and $h.Amber -and [string]$r.Verdict -eq 'Warn') { $mine = 'Within' }
            $out[$act][$mine]++
            if ($mine -ne 'Outside') {
                foreach ($fe in @($h.Fe)) {
                    $stated = $out[$act].Fe
                    if (-not $stated.ContainsKey($fe)) { $stated[$fe] = @{ Met = 0; Accepted = 0; Short = 0; Unread = 0 } }
                    if ($mine -eq 'NonCompliant') { $stated[$fe].Short++ } elseif ($mine -eq 'Accepted') { $stated[$fe].Accepted++ } elseif ($mine -eq 'NotRead' -or $mine -eq 'NotJudged') { $stated[$fe].Unread++ } else { $stated[$fe].Met++ }
                }
            }
            if ($h.Pe -le 0 -or $mine -notin 'Compliant', 'Accepted', 'Within', 'NonCompliant') { continue }
            $gk = '{0}|{1}' -f $h.Ne, $h.Pe
            $groups = $out[$act].Groups
            if (-not $groups.ContainsKey($gk)) { $groups[$gk] = @{ Short = 0; Met = 0 } }
            if ($mine -eq 'NonCompliant') { $groups[$gk].Short++ } else { $groups[$gk].Met++ }
        }
    }
    $script:CheckRowCache[$key] = $out
    return $out
}

function Get-EssentialsEvidenceTotals {
    # The servers' counts added up: @{ Servers; Audited; Actions = action id -> the counts; From; To }.  From and To
    # are the oldest and the newest audit among them.  One pass over the servers serves every action of a domain.
    param([string[]]$Servers)
    $all = @(@($Servers) | Where-Object { $_ })
    $tot = @{}; $audited = 0; $from = $null; $to = $null
    foreach ($s in $all) {
        if (-not (Test-SecurityCollected -Server $s)) { continue }
        $audited++
        $when = $null; $read = Get-CollectorResult -Name 'Settings' -Server $s; if ($read) { $when = $read.Checked }
        if ($when) { if ($null -eq $from -or $when -lt $from) { $from = $when }; if ($null -eq $to -or $when -gt $to) { $to = $when } }
        $one = Get-ServerEssentialsEvidence -Server $s
        foreach ($act in @($one.Keys)) {
            if (-not $tot.ContainsKey($act)) { $tot[$act] = New-EssentialsCounts }
            $t = $tot[$act]; $o = $one[$act]
            foreach ($k in 'Compliant', 'Accepted', 'Within', 'NonCompliant', 'NotRead', 'NotJudged', 'Outside') { $t[$k] += $o[$k] }
            foreach ($gk in @($o.Groups.Keys)) {
                if (-not $t.Groups.ContainsKey($gk)) { $t.Groups[$gk] = @{ Short = 0; Met = 0 } }
                $t.Groups[$gk].Short += $o.Groups[$gk].Short; $t.Groups[$gk].Met += $o.Groups[$gk].Met
            }
            if ($o.Fe) {
                foreach ($fe in @($o.Fe.Keys)) {
                    if (-not $t.Fe.ContainsKey($fe)) { $t.Fe[$fe] = @{ Met = 0; Accepted = 0; Short = 0; Unread = 0 } }
                    foreach ($part in 'Met', 'Accepted', 'Short', 'Unread') { $t.Fe[$fe][$part] += $o.Fe[$fe][$part] }
                }
            }
        }
    }
    return @{ Servers = $all.Count; Audited = $audited; Actions = $tot; From = $from; To = $to }
}

function Get-EssentialsAmberWord {
    # What an amber result means for one action where it is not a gap ("within the timeframe"), or ''.
    param([string]$Action)
    foreach ($entry in @((Get-EssentialsCheckIndex).ByAction[$Action])) { if ($entry -and $entry.Amber) { return [string]$entry.Amber } }
    return ''
}

function Get-EssentialsEvidence {
    # One action against totals from Get-EssentialsEvidenceTotals: Checks (how many checks count for it), Servers,
    # Audited, Met, Accepted, Within, NotMet, NotRead, NotJudged, Outside - and Text, the same in words for a cell.
    # -Index: the check index (Get-EssentialsCheckIndex) where the caller holds it already.
    param([string]$Action, [hashtable]$Totals, [hashtable]$Index = $null)
    if (-not $Index) { $Index = Get-EssentialsCheckIndex }
    $list = $Index.ByAction[$Action]
    $checks = 0; if ($list) { $checks = @($list).Count }
    $c = $Totals.Actions[$Action]
    if (-not $c) { $c = New-EssentialsCounts }
    $ev = [pscustomobject]@{ Checks = $checks; Servers = [int]$Totals.Servers; Audited = [int]$Totals.Audited; Met = [int]$c.Compliant; Accepted = [int]$c.Accepted; Within = [int]$c.Within; NotMet = [int]$c.NonCompliant; NotRead = [int]$c.NotRead; NotJudged = [int]$c.NotJudged; Outside = [int]$c.Outside; Text = '' }
    $counted = $ev.Met + $ev.Accepted + $ev.Within + $ev.NotMet + $ev.NotRead + $ev.NotJudged
    if ($checks -eq 0) { $ev.Text = 'no server evidence' }
    elseif ($ev.Servers -eq 0) { $ev.Text = ('{0} check(s) - no server in this domain' -f $checks) }
    elseif ($ev.Audited -eq 0) { $ev.Text = ('{0} check(s) - not audited yet' -f $checks) }
    elseif ($counted -eq 0 -and $ev.Outside -gt 0) { $ev.Text = ('recorded outside the server - {0} check(s)' -f $checks) }
    elseif ($counted -eq 0) { $ev.Text = ('{0} check(s) - none applies to these servers' -f $checks) }
    else {
        $parts = @(('{0} met' -f $ev.Met))
        if ($ev.Within -gt 0) { $word = ''; foreach ($entry in @($list)) { if ($entry.Amber) { $word = [string]$entry.Amber; break } }; $parts += ('{0} {1}' -f $ev.Within, $word) }
        if ($ev.NotMet -gt 0) { $parts += ('{0} not met' -f $ev.NotMet) }
        if ($ev.Accepted -gt 0) { $parts += ('{0} by tailoring' -f $ev.Accepted) }
        if ($ev.NotRead -gt 0) { $parts += ('{0} not read' -f $ev.NotRead) }
        if ($ev.NotJudged -gt 0) { $parts += ('{0} not judged' -f $ev.NotJudged) }
        $ev.Text = ($parts -join ', ') + (' - {0} check(s), {1} server(s)' -f $checks, $ev.Audited)
    }
    return $ev
}

# ---------------------------------------------------------------------
#  Evidence: what the toolkit itself puts in place, and the records it keeps
# ---------------------------------------------------------------------
# The readings the Toolkit table of data\essentials-evidence.psd1 can name.  $true: the reading counts the servers
# of a domain; $false: it is the same wherever it is shown.
$script:EssentialsToolkitReadings = [ordered]@{ Discovery = $false; Inventory = $true; UpdateFiles = $false; ChangeLog = $false; Baseline = $false; Audit = $true; Status = $true; Ratings = $false; Installs = $false; Verified = $true; Scripts = $true }

function Get-EssentialsDay {
    # A time as the day it falls on, "2026-12-10": a date, or text that starts with one.  '' for anything else.
    param($When)
    if ($When -is [datetime]) { return $When.ToString('yyyy-MM-dd') }
    $text = [string]$When
    if ($text -match '^\d{4}-\d{2}-\d{2}') { return $text.Substring(0, 10) }
    return ''
}

function Get-EssentialsOnRecord {
    # How many of the servers have a result of one collector on record, and the day of the oldest of them:
    # @{ Have; Of; Oldest }.  A server that was not reached holds no record.  -Audited: only a server whose security
    # audit is complete counts (Test-SecurityCollected).
    param([string]$Collector, [string[]]$Servers, [switch]$Audited)
    $all = @(@($Servers) | Where-Object { $_ })
    $have = 0; $oldest = $null
    foreach ($s in $all) {
        $r = Get-CollectorResult -Name $Collector -Server $s
        if (-not $r -or -not $r.Reachable) { continue }
        if ($Audited -and -not (Test-SecurityCollected -Server $s)) { continue }
        $have++
        $when = $null
        try { if ($r.Checked) { $when = [datetime]$r.Checked } } catch { $when = $null }
        if ($when -and ($null -eq $oldest -or $when -lt $oldest)) { $oldest = $when }
    }
    return @{ Have = $have; Of = $all.Count; Oldest = (Get-EssentialsDay $oldest) }
}

function Get-EssentialsChangeFigures {
    # The change log in figures: @{ Records; Newest; Installs; NewestInstall } - every record and the installs of
    # updates among them, with the day of the newest.  Read again only when the file has changed.
    $path = Get-ChangeLogPath
    $stamp = 'missing'
    if (Test-Path -LiteralPath $path) { $item = Get-Item -LiteralPath $path; $stamp = '{0}|{1}' -f $item.Length, $item.LastWriteTimeUtc.Ticks }
    $hit = $script:EssentialsChangeFigures
    if ($hit -and $hit.Path -eq $path -and $hit.Stamp -eq $stamp) { return $hit.Value }
    $v = @{ Records = 0; Newest = ''; Installs = 0; NewestInstall = '' }
    if ($stamp -ne 'missing') {
        # the rows come newest first
        foreach ($row in @(Get-ChangeLogRows)) {
            $v.Records++
            $day = Get-EssentialsDay ([string]$row.Time)
            if (-not $v.Newest) { $v.Newest = $day }
            if ([string]$row.Action -eq 'OS patch install') { $v.Installs++; if (-not $v.NewestInstall) { $v.NewestInstall = $day } }
        }
    }
    $script:EssentialsChangeFigures = @{ Path = $path; Stamp = $stamp; Value = $v }
    return $v
}

function Get-EssentialsToolkitFact {
    # What the toolkit holds now for one reading of the Toolkit table: Fact, Has (something is on record) and Text,
    # for a cell.  -Servers: the servers counted, for the readings that count servers.  Nothing is asked of a server
    # and no file of a library is read again: the figures are those the consoles hold already.
    param([string]$Fact, [string[]]$Servers = @())
    $all = @(@($Servers) | Where-Object { $_ })
    $has = $false; $text = ''
    # "<what> of 5 of 7 server(s), the oldest of 2026-12-01", or the words for none
    $counted = {
        param($Record, [string]$What, [string]$None)
        if ($Record.Have -le 0) { return $None }
        $line = '{0} of {1} of {2} server(s)' -f $What, $Record.Have, $Record.Of
        if ($Record.Oldest) { $line += ', the oldest of ' + $Record.Oldest }
        return $line
    }
    switch ($Fact) {
        'Discovery' {
            $rec = Get-HostDiscoveryRecord
            if (-not $rec -or -not $rec.Read) { $text = 'Find hosts has not been run yet' }
            else {
                $has = $true
                $day = Get-EssentialsDay $rec.Read; if (-not $day) { $day = [string]$rec.Read }
                $text = ('Find hosts of {0}: {1} host(s) in no list, {2} of them servers in use' -f $day, [int]$rec.Total, [int]$rec.ServerCount)
            }
        }
        'Inventory' { $r = Get-EssentialsOnRecord -Collector 'Inventory' -Servers $all; $has = ($r.Have -gt 0); $text = & $counted $r 'inventory' 'no inventory on record' }
        'Audit' { $r = Get-EssentialsOnRecord -Collector 'Settings' -Servers $all -Audited; $has = ($r.Have -gt 0); $text = & $counted $r 'security audit' 'no security audit on record' }
        'Status' { $r = Get-EssentialsOnRecord -Collector 'Status' -Servers $all; $has = ($r.Have -gt 0); $text = & $counted $r 'status check' 'no status check on record' }
        'Scripts' {
            $r = Get-EssentialsOnRecord -Collector 'Scripts' -Servers $all; $has = ($r.Have -gt 0)
            $flagged = 0
            foreach ($s in $all) {
                $scan = Get-CollectorResult -Name 'Scripts' -Server $s
                if (-not $scan -or -not $scan.Reachable) { continue }
                foreach ($line in @($scan.Scripts)) { if ([string]$line -match 'password in clear') { $flagged++ } }
            }
            $text = & $counted $r 'scripts audit' 'no scripts audit on record'
            if ($has) { $text += (': {0} script(s) with a password in clear' -f $flagged) }
        }
        'Verified' {
            $with = 0
            foreach ($s in $all) { $st = $script:ServerStatus[$s]; if ($st -and $st.PSObject.Properties['Verified'] -and @(@($st.Verified) | Where-Object { $_ }).Count -gt 0) { $with++ } }
            $has = ($with -gt 0)
            if ($has) { $text = ('an update first read in effect is on record for {0} of {1} server(s)' -f $with, $all.Count) } else { $text = 'no update read in effect is on record yet' }
        }
        'UpdateFiles' {
            $files = @(@($script:Patches) | Where-Object { $_ -and $_.Installable })
            $valid = @($files | Where-Object { [string]$_.Signature -eq 'Valid' }).Count
            $bad = $files.Count - $valid
            if ($files.Count -eq 0) { $text = 'no update file in the library' }
            else {
                $has = $true
                $text = ('{0} update file(s), {1} with a valid Microsoft signature' -f $files.Count, $valid)
                if ($script:Config.RequireValidSignature) { if ($bad -gt 0) { $text += (', {0} refused' -f $bad) } }
                else { $text += (', {0} without - the signature rule is switched off' -f $bad) }
            }
        }
        'Ratings' {
            $rt = Get-UpdateRatings
            $ups = @($rt.Updates)
            if ($ups.Count -eq 0) { $text = 'no vendor ratings carried across yet' }
            else {
                $has = $true
                $day = Get-EssentialsDay $rt.Written; if (-not $day) { $day = 'an unknown day' }
                $text = ('vendor ratings of {0}: {1} update(s), {2} with a critical and {3} with an exploited vulnerability' -f $day, $ups.Count, @($ups | Where-Object { [int]$_.Critical -gt 0 }).Count, @($ups | Where-Object { [int]$_.Exploited -gt 0 }).Count)
            }
        }
        'ChangeLog' {
            $log = Get-EssentialsChangeFigures
            if ($log.Records -eq 0) { $text = 'no change recorded yet' }
            else { $has = $true; $text = ('{0} change record(s), the newest of {1}' -f $log.Records, $log.Newest) }
            $off = @(@($script:ChangeActions.Keys) | Where-Object { (Get-ChangePolicy -Action $_) -eq 'NotRecorded' }).Count
            if ($off -gt 0) { $text += ('; {0} kind(s) of action set to "Not recorded"' -f $off) }
        }
        'Installs' {
            $log = Get-EssentialsChangeFigures
            if ($log.Installs -eq 0) { $text = 'no update install recorded yet' }
            else { $has = $true; $text = ('{0} update install(s) recorded, the newest of {1}' -f $log.Installs, $log.NewestInstall) }
        }
        'Baseline' {
            $table = Get-SecuritySettingsTable
            $count = @($table.Settings).Count
            $has = ($count -gt 0)
            $text = ('{0} expected setting(s) of {1}, {2} tailoring rule(s)' -f $count, [string]$table.AsOf, @((Get-SecurityTailoring).rules).Count)
        }
        default { $text = 'not a reading of the toolkit' }
    }
    return [pscustomobject]@{ Fact = $Fact; Has = $has; Text = $text }
}

function Get-EssentialsToolkitFacts {
    # What the toolkit itself puts in place for one action in one domain: a row of the Toolkit table with its reading
    # - Fact, Has, Text, Does, Not - or nothing, for an action the table does not name.  A domain the toolkit manages
    # no server of has none either: what the toolkit does counts where its servers are.  A reading is worked out
    # once per assessment, which keeps it; domains that hold the same servers (the two capability domains take every
    # server) share a reading that counts servers.
    param([string]$Action, [string]$Domain, [hashtable]$Assessment)
    $map = $Assessment['Map']; if (-not $map) { $map = Get-EssentialsEvidenceMap }
    $rows = $map.Toolkit[$Action]
    if (-not $rows) { return @() }
    if (-not $Assessment.ContainsKey('ToolkitFacts')) { $Assessment['ToolkitFacts'] = @{}; $Assessment['ToolkitServers'] = @{}; $Assessment['ToolkitBySet'] = @{} }
    $members = $Assessment['ToolkitServers']
    if (-not $members.ContainsKey($Domain)) {
        $list = @(@($Assessment.InDomain[$Domain]) | Where-Object { $_ })
        $members[$Domain] = @{ Servers = $list; Set = ($list -join '|') }
    }
    $mine = @($members[$Domain].Servers)
    if ($mine.Count -eq 0) { return @() }
    $kept = $Assessment['ToolkitFacts']; $bySet = $Assessment['ToolkitBySet']
    return @(foreach ($own in @($rows)) {
        $name = [string]$own.Fact
        $key = $name; if ($script:EssentialsToolkitReadings[$name]) { $key = '{0}|{1}' -f $Domain, $name }
        if (-not $kept.ContainsKey($key)) {
            if ($key -eq $name) { $kept[$key] = Get-EssentialsToolkitFact -Fact $name -Servers $mine }
            else {
                $shared = '{0}|{1}' -f $name, [string]$members[$Domain].Set
                if (-not $bySet.ContainsKey($shared)) { $bySet[$shared] = Get-EssentialsToolkitFact -Fact $name -Servers $mine }
                $kept[$key] = $bySet[$shared]
            }
        }
        [pscustomobject]@{ Fact = $name; Has = [bool]$kept[$key].Has; Text = [string]$kept[$key].Text; Does = [string]$own.Does; Not = [string]$own.Not }
    })
}

# ---------------------------------------------------------------------
#  Ratings: the assessor's record, the audit's own rating, and the roll-up
# ---------------------------------------------------------------------
function Get-EssentialsRatingsPath { return (Join-Path $script:Config.SecurityFolder 'essentials-ratings.json') }

function Get-EssentialsRatings {
    # "<domain key>|<action id>" -> the recorded rating (domain, action, rating, reliedOn - the evidence given with
    # the rating - reason, by, date).  Read once, and again when the file changes on disk.  An entry for a domain or
    # an action ASD's data does not have is left out.
    $path = Get-EssentialsRatingsPath
    $stamp = 'missing'; if (Test-Path -LiteralPath $path) { $stamp = [string](Get-Item -LiteralPath $path).LastWriteTimeUtc.Ticks }
    $hit = $script:EssentialsRatingsCache
    if ($hit -and $hit.Path -eq $path -and $hit.Stamp -eq $stamp) { return $hit.Index }
    $index = @{}
    if ($stamp -ne 'missing') {
        $obj = Read-ToolJson -Path $path
        $m = Get-AsdEssentials
        if ($obj -and $obj.PSObject.Properties['ratings']) {
            foreach ($r in @($obj.ratings)) {
                if (-not $r -or -not $r.PSObject.Properties['domain'] -or -not $r.PSObject.Properties['action']) { continue }
                $act = $m.ActionById[[string]$r.action]
                if (-not $act -or @($act.Domains) -notcontains [string]$r.domain) { continue }
                if (-not $script:EssentialsRatings.Contains([string]$r.rating)) { continue }
                $index[('{0}|{1}' -f [string]$r.domain, [string]$r.action)] = $r
            }
        }
    }
    $script:EssentialsRatingsCache = @{ Path = $path; Stamp = $stamp; Index = $index }
    return $index
}

function Get-EssentialsAnswerGap {
    # What a rating still lacks before a window records it: @{ Field; Text } - the box that lacks it ('Rating',
    # 'Evidence', 'Reason', 'By', 'Date') and the words for the window - or $null when it lacks nothing.  ASD's
    # Assessment process guide has the assessor record a rating "together with the evidence relied on and, for any
    # action rated below fully effective, the specific gaps identified".  A rating that says something is in place -
    # partially or fully effective - names its evidence; one below fully effective its reason.  "Not effective" can
    # rest on there being no evidence, and asks for none; "not assessed" asks for neither.  Then who rated, and a
    # real date.
    param([string]$Rating, [string]$ReliedOn = '', [string]$Reason = '', [string]$By = '', [string]$Date = '')
    if (-not $Rating -or -not $script:EssentialsRatings.Contains($Rating)) { return @{ Field = 'Rating'; Text = 'Pick a rating.' } }
    if (($Rating -eq 'PartiallyEffective' -or $Rating -eq 'FullyEffective') -and -not ([string]$ReliedOn).Trim()) { return @{ Field = 'Evidence'; Text = 'This rating needs its evidence: what was looked at.' } }
    if (($Rating -eq 'NotEffective' -or $Rating -eq 'PartiallyEffective') -and -not ([string]$Reason).Trim()) { return @{ Field = 'Reason'; Text = 'A rating below fully effective needs its reason: the gaps found.' } }
    if (-not ([string]$By).Trim()) { return @{ Field = 'By'; Text = 'Name who rated the action.' } }
    $day = ([string]$Date).Trim(); $parsed = [datetime]::MinValue
    if ($day -notmatch '^\d{4}-\d{2}-\d{2}$' -or -not ([datetime]::TryParseExact($day, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$parsed))) { return @{ Field = 'Date'; Text = 'The date must be a real date written yyyy-MM-dd.' } }
    return $null
}

function Set-EssentialsAnswerGap {
    # Shows in a window what an answer lacks (Get-EssentialsAnswerGap): the words on the problem line, and the box
    # that lacks it in the colour of something to act on, with the cursor in it.  -Gap $null clears the line and
    # the boxes.  -Boxes: the window's boxes by the names a gap gives.
    param($Gap, $Problem, [hashtable]$Boxes)
    foreach ($k in @($Boxes.Keys)) { $Boxes[$k].BackColor = [System.Drawing.SystemColors]::Window }
    $Problem.Text = ''
    if (-not $Gap) { return }
    $Problem.Text = [string]$Gap.Text
    $box = $Boxes[[string]$Gap.Field]
    if ($box) { $box.BackColor = [System.Drawing.Color]::FromName((Get-LightColour 'Amber')); [void]$box.Focus() }
}

function Reset-EssentialsAnswerBox {
    # A box Set-EssentialsAnswerGap coloured goes back to its own colour as it is written in, and the problem line
    # of its window (the Problem of the state in the window's Tag) with it.
    param($Box)
    if ($Box.BackColor -eq [System.Drawing.SystemColors]::Window) { return }
    $Box.BackColor = [System.Drawing.SystemColors]::Window
    $win = $Box.FindForm()
    if ($win -and $win.Tag -and $win.Tag.Problem) { $win.Tag.Problem.Text = '' }
}

function Get-EssentialsRatingKey {
    # The key of a rating from its words: 'Not effective' -> 'NotEffective'; '' for words that are no rating.
    param([string]$Label)
    foreach ($k in @($script:EssentialsRatings.Keys)) { if ($script:EssentialsRatings[$k] -eq $Label) { return [string]$k } }
    return ''
}

function Test-EssentialsNothingOnRecord {
    # Whether nothing is on record for an action in a domain (a row of Get-EssentialsActionRows): no result of a
    # check counted on a server of the domain, and no record of the toolkit's own.
    param($Row)
    if (-not $Row) { return $true }
    $c = $Row.Counts; $counted = 0
    if ($c) { $counted = [int]$c.Met + [int]$c.Accepted + [int]$c.Within + [int]$c.NotMet + [int]$c.NotRead + [int]$c.NotJudged }
    return ($counted -eq 0 -and @($Row.Toolkit | Where-Object { $_ -and $_.Has }).Count -eq 0)
}

function Set-EssentialsReasonOffer {
    # The reason a window offers as a rating is picked.  "Not effective" with nothing on record, no evidence named
    # and no reason written opens on "No evidence exists." - there to be changed.  The offer is taken back, where
    # it stands unchanged, when another rating is picked or evidence is named.
    param([string]$Rating, $EvidenceBox, $ReasonBox, [bool]$NothingOnRecord)
    $said = ([string]$ReasonBox.Text).Trim()
    if ($Rating -eq 'NotEffective' -and $NothingOnRecord -and -not ([string]$EvidenceBox.Text).Trim()) {
        if (-not $said) { $ReasonBox.Text = $script:EssentialsNoEvidence }
    }
    elseif ($said -eq $script:EssentialsNoEvidence) { $ReasonBox.Text = '' }
}

function Set-EssentialsEvidenceOffer {
    # The evidence a window offers as a rating is picked.  A rating that needs its evidence - partially or fully
    # effective - opens an empty Evidence box on what the audit holds in evidence for the action (-Offer: the
    # "fully effective" statements in evidence, Get-EssentialsInEvidence), there to be added to.  -Last is what the
    # window offered before: text that still stands unchanged gives way to the new offer, and goes when a rating
    # that needs no evidence is picked or nothing is on offer any more.  Evidence written by hand is left alone.
    # Returns the offer now standing in the box, '' for none - the next call's -Last.
    param([string]$Rating, $EvidenceBox, [string]$Offer = '', [string]$Last = '')
    $said = ([string]$EvidenceBox.Text).Trim()
    $mine = ($Last.Trim() -ne '' -and $said -eq $Last.Trim())
    if (($Rating -eq 'PartiallyEffective' -or $Rating -eq 'FullyEffective') -and $Offer.Trim() -and (-not $said -or $mine)) {
        if ($said -ne $Offer.Trim()) { $EvidenceBox.Text = $Offer }
        return $Offer
    }
    if ($mine) { $EvidenceBox.Text = '' }
    return ''
}

function Set-EssentialsRating {
    # Records the assessor's rating of one action in one domain: the evidence relied on, the reason, the name and the
    # date.  Every rating but "not assessed" needs something it rests on - the evidence or the reason (the windows
    # ask for more: Get-EssentialsAnswerGap); "not assessed" with neither takes the record away.
    param([string]$Domain, [string]$Action, [string]$Rating, [string]$Reason = '', [string]$By = '', [string]$Date = '', [string]$ReliedOn = '')
    $m = Get-AsdEssentials
    $act = $m.ActionById[$Action]
    if (-not $act) { throw "'$Action' is not an action of ASD Essentials" }
    if (@($act.Domains) -notcontains $Domain) { throw "$Action does not apply to the domain '$Domain'" }
    if (-not $script:EssentialsRatings.Contains($Rating)) { throw "'$Rating' is not a rating (NotAssessed, NotEffective, PartiallyEffective, FullyEffective)" }
    $Reason = ([string]$Reason).Trim(); $ReliedOn = ([string]$ReliedOn).Trim()
    if ($Rating -ne 'NotAssessed' -and -not $Reason -and -not $ReliedOn) { throw 'a rating needs what it rests on: its evidence, or its reason' }
    if (-not $By) { $By = Get-OperatorIdentity }
    if (-not $Date) { $Date = Get-Date -Format 'yyyy-MM-dd' }
    $index = Get-EssentialsRatings
    $key = '{0}|{1}' -f $Domain, $Action
    $keep = @{}; foreach ($k in @($index.Keys)) { if ($k -ne $key) { $keep[$k] = $index[$k] } }
    if ($Rating -ne 'NotAssessed' -or $Reason -or $ReliedOn) { $keep[$key] = [pscustomobject]@{ domain = $Domain; action = $Action; rating = $Rating; reliedOn = $ReliedOn; reason = $Reason; by = $By; date = $Date } }
    # written in ASD's order: domain by domain, action by action
    $list = @()
    foreach ($d in $m.Domains) { foreach ($a in @($m.ActionsByDomain[[string]$d.Key])) { $e = $keep[('{0}|{1}' -f [string]$d.Key, [string]$a.Id)]; if ($e) { $list += $e } } }
    $path = Get-EssentialsRatingsPath
    if (-not (Test-Path -LiteralPath $script:Config.SecurityFolder)) { New-Item -ItemType Directory -Path $script:Config.SecurityFolder -Force | Out-Null }
    try { Save-ToolJson -Object ([pscustomobject]@{ framework = 'ASD Essentials for enterprise IT'; asOf = [string]$m.AsOf; ratings = @($list) }) -Path $path } finally { $script:EssentialsRatingsCache = $null }
    Write-PatchLog ("ASD Essentials rating recorded by {0}: {1} in {2} = {3}" -f $By, $Action, $Domain, $script:EssentialsRatings[$Rating]) 'OK'
}

function Get-EssentialsAuditFinding {
    # The audit's own rating of one action over the servers behind -Totals (Get-EssentialsEvidenceTotals), or $null
    # for an action the audit does not rate (it is not in the Rated table of data\essentials-evidence.psd1).
    # ASD's rule for its indicators of good practice, as far as results read on servers carry it:
    #   a "not effective" statement applies when no result of the checks that name it is met  -> Not effective
    #   else a "partially effective" statement applies when a result of its checks is not met -> Partially effective
    #   nothing short: no rating.  The audit never says fully effective - the rest of the action is the assessor's.
    # A result that is met, accepted by tailoring or within its timeframe counts as met; one that was not read or
    # not judged counts for neither side.
    # Returns Action, Rating ('' = none), State ('Rated', 'NoGap', 'NoBasis' = nothing to go by), Statements
    # ("PE-1" ...), Text (for a cell), Why (the statements in ASD's words and the counts behind them), Open (what the
    # action asks beyond the checks), Date (the oldest audit counted), Short, Met, Audited, Servers.
    param([string]$Action, [hashtable]$Totals)
    $map = Get-EssentialsEvidenceMap
    if (-not $map.Rated.ContainsKey($Action)) { return $null }
    $a = (Get-AsdEssentials).ActionById[$Action]
    $f = [pscustomobject]@{ Action = $Action; Rating = ''; State = 'NoBasis'; Statements = @(); Text = 'nothing to go by yet'; Why = ''; Open = [string]$map.Rated[$Action]; Date = ''; Short = 0; Met = 0; Audited = [int]$Totals.Audited; Servers = [int]$Totals.Servers }
    if ($Totals.From) { $f.Date = ([datetime]$Totals.From).ToString('yyyy-MM-dd') }
    $c = $Totals.Actions[$Action]
    if (-not $a -or -not $c -or $f.Audited -eq 0) { return $f }
    $groups = $c.Groups
    foreach ($gk in @($groups.Keys)) { $f.Short += [int]$groups[$gk].Short; $f.Met += [int]$groups[$gk].Met }
    if (($f.Short + $f.Met) -eq 0) { return $f }
    if ($f.Short -eq 0) {
        $f.State = 'NoGap'; $f.Text = 'no gap found'
        $apart = @()
        if ([int]$c.NotRead -gt 0) { $apart += ('{0} not read' -f [int]$c.NotRead) }
        if ([int]$c.NotJudged -gt 0) { $apart += ('{0} not judged' -f [int]$c.NotJudged) }
        $f.Why = ('No result of its checks is short on the {0} audited server(s): {1} met{2}.' -f $f.Audited, $f.Met, $(if ($apart.Count -gt 0) { ', ' + ($apart -join ', ') } else { '' }))
        return $f
    }
    # the "not effective" statements: every check that names one, taken together
    $neShort = @{}; $neMet = @{}
    foreach ($gk in @($groups.Keys)) {
        $n = [int](($gk -split '\|')[0])
        if ($n -le 0) { continue }
        $neShort[$n] = [int]$neShort[$n] + [int]$groups[$gk].Short; $neMet[$n] = [int]$neMet[$n] + [int]$groups[$gk].Met
    }
    $ne = @($neShort.Keys | Where-Object { $neShort[$_] -gt 0 -and $neMet[$_] -eq 0 } | Sort-Object)
    # the "partially effective" ones: a result short that no applying "not effective" statement accounts for
    $peSeen = @{}
    foreach ($gk in @($groups.Keys)) {
        if ([int]$groups[$gk].Short -le 0) { continue }
        $pair = $gk -split '\|'; $n = [int]$pair[0]; $p = [int]$pair[1]
        if ($n -gt 0 -and $ne -contains $n) { continue }
        if ($p -gt 0) { $peSeen[$p] = $true }
    }
    $pe = @($peSeen.Keys | Sort-Object)
    if ($ne.Count -gt 0) { $f.Rating = 'NotEffective'; $f.Statements = @($ne | ForEach-Object { 'NE-{0}' -f $_ }) }
    elseif ($pe.Count -gt 0) { $f.Rating = 'PartiallyEffective'; $f.Statements = @($pe | ForEach-Object { 'PE-{0}' -f $_ }) }
    else { return $f }
    $f.State = 'Rated'
    $f.Text = ('{0} ({1})' -f $script:EssentialsRatings[$f.Rating], ($f.Statements -join ', '))
    $quote = @(foreach ($st in $f.Statements) { $pair = $st -split '-'; '{0}: {1}' -f $st, ([string]@($a[$pair[0]])[[int]$pair[1] - 1]).TrimEnd('.') })
    $f.Why = ('{0}. Of the results that bear on it, {1} not met and {2} met, on {3} audited server(s).' -f ($quote -join '. '), $f.Short, $f.Met, $f.Audited)
    return $f
}

function Get-EssentialsInEvidence {
    # The "fully effective" statements of one action that are in evidence over the servers behind -Totals
    # (Get-EssentialsEvidenceTotals), or $null when none is.  An evidence row names with Fe the statements that say
    # what its check reads (data\essentials-evidence.psd1); a statement is in evidence when every result of the
    # checks that name it is met on the audited servers - none short, none unread, none left unjudged.  A result
    # accepted by tailoring counts as met, as it does for the audit's own rating.
    # It is evidence for whoever rates the action and never a rating: the action's other statements are the
    # assessor's to establish.
    # Returns Action, Numbers, Statements ("FE-1" ...), Text (for a cell: "FE-1", with the servers audited where
    # that is not all of them), Quote (the statements in ASD's words), Rests (what it rests on), Why (the two
    # together), Date (the oldest audit counted), Audited, Servers.
    # -Model: the framework's tables (Get-AsdEssentials) where the caller holds them already.
    param([string]$Action, [hashtable]$Totals, [hashtable]$Model = $null)
    if (-not $Totals -or [int]$Totals.Audited -eq 0) { return $null }
    $c = $Totals.Actions[$Action]
    if (-not $c -or -not $c.Fe -or $c.Fe.Count -eq 0) { return $null }
    if (-not $Model) { $Model = Get-AsdEssentials }
    $a = $Model.ActionById[$Action]
    if (-not $a) { return $null }
    $numbers = @(); $byTailoring = $false
    foreach ($fe in @($c.Fe.Keys | Sort-Object)) {
        $n = $c.Fe[$fe]
        if ([int]$n.Short -gt 0 -or [int]$n.Unread -gt 0 -or ([int]$n.Met + [int]$n.Accepted) -eq 0) { continue }
        if ([int]$fe -lt 1 -or [int]$fe -gt @($a.FE).Count) { continue }
        $numbers += [int]$fe
        if ([int]$n.Accepted -gt 0) { $byTailoring = $true }
    }
    if ($numbers.Count -eq 0) { return $null }
    $names = @($numbers | ForEach-Object { 'FE-{0}' -f $_ })
    $quote = (@(foreach ($fe in $numbers) { 'FE-{0}: {1}.' -f $fe, ([string]@($a.FE)[$fe - 1]).TrimEnd('.') }) -join ' ')
    $text = ($names -join ', ')
    $where = ('{0} audited server(s)' -f [int]$Totals.Audited)
    if ([int]$Totals.Audited -lt [int]$Totals.Servers) {
        $where = ('{0} audited server(s) of {1}' -f [int]$Totals.Audited, [int]$Totals.Servers)
        $text += (' ({0} of {1} servers)' -f [int]$Totals.Audited, [int]$Totals.Servers)
    }
    $rests = ('Every result of the checks that speak to {0} is met on the {1}.' -f $(if ($numbers.Count -gt 1) { 'them' } else { 'it' }), $where)
    if ($byTailoring) { $rests += ' Results accepted by tailoring count as met.' }
    $day = ''; if ($Totals.From) { $day = ([datetime]$Totals.From).ToString('yyyy-MM-dd') }
    return [pscustomobject]@{ Action = $Action; Numbers = $numbers; Statements = $names; Text = $text; Quote = $quote; Rests = $rests; Why = ($quote + ' ' + $rests); Date = $day; Audited = [int]$Totals.Audited; Servers = [int]$Totals.Servers }
}

function Get-EssentialsEffectiveRating {
    # The rating in force for one action in one domain: the assessor's record where there is one, else the audit's
    # own (Get-EssentialsAuditFinding), else not assessed.  Returns Rating, Reason, ReliedOn (the evidence given
    # with an assessor's rating), By, Date and Source ('assessor', 'audit' or '').
    param($Record, $Finding)
    if ($Record) { return [pscustomobject]@{ Rating = [string]$Record.rating; Reason = [string]$Record.reason; ReliedOn = [string]$Record.reliedOn; By = [string]$Record.by; Date = [string]$Record.date; Source = 'assessor' } }
    if ($Finding -and $Finding.Rating) { return [pscustomobject]@{ Rating = [string]$Finding.Rating; Reason = [string]$Finding.Why; ReliedOn = ''; By = 'the audit'; Date = [string]$Finding.Date; Source = 'audit' } }
    return [pscustomobject]@{ Rating = 'NotAssessed'; Reason = ''; ReliedOn = ''; By = ''; Date = ''; Source = '' }
}

function Get-EssentialsAssessment {
    # What a repaint or a report needs, worked out once for a set of servers: Servers, InDomain (domain key -> its
    # servers), Totals (domain key -> the evidence counts of those servers), Findings ("<domain>|<action>" -> the
    # audit's own rating, for the actions it rates), InEvidence ("<domain>|<action>" -> the "fully effective"
    # statements in evidence, where there are any), Effective ("<domain>|<action>" -> the rating in force),
    # Index (the assessor's records), and Model and Map: the framework's tables (Get-AsdEssentials) and the evidence
    # tables (Get-EssentialsEvidenceMap) it was made from, for what is worked out row by row afterwards.
    param([string[]]$Servers)
    $m = Get-AsdEssentials
    $index = Get-EssentialsRatings
    $map = Get-EssentialsEvidenceMap
    $byAudit = $map.Rated
    $inDomain = Get-EssentialsDomainServers -Servers $Servers
    $as = @{ Servers = @(@($Servers) | Where-Object { $_ }); InDomain = $inDomain; Totals = @{}; Findings = @{}; InEvidence = @{}; Effective = @{}; Index = $index; Model = $m; Map = $map }
    $everyone = $null
    foreach ($d in $m.Domains) {
        $key = [string]$d.Key
        # the two capability domains take every server: their counts are worked out once
        if ([string]$d.Kind -eq 'Capability') { if (-not $everyone) { $everyone = Get-EssentialsEvidenceTotals -Servers $inDomain[$key] }; $as.Totals[$key] = $everyone }
        else { $as.Totals[$key] = Get-EssentialsEvidenceTotals -Servers $inDomain[$key] }
        foreach ($a in @($m.ActionsByDomain[$key])) {
            $k = '{0}|{1}' -f $key, [string]$a.Id
            $finding = $null
            if ($byAudit.ContainsKey([string]$a.Id)) { $finding = Get-EssentialsAuditFinding -Action ([string]$a.Id) -Totals $as.Totals[$key]; $as.Findings[$k] = $finding }
            $as.Effective[$k] = Get-EssentialsEffectiveRating -Record $index[$k] -Finding $finding
            $counts = $as.Totals[$key].Actions[[string]$a.Id]
            if ($counts -and $counts.Fe -and $counts.Fe.Count -gt 0) {
                $stated = Get-EssentialsInEvidence -Action ([string]$a.Id) -Totals $as.Totals[$key] -Model $m
                if ($stated) { $as.InEvidence[$k] = $stated }
            }
        }
    }
    return $as
}

function Get-EssentialsPrincipleRating {
    # ASD's rule for a principle in a domain: the lowest rating among its actions that apply there.  One action not
    # effective makes the principle not effective; otherwise an action not yet assessed leaves the principle not assessed.
    # -Effective: the ratings in force (Get-EssentialsAssessment).  -Model: the framework's tables (Get-AsdEssentials)
    # where the caller holds them already.
    param([string]$Domain, [string]$Principle, [hashtable]$Effective, [hashtable]$Model = $null)
    if (-not $Model) { $Model = Get-AsdEssentials }
    $seen = @{}
    foreach ($a in @($Model.ActionsOfPrinciple[('{0}|{1}' -f $Domain, $Principle)])) {
        if (-not $a) { continue }
        $r = 'NotAssessed'
        $e = $Effective[('{0}|{1}' -f $Domain, [string]$a.Id)]
        if ($e) { $r = [string]$e.Rating }
        $seen[$r] = $true
    }
    if ($seen.Count -eq 0) { return '' }
    if ($seen.ContainsKey('NotEffective')) { return 'NotEffective' }
    if ($seen.ContainsKey('NotAssessed')) { return 'NotAssessed' }
    if ($seen.ContainsKey('PartiallyEffective')) { return 'PartiallyEffective' }
    return 'FullyEffective'
}

function Get-EssentialsPrincipleState {
    # A principle in a domain, for a cell and for the counts: Rating (Get-EssentialsPrincipleRating), Actions (how
    # many of its actions apply there), Rated (how many of them hold a rating) and Text - the rating in words, and
    # for a principle that is not assessed while some of its actions are rated, how far it has got: "Not assessed
    # (1 of 3 rated)".  Worked out once per assessment, which keeps it.
    param([string]$Domain, [string]$Principle, [hashtable]$Assessment)
    if (-not $Assessment.ContainsKey('Principles')) { $Assessment['Principles'] = @{} }
    $key = '{0}|{1}' -f $Domain, $Principle
    $kept = $Assessment['Principles']
    if ($kept.ContainsKey($key)) { return $kept[$key] }
    $tables = $Assessment['Model']; if (-not $tables) { $tables = Get-AsdEssentials }
    $actions = 0; $rated = 0
    foreach ($a in @($tables.ActionsOfPrinciple[$key])) {
        if (-not $a) { continue }
        $actions++
        $e = $Assessment.Effective[('{0}|{1}' -f $Domain, [string]$a.Id)]
        if ($e -and [string]$e.Rating -ne 'NotAssessed') { $rated++ }
    }
    $rating = Get-EssentialsPrincipleRating -Domain $Domain -Principle $Principle -Effective $Assessment.Effective -Model $tables
    $text = ''; if ($rating) { $text = [string]$script:EssentialsRatings[$rating] }
    if ($rating -eq 'NotAssessed' -and $rated -gt 0) { $text += (' ({0} of {1} rated)' -f $rated, $actions) }
    $kept[$key] = [pscustomobject]@{ Rating = $rating; Actions = $actions; Rated = $rated; Text = $text }
    return $kept[$key]
}

function Get-EssentialsRollup {
    # One row per domain, as ASD reports posture: the priority phase, the number of principles at each rating, and
    # the percentage - the principles' scores (not effective 0, partially effective 0.5, fully effective 1) added up
    # and divided by the principles that apply to the domain; N/A while none of them is assessed.  Rounded down.
    # The ratings are those in force: the assessor's, else the audit's own.  "By the audit" says what the audit
    # itself found for the actions it rates, and for how many actions it holds a "fully effective" statement in
    # evidence.  "Part rated" counts the principles that are not assessed while an
    # action of theirs holds a rating: where a rating of an action is until its principle can take one.
    # ActionCounts is the domain's actions by the rating in force.
    # -Assessment: from Get-EssentialsAssessment where the caller holds it already; the rows are kept with it, so the
    # dashboard and the page work them out once between them.
    param([string[]]$Servers, [hashtable]$Assessment = $null)
    $m = Get-AsdEssentials
    if (-not $Assessment) { $Assessment = Get-EssentialsAssessment -Servers $Servers }
    if ($Assessment.ContainsKey('Rollup')) { return $Assessment['Rollup'] }
    $rows = @()
    foreach ($d in $m.Domains) {
        $key = [string]$d.Key
        $n = @{ NotAssessed = 0; NotEffective = 0; PartiallyEffective = 0; FullyEffective = 0 }
        $partRated = 0
        foreach ($p in @($m.PrinciplesByDomain[$key])) {
            $state = Get-EssentialsPrincipleState -Domain $key -Principle $p -Assessment $Assessment
            if (-not $state.Rating) { continue }
            $n[[string]$state.Rating]++
            if ([string]$state.Rating -eq 'NotAssessed' -and $state.Rated -gt 0) { $partRated++ }
        }
        $applies = $n.NotAssessed + $n.NotEffective + $n.PartiallyEffective + $n.FullyEffective
        $assessed = $applies - $n.NotAssessed
        $percent = $null; $shown = 'N/A'
        if ($assessed -gt 0 -and $applies -gt 0) { $percent = [int][math]::Floor(100.0 * ($n.FullyEffective + 0.5 * $n.PartiallyEffective) / $applies); $shown = [string]$percent + '%' }
        $actions = @($m.ActionsByDomain[$key])
        $rated = 0; $byAudit = 0; $stated = 0; $found = @{ NotEffective = 0; PartiallyEffective = 0; NoGap = 0 }
        $byRating = @{ NotAssessed = 0; NotEffective = 0; PartiallyEffective = 0; FullyEffective = 0 }
        foreach ($a in $actions) {
            $k = '{0}|{1}' -f $key, [string]$a.Id
            $e = $Assessment.Effective[$k]
            if ($e -and [string]$e.Rating -ne 'NotAssessed') { $rated++; if ([string]$e.Source -eq 'audit') { $byAudit++ } }
            if ($e -and $byRating.ContainsKey([string]$e.Rating)) { $byRating[[string]$e.Rating]++ } else { $byRating.NotAssessed++ }
            $fd = $Assessment.Findings[$k]
            if ($fd) { if ($fd.Rating) { $found[[string]$fd.Rating]++ } elseif ([string]$fd.State -eq 'NoGap') { $found.NoGap++ } }
            if ($Assessment.InEvidence -and $Assessment.InEvidence[$k]) { $stated++ }
        }
        $said = @()
        if ($found.NotEffective -gt 0) { $said += ('{0} not effective' -f $found.NotEffective) }
        if ($found.PartiallyEffective -gt 0) { $said += ('{0} partially effective' -f $found.PartiallyEffective) }
        if ($found.NoGap -gt 0) { $said += ('{0} no gap found' -f $found.NoGap) }
        if ($stated -gt 0) { $said += ('{0} with a statement in evidence' -f $stated) }
        $phase = 'All'; if (@($d.Phases).Count -eq 1) { $phase = [string]@($d.Phases)[0] }
        $mine = @($Assessment.InDomain[$key])
        $held = [string]$mine.Count
        if ([string]$d.Kind -eq 'Capability') { $held = 'every server' } elseif ($script:EssentialsServerDomains -notcontains $key) { $held = '-' }
        $light = 'Grey'
        if ($n.NotEffective -gt 0) { $light = 'Red' } elseif ($n.PartiallyEffective -gt 0) { $light = 'Amber' } elseif ($n.FullyEffective -gt 0 -and $n.NotAssessed -eq 0) { $light = 'Green' }
        $rows += [pscustomobject]@{
            Phase = $phase; Domain = [string]$d.Name; Servers = $held; Principles = $applies
            'Fully effective' = $n.FullyEffective; 'Partially effective' = $n.PartiallyEffective; 'Not effective' = $n.NotEffective; 'Not assessed' = $n.NotAssessed; 'Part rated' = $partRated; '%' = $shown
            'Actions rated' = ('{0} of {1}' -f $rated, $actions.Count); 'By the audit' = ($said -join ', ')
            Key = $key; Kind = [string]$d.Kind; Percent = $percent; Light = $light; Members = $mine; Counts = $n; ActionCounts = $byRating; Rated = $rated; RatedByAudit = $byAudit; InEvidence = $stated; Actions = $actions.Count }
    }
    $Assessment['Rollup'] = $rows
    return $rows
}

function Get-EssentialsActionRows {
    # One row per action and domain it applies to (one domain with -Domain): what it asks, where its principle stands,
    # the ISM controls behind it, the evidence - what the audit holds for the servers of that domain and, after
    # "toolkit:", what the toolkit itself puts in place - what the audit itself makes of it (the actions it rates),
    # the "fully effective" statements in evidence (Get-EssentialsInEvidence; their cell is green, the colour of what
    # is in place), and the rating in force - the assessor's with the evidence given and its reason, else the
    # audit's.  The row's colour is the rating's.
    # -Assessment: from Get-EssentialsAssessment where the caller holds it already.
    param([string[]]$Servers, [string]$Domain = '', [hashtable]$Assessment = $null)
    $m = Get-AsdEssentials
    if (-not $Assessment) { $Assessment = Get-EssentialsAssessment -Servers $Servers }
    $index = Get-EssentialsCheckIndex
    $rows = @()
    foreach ($d in $m.Domains) {
        $key = [string]$d.Key
        if ($Domain -and $key -ne $Domain) { continue }
        $totals = $Assessment.Totals[$key]
        foreach ($a in @($m.ActionsByDomain[$key])) {
            $k = '{0}|{1}' -f $key, [string]$a.Id
            $ev = Get-EssentialsEvidence -Action ([string]$a.Id) -Totals $totals -Index $index
            $e = $Assessment.Effective[$k]; $fd = $Assessment.Findings[$k]
            $p = $m.PrincipleById[[string]$a.Principle]
            $state = Get-EssentialsPrincipleState -Domain $key -Principle ([string]$a.Principle) -Assessment $Assessment
            $own = @(Get-EssentialsToolkitFacts -Action ([string]$a.Id) -Domain $key -Assessment $Assessment)
            $held = [string]$ev.Text
            if ($own.Count -gt 0) {
                $said = 'toolkit: ' + (@($own | ForEach-Object { [string]$_.Text }) -join '; ')
                if ($ev.Checks -eq 0) { $held = $said } else { $held = $held + '; ' + $said }
            }
            $stated = $null; if ($Assessment.InEvidence) { $stated = $Assessment.InEvidence[$k] }
            $cells = @{}; if ($stated) { $cells['In evidence'] = 'PaleGreen' }
            $rows += [pscustomobject]@{
                Domain = [string]$d.Name; Action = [string]$a.Id; Principle = ('{0} {1}' -f [string]$a.Principle, [string]$p.Name); 'Principle rating' = [string]$state.Text; 'What it asks' = [string]$a.Text
                'ISM controls' = (Get-EssentialsControlCell -Action ([string]$a.Id) -Index $index -Model $m)
                Evidence = $held; Audit = $(if ($fd) { [string]$fd.Text } else { '' }); 'In evidence' = $(if ($stated) { [string]$stated.Text } else { '' }); Rating = $script:EssentialsRatings[[string]$e.Rating]; 'Rated by' = [string]$e.By; Date = [string]$e.Date; 'Evidence given' = [string]$e.ReliedOn; Reason = [string]$e.Reason
                Light = $script:EssentialsRatingLights[[string]$e.Rating]; DomainKey = $key; RatingKey = [string]$e.Rating; Source = [string]$e.Source; Counts = $ev; Finding = $fd; InEvidence = $stated; Cells = $cells; Toolkit = $own }
        }
    }
    return $rows
}

# ---------------------------------------------------------------------
#  Pages and the report
# ---------------------------------------------------------------------
function Get-EssentialsControlNote {
    # A control as the pages name it: "ISM-2190 (where ISM-1902 stood)" for one that counts through the Successors table.
    param([string[]]$Controls, [string[]]$Replaces = @())
    $text = (@($Controls) -join ' ')
    if (@($Replaces).Count -gt 0) { $text += (' (where {0} stood)' -f (@($Replaces) -join ', ')) }
    return $text
}

function Get-EssentialsControlCell {
    # The ISM controls behind one action, for a cell: how many of the controls ASD's guide names for it a check here
    # cites, and the controls those checks cite - "2 of 11 cited: ISM-1409 ISM-1622".  A named control counts as
    # cited when a check that counts for the action cites it, or cites the control that stands where it stood (the
    # Successors table).  The guide names its controls as potential evidence sources, not as the controls required.
    # -Index: the check index (Get-EssentialsCheckIndex), -Model: the framework's tables (Get-AsdEssentials), where
    # the caller holds them already.  The cell of an action is kept with the index, for as long as the framework's
    # data stays the same: a grid asks for it once per domain.
    param([string]$Action, [hashtable]$Index = $null, [hashtable]$Model = $null)
    if (-not $Index) { $Index = Get-EssentialsCheckIndex }
    if (-not $Model) { $Model = Get-AsdEssentials }
    if (-not $Index.ContainsKey('Cells') -or -not [object]::ReferenceEquals($Index['CellsOf'], $Model)) { $Index['Cells'] = @{}; $Index['CellsOf'] = $Model }
    $cells = $Index['Cells']
    if ($cells.ContainsKey($Action)) { return [string]$cells[$Action] }
    $cell = Get-EssentialsControlText -Action $Action -Index $Index -Model $Model
    $cells[$Action] = $cell
    return $cell
}

function Get-EssentialsControlFacts {
    # The ISM controls behind one action: Named (the controls ASD's guide names for it, in the guide's order), Cited
    # (the controls the checks that count for the action cite) and Covered (how many of the named ones a check
    # cites - itself, or the control that stands where it stood: the Successors table).
    param([string]$Action, [hashtable]$Index, [hashtable]$Model)
    $a = $Model.ActionById[$Action]
    $named = New-Object System.Collections.Generic.List[string]
    if ($a) { foreach ($ctl in (@($a.Ism) + @($a.E8))) { if ($ctl -and -not $named.Contains([string]$ctl)) { $named.Add([string]$ctl) } } }
    $cited = New-Object System.Collections.Generic.List[string]; $stands = @{}
    foreach ($entry in @($Index.ByAction[$Action])) {
        if (-not $entry) { continue }
        foreach ($ctl in @($entry.Controls)) { if (-not $cited.Contains([string]$ctl)) { $cited.Add([string]$ctl) } }
        foreach ($old in @($entry.Replaces)) { $stands[[string]$old] = $true }
    }
    $covered = 0
    foreach ($ctl in $named.ToArray()) { if ($cited.Contains($ctl) -or $stands.ContainsKey($ctl)) { $covered++ } }
    return @{ Named = $named.ToArray(); Cited = $cited.ToArray(); Covered = $covered }
}

function Get-EssentialsControlText {
    # The text Get-EssentialsControlCell keeps: worked out from the framework's tables and the check index.
    param([string]$Action, [hashtable]$Index, [hashtable]$Model)
    $f = Get-EssentialsControlFacts -Action $Action -Index $Index -Model $Model
    $named = @($f.Named).Count
    if ($named -eq 0) { return '' }
    if (@($f.Cited).Count -eq 0) { return ('0 of {0} cited' -f $named) }
    return ('{0} of {1} cited: {2}' -f $f.Covered, $named, (@($f.Cited) -join ' '))
}

function Get-EssentialsActionHtml {
    # The page of one action: what ASD asks, the rating in force and what the audit itself makes of the action, the
    # checks that count for it with their results on the servers of the domain, ASD's indicators of good practice, and
    # the controls ASD's guide names.
    # -Domain: one domain's servers and rating; without it every domain the action applies to.
    param([string]$Action, [string]$Domain = '', [string[]]$Servers = @())
    $m = Get-AsdEssentials
    $a = $m.ActionById[$Action]
    if (-not $a) { return (New-DetailsHtml -Title $Action -Console 'Security' -Subtitle 'not an action of ASD Essentials') }
    $p = $m.PrincipleById[[string]$a.Principle]
    $as = Get-EssentialsAssessment -Servers $Servers
    $inDomain = $as.InDomain
    $keys = @(@($a.Domains) | Where-Object { -not $Domain -or $_ -eq $Domain })
    $facts = @(@('Action', [string]$a.Id), @('Principle', ('{0} {1}' -f [string]$p.Id, [string]$p.Name)), @('Applies to', ((@($a.Domains) | ForEach-Object { [string]$m.DomainByKey[[string]$_].Name }) -join ', ')), @('ASD Essentials', [string]$m.AsOf), @('ISM release', (Get-IsmRelease)))
    $sections = @(@{ Heading = 'What ASD asks'; Lines = @(('Principle: ' + [string]$p.Text), ('Action: ' + [string]$a.Text)) })
    $entries = (Get-EssentialsCheckIndex).ByAction[$Action]
    $map = Get-EssentialsEvidenceMap
    $byAudit = $map.Rated.ContainsKey($Action)
    $stating = @(@($entries) | Where-Object { $_ -and @($_.Fe).Count -gt 0 })
    # ---- the ratings ----
    $ratingRows = @(foreach ($k in $keys) {
        $e = $as.Effective[('{0}|{1}' -f $k, $Action)]; $fd = $as.Findings[('{0}|{1}' -f $k, $Action)]
        $said = ''; if ($fd) { $said = [string]$fd.Text }
        [pscustomobject]@{ Light = $script:EssentialsRatingLights[[string]$e.Rating]; Domain = [string]$m.DomainByKey[$k].Name; Rating = $script:EssentialsRatings[[string]$e.Rating]; 'Rated by' = [string]$e.By; Date = [string]$e.Date; 'Evidence given' = [string]$e.ReliedOn; Reason = [string]$e.Reason; 'The audit' = $said }
    })
    if ($byAudit) {
        $sections += @{ Heading = 'Rating'; Rows = $ratingRows; Columns = @('Domain', 'Rating', 'Rated by', 'Date', 'Evidence given', 'Reason', 'The audit'); NoWrap = @('Rating', 'Date'); Note = 'The rating in force is the one an assessor recorded - with the evidence given and its reason - else the audit''s own. The audit goes by ASD''s indicators of good practice below and never rates an action fully effective.' }
        $rests = @(foreach ($k in $keys) {
            $fd = $as.Findings[('{0}|{1}' -f $k, $Action)]; if (-not $fd) { continue }
            $name = [string]$m.DomainByKey[$k].Name
            if ([string]$fd.State -eq 'NoBasis') { ('{0}: nothing to go by - no result of its checks from an audited server of this domain.' -f $name) }
            elseif ([string]$fd.State -eq 'NoGap') { ('{0}: no gap found, and no rating - {1}' -f $name, [string]$fd.Why) }
            else { ('{0}: {1} - {2}' -f $name, $script:EssentialsRatings[[string]$fd.Rating], [string]$fd.Why) }
        })
        $rests += ('Left to the assessor: ' + [string]$map.Rated[$Action])
        $sections += @{ Heading = 'What the audit''s rating rests on'; Lines = $rests }
    }
    elseif ($entries) { $sections += @{ Heading = 'Rating'; Rows = $ratingRows; Columns = @('Domain', 'Rating', 'Rated by', 'Date', 'Evidence given', 'Reason'); NoWrap = @('Rating', 'Date'); Note = 'Recorded by the assessor, with the evidence given and its reason. The audit does not rate this action: its checks read too little of what the action asks.' } }
    else { $sections += @{ Heading = 'Rating'; Rows = $ratingRows; Columns = @('Domain', 'Rating', 'Rated by', 'Date', 'Evidence given', 'Reason'); NoWrap = @('Rating', 'Date'); Note = 'Recorded by the assessor, with the evidence given and its reason.' } }
    # ---- the "fully effective" statements the checks speak to, and where they are in evidence ----
    if ($stating.Count -gt 0) {
        $lines = @(foreach ($fe in @($stating | ForEach-Object { $_.Fe } | Sort-Object -Unique)) { ('The checks speak to FE-{0}: {1}' -f $fe, [string]@($a.FE)[$fe - 1]) })
        foreach ($k in $keys) {
            $stated = $as.InEvidence[('{0}|{1}' -f $k, $Action)]
            $name = [string]$m.DomainByKey[$k].Name
            if ($stated) { $lines += ('{0}: {1} in evidence. {2}' -f $name, (@($stated.Statements) -join ', '), [string]$stated.Rests) }
            else { $lines += ('{0}: not in evidence - a result of the checks is short, was not read or not judged, or no server of the domain is audited.' -f $name) }
        }
        $lines += 'A statement in evidence is evidence for whoever rates the action, and never a rating: the other statements of "fully effective" are the assessor''s to establish.'
        $sections += @{ Heading = 'Statements of "fully effective" in evidence'; Lines = $lines }
    }
    # ---- the evidence: one table per domain shown ----
    if (-not $entries) { $sections += @{ Heading = 'Evidence from the servers'; Lines = @('No check of the toolkit counts for this action: its evidence lives outside the servers.') } }
    else {
        $viaSuccessor = @(@($entries) | Where-Object { @($_.Replaces).Count -gt 0 })
        $amber = Get-EssentialsAmberWord -Action $Action
        $amberColumn = ''; if ($amber) { $amberColumn = $amber.Substring(0, 1).ToUpper() + $amber.Substring(1) }
        foreach ($k in $keys) {
            $mine = @(@($inDomain[$k]) | Where-Object { Test-SecurityCollected -Server $_ })
            $rowsById = @{}
            foreach ($s in $mine) { foreach ($r in @(Get-SecurityRows -Server $s)) { $id = [string]$r.Id; if (-not $rowsById.ContainsKey($id)) { $rowsById[$id] = New-Object System.Collections.Generic.List[object] }; $rowsById[$id].Add($r) } }
            $table = @(foreach ($entry in @($entries)) {
                $chk = $entry.Check
                $n = New-EssentialsCounts; $bad = @()
                $list = $rowsById[[string]$chk.Id]
                if ($list) {
                    foreach ($r in $list.ToArray()) {
                        $class = Get-ComplianceClass -Row $r
                        if ($class -eq 'Excluded') { if ([string]$r.Verdict -ne 'NotAssessable') { continue }; $class = Get-EssentialsUnjudgedClass -Check $chk }
                        if ($class -eq 'NonCompliant' -and $entry.Amber -and [string]$r.Verdict -eq 'Warn') { $class = 'Within' }
                        $n[$class]++
                        if ($class -eq 'NonCompliant') { $bad += [string]$r.Server }
                    }
                }
                $names = (@($bad | Select-Object -First 10) -join ', '); if ($bad.Count -gt 10) { $names += (' and {0} more' -f ($bad.Count - 10)) }
                $light = 'Grey'; if ($n.NonCompliant -gt 0) { $light = 'Amber' } elseif (($n.Compliant + $n.Accepted) -gt 0) { $light = 'Green' }
                $says = @(); if ($entry.Pe -gt 0) { if ($entry.Ne -gt 0) { $says += ('NE-{0}' -f $entry.Ne) }; $says += ('PE-{0}' -f $entry.Pe) }
                foreach ($fe in @($entry.Fe)) { $says += ('FE-{0}' -f $fe) }
                $row = [ordered]@{ Light = $light; Check = [string]$chk.Id; Title = [string]$chk.Title; ISM = (Get-EssentialsControlNote -Controls $entry.Controls -Replaces $entry.Replaces); 'What it shows' = [string]$entry.Shows; 'Speaks to' = ($says -join ', '); Met = $n.Compliant }
                if ($amberColumn) { $row[$amberColumn] = $n.Within }
                $row['Not met'] = $n.NonCompliant; $row['By tailoring'] = $n.Accepted; $row['Not read'] = $n.NotRead; $row['Not judged'] = $n.NotJudged; $row['Servers not met'] = $names
                [pscustomobject]$row
            })
            $dom = $m.DomainByKey[$k]
            $note = ('{0} of {1} server(s) audited.' -f $mine.Count, @($inDomain[$k]).Count)
            if ([string]$dom.Kind -eq 'Capability') { $note = ('This domain applies across the others: every server counts. {0} of {1} audited.' -f $mine.Count, @($inDomain[$k]).Count) }
            elseif ($script:EssentialsServerDomains -notcontains $k) { $note = 'The toolkit manages servers: it holds no evidence for this domain.' }
            elseif (@($inDomain[$k]).Count -eq 0) { $note = 'No server is in this domain (the Security profile page says where each server belongs).' }
            $columns = @('Check', 'Title', 'ISM', 'What it shows')
            if ($byAudit -or $stating.Count -gt 0) { $columns += 'Speaks to' }
            $columns += 'Met'
            if ($amberColumn) { $columns += $amberColumn }
            $columns += @('Not met', 'By tailoring', 'Not read', 'Not judged', 'Servers not met')
            $sections += @{ Heading = ('Evidence from the servers - {0}' -f [string]$dom.Name); Rows = $table; Columns = $columns; NoWrap = @('Check'); Note = $note }
        }
        $say = @('A check counts for this action because ASD''s evidence guide names a control it cites as a potential evidence source, and what the check reads says something about the action.',
            'Not read: the value could not be read on the server. Not judged: the server was read, and the check had nothing to judge it by - for a patch check, no reference update for the server''s build.')
        if ($byAudit) { $say += 'Speaks to: the indicator of good practice a result of the check bears on. A check without one is evidence only and plays no part in the audit''s rating.' }
        elseif ($stating.Count -gt 0) { $say += 'Speaks to: the indicator of good practice a result of the check bears on.' }
        if ($stating.Count -gt 0) { $say += 'FE: a statement of "fully effective" that says what the check reads. Where every result of the checks that speak to it is met on the audited servers of the domain, the statement is in evidence - for the assessor to rate by, and no rating itself.' }
        if ($amber) { $say += ('{0}: the update is not installed yet and its timeframe has not run out. It is not a gap, and counts with the results that are met.' -f $amberColumn) }
        if ($viaSuccessor.Count -gt 0) {
            foreach ($ctl in @($viaSuccessor | ForEach-Object { $_.Controls } | Select-Object -Unique)) { $suc = $map.Successor[[string]$ctl]; if ($suc) { $say += ('{0} stands where {1} stood, which the ISM has since rescinded and the guide still names: {2} This pairing is the toolkit''s reading.' -f [string]$ctl, [string]$suc.Replaces, [string]$suc.Why) } }
        }
        $sections += @{ Heading = 'How the evidence is chosen'; Lines = $say }
    }
    # ---- what the toolkit itself puts in place ----
    $ownRows = @(foreach ($k in $keys) {
        foreach ($own in @(Get-EssentialsToolkitFacts -Action $Action -Domain $k -Assessment $as)) {
            [pscustomobject]@{ Light = 'Grey'; Domain = [string]$m.DomainByKey[$k].Name; 'What the toolkit does' = [string]$own.Does; 'On record now' = [string]$own.Text; 'What it leaves open' = [string]$own.Not }
        }
    })
    if ($ownRows.Count -gt 0) {
        $ownColumns = @('What the toolkit does', 'On record now', 'What it leaves open')
        if ($keys.Count -gt 1) { $ownColumns = @('Domain') + $ownColumns }
        $sections += @{ Heading = 'The toolkit itself'; Rows = $ownRows; Columns = $ownColumns; Note = 'What using the toolkit puts in place for this action, and the record it holds now. It is evidence for whoever rates the action: no ISM control stands behind it, and the audit''s own rating does not count it.' }
    }
    # ---- ASD's indicators of good practice ----
    $groups = @()
    foreach ($pair in @(@('NE', 'Not effective'), @('PE', 'Partially effective'), @('FE', 'Fully effective'))) {
        $i = 0
        $lines = @(foreach ($st in @($a.($pair[0]))) { $i++; ('{0}-{1}: {2}' -f $pair[0], $i, [string]$st) })
        if ($lines.Count -gt 0) { $groups += @{ Heading = $pair[1]; Lines = $lines } }
    }
    $sections += @{ Heading = 'Indicators of good practice (ASD)'; Groups = $groups }
    # ---- the controls ASD's guide names ----
    $cat = Get-IsmCatalogue; $levels = Get-EssentialEightLevels
    $citedBy = @{}
    foreach ($chk in @(Get-Checks -Console 'Security')) { foreach ($ctl in @($chk.Ism)) { if (-not $citedBy.ContainsKey([string]$ctl)) { $citedBy[[string]$ctl] = @() }; $citedBy[[string]$ctl] = @($citedBy[[string]$ctl]) + [string]$chk.Id } }
    $sources = @(foreach ($pair in @(@('ISM', @($a.Ism)), @('Essential Eight', @($a.E8)))) {
        foreach ($ctl in @($pair[1])) {
            $entry = $cat[[string]$ctl]
            $text = ''; $state = 'in the ISM'
            if ($entry) { $text = [string]$entry.Text } else { $state = 'rescinded'; if ($levels.ContainsKey([string]$ctl)) { $text = [string]$levels[[string]$ctl].Text } }
            [pscustomobject]@{ Light = 'Grey'; Control = [string]$ctl; 'Named as' = $pair[0]; ('ISM of ' + (Get-IsmRelease)) = $state; Text = $text; 'Cited by' = $(if ($citedBy.ContainsKey([string]$ctl)) { @($citedBy[[string]$ctl]) -join ', ' } else { '' }) }
        }
    })
    $sections += @{ Heading = 'Potential evidence sources named by ASD'; Rows = $sources; Columns = @('Control', 'Named as', ('ISM of ' + (Get-IsmRelease)), 'Text', 'Cited by'); NoWrap = @('Control'); Note = ('From ASD''s Assessment evidence guide for enterprise IT ({0}), written against the ISM {1}. The guide: "The list is not intended to define the controls required to meet the intent of the actions."' -f [string]$m.AsOf, [string]$m.IsmVersion) }
    $subtitle = 'one action of ASD Essentials: what it asks, its rating, and the evidence the audit holds'
    return (New-DetailsHtml -Title ('{0}  {1}' -f [string]$a.Id, [string]$p.Name) -Subtitle $subtitle -Console 'Security' -Facts $facts -Sections $sections)
}

function New-EssentialsChart {
    # The roll-up as a picture, the size of a compliance chart: a line per domain with its percentage, and under it
    # two bars - the domain's principles by rating and, thinner, its actions by rating.  ASD's percentage counts the
    # principles; an action rated partially effective shows in the lower bar from the day it is rated, and in the
    # upper one once every action of its principle is rated.  A domain with nothing assessed is grey and "N/A".
    param([object[]]$Rollup, [int]$Size = 230, [string]$Title = 'ASD Essentials', [string]$Subtitle = 'principles (upper bar) and actions, by rating')
    $sc = $Size / 230.0
    $w = $Size + [int](20 * $sc); $h = $Size + [int](112 * $sc)
    $bmp = New-Object System.Drawing.Bitmap($w, $h)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        $g.Clear([System.Drawing.Color]::White)
        $centre = New-Object System.Drawing.StringFormat; $centre.Alignment = 'Center'; $centre.LineAlignment = 'Center'
        $right = New-Object System.Drawing.StringFormat; $right.Alignment = 'Far'
        $titleFont = New-Object System.Drawing.Font('Segoe UI', [single]([math]::Max(7, 10.5 * $sc)), [System.Drawing.FontStyle]::Bold)
        $small = New-Object System.Drawing.Font('Segoe UI', [single]([math]::Max(6, 7.7 * $sc)))
        $bold = New-Object System.Drawing.Font('Segoe UI', [single]([math]::Max(6, 7.7 * $sc)), [System.Drawing.FontStyle]::Bold)
        $dark = [System.Drawing.Brushes]::Black; $grey = [System.Drawing.Brushes]::DimGray
        $empty = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Gainsboro)
        $paint = @{}
        foreach ($k in @($script:EssentialsRatingColours.Keys)) { $paint[$k] = New-Object System.Drawing.SolidBrush([System.Drawing.ColorTranslator]::FromHtml($script:EssentialsRatingColours[$k])) }
        $g.DrawString($Title, $titleFont, $dark, (New-Object System.Drawing.RectangleF(0, [single](2 * $sc), $w, [single](22 * $sc))), $centre)
        if ($Subtitle) { $g.DrawString($Subtitle, $small, $grey, (New-Object System.Drawing.RectangleF(0, [single](22 * $sc), $w, [single](16 * $sc))), $centre) }
        $left = [single](12 * $sc); $barWidth = [single]($w - 24 * $sc)
        # one bar: the counts by rating as segments of its width, in the order of the ratings.  A white gap of a pixel
        # between two segments, so two colours side by side never run together
        $bar = {
            param($Counts, [int]$Sum, [single]$Top, [single]$Thick)
            if ($Sum -le 0 -or -not $Counts) { $g.FillRectangle($empty, $left, $Top, $barWidth, $Thick); return }
            $x = $left
            foreach ($k in @($script:EssentialsRatingColours.Keys)) {
                $n = [int]$Counts[$k]
                if ($n -le 0) { continue }
                $seg = [single]($barWidth * $n / $Sum)
                $g.FillRectangle($paint[$k], $x, $Top, [single][math]::Max(1, $seg - 1 * $sc), $Thick)
                $x += $seg
            }
        }
        $y = [single](44 * $sc)
        foreach ($row in @($Rollup)) {
            $g.DrawString([string]$row.Domain, $small, $dark, $left, $y)
            $g.DrawString([string]$row.'%', $bold, $dark, (New-Object System.Drawing.RectangleF($left, $y, $barWidth, [single](14 * $sc))), $right)
            & $bar $row.Counts ([int]$row.Principles) ([single]($y + 15 * $sc)) ([single](8 * $sc))
            $byAction = $null; $of = 0
            if ($row.PSObject.Properties['ActionCounts']) { $byAction = $row.ActionCounts; $of = [int]$row.Actions }
            & $bar $byAction $of ([single]($y + 25 * $sc)) ([single](4 * $sc))
            $y += [single](32 * $sc)
        }
        # the legend: two to a line
        $y += [single](2 * $sc); $col = 0
        foreach ($k in @($script:EssentialsRatingColours.Keys)) {
            $lx = [single]($left + $col * ($barWidth / 2))
            $g.FillRectangle($paint[$k], $lx, [single]($y + 3 * $sc), [single](10 * $sc), [single](10 * $sc))
            $g.DrawString([string]$script:EssentialsRatings[$k], $small, $dark, [single]($lx + 14 * $sc), $y)
            $col++
            if ($col -ge 2) { $col = 0; $y += [single](16 * $sc) }
        }
    } finally {
        foreach ($o in @($titleFont, $small, $bold, $centre, $right, $empty) + @($paint.Values)) { if ($o) { $o.Dispose() } }
        $g.Dispose()
    }
    return $bmp
}

function Get-EssentialsSummaryRows {
    # The roll-up in the columns of ASD's summary table, for a report.
    param([object[]]$Rollup)
    return @(foreach ($r in @($Rollup)) {
        [pscustomobject]@{ Light = $r.Light; 'Priority phase' = $r.Phase; Domain = $r.Domain; Servers = $r.Servers; 'Fully effective' = $r.'Fully effective'; 'Partially effective' = $r.'Partially effective'; 'Not effective' = $r.'Not effective'; '%' = $r.'%'; 'Not assessed' = $r.'Not assessed'; 'Part rated' = $r.'Part rated'; 'Actions rated' = $r.'Actions rated'; 'By the audit' = $r.'By the audit' }
    })
}

function Get-EssentialsMethodLines {
    # How the figures of the ASD Essentials view come about, for the reports.
    $m = Get-AsdEssentials
    $byAudit = @((Get-EssentialsEvidenceMap).Rated.Keys).Count
    return @(
        ('The framework is ASD Essentials for enterprise IT ({0}): {1} principles, {2} actions, eight domains.' -f [string]$m.AsOf, @($m.Principles).Count, @($m.Actions).Count),
        'Every action is rated in every domain it applies to: not assessed, not effective, partially effective or fully effective.',
        ('The audit rates {0} actions by itself - those whose checks read what the action is about - by ASD''s indicators of good practice. An indicator of "not effective" is taken to apply when results of its checks are short and none is met on the audited servers of the domain; an indicator of "partially effective" when a result of its checks is short and no indicator of "not effective" accounts for it. A result accepted by tailoring counts as met, and so does an update that is still inside its timeframe.' -f $byAudit),
        'The audit never rates an action fully effective: its checks read part of what an action asks, and the rest is left to the assessor. Where nothing is short the audit gives no rating and says "no gap found".',
        'Some of ASD''s statements of "fully effective" say what a check reads. Such a statement is shown as in evidence for a domain - FE-1 is the first of the action''s statements - when every result of the checks that speak to it is met on the audited servers of the domain. It is evidence for the assessor and no rating: the action''s other statements are the assessor''s to establish.',
        'An assessor can rate any action. The evidence given for the rating is kept with it, its reason - for a rating below fully effective, the gaps found - the name and the date. A rating of not effective can rest on there being no evidence. A rating an assessor recorded stands in place of the audit''s.',
        'A principle takes the lowest rating among its actions in the domain. One action rated not effective makes the principle not effective; otherwise a principle with an action not yet assessed is not assessed.',
        'An action rated partially effective therefore shows in its principle only once every action of the principle is rated. Until then the principle counts as not assessed; "part rated" says how many such principles a domain has, and the action''s own rating is in the list of actions.',
        'A domain''s percentage is the sum of its principles'' scores - not effective 0, partially effective 0.5, fully effective 1 - divided by the number of principles that apply to the domain, rounded down. It is N/A while no principle of the domain is assessed.',
        'Not assessed is not a finding: it says the action has not been assessed yet, or that there was too little to judge it by.',
        'Evidence is what the security audit read on the servers of the domain, for the checks that count for the action: ASD''s evidence guide names a control the check cites as a potential evidence source. Results from servers do not by themselves show that an action is effective across a domain.',
        'The pairing of ISM controls with actions is that of ASD''s Assessment evidence guide, which says of its list: "The list is not intended to define the controls required to meet the intent of the actions." For each action the report names the checks that count for it and the controls they cite.',
        'Where using the toolkit itself puts something in place for an action - a record of the hosts found, of the changes made, of the update files verified - the action says so after "toolkit:". It is evidence for whoever rates the action: no ISM control stands behind it, and the audit''s own rating does not count it.',
        'A server is placed in a domain by what the audit shows of it - a domain controller is an identity service, an internet-facing server a boundary service - and in Business systems where nothing places it elsewhere. An entry for the group adds to that; an entry for the server stands in place of it. Both are set on the Security profile page.',
        'The two capability domains - Governance and culture, Visibility and response - apply across the others, so every server counts for them. User devices holds workstations, which the toolkit does not manage: its actions can be rated, without evidence from here.')
}

function Get-EssentialsReportHtml {
    # The assessment report: the summary ASD asks for (by priority phase and domain), then the detail - every domain
    # with its principles and actions, the ratings in force with the evidence given and their reasons, what
    # the audit itself found, and the evidence it holds.
    param([string[]]$Servers, [string]$Scope = 'all groups')
    $Servers = @(Get-UniqueNames @($Servers))
    $m = Get-AsdEssentials
    $as = Get-EssentialsAssessment -Servers $Servers
    $rollup = @(Get-EssentialsRollup -Assessment $as)
    $actionRows = @(Get-EssentialsActionRows -Assessment $as)
    $index = $as.Index
    $inDomain = $as.InDomain
    $audited = @($Servers | Where-Object { Test-SecurityCollected -Server $_ })
    $dates = @($index.Values | ForEach-Object { [string]$_.date } | Where-Object { $_ } | Sort-Object)
    $when = ''; if ($dates.Count -gt 0) { $when = $dates[0]; if ($dates[-1] -ne $dates[0]) { $when = $dates[0] + ' to ' + $dates[-1] } }
    $rated = 0; $byAudit = 0; foreach ($r in $rollup) { $rated += [int]$r.Rated; $byAudit += [int]$r.RatedByAudit }
    $byAssessor = ('{0} action(s)' -f ($rated - $byAudit)); if ($when) { $byAssessor += (', {0}' -f $when) }
    $facts = @(@('Scope', $Scope), @('Servers', ('{0} ({1} audited, {2} in no technical domain)' -f $Servers.Count, $audited.Count, @($inDomain['None']).Count)), @('ASD Essentials', [string]$m.AsOf), @('ISM release', (Get-IsmRelease)), @('Rated by an assessor', $byAssessor), @('Rated by the audit', ('{0} action(s)' -f $byAudit)), @('Prepared by', (Get-OperatorIdentity)))
    $sections = @(@{ Heading = ''; Html = '<style>@page{size:A4 landscape}</style><div class="hint noprint">To keep or send this report as a PDF: Print (Ctrl+P) and choose Save as PDF or Microsoft Print to PDF - the pages are laid out for A4 landscape. The chart and the colours are part of the page; if they do not print, tick "Background graphics" in the print settings.</div>' })
    # ---- the summary view ----
    $bmp = New-EssentialsChart -Rollup $rollup -Size 520
    try { $chart = ConvertTo-ImageTag -Bitmap $bmp -Alt 'ASD Essentials: principles and actions by rating, per domain' -Width 280 } finally { $bmp.Dispose() }
    $sections += @{ Heading = 'Summary by priority phase and domain'; Keep = $true; Html = ('<div>' + $chart + '</div>') }
    $sections += @{ Heading = ''; Rows = (Get-EssentialsSummaryRows -Rollup $rollup); Columns = @('Priority phase', 'Domain', 'Servers', 'Fully effective', 'Partially effective', 'Not effective', '%', 'Not assessed', 'Part rated', 'Actions rated', 'By the audit'); NoWrap = @('Domain'); Note = 'The number of principles at each rating, per domain; in the picture the upper bar of a domain is its principles and the lower one its actions. Part rated: the principles counted as not assessed in which an action holds a rating - a principle takes a rating once every one of its actions is rated, or one is not effective. The priority phases are the order ASD recommends for the technical domains; they are not a rating. By the audit: what the audit itself found for the actions it rates, and for how many actions a statement of "fully effective" is in evidence.' }
    # ---- the detailed view: a domain at a time ----
    foreach ($r in $rollup) {
        $rows = @($actionRows | Where-Object { $_.DomainKey -eq $r.Key } | ForEach-Object {
            [pscustomobject]@{ Light = $_.Light; Principle = $_.Principle; 'Principle rating' = $_.'Principle rating'; Action = $_.Action; 'What it asks' = $_.'What it asks'; Rating = $_.Rating; 'Rated by' = $_.'Rated by'; Date = $_.Date; 'Evidence given' = $_.'Evidence given'; Reason = $_.Reason; Evidence = $_.Evidence; Audit = $_.Audit; 'In evidence' = $_.'In evidence' }
        })
        $note = ('{0} - {1}. {2} principle(s) apply: {3} fully effective, {4} partially effective, {5} not effective, {6} not assessed - {7}.' -f ([string]$m.DomainByKey[$r.Key].Text).TrimEnd('.'), $(if ($r.Phase -eq 'All') { 'every priority phase' } else { 'priority phase ' + $r.Phase }), $r.Principles, $r.'Fully effective', $r.'Partially effective', $r.'Not effective', $r.'Not assessed', $r.'%')
        $sections += @{ Heading = ('Domain: {0}' -f $r.Domain); Rows = $rows; Columns = @('Principle', 'Principle rating', 'Action', 'What it asks', 'Rating', 'Rated by', 'Date', 'Evidence given', 'Reason', 'Evidence', 'Audit', 'In evidence'); NoWrap = @('Action', 'Date'); Note = $note }
    }
    # ---- the actions the audit rates, and what it leaves to the assessor ----
    $map = Get-EssentialsEvidenceMap
    $left = @(foreach ($a in $m.Actions) { if ($map.Rated.ContainsKey([string]$a.Id)) { [pscustomobject]@{ Light = 'Grey'; Action = [string]$a.Id; 'What it asks' = [string]$a.Text; 'Left to the assessor' = [string]$map.Rated[[string]$a.Id] } } })
    $sections += @{ Heading = 'The actions the audit rates'; Rows = $left; Columns = @('Action', 'What it asks', 'Left to the assessor'); NoWrap = @('Action'); Note = 'For these actions the checks read what the action is about, and the audit gives a rating by ASD''s indicators: not effective or partially effective, never fully effective. Every other action is the assessor''s to rate.' }
    # ---- the "fully effective" statements the checks speak to, and where they are in evidence ----
    $byAction = (Get-EssentialsCheckIndex).ByAction
    $statedRows = @(foreach ($a in $m.Actions) {
        $checksOf = @{}; $controlsOf = @{}
        foreach ($entry in @($byAction[[string]$a.Id])) {
            if (-not $entry) { continue }
            foreach ($fe in @($entry.Fe)) {
                if (-not $checksOf.ContainsKey($fe)) { $checksOf[$fe] = 0; $controlsOf[$fe] = @() }
                $checksOf[$fe]++
                foreach ($ctl in @($entry.Controls)) { if (@($controlsOf[$fe]) -notcontains [string]$ctl) { $controlsOf[$fe] = @($controlsOf[$fe]) + [string]$ctl } }
            }
        }
        foreach ($fe in @($checksOf.Keys | Sort-Object)) {
            $where = @(foreach ($k in @($a.Domains)) { $stated = $as.InEvidence[('{0}|{1}' -f [string]$k, [string]$a.Id)]; if ($stated -and @($stated.Numbers) -contains $fe) { [string]$m.DomainByKey[[string]$k].Name } })
            [pscustomobject]@{ Light = 'Grey'; Action = [string]$a.Id; Statement = ('FE-{0}' -f $fe); 'In ASD''s words' = [string]@($a.FE)[$fe - 1]; Checks = $checksOf[$fe]; ISM = (@($controlsOf[$fe]) -join ' '); 'In evidence in' = $(if (@($where).Count -gt 0) { $where -join ', ' } else { 'none' }) }
        }
    })
    if ($statedRows.Count -gt 0) { $sections += @{ Heading = 'Statements of "fully effective" the checks speak to'; Rows = $statedRows; Columns = @('Action', 'Statement', 'In ASD''s words', 'Checks', 'ISM', 'In evidence in'); NoWrap = @('Action', 'Statement'); Note = 'A statement is in evidence for a domain when every result of the checks that speak to it is met on the audited servers of the domain. It is evidence for whoever rates the action: the audit never rates an action fully effective, and the action''s other statements are the assessor''s to establish. The checks are those of the controls named, in the next table.' } }
    # ---- the ISM controls behind the evidence ----
    $controlRows = @(foreach ($a in $m.Actions) {
        foreach ($entry in @($byAction[[string]$a.Id])) {
            if (-not $entry) { continue }
            [pscustomobject]@{ Light = 'Grey'; Action = [string]$a.Id; Check = [string]$entry.Check.Id; Title = [string]$entry.Check.Title; ISM = (Get-EssentialsControlNote -Controls $entry.Controls -Replaces $entry.Replaces); 'What it shows' = [string]$entry.Shows }
        }
    })
    $sections += @{ Heading = 'The ISM controls behind the evidence'; Rows = $controlRows; Columns = @('Action', 'Check', 'Title', 'ISM', 'What it shows'); NoWrap = @('Action', 'Check'); Note = ('A check counts for an action where ASD''s Assessment evidence guide ({0}) names a control the check cites as a potential evidence source, and what the check reads says something about the action. The guide: "The list is not intended to define the controls required to meet the intent of the actions." An action that is not in this table has no check here; every control the guide names for an action is on the action''s page in the toolkit.' -f [string]$m.AsOf) }
    # ---- what the toolkit itself puts in place ----
    $ownRows = @(foreach ($a in $m.Actions) {
        foreach ($own in @($map.Toolkit[[string]$a.Id])) {
            if (-not $own) { continue }
            $reading = Get-EssentialsToolkitFact -Fact ([string]$own.Fact) -Servers $Servers
            [pscustomobject]@{ Light = 'Grey'; Action = [string]$a.Id; 'What the toolkit does' = [string]$own.Does; 'On record now' = [string]$reading.Text; 'What it leaves open' = [string]$own.Not }
        }
    })
    if ($ownRows.Count -gt 0) { $sections += @{ Heading = 'What the toolkit itself puts in place'; Rows = $ownRows; Columns = @('Action', 'What the toolkit does', 'On record now', 'What it leaves open'); NoWrap = @('Action'); Note = 'Using the toolkit does part of what these actions ask, and it keeps records an assessor can read. On record now counts every server of the report. It is evidence for whoever rates the action: no ISM control stands behind it, and the audit''s own rating does not count it.' } }
    # ---- which server is in which domain ----
    $serverRows = @(foreach ($s in $Servers) {
        $info = Get-ServerDomainInfo -Name $s
        $held = @($info.Domains)
        [pscustomobject]@{ Light = $(if ([string]$info.By -eq 'not read') { 'Amber' } else { 'Grey' }); Server = $s; Groups = (@(foreach ($sg in @(Get-ServerGroups -Name $s)) { [string]$sg.Name }) -join ', '); Domains = $(if ($held.Count -gt 0) { (@($held | ForEach-Object { [string]$m.DomainByKey[$_].Name }) -join ', ') } else { 'in no technical domain' }); 'Placed by' = [string]$info.From; Audited = $(if ($audited -contains $s) { 'yes' } else { 'no' }) }
    })
    $sections += @{ Heading = 'Servers and their domains'; Rows = $serverRows; Columns = @('Server', 'Groups', 'Domains', 'Placed by', 'Audited'); Note = 'A server in more than one domain counts in each. A server in no technical domain counts only for the two capability domains.' }
    $sections += @{ Heading = 'How the figures are worked out'; Lines = (Get-EssentialsMethodLines) }
    return (New-DetailsHtml -Title 'ASD Essentials assessment' -Subtitle ('ASD Essentials for enterprise IT - ratings and evidence for {0}' -f $Scope) -Console 'Security' -Facts $facts -Sections $sections)
}

function Export-EssentialsReport {
    # Writes reports\Security-Essentials-<stamp>.html (one file: the chart is inside); returns Html and an empty Csv.
    param([string[]]$Servers, [string]$Scope = 'all groups')
    if (-not (Test-Path -LiteralPath $script:Config.ReportFolder)) { New-Item -ItemType Directory -Path $script:Config.ReportFolder -Force | Out-Null }
    $path = Join-Path $script:Config.ReportFolder ('Security-Essentials-{0}.html' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    [System.IO.File]::WriteAllText($path, (Get-EssentialsReportHtml -Servers $Servers -Scope $Scope), (New-Object System.Text.UTF8Encoding($true)))
    Write-PatchLog ("ASD Essentials assessment report written by {0}: {1}" -f (Get-OperatorIdentity), $path) 'OK'
    return [pscustomobject]@{ Html = $path; Csv = @() }
}

# ---------------------------------------------------------------------
#  The windows: rate an action, say where servers belong - and the box of
#  the Security profile page that lists the servers with their domains
# ---------------------------------------------------------------------
function Get-EssentialsLabelHeight {
    # The height a label of this width needs for its text, wrapped at words (-Most: no higher than that).  A label
    # keeps a margin of its own inside, so the text is measured a little narrower than the label is wide - and both
    # ways a label can draw its text, the taller of the two counting.
    param([string]$Text, $Font, [int]$Width, [int]$Most = 0)
    $high = [Math]::Max(18, [System.Windows.Forms.TextRenderer]::MeasureText($Text, $Font, (New-Object System.Drawing.Size(($Width - 8), 0)), [System.Windows.Forms.TextFormatFlags]::WordBreak).Height + 2)
    $g = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero)
    try { $high = [Math]::Max($high, [int][Math]::Ceiling($g.MeasureString($Text, $Font, ($Width - 8)).Height) + 2) } finally { $g.Dispose() }
    if ($Most -gt 0) { $high = [Math]::Min($Most, $high) }
    return $high
}

function Get-EssentialsIndicatorText {
    # ASD's indicators of good practice for one action as plain text, for the box of the rating window.
    param([string]$Action)
    $a = (Get-AsdEssentials).ActionById[$Action]
    if (-not $a) { return '' }
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($pair in @(@('NE', 'NOT EFFECTIVE'), @('PE', 'PARTIALLY EFFECTIVE'), @('FE', 'FULLY EFFECTIVE'))) {
        $list = @($a.($pair[0])); if ($list.Count -eq 0) { continue }
        if ($out.Count -gt 0) { $out.Add('') }
        $out.Add($pair[1])
        $i = 0
        foreach ($st in $list) { $i++; $out.Add(('  {0}-{1}: {2}' -f $pair[0], $i, [string]$st)) }
    }
    return ($out.ToArray() -join "`r`n")
}

function New-EssentialsRatingForm {
    # The rating window for one action in one domain: what ASD asks, the indicators of good practice, what is on
    # record (-Evidence) and - for an action the audit rates - what the audit itself found, then the rating, its
    # evidence and its reason.  With no rating recorded yet it opens on the audit's own, so OK confirms it under the
    # assessor's name.  OK takes the rating or shows what is missing (Get-EssentialsAnswerGap); Remove rating takes
    # a recorded one away.  -NothingOnRecord: "not effective" offers its reason (Set-EssentialsReasonOffer).
    # -InEvidence: the "fully effective" statements in evidence (Get-EssentialsInEvidence) - named on a line of
    # their own, and offered as the evidence of a partially or fully effective rating (Set-EssentialsEvidenceOffer).
    # Returns its state: Form, Rating (combo), ReliedOn (the Evidence box), Reason, By, Date, Boxes, Problem, Remove,
    # OK, Cancel, Result (Rating, ReliedOn, Reason, By, Date once OK took them, or Remove = $true).
    param([string]$Domain, [string]$Action, [string]$Evidence = '', $Finding = $null, [bool]$NothingOnRecord = $false, $InEvidence = $null)
    $m = Get-AsdEssentials
    $a = $m.ActionById[$Action]; $dom = $m.DomainByKey[$Domain]
    $current = (Get-EssentialsRatings)[('{0}|{1}' -f $Domain, $Action)]
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Rate an action'
    $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false; $dlg.ShowInTaskbar = $false
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $wide = 760
    $head = New-Object System.Windows.Forms.Label
    $head.Text = ('{0}  -  {1}' -f $Action, [string]$dom.Name); $head.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
    $head.Location = New-Object System.Drawing.Point(16, 14); $head.AutoSize = $true
    $ask = New-Object System.Windows.Forms.Label
    $ask.Text = [string]$a.Text; $ask.Location = New-Object System.Drawing.Point(16, 42)
    $ask.Size = New-Object System.Drawing.Size($wide, (Get-EssentialsLabelHeight -Text $ask.Text -Font $dlg.Font -Width $wide))
    $y = $ask.Bottom + 10
    $igp = New-Object System.Windows.Forms.TextBox
    $igp.Multiline = $true; $igp.ReadOnly = $true; $igp.ScrollBars = 'Vertical'; $igp.BackColor = 'White'; $igp.TabStop = $false
    $igp.Location = New-Object System.Drawing.Point(16, $y); $igp.Size = New-Object System.Drawing.Size($wide, $(if ($Finding) { 180 } else { 230 }))
    $igp.Text = Get-EssentialsIndicatorText -Action $Action
    $y = $igp.Bottom + 10
    $made = @()
    $evl = New-Object System.Windows.Forms.Label; $evl.Text = 'On record'; $evl.Location = New-Object System.Drawing.Point(16, ($y + 3)); $evl.AutoSize = $true
    $evt = New-Object System.Windows.Forms.Label; $evt.Text = $Evidence; $evt.Location = New-Object System.Drawing.Point(110, ($y + 3)); $evt.AutoEllipsis = $true
    $evt.Size = New-Object System.Drawing.Size(($wide - 94), (Get-EssentialsLabelHeight -Text $Evidence -Font $dlg.Font -Width ($wide - 94) -Most 36))
    $y = $evt.Bottom + 5
    $found = $null
    if ($Finding) {
        # what the audit itself makes of the action, and what of the action its checks cannot see; the statements it
        # names are in the box above and the counts on the On record line
        $said = 'Nothing to go by yet.'
        if ([string]$Finding.State -eq 'NoGap') { $said = ('No gap found, and no rating. Left to the assessor: {0}' -f [string]$Finding.Open) }
        elseif ([string]$Finding.State -eq 'Rated') { $said = ('{0}. Left to the assessor: {1}' -f [string]$Finding.Text, [string]$Finding.Open) }
        $fl = New-Object System.Windows.Forms.Label; $fl.Text = 'The audit'; $fl.Location = New-Object System.Drawing.Point(16, ($y + 3)); $fl.AutoSize = $true
        $found = New-Object System.Windows.Forms.Label; $found.Text = $said; $found.Location = New-Object System.Drawing.Point(110, ($y + 3))
        $found.Size = New-Object System.Drawing.Size(($wide - 94), (Get-EssentialsLabelHeight -Text $said -Font $dlg.Font -Width ($wide - 94) -Most 70))
        $found.AutoEllipsis = $true
        $made += @($fl, $found)
        $y = $found.Bottom + 8
    }
    $holds = ''
    if ($InEvidence) {
        $holds = ('Security audit of {0}: {1}' -f [string]$InEvidence.Date, [string]$InEvidence.Why)
        $il = New-Object System.Windows.Forms.Label; $il.Text = 'In evidence'; $il.Location = New-Object System.Drawing.Point(16, ($y + 3)); $il.AutoSize = $true
        $inPlace = New-Object System.Windows.Forms.Label; $inPlace.Text = [string]$InEvidence.Why; $inPlace.Location = New-Object System.Drawing.Point(110, ($y + 3))
        $inPlace.Size = New-Object System.Drawing.Size(($wide - 94), (Get-EssentialsLabelHeight -Text $inPlace.Text -Font $dlg.Font -Width ($wide - 94) -Most 54))
        $inPlace.AutoEllipsis = $true
        $made += @($il, $inPlace)
        $y = $inPlace.Bottom + 8
    }
    $rl = New-Object System.Windows.Forms.Label; $rl.Text = 'Rating'; $rl.Location = New-Object System.Drawing.Point(16, ($y + 3)); $rl.AutoSize = $true
    $rating = New-Object System.Windows.Forms.ComboBox; $rating.Location = New-Object System.Drawing.Point(110, $y); $rating.Width = 220; $rating.DropDownStyle = 'DropDownList'; $rating.TabIndex = 0
    foreach ($label in @($script:EssentialsRatings.Values)) { [void]$rating.Items.Add($label) }
    # a record opens as it is; with none, the audit's own rating with the audit as its evidence
    $start = 'NotAssessed'; $why = ''; $onWhat = ''
    if ($current) { $start = [string]$current.rating; $why = [string]$current.reason; $onWhat = [string]$current.reliedOn }
    elseif ($Finding -and $Finding.Rating) {
        $start = [string]$Finding.Rating; $why = ('Audit of {0}: {1}' -f [string]$Finding.Date, [string]$Finding.Why)
        $onWhat = ('Security audit of {0}' -f [string]$Finding.Date); if ($Evidence) { $onWhat += ': ' + $Evidence }
    }
    $rating.SelectedItem = $script:EssentialsRatings[$start]
    $y += 34
    $ol = New-Object System.Windows.Forms.Label; $ol.Text = 'Evidence'; $ol.Location = New-Object System.Drawing.Point(16, ($y + 3)); $ol.AutoSize = $true
    $basis = New-Object System.Windows.Forms.TextBox; $basis.Multiline = $true; $basis.ScrollBars = 'Vertical'; $basis.AcceptsReturn = $false; $basis.TabIndex = 1
    $basis.Location = New-Object System.Drawing.Point(110, $y); $basis.Size = New-Object System.Drawing.Size(($wide - 94), 52)
    $basis.Text = $onWhat
    $y += 60
    $tl = New-Object System.Windows.Forms.Label; $tl.Text = 'Reason'; $tl.Location = New-Object System.Drawing.Point(16, ($y + 3)); $tl.AutoSize = $true
    $reason = New-Object System.Windows.Forms.TextBox; $reason.Multiline = $true; $reason.ScrollBars = 'Vertical'; $reason.AcceptsReturn = $false; $reason.TabIndex = 2
    $reason.Location = New-Object System.Drawing.Point(110, $y); $reason.Size = New-Object System.Drawing.Size(($wide - 94), 52)
    $reason.Text = $why
    $y += 60
    if ($script:Gui -and $script:Gui['Tips']) {
        $script:Gui['Tips'].SetToolTip($basis, 'What was looked at: documents, systems, people')
        $script:Gui['Tips'].SetToolTip($reason, 'Below fully effective: the gaps found')
    }
    $bl = New-Object System.Windows.Forms.Label; $bl.Text = 'Rated by'; $bl.Location = New-Object System.Drawing.Point(16, ($y + 3)); $bl.AutoSize = $true
    $by = New-Object System.Windows.Forms.TextBox; $by.Location = New-Object System.Drawing.Point(110, $y); $by.Width = 300; $by.TabIndex = 3; $by.Text = Get-OperatorIdentity
    $dl = New-Object System.Windows.Forms.Label; $dl.Text = 'Date'; $dl.Location = New-Object System.Drawing.Point(440, ($y + 3)); $dl.AutoSize = $true
    $date = New-Object System.Windows.Forms.TextBox; $date.Location = New-Object System.Drawing.Point(486, $y); $date.Width = 110; $date.TabIndex = 4; $date.Text = Get-Date -Format 'yyyy-MM-dd'
    $y += 32
    $problem = New-Object System.Windows.Forms.Label
    $problem.Location = New-Object System.Drawing.Point(16, $y); $problem.Size = New-Object System.Drawing.Size($wide, 18); $problem.ForeColor = 'Firebrick'
    $dlg.ClientSize = New-Object System.Drawing.Size(($wide + 32), ($y + 26 + 44))
    $dlg.Controls.AddRange([System.Windows.Forms.Control[]](@($head, $ask, $igp, $evl, $evt) + $made + @($rl, $rating, $ol, $basis, $tl, $reason, $bl, $by, $dl, $date, $problem)))
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'Remove rating'; Width = 120; Tip = 'The recorded rating goes; the audit''s own shows again' }, @{ Text = 'OK'; Width = 90; Colour = 'LightGreen' }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $bar.Buttons[0].Enabled = [bool]$current
    $dlg.CancelButton = $bar.Buttons[2]
    $state = @{ Form = $dlg; Domain = $Domain; Action = $Action; Indicators = $igp; Found = $found; Rating = $rating; ReliedOn = $basis; Reason = $reason; By = $by; Date = $date; Problem = $problem; Remove = $bar.Buttons[0]; OK = $bar.Buttons[1]; Cancel = $bar.Buttons[2]; Result = $null
        NothingOnRecord = $NothingOnRecord; Offer = $holds; Offered = ''; Boxes = @{ Rating = $rating; Evidence = $basis; Reason = $reason; By = $by; Date = $date } }
    $dlg.Tag = $state
    $offer = {
        $st = $this.FindForm().Tag
        if ($st) { Set-EssentialsReasonOffer -Rating (Get-EssentialsRatingKey -Label ([string]$st.Rating.SelectedItem)) -EvidenceBox $st.ReliedOn -ReasonBox $st.Reason -NothingOnRecord ([bool]$st.NothingOnRecord) }
    }
    # another rating asks for other boxes: what the last one lacked is no longer shown
    $rating.Add_SelectedIndexChanged({ $st = $this.FindForm().Tag; if ($st) { Set-EssentialsAnswerGap -Gap $null -Problem $st.Problem -Boxes $st.Boxes } })
    # the evidence is offered as a rating is picked, ahead of the reason: evidence in the box takes an offered reason back
    $rating.Add_SelectedIndexChanged({
        $st = $this.FindForm().Tag
        if ($st) { $st.Offered = Set-EssentialsEvidenceOffer -Rating (Get-EssentialsRatingKey -Label ([string]$st.Rating.SelectedItem)) -EvidenceBox $st.ReliedOn -Offer ([string]$st.Offer) -Last ([string]$st.Offered) }
    })
    $rating.Add_SelectedIndexChanged($offer); $basis.Add_TextChanged($offer)
    foreach ($ctl in @($basis, $reason, $by, $date)) { $ctl.Add_TextChanged({ Reset-EssentialsAnswerBox -Box $this }) }
    $bar.Buttons[0].Add_Click({
        $st = $this.FindForm().Tag
        $st.Result = @{ Remove = $true }
        $st.Form.DialogResult = [System.Windows.Forms.DialogResult]::OK
    })
    $bar.Buttons[1].Add_Click({
        $st = $this.FindForm().Tag
        $key = Get-EssentialsRatingKey -Label ([string]$st.Rating.SelectedItem)
        $why = ([string]$st.Reason.Text).Trim(); $who = ([string]$st.By.Text).Trim(); $day = ([string]$st.Date.Text).Trim(); $onWhat = ([string]$st.ReliedOn.Text).Trim()
        $gap = Get-EssentialsAnswerGap -Rating $key -ReliedOn $onWhat -Reason $why -By $who -Date $day
        Set-EssentialsAnswerGap -Gap $gap -Problem $st.Problem -Boxes $st.Boxes
        if ($gap) { return }
        $st.Result = @{ Rating = $key; ReliedOn = $onWhat; Reason = $why; By = $who; Date = $day }
        $st.Form.DialogResult = [System.Windows.Forms.DialogResult]::OK
    })
    return $state
}

function Show-EssentialsRatingDialog {
    # The rating window in front of the main window.  Returns @{ Rating; ReliedOn; Reason; By; Date } or
    # @{ Remove = $true }, or $null when it was closed without either.
    param([string]$Domain, [string]$Action, [string]$Evidence = '', $Finding = $null, [bool]$NothingOnRecord = $false, $InEvidence = $null)
    $st = New-EssentialsRatingForm -Domain $Domain -Action $Action -Evidence $Evidence -Finding $Finding -NothingOnRecord $NothingOnRecord -InEvidence $InEvidence
    try {
        if ($st.Form.ShowDialog($script:Gui['Form']) -ne 'OK') { return $null }
        return $st.Result
    } finally { $st.Form.Dispose() }
}

# ---------------------------------------------------------------------
#  The survey: the actions an assessor rates, one question after another
# ---------------------------------------------------------------------
function Get-EssentialsSurveyItems {
    # The questions of the survey, in ASD's order: one per action with a domain that has no rating in force, or
    # that holds an answer an assessor recorded - in an earlier run of the survey, or with Rate action....  A domain
    # the audit alone rates is in neither list: the survey never writes to it.
    # A question: Action, Principle, Text, Domains (every domain the action applies to, in ASD's order), Open (those
    # with no rating in force when the survey began), Recorded (those with an assessor's answer then), Ask (the open
    # and the recorded ones the survey asks about: all of them, or -Domain alone), Answers (domain -> the answer on
    # record: Rating, ReliedOn, Reason, By, Date - kept up as the run records) and Done (domain -> the answer
    # recorded in this run).
    # -Assessment: from Get-EssentialsAssessment.  -Domain: the survey of one domain.
    param([hashtable]$Assessment, [string]$Domain = '')
    $m = $Assessment['Model']; if (-not $m) { $m = Get-AsdEssentials }
    $order = @($m.Domains | ForEach-Object { [string]$_.Key })
    $items = New-Object System.Collections.Generic.List[object]
    foreach ($a in $m.Actions) {
        $all = @(); $open = @(); $recorded = @(); $ask = @(); $answers = @{}
        foreach ($k in $order) {
            if (@($a.Domains) -notcontains $k) { continue }
            $all += $k
            $e = $Assessment.Effective[('{0}|{1}' -f $k, [string]$a.Id)]
            if (-not $e -or [string]$e.Rating -eq 'NotAssessed') { $open += $k }
            elseif ([string]$e.Source -eq 'assessor') {
                $recorded += $k
                $answers[$k] = @{ Rating = [string]$e.Rating; ReliedOn = [string]$e.ReliedOn; Reason = [string]$e.Reason; By = [string]$e.By; Date = [string]$e.Date }
            }
            else { continue }
            if (-not $Domain -or $k -eq $Domain) { $ask += $k }
        }
        if ($ask.Count -eq 0) { continue }
        $p = $m.PrincipleById[[string]$a.Principle]
        $items.Add(@{ Action = [string]$a.Id; Principle = ('{0} {1}' -f [string]$a.Principle, [string]$p.Name); Text = [string]$a.Text; Domains = $all; Open = $open; Recorded = $recorded; Ask = $ask; Answers = $answers; Done = @{} })
    }
    return $items.ToArray()
}

function Get-EssentialsSurveyOpen {
    # The domains a question asks about that hold no answer yet.
    param($Item)
    return @(@($Item.Ask) | Where-Object { -not $Item.Answers.ContainsKey([string]$_) })
}

function Get-EssentialsSurveyTitle {
    # A question as the list at the head of the survey names it: the action and its principle, and how far it is
    # answered - nothing while no domain it asks about holds an answer.
    param($Item)
    $said = ('{0}  -  {1}' -f [string]$Item.Action, [string]$Item.Principle)
    $all = @($Item.Ask).Count; $left = @(Get-EssentialsSurveyOpen -Item $Item).Count
    if ($left -eq 0) { return ($said + '   (answered)') }
    if ($left -lt $all) { return ($said + ('   (answered for {0} of {1} domains)' -f ($all - $left), $all)) }
    return $said
}

function Get-EssentialsSurveyExamples {
    # ASD's indicators of good practice for one rating of one action, as the lines of a box: what an assessor would
    # expect to see at that rating.
    param([string]$Action, [string]$Rating)
    $a = (Get-AsdEssentials).ActionById[$Action]
    if (-not $a) { return '' }
    $list = @()
    if ($Rating -eq 'FullyEffective') { $list = @($a.FE) } elseif ($Rating -eq 'PartiallyEffective') { $list = @($a.PE) } elseif ($Rating -eq 'NotEffective') { $list = @($a.NE) }
    return ((@($list | Where-Object { $_ } | ForEach-Object { '- ' + [string]$_ })) -join "`r`n")
}

function Get-EssentialsSurveyNotes {
    # The lines under a question: the ISM controls ASD's guide names for the action as potential evidence sources,
    # the controls the checks here cite for it, and - for an action the audit rates - what the audit leaves to the
    # assessor.
    param([string]$Action)
    $f = Get-EssentialsControlFacts -Action $Action -Index (Get-EssentialsCheckIndex) -Model (Get-AsdEssentials)
    $named = @($f.Named).Count
    $lines = @()
    if ($named -gt 0) { $lines += 'Potential evidence sources ASD names (ISM controls): ' + (@($f.Named) -join ' ') }
    if (@($f.Cited).Count -gt 0) {
        $said = 'Cited by the checks here: ' + (@($f.Cited) -join ' ')
        if ($named -gt 0) { $said += (' ({0} of the {1} named)' -f $f.Covered, $named) }
        $lines += $said
    }
    $leftOpen = (Get-EssentialsEvidenceMap).Rated[$Action]
    if ($leftOpen) { $lines += 'The audit rates this action; left to the assessor: ' + [string]$leftOpen }
    return $lines
}

function Get-EssentialsSurveyTargets {
    # The domains the answer on the page goes to.  One domain at a time: the domain picked.  With "Same answer for
    # every domain": every domain of the action that holds no answer, and - where the domain shown holds one - every
    # domain that holds the same answer (rating, evidence, reason).  An answer that differs from the one shown is so
    # never written over unseen, and a domain the audit alone rates is never among them.
    param([hashtable]$State)
    $item = $State.Items[$State.Index]
    $at = [int]$State.For.SelectedIndex
    if ($at -lt 0 -or $at -ge @($State.ForKeys).Count) { return @() }
    $shown = [string]@($State.ForKeys)[$at]
    if (-not $State.Same.Checked) { return @($shown) }
    $mine = $item.Answers[$shown]
    return @(foreach ($k in @($item.Domains)) {
        if (@($item.Open) -notcontains $k -and @($item.Recorded) -notcontains $k) { continue }
        $held = $item.Answers[$k]
        if (-not $held) { $k }
        elseif ($mine -and [string]$held.Rating -eq [string]$mine.Rating -and [string]$held.ReliedOn -eq [string]$mine.ReliedOn -and [string]$held.Reason -eq [string]$mine.Reason) { $k }
    })
}

function Get-EssentialsSurveyOutcome {
    # What a run of the survey came to: Written (ratings recorded in this run, a domain counting once), Actions
    # (questions with an answer of this run) and Left (questions with a domain it asks about still open).
    param([hashtable]$State)
    $written = 0; $actions = 0; $left = 0
    foreach ($item in @($State.Items)) {
        $written += $item.Done.Count
        if ($item.Done.Count -gt 0) { $actions++ }
        if (@(Get-EssentialsSurveyOpen -Item $item).Count -gt 0) { $left++ }
    }
    return @{ Written = $written; Actions = $actions; Left = $left }
}

function Update-EssentialsSurveyGrid {
    # The list of the question's domains: what is on record for each, the rating in force with its day and who gave
    # it - or the answer of this run - and which of them the answer on the page goes to.  The domain picker shows
    # while one domain at a time is asked.
    param([hashtable]$State)
    $item = $State.Items[$State.Index]
    $targets = @(Get-EssentialsSurveyTargets -State $State)
    $rows = @(foreach ($k in @($item.Domains)) {
        $r = $State.Rows[('{0}|{1}' -f $k, $item.Action)]
        if (-not $r) { continue }
        $rating = [string]$r.Rating; $light = [string]$r.Light
        $from = @(@([string]$r.Date, [string]$r.'Rated by') | Where-Object { $_ })
        if ($from.Count -gt 0) { $rating = '{0} ({1})' -f $rating, ($from -join ', ') }
        $done = $item.Done[$k]
        if ($done) { $rating = '{0} (this survey)' -f $script:EssentialsRatings[[string]$done.Rating]; $light = $script:EssentialsRatingLights[[string]$done.Rating] }
        [pscustomobject]@{ Domain = [string]$r.Domain; Servers = [string]$State.Held[$k]; 'On record' = [string]$r.Evidence; Audit = [string]$r.Audit; 'In evidence' = [string]$r.'In evidence'; Rating = $rating; 'Takes the answer' = $(if ($targets -contains $k) { 'yes' } else { '' }); Key = $k; Light = $light; Cells = $r.Cells }
    })
    Set-GridRows -Grid $State.Grid -Rows $rows -NoKeepChecks -RowColour { param($r) if ($r.Light -eq 'Grey') { 'White' } else { Get-LightColour $r.Light } } -ToolTipProperty 'On record' -CellColourProperty 'Cells'
    $State.For.Enabled = (-not $State.Same.Checked); $State.For.Visible = $State.For.Enabled; $State.ForLabel.Visible = $State.For.Enabled
    $out = Get-EssentialsSurveyOutcome -State $State
    $State.Tally.Text = ('{0} rating(s) recorded' -f $out.Written)
}

function Set-EssentialsSurveyAnswer {
    # Puts an answer on the page - the rating picked, its evidence, the reason - or clears the three.  No reason is
    # offered meanwhile (State.Filling).
    param([hashtable]$State, $Answer = $null)
    $was = [bool]$State.Filling; $State.Filling = $true
    try {
        foreach ($k in @($State.Choice.Keys)) { $State.Choice[$k].Checked = [bool]($Answer -and [string]$Answer.Rating -eq [string]$k) }
        $State.ReliedOn.Text = $(if ($Answer) { [string]$Answer.ReliedOn } else { '' })
        $State.Reason.Text = $(if ($Answer) { [string]$Answer.Reason } else { '' })
    } finally { $State.Filling = $was }
}

function Get-EssentialsSurveyRating {
    # The rating ticked on the page, '' while none is.
    param([hashtable]$State)
    foreach ($k in @($State.Choice.Keys)) { if ($State.Choice[$k].Checked) { return [string]$k } }
    return ''
}

function Get-EssentialsSurveyEvidence {
    # The evidence the survey offers for the answer on the page: the "fully effective" statements the audit holds
    # in evidence (Get-EssentialsInEvidence) in every domain the answer goes to that has servers here, with those
    # domains named - '' where one of them has none, or they have no statement in common.  A domain without a
    # server holds no evidence either way.
    param([hashtable]$State)
    $item = $State.Items[$State.Index]
    $targets = @(Get-EssentialsSurveyTargets -State $State)
    $with = @(foreach ($k in $targets) { $r = $State.Rows[('{0}|{1}' -f $k, [string]$item.Action)]; if ($r -and $r.Counts -and [int]$r.Counts.Servers -gt 0) { $r } })
    if ($with.Count -eq 0) { return '' }
    $held = @($with | Where-Object { $_.InEvidence } | ForEach-Object { $_.InEvidence })
    if ($held.Count -ne $with.Count) { return '' }
    if ($targets.Count -eq 1) { return ('Security audit of {0}: {1}' -f [string]$held[0].Date, [string]$held[0].Why) }
    $common = @(foreach ($fe in @($held[0].Numbers)) { if (@($held | Where-Object { @($_.Numbers) -notcontains $fe }).Count -eq 0) { $fe } })
    if ($common.Count -eq 0) { return '' }
    $m = Get-AsdEssentials
    $a = $m.ActionById[[string]$item.Action]
    $quote = (@(foreach ($fe in $common) { 'FE-{0}: {1}.' -f $fe, ([string]@($a.FE)[$fe - 1]).TrimEnd('.') }) -join ' ')
    $day = [string]@($held | ForEach-Object { [string]$_.Date } | Where-Object { $_ } | Sort-Object)[0]
    $names = (@($with | ForEach-Object { [string]$_.Domain }) -join ', ')
    return ('Security audit of {0}: {1} Every result of the checks that speak to {2} is met on the audited servers of {3}.' -f $day, $quote, $(if ($common.Count -gt 1) { 'them' } else { 'it' }), $names)
}

function Update-EssentialsSurveyOffer {
    # Offers the reason for the rating ticked on the page (Set-EssentialsReasonOffer): nothing is on record when
    # that holds for every domain the answer goes to.  -Evidence: first the evidence (Set-EssentialsEvidenceOffer,
    # Get-EssentialsSurveyEvidence) - as a rating is ticked or the domains of the answer change, not as the box is
    # written in: evidence taken out by hand stays out.
    param([hashtable]$State, [switch]$Evidence)
    $item = $State.Items[$State.Index]
    if ($Evidence) { $State.EvidenceOffered = Set-EssentialsEvidenceOffer -Rating (Get-EssentialsSurveyRating -State $State) -EvidenceBox $State.ReliedOn -Offer (Get-EssentialsSurveyEvidence -State $State) -Last ([string]$State.EvidenceOffered) }
    $bare = $true
    foreach ($k in @(Get-EssentialsSurveyTargets -State $State)) { if (-not (Test-EssentialsNothingOnRecord -Row $State.Rows[('{0}|{1}' -f $k, [string]$item.Action)])) { $bare = $false } }
    Set-EssentialsReasonOffer -Rating (Get-EssentialsSurveyRating -State $State) -EvidenceBox $State.ReliedOn -ReasonBox $State.Reason -NothingOnRecord $bare
}

function Set-EssentialsSurveyPage {
    # Puts the survey window on one question: what the action asks, its notes (Get-EssentialsSurveyNotes), what is on
    # record per domain, ASD's indicators beside each rating, and the domain picker on the first domain still to
    # answer - the first one where every domain is answered.  The page opens on the answer that domain holds, of
    # this run or of an earlier one, to be adjusted; the list of the questions says how far each is answered
    # (Get-EssentialsSurveyTitle).  -Keep: the same question for its next domain - the answer on the page stays,
    # to be changed where that domain differs.
    param([hashtable]$State, [int]$Index = -1, [switch]$Keep)
    if ($Index -ge 0) { $State.Index = $Index }
    $item = $State.Items[$State.Index]
    $m = Get-AsdEssentials
    $State.Head.Text = ('Question {0} of {1}' -f ($State.Index + 1), @($State.Items).Count)
    $State.Ask.Text = [string]$item.Text
    $State.Notes.Text = (@(Get-EssentialsSurveyNotes -Action ([string]$item.Action)) -join "`r`n")
    # the question and its notes take the height their text needs; the list of domains has the rest, down to the answer
    $State.Ask.Height = Get-EssentialsLabelHeight -Text $State.Ask.Text -Font $State.Form.Font -Width $State.Ask.Width -Most 34
    $State.Notes.Top = $State.Ask.Bottom + 4
    $State.Notes.Height = $(if ($State.Notes.Text) { Get-EssentialsLabelHeight -Text $State.Notes.Text -Font $State.Form.Font -Width $State.Notes.Width -Most 66 } else { 0 })
    $gridTop = $State.Notes.Bottom + 6
    $State.Grid.SetBounds($State.Grid.Left, $gridTop, $State.Grid.Width, ($State.GridBottom - $gridTop))
    foreach ($k in @($State.Examples.Keys)) { $State.Examples[$k].Text = Get-EssentialsSurveyExamples -Action ([string]$item.Action) -Rating ([string]$k) }
    $State.Filling = $true
    try {
        # the list of the questions: each as it stands now, and this one picked
        for ($i = 0; $i -lt @($State.Items).Count; $i++) {
            $said = Get-EssentialsSurveyTitle -Item $State.Items[$i]
            if ($i -ge $State.Title.Items.Count) { [void]$State.Title.Items.Add($said) } elseif ([string]$State.Title.Items[$i] -ne $said) { $State.Title.Items[$i] = $said }
        }
        if ([int]$State.Title.SelectedIndex -ne [int]$State.Index) { $State.Title.SelectedIndex = [int]$State.Index }
        $State.For.Items.Clear()
        $State.ForKeys = @($item.Ask)
        foreach ($k in @($item.Ask)) { [void]$State.For.Items.Add([string]$m.DomainByKey[$k].Name) }
        $pick = 0
        for ($i = 0; $i -lt @($item.Ask).Count; $i++) { if (-not $item.Answers.ContainsKey([string]@($item.Ask)[$i])) { $pick = $i; break } }
        if ($State.For.Items.Count -gt 0) { $State.For.SelectedIndex = $pick }
    } finally { $State.Filling = $false }
    if (-not $Keep) {
        $State.EvidenceOffered = ''
        $shown = $null
        if (@($State.ForKeys).Count -gt 0) { $shown = $item.Answers[[string]@($State.ForKeys)[[int]$State.For.SelectedIndex]] }
        Set-EssentialsSurveyAnswer -State $State -Answer $shown
    }
    $State.Back.Enabled = ($State.Index -gt 0)
    Set-EssentialsAnswerGap -Gap $null -Problem $State.Problem -Boxes $State.Boxes
    Update-EssentialsSurveyGrid -State $State
    # the answer kept for the next domain: its offered reason holds only where that domain has nothing on record
    if ($Keep) { Update-EssentialsSurveyOffer -State $State -Evidence }
}

function Save-EssentialsSurveyAnswer {
    # Records the answer on the page for the domains it goes to (Get-EssentialsSurveyTargets), each as the assessor's
    # rating of the action in that domain - in place of the answer the domain held - and notes it with the
    # question.  $true when it was recorded; else the window shows what is missing (Get-EssentialsAnswerGap,
    # Set-EssentialsAnswerGap) and nothing is written.
    param([hashtable]$State)
    $item = $State.Items[$State.Index]
    $rating = Get-EssentialsSurveyRating -State $State
    $targets = @(Get-EssentialsSurveyTargets -State $State)
    $onWhat = ([string]$State.ReliedOn.Text).Trim(); $why = ([string]$State.Reason.Text).Trim(); $who = ([string]$State.By.Text).Trim(); $day = ([string]$State.Date.Text).Trim()
    $gap = $null
    if (-not $rating) { $gap = @{ Field = 'Rating'; Text = 'Pick a rating - or Skip, to leave the action as it is.' } }
    elseif ($targets.Count -eq 0) { $gap = @{ Field = 'For'; Text = 'Pick the domain the answer is for.' } }
    else { $gap = Get-EssentialsAnswerGap -Rating $rating -ReliedOn $onWhat -Reason $why -By $who -Date $day }
    Set-EssentialsAnswerGap -Gap $gap -Problem $State.Problem -Boxes $State.Boxes
    if ($gap) { return $false }
    try {
        foreach ($k in $targets) {
            Set-EssentialsRating -Domain $k -Action ([string]$item.Action) -Rating $rating -ReliedOn $onWhat -Reason $why -By $who -Date $day
            $item.Done[$k] = @{ Rating = $rating; ReliedOn = $onWhat; Reason = $why }
            $item.Answers[$k] = @{ Rating = $rating; ReliedOn = $onWhat; Reason = $why; By = $who; Date = $day }
        }
    } catch {
        $State.Problem.Text = ('Not recorded: {0}' -f (Get-ShortError $_))
        Update-EssentialsSurveyGrid -State $State
        return $false
    }
    return $true
}

function Step-EssentialsSurvey {
    # Where the survey goes from the page: Back to the question before; Skip to the next, leaving this one as it
    # is; Saved - after an answer was recorded - to the same question while one domain at a time is asked and a
    # domain of it is still open, else to the next.  Past the last question the window closes.
    param([hashtable]$State, [ValidateSet('Back', 'Skip', 'Saved')][string]$Move)
    if ($Move -eq 'Back') {
        if ($State.Index -gt 0) { Set-EssentialsSurveyPage -State $State -Index ($State.Index - 1) }
        return
    }
    if ($Move -eq 'Saved' -and -not $State.Same.Checked) {
        $item = $State.Items[$State.Index]
        if (@(Get-EssentialsSurveyOpen -Item $item).Count -gt 0) { Set-EssentialsSurveyPage -State $State -Keep; return }
    }
    if (($State.Index + 1) -lt @($State.Items).Count) { Set-EssentialsSurveyPage -State $State -Index ($State.Index + 1); return }
    $State.Finished = $true
    $State.Form.DialogResult = [System.Windows.Forms.DialogResult]::OK
}

function New-EssentialsSurveyForm {
    # The survey window: the actions an assessor rates, one question at a time (Get-EssentialsSurveyItems).  It
    # opens on the first question with a domain still to answer - where the last run left off - and the list at its
    # head pulls up any other; a question answered before opens on its answer, to be adjusted.  A page names the
    # action and what it asks, the ISM controls ASD names as potential evidence sources, and per domain what is on
    # record - the evidence the audit and the toolkit hold, what the audit found, the rating in force.  Beside each
    # rating stand ASD's indicators of good practice for it, as examples of what that rating looks like.  The
    # answer is a rating, its evidence and its reason; "not effective" asks for no evidence, and where nothing is on
    # record its reason is offered; a rating that needs evidence is offered the statements the audit holds in
    # evidence (Update-EssentialsSurveyOffer).  "Same answer for every domain" writes the answer to every domain of
    # the action but one that holds another answer (Get-EssentialsSurveyTargets), else it goes to the domain picked
    # and the question comes again for the next one still open.  Save and next records the answer at once, so a run
    # can stop anywhere, or shows the box that is missing; Skip leaves the action as it is.
    # Returns its state: Form, Items, Index, Head, Tally, Title (the list of the questions), Ask, Notes, Grid,
    # GridBottom, Choice (rating -> its button), Examples (rating -> its box), ReliedOn (the Evidence box), Reason,
    # By, Date, Boxes, Same, For (the domain picker), ForKeys, Problem, Back, Skip, Save, Close, Finished,
    # EvidenceOffered (the evidence the page offered and still shows unchanged).
    param([hashtable]$Assessment, [string]$Domain = '')
    $m = Get-AsdEssentials
    $rowsByKey = @{}
    foreach ($r in @(Get-EssentialsActionRows -Assessment $Assessment)) { $rowsByKey[('{0}|{1}' -f [string]$r.DomainKey, [string]$r.Action)] = $r }
    $held = @{}
    foreach ($r in @(Get-EssentialsRollup -Assessment $Assessment)) { $held[[string]$r.Key] = [string]$r.Servers }
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'ASD Essentials survey'
    if ($Domain -and $m.DomainByKey[$Domain]) { $dlg.Text = 'ASD Essentials survey - ' + [string]$m.DomainByKey[$Domain].Name }
    $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false; $dlg.ShowInTaskbar = $false
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $wide = 1064; $at = 150; $room = $wide + 16 - $at
    $head = New-Object System.Windows.Forms.Label
    $head.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
    $head.Location = New-Object System.Drawing.Point(16, 12); $head.Size = New-Object System.Drawing.Size(400, 22)
    $tally = New-Object System.Windows.Forms.Label
    $tally.Location = New-Object System.Drawing.Point(($wide + 16 - 300), 15); $tally.Size = New-Object System.Drawing.Size(300, 18); $tally.TextAlign = 'TopRight'
    # the question's name is a list of all of them: another one is pulled up from it
    $title = New-Object System.Windows.Forms.ComboBox; $title.DropDownStyle = 'DropDownList'; $title.MaxDropDownItems = 30
    $title.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $title.Location = New-Object System.Drawing.Point(16, 36); $title.Width = 720
    $ask = New-Object System.Windows.Forms.Label
    $ask.Location = New-Object System.Drawing.Point(16, 62); $ask.Size = New-Object System.Drawing.Size($wide, 34); $ask.AutoEllipsis = $true
    $notes = New-Object System.Windows.Forms.Label
    $notes.Location = New-Object System.Drawing.Point(16, 100); $notes.Size = New-Object System.Drawing.Size($wide, 66); $notes.AutoEllipsis = $true
    # the list ends at a fixed line: six domains show without a scroll bar under the longest question and notes
    $gridBottom = 322
    $grid = New-ConsoleGrid -NoCheckBoxes -Columns @(@{ Name = 'Domain'; Width = 180 }, @{ Name = 'Servers'; Width = 80 }, @{ Name = 'On record'; Width = 200; Fill = $true }, @{ Name = 'Audit'; Width = 130 }, @{ Name = 'In evidence'; Width = 95 }, @{ Name = 'Rating'; Width = 250 }, @{ Name = 'Takes the answer'; Width = 105 })
    $grid.Dock = 'None'; $grid.MultiSelect = $false
    $grid.Location = New-Object System.Drawing.Point(16, 172); $grid.Size = New-Object System.Drawing.Size($wide, ($gridBottom - 172))
    $y = $gridBottom + 8
    $same = New-GuiSwitch -Text 'Same answer for every domain' -Tip 'On: the answer goes to every domain marked yes in the list'
    $same.Location = New-Object System.Drawing.Point(16, $y)
    $fl = New-Object System.Windows.Forms.Label; $fl.Text = 'Answer for'; $fl.Location = New-Object System.Drawing.Point(($same.Right + 30), ($y + 5)); $fl.AutoSize = $true
    $picker = New-Object System.Windows.Forms.ComboBox; $picker.DropDownStyle = 'DropDownList'
    $picker.Location = New-Object System.Drawing.Point(($same.Right + 104), ($y + 1)); $picker.Width = 300
    $y += 34
    $choice = [ordered]@{}; $examples = @{}; $made = @()
    foreach ($pair in @(@('FullyEffective', 81), @('PartiallyEffective', 66), @('NotEffective', 51))) {
        $pickOne = New-Object System.Windows.Forms.RadioButton
        $pickOne.Text = [string]$script:EssentialsRatings[$pair[0]]; $pickOne.Tag = [string]$pair[0]
        $pickOne.Location = New-Object System.Drawing.Point(16, ($y + 2)); $pickOne.Size = New-Object System.Drawing.Size(($at - 20), 22)
        # another rating asks for other boxes: what the last one lacked is no longer shown
        $pickOne.Add_CheckedChanged({ if ($this.Checked) { $st = $this.FindForm().Tag; if ($st -and -not $st.Filling) { Set-EssentialsAnswerGap -Gap $null -Problem $st.Problem -Boxes $st.Boxes; Update-EssentialsSurveyOffer -State $st -Evidence } } })
        $box = New-Object System.Windows.Forms.TextBox
        $box.Multiline = $true; $box.ReadOnly = $true; $box.ScrollBars = 'Vertical'; $box.BackColor = 'White'; $box.TabStop = $false
        $box.Location = New-Object System.Drawing.Point($at, $y); $box.Size = New-Object System.Drawing.Size($room, [int]$pair[1])
        $choice[[string]$pair[0]] = $pickOne; $examples[[string]$pair[0]] = $box
        $made += @($pickOne, $box)
        $y += [int]$pair[1] + 6
    }
    $y += 2
    $ol = New-Object System.Windows.Forms.Label; $ol.Text = 'Evidence'; $ol.Location = New-Object System.Drawing.Point(16, ($y + 3)); $ol.AutoSize = $true
    $basis = New-Object System.Windows.Forms.TextBox; $basis.Multiline = $true; $basis.ScrollBars = 'Vertical'; $basis.AcceptsReturn = $false
    $basis.Location = New-Object System.Drawing.Point($at, $y); $basis.Size = New-Object System.Drawing.Size($room, 52)
    $y += 58
    $tl = New-Object System.Windows.Forms.Label; $tl.Text = 'Reason'; $tl.Location = New-Object System.Drawing.Point(16, ($y + 3)); $tl.AutoSize = $true
    $reason = New-Object System.Windows.Forms.TextBox; $reason.Multiline = $true; $reason.ScrollBars = 'Vertical'; $reason.AcceptsReturn = $false
    $reason.Location = New-Object System.Drawing.Point($at, $y); $reason.Size = New-Object System.Drawing.Size($room, 52)
    $y += 58
    $bl = New-Object System.Windows.Forms.Label; $bl.Text = 'Rated by'; $bl.Location = New-Object System.Drawing.Point(16, ($y + 3)); $bl.AutoSize = $true
    $by = New-Object System.Windows.Forms.TextBox; $by.Location = New-Object System.Drawing.Point($at, $y); $by.Width = 300; $by.Text = Get-OperatorIdentity
    $dl = New-Object System.Windows.Forms.Label; $dl.Text = 'Date'; $dl.Location = New-Object System.Drawing.Point(($at + 330), ($y + 3)); $dl.AutoSize = $true
    $date = New-Object System.Windows.Forms.TextBox; $date.Location = New-Object System.Drawing.Point(($at + 376), $y); $date.Width = 110; $date.Text = Get-Date -Format 'yyyy-MM-dd'
    $y += 34
    $problem = New-Object System.Windows.Forms.Label
    $problem.Location = New-Object System.Drawing.Point(16, $y); $problem.Size = New-Object System.Drawing.Size($wide, 18); $problem.ForeColor = 'Firebrick'
    $tab = 0
    # the list comes first in the tab order: a rating button that takes the focus as the window opens would tick itself
    foreach ($ctl in (@($grid, $same, $picker) + @($choice.Values) + @($basis, $reason, $by, $date, $title))) { $ctl.TabIndex = $tab; $tab++ }
    $dlg.Add_Shown({ $st = $this.Tag; if ($st) { [void]$st.Grid.Focus() } })
    if ($script:Gui -and $script:Gui['Tips']) {
        foreach ($k in @($examples.Keys)) { $script:Gui['Tips'].SetToolTip($examples[$k], 'ASD''s indicators of good practice for this rating') }
        $script:Gui['Tips'].SetToolTip($title, 'Any question; one answered before opens on its answer')
        $script:Gui['Tips'].SetToolTip($basis, 'What was looked at: documents, systems, people')
        $script:Gui['Tips'].SetToolTip($reason, 'Below fully effective: the gaps found')
    }
    $dlg.ClientSize = New-Object System.Drawing.Size(($wide + 32), ($y + 26 + 44))
    $dlg.Controls.AddRange([System.Windows.Forms.Control[]](@($head, $tally, $title, $ask, $notes, $grid, $same, $fl, $picker) + $made + @($ol, $basis, $tl, $reason, $bl, $by, $dl, $date, $problem)))
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'Back'; Width = 90 }, @{ Text = 'Skip'; Width = 90; Tip = 'On to the next action; this one stays as it is' }, @{ Text = 'Save and next'; Width = 130; Colour = 'LightGreen'; Tip = 'Record the answer now, then the next question' }, @{ Text = 'Close'; Result = 'Cancel'; Width = 90 })
    $dlg.CancelButton = $bar.Buttons[3]
    $state = @{ Form = $dlg; Items = @(Get-EssentialsSurveyItems -Assessment $Assessment -Domain $Domain); Index = 0; Rows = $rowsByKey; Held = $held; Scope = $Domain
        Head = $head; Tally = $tally; Title = $title; Ask = $ask; Notes = $notes; Grid = $grid; GridBottom = $gridBottom; Choice = $choice; Examples = $examples; ReliedOn = $basis; Reason = $reason; By = $by; Date = $date
        Boxes = @{ Evidence = $basis; Reason = $reason; By = $by; Date = $date }
        Same = $same; For = $picker; ForLabel = $fl; ForKeys = @(); Problem = $problem; Back = $bar.Buttons[0]; Skip = $bar.Buttons[1]; Save = $bar.Buttons[2]; Close = $bar.Buttons[3]; Filling = $false; Finished = $false; EvidenceOffered = '' }
    $dlg.Tag = $state
    $same.Add_CheckedChanged({ $st = $this.FindForm().Tag; if ($st -and -not $st.Filling) { Update-EssentialsSurveyGrid -State $st; Update-EssentialsSurveyOffer -State $st -Evidence } })
    $basis.Add_TextChanged({ $st = $this.FindForm().Tag; if ($st -and -not $st.Filling) { Update-EssentialsSurveyOffer -State $st } })
    foreach ($ctl in @($basis, $reason, $by, $date)) { $ctl.Add_TextChanged({ Reset-EssentialsAnswerBox -Box $this }) }
    $picker.Add_SelectedIndexChanged({
        # another domain of the question: the answer it holds shows, else what is on the page stays
        $st = $this.FindForm().Tag
        if (-not $st -or $st.Filling) { return }
        $item = $st.Items[$st.Index]
        $sel = [int]$this.SelectedIndex
        $held = $null
        if ($sel -ge 0 -and $sel -lt @($st.ForKeys).Count) { $held = $item.Answers[[string]@($st.ForKeys)[$sel]] }
        if ($held) { Set-EssentialsSurveyAnswer -State $st -Answer $held }
        Update-EssentialsSurveyGrid -State $st
        if (-not $held) { Update-EssentialsSurveyOffer -State $st -Evidence }
    })
    $title.Add_SelectedIndexChanged({
        # another question picked from the list: its page; the list of domains takes the focus back, so a turn of
        # the mouse wheel does not move on through the questions
        $st = $this.FindForm().Tag
        if (-not $st -or $st.Filling) { return }
        $sel = [int]$this.SelectedIndex
        if ($sel -ge 0 -and $sel -lt @($st.Items).Count -and $sel -ne [int]$st.Index) { Set-EssentialsSurveyPage -State $st -Index $sel; [void]$st.Grid.Focus() }
    })
    $bar.Buttons[0].Add_Click({ Step-EssentialsSurvey -State $this.FindForm().Tag -Move 'Back' })
    $bar.Buttons[1].Add_Click({ Step-EssentialsSurvey -State $this.FindForm().Tag -Move 'Skip' })
    $bar.Buttons[2].Add_Click({ $st = $this.FindForm().Tag; if (Save-EssentialsSurveyAnswer -State $st) { Step-EssentialsSurvey -State $st -Move 'Saved' } })
    if (@($state.Items).Count -gt 0) {
        # where the last run left off: the first question with a domain still to answer
        $start = 0
        for ($i = 0; $i -lt @($state.Items).Count; $i++) { if (@(Get-EssentialsSurveyOpen -Item $state.Items[$i]).Count -gt 0) { $start = $i; break } }
        Set-EssentialsSurveyPage -State $state -Index $start
    }
    return $state
}

function Show-EssentialsSurveyDialog {
    # The survey in front of the main window.  Returns what the run came to (Get-EssentialsSurveyOutcome): the
    # answers are on record as they were given, however the window was closed.
    param([hashtable]$Assessment, [string]$Domain = '')
    $st = New-EssentialsSurveyForm -Assessment $Assessment -Domain $Domain
    try {
        [void]$st.Form.ShowDialog($script:Gui['Form'])
        return (Get-EssentialsSurveyOutcome -State $st)
    } finally { $st.Form.Dispose() }
}

function Set-EssentialsDomainFormEntry {
    # Puts the domain window on one entry as a group file holds it: '' = automatic, "none", or domains.  $null: the
    # servers named differ, and no choice is made for them.
    param([hashtable]$State, $Entry)
    $State.Auto.Checked = $false; $State.Pick.Checked = $false; $State.None.Checked = $false
    foreach ($k in $script:EssentialsServerDomains) { $State.Boxes[$k].Checked = $false }
    if ($null -ne $Entry) {
        if (Test-EssentialsNoDomain -Text ([string]$Entry)) { $State.None.Checked = $true }
        else {
            $keys = @(ConvertTo-EssentialsDomainKeys -Text ([string]$Entry))
            # the boxes first: the choice "In these domains", made with none ticked, ticks where the servers are now
            if ($keys.Count -eq 0) { $State.Auto.Checked = $true } else { foreach ($k in $keys) { $State.Boxes[$k].Checked = $true }; $State.Pick.Checked = $true }
        }
    }
    foreach ($k in $script:EssentialsServerDomains) { $State.Boxes[$k].Enabled = [bool]$State.Pick.Checked }
    $State.Problem.Text = ''
}

function New-EssentialsDomainForm {
    # The window that says where servers belong - the servers named, or with -ForGroup every server of a group file
    # (a box at the top picks the group, -Group the one it opens on).  Three choices: automatic (the entry goes and
    # the toolkit places each server by what the audit shows), the domains ticked, or no technical domain.  It opens
    # on what the entries say now; servers whose entries differ open with no choice made.  For servers the choice
    # "In these domains" starts from the domains they are in now, so it tunes the placement; a group's domains are
    # added to what the audit shows of each of its servers, and the window says so.
    # Returns its state: Form, Auto, Pick, None (the three choices), Boxes (domain key -> CheckBox), Servers, Current
    # (the domains the servers named share now), GroupCombo ($null without -ForGroup), Problem, OK, Cancel, Result
    # (Mode, Domains, Group once OK took them).
    param([string[]]$Servers = @(), [string]$Group = '', [switch]$ForGroup)
    $m = Get-AsdEssentials
    $names = @(@($Servers) | Where-Object { $_ })
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'ASD Essentials domains'
    $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false; $dlg.ShowInTaskbar = $false
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $wide = 640
    $bold = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $made = @(); $combo = $null
    if ($ForGroup) {
        $head = New-Object System.Windows.Forms.Label; $head.Text = 'Group file'; $head.Font = $bold; $head.Location = New-Object System.Drawing.Point(16, 18); $head.AutoSize = $true
        $combo = New-Object System.Windows.Forms.ComboBox; $combo.Location = New-Object System.Drawing.Point(110, 14); $combo.Width = 300; $combo.DropDownStyle = 'DropDownList'
        foreach ($g in @($script:Groups)) { if ($g.File) { [void]$combo.Items.Add([string]$g.Name) } }
        if ($Group -and $combo.Items.Contains($Group)) { $combo.SelectedItem = $Group } elseif ($combo.Items.Count -gt 0) { $combo.SelectedIndex = 0 }
        $made += @($head, $combo)
        $y = 50
    } else {
        $shown = (@($names | Select-Object -First 6) -join ', '); if ($names.Count -gt 6) { $shown += (' and {0} more' -f ($names.Count - 6)) }
        $head = New-Object System.Windows.Forms.Label
        $head.Text = ('{0} server(s): {1}' -f $names.Count, $shown); $head.Font = $bold
        $head.Location = New-Object System.Drawing.Point(16, 14)
        $head.Size = New-Object System.Drawing.Size($wide, (Get-EssentialsLabelHeight -Text $head.Text -Font $head.Font -Width $wide))
        $made += $head
        $y = $head.Bottom + 12
    }
    $auto = New-Object System.Windows.Forms.RadioButton
    $auto.Text = 'Automatic - by what the audit shows of each server'; $auto.Font = $bold; $auto.Location = New-Object System.Drawing.Point(16, $y); $auto.AutoSize = $true
    $y += 30
    $pick = New-Object System.Windows.Forms.RadioButton
    $pick.Text = $(if ($ForGroup) { 'In these domains - added to what the audit shows of each server' } else { 'In these domains' }); $pick.Font = $bold; $pick.Location = New-Object System.Drawing.Point(16, $y); $pick.AutoSize = $true
    $y += 28
    $boxes = @{}
    foreach ($k in $script:EssentialsServerDomains) {
        $dom = $m.DomainByKey[$k]
        $cb = New-Object System.Windows.Forms.CheckBox
        $cb.Text = [string]$dom.Name; $cb.Location = New-Object System.Drawing.Point(38, $y); $cb.AutoSize = $true
        $what = New-Object System.Windows.Forms.Label
        $what.Text = [string]$dom.Text; $what.ForeColor = 'DimGray'; $what.Location = New-Object System.Drawing.Point(56, ($y + 21))
        $what.Size = New-Object System.Drawing.Size(($wide - 40), (Get-EssentialsLabelHeight -Text $what.Text -Font $dlg.Font -Width ($wide - 40)))
        $boxes[$k] = $cb; $made += @($cb, $what)
        $y = $what.Bottom + 8
    }
    $y += 4
    $none = New-Object System.Windows.Forms.RadioButton
    $none.Text = 'In no technical domain'; $none.Font = $bold; $none.Location = New-Object System.Drawing.Point(16, $y); $none.AutoSize = $true
    $y += 32
    $problem = New-Object System.Windows.Forms.Label
    $problem.Location = New-Object System.Drawing.Point(16, $y); $problem.Size = New-Object System.Drawing.Size($wide, 18); $problem.ForeColor = 'Firebrick'
    $dlg.ClientSize = New-Object System.Drawing.Size(($wide + 32), ($y + 26 + 44))
    $dlg.Controls.AddRange([System.Windows.Forms.Control[]]($made + @($auto, $pick, $none, $problem)))
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'OK'; Width = 90; Colour = 'LightGreen' }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $dlg.CancelButton = $bar.Buttons[1]
    # where the servers named are now, when they share it: what "In these domains" starts from
    $current = @()
    if (-not $ForGroup) {
        $sets = @(@($names | ForEach-Object { @((Get-ServerDomainInfo -Name $_).Domains) -join ',' }) | Select-Object -Unique)
        if ($sets.Count -eq 1 -and $sets[0]) { $current = @([string]$sets[0] -split ',') }
    }
    $state = @{ Form = $dlg; Auto = $auto; Pick = $pick; None = $none; Boxes = $boxes; Servers = $names; Current = $current; GroupCombo = $combo; Problem = $problem; OK = $bar.Buttons[0]; Cancel = $bar.Buttons[1]; Result = $null }
    $dlg.Tag = $state
    # the boxes can be ticked while "In these domains" is the choice; chosen with none ticked, they start from where
    # the servers are now
    $pick.Add_CheckedChanged({
        $st = $this.FindForm().Tag; if (-not $st) { return }
        foreach ($k in $script:EssentialsServerDomains) { $st.Boxes[$k].Enabled = [bool]$this.Checked }
        if ($this.Checked -and @($script:EssentialsServerDomains | Where-Object { $st.Boxes[$_].Checked }).Count -eq 0) { foreach ($k in @($st.Current)) { $st.Boxes[$k].Checked = $true } }
    })
    if ($ForGroup) {
        $entryOf = { param($name) $g = @(@($script:Groups) | Where-Object { [string]$_.Name -eq [string]$name })[0]; if ($g -and $g.PSObject.Properties['Essentials']) { [string]$g.Essentials } else { '' } }
        Set-EssentialsDomainFormEntry -State $state -Entry (& $entryOf $combo.SelectedItem)
        $combo.Add_SelectedIndexChanged({
            $st = $this.FindForm().Tag; if (-not $st) { return }
            $g = @(@($script:Groups) | Where-Object { [string]$_.Name -eq [string]$this.SelectedItem })[0]
            $entry = ''; if ($g -and $g.PSObject.Properties['Essentials']) { $entry = [string]$g.Essentials }
            Set-EssentialsDomainFormEntry -State $st -Entry $entry
        })
    } else {
        $entries = @(@($names | ForEach-Object { ConvertTo-EssentialsEntry -Text ([string](Get-ServerDomainInfo -Name $_).Own) }) | Select-Object -Unique)
        $entry = $null; if ($entries.Count -eq 1) { $entry = [string]$entries[0] }
        Set-EssentialsDomainFormEntry -State $state -Entry $entry
    }
    $bar.Buttons[0].Add_Click({
        $st = $this.FindForm().Tag
        $choice = Get-EssentialsDomainChoice -State $st
        if (-not $choice) { return }
        $st.Result = $choice
        $st.Form.DialogResult = [System.Windows.Forms.DialogResult]::OK
    })
    return $state
}

function Get-EssentialsDomainChoice {
    # What the domain window says: @{ Mode = 'Automatic', 'Domains' or 'None'; Domains; Group }.  $null, with the
    # reason on the window's own line, while no choice is made, no domain is ticked, or no group is picked.
    param([hashtable]$State)
    $State.Problem.Text = ''
    $group = ''
    if ($State.GroupCombo) { $group = [string]$State.GroupCombo.SelectedItem; if (-not $group) { $State.Problem.Text = 'Pick a group file.'; return $null } }
    if ($State.Auto.Checked) { return @{ Mode = 'Automatic'; Domains = @(); Group = $group } }
    if ($State.None.Checked) { return @{ Mode = 'None'; Domains = @(); Group = $group } }
    if ($State.Pick.Checked) {
        $keys = @($script:EssentialsServerDomains | Where-Object { $State.Boxes[$_].Checked })
        if ($keys.Count -eq 0) { $State.Problem.Text = 'Tick at least one domain.'; return $null }
        return @{ Mode = 'Domains'; Domains = $keys; Group = $group }
    }
    $State.Problem.Text = 'Pick one of the three.'
    return $null
}

function Show-EssentialsDomainDialog {
    # The domain window for the servers named, or with -ForGroup for a group; OK writes the choice
    # (Save-EssentialsDomainChoice).  Returns the number of entries written.
    param([string[]]$Servers = @(), [string]$Group = '', [switch]$ForGroup)
    $st = New-EssentialsDomainForm -Servers $Servers -Group $Group -ForGroup:$ForGroup
    try {
        if ($st.Form.ShowDialog($script:Gui['Form']) -ne 'OK' -or -not $st.Result) { return 0 }
        if ($ForGroup) { return (Save-EssentialsDomainChoice -Group ([string]$st.Result.Group) -Mode ([string]$st.Result.Mode) -Domains @($st.Result.Domains)) }
        return (Save-EssentialsDomainChoice -Servers $st.Servers -Mode ([string]$st.Result.Mode) -Domains @($st.Result.Domains))
    } finally { $st.Form.Dispose() }
}

function Get-EssentialsDomainBoxRows {
    # One row per loaded server for the box "ASD Essentials domains" of the Security profile page: its first group,
    # where it belongs, and what placed it there.
    $rows = New-Object System.Collections.Generic.List[object]
    $seen = @{}
    foreach ($g in @($script:Groups)) {
        foreach ($s in @($g.Servers)) {
            if ($seen.ContainsKey([string]$s)) { continue }
            $seen[[string]$s] = $true
            $info = Get-ServerDomainInfo -Name $s
            $rows.Add([pscustomobject]@{ Server = [string]$s; Group = [string]$g.Name; Domains = (Get-EssentialsDomainCell -Info $info); 'Placed by' = [string]$info.From; Info = $info })
        }
    }
    return $rows.ToArray()
}

function Update-EssentialsDomainBox {
    # Fills the box: a row per server, and on the line beside the buttons how many servers each domain holds.
    $grid = $script:Gui['EssDomainBoxGrid']; if (-not $grid) { return }
    $rows = @(Get-EssentialsDomainBoxRows)
    Set-GridRows -Grid $grid -Rows $rows
    $held = @{}; $loose = 0; $unread = 0
    foreach ($r in $rows) {
        foreach ($k in @($r.Info.Domains)) { $held[$k] = 1 + [int]$held[$k] }
        if (@($r.Info.Domains).Count -eq 0) { if ([string]$r.Info.By -eq 'not read') { $unread++ } else { $loose++ } }
    }
    $parts = @(foreach ($k in $script:EssentialsServerDomains) { if ($held.ContainsKey($k)) { '{0} {1}' -f $k, $held[$k] } })
    if ($loose -gt 0) { $parts += ('none {0}' -f $loose) }
    if ($unread -gt 0) { $parts += ('not read yet {0}' -f $unread) }
    $script:Gui['EssDomainBoxInfo'].Text = ('{0} server(s): {1}' -f $rows.Count, ($parts -join ', '))
}

function New-EssentialsDomainBox {
    # Builds the box "ASD Essentials domains" of the Security profile page (New-SecurityConsole places it): every
    # server with the domains it is in and what placed it there, and the two buttons that change that - for the
    # ticked servers, or for a group.  Returns the GroupBox.
    $box = New-Object System.Windows.Forms.GroupBox
    $box.Text = 'ASD Essentials domains'; $box.Size = New-Object System.Drawing.Size(640, 420)
    $setButton = New-GuiButton -Text 'Set domains (ticked)' -X 12 -Y 22 -W 170 -H 30 -Colour 'LightGreen' -Tip 'Place the ticked servers in domains, or back to automatic' -OnClick {
        Invoke-GuiAction -Name 'Set domains' -Action { Invoke-EssentialsDomainAction } }
    $groupButton = New-GuiButton -Text 'Set for group...' -X 188 -Y 22 -W 130 -H 30 -Colour 'LightGreen' -Tip 'One entry for every server of a group file' -OnClick {
        Invoke-GuiAction -Name 'Set domains for a group' -Action { Invoke-EssentialsDomainAction -ForGroup } }
    $info = New-Object System.Windows.Forms.Label
    $info.Location = New-Object System.Drawing.Point(328, 29); $info.Size = New-Object System.Drawing.Size(300, 18); $info.ForeColor = 'DimGray'; $info.AutoEllipsis = $true
    $info.Anchor = [System.Windows.Forms.AnchorStyles]'Top, Left, Right'
    $grid = New-ConsoleGrid -Columns @(@{ Name = 'Server'; Width = 250 }, @{ Name = 'Group'; Width = 130 }, @{ Name = 'Domains'; Width = 180 }, @{ Name = 'Placed by'; Width = 260; Fill = $true })
    $grid.Dock = 'None'; $grid.Location = New-Object System.Drawing.Point(12, 60); $grid.Size = New-Object System.Drawing.Size(616, 348)
    $grid.Anchor = [System.Windows.Forms.AnchorStyles]'Top, Bottom, Left, Right'
    $grid.Add_DoubleClick({
        if ($script:Gui['Busy']) { Show-BusyOffer 'Busy - the domain window is available again when the current action finishes'; return }
        Invoke-GuiAction -Name 'Set domains' -Action { Invoke-EssentialsDomainAction -Picked }
    })
    $box.Controls.AddRange([System.Windows.Forms.Control[]]@($setButton, $groupButton, $info, $grid))
    $script:Gui['Tips'].SetToolTip($grid, 'Where each server belongs, and what placed it there')
    $script:Gui['EssDomainBox'] = $box; $script:Gui['EssDomainBoxGrid'] = $grid; $script:Gui['EssDomainBoxInfo'] = $info
    return $box
}

# ---------------------------------------------------------------------
#  The page "ASD Essentials" of the Security console
# ---------------------------------------------------------------------
function Get-EssentialsSelectedDomain {
    # The key of the domain picked in the upper grid; '' = the line "(all domains)" or nothing picked.
    $row = Get-GridSelectedRow -Grid $script:Gui['EssDomainGrid']
    if ($row -and $row.PSObject.Properties['Key']) { return [string]$row.Key }
    return ''
}

function Update-EssentialsActionGrid {
    # The lower grid: the actions of the domain picked above (every domain's when none is), from the assessment the
    # last repaint of the page worked out.
    $grid = $script:Gui['EssActionGrid']; if (-not $grid) { return }
    $key = Get-EssentialsSelectedDomain
    $as = $script:Gui['EssAssessment']
    if (-not $as) { $as = Get-EssentialsAssessment -Servers (Get-SecurityShownServers); $script:Gui['EssAssessment'] = $as }
    $rows = @(Get-EssentialsActionRows -Domain $key -Assessment $as)
    Set-GridRows -Grid $grid -Rows $rows -NoKeepChecks -RowColour { param($r) if ($r.Light -eq 'Grey') { 'White' } else { Get-LightColour $r.Light } } -ToolTipProperty 'What it asks' -CellColourProperty 'Cells'
    $rated = @($rows | Where-Object { $_.RatingKey -ne 'NotAssessed' }).Count
    $byAudit = @($rows | Where-Object { $_.RatingKey -ne 'NotAssessed' -and $_.Source -eq 'audit' }).Count
    $script:Gui['EssActionInfo'].Text = ('{0}: {1} action(s), {2} rated ({3} by the audit)' -f $(if ($key) { [string](Get-AsdEssentials).DomainByKey[$key].Name } else { 'all domains' }), $rows.Count, $rated, $byAudit)
}

function Update-SecurityEssentialsPage {
    # Repaints the page: the domains with ASD's roll-up above, the actions below.  The domain picked stays picked.
    # -Assessment: from Get-EssentialsAssessment where the caller holds it already; it is kept for the lower grid.
    param([string[]]$Servers, [hashtable]$Assessment = $null)
    $dgrid = $script:Gui['EssDomainGrid']; if (-not $dgrid) { return }
    $was = Get-EssentialsSelectedDomain
    if (-not $Assessment) { $Assessment = Get-EssentialsAssessment -Servers $Servers }
    $script:Gui['EssAssessment'] = $Assessment
    $rollup = @(Get-EssentialsRollup -Assessment $Assessment)
    $rows = @([pscustomobject]@{ Phase = ''; Domain = '(all domains)'; Servers = [string]@($Servers).Count; Principles = ''; 'Fully effective' = ''; 'Partially effective' = ''; 'Not effective' = ''; 'Not assessed' = ''; 'Part rated' = ''; '%' = ''; 'Actions rated' = ''; 'By the audit' = ''; Key = ''; Light = 'Grey' }) + $rollup
    $script:Gui['EssFilling'] = $true
    try {
        Set-GridRows -Grid $dgrid -Rows $rows -NoKeepChecks -RowColour { param($r) if ($r.Light -eq 'Grey') { 'White' } else { Get-LightColour $r.Light } }
        foreach ($item in $dgrid.Items) { if ($item.Tag -and [string]$item.Tag.Key -eq $was) { $item.Selected = $true; break } }
    } finally { $script:Gui['EssFilling'] = $false }
    $none = @($Assessment.InDomain['None']).Count
    $m = Get-AsdEssentials
    $script:Gui['EssDomainInfo'].Text = ('ASD Essentials of {0}: {1} server(s), {2} in no technical domain' -f [string]$m.AsOf, @($Servers).Count, $none)
    Update-EssentialsActionGrid
}

function Update-SecurityRatingViews {
    # What a rating of an action shows on: the first chart of the dashboard and the page "ASD Essentials".  Nothing
    # else of the console reads a rating, so a rating written repaints these two alone.
    $servers = @(Get-SecurityShownServers)
    $assessment = Get-EssentialsAssessment -Servers $servers
    Update-SecurityDashboard -Servers $servers -Assessment $assessment
    Update-SecurityEssentialsPage -Servers $servers -Assessment $assessment
}

function Invoke-EssentialsRateAction {
    # The Rate action... button: the rating window for the action picked, then the record
    # - written, or with Remove rating taken away - and the two views a rating shows on.  The console is not
    # repainted: a window closed with Cancel changes nothing, and a rating changes no check row.
    Set-RepaintSkipped
    $row = Get-GridSelectedRow -Grid $script:Gui['EssActionGrid']
    if (-not $row) { Show-GuiNotice 'Pick an action in the lower list first.'; return }
    if (-not (Test-GuiDialogAllowed 'The rating window')) { return }
    $answer = Show-EssentialsRatingDialog -Domain ([string]$row.DomainKey) -Action ([string]$row.Action) -Evidence ([string]$row.Evidence) -Finding $row.Finding -NothingOnRecord (Test-EssentialsNothingOnRecord -Row $row) -InEvidence $row.InEvidence
    if (-not $answer) { return }
    if ($answer.Remove) { Set-EssentialsRating -Domain ([string]$row.DomainKey) -Action ([string]$row.Action) -Rating 'NotAssessed' -Reason '' }
    else { Set-EssentialsRating -Domain ([string]$row.DomainKey) -Action ([string]$row.Action) -Rating $answer.Rating -ReliedOn $answer.ReliedOn -Reason $answer.Reason -By $answer.By -Date $answer.Date }
    Update-SecurityRatingViews
}

function Invoke-EssentialsSurveyAction {
    # The Run survey button: the survey of the domain picked in the upper list - of every domain on the line "(all
    # domains)" - then the two views a rating shows on, when an answer was recorded.  The console is not repainted:
    # a rating changes no check row.  With nothing to ask - every action rated by the audit alone - it says so.
    Set-RepaintSkipped
    if (-not (Test-GuiDialogAllowed 'The survey')) { return }
    $assessment = Get-EssentialsAssessment -Servers (Get-SecurityShownServers)
    $scope = Get-EssentialsSelectedDomain
    if (@(Get-EssentialsSurveyItems -Assessment $assessment -Domain $scope).Count -eq 0) {
        $where = 'of every domain'; if ($scope) { $where = 'of ' + [string](Get-AsdEssentials).DomainByKey[$scope].Name }
        Show-GuiNotice ('Every action {0} is rated by the audit alone. Rate action... confirms or changes one.' -f $where)
        return
    }
    $out = Show-EssentialsSurveyDialog -Assessment $assessment -Domain $scope
    Write-PatchLog ('ASD Essentials survey by {0}: {1} rating(s) recorded for {2} action(s); {3} action(s) still open' -f (Get-OperatorIdentity), $out.Written, $out.Actions, $out.Left) 'INFO'
    if ($out.Written -gt 0) { Update-SecurityRatingViews }
}

function Invoke-EssentialsDomainAction {
    # The buttons of the box "ASD Essentials domains": the domain window for the ticked servers, with -Picked for
    # the server of the line picked (a double-click), with -ForGroup for a group.  An entry written is shown by the
    # repaint that follows every action (Invoke-GuiAction); with nothing written there is none.
    param([switch]$ForGroup, [switch]$Picked)
    Set-RepaintSkipped
    if ($script:SpokeMode) { Show-GuiNotice 'This copy checks the computer it runs on and has no group file to write a domain to.'; return }
    $targets = @()
    if ($Picked) { $row = Get-GridSelectedRow -Grid $script:Gui['EssDomainBoxGrid']; if (-not $row) { return }; $targets = @([string]$row.Server) }
    elseif (-not $ForGroup) {
        $targets = @(Get-GridChecked -Grid $script:Gui['EssDomainBoxGrid'])
        if ($targets.Count -eq 0) { Show-GuiNotice 'Tick the servers to place first.'; return }
    }
    if (-not (Test-GuiDialogAllowed 'The domain window')) { return }
    $written = 0
    if ($ForGroup) {
        $group = [string]$script:Gui['SecurityGroupCombo'].SelectedItem; if ($group -eq '(all groups)') { $group = '' }
        $written = [int](Show-EssentialsDomainDialog -Group $group -ForGroup)
    } else { $written = [int](Show-EssentialsDomainDialog -Servers $targets) }
    if ($written -gt 0) { $script:Gui['RepaintSkipped'] = $false }
}

function New-SecurityEssentialsPage {
    # Builds the page (New-SecurityConsole hands over the TabPage): a toolbar, the domains, the actions.
    param($Page)
    $dgrid = New-ConsoleGrid -NoCheckBoxes -Columns @(@{ Name = 'Phase'; Width = 50 }, @{ Name = 'Domain'; Width = 220 }, @{ Name = 'Servers'; Width = 90 }, @{ Name = 'Principles'; Width = 75 }, @{ Name = 'Fully effective'; Width = 100 }, @{ Name = 'Partially effective'; Width = 120 }, @{ Name = 'Not effective'; Width = 95 }, @{ Name = 'Not assessed'; Width = 95 }, @{ Name = 'Part rated'; Width = 80 }, @{ Name = '%'; Width = 60 }, @{ Name = 'Actions rated'; Width = 100 }, @{ Name = 'By the audit'; Width = 300; Fill = $true })
    $dgrid.Dock = 'Top'; $dgrid.Height = 212; $dgrid.MultiSelect = $false
    $dgrid.Add_SelectedIndexChanged({
        # a ListView reports the old line going before the new one comes: only a line that IS picked repaints the actions
        if ($script:Gui['EssFilling'] -or $this.SelectedItems.Count -eq 0) { return }
        Update-EssentialsActionGrid
    })
    $agrid = New-ConsoleGrid -NoCheckBoxes -Columns @(@{ Name = 'Domain'; Width = 120 }, @{ Name = 'Action'; Width = 90 }, @{ Name = 'Principle'; Width = 160 }, @{ Name = 'Principle rating'; Width = 170 }, @{ Name = 'What it asks'; Width = 150; Fill = $true }, @{ Name = 'ISM controls'; Width = 160 }, @{ Name = 'Evidence'; Width = 200 }, @{ Name = 'Audit'; Width = 170 }, @{ Name = 'In evidence'; Width = 95 }, @{ Name = 'Rating'; Width = 115 }, @{ Name = 'Rated by'; Width = 90 }, @{ Name = 'Date'; Width = 78 })
    $agrid.MultiSelect = $false
    $agrid.Add_DoubleClick({
        if ($script:Gui['Busy']) { Show-BusyOffer 'Busy - details are available again when the current action finishes'; return }
        $row = Get-GridSelectedRow -Grid $this
        if ($row) { Show-DetailsWindow -Title ('{0} - {1}' -f [string]$row.Action, [string]$row.Domain) -Html (Get-EssentialsActionHtml -Action ([string]$row.Action) -Domain ([string]$row.DomainKey) -Servers (Get-SecurityShownServers)) }
    })
    $dh = New-GridHeader -Heading 'DOMAINS' -Detail '' -Tip 'Principles at each rating per domain; pick a domain for its actions'
    $ah = New-GridHeader -Heading 'ACTIONS' -Detail '' -Tip 'Double-click an action for its indicators and its evidence'
    # dock order: the control added last docks first, so the page reads top to bottom as toolbar, domains, actions
    $Page.Controls.AddRange(@($agrid, $ah.Panel, $dgrid, $dh.Panel))
    $toolbar = New-ConsoleToolbar -Tab $Page
    $toolbar.Controls.Add((New-GuiButton -Text 'Rate action...' -X 8 -Y 8 -W 130 -Colour 'LightGreen' -ReadOnly -Tip 'Record the assessor''s rating of the action picked below' -OnClick {
        Invoke-GuiAction -Name 'Rate action' -ReadOnly -Action { Invoke-EssentialsRateAction } }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Run survey...' -X 145 -Y 8 -W 130 -Colour 'LightGreen' -ReadOnly -Tip 'Answer the actions not rated yet, one question after another' -OnClick {
        Invoke-GuiAction -Name 'ASD Essentials survey' -ReadOnly -Action { Invoke-EssentialsSurveyAction } }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Assessment report...' -X 282 -Y 8 -W 160 -ReadOnly -Tip 'The summary by domain and every rating, as one HTML file' -OnClick {
        Invoke-GuiAction -Name 'ASD Essentials report' -NoRepaint -ReadOnly -Action {
            $scope = [string]$script:Gui['SecurityGroupCombo'].SelectedItem
            if (-not $scope -or $scope -eq '(all groups)') { $scope = 'all groups' } else { $scope = 'group ' + $scope }
            Show-ReportDone -Report (Export-EssentialsReport -Servers (Get-SecurityShownServers) -Scope $scope)
        } }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Open reports folder' -X 449 -Y 8 -W 140 -ReadOnly -OnClick { Invoke-GuiAction -Name 'Open reports folder' -NoRepaint -ReadOnly -Action { Open-ReportFolder } }))
    $agrid.BringToFront()
    $script:Gui['EssDomainGrid'] = $dgrid; $script:Gui['EssActionGrid'] = $agrid; $script:Gui['EssDomainInfo'] = $dh.Info; $script:Gui['EssActionInfo'] = $ah.Info; $script:Gui['EssToolbar'] = $toolbar
}
