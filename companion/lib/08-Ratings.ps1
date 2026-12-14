# =====================================================================
#  08-Ratings.ps1  -  WHAT THE VENDOR SAYS OF THE MONTH'S UPDATES
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  How long a security update may wait depends on what the vendor says
#  of the vulnerabilities it fixes: whether one is rated critical, and
#  whether one is reported as exploited.  That is published on the
#  internet side only, so this file reads it and writes it into the
#  library, where it crosses with the files:
#    patches\update-ratings.json   one entry per Windows cumulative
#        update: the build, the KB, the build number the update brings,
#        the day it was released, how many vulnerabilities it fixes,
#        how many of them the vendor rates critical, how many it
#        reports as exploited, and the day that was read.
#  The ratings come from Microsoft's Security Update Guide, which has
#  one document per month (.../cvrf/2026-Dec), asked for as JSON.  The
#  day of release is the Update Catalog's date of the update.  Only the
#  updates the catalogue lists for the month are kept, each found in the
#  document by its KB number.  An update of the catalogue that the
#  document does not name is noted as such (NotListed), so the document
#  is not fetched again for it.  The months before the newest are added
#  the same way the first time (RatingsMonthsBack), and their entries
#  stay in the file: the WinRM toolkit can then tell how long the oldest
#  update a server lacks has been out.
#  Only a product with Ratings = $true in data\products.psd1 is rated,
#  and nothing is asked when UpdateRatings is off (Settings tab).
# =====================================================================

