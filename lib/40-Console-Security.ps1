# =====================================================================
#  40-Console-Security.ps1  -  THE SECURITY CONSOLE (tab 4): ISM AUDIT
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  What it does, per server, read-only:
#    collectors  Status (05-WinRM.ps1), Inventory (20-Console-Patching.ps1),
#                Agents, Settings (30-Console-Health.ps1), SecurityPolicy
#                (this file: auditpol and secedit output), Gpo (13), Licensing
#                (47), Roles (49), Directory (48)
#    checks      data-driven one-value checks from data\security-settings.psd1
#                (audit policy, account policy, security options, user rights,
#                hardening keys) + code checks below (application control,
#                antivirus/EDR, firewall, LAPS, local administrators, service
#                accounts, event forwarding, OS support, patch timeframes)
#                + "not assessable from the server" controls, listed honestly
#    profile     security\profile.json: classification (which ISM controls
#                apply), the framework shown (ASD Essentials or Essential
#                Eight), the Essential Eight maturity target; internet-facing
#                is per server (group-file line)
#    tailoring   security\tailoring.json: risk decisions per check and scope
#                (disable / downgrade / threshold) with reason, owner, dates
#    lights      Red   = Fail of Severity High; in the Essential Eight view
#                        also a Fail at or below the maturity target
#                Amber = other Fail, any Warn, or an overdue risk acceptance
#                Green = Pass        Grey = not applicable / not assessable / accepted
#  Pages: Servers, ASD Essentials, Controls, Server config, GPO
#  recommendations (45-Security-Gpo.ps1), Tailoring, Security profile.
#  Report: by server, by control, ASD Essentials (in that view), operating
#  system updates, settings, GPO recommendations, tailoring in force.
# =====================================================================

# ---------------------------------------------------------------------
#  REVIEW RECORD  -  40-Console-Security.ps1  (new in version 2)
#  2026-10-22: AUDIT also runs the Group Policy collector (13-GroupPolicy.ps1);
#  the GPO recommendations page, the details section and the report section.
#  Full code review of version 2.5, 2026-12-11 (CR22, see CODE-REVIEW.md).  Changed here: CR22-02 the settings
#  comparison, which builds its own rows, hands them to the sort of its headings (Update-GridSort).
#  Full code review of version 2.5, 2026-12-14 (CR36, see CODE-REVIEW.md).  Changed here: CR36-01 the record of
#  the status checks of a server whose status is taken out of the table is put by and handed to its next status
#  check (Set-StatusVerifiedKept, Get-StatusVerifiedEarlier).
# ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : ________cf______________________   Date : __30-10-2026____________
#  Verdict    : [x] Approved   [ ] Approved with comments   [ ] Changes required
#  Comments   :
#    -
# =====================================================================

# ---------------------------------------------------------------------
#  Catalogue, expected settings, profile, tailoring
# ---------------------------------------------------------------------
function Get-IsmCatalogue {
    # Id -> @{ Id; Section; Topic; Rev; Updated; NC; OS; P; S; TS; Text }  from data\ism-catalogue.psd1.
    # Import-ToolData hands back the same object until the file changes; the lookup table is rebuilt only then.
    $d = Import-ToolData -Name 'ism-catalogue.psd1'
    if (-not $script:IsmCatalogue -or -not [object]::ReferenceEquals($script:IsmCatalogueSource, $d)) {
        $script:IsmCatalogue = @{}
        $script:IsmCatalogueSource = $d
        if ($d) {
            foreach ($c in $d.Controls) { $script:IsmCatalogue[$c.Id] = $c }
            # the ISM release the controls come from: the catalogue's Release, else read off its Source ("... (December 2026).xlsx")
            $rel = ''
            try { if ($d -is [hashtable]) { if ($d.ContainsKey('Release')) { $rel = [string]$d['Release'] } } elseif ($d.PSObject.Properties['Release']) { $rel = [string]$d.Release } } catch { $rel = '' }
            if (-not $rel -and [string]$d.Source -match '\(([A-Za-z]+ \d{4})\)') { $rel = $Matches[1] }
            if (-not $rel) { $rel = 'unknown release' }
            $script:IsmRelease = $rel
            $script:IsmCatalogueInfo = "ISM release $rel ($($d.Count) controls, catalogue generated $($d.Generated))"
        } else { $script:IsmRelease = 'no catalogue'; $script:IsmCatalogueInfo = 'no catalogue - data\ism-catalogue.psd1 is missing' }
    }
    return $script:IsmCatalogue
}

function Get-EssentialEightLevels {
    # Id -> @{ Id; ML; Topic; Text } from data\essential-eight.psd1: the controls the ISM marked with an Essential Eight
    # maturity level in the last release that carried the levels, with their text in that release.  Some have since
    # been rescinded and are in no later catalogue.  $script:EssentialEightAsOf names the release ("September 2026").
    $d = Import-ToolData -Name 'essential-eight.psd1'
    if (-not $script:EssentialEightLevels -or -not [object]::ReferenceEquals($script:EssentialEightSource, $d)) {
        $script:EssentialEightLevels = @{}
        $script:EssentialEightSource = $d
        $script:EssentialEightAsOf = 'no data'
        if ($d) {
            foreach ($c in $d.Controls) { $script:EssentialEightLevels[[string]$c.Id] = $c }
            $script:EssentialEightAsOf = [string]$d.AsOf
        }
    }
    return $script:EssentialEightLevels
}

function Get-EssentialEightAsOf {
    # The ISM release the Essential Eight levels are taken from, for the pages and reports that show a level.
    $null = Get-EssentialEightLevels
    return [string]$script:EssentialEightAsOf
}

function Get-IsmRelease {
    # The ISM release the catalogue - and so every Security check - is modelled on ("December 2026").  Named on the
    # console, the pages and every security report: a new ISM release means a new catalogue and
    # code updates for the checks it adds or changes, and the reader must know which release a rating was made against.
    $null = Get-IsmCatalogue
    return [string]$script:IsmRelease
}

function Get-IsmCatalogueInfo {
    # "ISM release December 2026 (1179 controls, catalogue generated 2026-12-13)" - the long form, for the reports
    $null = Get-IsmCatalogue
    return [string]$script:IsmCatalogueInfo
}

function Get-IsmText {
    # The control's text in the catalogue.  A control the ISM has rescinded that the Essential Eight file still holds
    # answers with its last text, said to be that.
    param([string]$Id)
    $c = (Get-IsmCatalogue)[$Id]
    if ($c) { return $c.Text }
    $old = (Get-EssentialEightLevels)[$Id]
    if ($old) { return ('Rescinded from the ISM. In the ISM of {0} it read: {1}' -f (Get-EssentialEightAsOf), [string]$old.Text) }
    return ''
}

function Get-SecuritySettingsTable {
    # The entries become checks when the tool starts (Register-SecuritySettingChecks), so an edit to this file
    # needs a restart to change the checks; the Server config page and the report read the current file.
    $d = Import-ToolData -Name 'security-settings.psd1'
    if ($d) { return $d }
    return @{ AsOf = 'n/a'; Settings = @() }
}

function Get-SecurityProfilePath { return (Join-Path $script:Config.SecurityFolder 'profile.json') }
function Get-TailoringPath { return (Join-Path $script:Config.SecurityFolder 'tailoring.json') }

function Read-CachedJson {
    # The profile and the tailoring file are consulted for every check row, so they are read once and
    # re-read only when the file changes on disk (the sysadmin may edit them in Notepad while the tool runs).
    param([string]$Path, [scriptblock]$Default)
    if (-not $script:JsonCache) { $script:JsonCache = @{} }
    $hit = $script:JsonCache[$Path]
    $now = [datetime]::UtcNow
    # looked at on disk at most every 2 seconds: every check of every server would otherwise stat the file
    if ($hit -and ($now - $hit.Seen).TotalSeconds -lt 2) { return $hit.Object }
    $stamp = 'missing'
    if (Test-Path -LiteralPath $Path) { $stamp = [string](Get-Item -LiteralPath $Path).LastWriteTimeUtc.Ticks }
    if ($hit -and $hit.Stamp -eq $stamp) { $hit.Seen = $now; return $hit.Object }
    $obj = $null
    if ($stamp -ne 'missing') { $obj = Read-ToolJson -Path $Path }
    if (-not $obj) { $obj = & $Default }
    $script:JsonCache[$Path] = @{ Stamp = $stamp; Object = $obj; Seen = $now }
    Clear-SecurityRowCache
    return $obj
}

function Clear-JsonCache { $script:JsonCache = @{}; Clear-SecurityRowCache }

function Clear-SecurityRowCache { Clear-CheckRowCache -Console 'Security' }   # the Security console's part of the shared check-row cache in 10-Checks.ps1: the Health rows read neither the profile nor the tailoring

function Get-SecurityProfile {
    $p = Read-CachedJson -Path (Get-SecurityProfilePath) -Default { [pscustomobject]@{ classification = 'PROTECTED'; framework = 'Essentials'; maturityTarget = 2; note = 'defaults - set the classification and the framework on the Security profile tab of the Security console' } }
    # internet-facing is a per-server setting on the group-file line ("; class: internet-facing"), not part of the profile
    # a hand-trimmed file may lack a property: assigning it would throw ("property cannot be found"), so add what is missing
    # framework: a profile saved before the choice existed takes the default, ASD Essentials
    foreach ($pair in @(@('classification', 'PROTECTED'), @('framework', 'Essentials'), @('maturityTarget', 2), @('note', ''))) { if (-not $p.PSObject.Properties[$pair[0]]) { $p | Add-Member -NotePropertyName $pair[0] -NotePropertyValue $pair[1] -Force } }
    return $p
}

# The two frameworks the console can show, one at a time, and what the profile page calls them.
$script:SecurityFrameworks = [ordered]@{ Essentials = 'ASD Essentials'; EssentialEight = 'Essential Eight' }

function Get-SecurityFramework {
    # 'Essentials' (ASD Essentials for enterprise IT: domains, actions, ratings - 44-Security-Essentials.ps1)
    # or 'EssentialEight' (the maturity levels as the ISM last marked them, and a target level).  Anything else in a
    # hand-edited profile reads as the default.
    param($SecurityProfile = $null)
    if (-not $SecurityProfile) { $SecurityProfile = Get-SecurityProfile }
    if ([string]$SecurityProfile.framework -eq 'EssentialEight') { return 'EssentialEight' }
    return 'Essentials'
}

function Get-SecurityFrameworkText {
    # The framework in force in words, for a status line, a fact of a page or a note of a report:
    # "ASD Essentials (October 2026)" or "Essential Eight, target Maturity Level 2 (levels as marked in the ISM of September 2026)".
    param($SecurityProfile = $null)
    if (-not $SecurityProfile) { $SecurityProfile = Get-SecurityProfile }
    if ((Get-SecurityFramework -SecurityProfile $SecurityProfile) -eq 'EssentialEight') { return ('Essential Eight, target Maturity Level {0} (levels as marked in the ISM of {1})' -f (Get-MaturityTarget), (Get-EssentialEightAsOf)) }
    return ('ASD Essentials ({0})' -f [string](Get-AsdEssentials).AsOf)
}

function Get-SecurityChecks {
    # The Security checks of the framework in force.  A check that cites no control of today's ISM and stands for a
    # rescinded Essential Eight control alone (New-Check -E8 with no -Ism) is part of the Essential Eight view only.
    if ((Get-SecurityFramework) -eq 'EssentialEight') { return @(Get-Checks -Console 'Security') }
    return @(Get-Checks -Console 'Security' | Where-Object { @($_.Ism).Count -gt 0 -or @($_.E8).Count -eq 0 })
}

function Save-SecurityProfile {
    param($SecurityProfile)
    # the cached object was edited in place, so the cache is dropped whether or not the write succeeds
    try { Save-ToolJson -Object $SecurityProfile -Path (Get-SecurityProfilePath) } finally { Clear-JsonCache }
    Write-PatchLog ("Security profile saved by {0}: classification {1}, framework {2}" -f (Get-OperatorIdentity), $SecurityProfile.classification, (Get-SecurityFrameworkText -SecurityProfile $SecurityProfile)) 'OK'
}

function Get-ClassificationColumn {
    # ISM applicability columns of the catalogue: NC (non-classified, which includes plain OFFICIAL),
    # OS (OFFICIAL: Sensitive), P (PROTECTED), S (SECRET), TS (TOP SECRET).
    param([string]$Classification)
    switch -Regex ($Classification) {
        '^TOP' { return 'TS' }
        '^SECRET' { return 'S' }
        '^PROTECTED' { return 'P' }
        'Sensitive' { return 'OS' }
        default { return 'NC' }
    }
}

function Get-ServerClass {
    # The class in force: the server's own "; class:" entry on its group-file line, else the group's "# class:" directive.
    # 'internet-facing' switches on the shorter patch timeframes and its own application control check; anything else is a member.
    param([string]$Name)
    return (Get-ServerAttribute -Name $Name -Key 'class')
}

function Get-SecurityTailoring {
    $t = Read-CachedJson -Path (Get-TailoringPath) -Default { [pscustomobject]@{ rules = @() } }
    if (-not $t.PSObject.Properties['rules'] -or $null -eq $t.rules) { $t | Add-Member -NotePropertyName rules -NotePropertyValue @() -Force }
    $t.rules = @($t.rules)
    return $t
}

function Save-SecurityTailoring {
    param($Tailoring)
    $Tailoring.rules = @($Tailoring.rules)
    try { Save-ToolJson -Object $Tailoring -Path (Get-TailoringPath) } finally { Clear-JsonCache }
    Write-PatchLog ("Tailoring saved by {0}: {1} rule(s)" -f (Get-OperatorIdentity), @($Tailoring.rules).Count) 'OK'
}

function New-TailoringRule {
    param([string]$Check, [string]$Scope = 'all', [string]$Action = 'disable', [string]$Value = '', [string]$Reason = '', [string]$By = '', [string]$Date = '', [string]$Review = '')
    if (-not $By) { $By = Get-OperatorIdentity }
    if (-not $Date) { $Date = Get-Date -Format 'yyyy-MM-dd' }
    if (-not $Review) { $Review = (Get-Date).AddMonths(6).ToString('yyyy-MM-dd') }
    if ($Scope -match '^(group|server):(.+)$') { $Scope = $Matches[1].ToLower() + ':' + $Matches[2] } elseif ($Scope -match '^all$') { $Scope = 'all' }   # the kind in lower case, as the editor expects
    return [pscustomobject]@{ check = $Check; scope = $Scope; action = $Action; value = $Value; reason = $Reason; by = $By; date = $Date; review = $Review }
}

function Get-TailoringRules {
    # Rules that apply to one check on one server: scope 'all', 'group:<name>' or 'server:<name>'.
    # Most specific first (server, then group, then all), so a server's own rule wins over a fleet-wide one.
    # A server in more than one group gets the rules of each of its groups.
    # The server's rules are sorted into an index once and kept in the check-row cache under "Tailoring|<server>", so it
    # goes whenever the server's rows go (a new audit, a profile, tailoring, data-file or group change): every check row,
    # every settings row and every expected value asks for them - a pass over every rule each time was most of a cold row.
    param([string]$Id, [string]$Server)
    if (-not $script:CheckRowCache) { $script:CheckRowCache = @{} }
    $key = 'Tailoring|' + $Server
    $idx = $script:CheckRowCache[$key]
    if (-not $idx) {
        $idx = @{}
        $groupNames = @(foreach ($sg in @(Get-ServerGroups -Name $Server)) { [string]$sg.Name })
        foreach ($r in @((Get-SecurityTailoring).rules)) {
            $chk = [string]$r.check; if (-not $chk) { continue }
            $scope = [string]$r.scope
            $rank = -1   # 0 = the server's own rule, 1 = one of its groups', 2 = everyone's: most specific first
            if (-not $scope -or $scope -eq 'all') { $rank = 2 }
            elseif ($scope -match '^group:(.+)$') { if (@($groupNames) -contains $Matches[1]) { $rank = 1 } }
            elseif ($scope -match '^server:(.+)$') { if ($Server -ieq $Matches[1]) { $rank = 0 } }
            if ($rank -lt 0) { continue }
            if (-not $idx.ContainsKey($chk)) { $idx[$chk] = @{ 0 = (New-Object System.Collections.Generic.List[object]); 1 = (New-Object System.Collections.Generic.List[object]); 2 = (New-Object System.Collections.Generic.List[object]) } }
            $idx[$chk][$rank].Add($r)
        }
        $script:CheckRowCache[$key] = $idx
    }
    if (-not $idx.ContainsKey($Id)) { return @() }
    $e = $idx[$Id]
    return @($e[0].ToArray() + $e[1].ToArray() + $e[2].ToArray())
}

function Test-TailoringOverdue {
    # A rule is overdue when its review date has passed - or when it has no readable review date at all: a risk
    # decision without a review date never expires, which is exactly what the review date is there to prevent.
    param($Rule)
    $review = [string]$Rule.review
    if (-not $review) { return $true }
    try { return ([datetime]::ParseExact($review, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture) -lt (Get-Date).Date) } catch { return $true }
}

function Get-TailoredExpected {
    # The expected value a threshold rule sets for this server (most specific rule first).  An overdue threshold no
    # longer relaxes the check: the table's value applies again until the rule is reviewed.
    param([string]$Id, [string]$Server, [string]$Default)
    # an empty value is no threshold: it compared every server against "" and turned a compliant one red (R6-E-M6)
    foreach ($r in (Get-TailoringRules -Id $Id -Server $Server)) { if ([string]$r.action -eq 'threshold' -and $null -ne $r.value -and ([string]$r.value).Trim() -and -not (Test-TailoringOverdue -Rule $r)) { return [string]$r.value } }
    return $Default
}

# ---------------------------------------------------------------------
#  SecurityPolicy collector - RUNS ON THE SERVER.  Needs an administrator
#  (auditpol and secedit refuse otherwise); the failure is reported, not fatal.
#  Lines:  Audit:<subcategory>=<Inclusion Setting>
#          Sec:<name>=<value>           secedit [System Access]
#          Right:<privilege>=<sids>     secedit [Privilege Rights]
#          Reg:<leaf>=<value>           secedit [Registry Values]
#          LegacyAudit:<name>=<value>   secedit [Event Audit]
# ---------------------------------------------------------------------
$script:RemoteSecurityPolicyScript = {
    $ErrorActionPreference = 'Continue'
    $lines = New-Object System.Collections.Generic.List[string]
    $errors = @()
    try {
        $csv = (& auditpol.exe /get /category:* /r 2>&1) | Where-Object { $_ -and $_ -notmatch '^\s*$' } | ConvertFrom-Csv
        $n = 0
        foreach ($row in $csv) { if ($row.Subcategory) { $lines.Add("Audit:$($row.Subcategory)=$($row.'Inclusion Setting')"); $n++ } }
        if ($n -eq 0) { $errors += 'auditpol returned no rows (run as an administrator?)' }
    } catch { $errors += 'auditpol: ' + $_.Exception.Message }
    $tmp = Join-Path $env:TEMP ('secpol-' + [guid]::NewGuid().ToString('N') + '.inf')
    try {
        $null = & secedit.exe /export /cfg "$tmp" /quiet 2>&1
        if (Test-Path -LiteralPath $tmp) {
            $section = ''
            foreach ($line in (Get-Content -LiteralPath $tmp)) {
                if ($line -match '^\[(.+)\]\s*$') { $section = $Matches[1]; continue }
                if ($line -match '^([^=]+?)\s*=\s*(.*)$') {
                    $k = $Matches[1].Trim(); $v = $Matches[2].Trim()
                    switch ($section) {
                        'System Access'    { $lines.Add("Sec:$k=$v") }
                        'Privilege Rights' { $lines.Add("Right:$k=$v") }
                        'Registry Values'  { $leaf = ($k -split '\\')[-1]; $val = ($v -replace '^\d+,', '') -replace '^"(.*)"$', '$1'; $lines.Add("Reg:$leaf=$val") }
                        'Event Audit'      { $lines.Add("LegacyAudit:$k=$v") }
                    }
                }
            }
        } else { $errors += 'secedit export produced no file (run as an administrator?)' }
    } catch { $errors += 'secedit: ' + $_.Exception.Message }
    finally { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }   # the export holds the whole local policy - never left behind
    [pscustomobject]@{ Computer = $env:COMPUTERNAME; Lines = $lines.ToArray(); Count = $lines.Count; Errors = $errors }
}

function Get-ServerSecurityPolicy {
    param([Parameter(Mandatory = $true)][string[]]$ComputerName)
    $summary = { param($r) ('{0} policy values read{1}' -f $r.Count, $(if (@($r.Errors).Count -gt 0) { ' - ' + (@($r.Errors) -join '; ') } else { '' })) }
    return (Invoke-Collector -Name 'SecurityPolicy' -ScriptBlock $script:RemoteSecurityPolicyScript -ComputerName $ComputerName -Summary $summary)
}

function Invoke-SecurityAudit {
    # Everything the Security checks need, freshly collected.
    param([Parameter(Mandatory = $true)][string[]]$ComputerName)
    Get-ServerStatus -ComputerName $ComputerName | Out-Null
    Get-ServerInventory -ComputerName $ComputerName | Out-Null
    Get-ServerAgents -ComputerName $ComputerName | Out-Null
    Get-ServerSettings -ComputerName $ComputerName | Out-Null
    Get-ServerSecurityPolicy -ComputerName $ComputerName | Out-Null
    Get-ServerGpo -ComputerName $ComputerName | Out-Null   # which GPO sets what: the GPO recommendations page (45-Security-Gpo.ps1)
    Get-ServerLicensing -ComputerName $ComputerName | Out-Null   # activation, KMS, RD Licensing CALs, RD Session Hosts: the SEC-LIC checks (47-Licensing.ps1; reported by the Software console)
    Get-ServerRoles -ComputerName $ComputerName | Out-Null       # SQL Server, Certificate Services and DNS Server, where a server has them: the SEC-SQL, SEC-CA and SEC-DNS checks (49-ServerRoles.ps1)
    Get-ServerDirectory -ComputerName $ComputerName | Out-Null   # the domain controllers among them, and the domain on its PDC emulator: the SEC-ADC and SEC-AD checks (48-Directory.ps1)
    Clear-SecurityRowCache
}

# ---------------------------------------------------------------------
#  One-value checks from data\security-settings.psd1
# ---------------------------------------------------------------------
function Get-ExpectedForClassification {
    # The table's expected value for the network's classification: ExpectedAt = @{ S = '17'; TS = '20' } on an entry
    # replaces Expected on a SECRET or TOP SECRET network (the ISM asks more of higher classifications); else Expected.
    param($Def)
    $exp = [string]$Def.Expected
    $at = $null; if ($Def.PSObject.Properties['ExpectedAt'] -or ($Def -is [hashtable] -and $Def.ContainsKey('ExpectedAt'))) { $at = $Def.ExpectedAt }
    if ($at) {
        $col = Get-ClassificationColumn -Classification ([string](Get-SecurityProfile).classification)
        if ($col -and $at.Contains($col) -and $null -ne $at[$col]) { $exp = [string]$at[$col] }
    }
    return $exp
}

function Get-ExpectedPhrase {
    # What a setting is expected to be, in words - "expected at least 192", never the operator's short name ("ge 192"):
    # an audit row and the Settings table are read by people who do not know the table's operators.  -Bare leaves
    # "expected" off, for a column that is already headed Expected.
    param([string]$Op, [string]$Expected, [switch]$Bare)
    $text = "$Op $Expected"
    switch ($Op) {
        'eq'       { $text = $Expected; if ($Expected -eq '') { $text = 'empty' } }
        'ne'       { $text = "anything but $Expected" }
        'ge'       { $text = "at least $Expected" }
        'le'       { $text = "at most $Expected" }
        'between'  { $text = ($Expected -replace '^\s*(\S+?)\s*-\s*(\S+)\s*$', '$1 to $2') }
        'in'       { $text = "one of $Expected" }
        'contains' { $text = "to contain $Expected" }
        'subset'   { $text = "only $Expected" }
        'match'    { $text = "to match $Expected" }
        'report'   { return 'reported, not judged' }
    }
    if ($Bare) { return $text }
    return "expected $text"
}

function Get-WindowsDefaultText {
    # What Windows does while a setting is not configured, as data\gpo-guidance.psd1 records it for the check (Default:
    # "Windows default: off") - the one text the GPO recommendations and the audit rows both quote.  '' = not recorded.
    param([string]$Id)
    foreach ($e in @((Get-GpoGuidance).Settings)) { if ([string]$e.Check -eq $Id) { return [string]$e.Default } }
    return ''
}

function Test-SettingRule {
    param($Context, $Def)
    $key = [string]$Def.Key
    $has = $Context.S.ContainsKey($key)
    $actual = ''
    if ($has) { $actual = [string]$Context.S[$key] }
    $op = [string]$Def.Op
    $expected = Get-TailoredExpected -Id $Def.Id -Server $Context.Server -Default (Get-ExpectedForClassification -Def $Def)
    # a user right is a list of identifiers (*S-1-5-32-546): the row names the well-known ones (Guests), as the GPO
    # recommendations do - the comparison below still goes by the identifiers
    $shown = $actual; $expectedShown = $expected
    if ($key -like 'Right:*') { $shown = Format-SidList $actual; $expectedShown = Format-SidList $expected }
    $phrase = Get-ExpectedPhrase -Op $op -Expected $expectedShown
    if ($op -eq 'report') { if ($has) { return (Pass "$key = $shown (reported, no pass/fail)") } else { return (Warn "$key not collected") } }
    $notSet = (-not $has) -or ($actual -eq 'NotConfigured') -or ($actual -eq 'Unknown') -or ($actual -like 'ERROR:*')
    if ($notSet) {
        if ($actual -like 'ERROR:*') { return (Warn "could not read $key - $actual") }
        # 'Unknown' = the collector's query failed (a feature list DISM could not give, Device Guard not answering): the value
        # was NOT read - it is not "not configured", and no default applies to it
        if ($actual -eq 'Unknown') { return (Warn "could not read $key - the collector could not determine it") }
        # secedit exports only what is set: on a clean run a Right: or Reg: key that is absent WAS read - nobody holds the
        # right / the value is not configured.  Any other absent key was simply not collected, and that is never a Pass.
        $cleanPolicy = ($Context.SecurityPolicy -and $Context.SecurityPolicy.Reachable -and @($Context.SecurityPolicy.Errors).Count -eq 0 -and @($Context.SecurityPolicy.Lines).Count -gt 0)
        if (-not $has -and $key -like 'Right:*' -and $cleanPolicy) {
            if ($op -eq 'contains') { return (Fail "$key is assigned to no account; $phrase") }
            return (Pass "$key is assigned to no account")
        }
        if (-not $has -and -not ($key -like 'Reg:*' -and $cleanPolicy)) {
            # a policy value that is missing altogether usually means auditpol / secedit refused to run (not an administrator)
            $why = 'older OS, missing module or no right to read it'
            if ($key -match '^(Audit|Sec|Right|Reg|LegacyAudit):' -and $Context.SecurityPolicy -and @($Context.SecurityPolicy.Errors).Count -gt 0) { $why = @($Context.SecurityPolicy.Errors) -join '; ' }
            return (Warn "$key was not collected ($why); $phrase")
        }
        # From here the value was read, and it is not configured: it is judged by what Windows does then, and the row says
        # what that is (Get-WindowsDefaultText), so nobody has to guess whether "the OS default" means on or off.
        $default = Get-WindowsDefaultText -Id ([string]$Def.Id)
        if ($Def.NotConfiguredOk) { if ($default) { return (Pass "$key not configured - $default") }; return (Pass "$key not configured (the OS default meets the expectation)") }
        if ($op -eq 'eq' -and $expected -eq '') { return (Pass "$key is empty / not set") }
        if ($op -eq 'ne' -and $actual -ne 'Unknown') { return (Pass "$key not set / absent") }
        if (-not $default) { return (Warn "$key not configured - the OS default applies; $phrase") }
        # Unset = 'Fail': the default is a state this check fails when it is set outright (module logging off, LLMNR on), so
        # it fails unset too - on every Windows, or with UnsetOn only on those whose name matches.  Everything else stays a
        # Warn: the default meets the expectation in part, or is not documented for certain.
        $failsUnset = ([string]$Def.Unset -eq 'Fail')
        if ($failsUnset -and $Def.UnsetOn) { $failsUnset = ([string]$Context.S['OS.Caption'] -match [string]$Def.UnsetOn) }
        if ($failsUnset) { return (Fail "$key not configured - $default; $phrase") }
        return (Warn "$key not configured - $default; $phrase")
    }
    $num = 0.0; $isNum = [double]::TryParse($actual, [ref]$num)
    $expNum = 0.0; $expIsNum = [double]::TryParse($expected, [ref]$expNum)    # the expected value may come from a hand-written tailoring rule
    switch ($op) {
        'eq'       { if ($actual -ieq $expected) { return (Pass "$key = $shown") }; return (Fail "$key = $shown, $phrase") }
        'ne'       { if ($actual -ine $expected) { return (Pass "$key = $actual") }; return (Fail "$key = $actual, expected anything but $expected") }
        'ge'       { if (-not $expIsNum) { return (Warn "expected value '$expected' for $key is not a number (check the tailoring threshold or the data file)") }; if (-not $isNum) { return (Warn "$key = '$actual' is not a number") }; if ($num -ge $expNum) { return (Pass "$key = $actual") }; return (Fail "$key = $actual, expected at least $expected") }
        'le'       { if (-not $expIsNum) { return (Warn "expected value '$expected' for $key is not a number (check the tailoring threshold or the data file)") }; if (-not $isNum) { return (Warn "$key = '$actual' is not a number") }; if ($num -le $expNum) { return (Pass "$key = $actual") }; return (Fail "$key = $actual, expected at most $expected") }
        'between'  {
            $lo = 0.0; $hi = 0.0; $range = @($expected -split '-')
            if ($range.Count -ne 2 -or -not [double]::TryParse($range[0], [ref]$lo) -or -not [double]::TryParse($range[1], [ref]$hi)) { return (Warn "expected range '$expected' for $key is not written as low-high") }
            if (-not $isNum) { return (Warn "$key = '$actual' is not a number") }
            if ($num -ge $lo -and $num -le $hi) { return (Pass "$key = $actual") }; return (Fail "$key = $actual, expected $lo to $hi")
        }
        'in'       { $set = @($expected -split ';' | ForEach-Object { $_.Trim() }); if ($set -contains $actual) { return (Pass "$key = $actual") }; return (Fail "$key = $actual, expected one of $expected") }
        'contains' { if (([string]$actual).IndexOf([string]$expected, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { return (Pass "$key = $shown") }; return (Fail "$key = $shown, $phrase") }
        'subset'   {
            $allowed = @($expected -split ';' | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ })
            $members = @($actual -split '[,;]' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
            $extra = @($members | Where-Object { $allowed -notcontains $_.ToLower() })
            if ($extra.Count -eq 0) { return (Pass "$key = $shown") }
            $extraShown = ($extra -join ', '); if ($key -like 'Right:*') { $extraShown = Format-SidList ($extra -join ',') }
            return (Fail ("{0} = {1}; not allowed: {2} (allowed: {3})" -f $key, $shown, $extraShown, ($expectedShown -replace ';', ', ')))
        }
        'match'    { if ($actual -match $expected) { return (Pass "$key = $actual") }; return (Fail "$key = $actual, expected to match $expected") }
    }
    return (Warn "unknown operator '$op' in security-settings.psd1 for $($Def.Id)")
}

function Register-SecuritySettingChecks {
    $table = Get-SecuritySettingsTable
    foreach ($d in @($table.Settings)) {
        $def = $d
        $needs = @('Settings')
        if ([string]$def.Key -match '^(Audit|Sec|Right|Reg|LegacyAudit):') { $needs = @('SecurityPolicy') }
        $applies = 'all'; if ($def.ContainsKey('Applies') -and $def.Applies) { $applies = [string]$def.Applies }
        $ism = @([string]$def.Ism -split '[ ,;]+' | Where-Object { $_ })
        # the table entry travels with the check as Data; the test reads it back from $c.Check.Data
        New-Check -Id $def.Id -Console 'Security' -Group ([string]$def.Group) -Title ([string]$def.Title) -Ism $ism -ML ([int]$def.ML) -Severity ([string]$def.Severity) -Needs $needs -Data $def -Fix ([string]$def.Fix) -Applies $applies -Why ("{0}: {1}" -f $def.Key, (Get-ExpectedPhrase -Op ([string]$def.Op) -Expected ([string]$def.Expected))) `
            -Test { param($c) Test-SettingRule -Context $c -Def $c.Check.Data }
    }
}
Register-SecuritySettingChecks

# ---------------------------------------------------------------------
#  Code checks (several values, or logic the table cannot express)
# ---------------------------------------------------------------------
# ---- Controls the ISM asks for at SECRET and TOP SECRET only.  They cite controls whose catalogue columns are S / TS,
#      so Resolve-SecurityRow marks them "not applicable" on a PROTECTED (or lower) network and they come into force when
#      the Security profile says SECRET or TOP SECRET - the classification knob at work.  Their readings come from the
#      Settings collector (TLS.CipherSuites, TLS.EccCurves, Certs.RsaMinBits, Wireless.*, Bluetooth.*). ----
New-Check -Id 'SEC-CRY-02' -Console 'Security' -Group 'Cryptography' -Title 'Machine certificates use RSA keys of at least 3072 bits (SECRET and above)' -Ism 'ISM-1765' -ML 0 -Severity 'Medium' -Needs 'Settings' `
    -Why 'ISM-1765: on SECRET and TOP SECRET systems RSA keys for signatures and key transport are at least 3072 bits.' `
    -Test {
        param($c)
        $v = [string]$c.S['Certs.RsaMinBits']
        if (-not $v -or $v -eq 'Unknown' -or $v -like 'ERROR:*') { return (Warn 'the machine certificate store could not be read') }
        if ($v -eq 'none') { return (Pass 'no RSA certificate in the machine store') }
        $bits = 0; if (-not [int]::TryParse($v, [ref]$bits)) { return (Warn "the smallest RSA key size could not be read ('$v')") }
        if ($bits -ge 3072) { return (Pass "smallest RSA key in the machine store: $bits bits") }
        return (Fail "a machine certificate uses an RSA key of $bits bits (below 3072)")
    } -Fix 'Re-issue the certificate from the CA with a 3072- or 4096-bit key (certlm.msc > Personal > Certificates > All Tasks > Request New Certificate, or the template''s key size), then rebind the service that uses it.'

New-Check -Id 'SEC-CRY-03' -Console 'Security' -Group 'Cryptography' -Title 'TLS cipher suites: AES-256 with SHA-384 only (TOP SECRET)' -Ism 'ISM-1770', 'ISM-1768' -ML 0 -Severity 'Medium' -Needs 'Settings' `
    -Why 'ISM-1770 and ISM-1768: on TOP SECRET systems AES-192/256 and SHA-384/512 are used - every TLS suite the server offers must be AES-256 with SHA-384.' `
    -Test {
        param($c)
        $v = [string]$c.S['TLS.CipherSuites']
        if (-not $v -or $v -eq 'Unknown') { return (Warn 'the TLS cipher suite list could not be read (Get-TlsCipherSuite needs Server 2016 or later)') }
        $suites = @($v -split '[;\s]+' | Where-Object { $_ })
        $bad = @($suites | Where-Object { $_ -notmatch 'AES_256' -or $_ -notmatch 'SHA384' })
        if ($bad.Count -eq 0) { return (Pass ("{0} suite(s) offered, all AES-256 with SHA-384" -f $suites.Count)) }
        return (Fail ("{0} of {1} offered suite(s) are not AES-256 with SHA-384" -f $bad.Count, $suites.Count) -Items @($bad | Select-Object -First 12))
    } -Fix 'GPO: Computer Configuration > Administrative Templates > Network > SSL Configuration Settings > SSL Cipher Suite Order = the AES-256 GCM SHA384 suites only (TLS_AES_256_GCM_SHA384, TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384, TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384), or Disable-TlsCipherSuite for each of the others. Test every TLS client of the server first.'

New-Check -Id 'SEC-CRY-04' -Console 'Security' -Group 'Cryptography' -Title 'TLS cipher suites: SHA-256 or stronger, no NULL, RC4 or 3DES (SECRET)' -Ism 'ISM-1767' -ML 0 -Severity 'Medium' -Needs 'Settings' `
    -Why 'ISM-1767: on SECRET systems SHA-2 hashing uses at least 256 bits - a TLS suite with SHA-1, no encryption, RC4 or 3DES must not be offered.' `
    -Test {
        param($c)
        $v = [string]$c.S['TLS.CipherSuites']
        if (-not $v -or $v -eq 'Unknown') { return (Warn 'the TLS cipher suite list could not be read (Get-TlsCipherSuite needs Server 2016 or later)') }
        $suites = @($v -split '[;\s]+' | Where-Object { $_ })
        $bad = @($suites | Where-Object { $_ -match 'NULL|RC4|3DES|_MD5' -or $_ -match '_SHA$' })
        if ($bad.Count -eq 0) { return (Pass ("{0} suite(s) offered, all SHA-256 or stronger with real encryption" -f $suites.Count)) }
        return (Fail ("{0} of {1} offered suite(s) use SHA-1, NULL, RC4 or 3DES" -f $bad.Count, $suites.Count) -Items @($bad | Select-Object -First 12))
    } -Fix 'GPO: Computer Configuration > Administrative Templates > Network > SSL Configuration Settings > SSL Cipher Suite Order without the *_SHA, *_NULL_*, RC4 and 3DES suites, or Disable-TlsCipherSuite for each. Test every TLS client of the server first.'

New-Check -Id 'SEC-CRY-05' -Console 'Security' -Group 'Cryptography' -Title 'TLS elliptic curves: NIST P-256/P-384/P-521 only (SECRET), P-384/P-521 only (TOP SECRET)' -Ism 'ISM-1761', 'ISM-1763', 'ISM-1762', 'ISM-1764' -ML 0 -Severity 'Medium' -Needs 'Settings' `
    -Why 'ISM-1761/1763 (SECRET) and ISM-1762/1764 (TOP SECRET): ECDH and ECDSA use the NIST P-256 (SECRET only), P-384 or P-521 curves - curve25519 and the brainpool curves are not ASD-approved.' `
    -Test {
        param($c)
        $v = [string]$c.S['TLS.EccCurves']
        if (-not $v -or $v -eq 'Unknown') { return (Warn 'the TLS curve list could not be read (Get-TlsEccCurve needs Server 2016 or later)') }
        $curves = @($v -split '[;\s]+' | Where-Object { $_ })
        $col = Get-ClassificationColumn -Classification ([string](Get-SecurityProfile).classification)
        $allowed = @('NistP256', 'NistP384', 'NistP521'); if ($col -eq 'TS') { $allowed = @('NistP384', 'NistP521') }
        $bad = @($curves | Where-Object { $allowed -notcontains $_ })
        if ($bad.Count -eq 0) { return (Pass ("curves offered: {0}" -f ($curves -join ', '))) }
        return (Fail ("{0} offered curve(s) outside {1}: {2}" -f $bad.Count, ($allowed -join '/'), ($bad -join ', ')))
    } -Fix 'GPO: Computer Configuration > Administrative Templates > Network > SSL Configuration Settings > ECC Curve Order = NistP384, NistP521 (and NistP256 on SECRET), or Disable-TlsEccCurve curve25519. Test every TLS client of the server first.'

New-Check -Id 'SEC-WLS-01' -Console 'Security' -Group 'Platform protection' -Title 'No Wi-Fi or Bluetooth radio on the server (SECRET and above)' -Ism 'ISM-0225', 'ISM-0829' -ML 0 -Severity 'High' -Needs 'Settings' `
    -Why 'ISM-0225 / ISM-0829: unauthorised RF devices are kept out of SECRET and TOP SECRET areas, and measures detect them - a server with a Wi-Fi or Bluetooth radio is one.' `
    -Test {
        param($c)
        $wifi = [string]$c.S['Wireless.Adapters']; $bt = [string]$c.S['Bluetooth.Devices']; $svc = [string]$c.S['Wireless.WlanSvc']
        if (-not $wifi -or $wifi -eq 'Unknown' -or $bt -eq 'Unknown') { return (Warn 'the network adapters or the devices could not be read') }   # "could not be read": Test-UnreadEvidence keeps it out of the figures (R6-E-M2)
        $nw = 0; $nb = 0; [void][int]::TryParse($wifi, [ref]$nw); [void][int]::TryParse($bt, [ref]$nb)
        if ($nw -gt 0 -or $nb -gt 0) { return (Fail ("{0} Wi-Fi adapter(s) and {1} Bluetooth device(s) present" -f $nw, $nb)) }
        if ($svc -match '^(Automatic|Manual)/Running') { return (Warn "no radio found, but the WLAN AutoConfig service is running ($svc)") }
        return (Pass ("no Wi-Fi adapter, no Bluetooth device (WLAN service: {0})" -f $(if ($svc) { $svc } else { 'absent' })))
    } -Fix 'Remove or disable the radio in firmware or Device Manager; disable the WLAN AutoConfig service (Set-Service WlanSvc -StartupType Disabled, under a change record) or remove the Wireless LAN Service feature.'

New-Check -Id 'SEC-OS-07' -Console 'Security' -Group 'Operating system' -Title 'Operating system still supported by the vendor' -Ism 'ISM-1501' -ML 1 -Severity 'High' -Needs 'Status' `
    -Test {
        param($c)
        $major = 0; [void][int]::TryParse(($c.Status.Build -split '\.')[0], [ref]$major)
        $pp = Import-ToolData -Name 'product-patches.psd1'
        $entry = $null; if ($pp) { $entry = @($pp.WindowsSupport | Where-Object { [int]$_.Build -eq $major }) | Select-Object -First 1 }
        if (-not $entry) { return (NotAssessable "build $major is not in data\product-patches.psd1 WindowsSupport") }
        $end = [datetime]::ParseExact($entry.EndOfSupport, 'yyyy-MM-dd', $null)
        $days = [int]($end - (Get-Date)).TotalDays
        if ($days -lt 0) { return (Fail "$($entry.Name) support ended $($entry.EndOfSupport) ($(-$days) days ago)") }
        if ($days -lt 180) { return (Warn "$($entry.Name) support ends $($entry.EndOfSupport) (in $days days)") }
        return (Pass "$($entry.Name) supported until $($entry.EndOfSupport)")
    } -Fix 'Plan the upgrade or replacement before the end-of-support date (ISM-1501); Extended Security Updates are a stopgap, not compliance.'

New-Check -Id 'SEC-OS-08' -Console 'Security' -Group 'Operating system' -Title 'Latest or previous operating system release' -Ism 'ISM-1407' -ML 3 -Severity 'Medium' -Needs 'Status' `
    -Test {
        param($c)
        $major = 0; [void][int]::TryParse(($c.Status.Build -split '\.')[0], [ref]$major)
        if ($major -in 26100, 20348) { return (Pass "build $major is Server 2025 or 2022 (latest / previous release)") }
        if ($major -gt 0) { return (Fail "build $major is older than the previous Server release (2022)") }
        return (Warn 'the Windows build could not be read')   # "could not be read": not counted as non-compliant (R6-E-M2)
    } -Fix 'ISM-1407: run the latest or the previous release of the operating system. Plan the migration.'

New-Check -Id 'SEC-OS-09' -Console 'Security' -Group 'Operating system' -Title 'Internet Explorer 11 disabled or removed' -Ism 'ISM-1654' -ML 1 -Severity 'Medium' -Needs 'Settings' `
    -Test {
        param($c)
        $feat = [string]$c.S['Feature:IE11']; $pol = [string]$c.S['IE11.DisabledByPolicy']
        if ($feat -in 'Disabled', 'DisabledWithPayloadRemoved', 'Absent') { return (Pass "IE11 feature state: $feat") }
        if ($pol -eq '1') { return (Pass 'IE11 disabled by policy (DisableInternetExplorerApp = 1)') }
        if ($feat -eq 'Unknown' -or -not $feat) { return (Warn "IE11 feature state could not be read; policy value '$pol'") }
        return (Fail "IE11 feature state $feat and not disabled by policy")
    } -Fix 'Disable-WindowsOptionalFeature -Online -FeatureName Internet-Explorer-Optional-amd64  or GPO: Admin Templates > Windows Components > Internet Explorer > Disable Internet Explorer 11 as a standalone browser = Enabled'

function Get-AppControlState {
    # Shared by the application-control checks: @{ Mode = 'Enforced'|'Audit'|'None'|'Unknown'; Text; Scripts;
    # Installers; Logs }
    param($c)
    $exe = [string]$c.S['AppLocker.Exe']; $msi = [string]$c.S['AppLocker.Msi']; $scr = [string]$c.S['AppLocker.Script']; $dll = [string]$c.S['AppLocker.Dll']
    $umci = [string]$c.S['DeviceGuard.UsermodeCodeIntegrity']
    $r = @{ Mode = 'None'; Text = ''; Scripts = $false; Installers = $false; Logs = $false }
    if ($umci -eq '2') { $r.Mode = 'Enforced'; $r.Text = "WDAC user-mode code integrity enforced ($($c.S['WDAC.PolicyFiles']) policy files)"; $r.Scripts = $true; $r.Installers = $true; $r.Logs = $true; return $r }
    if ($umci -eq '1') { $r.Mode = 'Audit'; $r.Text = 'WDAC user-mode code integrity in AUDIT mode'; return $r }
    # AppLocker could not be read (and WDAC is not on): Unknown, never "no application control" - the checks Warn (R6-E-M3)
    if ([string]$c.S['AppLocker.Service'] -like 'ERROR*') { $r.Mode = 'Unknown'; $r.Text = 'the application control state could not be read: ' + ([string]$c.S['AppLocker.Service']).Substring(7); return $r }
    $parts = @("Exe=$exe", "Msi=$msi", "Script=$scr", "Dll=$dll")
    $r.Text = 'AppLocker ' + ($parts -join ', ') + ", service $($c.S['AppLocker.Service'])"
    if ($exe -like 'Enabled;*' -and $exe -notlike '*;0 rules') { $r.Mode = 'Enforced' }
    elseif ($exe -like 'AuditOnly;*') { $r.Mode = 'Audit' }
    $r.Scripts = ($scr -like 'Enabled;*' -and $scr -notlike '*;0 rules')
    $r.Installers = ($msi -like 'Enabled;*' -and $msi -notlike '*;0 rules')
    $r.Logs = ([string]$c.S['AppLocker.Log.EXEandDLL'] -eq 'True')
    return $r
}

New-Check -Id 'SEC-AC-01' -Console 'Security' -Group 'Application control' -Title 'Application control on internet-facing servers' -Ism 'ISM-1490' -ML 2 -Severity 'High' -Needs 'Settings' -Applies 'internet-facing' `
    -Test { param($c) $s = Get-AppControlState $c; if ($s.Mode -eq 'Unknown') { return (Warn $s.Text) }; if ($s.Mode -eq 'Enforced') { return (Pass $s.Text) }; if ($s.Mode -eq 'Audit') { return (Warn $s.Text) }; return (Fail "no application control enforced: $($s.Text)") } `
    -Fix 'AppLocker (GPO: Security Settings > Application Control Policies > AppLocker, enforce Executable, Windows Installer, Script, DLL rules) or WDAC (Set-CIPolicy, enforced). ASD publishes recommended rules.'

New-Check -Id 'SEC-AC-02' -Console 'Security' -Group 'Application control' -Title 'Application control on servers' -Ism 'ISM-1656' -ML 3 -Severity 'Medium' -Needs 'Settings' `
    -Test { param($c) $s = Get-AppControlState $c; if ($s.Mode -eq 'Unknown') { return (Warn $s.Text) }; if ($s.Mode -eq 'Enforced') { return (Pass $s.Text) }; if ($s.Mode -eq 'Audit') { return (Warn $s.Text) }; return (Fail "no application control enforced: $($s.Text)") } `
    -Fix 'AppLocker or WDAC enforced (see SEC-AC-01). ISM-1656 asks for it on the servers that are not internet-facing too.'

New-Check -Id 'SEC-AC-03' -Console 'Security' -Group 'Application control' -Title 'Application control covers scripts and installers' -Ism 'ISM-1657' -ML 1 -Severity 'Medium' -Needs 'Settings' `
    -Test { param($c) $s = Get-AppControlState $c; if ($s.Mode -eq 'Unknown') { return (Warn $s.Text) }; if ($s.Mode -eq 'None') { return (Fail 'no application control at all') }; if ($s.Scripts -and $s.Installers) { return (Pass "scripts and installers covered ($($s.Mode))") }; return (Fail "scripts covered: $($s.Scripts), installers covered: $($s.Installers) - $($s.Text)") } `
    -Fix 'Add enforced AppLocker Script and Windows Installer rule collections (ISM-1657 lists executables, libraries, scripts, installers, compiled HTML, HTML applications, control panel applets).'

New-Check -Id 'SEC-AC-04' -Console 'Security' -Group 'Application control' -Title 'Application control events logged' -Ism 'ISM-1660' -ML 2 -Severity 'Low' -Needs 'Settings' `
    -Test { param($c) $s = Get-AppControlState $c; if ($s.Mode -eq 'Unknown') { return (Warn $s.Text) }; if ($s.Mode -eq 'None') { return (NotApplicable 'no application control to log') }; if ($s.Logs) { return (Pass 'AppLocker / Code Integrity event logs enabled') }; return (Warn 'AppLocker EXE and DLL log is disabled') } `
    -Fix 'wevtutil sl "Microsoft-Windows-AppLocker/EXE and DLL" /e:true  (and MSI and Script); forward both to the central log.'

New-Check -Id 'SEC-AV-01' -Console 'Security' -Group 'Malware defence' -Title 'Antivirus with real-time protection and current signatures' -Ism 'ISM-1417' -Severity 'High' -Needs 'Settings' `
    -Test {
        param($c)
        $rt = [string]$c.S['Defender.RealTime']; $age = [string]$c.S['Defender.SignatureAgeDays']; $mode = [string]$c.S['Defender.Mode']
        $agents = @(); if ($c.Agents -and $c.Agents.Reachable) { $agents = Get-AgentRows -Server $c.Server }
        $third = @($agents | Where-Object { $_.Installed -and $_.Running -and $_.Name -match 'Trellix Endpoint|CrowdStrike' })
        if ($third.Count -gt 0) { return (Pass ("{0} third-party endpoint agent(s) running" -f $third.Count) -Items @($third | ForEach-Object { "$($_.Name) $($_.Version) running" })) }
        if ($rt -eq 'True' -and $mode -ne 'Passive') {
            $a = 0
            if (-not [int]::TryParse($age, [ref]$a)) { return (Warn "Defender real-time on, but the signature age could not be read ('$age')") }
            if ($a -le 1) { return (Pass "Defender real-time on, signatures $a day(s) old, mode $mode") }
            return (Fail "Defender real-time on but signatures are $age day(s) old")
        }
        # what was not read is not "absent" (R6-E-M4): the Defender state, or the agents scan, missing = Warn, never Fail
        if ([string]$c.S['Defender.Installed'] -like 'ERROR*') { return (Warn ('the Defender state could not be read: ' + ([string]$c.S['Defender.Installed']).Substring(7))) }
        if (-not $c.Agents -or -not $c.Agents.Reachable) { return (Warn "Defender real-time protection is '$rt' (mode $mode), and the agents were not read - a third-party antivirus cannot be ruled out; check health (Agents) and audit again") }
        if ([string]$c.S['Defender.Installed'] -ne 'True') { return (Fail 'Defender not present and no third-party antivirus agent detected') }
        return (Fail "Defender real-time protection is '$rt' (mode $mode) and no third-party antivirus agent is running")
    } -Fix 'Enable real-time protection (Set-MpPreference -DisableRealtimeMonitoring $false) and signature updates, or confirm the third-party agent (data\soe-agents.psd1 names it) is installed and running.'

New-Check -Id 'SEC-AV-02' -Console 'Security' -Group 'Malware defence' -Title 'Endpoint detection and response (HIPS/EDR) present' -Ism 'ISM-1034' -Severity 'Medium' -Needs 'Settings', 'Inventory' `
    -Test {
        param($c)
        $agents = @(); if ($c.Agents -and $c.Agents.Reachable) { $agents = Get-AgentRows -Server $c.Server }
        $edr = @($agents | Where-Object { $_.Installed -and $_.Running -and $_.Name -match 'Trellix Endpoint|CrowdStrike|Rapid7|Qualys' })
        if ($edr.Count -gt 0) { return (Pass (($edr | ForEach-Object { $_.Name }) -join ', ')) }
        $sense = @($c.Inventory.Services | Where-Object { $_ -like 'Sense|*' -and $_ -like '*|Running|*' })
        if ($sense.Count -gt 0) { return (Pass 'Microsoft Defender for Endpoint (Sense) running') }
        return (Warn 'no EDR agent detected (only antivirus); ISM-1034 asks for HIPS/EDR on critical and high-value servers')
    } -Fix 'Onboard the server to Defender for Endpoint or deploy the EDR agent of your platform; add its detection rule to data\soe-agents.psd1.'

New-Check -Id 'SEC-FW-01' -Console 'Security' -Group 'Firewall' -Title 'Windows Firewall on for every profile, inbound blocked by default' -Ism 'ISM-1416' -Severity 'High' -Needs 'Settings' `
    -Test {
        param($c)
        $bad = @(); $text = @(); $unread = @()
        foreach ($p in 'Domain', 'Private', 'Public') {
            $v = [string]$c.S["Firewall.$p"]; $text += "$p $v"
            if (-not $v -or $v -like 'ERROR:*') { $unread += $p; continue }
            # DefaultInboundAction "NotConfigured" means no explicit policy - the Windows default, which is Block
            if ($v -notlike 'Enabled=True*' -or ($v -notlike '*Inbound=Block*' -and $v -notlike '*Inbound=NotConfigured*')) { $bad += $p }
        }
        if ($unread.Count -gt 0) { return (Warn ("firewall profile(s) {0} could not be read" -f ($unread -join ', ')) -Items $text) }
        if ($bad.Count -eq 0) { return (Pass 'all three profiles enabled with inbound Block' -Items $text) }
        return (Fail ("profile(s) {0} not enabled with inbound Block" -f ($bad -join ', ')) -Items $text)
    } -Fix 'GPO: Windows Defender Firewall with Advanced Security > each profile: Firewall state On, Inbound connections Block; allow only the ports the server serves.'

New-Check -Id 'SEC-CRD-01' -Console 'Security' -Group 'Credentials' -Title 'Local administrator password managed by LAPS' -Ism 'ISM-1685' -ML 2 -Severity 'High' -Needs 'Settings' -Applies 'member' `
    -Test { param($c) if ([string]$c.S['LAPS.Managed'] -eq 'True') { return (Pass "LAPS: Windows LAPS backup directory $($c.S['LAPS.Windows.BackupDirectory']) / legacy AdmPwd $($c.S['LAPS.Legacy.Enabled'])") }; return (Fail 'neither Windows LAPS nor legacy LAPS is configured') } `
    -Fix 'Deploy Windows LAPS (GPO: System > LAPS > Configure password backup directory = Active Directory) so every local administrator password is unique and rotated (ISM-1685).'

New-Check -Id 'SEC-CRD-02' -Console 'Security' -Group 'Credentials' -Title 'Local Administrators group membership' -Ism 'ISM-1508' -ML 3 -Severity 'High' -Needs 'Settings' `
    -Test {
        param($c)
        $raw = [string]$c.S['LocalAdmins']
        if ($raw -like 'ERROR:*') { return (Warn ('the Administrators group could not be read - ' + $raw.Substring(7).Trim())) }
        $members = @(($raw -split ';') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
        if ($members.Count -eq 0) { return (Warn 'the members of the Administrators group could not be read (the group always holds at least the built-in Administrator)') }   # "could not be read": kept out of the compliance figures (Test-UnreadEvidence)
        # judged on the name after the last backslash: the collector gives NT AUTHORITY\Authenticated Users,
        # CORP\Domain Computers ...
        $broad = @('Everyone', 'Authenticated Users', 'Users', 'Domain Users', 'Domain Computers', 'INTERACTIVE', 'NETWORK', 'ANONYMOUS LOGON', 'Guests', 'Domain Guests')
        $bad = @($members | Where-Object { $broad -contains ($_ -split '\\')[-1] })
        if ($bad.Count -gt 0) { return (Fail "broad groups in Administrators: $($bad -join ', ') (all members: $($members -join ', '))") }
        if ($members.Count -gt 10) { return (Warn "$($members.Count) members: $($members -join ', ')") }
        return (Pass "$($members.Count) members: $($members -join ', ')")
    } -Fix 'Remove broad groups; keep Administrators, the domain server-admins group and the LAPS-managed local account. Use dedicated privileged accounts (ISM-0445).'

New-Check -Id 'SEC-CRD-03' -Console 'Security' -Group 'Credentials' -Title 'Built-in Administrator is disabled (an account of your own is used instead)' -Ism 'ISM-0383' -Severity 'Medium' -Needs 'Settings' `
    -Why 'The built-in Administrator is the same account on every Windows server - the same identifier (-500) whatever it is renamed to - so it is the first one an attacker tries. The ISM has default accounts changed, disabled or removed: local administration runs on an account of your own (its name does not matter) and the built-in one is disabled.' `
    -Test {
        param($c)
        $name = [string]$c.S['Administrator.Name']; $on = [string]$c.S['Administrator.Enabled']
        $onDc = ([string]$c.S['IsDomainController'] -eq 'True' -or [string]$c.S['LocalAccounts.Read'] -eq 'DomainController')
        if ($onDc) {
            # a domain controller has no local accounts: the account is the domain's own built-in Administrator, read with
            # the domain on its PDC emulator (the Directory collector's Admin500: name|enabled|password days|logon days)
            $a = ([string]$c.S['AD.Admin500']) -split '\|'
            if ($a.Count -ge 2 -and $a[0] -and $a[0] -notlike 'ERROR:*') { $name = $a[0]; $on = $(if ($a[1] -eq '1') { 'True' } else { 'False' }) }
            if (-not $name -and [string]$c.S['AD.IsPdc'] -eq 'False') { return (NotApplicable ('the domain''s built-in Administrator is judged once for the domain, on the domain controller that holds its PDC emulator role ({0})' -f $(if ($c.S['AD.Pdc']) { [string]$c.S['AD.Pdc'] } else { 'not named' }))) }
            if (-not $name) { return (Warn 'the domain''s built-in Administrator (identifier -500) was not read - audit the domain controller again: the directory is read there from version 2.3 on') }
        }
        if (-not $name) { return (Warn 'built-in Administrator (identifier -500) not read') }
        $called = "'$name'"; if ($name -ne 'Administrator') { $called = "'$name', renamed" }
        if ($onDc) {
            # the domain's break glass account - renamed is enough there
            if ($on -eq 'False') { return (Pass "the domain's built-in Administrator ($called) is disabled") }
            if ($name -ne 'Administrator') { return (Pass "the domain's built-in Administrator is renamed to '$name' (enabled)") }
            return (Warn "the domain's built-in Administrator is enabled and still named 'Administrator'")
        }
        # a member or stand-alone server: enabled is the finding, whatever the account is called.  The accounts used in
        # its place are named where the local users were read (a result from before 2.3 has no such list)
        $instead = ''
        $la = Get-LocalAccounts -Settings $c.S
        if ($la.Read -eq 'OK') {
            $own = @($la.Users | Where-Object { $_.Enabled -and $_.Admin -and [string]$_.Rid -ne '500' } | ForEach-Object { [string]$_.Name })
            if ($own.Count -gt 0) { $instead = ('; local administrator account(s) of your own: {0}' -f ($own -join ', ')) } else { $instead = '; no other enabled local administrator account' }
        }
        if ($on -eq 'False') { return (Pass ("the built-in Administrator ($called) is disabled" + $instead)) }
        if ($name -ne 'Administrator') { return (Fail ("the built-in Administrator is ENABLED under the name '$name' - a rename does not change which account it is (identifier -500)" + $instead)) }
        return (Fail ('the built-in Administrator is ENABLED' + $instead))
    } -Fix 'Give the server a local administrator account of your own (any name) and put it under Windows LAPS (GPO: System > LAPS > Name of administrator account to manage). Only then: GPO Security Options > Accounts: Administrator account status = Disabled. A rename alone leaves the built-in account in use. On a domain controller the account is the domain''s break glass account: rename it and keep its password managed (ISM-1953).'

New-Check -Id 'SEC-CRD-04' -Console 'Security' -Group 'Credentials' -Title 'Services do not run as plain domain user accounts' -Ism 'ISM-1619' -Severity 'Low' -Needs 'Inventory' `
    -Test {
        param($c)
        $plain = @()
        $localName = ''; if ($c.Inventory -and $c.Inventory.Computer) { $localName = [string]$c.Inventory.Computer } else { $localName = ([string]$c.Server -split '\.')[0] }
        foreach ($line in @($c.Inventory.Services)) {
            $f = $line -split '\|'; if ($f.Count -lt 5) { continue }
            $acct = $f[4]
            $isLocal = ($acct -like '.\*') -or ($localName -and $acct -like ($localName + '\*'))
            $isDomain = ($acct -match '^[^\\]+\\[^\\]+$' -and $acct -notmatch '^(NT AUTHORITY|NT SERVICE)\\' -and -not $isLocal) -or ($acct -match '^[^@\\\s]+@[^@\s]+$')
            if ($isDomain -and $acct -notmatch '\$$' -and $acct -notmatch '\$@') { $plain += "$($f[0]) ($acct)" }
        }
        if ($plain.Count -eq 0) { return (Pass 'no service runs as a plain domain user account') }
        return (Warn ("{0} service(s) on plain domain accounts (gMSA expected, ISM-1619)" -f $plain.Count) -Items $plain)
    } -Fix 'Create group Managed Service Accounts (New-ADServiceAccount) and point the services at them; a gMSA name ends with $ and needs no password management.'

# ---------------------------------------------------------------------
#  LOCAL ACCOUNTS (SEC-ACC-*): the server's own users and groups, as the
#  Settings collector lists them (LocalUsers, LocalGroups - ADSI, no module
#  loaded; Get-LocalAccounts in 30-Console-Health.ps1 makes objects of
#  them).  Not on a domain controller: it has no local accounts, and its
#  directory is a different audit.  The built-in Administrator itself is
#  judged by SEC-CRD-03 (enabled = a finding, whatever it is called) and
#  SEC-CRD-01 (LAPS); the age of its password, like that of every other
#  local administrator account, by SEC-ACC-06.
#  A list that was not read is never a pass (Get-LocalAccountsUnread).
# ---------------------------------------------------------------------
New-Check -Id 'SEC-ACC-01' -Console 'Security' -Group 'Local accounts' -Title 'Guest and the other default accounts are disabled' -Ism 'ISM-0383' -Severity 'High' -Needs 'Settings' -Applies 'member' `
    -Why 'Guest, DefaultAccount and WDAGUtilityAccount exist on every Windows server under the same name and well-known identifier; enabled, one of them is an account nobody owns.' `
    -Test {
        param($c)
        $la = Get-LocalAccounts -Settings $c.S
        if ($la.Read -ne 'OK') { return (Get-LocalAccountsUnread $la.Read) }
        $known = @{ '501' = 'Guest'; '503' = 'DefaultAccount'; '504' = 'WDAGUtilityAccount' }
        $items = @(); $on = @()
        foreach ($u in @($la.Users | Where-Object { $known.ContainsKey([string]$_.Rid) })) {
            $what = $known[[string]$u.Rid]; $shown = [string]$u.Name
            if ($shown -ne $what) { $shown = ('{0} (the {1} account, renamed)' -f $u.Name, $what) }
            $items += ('{0}, identifier -{1}: {2}' -f $shown, $u.Rid, $(if ($u.Enabled) { 'ENABLED' } else { 'disabled' }))
            if ($u.Enabled) { $on += $u.Name }
        }
        if ($on.Count -gt 0) { return (Fail ('enabled: {0}' -f ($on -join ', ')) -Items $items) }
        if ($items.Count -eq 0) { return (Pass 'none of Guest, DefaultAccount and WDAGUtilityAccount is on this server') }
        return (Pass ('{0} default account(s), each disabled' -f $items.Count) -Items $items)
    } -Fix 'Disable the account: GPO Security Options > Accounts: Guest account status = Disabled; for the others, Computer Management > Local Users and Groups > the account > Account is disabled (a change - use a change record).'

New-Check -Id 'SEC-ACC-02' -Console 'Security' -Group 'Local accounts' -Title 'Every enabled local account must have a password' -Ism 'ISM-0421', 'ISM-1557', 'ISM-0422' -Severity 'High' -Needs 'Settings' -Applies 'member' `
    -Why 'An account marked "password not required" may have an empty password whatever the password policy says: the minimum length does not apply to it.' `
    -Test {
        param($c)
        $la = Get-LocalAccounts -Settings $c.S
        if ($la.Read -ne 'OK') { return (Get-LocalAccountsUnread $la.Read) }
        $on = @($la.Users | Where-Object { $_.Enabled })
        $bad = @($on | Where-Object { -not $_.PasswordRequired })
        if ($bad.Count -eq 0) { return (Pass ('{0} enabled local account(s), each must have a password' -f $on.Count)) }
        return (Fail ('{0} enabled local account(s) may have an empty password ("password not required")' -f $bad.Count) -Items @($bad | ForEach-Object { [string]$_.Name }))
    } -Fix 'On the server: net user <name> /passwordreq:yes, then give the account a password that meets the policy - or disable it (a change - use a change record).'

New-Check -Id 'SEC-ACC-03' -Console 'Security' -Group 'Local accounts' -Title 'Local administrator accounts are in use (an inactive one is disabled)' -Ism 'ISM-1648' -ML 2 -Severity 'Medium' -Needs 'Settings' -Applies 'member' `
    -Why 'A local administrator account nobody logs on with is privileged access nobody would miss - or notice being used. The ISM disables privileged access after 45 days of inactivity.' `
    -Test {
        param($c)
        $la = Get-LocalAccounts -Settings $c.S
        if ($la.Read -ne 'OK') { return (Get-LocalAccountsUnread $la.Read) }
        $days = [int]$script:Config.LocalAccountInactiveDays
        # the built-in Administrator (-500) is not meant to be used at all: SEC-CRD-03 calls it out when it is enabled
        $adm = @($la.Users | Where-Object { $_.Enabled -and $_.Admin -and [string]$_.Rid -ne '500' })
        $idle = @(); $items = @()
        foreach ($u in $adm) {
            $why = Get-LocalAccountIdle -User $u -Days $days
            if ($why) { $idle += $u; $items += ('{0}: {1}' -f $u.Name, $why) }
            elseif ($null -ne $u.LastLogonDays) { $items += ('{0}: in use (last logon {1} day(s) ago)' -f $u.Name, $u.LastLogonDays) }
            else { $items += ('{0}: new (not logged on yet, its password was set {1} day(s) ago)' -f $u.Name, $u.PasswordAgeDays) }
        }
        if ($adm.Count -eq 0) { return (Pass 'no enabled local administrator account besides the built-in one') }
        if ($idle.Count -eq 0) { return (Pass ('{0} enabled local administrator account(s), each used within {1} days' -f $adm.Count, $days) -Items $items) }
        return (Warn ('{0} of {1} enabled local administrator account(s) inactive for more than {2} days' -f $idle.Count, $adm.Count, $days) -Items $items)
    } -Fix 'Disable the account (it can be enabled again when it is needed), or record in the tailoring why it stays: a break glass account whose password a password manager holds is such a reason.'

New-Check -Id 'SEC-ACC-04' -Console 'Security' -Group 'Local accounts' -Title 'Other local accounts are in use (an inactive one is disabled)' -Ism 'ISM-1404' -Severity 'Medium' -Needs 'Settings' -Applies 'member' `
    -Why 'An enabled local account that has not logged on for weeks is usually left over from a product, a project or a person. The ISM disables unprivileged access after 45 days of inactivity.' `
    -Test {
        param($c)
        $la = Get-LocalAccounts -Settings $c.S
        if ($la.Read -ne 'OK') { return (Get-LocalAccountsUnread $la.Read) }
        $days = [int]$script:Config.LocalAccountInactiveDays
        $std = @($la.Users | Where-Object { $_.Enabled -and -not $_.Admin -and [string]$_.Rid -notin '500', '501', '503', '504' })
        $idle = @(); $items = @()
        foreach ($u in $std) { $why = Get-LocalAccountIdle -User $u -Days $days; if ($why) { $idle += $u; $items += ('{0}: {1}' -f $u.Name, $why) } }
        if ($std.Count -eq 0) { return (Pass 'no enabled local account besides the administrators and the built-in ones') }
        if ($idle.Count -eq 0) { return (Pass ('{0} enabled local account(s) without administrator rights, each used within {1} days' -f $std.Count, $days)) }
        return (Warn ('{0} of {1} enabled local account(s) inactive for more than {2} days' -f $idle.Count, $std.Count, $days) -Items $items)
    } -Fix 'Disable the account, and delete it once nothing has missed it. An account a service runs as logs on when the service starts: one that is inactive runs nothing.'

New-Check -Id 'SEC-ACC-05' -Console 'Security' -Group 'Local accounts' -Title 'No shared local accounts on a domain member' -Ism 'ISM-0415' -Severity 'Low' -Needs 'Settings' -Applies 'member' `
    -Why 'On a domain member people and services log on with domain accounts. A local account besides the administrator ones belongs to no person: whoever knows its password is it.' `
    -Test {
        param($c)
        $la = Get-LocalAccounts -Settings $c.S
        if ($la.Read -ne 'OK') { return (Get-LocalAccountsUnread $la.Read) }
        $extra = @($la.Users | Where-Object { $_.Enabled -and -not $_.Admin -and [string]$_.Rid -notin '500', '501', '503', '504' })
        $names = @($extra | ForEach-Object { [string]$_.Name })
        if ($extra.Count -eq 0) { return (Pass 'no enabled local account besides the administrators and the built-in ones') }
        # DomainRole 2 = a stand-alone server: local accounts are all it has
        if ([string]$c.S['DomainRole'] -eq '2') { return (Pass ('a stand-alone server with {0} enabled local account(s) - they are the only accounts it has' -f $extra.Count) -Items $names) }
        return (Warn ('{0} enabled local account(s) without administrator rights on a domain member - each needs an owner and a reason' -f $extra.Count) -Items $names)
    } -Fix 'Give the service a group Managed Service Account or the person a domain account, then disable the local one; or record in the tailoring who owns it and why it is local.'

New-Check -Id 'SEC-ACC-06' -Console 'Security' -Group 'Local accounts' -Title 'Local administrator passwords are rotated (managed)' -Ism 'ISM-1685' -ML 2 -Severity 'High' -Needs 'Settings' -Applies 'member' `
    -Why 'A local administrator password set years ago is known to everyone who ever held it, and is often the same on other servers. A managed one (LAPS) is changed every month. Every enabled local administrator account is judged, whatever it is called.' `
    -Test {
        param($c)
        $la = Get-LocalAccounts -Settings $c.S
        if ($la.Read -ne 'OK') { return (Get-LocalAccountsUnread $la.Read) }
        $max = [int]$script:Config.LocalAdminPasswordMaxAgeDays
        $adm = @($la.Users | Where-Object { $_.Enabled -and ($_.Admin -or [string]$_.Rid -eq '500') })
        if ($adm.Count -eq 0) { return (Pass 'no enabled local administrator account (the built-in one is disabled)') }
        $old = @(); $unknown = @(); $items = @()
        foreach ($u in $adm) {
            $shown = [string]$u.Name; if ([string]$u.Rid -eq '500') { $shown += ' (the built-in Administrator)' }
            if ($null -eq $u.PasswordAgeDays) { $unknown += $u; $items += ('{0}: the age of its password was not read' -f $shown) }
            else { $items += ('{0}: password set {1} day(s) ago' -f $shown, $u.PasswordAgeDays); if ($u.PasswordAgeDays -gt $max) { $old += $u } }
        }
        if ($old.Count -gt 0) { return (Fail ('{0} of {1} enabled local administrator account(s) with a password older than {2} days' -f $old.Count, $adm.Count, $max) -Items $items) }
        if ($unknown.Count -gt 0) { return (Warn ('the password age of {0} local administrator account(s) could not be read' -f $unknown.Count) -Items $items) }
        return (Pass ('{0} enabled local administrator account(s), each password changed within {1} days' -f $adm.Count, $max) -Items $items)
    } -Fix 'Put the account under Windows LAPS (SEC-CRD-01): it sets a long random password per server and changes it on a schedule. Until then, change the password to a unique one of 30 characters or more (ISM-1795) and keep it in the password manager.'

New-Check -Id 'SEC-ACC-07' -Console 'Security' -Group 'Local accounts' -Title 'Privileged and remote-logon local groups hold only who needs them' -Ism 'ISM-1508', 'ISM-1852' -ML 3 -Severity 'Medium' -Needs 'Settings' -Applies 'member' `
    -Why 'Backup Operators, Power Users, Hyper-V Administrators and their like give rights close to an administrator''s, and are empty on a fresh server. Remote Desktop Users and Remote Management Users decide who may log on from the network.' `
    -Test {
        param($c)
        $la = Get-LocalAccounts -Settings $c.S
        if ($la.Read -ne 'OK') { return (Get-LocalAccountsUnread $la.Read) }
        if (@($la.Groups).Count -eq 0) { return (Warn 'the local groups could not be read') }
        # by identifier: the names are translated on a server in another language
        $privileged = @('S-1-5-32-551', 'S-1-5-32-547', 'S-1-5-32-550', 'S-1-5-32-556', 'S-1-5-32-569', 'S-1-5-32-578')   # Backup Operators, Power Users, Print Operators, Network Configuration Operators, Cryptographic Operators, Hyper-V Administrators
        $remote = @('S-1-5-32-555', 'S-1-5-32-580', 'S-1-5-32-562')                                                        # Remote Desktop Users, Remote Management Users, Distributed COM Users
        $wideOpen = @(); $toConfirm = @(); $items = @()
        # who stands for nearly everybody: the collector tells by identifier (LocalGroupsBroad: group SID|member), which
        # holds on a server in any language; a result from before it did is judged by the English names
        $broadRows = $null
        if ($c.S.ContainsKey('LocalGroupsBroad')) { $broadRows = @(([string]$c.S['LocalGroupsBroad']) -split ';' | Where-Object { $_ }) }
        foreach ($g in @($la.Groups | Where-Object { $privileged -contains $_.Sid -or $remote -contains $_.Sid })) {
            $members = @($g.Members)
            if ($members.Count -eq 0) { continue }
            if ($null -ne $broadRows) { $broad = @($members | Where-Object { $broadRows -contains ($g.Sid + '|' + $_) }) }
            else { $broad = @($members | Where-Object { $script:BroadPrincipals -contains ($_ -split '\\')[-1] }) }
            $items += ('{0}: {1}' -f $g.Name, ($members -join ', '))
            if ($privileged -contains $g.Sid) { if ($broad.Count -gt 0) { $wideOpen += ('{0} holds {1}' -f $g.Name, ($broad -join ', ')) } else { $toConfirm += ('{0} has {1} member(s)' -f $g.Name, $members.Count) } }
            elseif ($broad.Count -gt 0) { $toConfirm += ('{0} holds {1}' -f $g.Name, ($broad -join ', ')) }
        }
        if ($wideOpen.Count -gt 0) { return (Fail ('a privileged group open to nearly everybody: {0}' -f ($wideOpen -join '; ')) -Items $items) }
        if ($toConfirm.Count -gt 0) { return (Warn ('to confirm: {0}' -f ($toConfirm -join '; ')) -Items $items) }
        if ($items.Count -eq 0) { return (Pass 'the privileged and remote-logon local groups are empty') }
        return (Pass 'the privileged local groups are empty; the remote-logon groups hold named accounts or groups only' -Items $items)
    } -Fix 'Take out who does not need the right (Computer Management > Local Users and Groups > Groups, or Restricted Groups in Group Policy). Every domain user in Remote Desktop Users is right for a Remote Desktop Session Host and for no other server - record it in the tailoring there.'

New-Check -Id 'SEC-ACC-08' -Console 'Security' -Group 'Local accounts' -Title 'No local group member left over from a deleted account' -Ism 'ISM-0430' -Severity 'Low' -Needs 'Settings' -Applies 'member' `
    -Why 'A member shown only as an identifier (S-1-5-21-...) is an account that no longer exists: access that was never taken away, on a list nobody has read since.' `
    -Test {
        param($c)
        $la = Get-LocalAccounts -Settings $c.S
        if ($la.Read -ne 'OK') { return (Get-LocalAccountsUnread $la.Read) }
        if (@($la.Groups).Count -eq 0) { return (Warn 'the local groups could not be read') }
        $items = @()
        foreach ($g in @($la.Groups)) { foreach ($m in @($g.Members | Where-Object { $_ -match '^S-1-\d+(-\d+)+$' })) { $items += ('{0}: {1}' -f $g.Name, $m) } }
        if ($items.Count -eq 0) { return (Pass ('{0} local group(s), every member resolves to an account' -f @($la.Groups).Count)) }
        return (Warn ('{0} member(s) of local groups no longer exist' -f $items.Count) -Items $items)
    } -Fix 'Remove the entry from the group (Computer Management > Local Users and Groups > Groups; a change - use a change record). While the server cannot reach its domain every domain member shows this way: check again when it can.'

New-Check -Id 'SEC-LOG-01' -Console 'Security' -Group 'Logging' -Title 'Security events forwarded to a central facility' -Ism 'ISM-0582' -Severity 'High' -Needs 'Settings' `
    -Test {
        param($c)
        $sm = [string]$c.S['EventForwarding.SubscriptionManager']
        if ($sm -and $sm -ne 'NotConfigured') { return (Pass "Windows Event Forwarding to $sm") }
        $agents = @(); if ($c.Agents -and $c.Agents.Reachable) { $agents = Get-AgentRows -Server $c.Server }
        $fwd = @($agents | Where-Object { $_.Installed -and $_.Running -and $_.Name -match 'Splunk|Monitoring Agent' })
        if ($fwd.Count -gt 0) { return (Pass (($fwd | ForEach-Object { "$($_.Name) running" }) -join ', ')) }
        # the toolkit's own task (Task Scheduler on the Commands tab), as its last check found it: running, connected and
        # reading the Security log is evidence; sending by UDP is not, because nothing tells whether an event arrives
        $task = Get-TaskForwardingEvidence -Server $c.Server
        if ($task.Kind -eq 'pass') { return (Pass $task.Text) }
        if (-not $c.Agents -or -not $c.Agents.Reachable) { return (Warn 'no Windows Event Forwarding subscription, and the agents were not read - a forwarding agent cannot be ruled out') }
        if ($task.Kind -eq 'warn') { return (Warn $task.Text) }
        return (Fail 'no Windows Event Forwarding subscription and no forwarding agent detected')
    } -Fix 'Configure Windows Event Forwarding (GPO: Event Forwarding > Configure target Subscription Manager), install the SIEM forwarder (add its detection rule to data\soe-agents.psd1), or send the events with the toolkit''s own task (Commands tab > Task Scheduler...).'

New-Check -Id 'SEC-LOG-05' -Console 'Security' -Group 'Logging' -Title 'Time service uses the domain or an NTP source' -Ism 'ISM-0988' -Severity 'Low' -Needs 'Settings' `
    -Test { param($c) $t = [string]$c.S['Time.Type']; if ($t -in 'NT5DS', 'NTP', 'AllSync') { return (Pass "W32Time type $t, source $($c.S['Time.Source'])") }; return (Warn "W32Time type '$t' (expected NT5DS for domain members or NTP)") } `
    -Fix 'w32tm /config /syncfromflags:domhier /update ; the Health console checks the actual offset.'

function Get-KnownUpdates {
    # Every Windows cumulative update known for a build, the newest first.  Two places name them: the update ratings
    # the Download Toolkit carried across (patches\update-ratings.json, Get-UpdateRatings) and the entry kept by hand in
    # data\product-patches.psd1.  Each update: KB, UBR (the build number it brings), Released (the day), Source - and,
    # where the vendor's rating of it is known, Critical, Exploited and Rated (Get-PatchRating reads them).  An update
    # both places name is taken from the carried file.
    param([int]$Major)
    $out = @(); $seen = @{}
    foreach ($u in @((Get-UpdateRatings).Updates | Where-Object { [int]$_.Build -eq $Major })) { $seen[[string]$u.KB] = $true; $out += $u }
    $pp = Import-ToolData -Name 'product-patches.psd1'
    if ($pp) {
        foreach ($e in @($pp.Windows | Where-Object { $_ -and [int]$_.Build -eq $Major })) {
            if (-not $e.KB -or [int]$e.UBR -le 0 -or [string]$e.Released -notmatch '^\d{4}-\d{2}-\d{2}$' -or $seen.ContainsKey(([string]$e.KB).ToUpper())) { continue }
            $o = [ordered]@{ Build = $Major; KB = ([string]$e.KB).ToUpper(); UBR = [int]$e.UBR; Released = [string]$e.Released; Source = 'data\product-patches.psd1' }
            if ($e.ContainsKey('Critical') -and $e.ContainsKey('Exploited')) { $o['Critical'] = [bool]$e.Critical; $o['Exploited'] = [bool]$e.Exploited; $o['Rated'] = [string]$e.Rated }
            $out += [pscustomobject]$o
        }
    }
    return @($out | Sort-Object @{ Expression = { [int]$_.UBR }; Descending = $true })
}

function Get-PatchReference {
    # What is known for a server's build: @{ Build (the server's, "20348.5622"); Major; Ubr; AsOf (the day
    # data\product-patches.psd1 was kept up to); Written (when the carried ratings were written); Known (every update
    # known for the build, the newest first); Ref (the newest, or $null); Missing (the known updates the server is
    # below, the one released first at the head) }.
    param([string]$Build)
    $parts = $Build -split '\.'
    $major = 0; $ubr = 0; [void][int]::TryParse($parts[0], [ref]$major); if ($parts.Count -gt 1) { [void][int]::TryParse($parts[1], [ref]$ubr) }
    $pp = Import-ToolData -Name 'product-patches.psd1'
    $asOf = ''; if ($pp) { $asOf = [string]$pp.AsOf }
    $known = @(Get-KnownUpdates -Major $major)
    $ref = $null; if ($known.Count -gt 0) { $ref = $known[0] }
    $missing = @($known | Where-Object { [int]$_.UBR -gt $ubr } | Sort-Object @{ Expression = { [string]$_.Released } }, @{ Expression = { [int]$_.UBR } })
    return @{ Build = $Build; Major = $major; Ubr = $ubr; AsOf = $asOf; Written = [string](Get-UpdateRatings).Written; Known = $known; Ref = $ref; Missing = $missing }
}

function Get-PatchUnknownText {
    # Why a build cannot be judged: neither place names a cumulative update for it
    param($Reference)
    $carried = 'patches\update-ratings.json has none'
    if ($Reference.Written) { $carried = ('patches\update-ratings.json (written {0}) has none' -f $Reference.Written) }
    elseif (-not (Test-Path -LiteralPath (Get-UpdateRatingsPath))) { $carried = 'no patches\update-ratings.json has come across from the Download Toolkit' }
    return ('no cumulative update is known for build {0}: {1}, and data\product-patches.psd1 (as of {2}) has none' -f $Reference.Major, $carried, $Reference.AsOf)
}

function Get-PatchRating {
    # What the vendor says of an update, where it is known: @{ Critical; Exploited; Read; Text } - Critical = the vendor
    # rates a vulnerability it fixes critical, Exploited = the vendor reports one as exploited, Read = the day that was
    # read, Text = the same in words.  $null unless the update carries both words: the rating is not known here.
    param($Reference)
    if (-not $Reference) { return $null }
    $has = { param($k) if ($Reference -is [hashtable]) { $Reference.ContainsKey($k) } else { [bool]$Reference.PSObject.Properties[$k] } }
    if (-not (& $has 'Critical') -or -not (& $has 'Exploited')) { return $null }
    $read = ''; if (& $has 'Rated') { $read = [string]$Reference.Rated }
    $critical = [bool]$Reference.Critical; $exploited = [bool]$Reference.Exploited
    $kb = [string]$Reference.KB
    if ((& $has 'Vulnerabilities') -and [int]$Reference.Vulnerabilities -gt 0) {
        # the carried file counts them: "60 of the 690 vulnerabilities KB5133464 fixes critical and reports 1 as exploited (CVE-...)"
        $ids = @(); if (& $has 'ExploitedIds') { $ids = @($Reference.ExploitedIds | Where-Object { $_ }) }
        $named = ''; if ($ids.Count -gt 0) { $named = ' (' + (Format-NameList -Names $ids -Max 3) + ')' }
        $count = { param($n) if ([int]$n -eq 0) { 'none' } else { [string][int]$n } }
        if ([int]$Reference.Vulnerabilities -eq 1) { $text = ('the vendor rates the one vulnerability {0} fixes {1} and reports it {2}{3}' -f $kb, $(if ($critical) { 'critical' } else { 'not critical' }), $(if ($exploited) { 'as exploited' } else { 'not as exploited' }), $named) }
        else { $text = ('the vendor rates {0} of the {1} vulnerabilities {2} fixes critical and reports {3} as exploited{4}' -f (& $count $Reference.Critical), [int]$Reference.Vulnerabilities, $kb, (& $count $Reference.Exploited), $named) }
    } else {
        $word = 'neither critical nor exploited'
        if ($critical -and $exploited) { $word = 'critical and exploited' } elseif ($critical) { $word = 'critical' } elseif ($exploited) { $word = 'exploited' }
        $text = ('the vendor rates {0} {1}' -f $kb, $word)
    }
    if ($read) { $text = 'as read on ' + $read + ' ' + $text }
    return @{ Critical = $critical; Exploited = $exploited; Read = $read; Text = $text }
}

function Get-PatchLimit {
    # The time the ISM gives to patch a server, by what is known of the vulnerability: @{ Hours; Rule }.  A working
    # exploit: 48 hours, 24 on an internet-facing server; critical: seven days, 48 hours; otherwise two weeks, seven
    # days.  -Rating $null (the vendor's rating is not known) gives the last.
    param($Rating, [bool]$Facing)
    if ($Rating -and $Rating.Exploited) {
        if ($Facing) { return @{ Hours = 24; Rule = '24 hours (ISM-2185, exploited, internet-facing)' } }
        return @{ Hours = 48; Rule = '48 hours (ISM-2186, exploited)' }
    }
    if ($Rating -and $Rating.Critical) {
        if ($Facing) { return @{ Hours = 48; Rule = '48 hours (ISM-2187, critical, internet-facing)' } }
        return @{ Hours = 168; Rule = 'seven days (ISM-2188, critical)' }
    }
    if ($Facing) { return @{ Hours = 168; Rule = 'seven days (ISM-2189, internet-facing)' } }
    return @{ Hours = 336; Rule = 'two weeks (ISM-2190)' }
}

function Get-PatchReleaseTime {
    # The moment an update is out for certain.  The reference data has the day of release, not the hour, so the count
    # starts at the end of that day in the vendor's own time (Microsoft dates its releases in US Pacific time): a
    # timeframe counted from here has run out whatever the hour was.
    param([string]$Released)
    $day = [datetime]::ParseExact($Released, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
    return [datetime]::SpecifyKind($day.AddDays(1).AddHours(8), [System.DateTimeKind]::Utc)
}

function Get-PatchHoursOut {
    # The hours an update has been out for certain (Get-PatchReleaseTime), until now or until -At
    param([string]$Released, $At = $null)
    $until = (Get-Date).ToUniversalTime(); if ($At -is [datetime]) { $until = $At.ToUniversalTime() }
    return [double]($until - (Get-PatchReleaseTime -Released $Released)).TotalHours
}

function Get-PatchDaysOut {
    # The days since the day of release, for the evidence text ("9 days ago"); -At: until that moment instead of now
    param([string]$Released, $At = $null)
    $until = Get-Date; if ($At -is [datetime]) { $until = $At }
    return [int][math]::Floor(($until - [datetime]::ParseExact($Released, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)).TotalDays)
}

function Get-PatchMissingText {
    # One update a server lacks, in words: "KB5134640 released 2026-12-08, 5 days ago, not installed (build 17763.9245)".
    # -Reference: when it lacks later ones too, that is added with the newest of them.
    param($Update, [string]$Build, [string]$Word = 'not installed', $Reference = $null)
    $text = ('{0} released {1}, {2} days ago, {3} (build {4})' -f $Update.KB, $Update.Released, (Get-PatchDaysOut -Released ([string]$Update.Released)), $Word, $Build)
    if ($Reference -and @($Reference.Missing).Count -gt 1) {
        $later = @($Reference.Missing | Where-Object { [string]$_.KB -ne [string]$Update.KB }).Count
        if ($later -gt 0 -and [string]$Reference.Ref.KB -ne [string]$Update.KB) { $text += ('; {0} later update(s) are missing too, the newest {1}' -f $later, $Reference.Ref.KB) }
    }
    return $text
}

function Update-StatusVerified {
    # A status check that reads a build at or above the one an update brings has verified that the update is in effect;
    # one that reads a lower build has shown that it is not.  Both are kept with the status, one line per known update:
    # "KB|UBR|first read in effect|last read missing" (each a time yyyy-MM-dd HH:mm:ss, or empty).  The lines are
    # carried from one status check to the next (-Earlier: the lines of the status this one replaces), so the first
    # check that read an update in effect, and the last one before it that read it missing, outlast later checks.  An
    # update the server is below again (it was removed) starts over.  The 24 newest are kept.
    param($Status, [string[]]$Earlier = @())
    if (-not $Status -or -not $Status.Reachable -or -not $Status.Build) { return }
    $parts = ([string]$Status.Build) -split '\.'
    $major = 0; $ubr = 0
    if ($parts.Count -lt 2 -or -not [int]::TryParse($parts[0], [ref]$major) -or -not [int]::TryParse($parts[1], [ref]$ubr)) { return }
    $had = @{}
    foreach ($l in @($Earlier)) {
        $f = ([string]$l) -split '\|'; $was = 0
        if ($f.Count -ge 3 -and $f[0] -and [int]::TryParse($f[1], [ref]$was)) { $had[$f[0].ToUpper()] = @{ Brings = $was; First = [string]$f[2]; Below = $(if ($f.Count -ge 4) { [string]$f[3] } else { '' }) } }
    }
    $when = Get-Date; if ($Status.Checked -is [datetime]) { $when = $Status.Checked }
    $now = $when.ToString('yyyy-MM-dd HH:mm:ss')
    $lines = @{}
    # the line of an update the reference data no longer names stays while the server is at or above it
    foreach ($kb in @($had.Keys)) { if ($had[$kb].First -and $had[$kb].Brings -le $ubr) { $lines[$kb] = $had[$kb] } }
    foreach ($u in @(Get-KnownUpdates -Major $major)) {
        $kb = ([string]$u.KB).ToUpper()
        $line = @{ Brings = [int]$u.UBR; First = ''; Below = '' }
        if ($had.ContainsKey($kb)) { $line.First = $had[$kb].First; $line.Below = $had[$kb].Below }
        if ([int]$u.UBR -le $ubr) { if (-not $line.First) { $line.First = $now } }
        else { $line.First = ''; $line.Below = $now }
        $lines[$kb] = $line
    }
    $keep = @($lines.Keys | Sort-Object { [int]$lines[$_].Brings } -Descending | Select-Object -First 24 | ForEach-Object { '{0}|{1}|{2}|{3}' -f $_, [int]$lines[$_].Brings, $lines[$_].First, $lines[$_].Below })
    $Status | Add-Member -NotePropertyName Verified -NotePropertyValue $keep -Force
}

$script:StatusVerifiedKept = @{}   # server -> the lines of a status that was taken out of the table (Set-StatusVerifiedKept)

function Set-StatusVerifiedKept {
    # A status that is taken out of the table - a reboot was sent, and what it said of the server no longer holds -
    # takes its record of the status checks with it.  The lines are kept here until the next status check of the
    # server carries them on (Get-StatusVerifiedEarlier).
    param([string]$Server, $Status)
    if (-not $Server -or -not $Status -or -not $Status.PSObject.Properties['Verified']) { return }
    $lines = @($Status.Verified | Where-Object { $_ })
    if ($lines.Count -gt 0) { $script:StatusVerifiedKept[$Server] = $lines }
}

function Get-StatusVerifiedEarlier {
    # The lines the next status of a server takes over (Update-StatusVerified -Earlier): those of the status the
    # table holds, else those kept when its status was taken out of the table.
    param([string]$Server)
    $had = $script:ServerStatus[$Server]
    if ($had -and $had.PSObject.Properties['Verified']) { return @($had.Verified) }
    if ($Server -and $script:StatusVerifiedKept.ContainsKey($Server)) { return @($script:StatusVerifiedKept[$Server]) }
    return @()
}

function Get-PatchVerified {
    # What the status checks on record say of one update the server has: @{ When (the first check that read the server
    # at or above it); Kept (the status carries a line for the update, Update-StatusVerified); Below (the last check
    # before that which still read the server below it, or $null: none is on record) }.  Without a line, the check
    # that read the status the tool holds now is the first it knows of.  $null when the status has no time.
    param($Status, $Update)
    if (-not $Status -or -not $Update) { return $null }
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    if ($Status.PSObject.Properties['Verified']) {
        foreach ($l in @($Status.Verified)) {
            $f = ([string]$l) -split '\|'
            if ($f.Count -lt 3 -or $f[0] -ine [string]$Update.KB -or -not $f[2]) { continue }
            $below = $null
            if ($f.Count -ge 4 -and $f[3]) { try { $below = [datetime]::ParseExact($f[3], 'yyyy-MM-dd HH:mm:ss', $inv) } catch { $below = $null } }
            try { return @{ When = [datetime]::ParseExact($f[2], 'yyyy-MM-dd HH:mm:ss', $inv); Kept = $true; Below = $below } } catch { }
        }
    }
    if ($Status.PSObject.Properties['Checked'] -and $Status.Checked -is [datetime]) { return @{ When = $Status.Checked; Kept = $false; Below = $null } }
    return $null
}

function Get-KnownUpdatesSourceText {
    # Where the cumulative updates the checks go by are known from, in one sentence (a page's note, the report's notes)
    $have = Get-UpdateRatings
    $pp = Import-ToolData -Name 'product-patches.psd1'
    $asOf = ''; if ($pp) { $asOf = [string]$pp.AsOf }
    if ($have.Written) { return ('What the vendor says of each cumulative update is from patches\update-ratings.json (the Download Toolkit wrote it on {0}, from Microsoft''s Security Update Guide and the Update Catalog); an update it does not name is from data\product-patches.psd1 (as of {1}).' -f $have.Written, $asOf) }
    return ('No patches\update-ratings.json has come across from the Download Toolkit: the cumulative updates known are those of data\product-patches.psd1 (as of {0}).' -f $asOf)
}

function Get-KnownUpdateCells {
    # What is known of one cumulative update, as the cells of a table: KB, Released, Brings (the build it brings), and
    # what the vendor says of it - counts where the carried file has them, yes / no where only the words are known
    param($Update, [int]$Major)
    $cells = [ordered]@{ KB = [string]$Update.KB; Released = [string]$Update.Released; Brings = ('{0}.{1}' -f $Major, [int]$Update.UBR); 'Vulnerabilities fixed' = 'not known'; 'Rated critical' = 'not known'; 'Reported exploited' = 'not known'; 'Rating read' = '-' }
    $rating = Get-PatchRating -Reference $Update
    if (-not $rating) { return $cells }
    if ($Update.PSObject.Properties['Vulnerabilities'] -and [int]$Update.Vulnerabilities -gt 0) {
        $ids = @($Update.ExploitedIds | Where-Object { $_ })
        $cells['Vulnerabilities fixed'] = [string][int]$Update.Vulnerabilities
        $cells['Rated critical'] = [string][int]$Update.Critical
        $cells['Reported exploited'] = [string][int]$Update.Exploited + $(if ($ids.Count -gt 0) { ' (' + (Format-NameList -Names $ids -Max 3) + ')' } else { '' })
    } else {
        $cells['Vulnerabilities fixed'] = 'not counted'
        $cells['Rated critical'] = $(if ($rating.Critical) { 'yes' } else { 'no' })
        $cells['Reported exploited'] = $(if ($rating.Exploited) { 'yes' } else { 'no' })
    }
    if ($rating.Read) { $cells['Rating read'] = [string]$rating.Read }
    return $cells
}

function Get-KnownUpdateRows {
    # The table of a server's page (O/S Patching): every cumulative update known for its build, the newest first -
    # whether the server has it, what the vendor says of it, and what the status checks on record read of it
    # (Update-StatusVerified).
    param($Status)
    if (-not $Status -or -not $Status.Reachable -or -not $Status.Build) { return @() }
    $p = Get-PatchReference -Build ([string]$Status.Build)
    $record = @{}
    if ($Status.PSObject.Properties['Verified']) { foreach ($l in @($Status.Verified)) { $f = ([string]$l) -split '\|'; if ($f.Count -ge 3 -and $f[0]) { $record[$f[0].ToUpper()] = $f } } }
    $minute = { param($t) if ($t -and ([string]$t).Length -ge 16) { ([string]$t).Substring(0, 16) } else { '-' } }
    return @($p.Known | ForEach-Object {
        $cells = Get-KnownUpdateCells -Update $_ -Major $p.Major
        $has = ([int]$_.UBR -le $p.Ubr)
        $f = $record[([string]$_.KB).ToUpper()]
        $row = [ordered]@{ Light = $(if ($has) { 'Green' } else { 'Amber' }); 'On this server' = $(if ($has) { 'In effect' } else { 'Missing' }) }
        foreach ($k in $cells.Keys) { $row[$k] = $cells[$k] }
        $row['First read in effect'] = $(if ($f) { & $minute $f[2] } else { '-' })
        $row['Last read missing'] = $(if ($f -and $f.Count -ge 4) { & $minute $f[3] } else { '-' })
        $row['Known from'] = [string]$_.Source
        [pscustomobject]$row
    })
}

function Get-KnownUpdateReportRows {
    # The report's table: every cumulative update known for the builds these servers run, with how many of the
    # servers have it and how many lack it
    param([string[]]$Servers)
    $builds = @{}
    foreach ($s in @($Servers)) {
        $st = $script:ServerStatus[$s]
        if (-not $st -or -not $st.Reachable -or -not $st.Build) { continue }
        $p = Get-PatchReference -Build ([string]$st.Build)
        if ($p.Major -le 0) { continue }
        if (-not $builds.ContainsKey($p.Major)) { $builds[$p.Major] = @() }
        $builds[$p.Major] += $p.Ubr
    }
    $rows = @()
    foreach ($major in @($builds.Keys | Sort-Object)) {
        foreach ($u in @(Get-KnownUpdates -Major $major)) {
            $cells = Get-KnownUpdateCells -Update $u -Major $major
            $row = [ordered]@{ Build = [string]$major }
            foreach ($k in $cells.Keys) { $row[$k] = $cells[$k] }
            $row['Servers in effect'] = @($builds[$major] | Where-Object { $_ -ge [int]$u.UBR }).Count
            $row['Servers missing'] = @($builds[$major] | Where-Object { $_ -lt [int]$u.UBR }).Count
            $row['Known from'] = [string]$u.Source
            $rows += [pscustomobject]$row
        }
    }
    return $rows
}

New-Check -Id 'SEC-PAT-01' -Console 'Security' -Group 'Patching' -Title 'Operating system updates installed within two weeks (seven days if internet-facing)' -Ism 'ISM-2189', 'ISM-2190' -Severity 'High' -Needs 'Status' `
    -Why 'The ISM counts the time to patch from the day the update is released: two weeks for a server (ISM-2190), seven days for an internet-facing one (ISM-2189), where the vulnerability is not critical and no exploit is known. The time is counted for the oldest update the server lacks. A shorter time applies to a critical or exploited vulnerability; SEC-PAT-03 judges that where the vendor''s rating is known.' `
    -Test {
        param($c)
        $p = Get-PatchReference -Build ([string]$c.Status.Build)
        $ref = $p.Ref
        if (-not $ref) { return (NotAssessable (Get-PatchUnknownText -Reference $p)) }
        if ($p.Ubr -ge [int]$ref.UBR) { return (Pass "build $($c.Status.Build) is at or above $($ref.KB) ($($ref.Released))") }
        $old = $p.Missing[0]
        $limit = Get-PatchLimit -Rating $null -Facing ((Get-ServerClass -Name $c.Server) -eq 'internet-facing')
        if ((Get-PatchHoursOut -Released ([string]$old.Released)) -gt $limit.Hours) { return (Fail ((Get-PatchMissingText -Update $old -Build ([string]$c.Status.Build) -Reference $p) + "; limit $($limit.Rule)")) }
        return (Warn ((Get-PatchMissingText -Update $old -Build ([string]$c.Status.Build) -Word 'not yet installed' -Reference $p) + "; limit $($limit.Rule)"))
    } -Fix 'Install the cumulative update from the O/S Patching console. A server that faces the internet is ticked on the Security profile tab, so its shorter timeframe applies.'

New-Check -Id 'SEC-PAT-02' -Console 'Security' -Group 'Patching' -Title 'Essential Eight: operating system patches applied within one month (two weeks if internet-facing)' -E8 'ISM-1694', 'ISM-1695' -ML 1 -Severity 'Medium' -Needs 'Status' `
    -Why 'The Essential Eight timeframes as the ISM held them until its December 2026 release rescinded them: one month for a server (ISM-1695), two weeks for an internet-facing one (ISM-1694). The check is part of the Essential Eight view only; today''s ISM timeframes are SEC-PAT-01 and SEC-PAT-03.' `
    -Test {
        param($c)
        $p = Get-PatchReference -Build ([string]$c.Status.Build)
        $ref = $p.Ref
        if (-not $ref) { return (NotAssessable (Get-PatchUnknownText -Reference $p)) }
        if ($p.Ubr -ge [int]$ref.UBR) { return (Pass "build $($c.Status.Build) is at or above $($ref.KB) ($($ref.Released))") }
        $old = $p.Missing[0]
        $days = Get-PatchDaysOut -Released ([string]$old.Released)
        # the 48 hours the Essential Eight set where the vendor rates a vulnerability critical or an exploit exists
        # (ISM-1696, ISM-1877) are named, not judged here
        $limit = 30; $rule = 'one month (ISM-1695, non-internet-facing); the 48 hours for a critical or exploited vulnerability (ISM-1696) are not judged here'
        if ((Get-ServerClass -Name $c.Server) -eq 'internet-facing') { $limit = 14; $rule = 'two weeks (ISM-1694, internet-facing); the 48 hours for a critical or exploited vulnerability (ISM-1877) are not judged here' }
        if ($days -gt $limit) { return (Fail ((Get-PatchMissingText -Update $old -Build ([string]$c.Status.Build) -Reference $p) + "; limit $rule")) }
        return (Warn ((Get-PatchMissingText -Update $old -Build ([string]$c.Status.Build) -Word 'not yet installed' -Reference $p) + "; limit $rule"))
    } -Fix 'Install the cumulative update from the O/S Patching console. A server that faces the internet is ticked on the Security profile tab, so its shorter timeframe applies.'

New-Check -Id 'SEC-PAT-03' -Console 'Security' -Group 'Patching' -Title 'Critical or exploited operating system vulnerabilities patched within the shorter timeframe' -Ism 'ISM-2185', 'ISM-2186', 'ISM-2187', 'ISM-2188' -Severity 'High' -Needs 'Status' `
    -Why 'Where a working exploit is known the ISM gives 48 hours to patch a server (ISM-2186) and 24 hours an internet-facing one (ISM-2185); where the vulnerability is critical and no exploit is known, seven days (ISM-2188) and 48 hours (ISM-2187). The check goes by what the vendor says of each cumulative update the server lacks - how many of the vulnerabilities it fixes are rated critical, how many are reported as exploited - as the Download Toolkit carried it across (patches\update-ratings.json) or as data\product-patches.psd1 has it. It does not judge the temporary mitigation those controls also ask for, and an organisation''s own assessment of a vulnerability is not read.' `
    -Test {
        param($c)
        $p = Get-PatchReference -Build ([string]$c.Status.Build)
        $ref = $p.Ref
        if (-not $ref) { return (NotAssessable (Get-PatchUnknownText -Reference $p)) }
        if ($p.Ubr -ge [int]$ref.UBR) { return (Pass "build $($c.Status.Build) is at or above $($ref.KB) ($($ref.Released))") }
        $facing = ((Get-ServerClass -Name $c.Server) -eq 'internet-facing')
        # every update the server lacks has its own time: the one furthest past its limit decides, then the one nearest to it
        $over = $null; $within = $null; $unrated = @(); $plain = @()
        foreach ($u in @($p.Missing)) {
            $rating = Get-PatchRating -Reference $u
            if (-not $rating) { $unrated += [string]$u.KB; continue }
            if (-not $rating.Critical -and -not $rating.Exploited) { $plain += $rating; continue }
            $limit = Get-PatchLimit -Rating $rating -Facing $facing
            $left = $limit.Hours - (Get-PatchHoursOut -Released ([string]$u.Released))
            $item = @{ Update = $u; Rating = $rating; Rule = $limit.Rule; Left = $left }
            if ($left -lt 0) { if (-not $over -or $left -lt $over.Left) { $over = $item } }
            elseif (-not $within -or $left -lt $within.Left) { $within = $item }
        }
        if ($over) { return (Fail ((Get-PatchMissingText -Update $over.Update -Build ([string]$c.Status.Build)) + "; limit $($over.Rule) - $($over.Rating.Text)")) }
        if ($within) { return (Warn ((Get-PatchMissingText -Update $within.Update -Build ([string]$c.Status.Build) -Word 'not yet installed') + "; limit $($within.Rule) - $($within.Rating.Text)")) }
        if ($unrated.Count -gt 0) { return (NotAssessable "the vendor's rating of $(Format-NameList -Names $unrated -Max 3) is not known (patches\update-ratings.json from the Download Toolkit carries it; data\product-patches.psd1 can name it: Critical, Exploited): whether a shorter timeframe applies is not known") }
        return (Pass "$($plain[0].Text): no shorter timeframe applies to the $(@($p.Missing).Count) update(s) the server lacks (SEC-PAT-01 judges the two weeks)")
    } -Fix 'Install the cumulative update from the O/S Patching console now. Where it cannot go on in time, the ISM asks for a temporary mitigation meanwhile: record what was done in the tailoring.'

New-Check -Id 'SEC-PAT-04' -Console 'Security' -Group 'Patching' -Title 'The installed operating system update is verified by a status check' -Ism 'ISM-2195' -Severity 'Medium' -Needs 'Status' `
    -Why 'The ISM asks that a remediation is verified for effectiveness with a suitable technical mechanism (ISM-2195). The status check reads the build the server runs: a build at or above the one an update brings shows that the update is installed and in effect. The check covers the operating system''s cumulative update only; a temporary mitigation and the updates of other products are not judged.' `
    -Test {
        param($c)
        $p = Get-PatchReference -Build ([string]$c.Status.Build)
        if (-not $p.Ref) { return (NotAssessable (Get-PatchUnknownText -Reference $p)) }
        $have = @($p.Known | Where-Object { [int]$_.UBR -le $p.Ubr })[0]   # the newest known update the server has
        # Windows servicing waits for a restart (the CBS and Windows Update flags of the status check): what it installed is not in effect yet
        $pending = ''; if ($c.Status.PendingReboot -and [string]$c.Status.RebootReasons -match 'CBS:|WU:') { $pending = [string]$c.Status.RebootReasons }
        if (@($p.Missing).Count -gt 0 -and $pending) { return (Warn "Windows servicing waits for a restart ($pending) and build $($c.Status.Build) is below $($p.Ref.KB): what was installed since the last restart is not in effect, and not verified, until the server has restarted and a status check has read its build") }
        if (-not $have) { return (NotAssessable "build $($c.Status.Build) is below every update known for build $($p.Major): none of them is installed, so there is nothing to verify (SEC-PAT-01 judges the time to install)") }
        $seen = Get-PatchVerified -Status $c.Status -Update $have
        if (-not $seen) { return (NotAssessable 'the status has no time of its check') }
        return (Pass "the status check of $($seen.When.ToString('yyyy-MM-dd HH:mm')) read build $($c.Status.Build) from the server, at or above the $($have.UBR) that $($have.KB) brings: the update is in effect")
    } -Fix 'Restart the server from the O/S Patching console when its restart is due; the status check that follows reads the build.'

New-Check -Id 'SEC-PAT-05' -Console 'Security' -Group 'Patching' -Title 'The installed operating system update was verified within its patch timeframe' -Ism 'ISM-2198' -Severity 'Medium' -Needs 'Status' `
    -Why 'The ISM asks that a permanent remediation is verified for effectiveness within the timeframe it had to be applied in (ISM-2198). The tool keeps the time of the first status check that read the server at or above each update, and of the last one before it that still read the update missing, and compares them with the timeframe of that update: by what the vendor says of it where that is known. The check passes when a status check read the update in effect within the timeframe, and fails when a status check after the timeframe still read it missing. Where the status checks on record cannot tell, it says so. It covers the newest cumulative update the server has.' `
    -Test {
        param($c)
        $p = Get-PatchReference -Build ([string]$c.Status.Build)
        if (-not $p.Ref) { return (NotAssessable (Get-PatchUnknownText -Reference $p)) }
        $have = @($p.Known | Where-Object { [int]$_.UBR -le $p.Ubr })[0]
        if (-not $have) { return (NotAssessable "build $($c.Status.Build) is below every update known for build $($p.Major): none of them is installed, so there is nothing to verify (SEC-PAT-01 judges the time to install)") }
        $seen = Get-PatchVerified -Status $c.Status -Update $have
        if (-not $seen) { return (NotAssessable 'the status has no time of its check') }
        $facing = ((Get-ServerClass -Name $c.Server) -eq 'internet-facing')
        $rating = Get-PatchRating -Reference $have
        $released = [string]$have.Released
        # the hours from the end of the day of release to the first check that read it in effect: the least it can
        # have taken; the most is a day longer
        $took = Get-PatchHoursOut -Released $released -At $seen.When
        $what = "$($have.KB), released $released"
        $first = "the status check of $($seen.When.ToString('yyyy-MM-dd HH:mm')) first read it in effect, $([math]::Max(0, (Get-PatchDaysOut -Released $released -At $seen.When))) day(s) after its release"
        # the last status check that still read the update missing, and how long the update had been out by then for certain
        $late = -1; $missing = ''
        if ($seen.Below) {
            $late = Get-PatchHoursOut -Released $released -At $seen.Below
            $missing = "the status check of $($seen.Below.ToString('yyyy-MM-dd HH:mm')) still read it missing, $([math]::Max(0, (Get-PatchDaysOut -Released $released -At $seen.Below))) day(s) after its release"
        }
        if ($rating) { $limit = Get-PatchLimit -Rating $rating -Facing $facing; $why = "limit $($limit.Rule) - $($rating.Text)"; $shortest = $limit }
        else {
            # the rating decides the timeframe: without it, only what holds under the shortest and under the longest can be said
            $limit = Get-PatchLimit -Rating $null -Facing $facing; $why = "limit $($limit.Rule), the longest timeframe there is (the vendor's rating of $($have.KB) is not known)"
            $shortest = Get-PatchLimit -Rating @{ Exploited = $true; Critical = $true } -Facing $facing
        }
        if (($took + 24) -le $shortest.Hours) {
            if ($rating) { return (Pass "${what}: $first; $why") }
            return (Pass "${what}: $first; within $($shortest.Rule), the shortest timeframe there is")
        }
        if ($seen.Below -and $late -gt $limit.Hours) { return (Fail "${what}: $missing; $first; $why") }
        if ($took -gt $limit.Hours) {
            if ($seen.Below) { return (Warn "${what}: no status check read it in effect within the limit - $missing, and $first; $why") }
            return (NotAssessable "${what}: $first, and no status check before that is on record - whether it was in effect within the limit is not known; $why")
        }
        if (-not $rating) { return (NotAssessable "${what}: $first; the vendor's rating of $($have.KB) is not known, so which timeframe applied is not known") }
        return (Warn "${what}: $first; $why. The release is known to the day, not to the hour: whether the limit was kept cannot be told")
    } -Fix 'Nothing to change on the server: the times of the status checks stand. Run a status check after every restart that follows an install - the reboot watch of the O/S Patching console does - so the next update is read in effect in time; record the reason for this one in the tailoring.'

foreach ($na in @(
    @('SEC-NA-01', 'Centralised event logging facility exists', 'ISM-1405', 0, @()),
    @('SEC-NA-02', 'Administrative activities go through jump servers', 'ISM-1387', 2, @()),
    @('SEC-NA-03', 'Privileged users use separate privileged operating environments', 'ISM-1380', 1, @()),
    @('SEC-NA-04', 'Software register maintained', 'ISM-1493', 0, @()),
    @('SEC-NA-05', 'Backups performed and retained', 'ISM-1511', 1, @()),
    # the two scanner rows: today's controls, and the Essential Eight controls they stood for until December 2026
    @('SEC-NA-06', 'Vulnerability scanner used at least weekly on servers that are not internet-facing', 'ISM-2203', 1, @('ISM-1702')),
    @('SEC-NA-07', 'Vulnerability scanner used at least daily on internet-facing servers and online services', 'ISM-2202', 1, @('ISM-1698', 'ISM-1701')))) {
    New-Check -Id $na[0] -Console 'Security' -Group 'Not assessable from the server' -Title $na[1] -Ism $na[2] -ML $na[3] -E8 $na[4] -Severity 'Low' -Needs @() `
        -Test { NotAssessable 'organisational control - record the evidence in the report or in tailoring' } `
        -Fix 'Evidence lives outside the server (SIEM, jump host design, backup system, scanner). Record it against this row in the report, or accept the gap in tailoring with a reason.'
}

New-Check -Id 'SEC-AST-01' -Console 'Security' -Group 'Assets' -Title 'Discovered hosts are recorded and compared with the server lists and the directory' -Ism 'ISM-2171' -Severity 'Low' -Needs @() `
    -Why 'The ISM asks that the results of automated asset discovery are recorded centrally and reconciled with the asset registers and other authoritative sources (ISM-2171). Find hosts on the Networks console reads the computer accounts of the directory and the addresses the servers saw on the network, compares them with the server lists, and writes what it came to into the toolkit''s folder. The check reads that record. It covers servers: a workstation or another device in no list is counted, not judged. How often a discovery runs is not judged here.' `
    -Test {
        param($c)
        $rec = Get-HostDiscoveryRecord
        if (-not $rec -or -not $rec.Read) { return (NotAssessable 'no discovery is on record: Find hosts (Networks console, Hosts not in a list) has not been run from this folder') }
        $said = ('Find hosts of {0} by {1}: {2} computer account(s) of {3} domain(s) and {4} address(es) the servers saw, compared with the {5} server(s) of the lists' -f $rec.Read, $rec.By, [int]$rec.Computers, @($rec.Domains).Count, [int]$rec.Seen, [int]$rec.Listed)
        $others = [int]$rec.Total - [int]$rec.ServerCount
        if (@($rec.Problems).Count -gt 0) { return (Warn ("$said - not every directory was read: " + (@($rec.Problems) -join '; '))) }
        if (@($rec.Domains).Count -eq 0) { return (Warn "$said - no directory was read") }
        if ([int]$rec.ServerCount -gt 0) { return (Warn ("$said - {0} server(s) in use are in no list: {1}" -f [int]$rec.ServerCount, (Format-NameList -Names @($rec.Servers) -Max 5))) }
        return (Pass ("$said - every server in use that was found is in a list ({0} other host(s) are in none)" -f $others))
    } -Fix 'Run Find hosts on the Networks console (Hosts not in a list). Add each server it finds to a group file, or - where a server is not to be managed from here - record the reason in the tailoring.'

# ---------------------------------------------------------------------
#  Resolver: profile applicability, tailoring, lights
# ---------------------------------------------------------------------
function Get-SecurityResolveContext {
    # What Resolve-SecurityRow reads for every row - the profile, its classification column, the ISM catalogue, the
    # framework in force - fetched once per server by Get-SecurityRows, not once per row
    $prof = Get-SecurityProfile
    return @{ Profile = $prof; Column = (Get-ClassificationColumn -Classification ([string]$prof.classification)); Catalogue = (Get-IsmCatalogue); Framework = (Get-SecurityFramework -SecurityProfile $prof) }
}

function Resolve-SecurityRow {
    param($Row, [hashtable]$Context = $null)   # $Context from Get-SecurityResolveContext; fetched here when a caller has none
    if (-not $Row.PSObject.Properties['Tailoring']) { $Row | Add-Member -NotePropertyName Tailoring -NotePropertyValue '' }
    if (-not $Context) { $Context = Get-SecurityResolveContext }
    $prof = $Context.Profile
    $col = $Context.Column
    $cat = $Context.Catalogue
    if ($Row.Ism -and $Row.Verdict -ne 'Error') {
        $ids = @($Row.Ism -split ' ' | Where-Object { $_ })
        $known = $false; $applies = $false
        foreach ($id in $ids) { $e = $cat[$id]; if ($e) { $known = $true; if ($e.$col) { $applies = $true } } }
        if ($known -and -not $applies) { $Row.Verdict = 'NotApplicable'; $Row.Light = 'Grey'; $Row.Note = "not applicable at classification $($prof.classification)"; return $Row }
    }
    # Every rule in force for this check on this server is recorded in $Row.Tailoring ("accepted; threshold 10 (review
    # overdue)") - the Servers view counts them, Server config shows them per cell, the report carries them.
    $downgrade = $false; $tokens = @()
    foreach ($rule in (Get-TailoringRules -Id $Row.Id -Server $Row.Server)) {
        $overdue = Test-TailoringOverdue -Rule $rule
        $tok = [string]$rule.action
        if ($tok -eq 'disable') { $tok = 'accepted'; if ($Row.Verdict -eq 'Pass') { $tok = 'accepted (not needed - passes)' } }   # the server was fixed since: nothing is accepted
        if ($tok -eq 'threshold') { $tok = 'threshold ' + [string]$rule.value }
        if ($overdue) { $tok += ' (review overdue)' }
        $tokens += $tok
        $Row.Tailoring = ($tokens -join '; ')
        switch ([string]$rule.action) {
            'disable' {
                if ($Row.Verdict -in 'Fail', 'Warn', 'NotAssessable') {
                    $Row.Verdict = 'RiskAccepted'; $Row.Light = 'Grey'
                    $Row.Note = "Risk accepted by $($rule.by) on $($rule.date): $($rule.reason) (review $($rule.review))"
                    if ($overdue) { $Row.Light = 'Amber'; $Row.Note += ' - REVIEW OVERDUE' }
                    return $Row
                }
            }
            'downgrade' { $downgrade = $true; $Row.Note = "downgraded to Amber by $($rule.by): $($rule.reason)"; if ($overdue) { $downgrade = $false; $Row.Note += ' - REVIEW OVERDUE, downgrade no longer applied' } }
            'threshold' { $Row.Note = "threshold tailored to $($rule.value) by $($rule.by): $($rule.reason)"; if ($overdue) { $Row.Note = "threshold $($rule.value) by $($rule.by) - REVIEW OVERDUE, the table's value applies again" } }
        }
    }
    switch ($Row.Verdict) {
        'Fail' {
            # Red = a failed check of Severity High.  The Essential Eight view adds the failed checks at or below the
            # maturity target; ASD Essentials has no levels and no target.
            $inTarget = $false
            if ($Context.Framework -eq 'EssentialEight') {
                $target = 2; $parsed = 0   # a hand-edited profile may hold anything; 1..3 only, else the default
                if ([int]::TryParse([string]$prof.maturityTarget, [ref]$parsed) -and $parsed -ge 1 -and $parsed -le 3) { $target = $parsed }
                $inTarget = ($Row.ML -gt 0 -and $Row.ML -le $target)
            }
            if ($Row.Severity -eq 'High' -or $inTarget) { $Row.Light = 'Red' } else { $Row.Light = 'Amber' }
            if ($downgrade) { $Row.Light = 'Amber' }
        }
        'Warn' { $Row.Light = 'Amber' }
        'Error' { $Row.Light = 'Amber' }   # a check that could not run stays visible
        'Pass' { $Row.Light = 'Green' }
        default { $Row.Light = 'Grey' }
    }
    return $Row
}

function Get-SecurityRows {
    # All Security check rows for one server.  The pages, the dashboard and the reports each ask for the same rows,
    # so they are kept until the next audit, refresh, or profile / tailoring change clears the cache.
    # The rows of the framework in force: a check that belongs to the Essential Eight view alone (Get-SecurityChecks) is
    # left out of the ASD Essentials view.  That list is kept beside the full one ("SecurityShown|<server>"), and goes with it.
    param([string]$Server)
    if (-not $script:CheckRowCache) { $script:CheckRowCache = @{} }
    $key = 'SecurityShown|' + $Server
    if ($script:CheckRowCache.ContainsKey($key)) { return $script:CheckRowCache[$key] }
    $ctx = Get-SecurityResolveContext   # once per server, not per row; the block below finds it up the call stack
    $rows = @(Get-CheckRows -Console 'Security' -Server $Server -Resolve { param($r) Resolve-SecurityRow -Row $r -Context $ctx })
    if ($ctx.Framework -ne 'EssentialEight') { $rows = @(foreach ($r in $rows) { if ($r.Ism -or -not $r.E8) { $r } }) }
    $script:CheckRowCache[$key] = $rows
    return $rows
}

function Test-SecurityCollected {
    # An audit is on record when the settings were read AND the security policy collector has a result (Get-ConsoleCoverage):
    # a Health check collects Settings too, and that alone is not an audit (field finding 2026-11-06)
    param([string]$Server)
    $s = Get-CollectorResult -Name 'Settings' -Server $Server
    return ([bool]($s -and $s.Reachable -and (Get-ConsoleCoverage -Console 'Security' -Server $Server).Complete))
}

function Get-TailoringSummary {
    # The Servers view's Tailoring cell: the checks on this server that have a rule, counted by what the rule does -
    # "1 accepted, 1 downgrade" - then the rules a check no longer needs (it passes) and the reviews that are overdue.
    # No total before the counts: it only said their sum again.
    param([object[]]$Rows)
    $hit = @($Rows | Where-Object { $_.PSObject.Properties['Tailoring'] -and $_.Tailoring })
    if ($hit.Count -eq 0) { return '' }
    $kinds = @('accepted', 'downgrade', 'threshold')
    $parts = @()
    foreach ($kind in $kinds) { $n = @($hit | Where-Object { $_.Tailoring -match $kind -and $_.Tailoring -notmatch ($kind + ' \(not needed') }).Count; if ($n) { $parts += ('{0} {1}' -f $n, $kind) } }
    $spare = 0
    foreach ($h in $hit) { $t = [string]$h.Tailoring; if (@($kinds | Where-Object { $t -match $_ -and $t -notmatch ($_ + ' \(not needed') }).Count -eq 0) { $spare++ } }
    if ($spare) { $parts += ('{0} not needed' -f $spare) }
    $od = @($hit | Where-Object { $_.Tailoring -match 'overdue' }).Count
    $text = ($parts -join ', ')
    if ($od) { $text += ('; {0} review overdue' -f $od) }
    return $text
}

function Get-SecuritySummaryRows {
    param([string[]]$Servers)
    $rows = @()
    foreach ($name in $Servers) {
        $gname = (@(foreach ($sg in @(Get-ServerGroups -Name $name)) { [string]$sg.Name }) -join ', ')   # every group it is in
        $set = Get-CollectorResult -Name 'Settings' -Server $name
        $notAudited = 'not audited'; if (Test-RemoteDisabled -Name $name) { $notAudited = "not audited - marked 'winrm: no': import its self-check results (O/S Patching tab)" }
        if (-not $set) { $rows += [pscustomobject]@{ Server = $name; Group = $gname; Class = (Get-ServerClass -Name $name); Light = 'Grey'; 'Last checked' = ''; Red = ''; Amber = ''; Green = ''; Grey = ''; 'Pass rate' = ''; Tailoring = ''; 'Top red' = $notAudited; Cells = @{} }; continue }
        if (-not $set.Reachable) { $rows += [pscustomobject]@{ Server = $name; Group = $gname; Class = (Get-ServerClass -Name $name); Light = 'Grey'; 'Last checked' = (Format-LastChecked $set.Checked); Red = ''; Amber = ''; Green = ''; Grey = ''; 'Pass rate' = ''; Tailoring = ''; 'Top red' = 'unreachable: ' + $set.Error; Cells = @{ 'Last checked' = (Get-ResultAgeColour $set.Checked) } }; continue }
        # a Health check collects Settings too: without the security policy the row is PARTIAL - grey, no counts, no pass rate
        $cov = Get-ConsoleCoverage -Console 'Security' -Server $name
        if (-not $cov.Complete) { $rows += [pscustomobject]@{ Server = $name; Group = $gname; Class = (Get-ServerClass -Name $name); Light = 'Grey'; 'Last checked' = (Format-LastChecked $cov.Checked); Red = ''; Amber = ''; Green = ''; Grey = ''; 'Pass rate' = ''; Tailoring = ''; 'Top red' = (Get-PartialRowText -Coverage $cov -Button 'Security audit'); Cells = @{ 'Last checked' = 'LightGray' } }; continue }
        $checks = Get-SecurityRows -Server $name
        $c = Get-LightCounts -Rows $checks
        $assessable = $c.Red + $c.Amber + $c.Green
        $score = ''; if ($assessable -gt 0) { $score = [string][int][math]::Floor(100.0 * $c.Green / $assessable) + '%' }   # rounded down, as the compliance figures are
        $top = @($checks | Where-Object { $_.Light -eq 'Red' } | Select-Object -First 3 | ForEach-Object { $_.Title })
        $tail = Get-TailoringSummary -Rows $checks
        # the Last checked cell by its age; an audit whose latest attempt failed paints the last good one and says so first (14-State.ps1)
        $failedNow = Get-ResultFailure $set
        if ($failedNow) { $top = @(('LATEST AUDIT FAILED at ' + (Format-LastChecked $set.LastAttempt) + ': ' + $failedNow + ' - the row shows the audit of ' + (Format-LastChecked $set.Checked))) + @($top) }
        # the policy read on the computer itself without "Run as administrator", and refused: said first, in a few words
        $pol = Get-CollectorResult -Name 'SecurityPolicy' -Server $name
        if ((Get-UnelevatedNote -Result $pol) -and $pol.PSObject.Properties['Errors'] -and @($pol.Errors).Count -gt 0) { $top = @('NOT ALL READ (not run as administrator)') + @($top) }
        # Last checked = the oldest of the collectors the audit reads (Settings, SecurityPolicy): never fresher than its weakest input
        $rows += [pscustomobject]@{ Server = $name; Group = $gname; Class = (Get-ServerClass -Name $name); Light = (Get-WorstLight -Rows $checks); 'Last checked' = (Format-LastChecked $cov.Checked); Red = $c.Red; Amber = $c.Amber; Green = $c.Green; Grey = $c.Grey; 'Pass rate' = $score; Tailoring = $tail; 'Top red' = ($top -join '; '); Cells = @{ 'Last checked' = (Get-ResultAgeColour $cov.Checked) } }
    }
    # a server never called over WinRM (winrm: no): its name cell grey, in every console
    foreach ($r in $rows) { if (Test-RemoteDisabled -Name $r.Server) { $r.Cells['Server'] = 'LightGray' } }
    return $rows
}

function Get-SecurityControlRows {
    # One row per check across the audited servers: how many of them are red, amber, green and grey for it, and WHICH
    # are red or amber.  The row's colour is its worst light (Light stays on the row for that) and the counts stand
    # beside the names, so neither is said again: a red row names its red servers, an amber row its amber ones, with no
    # word before them, and there is no Light column on the page or in the report.  Only a row that
    # has both says which is which - "a, b; amber: c": the names before the word are the red ones.
    param([string[]]$Servers)
    $audited = @($Servers | Where-Object { Test-SecurityCollected -Server $_ })
    # every audited server's rows, indexed by check once: one pass, not a pipeline per check
    $byId = @{}
    foreach ($s in $audited) {
        foreach ($r in (Get-SecurityRows -Server $s)) { $id = [string]$r.Id; if (-not $byId.ContainsKey($id)) { $byId[$id] = New-Object System.Collections.Generic.List[object] }; $byId[$id].Add($r) }
    }
    $rows = @()
    foreach ($chk in (Get-SecurityChecks)) {
        $mine = @(); if ($byId.ContainsKey([string]$chk.Id)) { $mine = $byId[[string]$chk.Id].ToArray() }
        $c = Get-LightCounts -Rows $mine
        $redServers = @(); $amberServers = @()
        foreach ($r in $mine) { if ($r.Light -eq 'Red') { $redServers += $r.Server } elseif ($r.Light -eq 'Amber') { $amberServers += $r.Server } }
        $flagged = @()
        if ($redServers.Count -gt 0) { $flagged += ($redServers -join ', ') }
        if ($amberServers.Count -gt 0) { $flagged += ($(if ($redServers.Count -gt 0) { 'amber: ' } else { '' }) + ($amberServers -join ', ')) }
        $light = 'Grey'; if ($c.Red -gt 0) { $light = 'Red' } elseif ($c.Amber -gt 0) { $light = 'Amber' } elseif ($c.Green -gt 0) { $light = 'Green' }
        # ML and Essentials action: the page and the report show the one of the framework in force (Set-SecurityFrameworkView)
        $rows += [pscustomobject]@{ Id = $chk.Id; Group = $chk.Group; Title = $chk.Title; ISM = ($chk.Ism -join ' '); ML = $(if ($chk.ML -gt 0) { "ML$($chk.ML)" } else { '' }); 'Essentials action' = (Get-CheckEssentialsActions -Id ([string]$chk.Id)); Severity = $chk.Severity; Light = $light; Red = $c.Red; Amber = $c.Amber; Green = $c.Green; Grey = $c.Grey; 'Servers red / amber' = ($flagged -join '; ') }
    }
    return $rows
}

function Get-SecuritySettingsRows {
    # Raw values next to the expected ones, for the Server config page and the report.
    param([string[]]$Servers)
    $table = Get-SecuritySettingsTable
    # the table's expected value depends on the classification, not the server: worked out once per setting, not per cell
    $defs = @(foreach ($d in @($table.Settings)) { @{ Def = $d; Base = (Get-ExpectedForClassification -Def $d) } })
    $rows = @()
    foreach ($server in $Servers) {
        if (-not (Test-SecurityCollected -Server $server)) { continue }
        $values = @{}      # (not $S next to $s: PowerShell variable names are case-insensitive)
        $sets = @()
        $a = Get-CollectorResult -Name 'Settings' -Server $server; if ($a -and $a.Reachable) { $sets += , @($a.Lines) }
        $b = Get-CollectorResult -Name 'SecurityPolicy' -Server $server; if ($b -and $b.Reachable) { $sets += , @($b.Lines) }
        if ($sets.Count -gt 0) { $values = ConvertTo-SettingsTable -LineSets $sets }
        $verdicts = @{}
        foreach ($r in (Get-SecurityRows -Server $server)) { $verdicts[$r.Id] = $r }
        foreach ($x in $defs) {
            $d = $x.Def
            $actual = '(not collected)'
            if ($values.ContainsKey($d.Key)) { $actual = [string]$values[$d.Key] } elseif ($d.Key -like 'Right:*' -and $b -and $b.Reachable -and @($b.Errors).Count -eq 0) { $actual = '(no account holds it)' }
            $v = $verdicts[$d.Id]
            $base = [string]$x.Base
            $tailored = Get-TailoredExpected -Id $d.Id -Server $server -Default $base
            # in words, and a user right by the names of its well-known holders - as the audit rows say it (Test-SettingRule)
            $baseShown = $base; $tailoredShown = $tailored
            if ([string]$d.Key -like 'Right:*') { $baseShown = Format-SidList $base; $tailoredShown = Format-SidList $tailored; if ($actual -notlike '(*') { $actual = Format-SidList $actual } }
            $exp = Get-ExpectedPhrase -Op ([string]$d.Op) -Expected $baseShown -Bare; if ($tailored -ne $base) { $exp = (Get-ExpectedPhrase -Op ([string]$d.Op) -Expected $tailoredShown -Bare) + ' (tailored)' }
            $rows += [pscustomobject]@{ Server = $server; Key = $d.Key; Actual = $actual; Expected = $exp; Check = $d.Id; Verdict = $(if ($v) { $v.Verdict } else { '' }); Light = $(if ($v) { $v.Light } else { 'Grey' }); Tailoring = $(if ($v) { [string]$v.Tailoring } else { '' }); Note = $(if ($v) { [string]$v.Note } else { '' }) }
        }
    }
    return $rows
}

function Get-SecurityDetailsHtml {
    # The double-click page for one server: one table per control group, the ISM wording under every red or amber row.
    param([string]$Server)
    $prof = Get-SecurityProfile
    $e8View = ((Get-SecurityFramework -SecurityProfile $prof) -eq 'EssentialEight')
    $facts = @(@('Profile', [string]$prof.classification), @('Framework', (Get-SecurityFrameworkText -SecurityProfile $prof)), @('Server class', $(if (Get-ServerClass -Name $Server) { Get-ServerClass -Name $Server } else { 'member' })))
    if (-not $e8View) {
        $placed = Get-ServerDomainInfo -Name $Server
        $held = @(@($placed.Domains) | ForEach-Object { [string](Get-AsdEssentials).DomainByKey[$_].Name })
        $facts += , @('ASD Essentials domain', ('{0} ({1})' -f $(if ($held.Count -gt 0) { $held -join ', ' } else { 'in no technical domain' }), [string]$placed.From))
    }
    $facts += , @('ISM release', (Get-IsmRelease))
    if (-not (Test-SecurityCollected -Server $Server)) { return (New-DetailsHtml -Title "Security audit: $Server" -Console 'Security' -Subtitle 'not audited yet (or unreachable) - press AUDIT' -Facts $facts) }
    $rows = Get-SecurityRows -Server $Server
    $c = Get-LightCounts -Rows $rows
    $set = Get-CollectorResult -Name 'Settings' -Server $Server
    $facts += @(@('Audited', $set.Checked.ToString('yyyy-MM-dd HH:mm:ss')), @('Lights', ('{0} red, {1} amber, {2} green, {3} grey' -f $c.Red, $c.Amber, $c.Green, $c.Grey)))
    $sections = @()
    foreach ($grp in ($rows | Group-Object Group)) {
        $table = @($grp.Group | ForEach-Object {
            # the Essential Eight view adds the level, and the rescinded controls a check still stands for
            $ism = $_.Ism
            if ($e8View) { if ($_.E8) { $ism = ($ism + ' ' + $_.E8 + ' (rescinded)').Trim() }; if ($_.ML -gt 0) { $ism += " (ML$($_.ML))" } }
            $first = (@(($_.Ism + ' ' + $_.E8) -split ' ' | Where-Object { $_ }) | Select-Object -First 1)
            $flagged = ($_.Light -in 'Red', 'Amber')
            [pscustomobject]@{ Light = $_.Light; Id = $_.Id; Check = $_.Title; ISM = $ism; Verdict = $_.Verdict; Evidence = $_.Evidence; Summary = $_.Summary; Items = $_.Items; Note = $_.Note
                'How to comply' = $(if ($flagged) { $_.Fix } else { '' }); 'The ISM says' = $(if ($flagged -and $first) { Get-IsmText -Id ([string]$first) } else { '' }) } })
        $sections += @{ Heading = $grp.Name; Rows = $table; Columns = @('Light', 'Id', 'Check', 'ISM', 'Verdict', 'Evidence', 'Note', 'How to comply', 'The ISM says') }
    }
    $gpoGaps = @(Get-GpoGapRows -Server $Server | Where-Object { $_.Gap })
    if ($gpoGaps.Count -gt 0) { $sections += @{ Heading = 'GPO recommendations'; Rows = $gpoGaps; Columns = @('Impact', 'Id', 'Title', 'Status', 'Now', 'Gpo', 'Value', 'Found', 'Note'); Note = 'The settings above that Group Policy does not set (or sets weaker, or does not enforce): the value now, the recommended GPO and value, and whether applying it would be felt on this server - Impact found (red), Check first (amber), No impact found / expected (blue), Not checked (grey). The whole picture is on the GPO recommendations page.' } }
    $sections += @(Get-LicensingDetailSections -Server $Server -Short)   # activation, KMS, CALs, RDSH (47-Licensing.ps1)
    $sp = Get-CollectorResult -Name 'SecurityPolicy' -Server $Server
    if ($sp -and $sp.Reachable -and @($sp.Errors).Count -gt 0) { $sections += @{ Heading = 'Policy collector errors'; Lines = @($sp.Errors); Note = 'auditpol and secedit need an administrator on the server; rows that depend on them show Amber with this reason.' } }
    return (New-DetailsHtml -Title "Security audit: $Server" -Subtitle 'every control with its evidence, the fix and the ISM wording' -Console 'Security' -Facts $facts -Sections $sections)
}

function Get-ControlDetailsHtml {
    # The Controls page double-click: one check across the servers shown.
    param([string]$Id, [string[]]$Servers)
    $chk = Get-Checks -Console 'Security' | Where-Object { $_.Id -eq $Id } | Select-Object -First 1
    if (-not $chk) { return (New-DetailsHtml -Title "Control $Id" -Console 'Security' -Subtitle 'unknown check') }
    $e8View = ((Get-SecurityFramework) -eq 'EssentialEight')
    $facts = @(@('ISM', $(if (@($chk.Ism).Count -gt 0) { $chk.Ism -join ' ' } else { 'no control of this release' })), @('ISM release', (Get-IsmRelease)))
    if ($e8View) { $facts += , @('Essential Eight level', $(if ($chk.ML -gt 0) { 'Maturity Level {0} (as marked in the ISM of {1})' -f $chk.ML, (Get-EssentialEightAsOf) } else { 'not an Essential Eight control' })) }
    else { $acts = Get-CheckEssentialsActions -Id ([string]$chk.Id); $facts += , @('ASD Essentials action', $(if ($acts) { $acts } else { 'counts for no action' })) }
    $facts += @(@('Severity', $chk.Severity), @('Group', $chk.Group), @('Collectors needed', ($chk.Needs -join ', ')), @('Applies to', $chk.Applies))
    $ismLines = @(); foreach ($ref in @($chk.Ism)) { $t = Get-IsmText -Id $ref; if ($t) { $ismLines += "$ref - $t" } }   # not $id: that is the parameter
    # the Essential Eight view: the rescinded controls the check still stands for, with their last text
    if ($e8View) { foreach ($ref in @($chk.E8)) { $t = Get-IsmText -Id $ref; if ($t) { $ismLines += "$ref - $t" } } }
    # the ASD Essentials view: the actions the check counts for and what its result shows for each, or why it counts for none
    $actionLines = @()
    if (-not $e8View) {
        $model = Get-AsdEssentials; $evMap = Get-EssentialsEvidenceMap
        foreach ($entry in @((Get-EssentialsCheckIndex).ByCheck[[string]$chk.Id])) {
            if (-not $entry) { continue }
            $actionLines += ('{0} ({1}) - {2} What the check shows: {3}' -f $entry.Action, (Get-EssentialsControlNote -Controls $entry.Controls -Replaces $entry.Replaces), [string]$model.ActionById[[string]$entry.Action].Text, [string]$entry.Shows)
        }
        foreach ($ref in @($chk.Ism)) { if ($evMap.NotUsed.ContainsKey([string]$ref)) { $actionLines += ('{0} counts for no action. {1}' -f $ref, $evMap.NotUsed[[string]$ref]) } }
        if ($actionLines.Count -eq 0) { $actionLines += 'ASD''s evidence guide names none of the controls this check cites as a potential evidence source: the check counts for no action.' }
    }
    $perServer = @()
    foreach ($s in $Servers) {
        if (-not (Test-SecurityCollected -Server $s)) { $perServer += [pscustomobject]@{ Light = 'Grey'; Server = $s; Verdict = 'not audited'; Evidence = ''; Note = '' }; continue }
        $r = Get-SecurityRows -Server $s | Where-Object { $_.Id -eq $Id } | Select-Object -First 1
        if ($r) { $perServer += [pscustomobject]@{ Light = $r.Light; Server = $s; Verdict = $r.Verdict; Evidence = $r.Evidence; Note = $r.Note } }
    }
    $sections = @(@{ Heading = 'What the ISM asks for'; Lines = $ismLines })
    if (-not $e8View) { $sections += @{ Heading = 'ASD Essentials'; Lines = $actionLines } }
    $sections += @(
        @{ Heading = 'What this check looks at'; Text = $(if ($chk.Why) { $chk.Why } else { 'see the Code Tour, topic E4' }) },
        @{ Heading = 'How to comply'; Text = $chk.Fix },
        @{ Heading = 'Servers'; Rows = $perServer; Columns = @('Light', 'Server', 'Verdict', 'Evidence', 'Note') })
    return (New-DetailsHtml -Title "$($chk.Id)  $($chk.Title)" -Subtitle 'one control across the servers shown' -Console 'Security' -Facts $facts -Sections $sections)
}

function Export-SecurityReport {
    $servers = @(Get-GridAllKeys -Grid $script:Gui['SecurityGrid'])
    $prof = Get-SecurityProfile
    $summary = @(Get-SecuritySummaryRows -Servers $servers)
    $byServer = @(); foreach ($s in $servers) { if (Test-SecurityCollected -Server $s) { $byServer += Get-SecurityRows -Server $s } }
    $byControl = @(Get-SecurityControlRows -Servers $servers)
    $settings = @(Get-SecuritySettingsRows -Servers $servers)
    # a rule for a check id that no longer exists affects nothing: amber and said so, not listed as a decision in force
    $knownChecks = @{}; foreach ($c in (Get-Checks -Console 'Security')) { $knownChecks[[string]$c.Id] = $true }
    $tail = @((Get-SecurityTailoring).rules | ForEach-Object { $known = $knownChecks.ContainsKey([string]$_.check); [pscustomobject]@{ Check = $(if ($known) { $_.check } else { [string]$_.check + ' (no such check - the rule affects nothing)' }); Scope = $_.scope; Action = $_.action; Value = $_.value; Reason = $_.reason; By = $_.by; Date = $_.date; Review = $_.review; Light = $(if ($known) { 'Grey' } else { 'Amber' }) } })
    $gpoRows = @(foreach ($s in $servers) { Get-GpoGapRows -Server $s | Where-Object { $_.Gap } })
    # the framework in force decides the red light, one column of the two check tables, and one section
    $e8View = ((Get-SecurityFramework -SecurityProfile $prof) -eq 'EssentialEight')
    $red = 'Red = Fail of Severity High'; if ($e8View) { $red = 'Red = Fail inside the maturity target or Severity High' }
    $notes = @(
        ("Security profile: classification $($prof.classification), framework $(Get-SecurityFrameworkText -SecurityProfile $prof); internet-facing servers: " + ($(if (@(Get-InternetFacingServers).Count -gt 0) { @(Get-InternetFacingServers) -join ', ' } else { 'none (tick them on the Security profile tab)' }))),
        "Lights: $red; Amber = other Fail, Warn, overdue acceptance; Green = Pass; Grey = not applicable, not assessable or risk accepted.",
        "Checks modelled on the $(Get-IsmCatalogueInfo). Expected settings table as of $((Get-SecuritySettingsTable).AsOf).",
        (Get-KnownUpdatesSourceText))
    if ($e8View) { $serverColumns = @('Server', 'Id', 'Group', 'Title', 'Ism', 'ML', 'Severity', 'Verdict', 'Light', 'Tailoring', 'Evidence', 'Note', 'Fix'); $controlColumns = @('Id', 'Group', 'Title', 'ISM', 'ML', 'Severity', 'Red', 'Amber', 'Green', 'Grey', 'Servers red / amber') }
    else { $serverColumns = @('Server', 'Id', 'Group', 'Title', 'Ism', 'Severity', 'Verdict', 'Light', 'Tailoring', 'Evidence', 'Note', 'Fix'); $controlColumns = @('Id', 'Group', 'Title', 'ISM', 'Essentials action', 'Severity', 'Red', 'Amber', 'Green', 'Grey', 'Servers red / amber') }
    $sections = @(
        @{ Name = 'By server'; Rows = $byServer; Columns = $serverColumns },
        @{ Name = 'By control'; Rows = $byControl; Columns = $controlColumns })   # no Light column: the counts say it, and the page colours the row
    if (-not $e8View) {
        $notes += 'ASD Essentials: the rating is the one an assessor recorded with a reason, else the audit''s own for the actions it rates (the Audit column; never fully effective); the evidence column counts the results of the checks that count for the action, on the audited servers of the domain. The assessment report of the ASD Essentials page has the summary by domain.'
        $sections += @{ Name = 'ASD Essentials'; Rows = @(Get-EssentialsActionRows -Servers $servers); Columns = @('Domain', 'Action', 'Principle', 'What it asks', 'Evidence', 'Audit', 'Rating', 'Reason', 'Rated by', 'Date') }
    }
    $sections += @(
        @{ Name = 'Operating system updates'; Rows = @(Get-KnownUpdateReportRows -Servers $servers); Columns = @('Build', 'KB', 'Released', 'Brings', 'Vulnerabilities fixed', 'Rated critical', 'Reported exploited', 'Rating read', 'Servers in effect', 'Servers missing', 'Known from') },
        @{ Name = 'Settings'; Rows = $settings; Columns = @('Server', 'Key', 'Actual', 'Expected', 'Check', 'Verdict', 'Tailoring', 'Light') },
        @{ Name = 'GPO recommendations'; Rows = $gpoRows; Columns = @('Server', 'Id', 'Title', 'Status', 'Now', 'Gpo', 'Value', 'Impact', 'Found', 'Impact evidence', 'Path') },
        @{ Name = 'Tailoring in force'; Rows = $tail; Columns = @('Check', 'Scope', 'Action', 'Value', 'Reason', 'By', 'Date', 'Review') })
    return (Export-ConsoleReport -Console 'Security' -Title 'Security audit report (ISM)' -Summary $summary -SummaryColumns @('Server', 'Group', 'Class', 'Light', 'Red', 'Amber', 'Green', 'Grey', 'Pass rate', 'Tailoring', 'Top red') -Notes $notes -Sections $sections)
}

# ---------------------------------------------------------------------
#  Editors: profile, tailoring rule
# ---------------------------------------------------------------------
function Show-TailoringRuleEditor {
    param($Rule)
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Tailoring rule (a recorded risk decision)'; $dlg.Size = New-Object System.Drawing.Size(640, 412); $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $y = 14
    $lbl = New-Object System.Windows.Forms.Label; $lbl.Text = 'Check:'; $lbl.Location = New-Object System.Drawing.Point(12, $y); $lbl.AutoSize = $true
    $check = New-Object System.Windows.Forms.ComboBox; $check.Location = New-Object System.Drawing.Point(175, ($y - 3)); $check.Width = 435; $check.DropDownStyle = 'DropDownList'
    foreach ($chk in (Get-Checks -Console 'Security')) { [void]$check.Items.Add("$($chk.Id)  $($chk.Title)") }
    if ($Rule) { foreach ($i in $check.Items) { if ($i -like "$($Rule.check)  *") { $check.SelectedItem = $i } } } elseif ($check.Items.Count -gt 0) { $check.SelectedIndex = 0 }
    $y += 32
    $lbl2 = New-Object System.Windows.Forms.Label; $lbl2.Text = 'Scope:'; $lbl2.Location = New-Object System.Drawing.Point(12, $y); $lbl2.AutoSize = $true
    # kind + target instead of one flat list: a fleet of hundreds of servers is typed, not scrolled
    $kind = New-Object System.Windows.Forms.ComboBox; $kind.Location = New-Object System.Drawing.Point(175, ($y - 3)); $kind.Width = 110; $kind.DropDownStyle = 'DropDownList'
    foreach ($v in 'all', 'group', 'server') { [void]$kind.Items.Add($v) }
    $target = New-Object System.Windows.Forms.ComboBox; $target.Location = New-Object System.Drawing.Point(290, ($y - 3)); $target.Width = 320
    Set-ComboTypeAhead -Combo $target
    $script:Gui['Tips'].SetToolTip($target, 'Type part of the name - matching groups or servers are suggested.')
    $fillTarget = {
        $target.Items.Clear(); $target.Text = ''
        switch ([string]$kind.SelectedItem) {
            'group'  { foreach ($g in $script:Groups) { [void]$target.Items.Add($g.Name) }; $target.Enabled = $true }
            'server' { foreach ($s in (Get-UniqueNames (@($script:Groups) | ForEach-Object { $_.Servers }))) { [void]$target.Items.Add($s) }; $target.Enabled = $true }
            default  { $target.Enabled = $false }
        }
    }
    $kind.Add_SelectedIndexChanged($fillTarget)
    $kind.SelectedItem = 'all'
    # the kind in lower case: a hand-written "Group:Web tier" works in the resolver (-match ignores case), and the combo's
    # SelectedItem does not - left as it was, the editor would show "all" and OK would widen the rule to every server
    if ($Rule -and [string]$Rule.scope -match '^(group|server):(.+)$') { $kind.SelectedItem = $Matches[1].ToLower(); $target.Text = $Matches[2] }
    $y += 32
    $lbl3 = New-Object System.Windows.Forms.Label; $lbl3.Text = 'Action:'; $lbl3.Location = New-Object System.Drawing.Point(12, $y); $lbl3.AutoSize = $true
    $action = New-Object System.Windows.Forms.ComboBox; $action.Location = New-Object System.Drawing.Point(175, ($y - 3)); $action.Width = 200; $action.DropDownStyle = 'DropDownList'
    foreach ($v in 'disable', 'downgrade', 'threshold') { [void]$action.Items.Add($v) }
    $action.SelectedItem = $(if ($Rule) { [string]$Rule.action } else { 'disable' })
    $script:Gui['Tips'].SetToolTip($action, 'disable = accepted; downgrade = Red to Amber; threshold = new value')
    $y += 32
    $fields = @{}
    foreach ($spec in @(@('value', 'Value (threshold only):'), @('reason', 'Reason (required):'), @('by', 'Decided by:'), @('date', 'Date (yyyy-MM-dd):'), @('review', 'Review date (yyyy-MM-dd):'))) {
        $l = New-Object System.Windows.Forms.Label; $l.Text = $spec[1]; $l.Location = New-Object System.Drawing.Point(12, $y); $l.AutoSize = $true
        $t = New-Object System.Windows.Forms.TextBox; $t.Location = New-Object System.Drawing.Point(175, ($y - 3)); $t.Width = 435
        if ($Rule -and $Rule.PSObject.Properties[$spec[0]]) { $t.Text = [string]$Rule.($spec[0]) }
        $dlg.Controls.Add($l); $dlg.Controls.Add($t); $fields[$spec[0]] = $t
        $y += 32
    }
    if (-not $Rule) { $fields['by'].Text = Get-OperatorIdentity; $fields['date'].Text = Get-Date -Format 'yyyy-MM-dd'; $fields['review'].Text = (Get-Date).AddMonths(6).ToString('yyyy-MM-dd') }
    $ok = New-Object System.Windows.Forms.Button; $ok.Text = 'OK'; $ok.Location = New-Object System.Drawing.Point(420, ($y + 6)); $ok.Size = New-Object System.Drawing.Size(90, 30); $ok.DialogResult = 'OK'; Set-ButtonFace -Button $ok
    $cancel = New-Object System.Windows.Forms.Button; $cancel.Text = 'Cancel'; $cancel.Location = New-Object System.Drawing.Point(520, ($y + 6)); $cancel.Size = New-Object System.Drawing.Size(90, 30); $cancel.DialogResult = 'Cancel'; Set-ButtonFace -Button $cancel
    $dlg.Controls.AddRange(@($lbl, $check, $lbl2, $kind, $target, $lbl3, $action, $ok, $cancel)); $dlg.AcceptButton = $ok; $dlg.CancelButton = $cancel
    $result = $null
    if ($dlg.ShowDialog($script:Gui['Form']) -eq 'OK') {
        $scopeText = 'all'
        if ([string]$kind.SelectedItem -ne 'all') { $scopeText = ('{0}:{1}' -f $kind.SelectedItem, $target.Text.Trim()) }
        if ($null -eq $check.SelectedItem) { $null = Show-PatcherMessage -Text ("The rule names a check that no longer exists ('{0}'); pick a check, or remove the rule." -f $(if ($Rule) { [string]$Rule.check } else { '' })) -Icon 'Warning' }
        elseif (-not $fields['reason'].Text.Trim()) { $null = Show-PatcherMessage -Text 'A reason is required - this is a recorded risk decision.' -Icon 'Warning' }
        elseif ([string]$action.SelectedItem -eq 'threshold' -and -not $fields['value'].Text.Trim()) { $null = Show-PatcherMessage -Text 'A threshold rule needs the value it approves (Value).' -Icon 'Warning' }
        elseif (@($fields['date'].Text.Trim(), $fields['review'].Text.Trim()) | Where-Object { $_ -notmatch '^\d{4}-\d{2}-\d{2}$' -or -not ([datetime]::TryParseExact($_, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture, 'None', [ref][datetime]::MinValue)) }) { $null = Show-PatcherMessage -Text 'Date and review date must be real dates written yyyy-MM-dd, e.g. 2027-04-20.' -Icon 'Warning' }
        elseif ([string]$kind.SelectedItem -ne 'all' -and -not $target.Text.Trim()) { $null = Show-PatcherMessage -Text 'Name the group or server the rule applies to (or choose scope "all").' -Icon 'Warning' }
        else {
            $id = ([string]$check.SelectedItem -split '  ')[0]
            $result = New-TailoringRule -Check $id -Scope $scopeText -Action ([string]$action.SelectedItem) -Value $fields['value'].Text.Trim() -Reason $fields['reason'].Text.Trim() -By $fields['by'].Text.Trim() -Date $fields['date'].Text.Trim() -Review $fields['review'].Text.Trim()
        }
    }
    $dlg.Dispose()
    return $result
}

# ---------------------------------------------------------------------
#  The tab: Servers | ASD Essentials | Controls | Server config | GPO recommendations | Tailoring | Security profile
# ---------------------------------------------------------------------
function Update-SecurityConfigServers {
    # The Server config page's tick list: the servers shown on the Servers page, ticks kept across refreshes.
    # A NEW list of servers (first fill, another group) starts with every server ticked when there are 8 or fewer;
    # the same list keeps whatever the user ticked - even nothing.
    param([string[]]$Servers)
    $st = $script:Gui['ConfigTicks']; if (-not $st) { return }
    $Servers = @($Servers)
    $sameNames = ((@($st.Names) -join '|') -eq ($Servers -join '|'))
    $overlap = @($Servers | Where-Object { $st.Ticks.ContainsKey($_) -and $st.Ticks[$_] }).Count
    $tickAll = ((-not $sameNames) -and $overlap -eq 0 -and $Servers.Count -le 8)
    if ($tickAll) { $st.Ticks = @{} }
    Set-TickListNames -State $st -Names $Servers -DefaultTicked $tickAll
    Update-SecurityConfigGrid
}

function Update-SecurityConfigGrid {
    # The Server config page: one row per setting, one column per ticked server, each cell coloured by its verdict
    # against data\security-settings.psd1 (tailoring included, as in the reports).  -Servers: the servers to show in
    # place of the ticked ones.
    #   "Include tailoring": each cell also names the rule in force for that server ([accepted], [threshold 10] ...),
    #   the Expected column shows a tailored value, and a row whose servers differ only in tailoring counts as a
    #   difference.  Off: the raw values only.
    #   "Differences only" keeps the rows that differ between the ticked servers that have been audited.
    param([string[]]$Servers)
    $grid = $script:Gui['SecurityConfigGrid']; if (-not $grid) { return }
    if ($null -eq $Servers) { $Servers = @(Get-TickListChecked -State $script:Gui['ConfigTicks']) }
    $Servers = @($Servers)
    $capNote = ''; $maxCols = [int]$script:Config.MaxConfigColumns
    if ($maxCols -gt 0 -and $Servers.Count -gt $maxCols) { $capNote = (' - the first {0} of {1} ticked; untick some to see others' -f $maxCols, $Servers.Count); $Servers = @($Servers[0..($maxCols - 1)]) }
    $filter = [string]$script:Gui['ConfigFilter'].Text
    $diffOnly = [bool]$script:Gui['ConfigDiffOnly'].Checked
    $withTailoring = $true; if ($script:Gui['ConfigTailoring']) { $withTailoring = [bool]$script:Gui['ConfigTailoring'].Checked }
    # every setting of the table is a row, so an un-audited server still shows the list with "(not audited)" cells
    $table = Get-SecuritySettingsTable
    $byKey = [ordered]@{}
    foreach ($d in @($table.Settings)) { if (-not $byKey.Contains($d.Key)) { $byKey[$d.Key] = @{ Expected = "$($d.Op) $(Get-ExpectedForClassification -Def $d)"; Check = $d.Id; Cells = @{} } } }
    foreach ($r in @(Get-SecuritySettingsRows -Servers $Servers)) {
        if (-not $byKey.Contains($r.Key)) { $byKey[$r.Key] = @{ Expected = $r.Expected; Check = $r.Check; Cells = @{} } }
        $byKey[$r.Key].Cells[$r.Server] = $r
    }
    $grid.BeginUpdate()
    $grid.Items.Clear(); $grid.Columns.Clear()
    [void]$grid.Columns.Add('Setting', 270); [void]$grid.Columns.Add('Expected', 170); [void]$grid.Columns.Add('Check', 90)
    for ($i = 0; $i -lt $Servers.Count; $i++) { $col = $grid.Columns.Add($Servers[$i], 190); if ($i -eq $Servers.Count - 1) { $col.Tag = 'fill:190' } }
    $shown = 0; $differ = 0; $byTailoring = 0; $tailoredRows = 0
    foreach ($key in $byKey.Keys) {
        $e = $byKey[$key]
        if ($filter -and $key.IndexOf($filter, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { continue }   # plain text: a typed '[' is not a wildcard
        # compare only the servers that have values (a server never audited is not "different")
        $vals = @(); $tails = @(); $exps = @()
        foreach ($s in $Servers) { $c = $e.Cells[$s]; if ($c) { $vals += [string]$c.Actual; $tails += [string]$c.Tailoring; $exps += [string]$c.Expected } }
        $valueDiff = (@($vals | Select-Object -Unique).Count -gt 1)
        $tailDiff = $withTailoring -and (@($tails | Select-Object -Unique).Count -gt 1)
        $isDiff = $valueDiff -or $tailDiff
        if ($isDiff) { $differ++; if (-not $valueDiff) { $byTailoring++ } }
        if (@($tails | Where-Object { $_ }).Count -gt 0) { $tailoredRows++ }
        if ($diffOnly -and -not $isDiff) { continue }
        $item = New-Object System.Windows.Forms.ListViewItem($key)
        $item.UseItemStyleForSubItems = $false
        $expText = [string]$e.Expected
        if ($withTailoring) { $tailoredExp = @($exps | Where-Object { $_ -like '*(tailored)' } | Select-Object -Unique); if ($tailoredExp.Count -gt 0) { $expText = ('{0}; tailored on {1} server(s)' -f $e.Expected, @($exps | Where-Object { $_ -like '*(tailored)' }).Count) } }
        [void]$item.SubItems.Add($expText); [void]$item.SubItems.Add([string]$e.Check)
        $tip = @()
        foreach ($s in $Servers) {
            $c = $e.Cells[$s]
            if ($c) {
                $text = [string]$c.Actual
                if ($withTailoring -and $c.Tailoring) { $text += '  [' + $c.Tailoring + ']' }
                $sub = $item.SubItems.Add($text); $sub.BackColor = (Get-LightColour $c.Light)
                $line = ('{0}: {1}' -f $s, $c.Verdict)
                if ($withTailoring -and $c.Note) { $line += ' - ' + $c.Note }
                $tip += $line
            }
            else { $sub = $item.SubItems.Add('(not audited)'); $sub.BackColor = 'WhiteSmoke'; $sub.ForeColor = 'Gray' }
        }
        $item.ToolTipText = ($tip -join "`n")
        [void]$grid.Items.Add($item); $shown++
    }
    $grid.EndUpdate()
    Update-GridSort -Grid $grid   # sorted by a heading (Set-GridSort, 07-Gui.ps1): the rows built now are the ones it puts in order
    Resize-GridFillColumn -Grid $grid
    $text = ('{0} setting(s) shown for {1} server(s); {2} differ between them' -f $shown, $Servers.Count, $differ)
    if ($withTailoring) { $text += ('{0}; {1} have a tailoring rule in force' -f $(if ($byTailoring) { " ($byTailoring by tailoring only)" } else { '' }), $tailoredRows) }
    $text += $capNote
    if ($Servers.Count -eq 0) { $text = 'tick one or more servers on the left' }
    $script:Gui['ConfigCount'].Text = $text
}

function Get-InternetFacingServers {
    # Every loaded server whose class in force is internet-facing (its own line, else its group's directive).
    $out = @()
    foreach ($g in @($script:Groups)) { foreach ($s in @($g.Servers)) { if ((Get-ServerClass -Name $s) -eq 'internet-facing') { $out += $s } } }
    return @(Get-UniqueNames $out)
}

function Save-SecurityProfileFromPage {
    # The Security profile page's Save button: the network profile to security\profile.json, and the internet-facing ticks onto
    # the servers' own group-file lines - only where the tick differs from the class in force.  A server whose group
    # directive ("# class: internet-facing") already gives what the tick says gets no entry of its own (an existing one
    # is removed), so removing the directive later still works; unticking such a server writes "; class: member".
    $prof = Get-SecurityProfile
    $prof.classification = [string]$script:Gui['SecProfileClass'].SelectedItem
    foreach ($k in @($script:SecurityFrameworks.Keys)) { if ($script:SecurityFrameworks[$k] -eq [string]$script:Gui['SecProfileFramework'].SelectedItem) { $prof.framework = $k } }
    $prof.maturityTarget = [int]$script:Gui['SecProfileML'].SelectedItem
    $prof.note = $script:Gui['SecProfileNote'].Text
    Save-SecurityProfile -SecurityProfile $prof
    $st = $script:Gui['SecProfileTicks']; $changed = 0; $failed = 0
    foreach ($name in @($st.Names)) {
        $g = Get-ServerGroup -Name $name; if (-not $g) { continue }
        $own = ''
        if ($g.PSObject.Properties['Attributes'] -and $g.Attributes) { $a = $g.Attributes[$name.ToLower()]; if ($a -and $a['class']) { $own = [string]$a['class'] } }
        $ticked = [bool]$st.Ticks[$name]
        $groupIf = ($g.Class -eq 'internet-facing')
        if ($ticked) { $want = $(if ($groupIf) { '' } else { 'internet-facing' }) } else { $want = $(if ($groupIf) { 'member' } else { '' }) }
        if ($want -eq $own) { continue }
        try { Set-ServerAttribute -Server $name -Key 'class' -Value $want; $changed++ }
        catch { $failed++; Write-PatchLog "$name - the class entry was not written: $(Get-ShortError $_)" 'ERROR' }
    }
    if ($changed -gt 0) { Get-PatchGroups | Out-Null; Clear-CheckRowCache; Write-PatchLog ("Internet-facing setting written for {0} server line(s)" -f $changed) 'OK' }
    Update-SecurityProfilePage -Force
}

function Update-SecurityProfilePage {
    # Keeps the Security profile page in step with the files.  The tick list is rebuilt from the class in force whenever the group
    # files were (re)loaded - a hand edit plus Reload shows up here - or after a save (-Force); otherwise unsaved ticks
    # survive a repaint.  The classification and maturity boxes are reloaded when profile.json changed on disk.
    param([switch]$Force)
    $st = $script:Gui['SecProfileTicks']; if (-not $st) { return }
    $prof = Get-SecurityProfile
    $names = @(Get-UniqueNames (@($script:Groups) | ForEach-Object { $_.Servers }))
    $reloaded = -not [object]::ReferenceEquals($script:Gui['SecProfileGroupsRef'], $script:Groups)
    if ($Force -or $reloaded -or (($names -join '|') -ne (@($st.Names) -join '|'))) {
        $st.Ticks = @{}
        foreach ($s in $names) { $st.Ticks[$s] = ((Get-ServerClass -Name $s) -eq 'internet-facing') }
        Set-TickListNames -State $st -Names $names
        $script:Gui['SecProfileGroupsRef'] = $script:Groups
    }
    $path = Get-SecurityProfilePath
    $fileStamp = ''; if (Test-Path -LiteralPath $path) { $fileStamp = [string](Get-Item -LiteralPath $path).LastWriteTimeUtc.Ticks }
    if ($Force -or $fileStamp -ne [string]$script:Gui['SecProfileStamp']) {
        if ($script:Gui['SecProfileClass'].Items.Contains([string]$prof.classification)) { $script:Gui['SecProfileClass'].SelectedItem = [string]$prof.classification }
        if ($script:Gui['SecProfileML'].Items.Contains([string]$prof.maturityTarget)) { $script:Gui['SecProfileML'].SelectedItem = [string]$prof.maturityTarget }
        $script:Gui['SecProfileFramework'].SelectedItem = $script:SecurityFrameworks[(Get-SecurityFramework -SecurityProfile $prof)]
        $script:Gui['SecProfileNote'].Text = [string]$prof.note
        $script:Gui['SecProfileStamp'] = $fileStamp
    }
    $ifs = @(Get-InternetFacingServers)
    $state = 'not saved yet - the defaults apply (PROTECTED, ASD Essentials) until you press Save settings'
    if ($fileStamp) { $state = 'saved ' + (Get-Item -LiteralPath $path).LastWriteTime.ToString('yyyy-MM-dd HH:mm') }
    $script:Gui['SecProfileStatus'].Text = ('In force: classification {0}, {1} (security\profile.json {2}).  Internet-facing: {3}.  Checks modelled on the {4}.' -f $prof.classification, (Get-SecurityFrameworkText -SecurityProfile $prof), $state, $(if ($ifs.Count -gt 0) { $ifs -join ', ' } else { 'no server' }), (Get-IsmCatalogueInfo))
    if ((Get-SecurityFramework -SecurityProfile $prof) -ne 'EssentialEight') { Update-EssentialsDomainBox }   # where each server belongs (44-Security-Essentials.ps1)
}

function Set-GridColumnTitle {
    # Gives the column headed -From the heading -To.  A grid's rows are filled by heading (Set-GridRows), so the column
    # then shows the property of that name; a sort on the old heading is let go.
    param($Grid, [string]$From, [string]$To)
    if (-not $Grid -or $From -eq $To) { return }
    foreach ($col in $Grid.Columns) { if ([string]$col.Text -eq $From) { $col.Text = $To; $script:GridSort.Remove($Grid.GetHashCode()); return } }
}

function Set-SecurityFrameworkView {
    # Puts the console in the look of the framework in force - ASD Essentials, or with -EssentialEight the Essential Eight:
    #   the page "ASD Essentials" (second of the pages) is there or not;
    #   the Controls page shows each check's Essentials action, or its maturity level;
    #   the dashboard's group table shows each group's domains, or its Essential Eight figure;
    #   the box "ASD Essentials domains" is on the Security profile page or not.
    # Does nothing when the console already looks that way.
    param([switch]$EssentialEight)
    $want = 'Essentials'; if ($EssentialEight) { $want = 'EssentialEight' }
    if ([string]$script:Gui['SecurityFrameworkShown'] -eq $want) { return }
    $pages = $script:Gui['SecurityPages']; if (-not $pages) { return }
    $ess = $script:Gui['SecurityEssentialsPage']
    $shown = $pages.SelectedTab
    if ($EssentialEight) { if ($pages.TabPages.Contains($ess)) { $pages.TabPages.Remove($ess) } }
    elseif (-not $pages.TabPages.Contains($ess)) {
        # the pages are handed over again in order: a TabControl without a window yet puts an inserted page last
        $order = @($pages.TabPages | ForEach-Object { $_ })
        $pages.TabPages.Clear()
        $pages.TabPages.AddRange([System.Windows.Forms.TabPage[]](@($order[0], $ess) + @($order | Select-Object -Skip 1)))
    }
    if ($shown -and $pages.TabPages.Contains($shown)) { $pages.SelectedTab = $shown }
    if ($EssentialEight) {
        Set-GridColumnTitle -Grid $script:Gui['SecurityControlGrid'] -From 'Essentials action' -To 'ML'
        Set-GridColumnTitle -Grid $script:Gui['SecDashGroups'] -From 'Essentials domains' -To 'Essential Eight'
    } else {
        Set-GridColumnTitle -Grid $script:Gui['SecurityControlGrid'] -From 'ML' -To 'Essentials action'
        Set-GridColumnTitle -Grid $script:Gui['SecDashGroups'] -From 'Essential Eight' -To 'Essentials domains'
    }
    foreach ($col in $script:Gui['SecurityControlGrid'].Columns) { if ([string]$col.Text -eq 'ML') { $col.Width = 40 } elseif ([string]$col.Text -eq 'Essentials action') { $col.Width = 170 } }
    foreach ($col in $script:Gui['SecDashGroups'].Columns) { if ([string]$col.Text -eq 'Essential Eight') { $col.Width = 130 } elseif ([string]$col.Text -eq 'Essentials domains') { $col.Width = 310 } }
    if ($script:Gui['EssDomainBox']) { $script:Gui['EssDomainBox'].Visible = (-not $EssentialEight) }
    $script:Gui['SecurityFrameworkShown'] = $want
}

function Get-SecurityColdServers {
    # The servers shown that are audited and whose check rows are not worked out yet (Get-SecurityRows keeps them
    # under "SecurityShown|<server>"): the ones a repaint has to work through first, most of a second each.
    if (-not $script:CheckRowCache) { $script:CheckRowCache = @{} }
    return @(@(Get-SecurityShownServers) | Where-Object { -not $script:CheckRowCache.ContainsKey('SecurityShown|' + $_) -and (Test-SecurityCollected -Server $_) })
}

function Initialize-SecurityServerRows {
    # Works out and keeps what a repaint needs of one server: its check rows, what they count for each ASD
    # Essentials action, and where the server belongs.
    param([string]$Server)
    $null = Get-SecurityRows -Server $Server
    $null = Get-ServerEssentialsEvidence -Server $Server
    $null = Get-ServerDomainInfo -Name $Server
}

function Update-SecurityGrids {
    # The Security console's repaint.  The check rows of a server are worked out once and kept; the first repaint
    # after the saved audits were loaded, after an audit, or after a change that forgets the kept rows (a profile,
    # tailoring or data-file change) has them to work out for every audited server shown.  With three or more such
    # servers and the window on screen that is done behind a loading box that counts the servers off
    # (Invoke-WithLoadingBox, 07-Gui.ps1), and the pages are filled before the box closes.
    if (-not $script:Gui['SecurityGrid']) { return }
    if ($script:Gui['Loading']) { $script:Gui['RefreshAfterLoading'] = $true; return }   # a loading box is up: once it has closed
    $cold = @(Get-SecurityColdServers)
    if ($cold.Count -ge 3) {
        Invoke-WithLoadingBox -Title 'Security console' -Heading 'Working out the security checks' -Items $cold -LineFormat 'Server {0} of {1}: {2}' -Work { param($item) Initialize-SecurityServerRows -Server ([string]$item) } -Then { Update-SecurityGridsNow } -ThenText 'Filling the pages ...'
        return
    }
    Update-SecurityGridsNow
}

function Update-SecurityGridsNow {
    # Fills every page of the console from the audits on record.
    $grid = $script:Gui['SecurityGrid']
    if (-not $grid) { return }
    $servers = @(Get-UniqueNames (Get-GroupRows -Combo $script:Gui['SecurityGroupCombo'] | ForEach-Object { $_.Server }))
    $rows = @(Get-SecuritySummaryRows -Servers $servers)
    Set-GridRows -Grid $grid -Rows $rows -RowColour { param($r) Get-LightColour $r.Light } -ToolTipProperty 'Top red' -CellColourProperty 'Cells'
    $prof = Get-SecurityProfile
    $e8View = ((Get-SecurityFramework -SecurityProfile $prof) -eq 'EssentialEight')
    Set-SecurityFrameworkView -EssentialEight:$e8View
    # the ISM release the checks are modelled on is in the banner, on every page of the console: it is not said again here
    $script:Gui['SecurityCount'].Text = ('{0} server(s): {1} red, {2} amber, {3} green  |  profile {4}, {5}' -f $rows.Count, @($rows | Where-Object { $_.Light -eq 'Red' }).Count, @($rows | Where-Object { $_.Light -eq 'Amber' }).Count, @($rows | Where-Object { $_.Light -eq 'Green' }).Count, $prof.classification, $(if ($e8View) { 'Essential Eight target ML' + [string](Get-MaturityTarget) } else { 'ASD Essentials' }))
    Set-GridRows -Grid $script:Gui['SecurityControlGrid'] -Rows @(Get-SecurityControlRows -Servers $servers) -RowColour { param($r) Get-LightColour $r.Light } -ToolTipProperty 'Servers red / amber' -NoKeepChecks
    Update-SecurityConfigServers -Servers $servers
    Update-SecurityGpoGrid -Servers $servers
    # the ASD Essentials view: the domains, the evidence and the ratings are worked out once for the dashboard and the page
    $assessment = $null
    if (-not $e8View) { $assessment = Get-EssentialsAssessment -Servers $servers }
    Update-SecurityDashboard -Servers $servers -Assessment $assessment
    if (-not $e8View) { Update-SecurityEssentialsPage -Servers $servers -Assessment $assessment }
    Update-SecurityProfilePage
    Update-TailoringGrid
}

function Update-TailoringGrid {
    $grid = $script:Gui['TailoringGrid']
    if (-not $grid) { return }
    $rows = @((Get-SecurityTailoring).rules | ForEach-Object { [pscustomobject]@{ Check = $_.check; Scope = $_.scope; Action = $_.action; Value = $_.value; Reason = $_.reason; By = $_.by; Date = $_.date; Review = $_.review; Rule = $_ } })
    Set-GridRows -Grid $grid -Rows $rows -NoKeepChecks -RowColour { param($r) if (Test-TailoringOverdue -Rule $r.Rule) { 'LemonChiffon' } else { 'White' } }
}

function New-SecurityConsole {
    param($Tabs)
    $tab = Register-ConsoleTab -Tabs $Tabs -Console 'Security' -Text 'Security'
    $pages = New-Object System.Windows.Forms.TabControl; $pages.Dock = 'Fill'
    $tab.Controls.Add($pages)
    $pageServers = New-Object System.Windows.Forms.TabPage; $pageServers.Text = 'Servers'
    $pageEssentials = New-Object System.Windows.Forms.TabPage; $pageEssentials.Text = 'ASD Essentials'   # there in the ASD Essentials view only (Set-SecurityFrameworkView)
    $pageControls = New-Object System.Windows.Forms.TabPage; $pageControls.Text = 'Controls'
    $pageConfig = New-Object System.Windows.Forms.TabPage; $pageConfig.Text = 'Server config'
    $pageGpo = New-Object System.Windows.Forms.TabPage; $pageGpo.Text = 'GPO recommendations'
    $pageTailoring = New-Object System.Windows.Forms.TabPage; $pageTailoring.Text = 'Tailoring (risk decisions)'
    $pageSettings = New-Object System.Windows.Forms.TabPage; $pageSettings.Text = 'Security profile'
    $pages.TabPages.AddRange(@($pageServers, $pageEssentials, $pageControls, $pageConfig, $pageGpo, $pageTailoring, $pageSettings))
    $script:Gui['SecurityPages'] = $pages; $script:Gui['SecurityEssentialsPage'] = $pageEssentials; $script:Gui['SecurityFrameworkShown'] = 'Essentials'
    # no explainer text on the pages: each tab's tool tip says in a few words what the page shows (the manual has the rest)
    $pages.ShowToolTips = $true
    $pageServers.ToolTipText = 'One row per server; double-click for every check'
    $pageEssentials.ToolTipText = 'Domains, actions, evidence and ratings'
    $pageControls.ToolTipText = 'One row per check; double-click for the servers that fail it'
    $pageConfig.ToolTipText = 'One row per setting, a column per ticked server'
    $pageGpo.ToolTipText = 'Settings Group Policy is missing; nothing is changed here'
    $pageTailoring.ToolTipText = 'Risk decisions: disable, downgrade or threshold'
    $pageSettings.ToolTipText = 'Classification, framework, internet-facing servers, domains'
    New-SecurityGpoPage -Page $pageGpo   # 45-Security-Gpo.ps1
    New-SecurityEssentialsPage -Page $pageEssentials   # 44-Security-Essentials.ps1

    # ---- Servers page ----
    # no Light column (the row colour says it) and no Class column (the class is on the server's page and in the reports)
    $grid = New-ConsoleGrid -Columns @(@{ Name = 'Server'; Width = 180 }, @{ Name = 'Group'; Width = 100 }, @{ Name = 'Last checked'; Width = 105 }, @{ Name = 'Red'; Width = 40 }, @{ Name = 'Amber'; Width = 50 }, @{ Name = 'Green'; Width = 50 }, @{ Name = 'Grey'; Width = 45 }, @{ Name = 'Pass rate'; Width = 65 }, @{ Name = 'Tailoring'; Width = 210 }, @{ Name = 'Top red'; Width = 420; Fill = $true })
    $grid.Add_DoubleClick({   # $this = the grid; a local such as $grid is gone by the time the event fires
        if ($script:Gui['Busy']) { Show-BusyOffer 'Busy - details are available again when the current action finishes'; return }
        if ($this.SelectedItems.Count -gt 0) { $n = $this.SelectedItems[0].Text; Show-DetailsWindow -Title "Security audit: $n" -Html (Get-SecurityDetailsHtml -Server $n) }
    })
    $count = New-Object System.Windows.Forms.Label; $count.Dock = 'Top'; $count.Height = 20; $count.ForeColor = 'DimGray'; $count.Padding = New-Object System.Windows.Forms.Padding(4, 3, 0, 0)
    # the grid above a divider, the compliance dashboard below it (46-Security-Compliance.ps1); the dashboard keeps its
    # height when the window grows, the grid takes the rest
    $srvSplit = New-Object System.Windows.Forms.SplitContainer; $srvSplit.Dock = 'Fill'; $srvSplit.Orientation = 'Horizontal'; $srvSplit.FixedPanel = 'Panel2'
    $srvSplit.Panel1.Controls.Add($grid); $srvSplit.Panel1.Controls.Add($count); $grid.BringToFront()   # the row count sits above the grid
    New-SecurityDashboard -Panel $srvSplit.Panel2
    $script:Gui['SecurityServersSplit'] = $srvSplit
    $pageServers.Controls.Add($srvSplit)
    $pageServers.Add_Resize({
        # the divider's first place: the dashboard's charts in full; afterwards wherever the operator drags it
        $s = $script:Gui['SecurityServersSplit']
        # a short page (a 1366 x 768 screen) still gets a usable share - the charts scroll - never the 46-px strip a SplitContainer starts with
        if (-not $script:Gui['SecDashPlaced'] -and $s.Height -gt 200) { try { $want = $s.Height - 400; if ($want -lt 160) { $want = [int]($s.Height * 0.5) }; $s.SplitterDistance = $want; $script:Gui['SecDashPlaced'] = $true } catch { } }
    })
    $script:Gui['SecurityCount'] = $count
    $script:Gui['SecurityGrid'] = $grid
    $toolbar = New-ConsoleToolbar -Tab $pageServers
    $combo = New-GroupPicker -Toolbar $toolbar -OnChange { Update-SecurityGrids }
    $script:Gui['SecurityGroupCombo'] = $combo
    $toolbar.Controls.Add((New-GuiButton -Text 'AUDIT (ticked or all)' -X 235 -Y 8 -W 170 -Colour 'LightSkyBlue' -ReadOnly -Tip 'Every Security collector on the ticked servers; read-only' -OnClick {
        Invoke-GuiAction -Name 'Security audit' -ReadOnly -Action {
            $servers = @(Get-GridChecked -Grid $script:Gui['SecurityGrid'])
            if ($servers.Count -eq 0) { $servers = @(Get-GridAllKeys -Grid $script:Gui['SecurityGrid']) }
            if ($servers.Count -eq 0) { Show-GuiNotice 'No servers in the list.'; return }
            Invoke-SecurityAudit -ComputerName $servers
            $rows = @(Get-SecuritySummaryRows -Servers $servers)
            Write-PatchLog ("AUDIT by {0}: {1} server(s) - {2} red, {3} amber, {4} green" -f (Get-OperatorIdentity), $servers.Count, @($rows | Where-Object { $_.Light -eq 'Red' }).Count, @($rows | Where-Object { $_.Light -eq 'Amber' }).Count, @($rows | Where-Object { $_.Light -eq 'Green' }).Count) 'INFO'
        }
    }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Tick all' -X 410 -Y 8 -W 70 -ReadOnly -OnClick { Set-GridChecks -Grid $script:Gui['SecurityGrid'] -Checked $true }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Untick all' -X 485 -Y 8 -W 70 -ReadOnly -OnClick { Set-GridChecks -Grid $script:Gui['SecurityGrid'] -Checked $false }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Report (HTML + CSV)' -X 560 -Y 8 -W 150 -ReadOnly -OnClick {
        Invoke-GuiAction -Name 'Security report' -NoRepaint -ReadOnly -Action { Show-ReportDone -Report (Export-SecurityReport) }
    }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Open reports folder' -X 715 -Y 8 -W 140 -ReadOnly -OnClick { Invoke-GuiAction -Name 'Open reports folder' -NoRepaint -ReadOnly -Action { Open-ReportFolder } }))
    # the row count label sits above the grid (see the grid block); its tool tip is the page tab's
    $script:Gui['Tips'].SetToolTip($count, $pageServers.ToolTipText)
    $srvSplit.BringToFront()

    # ---- Controls page ----
    # no Light column (the row colour and the four counts say it); the last column names the servers behind the Red and
    # the Amber count.  The column after ISM is the framework's: the Essentials action, or ML (Set-SecurityFrameworkView)
    $cgrid = New-ConsoleGrid -NoCheckBoxes -Columns @(@{ Name = 'Id'; Width = 95 }, @{ Name = 'Group'; Width = 150 }, @{ Name = 'Title'; Width = 380 }, @{ Name = 'ISM'; Width = 150 }, @{ Name = 'Essentials action'; Width = 170 }, @{ Name = 'Severity'; Width = 60 }, @{ Name = 'Red'; Width = 40 }, @{ Name = 'Amber'; Width = 50 }, @{ Name = 'Green'; Width = 50 }, @{ Name = 'Grey'; Width = 45 }, @{ Name = 'Servers red / amber'; Width = 350; Fill = $true })
    $cgrid.Add_DoubleClick({
        if ($script:Gui['Busy']) { Show-BusyOffer 'Busy - details are available again when the current action finishes'; return }
        if ($this.SelectedItems.Count -gt 0) { $id = $this.SelectedItems[0].Text; $servers = @(Get-UniqueNames (Get-GroupRows -Combo $script:Gui['SecurityGroupCombo'] | ForEach-Object { $_.Server })); Show-DetailsWindow -Title "Control $id" -Html (Get-ControlDetailsHtml -Id $id -Servers $servers) }
    })
    $pageControls.Controls.Add($cgrid); $script:Gui['SecurityControlGrid'] = $cgrid

    # ---- Server config page: one row per setting, one column per ticked server (compare, or look at one) ----
    $cfgTicks = New-TickList -Title 'Servers to show' -OnChange { Update-SecurityConfigGrid }
    $cfgBar = New-Object System.Windows.Forms.Panel; $cfgBar.Dock = 'Top'; $cfgBar.Height = 34
    $cfgFl = New-Object System.Windows.Forms.Label; $cfgFl.Text = 'Filter settings:'; $cfgFl.Location = New-Object System.Drawing.Point(8, 10); $cfgFl.AutoSize = $true
    $cfgFilter = New-Object System.Windows.Forms.TextBox; $cfgFilter.Location = New-Object System.Drawing.Point(100, 6); $cfgFilter.Width = 200
    $cfgFilter.Add_TextChanged({ Update-SecurityConfigGrid })
    $cfgDiff = New-Object System.Windows.Forms.CheckBox; $cfgDiff.Text = 'Differences only'; $cfgDiff.Location = New-Object System.Drawing.Point(315, 8); $cfgDiff.AutoSize = $true
    $cfgDiff.Add_CheckedChanged({ Update-SecurityConfigGrid })
    $cfgTail = New-Object System.Windows.Forms.CheckBox; $cfgTail.Text = 'Include tailoring'; $cfgTail.Location = New-Object System.Drawing.Point(445, 8); $cfgTail.AutoSize = $true; $cfgTail.Checked = $true
    $script:Gui['Tips'].SetToolTip($cfgTail, 'Ticked: each cell names the tailoring rule in force')
    $cfgTail.Add_CheckedChanged({ Update-SecurityConfigGrid })
    $cfgCount = New-Object System.Windows.Forms.Label; $cfgCount.Location = New-Object System.Drawing.Point(580, 10); $cfgCount.AutoSize = $true; $cfgCount.ForeColor = 'DimGray'
    $cfgBar.Controls.AddRange(@($cfgFl, $cfgFilter, $cfgDiff, $cfgTail, $cfgCount))
    $cfgGrid = New-ConsoleGrid -NoCheckBoxes -Columns @(@{ Name = 'Setting'; Width = 270 }, @{ Name = 'Expected'; Width = 150 }, @{ Name = 'Check'; Width = 90 })
    $script:Gui['Tips'].SetToolTip($cfgDiff, 'Keeps the rows whose values differ between the ticked servers')
    $script:Gui['Tips'].SetToolTip($cfgCount, $pageConfig.ToolTipText)
    $pageConfig.Controls.Add($cfgGrid); $pageConfig.Controls.Add($cfgBar); $pageConfig.Controls.Add($cfgTicks.Panel); $cfgGrid.BringToFront()
    $script:Gui['SecurityConfigGrid'] = $cfgGrid; $script:Gui['ConfigTicks'] = $cfgTicks; $script:Gui['ConfigFilter'] = $cfgFilter; $script:Gui['ConfigDiffOnly'] = $cfgDiff; $script:Gui['ConfigTailoring'] = $cfgTail; $script:Gui['ConfigCount'] = $cfgCount

    # ---- Security profile page: what the ratings are measured against ----
    #   box 1: the network's classification, the framework the console shows, and the Essential Eight target (security\profile.json)
    #   box 2: which SERVERS face the internet - written onto each server's own group-file line ("; class: internet-facing")
    #   box 3 (the ASD Essentials view): the domain each server belongs to and what placed it there, to the right of
    #          the two; it takes the width and the height the page has left (44-Security-Essentials.ps1)
    $pageSettings.AutoScroll = $true
    $prof = Get-SecurityProfile
    $box1 = New-Object System.Windows.Forms.GroupBox; $box1.Text = 'Network classification and framework (apply to every server)'; $box1.Location = New-Object System.Drawing.Point(12, 8); $box1.Size = New-Object System.Drawing.Size(560, 84)
    # labels 24 px above their combos: an AutoSize label is 21 px tall and would hide the combo's top edge
    $pl1 = New-Object System.Windows.Forms.Label; $pl1.Text = 'Classification of the network:'; $pl1.Location = New-Object System.Drawing.Point(12, 24); $pl1.AutoSize = $true
    $pCls = New-Object System.Windows.Forms.ComboBox; $pCls.Location = New-Object System.Drawing.Point(12, 48); $pCls.Width = 220; $pCls.DropDownStyle = 'DropDownList'
    foreach ($v in 'Non-classified', 'OFFICIAL', 'OFFICIAL: Sensitive', 'PROTECTED', 'SECRET', 'TOP SECRET') { [void]$pCls.Items.Add($v) }
    if ($pCls.Items.Contains([string]$prof.classification)) { $pCls.SelectedItem = [string]$prof.classification } else { $pCls.SelectedItem = 'PROTECTED' }
    $pl5 = New-Object System.Windows.Forms.Label; $pl5.Text = 'Framework:'; $pl5.Location = New-Object System.Drawing.Point(250, 24); $pl5.AutoSize = $true
    $pFw = New-Object System.Windows.Forms.ComboBox; $pFw.Location = New-Object System.Drawing.Point(250, 48); $pFw.Width = 160; $pFw.DropDownStyle = 'DropDownList'
    foreach ($v in @($script:SecurityFrameworks.Values)) { [void]$pFw.Items.Add($v) }
    $pl2 = New-Object System.Windows.Forms.Label; $pl2.Text = 'Essential Eight target:'; $pl2.Location = New-Object System.Drawing.Point(430, 24); $pl2.AutoSize = $true
    $pMl = New-Object System.Windows.Forms.ComboBox; $pMl.Location = New-Object System.Drawing.Point(430, 48); $pMl.Width = 100; $pMl.DropDownStyle = 'DropDownList'
    foreach ($v in '1', '2', '3') { [void]$pMl.Items.Add($v) }
    $pMl.SelectedItem = [string]$prof.maturityTarget; if (-not $pMl.SelectedItem) { $pMl.SelectedItem = '2' }
    # the maturity target belongs to the Essential Eight: it can be set while that framework is the one picked
    $pFw.Add_SelectedIndexChanged({
        $on = ([string]$this.SelectedItem -eq $script:SecurityFrameworks['EssentialEight'])
        if ($script:Gui['SecProfileML']) { $script:Gui['SecProfileML'].Enabled = $on; $script:Gui['SecProfileMLLabel'].Enabled = $on }
    })
    $script:Gui['SecProfileML'] = $pMl; $script:Gui['SecProfileMLLabel'] = $pl2
    $pFw.SelectedItem = $script:SecurityFrameworks[(Get-SecurityFramework -SecurityProfile $prof)]
    $script:Gui['Tips'].SetToolTip($pCls, 'Picks the ISM catalogue column; other controls go Grey')
    $script:Gui['Tips'].SetToolTip($pFw, 'What the console and its reports show beside the ISM')
    $script:Gui['Tips'].SetToolTip($pMl, 'A failing control at or below this level is Red, above it Amber')
    $box1.Controls.AddRange(@($pl1, $pCls, $pl5, $pFw, $pl2, $pMl))

    $box2 = New-Object System.Windows.Forms.GroupBox; $box2.Text = 'Internet-facing servers';   # what to do is the caption of the list inside it
 $box2.Location = New-Object System.Drawing.Point(12, 100); $box2.Size = New-Object System.Drawing.Size(560, 230)
    $ifTicks = New-TickList -Title 'Tick the servers that face the internet' -Width 440
    $ifTicks.Panel.Dock = 'None'; $ifTicks.Panel.Location = New-Object System.Drawing.Point(12, 20); $ifTicks.Panel.Size = New-Object System.Drawing.Size(440, 200)
    $ifTip = 'An internet-facing server has the shorter patch timeframes'
    foreach ($ctl in @($ifTicks.Panel) + @($ifTicks.Panel.Controls)) { $script:Gui['Tips'].SetToolTip($ctl, $ifTip) }
    $box2.Controls.AddRange(@($ifTicks.Panel))

    $pl4 = New-Object System.Windows.Forms.Label; $pl4.Text = 'Note:'; $pl4.Location = New-Object System.Drawing.Point(14, 344); $pl4.AutoSize = $true
    $pNote = New-Object System.Windows.Forms.TextBox; $pNote.Location = New-Object System.Drawing.Point(60, 341); $pNote.Width = 370; $pNote.Text = [string]$prof.note
    $pSave = New-GuiButton -Text 'Save settings' -X 442 -Y 336 -W 130 -H 32 -Colour 'LightGreen' -Tip 'Writes security\profile.json and recomputes every rating' -OnClick {
        Invoke-GuiAction -Name 'Security settings' -Action { Save-SecurityProfileFromPage } }   # writes group files: not read-only
    $pStatus = New-Object System.Windows.Forms.Label; $pStatus.Location = New-Object System.Drawing.Point(14, 380); $pStatus.AutoSize = $true; $pStatus.MaximumSize = New-Object System.Drawing.Size(560, 0); $pStatus.ForeColor = 'DimGray'
    $box3 = New-EssentialsDomainBox
    $box3.Location = New-Object System.Drawing.Point(584, 8)
    $pageSettings.Controls.AddRange(@($box1, $box2, $pl4, $pNote, $pSave, $pStatus, $box3))
    $pageSettings.Add_Resize({
        # the box of the domains takes what the page has left, and never less than its list needs
        $b = $script:Gui['EssDomainBox']
        if ($b) { $b.Size = New-Object System.Drawing.Size(([Math]::Max(560, $this.ClientSize.Width - $b.Left - 12)), ([Math]::Max(330, $this.ClientSize.Height - $b.Top - 12))) }
    })
    $script:Gui['SecProfileClass'] = $pCls; $script:Gui['SecProfileFramework'] = $pFw; $script:Gui['SecProfileTicks'] = $ifTicks; $script:Gui['SecProfileNote'] = $pNote; $script:Gui['SecProfileStatus'] = $pStatus

    # ---- Tailoring page ----
    $tgrid = New-ConsoleGrid -Columns @(@{ Name = 'Check'; Width = 95 }, @{ Name = 'Scope'; Width = 180 }, @{ Name = 'Action'; Width = 80 }, @{ Name = 'Value'; Width = 80 }, @{ Name = 'Reason'; Width = 420; Fill = $true }, @{ Name = 'By'; Width = 150 }, @{ Name = 'Date'; Width = 85 }, @{ Name = 'Review'; Width = 85 })
    # Rules are matched by object identity (the grid row keeps a reference to the rule it shows), never by
    # check + scope + date - two rules may share all three.  Every handler runs through Invoke-GuiAction.
    $tgrid.Add_DoubleClick({
        Invoke-GuiAction -Name 'Edit tailoring rule' -ReadOnly -Action {
            $row = Get-GridSelectedRow -Grid $script:Gui['TailoringGrid']; if (-not $row) { return }
            if (-not (Test-GuiDialogAllowed 'The rule editor')) { return }
            $edited = Show-TailoringRuleEditor -Rule $row.Rule
            if ($edited) {
                $t = Get-SecurityTailoring
                if (@($t.rules | Where-Object { [object]::ReferenceEquals($_, $row.Rule) }).Count -eq 0) { Write-PatchLog 'That rule is no longer in tailoring.json (changed on disk?) - the grid was reloaded, try again' 'WARN'; return }
                $t.rules = @($t.rules | ForEach-Object { if ([object]::ReferenceEquals($_, $row.Rule)) { $edited } else { $_ } })
                Save-SecurityTailoring -Tailoring $t
            }
        }
    })
    $pageTailoring.Controls.Add($tgrid); $script:Gui['TailoringGrid'] = $tgrid
    $tbar = New-ConsoleToolbar -Tab $pageTailoring
    $tbar.Controls.Add((New-GuiButton -Text 'Add rule...' -X 8 -Y 8 -W 110 -ReadOnly -OnClick {
        Invoke-GuiAction -Name 'Add tailoring rule' -ReadOnly -Action {
            if (-not (Test-GuiDialogAllowed 'The rule editor')) { return }
            $r = Show-TailoringRuleEditor
            if ($r) { $t = Get-SecurityTailoring; $t.rules = @($t.rules) + $r; Save-SecurityTailoring -Tailoring $t }
        }
    }))
    $tbar.Controls.Add((New-GuiButton -Text 'Remove rules (ticked)' -X 125 -Y 8 -W 150 -ReadOnly -OnClick {
        Invoke-GuiAction -Name 'Remove tailoring rules' -ReadOnly -Action {
            $drop = @($script:Gui['TailoringGrid'].Items | Where-Object { $_.Checked } | ForEach-Object { $_.Tag.Rule })
            if ($drop.Count -eq 0) { return }
            if (-not (Test-GuiDialogAllowed 'The remove confirmation')) { return }
            if ((Show-PatcherMessage -Text "Remove $($drop.Count) rule(s)? The risk decision record goes with them." -Buttons 'YesNo' -Icon 'Warning' -Default 'Button2') -ne 'Yes') { return }
            $t = Get-SecurityTailoring
            $t.rules = @($t.rules | Where-Object { $rr = $_; @($drop | Where-Object { [object]::ReferenceEquals($_, $rr) }).Count -eq 0 })
            Save-SecurityTailoring -Tailoring $t
        }
    }))
    $tbar.Controls.Add((New-GuiButton -Text 'Open tailoring.json' -X 280 -Y 8 -W 140 -ReadOnly -OnClick {
        Invoke-GuiAction -Name 'Open tailoring.json' -NoRepaint -ReadOnly -Action { $p = Get-TailoringPath; if (-not (Test-Path -LiteralPath $p)) { Save-SecurityTailoring -Tailoring (Get-SecurityTailoring) }; Start-Process notepad.exe -ArgumentList ('"{0}"' -f $p) } }))
    $tbar.Controls.Add((New-GuiButton -Text 'Reload from file' -X 425 -Y 8 -W 120 -ReadOnly -OnClick { Invoke-GuiAction -Name 'Reload tailoring' -ReadOnly -Action { Clear-JsonCache } }))
    $tgrid.BringToFront()

    $script:Gui['SecurityBanner'] = New-ConsoleBanner -Tab $tab -Console 'Security' -Title 'SECURITY CONSOLE' -Subtitle ('ISM audit, modelled on the ISM of {0} - audit policy, local security policy, hardening - profile, tailoring, traffic lights - read-only' -f (Get-IsmRelease))
    $pages.BringToFront()
    Register-ConsoleRefresher -Console 'Security' -Refresh { Update-SecurityGrids }
}