function Get-RatingsPath { return (Join-Path $script:Config.LibraryFolder ('patches\' + $script:Config.RatingsName)) }

function Get-SecurityGuideId {
    # '2026-12' -> '2026-Dec': the name the Security Update Guide gives a month's document
    param([string]$Month)
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    return ([datetime]::ParseExact($Month + '-01', 'yyyy-MM-dd', $inv)).ToString('yyyy-MMM', $inv)
}

function Get-SecurityGuideRevisions {
    # The guide's list of documents: id -> the time the document was last changed ('2026-Dec' -> '2026-12-12T08:00:00Z').
    # The list is small; it tells whether a month's document, which is large, has changed since it was last read.
    $url = '{0}/updates' -f $script:Config.SecurityGuideUrl.TrimEnd('/')
    $list = ConvertFrom-JsonText -Text (Get-WebText -Url $url -Accept 'application/json')
    $out = @{}
    if ($list -and $list['value']) { foreach ($d in @($list['value'])) { if ($d -and $d['ID']) { $out[[string]$d['ID']] = [string]$d['CurrentReleaseDate'] } } }
    if ($out.Count -eq 0) { throw ("the Security Update Guide's list of documents ({0}) names none" -f $url) }
    return $out
}

function Get-SecurityGuideDocument {
    # One month's document, as nested dictionaries and arrays.  About 20 MB of JSON for a month.
    param([Parameter(Mandatory = $true)][string]$Month)
    $url = '{0}/cvrf/{1}' -f $script:Config.SecurityGuideUrl.TrimEnd('/'), (Get-SecurityGuideId -Month $Month)
    $doc = ConvertFrom-JsonText -Text (Get-WebText -Url $url -Accept 'application/json' -MaxBytes 256MB -TimeoutSec 300)
    if (-not $doc -or -not $doc['Vulnerability'] -or -not $doc['ProductTree']) { throw ("the Security Update Guide's document for {0} ({1}) lists no vulnerabilities" -f $Month, $url) }
    return $doc
}

function Select-SecurityGuideUpdates {
    # Out of a month's document: every security update of one Windows Server build, with what the document says of it -
    # KB, UBR (the build number the update brings, the part after the dot), Vulnerabilities (how many it fixes),
    # Critical (how many of them are rated Critical for a Windows Server product of that build), Exploited (how many
    # are reported as exploited) and ExploitedIds (their CVE numbers).  An update is told by its fix entry: a
    # "Security Update" whose fixed build is 10.0.<build>.<UBR> for a Windows Server product.  A servicing stack
    # update and a hotpatch are other kinds and are left out.  No web: it works on the document it is given.
    param($Document, [Parameter(Mandatory = $true)][int]$Build)
    $servers = @{}
    foreach ($n in @($Document['ProductTree']['FullProductName'])) { if ($n -and [string]$n['Value'] -match '^Windows Server ') { $servers[[string]$n['ProductID']] = $true } }
    $prefix = '10.0.{0}.' -f $Build
    $found = @{}
    foreach ($v in @($Document['Vulnerability'])) {
        if (-not $v) { continue }
        $mine = @{}   # KB -> the server products this vulnerability is fixed for by that update
        foreach ($r in @($v['Remediations'])) {
            if (-not $r -or [int]$r['Type'] -ne 2 -or [string]$r['SubType'] -ne 'Security Update') { continue }
            $fixed = [string]$r['FixedBuild']
            if (-not $fixed.StartsWith($prefix)) { continue }
            $number = ''; if ($r['Description']) { $number = [string]$r['Description']['Value'] }
            $ubr = 0
            if ($number -notmatch '^\d{6,8}$' -or -not [int]::TryParse($fixed.Substring($prefix.Length), [ref]$ubr) -or $ubr -le 0) { continue }
            $for = @(@($r['ProductID']) | Where-Object { $servers.ContainsKey([string]$_) })
            if ($for.Count -eq 0) { continue }
            $kb = 'KB' + $number
            if (-not $found.ContainsKey($kb)) { $found[$kb] = @{ KB = $kb; UBR = $ubr; Ids = @{}; Critical = @{}; Exploited = @{} } }
            if ($ubr -gt $found[$kb].UBR) { $found[$kb].UBR = $ubr }
            if (-not $mine.ContainsKey($kb)) { $mine[$kb] = @{} }
            foreach ($id in $for) { $mine[$kb][[string]$id] = $true }
        }
        if ($mine.Count -eq 0) { continue }
        $cve = [string]$v['CVE']
        $exploited = $false; $criticalFor = @{}
        foreach ($t in @($v['Threats'])) {
            if (-not $t -or -not $t['Description']) { continue }
            $said = [string]$t['Description']['Value']
            if ([int]$t['Type'] -eq 1 -and $said -match '(^|;)\s*Exploited:\s*Yes') { $exploited = $true }
            elseif ([int]$t['Type'] -eq 3 -and $said -eq 'Critical') { foreach ($id in @($t['ProductID'])) { $criticalFor[[string]$id] = $true } }
        }
        foreach ($kb in @($mine.Keys)) {
            $found[$kb].Ids[$cve] = $true
            if ($exploited) { $found[$kb].Exploited[$cve] = $true }
            if (@($mine[$kb].Keys | Where-Object { $criticalFor.ContainsKey($_) }).Count -gt 0) { $found[$kb].Critical[$cve] = $true }
        }
    }
    return @($found.Values | Sort-Object { $_.UBR } -Descending | ForEach-Object {
        [pscustomobject]@{ KB = $_.KB; UBR = [int]$_.UBR; Vulnerabilities = $_.Ids.Count; Critical = $_.Critical.Count; Exploited = $_.Exploited.Count; ExploitedIds = @($_.Exploited.Keys | Sort-Object) }
    })
}

function Read-UpdateRatings {
    # The ratings file of the library: @{ Documents (id -> the document's time when it was read); Updates (the entries);
    # NotListed (the updates of the catalogue a document did not name: Build, KB, Month, Document, Revision) }.
    # A missing file is empty; an unreadable one is logged and treated as empty, and the next save writes it whole.
    $out = @{ Documents = @{}; Updates = @(); NotListed = @() }
    $path = Get-RatingsPath
    if (-not (Test-Path -LiteralPath $path)) { return $out }
    try {
        $doc = [System.IO.File]::ReadAllText($path) | ConvertFrom-Json -ErrorAction Stop
        if ($doc.Documents) { foreach ($p in $doc.Documents.PSObject.Properties) { $out.Documents[[string]$p.Name] = [string]$p.Value } }
        $out.Updates = @(@($doc.Updates) | Where-Object { $_ -and $_.KB -and [int]$_.Build -gt 0 })
        $out.NotListed = @(@($doc.NotListed) | Where-Object { $_ -and $_.KB -and [int]$_.Build -gt 0 })
    } catch { Write-PatchLog ("the update ratings could not be read ({0}): {1} - written again from what is read now" -f $path, (Get-ShortError $_)) 'WARN' }
    return $out
}

function Save-UpdateRatings {
    # The file written whole, newest update first within each build; the new file replaces the old one in one step.
    param([hashtable]$Documents, [object[]]$Updates, [object[]]$NotListed = @())
    $path = Get-RatingsPath
    $folder = Split-Path -Path $path -Parent
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    $ordered = [ordered]@{}; foreach ($k in @($Documents.Keys | Sort-Object)) { $ordered[$k] = $Documents[$k] }
    $doc = [ordered]@{ Tool = ('{0} {1}' -f $script:Config.ToolName, $script:Config.ToolVersion); Written = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); WrittenBy = (Get-OperatorIdentity)
        Source = ('{0} for what the vendor says of each update; {1} for the day of release' -f $script:Config.SecurityGuidePage, $script:Config.CatalogUrl)
        Note = 'What Microsoft says of each Windows cumulative update: Vulnerabilities = how many it fixes, Critical = how many of them are rated Critical, Exploited = how many are reported as exploited. NotListed = cumulative updates of the Update Catalog that the guide''s document of their month does not name. The WinRM toolkit reads this file from its patches folder. Safe to delete (the next run writes it again for the newest months).'
        Documents = $ordered; Updates = @($Updates | Sort-Object @{ Expression = { [int]$_.Build } }, @{ Expression = { [int]$_.UBR }; Descending = $true })
        NotListed = @($NotListed | Sort-Object @{ Expression = { [int]$_.Build } }, @{ Expression = { [string]$_.KB }; Descending = $true }) }
    $part = $path + '.part'
    [System.IO.File]::WriteAllText($part, (ConvertTo-Json -InputObject $doc -Depth 5), (New-Object System.Text.UTF8Encoding $false))
    try { if (Test-Path -LiteralPath $path) { [System.IO.File]::Replace($part, $path, [NullString]::Value) } else { [System.IO.File]::Move($part, $path) } }
    catch { Move-Item -LiteralPath $part -Destination $path -Force }
}

function Get-RatingText {
    # One entry in words: "fixes 690 vulnerabilities: 60 rated critical, none reported exploited"
    param($Entry)
    if (-not $Entry) { return '' }
    $count = { param($n) if ([int]$n -eq 0) { 'none' } else { [string][int]$n } }
    return ('fixes {0} vulnerabilit{1}: {2} rated critical, {3} reported exploited' -f [int]$Entry.Vulnerabilities, $(if ([int]$Entry.Vulnerabilities -eq 1) { 'y' } else { 'ies' }), (& $count $Entry.Critical), (& $count $Entry.Exploited))
}

function Get-UpdateRating {
    # The saved entry of one update of one build, or $null
    param([int]$Build, [string]$Kb)
    if (-not $Kb) { return $null }
    return @((Read-UpdateRatings).Updates | Where-Object { [int]$_.Build -eq $Build -and [string]$_.KB -ieq $Kb })[0]
}

function Get-RatingRows {
    # The table of a details page: every update of one build the file holds, newest first, then the updates of the
    # catalogue that the guide's document did not name.
    param([int]$Build)
    $have = Read-UpdateRatings
    $rows = @(@($have.Updates) | Where-Object { [int]$_.Build -eq $Build } | Sort-Object { [int]$_.UBR } -Descending | ForEach-Object {
        $exploited = '0'; if ([int]$_.Exploited -gt 0) { $exploited = ('{0} ({1})' -f [int]$_.Exploited, (@($_.ExploitedIds) -join ', ')) }
        [pscustomobject]@{ KB = [string]$_.KB; Released = [string]$_.Released; Brings = ('{0}.{1}' -f [int]$_.Build, [int]$_.UBR); 'Vulnerabilities fixed' = [string][int]$_.Vulnerabilities; 'Rated critical' = [string][int]$_.Critical; 'Reported exploited' = $exploited; Read = [string]$_.Rated }
    })
    $rows += @(@($have.NotListed) | Where-Object { [int]$_.Build -eq $Build } | Sort-Object { [string]$_.KB } -Descending | ForEach-Object {
        [pscustomobject]@{ KB = [string]$_.KB; Released = [string]$_.Month; Brings = ''; 'Vulnerabilities fixed' = 'not named in the guide'; 'Rated critical' = ''; 'Reported exploited' = ''; Read = '' }
    })
    return $rows
}

function Update-UpdateRatings {
    # After a check: the cumulative updates the Update Catalog listed for the newest month of every rated product and
    # build ($script:CatalogMonth, filled by Get-CatalogCandidates) are looked up in that month's document of the
    # Security Update Guide and written to the ratings file.  The RatingsMonthsBack months before it are added the
    # same way where the file has nothing of them yet, so the file holds the updates a server may still lack.  A
    # document is large: the newest month's is read when the guide's list says it changed since it was last read or
    # an update has no entry yet, an earlier month's only for an update without an entry.  An update the document
    # does not name is noted with the document's time, and counts as without an entry again only when the document
    # has changed; an earlier month of which the file holds such notes alone is looked up again only then.  An
    # update the catalogue gives no date for can get no entry: it is said in the log, and no document is read for
    # its sake.  Entries older than RatingsKeepMonths are dropped.  -Only: the products of this run (the others
    # are left alone).
    # Returns State (Off / Nothing / Current / Written), Updates, Builds, Text.
    param([string[]]$Only = $null)
    $result = [pscustomobject]@{ State = 'Nothing'; Updates = 0; Builds = 0; Text = '' }
    if (-not $script:Config.UpdateRatings) { $result.State = 'Off'; $result.Text = 'update ratings: off (Settings tab)'; return $result }
    $wanted = @(@($script:CatalogMonth.Values) | Where-Object { $_ -and $_.Ratings -and @($_.Updates).Count -gt 0 -and ($null -eq $Only -or $Only -contains [string]$_.Target.Product.Id) })
    if ($wanted.Count -eq 0) { $result.Text = 'update ratings: no rated product was checked'; return $result }
    Set-GuiStatus 'Reading what the vendor says of the updates ...'
    $have = Read-UpdateRatings
    $entries = @{}; foreach ($e in @($have.Updates)) { $entries[('{0}|{1}' -f [int]$e.Build, ([string]$e.KB).ToUpper())] = $e }
    $absent = @{}; foreach ($e in @($have.NotListed)) { $absent[('{0}|{1}' -f [int]$e.Build, ([string]$e.KB).ToUpper())] = $e }
    $documents = $have.Documents
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    # month -> the updates to look up there; the newest month of each target, then the months before it
    $plan = @{}; $newest = @{}
    $back = 2; if ($null -ne $script:Config.RatingsMonthsBack) { $back = [math]::Max(0, [int]$script:Config.RatingsMonthsBack) }
    $revisions = Get-SecurityGuideRevisions
    foreach ($w in $wanted) {
        $month = [string]$w.Month
        $newest[$month] = $true
        if (-not $plan.ContainsKey($month)) { $plan[$month] = @() }
        foreach ($u in @($w.Updates)) { $plan[$month] += [pscustomobject]@{ Build = [int]$w.Build; For = [string]$w.For; KB = ([string]$u.KB).ToUpper(); Released = [string]$u.Released } }
        for ($i = 1; $i -le $back; $i++) {
            $earlier = ([datetime]::ParseExact($month + '-01', 'yyyy-MM-dd', $inv)).AddMonths(-$i).ToString('yyyy-MM')
            if (@($entries.Values | Where-Object { [int]$_.Build -eq [int]$w.Build -and [string]$_.Month -eq $earlier }).Count -gt 0) { continue }
            # notes alone, each of the document as it stands: the month was read, and nothing in it has changed
            $noted = @($absent.Values | Where-Object { [int]$_.Build -eq [int]$w.Build -and [string]$_.Month -eq $earlier })
            $standing = [string]$revisions[(Get-SecurityGuideId -Month $earlier)]
            if ($noted.Count -gt 0 -and @($noted | Where-Object { [string]$_.Revision -ne $standing }).Count -eq 0) { continue }
            try { $rows = @(Get-CatalogMonthRows -Target $w.Target -Month $earlier) }
            catch { Write-PatchLog ("update ratings: the catalogue was not read for {0} of {1}: {2}" -f $earlier, $w.For, (Get-ShortError $_)) 'WARN'; continue }
            if (-not $plan.ContainsKey($earlier)) { $plan[$earlier] = @() }
            foreach ($r in $rows) { if ($r.KB) { $plan[$earlier] += [pscustomobject]@{ Build = [int]$w.Build; For = [string]$w.For; KB = ([string]$r.KB).ToUpper(); Released = $(if ($r.Updated) { $r.Updated.ToString('yyyy-MM-dd') } else { '' }) } } }
        }
    }
    $today = (Get-ToolkitToday).ToString('yyyy-MM-dd')
    $changed = $false; $read = 0
    foreach ($month in @($plan.Keys | Sort-Object)) {
        $ask = @($plan[$month])
        if ($ask.Count -eq 0) { continue }
        $id = Get-SecurityGuideId -Month $month
        if (-not $revisions.ContainsKey($id)) { Write-PatchLog ("update ratings: the Security Update Guide has no document for {0} ({1})" -f $month, $id) 'WARN'; continue }
        # an update without a date can get no entry, whatever the document says of it: it is no reason to read one
        $undated = @($ask | Where-Object { [string]$_.Released -notmatch '^\d{4}-\d{2}-\d{2}$' })
        $missing = @($ask | Where-Object { $key = '{0}|{1}' -f $_.Build, $_.KB; $undated -notcontains $_ -and -not $entries.ContainsKey($key) -and -not ($absent.ContainsKey($key) -and [string]$absent[$key].Revision -eq $revisions[$id]) })
        $stale = ($newest.ContainsKey($month) -and [string]$documents[$id] -ne $revisions[$id])
        if ($missing.Count -eq 0 -and -not $stale) {
            foreach ($a in $undated) { Write-PatchLog ("update ratings: the catalogue gives no date for {0} - no entry" -f $a.KB) 'WARN' }
            Write-PatchLog ("update ratings: {0} - nothing to read (the document is of {1})" -f $month, $revisions[$id]) 'WHY'
            continue
        }
        $doc = Get-SecurityGuideDocument -Month $month
        $read++
        $rated = @{}
        foreach ($a in $ask) {
            if (-not $rated.ContainsKey($a.Build)) { $rated[$a.Build] = @(Select-SecurityGuideUpdates -Document $doc -Build $a.Build) }
            $key = '{0}|{1}' -f $a.Build, $a.KB
            $hit = @($rated[$a.Build] | Where-Object { $_.KB -ieq $a.KB })[0]
            if (-not $hit) {
                $absent[$key] = [pscustomobject][ordered]@{ Build = [int]$a.Build; Name = [string]$a.For; KB = [string]$a.KB; Month = $month; Document = $id; Revision = [string]$revisions[$id] }
                if ($entries.ContainsKey($key)) { $entries.Remove($key) }
                Write-PatchLog ("update ratings: {0} for {1} is not in the Security Update Guide's document for {2} - no entry (the guide names an update only with a vulnerability it fixes)" -f $a.KB, $a.For, $month) 'WHY'
                continue
            }
            if ($a.Released -notmatch '^\d{4}-\d{2}-\d{2}$') { Write-PatchLog ("update ratings: the catalogue gives no date for {0} - no entry" -f $a.KB) 'WARN'; continue }
            if ($absent.ContainsKey($key)) { $absent.Remove($key) }
            $entry = [pscustomobject][ordered]@{ Build = [int]$a.Build; Name = [string]$a.For; KB = [string]$hit.KB; UBR = [int]$hit.UBR; Month = $month; Released = [string]$a.Released
                Vulnerabilities = [int]$hit.Vulnerabilities; Critical = [int]$hit.Critical; Exploited = [int]$hit.Exploited; ExploitedIds = @($hit.ExploitedIds | Select-Object -First 20); Rated = $today; Document = $id }
            $entries[$key] = $entry
            Write-PatchLog ("update ratings: {0} for {1} (build {2}.{3}, released {4}) {5}" -f $hit.KB, $a.For, $a.Build, $hit.UBR, $a.Released, (Get-RatingText -Entry $entry)) 'OK'
        }
        $documents[$id] = $revisions[$id]
        $changed = $true
    }
    # entries of a month long past are dropped: the newest months are what a server can still be waiting for
    $keep = 13; if ($script:Config.RatingsKeepMonths) { $keep = [math]::Max(1, [int]$script:Config.RatingsKeepMonths) }
    $oldest = (Get-ToolkitToday).AddMonths(-$keep).ToString('yyyy-MM-dd')
    $kept = @($entries.Values | Where-Object { [string]::CompareOrdinal([string]$_.Released, $oldest) -ge 0 })
    $keptAbsent = @($absent.Values | Where-Object { [string]::CompareOrdinal([string]$_.Month, $oldest.Substring(0, 7)) -ge 0 })
    if ($kept.Count -ne $entries.Count -or $keptAbsent.Count -ne $absent.Count) { $changed = $true }
    if ($changed) { Save-UpdateRatings -Documents $documents -Updates $kept -NotListed $keptAbsent }
    $result.Updates = $kept.Count; $result.Builds = @($kept | ForEach-Object { [int]$_.Build } | Sort-Object -Unique).Count
    $result.State = $(if ($read -gt 0) { 'Written' } else { 'Current' })
    $result.Text = ('update ratings: {0} update(s) of {1} build(s) in {2}{3}' -f $result.Updates, $result.Builds, (Get-LibraryRelativePath (Get-RatingsPath)), $(if ($read -eq 0) { ' - nothing new to read' } else { '' }))
    Write-PatchLog $result.Text 'INFO'
    return $result
}
