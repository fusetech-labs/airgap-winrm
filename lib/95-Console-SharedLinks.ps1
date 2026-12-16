# =====================================================================
#  95-Console-SharedLinks.ps1  -  THE SHARED LINKS CONSOLE: LINKS, SUPPORT, LICENCES
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  The web portals of an environment - the consoles of the hypervisor, the hardware, the backup and the security
#  products - as one set of link buttons for every administrator who uses this toolkit folder.  Each link can
#  carry its support details (who to call, the account and the contract number) and its licences (how many,
#  until when, and where the key is kept).  All of it is kept in portals.json beside the settings file; every
#  save reads the file first, so two administrators who each add a link both keep theirs.
#
#  NO PASSWORD AND NO LICENCE KEY IS KEPT HERE.  There is no field for one, and a text that looks like a licence
#  key is refused (Get-PortalSecretProblem): a licence has a note of where its key is kept instead.
#
#  A link is opened with the default browser of this computer, and only when its address is a plain http or
#  https address with no user name in it (Test-PortalAddress).  That is checked again at every press - the file
#  can be edited by hand - so a press never starts a program.
#
#  "Find portals..." offers two things.  What the Network check of the Networks tab has read on the servers of
#  the lists: the sites of a web server, the addresses HTTP.sys answers, and the ports that listen as a web
#  server, named by data\portal-catalogue.psd1 where it knows the program (Find-FleetPortals).  And what the
#  network discovery knows of the hosts that are in NO list - an appliance, a Linux server, a management card:
#  a host whose name the catalogue knows (a vCenter, a Nessus scanner ...), and a host a listed server was seen
#  to call on the port of a console or on a web port (Find-NetworkPortals; the hosts are those of the "Hosts not
#  in a list" view, 94-Networks-Hosts.ps1).  The window has two ticks that find more, both unset when it opens.
#  The first looks for the hosts in no list - the directory and DNS, as Find hosts of the Networks tab does
#  without its online check.  The second is the one step that sends anything to a host: each of those hosts is
#  asked for its first web page - a connection to the ports the catalogue names, "GET /", no logon - and a page
#  is offered under its own title (Read-HostPages).  Nothing is sent to a server to find portals, and nothing
#  becomes a link that the administrator has not ticked.
#
#  The view "Remote Desktop" - every server of the lists, a click starts a session - is in
#  96-SharedLinks-RemoteDesktop.ps1.
# ---------------------------------------------------------------------
#  REVIEW RECORD  -  95-Console-SharedLinks.ps1
#  New in version 2.5.  What is written is portals.json.  The one step that sends anything to a host is the second
#  tick of "Find portals...": a connection to the ports the catalogue names and "GET /" - no logon, no cookie - to
#  a host that is no workstation, has no public address and is not most likely gone.  What a host answers is
#  text from outside: of it the status, where it sends the reader on, and the title are read, and the title is
#  only ever shown and offered as the name of a link.
#  2026-12-16 (CR44, see CODE-REVIEW.md): in the Portals found window the line beside the heading runs on to a
#  second line where it is longer than the window is wide.
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : __________CF____________________   Date : __________15-12-2026____________
#  Verdict    : [X] Approved   [ ] Approved with comments   [ ] Changes required
#  Comments   :
#    -
# =====================================================================

# The support details of a link: the name in the file, then what the window calls it
$script:PortalSupportFields = @(@('Phone', 'Support phone'), @('Email', 'Support email'), @('Portal', 'Support portal'), @('Account', 'Account number'),
    @('Contract', 'Contract number'), @('Ends', 'Contract ends'), @('Hours', 'Support hours'), @('Note', 'Support note'))
$script:PortalLicenceModels = @('per processor', 'per core', 'per device', 'per user', 'per instance', 'per site', 'subscription')
# The one table of every link.  The hours and the support portal of a link are with the selected link below the
# table, on its page and in the report's CSV.
$script:PortalViews = [ordered]@{
    Records = @{ Text = 'Support and licences'; Heading = 'SUPPORT AND LICENCES'; Columns = @('Status:90', 'Link:140', 'Kind:60', 'Item:155', 'Ends:78', 'Days left:60', 'Phone:100', 'Email:145', 'Account number:105', 'Model:85', 'Quantity:58', 'Key kept at:115', 'Note:85*') }
}
$script:PortalRecordColumns = @('Status', 'Link', 'Vendor', 'Kind', 'Item', 'Ends', 'Days left', 'Phone', 'Email', 'Account number', 'Hours', 'Support portal', 'Model', 'Quantity', 'Key kept at', 'Note')   # the report's CSV: every column
$script:PortalDetailColumns = @('Field:130', 'Value:260*')
$script:PortalLicenceColumns = @('Status:90', 'Product:150', 'Model:95', 'Quantity:60', 'Ends:80', 'Days left:60', 'Key kept at:100*')   # its note is in the Support and licences view, on the page of the link and in the report

# ---------------------------------------------------------------------
#  WHAT MAY BE KEPT, AND WHAT MAY BE OPENED
# ---------------------------------------------------------------------
function Get-PortalCatalogue {
    # data\portal-catalogue.psd1: the categories in their order, the addresses of Windows itself that are no portal,
    # the products a found address is named by, the consoles of what is no server of the lists (Appliances), and
    # for the second tick of Find portals... the ports a host is asked on (PagePorts, twenty at most), the words in the
    # title of a page that say what it is (PageTitles) and the titles that say nothing (NotTitles).
    # Without the file: one category, nothing known, no host asked.
    $data = Import-ToolData -Name 'portal-catalogue.psd1'
    $cat = @{ Categories = @('Other'); NotPortals = @(); NotSites = @(); Known = @(); Appliances = @(); PagePorts = @(); PageTitles = @(); NotTitles = @() }
    if ($data) {
        if (@($data.Categories).Count -gt 0) { $cat.Categories = @($data.Categories | ForEach-Object { [string]$_ }) }
        $cat.NotPortals = @($data.NotPortals | Where-Object { $_ }); $cat.NotSites = @($data.NotSites | Where-Object { $_ }); $cat.Known = @($data.Known | Where-Object { $_ })
        $cat.Appliances = @($data.Appliances | Where-Object { $_ })
        $cat.PagePorts = @($data.PagePorts | Where-Object { $_ -is [int] -and $_ -ge 1 -and $_ -le 65535 } | Select-Object -Unique -First 20)
        $cat.PageTitles = @($data.PageTitles | Where-Object { $_ -and $_.Title }); $cat.NotTitles = @($data.NotTitles | Where-Object { $_ } | ForEach-Object { [string]$_ })
    }
    return $cat
}

function Test-PortalAddress {
    # '' when the address can be a link; otherwise what is wrong with it.  Only http and https: Windows starts
    # whatever program an address of another kind names, and a file path would run the file.
    param([string]$Address)
    $a = ([string]$Address).Trim()
    if (-not $a) { return 'Give the address of the portal: https://...' }
    if ($a.Length -gt 300) { return 'The address is longer than 300 characters.' }
    if ($a -match '[\s"<>|^`{}\\]' -or $a -match '[\x00-\x1F\x7F]') { return 'The address has a space or a character an address cannot have.' }
    if ($a -notmatch '^(?i)https?://[^/]') { return 'The address must start with https:// or http://' }
    $uri = $null
    if (-not [System.Uri]::TryCreate($a, [System.UriKind]::Absolute, [ref]$uri) -or -not $uri.Host) { return 'The address is not a web address.' }
    if ($uri.Scheme -ne 'http' -and $uri.Scheme -ne 'https') { return 'The address must start with https:// or http://' }
    if ($uri.UserInfo) { return 'The address has a user name in it (the part before @) - leave it out.' }
    return ''
}

function Get-PortalSecretProblem {
    # '' when a text can be kept; otherwise why not.  A licence key is groups of five letters and digits with a
    # dash between them (four groups or more, a digit among them): such a text is refused wherever it is typed.
    # Four words of five letters with dashes between them have no digit, and are kept.
    param([string]$Text)
    foreach ($m in [regex]::Matches([string]$Text, '(?i)(?<![A-Z0-9])[A-Z0-9]{5}(-[A-Z0-9]{5}){3,}(?![A-Z0-9])')) {
        if ($m.Value -match '\d') { return 'This looks like a licence key. No key is kept here - write where the key is kept instead.' }
    }
    return ''
}

function ConvertTo-PortalDate {
    # '2027-06-30' -> the date; $null when the text is empty or is not a date written year-month-day
    param([string]$Text)
    $d = [datetime]::MinValue
    if ([datetime]::TryParseExact(([string]$Text).Trim(), 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$d)) { return $d }
    return $null
}

function Get-PortalEndStatus {
    # What an end date means today: Word (Expired, Ends soon, Current, No end date, Date not understood), Days (those
    # left; negative = past) and the colour of the cell that says so.  "Soon" is the days of the Settings tab
    # (PortalLicenceWarnDays; 0 = never).
    param([string]$Ends, [datetime]$Now = (Get-Date))
    if (-not ([string]$Ends).Trim()) { return [pscustomobject]@{ Word = 'No end date'; Days = ''; Colour = '' } }
    $d = ConvertTo-PortalDate $Ends
    if ($null -eq $d) { return [pscustomobject]@{ Word = 'Date not understood'; Days = ''; Colour = 'Khaki' } }
    $days = [int][math]::Floor(($d.Date - $Now.Date).TotalDays)
    if ($days -lt 0) { return [pscustomobject]@{ Word = 'Expired'; Days = [string]$days; Colour = 'LightCoral' } }
    $warn = [int]$script:Config.PortalLicenceWarnDays
    if ($warn -gt 0 -and $days -le $warn) { return [pscustomobject]@{ Word = 'Ends soon'; Days = [string]$days; Colour = 'Khaki' } }
    return [pscustomobject]@{ Word = 'Current'; Days = [string]$days; Colour = '' }
}

function Get-PortalAddressKey {
    # Two addresses that open the same page are one: capitals, a slash at the end and the port every browser assumes aside
    param([string]$Address)
    $a = ([string]$Address).Trim().ToLowerInvariant()
    $a = $a -replace '^(http://[^/:]+):80(/|$)', '$1$2' -replace '^(https://[^/:]+):443(/|$)', '$1$2'
    return $a.TrimEnd('/')
}

# ---------------------------------------------------------------------
#  THE LINKS THE ADMINISTRATORS KEEP (portals.json)
# ---------------------------------------------------------------------
function ConvertTo-PortalRecord {
    # A link as the console works with it, from what the file or a window holds: every text trimmed, every field there
    param($Item)
    $support = [ordered]@{}
    foreach ($f in $script:PortalSupportFields) { $v = ''; if ($Item.Support) { $v = ([string]$Item.Support.($f[0])).Trim() }; $support[$f[0]] = $v }
    $licences = @(foreach ($l in @($Item.Licences)) {
        if (-not $l -or -not ([string]$l.Product).Trim()) { continue }
        [pscustomobject]@{ Product = ([string]$l.Product).Trim(); Model = ([string]$l.Model).Trim(); Quantity = ([string]$l.Quantity).Trim(); Ends = ([string]$l.Ends).Trim(); KeyKeptAt = ([string]$l.KeyKeptAt).Trim(); Note = ([string]$l.Note).Trim() }
    })
    return [pscustomobject]@{
        Id = [string]$Item.Id; Name = ([string]$Item.Name).Trim(); Url = ([string]$Item.Url).Trim(); Category = ([string]$Item.Category).Trim(); Vendor = ([string]$Item.Vendor).Trim(); Note = ([string]$Item.Note).Trim()
        Support = [pscustomobject]$support; Licences = $licences; Found = ([string]$Item.Found).Trim(); Changed = [string]$Item.Changed; ChangedBy = [string]$Item.ChangedBy
    }
}

function Get-SavedPortals {
    # The links: by category - in the catalogue's order, a category of the team's own after those - then by name
    $file = Read-TeamFile -Kind 'Portals'
    if (-not $file) { return @() }
    $order = @{}; $i = 0; foreach ($c in (Get-PortalCatalogue).Categories) { $order[$c] = $i; $i++ }
    $list = @(foreach ($p in @($file.Portals)) {
        if (-not $p -or -not $p.Id -or -not ([string]$p.Name).Trim()) { continue }
        $r = ConvertTo-PortalRecord -Item $p; if (-not $r.Category) { $r.Category = 'Other' }
        $r | Add-Member -NotePropertyName Order -NotePropertyValue $(if ($order.ContainsKey($r.Category)) { [int]$order[$r.Category] } else { 1000 }) -PassThru
    })
    return @($list | Sort-Object Order, Category, Name)
}

function Get-PortalCategories {
    # The categories a link can be put in: the catalogue's, then the ones the team made up
    $names = @((Get-PortalCatalogue).Categories)
    foreach ($p in @(Get-SavedPortals)) { if ($names -notcontains $p.Category) { $names += $p.Category } }
    return $names
}

function Get-PortalProblems {
    # What stops a link from being saved, in words; nothing when nothing does
    param($Record, [string]$Id = '')
    $problems = @()
    $name = ([string]$Record.Name).Trim()
    if (-not $name) { $problems += 'Give the link a name.' }
    elseif ($name.Length -gt 60) { $problems += 'The name is longer than 60 characters.' }
    elseif (@(Get-SavedPortals | Where-Object { $_.Name -ieq $name -and $_.Id -ne $Id }).Count -gt 0) { $problems += ("There is a link named '{0}' already." -f $name) }
    $bad = Test-PortalAddress -Address $Record.Url; if ($bad) { $problems += $bad }
    if ($Record.Support.Portal) { $bad = Test-PortalAddress -Address $Record.Support.Portal; if ($bad) { $problems += ('Support portal: ' + $bad) } }
    if ($Record.Support.Ends -and $null -eq (ConvertTo-PortalDate $Record.Support.Ends)) { $problems += 'Contract ends: write the date as year-month-day, like 2027-06-30.' }
    foreach ($l in @($Record.Licences)) { if ($l.Ends -and $null -eq (ConvertTo-PortalDate $l.Ends)) { $problems += ("Licence '{0}': write the end date as year-month-day, like 2027-06-30." -f $l.Product) } }
    # no key is kept: every text of the link is looked at
    $texts = @($Record.Name, $Record.Category, $Record.Vendor, $Record.Note)
    foreach ($f in $script:PortalSupportFields) { $texts += [string]$Record.Support.($f[0]) }
    foreach ($l in @($Record.Licences)) { $texts += @($l.Product, $l.Model, $l.Quantity, $l.KeyKeptAt, $l.Note) }
    foreach ($t in $texts) { $bad = Get-PortalSecretProblem -Text $t; if ($bad) { $problems += $bad; break } }
    return $problems
}

function Save-PortalList {
    param([object[]]$Portals)
    $doc = [ordered]@{
        Tool = ('{0} {1}' -f $script:Config.ToolName, $script:Config.ToolVersion)
        Note = 'Written by the Shared Links tab: links, support details and licences, shared by everybody who uses this toolkit folder. No password and no licence key belongs in this file.'
        Portals = @(foreach ($r in @($Portals | Sort-Object Name)) {
            [ordered]@{ Id = $r.Id; Name = $r.Name; Url = $r.Url; Category = $r.Category; Vendor = $r.Vendor; Note = $r.Note; Support = $r.Support
                Licences = @(foreach ($l in @($r.Licences)) { [ordered]@{ Product = $l.Product; Model = $l.Model; Quantity = $l.Quantity; Ends = $l.Ends; KeyKeptAt = $l.KeyKeptAt; Note = $l.Note } })
                Found = $r.Found; Changed = $r.Changed; ChangedBy = $r.ChangedBy }
        })
    }
    Save-TeamFile -Kind 'Portals' -Document $doc
}

function Save-Portal {
    # A new link (no Id) or a changed one.  The file is read first: what another administrator saved meanwhile
    # stays.  A link that cannot be kept is refused with the reason (Get-PortalProblems).  Returns the record.
    param([Parameter(Mandatory = $true)]$Record)
    $rec = ConvertTo-PortalRecord -Item $Record
    if (-not $rec.Category) { $rec.Category = 'Other' }
    $problems = @(Get-PortalProblems -Record $rec -Id $rec.Id)
    if ($problems.Count -gt 0) { throw $problems[0] }
    $all = @(Get-SavedPortals)
    $what = 'added'
    if (-not $rec.Id) { $rec.Id = [guid]::NewGuid().ToString('N').Substring(0, 12) }
    if (@($all | Where-Object { $_.Id -eq $rec.Id }).Count -gt 0) { $what = 'changed'; $all = @($all | Where-Object { $_.Id -ne $rec.Id }) }
    $rec.Changed = (Get-Date).ToString('yyyy-MM-dd HH:mm'); $rec.ChangedBy = Get-OperatorIdentity
    Save-PortalList -Portals (@($all) + @($rec))
    Write-PatchLog ("SHARED LINK {0} by {1}: '{2}' -> {3}" -f $what, $rec.ChangedBy, $rec.Name, $rec.Url) 'OK'
    return $rec
}

function Add-FoundPortals {
    # The ticked ones of "Find portals...": one save for all of them.  A name that is taken gets a
    # number; an address that is a link already, or cannot be one, is left out.  Returns the links added.
    param([object[]]$Candidates)
    $all = @(Get-SavedPortals)
    $have = @{}; foreach ($p in $all) { $have[(Get-PortalAddressKey $p.Url)] = $true }
    $names = @{}; foreach ($p in $all) { $names[$p.Name] = $true }
    $added = @()
    foreach ($c in @($Candidates)) {
        if (-not $c -or (Test-PortalAddress -Address $c.Url) -or $have.ContainsKey((Get-PortalAddressKey $c.Url))) { continue }
        $name = ([string]$c.Name).Trim(); if ($name.Length -gt 54) { $name = $name.Substring(0, 54).Trim() }
        if (-not $name) { $name = 'Portal' }
        $base = $name; $n = 2; while ($names.ContainsKey($name)) { $name = '{0} ({1})' -f $base, $n; $n++ }
        $rec = ConvertTo-PortalRecord -Item @{ Id = [guid]::NewGuid().ToString('N').Substring(0, 12); Name = $name; Url = $c.Url; Category = $(if ($c.Category) { $c.Category } else { 'Other' }); Vendor = $c.Vendor; Found = $c.Found }
        $rec.Changed = (Get-Date).ToString('yyyy-MM-dd HH:mm'); $rec.ChangedBy = Get-OperatorIdentity
        $names[$name] = $true; $have[(Get-PortalAddressKey $c.Url)] = $true
        $added += $rec
    }
    if ($added.Count -gt 0) {
        Save-PortalList -Portals (@($all) + @($added))
        Write-PatchLog ("SHARED LINKS added from Find portals by {0}: {1}" -f (Get-OperatorIdentity), ((@($added | ForEach-Object { "'{0}' -> {1}" -f $_.Name, $_.Url })) -join '; ')) 'OK'
    }
    return $added
}

function Remove-Portal {
    param([Parameter(Mandatory = $true)][string]$Id)
    $all = @(Get-SavedPortals)
    $rec = @($all | Where-Object { $_.Id -eq $Id })[0]
    if (-not $rec) { return $false }
    Save-PortalList -Portals @($all | Where-Object { $_.Id -ne $Id })
    Write-PatchLog ("SHARED LINK removed by {0}: '{1}' -> {2} (its support details and {3} licence(s) went with it)" -f (Get-OperatorIdentity), $rec.Name, $rec.Url, @($rec.Licences).Count) 'OK'
    return $true
}

function Start-PortalBrowser {
    # The one place a browser is started: Windows opens the address with the default browser of this computer
    param([string]$Address)
    Start-Process -FilePath $Address
}

function Copy-PortalAddress {
    # The one place the clipboard is written
    param([string]$Address)
    [System.Windows.Forms.Clipboard]::SetText($Address)
}

function Open-Portal {
    # Opens a link (-Support: its support portal).  The address is checked here again, whatever the file says.
    # Returns '' when the browser was started, otherwise why it was not.
    param($Record, [switch]$Support)
    $address = [string]$Record.Url; if ($Support) { $address = [string]$Record.Support.Portal }
    $bad = Test-PortalAddress -Address $address
    if ($bad) { Write-PatchLog ("The link '{0}' was not opened: {1}" -f $Record.Name, $bad) 'WARN'; return $bad }
    $uri = New-Object System.Uri($address.Trim())
    try { Start-PortalBrowser -Address $uri.AbsoluteUri }
    catch { $why = Get-ShortError $_; Write-PatchLog ("The link '{0}' could not be opened: {1}" -f $Record.Name, $why) 'ERROR'; return $why }
    Write-PatchLog ("Portal opened: '{0}' -> {1}" -f $Record.Name, $uri.AbsoluteUri) 'INFO'
    return ''
}

# ---------------------------------------------------------------------
#  THE ROWS OF THE TABLES
# ---------------------------------------------------------------------
function Test-PortalMatch {
    # Does a link have the text typed into Find anywhere - its name, address, category, vendor, notes, support details, licences?
    param($Record, [string]$Text)
    $q = ([string]$Text).Trim(); if (-not $q) { return $true }
    $hay = @($Record.Name, $Record.Url, $Record.Category, $Record.Vendor, $Record.Note)
    foreach ($f in $script:PortalSupportFields) { $hay += [string]$Record.Support.($f[0]) }
    foreach ($l in @($Record.Licences)) { $hay += @($l.Product, $l.Model, $l.KeyKeptAt, $l.Note) }
    foreach ($h in $hay) { if ($h -and ([string]$h).IndexOf($q, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true } }
    return $false
}

function Get-PortalRecordRows {
    # The one table of what the links carry: a row for the support details of a link that has any (Kind Support -
    # who to call, the account, and the contract with its end date where there is one), and a row for each of its
    # licences (Kind Licence).  What ends first is at the top; what has no end date comes after, by link.
    param([object[]]$Portals, [datetime]$Now = (Get-Date))
    $rows = @(foreach ($p in @($Portals)) {
        if (-not $p) { continue }
        $s = $p.Support
        $any = $false; foreach ($f in $script:PortalSupportFields) { if ($s.($f[0])) { $any = $true; break } }
        if ($any) {
            $st = Get-PortalEndStatus -Ends $s.Ends -Now $Now
            [pscustomobject]@{ Status = $st.Word; Link = $p.Name; Vendor = $p.Vendor; Kind = 'Support'; Item = $(if ($s.Contract) { 'Contract ' + $s.Contract } else { 'Support details' }); Product = ''
                Ends = $s.Ends; 'Days left' = $st.Days; Phone = $s.Phone; Email = $s.Email; 'Account number' = $s.Account; Hours = $s.Hours; 'Support portal' = $s.Portal
                Model = ''; Quantity = ''; 'Key kept at' = ''; Note = $s.Note
                Cells = $(if ($st.Colour) { @{ Status = $st.Colour } } else { @{} }); Id = $p.Id; Sort = $(if ($s.Ends) { $s.Ends } else { '9999' }); Order = 0 }
        }
        foreach ($l in @($p.Licences)) {
            $st = Get-PortalEndStatus -Ends $l.Ends -Now $Now
            [pscustomobject]@{ Status = $st.Word; Link = $p.Name; Vendor = $p.Vendor; Kind = 'Licence'; Item = $l.Product; Product = $l.Product
                Ends = $l.Ends; 'Days left' = $st.Days; Phone = ''; Email = ''; 'Account number' = ''; Hours = ''; 'Support portal' = ''
                Model = $l.Model; Quantity = $l.Quantity; 'Key kept at' = $l.KeyKeptAt; Note = $l.Note
                Cells = $(if ($st.Colour) { @{ Status = $st.Colour } } else { @{} }); Id = $p.Id; Sort = $(if ($l.Ends) { $l.Ends } else { '9999' }); Order = 1 }
        }
    })
    return @($rows | Sort-Object Sort, Link, Order, Item)
}

function Get-PortalDetailRows {
    # The selected link as lines of Field and Value: what it is, then the support details that are filled in
    param($Record, [datetime]$Now = (Get-Date))
    $rows = @([pscustomobject]@{ Field = 'Address'; Value = $Record.Url; Cells = @{} }, [pscustomobject]@{ Field = 'Category'; Value = $Record.Category; Cells = @{} })
    if ($Record.Vendor) { $rows += [pscustomobject]@{ Field = 'Vendor'; Value = $Record.Vendor; Cells = @{} } }
    if ($Record.Note) { $rows += [pscustomobject]@{ Field = 'Note'; Value = $Record.Note; Cells = @{} } }
    $any = $false
    foreach ($f in $script:PortalSupportFields) {
        $v = [string]$Record.Support.($f[0]); if (-not $v) { continue }
        $any = $true; $cells = @{}
        if ($f[0] -eq 'Ends') {
            $st = Get-PortalEndStatus -Ends $v -Now $Now
            $v = '{0} - {1}' -f $v, $(switch ($st.Word) { 'Expired' { 'expired {0} day(s) ago' -f (-[int]$st.Days) } 'Ends soon' { 'ends in {0} day(s)' -f $st.Days } 'Current' { '{0} day(s) left' -f $st.Days } default { 'the date is not understood' } })
            if ($st.Colour) { $cells['Value'] = $st.Colour }
        }
        $rows += [pscustomobject]@{ Field = $f[1]; Value = $v; Cells = $cells }
    }
    if (-not $any) { $rows += [pscustomobject]@{ Field = 'Support'; Value = 'no support details yet'; Cells = @{} } }
    if ($Record.Found) { $rows += [pscustomobject]@{ Field = 'Found'; Value = $Record.Found; Cells = @{} } }
    if ($Record.Changed) { $rows += [pscustomobject]@{ Field = 'Changed'; Value = ('{0} by {1}' -f $Record.Changed, $Record.ChangedBy); Cells = @{} } }
    return $rows
}

# ---------------------------------------------------------------------
#  THE PORTALS THE FLEET ITSELF HOSTS (from the Network check of the Networks tab)
# ---------------------------------------------------------------------
function Get-PortalKnown {
    # The catalogue's line for what answers there, or $null.  A line names a web server's site, an application of
    # a site, a program (its file name) or a service (its display name) - and a port, when only that port is the portal.
    param($Catalogue, [string]$Site = '', [string]$Application = '', [string]$Program = '', [string[]]$Services = @(), [int]$Port = 0)
    foreach ($k in @($Catalogue.Known)) {
        if ($k.Port -and $Port -and [int]$k.Port -ne $Port) { continue }
        if ($k.Site) { if ($Site -and -not $Application -and $Site -like [string]$k.Site) { return $k } }
        elseif ($k.Application) { if ($Application -and $Application -like [string]$k.Application) { return $k } }
        elseif ($k.Program) { if ($Program -and $Program -like [string]$k.Program) { return $k } }
        elseif ($k.Service) { foreach ($s in @($Services)) { if ($s -and $s -like [string]$k.Service) { return $k } } }
    }
    return $null
}

function Get-PortalUrl {
    # scheme://host[:port]/path - the port left out when it is the one every browser assumes
    param([string]$Scheme, [string]$HostName, [int]$Port, [string]$Path = '/')
    $s = $Scheme.ToLowerInvariant()
    $p = ''; if (-not (($s -eq 'http' -and $Port -eq 80) -or ($s -eq 'https' -and $Port -eq 443))) { $p = ':' + $Port }
    if (-not $Path) { $Path = '/' }; if (-not $Path.StartsWith('/')) { $Path = '/' + $Path }
    return ('{0}://{1}{2}{3}' -f $s, $HostName, $p, $Path)
}

function Add-PortalCandidate {
    # One more address a portal may answer at.  The first way an address was found is the one kept; an address that
    # cannot be a link is left out.  -Into is the list so far (by address), -Have the addresses that are links already.
    # -Server: the server of a list that hosts it, or the host in no list it is on.  -Category: of what the catalogue
    # does not know.  -NotSure: for the administrator to tick, although the catalogue names it (a host known by its
    # name alone).
    param($Into, $Have, [string]$Name, [string]$Url, $Known, [string]$Server, [string]$Found, [bool]$Sure, [string]$Category = 'Applications', [switch]$NotSure)
    if (Test-PortalAddress -Address $Url) { return }
    $key = Get-PortalAddressKey $Url
    if ($Into.Contains($key)) { return }
    $short = Get-ShortServerName $Server
    $Into[$key] = [pscustomobject]@{
        Name = ('{0} ({1})' -f $(if ($Known -and $Known.Name) { [string]$Known.Name } else { $Name }), $short); Url = $Url; Address = $Url
        Category = $(if ($Known -and $Known.Category) { [string]$Known.Category } else { $Category }); Vendor = $(if ($Known) { [string]$Known.Vendor } else { '' })
        Server = $Server; Found = $Found; Sure = (-not $NotSure -and ($Sure -or [bool]$Known)); Saved = $Have.ContainsKey($key)
    }
}

function Find-FleetPortals {
    # What the Network check has read on the servers named that can be a portal: Name, Url, Category, Vendor,
    # Server, Found (how it was found), Sure (a web server's site, or a product the catalogue knows - those are
    # ticked when offered) and Saved (a link with this address is there already).  Nothing is asked of a server here.
    param([string[]]$Servers)
    $cat = Get-PortalCatalogue
    $have = @{}; foreach ($p in @(Get-SavedPortals)) { $have[(Get-PortalAddressKey $p.Url)] = $true }
    $out = [ordered]@{}
    foreach ($n in @(Get-UniqueNames $Servers)) {
        $p = Get-NetworkParsed -Server $n; if (-not $p) { continue }
        $short = Get-ShortServerName $n
        # ---- the sites of the web server: https when a site has it, else http ----
        $sitePorts = @{}
        foreach ($s in $p.Sites) {
            $web = @($s.Bindings | Where-Object { $_.Protocol -in 'http', 'https' })
            foreach ($b in $web) { $sitePorts[[int]$b.Port] = $true }
            $skip = $false; foreach ($x in $cat.NotSites) { if ($s.Name -like [string]$x) { $skip = $true; break } }
            if ($skip) { continue }
            $secure = @($web | Where-Object { $_.Protocol -eq 'https' }); if ($secure.Count -gt 0) { $web = $secure }
            foreach ($b in $web) {
                $hostName = $b.Host; if (-not $hostName) { $hostName = $n }
                $known = Get-PortalKnown -Catalogue $cat -Site $s.Name -Port $b.Port
                Add-PortalCandidate -Into $out -Have $have -Name $s.Name -Url (Get-PortalUrl -Scheme $b.Protocol -HostName $hostName -Port $b.Port -Path $(if ($known) { [string]$known.Path } else { '/' })) -Known $known -Server $n -Found ('web site "{0}" on {1}' -f $s.Name, $short) -Sure $true
                foreach ($a in $s.Applications) {
                    $ka = Get-PortalKnown -Catalogue $cat -Application $a -Port $b.Port
                    if ($ka) { Add-PortalCandidate -Into $out -Have $have -Name $a -Url (Get-PortalUrl -Scheme $b.Protocol -HostName $hostName -Port $b.Port -Path $(if ($ka.Path) { [string]$ka.Path } else { $a + '/' })) -Known $ka -Server $n -Found ('application {0} of web site "{1}" on {2}' -f $a, $s.Name, $short) -Sure $true }
                }
            }
        }
        # ---- the addresses HTTP.sys answers for another program than the web server ----
        foreach ($u in $p.Urls) {
            if ($u.Port -le 0) { continue }
            $skip = $false; foreach ($x in $cat.NotPortals) { if ($u.Url -like [string]$x) { $skip = $true; break } }
            if ($skip -or [string]$u.Url -notmatch '^(?i)(https?)://([^/:]+):(\d+)(?::[^/]*)?(/.*)?$') { continue }
            $scheme = $Matches[1]; $hostName = $Matches[2]; $path = [string]$Matches[4]
            if ($hostName -eq '+' -or $hostName -eq '*') { $hostName = $n } elseif ($hostName -match '^127\.' -or $hostName -ieq 'localhost') { continue }
            $program = $null; foreach ($x in $u.Pids) { if ($p.Processes[$x]) { $program = $p.Processes[$x]; break } }
            # the web server's own addresses are its sites, above - and so is an address no program holds now on a port a site is bound to
            if ($program) { if ($program.Pool -or [string]$program.Name -ieq 'w3wp.exe') { continue } } elseif ($sitePorts.ContainsKey([int]$u.Port)) { continue }
            $known = $null; $what = ('Web address, port {0}' -f $u.Port)
            if ($program) { $known = Get-PortalKnown -Catalogue $cat -Program $program.Name -Services @(foreach ($sv in $program.Services) { $sv.Display }) -Port $u.Port; $what = $program.Software }
            Add-PortalCandidate -Into $out -Have $have -Name $what -Url (Get-PortalUrl -Scheme $scheme -HostName $hostName -Port $u.Port -Path $(if ($known -and $known.Path) { [string]$known.Path } else { $path })) -Known $known -Server $n -Found ('address {0} of HTTP.sys on {1}' -f $u.Url, $short) -Sure $false
        }
        # ---- a program of its own that listens as a web server, or one the catalogue knows ----
        foreach ($l in $p.Listeners) {
            if ($l.Protocol -ne 'TCP' -or $l.Local -or $l.ProcessName -ieq 'System' -or -not $l.Process) { continue }
            # a worker process of the web server that listens on a port of its own is no portal: its sites are above
            if ($l.Process.Pool -or [string]$l.Process.Name -ieq 'w3wp.exe') { continue }
            $known = Get-PortalKnown -Catalogue $cat -Program $l.ProcessName -Services @(foreach ($sv in $l.Process.Services) { $sv.Display }) -Port $l.Port
            # the port says it (80, 443, 8080 ...), whatever tier the program is, or the program is a web server on a port of its own
            $byPort = Get-NetworkService -Protocol 'TCP' -Port $l.Port
            if (-not $known -and $byPort.Role -ne 'Web' -and $l.Role -ne 'Web') { continue }
            $scheme = 'http'; if ($known -and $known.Scheme) { $scheme = [string]$known.Scheme } elseif ([string]$byPort.Name -match '(?i)https') { $scheme = 'https' }
            Add-PortalCandidate -Into $out -Have $have -Name $l.Software -Url (Get-PortalUrl -Scheme $scheme -HostName $n -Port $l.Port -Path $(if ($known) { [string]$known.Path } else { '/' })) -Known $known -Server $n -Found ('port {0} of {1} on {2}' -f $l.Port, $l.Software, $short) -Sure $false
        }
    }
    return @($out.Values)
}

# ---------------------------------------------------------------------
#  THE PORTALS OF WHAT IS IN NO LIST (from the network discovery of the Networks tab)
# ---------------------------------------------------------------------
function Get-PortalAppliance {
    # The catalogue's Appliances line for a host that is in no server list, or $null: by a port a listed server was
    # seen to call it on (-SeenPort), else by its short name (-HostName; a line may give several patterns).
    param($Catalogue, [string]$HostName = '', [int]$SeenPort = 0)
    foreach ($k in @($Catalogue.Appliances)) {
        if ($SeenPort -gt 0) { if ($k.SeenPort -and [int]$k.SeenPort -eq $SeenPort) { return $k }; continue }
        if ($HostName -and $k.Host) { foreach ($pattern in @($k.Host)) { if ($HostName -like [string]$pattern) { return $k } } }
    }
    return $null
}

function Test-PortalHostGone {
    # A host that is in no list and most likely no longer there: its account is disabled, or has not logged on for
    # the days of a stale record and did not answer when Find hosts asked whether it is online.  Such a host is not
    # offered by its name alone, and is not asked for its web page.
    param($Candidate)
    if ($Candidate.Disabled) { return $true }
    $check = $null
    $online = $script:HostDiscovery.Online
    if ($online -and $online.ContainsKey([string]$Candidate.Key)) { $check = $online[[string]$Candidate.Key] }
    if ($check -and ($check.Ping -or $check.WinRM)) { return $false }
    return [bool]($Candidate.LastLogon -and ((Get-Date) - [datetime]$Candidate.LastLogon).TotalDays -gt [int]$script:HostDiscoveryLimits.StaleDays)
}

function Get-PortalTitleKnown {
    # The catalogue's PageTitles line for the title of a page (its Category and Vendor), or $null
    param($Catalogue, [string]$Title)
    if (-not $Title) { return $null }
    foreach ($k in @($Catalogue.PageTitles)) { foreach ($pattern in @($k.Title)) { if ($Title -like [string]$pattern) { return $k } } }
    return $null
}

function Test-PortalTitleEmpty {
    # Does the title of a page say nothing about what answers there?  No title, or one of the catalogue's NotTitles:
    # the page a web server shows before anything is put on it, an error, a page that only sends the reader on.
    param($Catalogue, [string]$Title)
    if (-not $Title) { return $true }
    foreach ($pattern in @($Catalogue.NotTitles)) { if ($Title -like [string]$pattern) { return $true } }
    return $false
}

function Find-NetworkPortals {
    # What the network discovery knows of the hosts that are in NO server list and that can be a portal - an
    # appliance, a Linux server, a management card: the same objects as Find-FleetPortals gives.  The hosts are those
    # of the Hosts not in a list view of the Networks tab (Get-HostCandidates): what the readings saw in a connection
    # with a listed server, and what Find hosts read from the directory and DNS in this window.  A host is offered
    #   by a port a listed server was seen to call it on that data\portal-catalogue.psd1 knows as the port of a
    #     console (Appliances, SeenPort) - ticked when it is offered;
    #   by its name, where the catalogue knows it (Appliances, Host) - ticked when the port of its console was seen
    #     as well, else for the administrator to tick; by its name alone not at all for a host that is most likely
    #     gone (Test-PortalHostGone);
    #   by a web port (80, 443 ...) a listed server was seen to call it on - for the administrator to tick; not
    #     when that port has an offer already.
    # A workstation is never offered, and neither is a public address (it is no candidate).  Nothing is sent to a
    # host here and nothing is asked of a server.
    # -Pages: what the hosts answered when they were asked for their web page - the second tick of Find portals...
    # (Update-PortalPages: the key of a host -> its pages).  A page comes first, and is named by its own title:
    #   a title the catalogue knows a word of (PageTitles), or on the port of a console the catalogue knows for the
    #     host - ticked; another title - for the administrator to tick;
    #   no title, or one that says nothing (NotTitles): offered under the name of the console when the catalogue
    #     knows one for that port of the host - ticked when it knows the host by its name - else as a web address
    #     when the page has no title at all (or did not come in time from a port that answers over TLS), and not at
    #     all when it is an error or the page of an empty web server.
    # A port that has a page is not offered a second time by what the readings saw.
    param($Model = $null, $Pages = $null)
    if (-not $Model) { $Model = Get-HostsModel }
    if (-not $Model) { return @() }
    $cat = Get-PortalCatalogue
    $have = @{}; foreach ($p in @(Get-SavedPortals)) { $have[(Get-PortalAddressKey $p.Url)] = $true }
    $null = Update-HostAddressNames -Model $Model   # the names DNS has for the addresses, where no view has asked yet
    # the ports the listed servers were seen to call each address on, with who called and when last
    $seen = @{}
    foreach ($o in @($Model.Outside)) {
        if ($o.Dir -ne 'out' -or [int]$o.Port -le 0) { continue }
        $a = [string]$o.Address; $pt = [int]$o.Port
        if (-not $seen.ContainsKey($a)) { $seen[$a] = @{} }
        if (-not $seen[$a].ContainsKey($pt)) { $seen[$a][$pt] = @{ Servers = @(); Last = '' } }
        $e = $seen[$a][$pt]
        if ($e.Servers -notcontains $o.Server) { $e.Servers += $o.Server }
        if ([string]::CompareOrdinal([string]$o.Last, [string]$e.Last) -gt 0) { $e.Last = [string]$o.Last }
    }
    $out = [ordered]@{}
    foreach ($c in @(Get-HostCandidates -Model $Model)) {
        if ($c.Kind -eq 'Workstation') { continue }
        $target = [string]$c.Host
        $ports = @{}   # every address of the host together
        foreach ($a in @($c.Addresses)) {
            if (-not $seen.ContainsKey([string]$a)) { continue }
            foreach ($pt in @($seen[[string]$a].Keys)) {
                if (-not $ports.ContainsKey($pt)) { $ports[$pt] = @{ Servers = @(); Last = '' } }
                foreach ($s in @($seen[[string]$a][$pt].Servers)) { if ($ports[$pt].Servers -notcontains $s) { $ports[$pt].Servers += $s } }
                if ([string]::CompareOrdinal([string]$seen[[string]$a][$pt].Last, [string]$ports[$pt].Last) -gt 0) { $ports[$pt].Last = [string]$seen[[string]$a][$pt].Last }
            }
        }
        $called = { param([int]$Port) 'port {0} called by {1} server(s), last {2}' -f $Port, @($ports[$Port].Servers).Count, ([string]$ports[$Port].Last -replace ' .*$', '') }
        $offered = @{}   # the ports of this host that have an offer: a console is not offered again as a web address
        # the line of the catalogue for the name of the host, and the port of that console
        $byName = $null; $nameScheme = 'https'; $namePort = 443
        if ($target -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { $byName = Get-PortalAppliance -Catalogue $cat -HostName (Get-ShortServerName $target) }
        if ($byName) {
            if ($byName.Scheme) { $nameScheme = [string]$byName.Scheme }
            if ($byName.Port) { $namePort = [int]$byName.Port } elseif ($nameScheme -eq 'http') { $namePort = 80 }
        }
        # ---- the pages the host answered with ----
        $asked = [bool]($Pages -and $Pages.ContainsKey([string]$c.Key))
        if ($asked) {
            foreach ($page in @($Pages[[string]$c.Key])) {
                $pt = [int]$page.Port; $end = [int]$page.EndPort; if ($end -le 0) { $end = $pt }
                if ($offered.ContainsKey($end)) { $offered[$pt] = $true; continue }
                $line = Get-PortalAppliance -Catalogue $cat -SeenPort $end
                $lineByName = $false
                if (-not $line -and $byName -and $namePort -eq $end) { $line = $byName; $lineByName = $true }
                $title = [string]$page.Title
                $path = '/'; if ($line -and $line.Path) { $path = [string]$line.Path }
                $url = Get-PortalUrl -Scheme ([string]$page.Scheme) -HostName $target -Port $end -Path $path
                $answers = 'a web server answers on port {0}' -f $end
                if ([int]$page.Status -eq 0) { $answers = 'port {0} answers over TLS' -f $end }
                if (-not (Test-PortalTitleEmpty -Catalogue $cat -Title $title)) {
                    # named by what the page itself says; the catalogue gives the category and the vendor
                    $source = Get-PortalTitleKnown -Catalogue $cat -Title $title; if (-not $source) { $source = $line }
                    $words = $null; if ($source) { $words = @{ Category = [string]$source.Category; Vendor = [string]$source.Vendor } }
                    Add-PortalCandidate -Into $out -Have $have -Name $title -Url $url -Known $words -Server $target -Found ('host in no list: its page on port {0} is titled "{1}"' -f $end, $title) -Sure ([bool]$words) -Category 'Other'
                } elseif ($line -and $lineByName) {
                    Add-PortalCandidate -Into $out -Have $have -Name ([string]$line.Name) -Url $url -Known $line -Server $target -Found ('host in no list: its name, and {0}' -f $answers) -Sure $true
                } elseif ($line) {
                    Add-PortalCandidate -Into $out -Have $have -Name ([string]$line.Name) -Url $url -Known $line -Server $target -Found ('host in no list: {0}, the port of this console' -f $answers) -NotSure
                } elseif (-not $title -and ([int]$page.Status -lt 400 -or [int]$page.Status -eq 401)) {
                    $rest = 'its page has no title'
                    if ([int]$page.Status -eq 0) { $rest = 'no page came in time' } elseif ($page.Away) { $rest = 'it sends the reader on to {0}' -f [string]$page.Away }
                    Add-PortalCandidate -Into $out -Have $have -Name ('Web address, port {0}' -f $end) -Url $url -Known $null -Server $target -Found ('host in no list: {0}, {1}' -f $answers, $rest) -Sure $false -Category 'Other'
                }
                # a page that says nothing - an error, an empty web server - is no offer, and that port is not offered by what the readings saw either
                $offered[$end] = $true; $offered[$pt] = $true
            }
        }
        # ---- a port the catalogue knows as the port of a console ----
        foreach ($pt in @($ports.Keys | Sort-Object)) {
            $known = Get-PortalAppliance -Catalogue $cat -SeenPort $pt
            if (-not $known -or $offered.ContainsKey($pt)) { continue }
            $scheme = 'https'; if ($known.Scheme) { $scheme = [string]$known.Scheme }
            Add-PortalCandidate -Into $out -Have $have -Name ([string]$known.Name) -Url (Get-PortalUrl -Scheme $scheme -HostName $target -Port $pt -Path ([string]$known.Path)) -Known $known -Server $target -Found ('host in no list: {0}' -f (& $called $pt)) -Sure $true
            $offered[$pt] = $true
        }
        # ---- its name ----
        if ($byName -and -not $offered.ContainsKey($namePort)) {
            $url = Get-PortalUrl -Scheme $nameScheme -HostName $target -Port $namePort -Path ([string]$byName.Path)
            if ($ports.ContainsKey($namePort)) { Add-PortalCandidate -Into $out -Have $have -Name ([string]$byName.Name) -Url $url -Known $byName -Server $target -Found ('host in no list: its name, and {0}' -f (& $called $namePort)) -Sure $true; $offered[$namePort] = $true }
            elseif (-not (Test-PortalHostGone -Candidate $c)) { Add-PortalCandidate -Into $out -Have $have -Name ([string]$byName.Name) -Url $url -Known $byName -Server $target -Found $(if ($asked) { 'host in no list: its name alone - port {0} did not answer' -f $namePort } else { 'host in no list: its name alone' }) -NotSure }
        }
        # ---- a web port ----
        foreach ($pt in @($ports.Keys | Sort-Object)) {
            $byPort = Get-NetworkService -Protocol 'TCP' -Port $pt
            if ($byPort.Role -ne 'Web' -or $offered.ContainsKey($pt)) { continue }
            $scheme = 'http'; if ([string]$byPort.Name -match '(?i)https') { $scheme = 'https' }
            Add-PortalCandidate -Into $out -Have $have -Name ('Web address, port {0}' -f $pt) -Url (Get-PortalUrl -Scheme $scheme -HostName $target -Port $pt) -Known $null -Server $target -Found ('host in no list: {0}' -f (& $called $pt)) -Sure $false -Category 'Other'
        }
    }
    return @($out.Values)
}

function Get-PortalOffers {
    # Everything "Find portals..." can offer: what the servers of the lists host, then what the network discovery
    # knows of the hosts in no list - one offer per address, the first way it was found.  -Pages: what those hosts
    # answered when they were asked for their web page (the second tick of the window).
    param([string[]]$Servers = @(), $Pages = $null)
    $all = [ordered]@{}
    foreach ($f in @(@(Find-FleetPortals -Servers $Servers) + @(Find-NetworkPortals -Pages $Pages))) {
        $key = Get-PortalAddressKey $f.Url
        if (-not $all.Contains($key)) { $all[$key] = $f }
    }
    return @($all.Values)
}

# ---------------------------------------------------------------------
#  THE WEB PAGES OF THE HOSTS IN NO LIST (the second tick of "Find portals...")
#  The one thing this tab sends to a host.  A host is asked on the ports the catalogue names (PagePorts) for its
#  first page - "GET /", no logon, no cookie, nothing else - and the title of the page is kept, in memory, for the
#  window that asked.  Never a workstation, never a public address, never a host that is most likely gone.
# ---------------------------------------------------------------------
# What that step may cost: so many hosts, so long for a connection and for a page, so many connections at a time,
# the pages of so many hosts at a time, so long in all; of a page so many bytes are read at most, a redirect is
# followed so often, a title kept so long
$script:PortalPageLimits = @{ Hosts = 500; ConnectMs = 1500; Batch = 240; PageMs = 3000; Workers = 8; Seconds = 90; NamesSec = 20; Bytes = 65536; Hops = 3; Title = 40 }

function ConvertTo-HostPageTitle {
    # The title of a page is text from outside: its entities read, no tag, on one line, without control or
    # formatting characters, so many characters at most
    param([string]$Text)
    $t = [System.Net.WebUtility]::HtmlDecode(([string]$Text -replace '<[^>]*>', ' '))
    $t = [regex]::Replace($t, '\p{C}', ' ')
    $t = ([regex]::Replace($t, '\s+', ' ')).Trim()
    $most = [int]$script:PortalPageLimits.Title
    if ($t.Length -gt $most) { $t = $t.Substring(0, $most - 3).TrimEnd() + '...' }
    return $t
}

function ConvertFrom-HostPageAnswer {
    # What came back from a port, as text: @{ Status; Title; Location } - $null when it is no answer of a web server
    param([string]$Text)
    if ([string]$Text -notmatch '^HTTP/\d(?:\.\d)? (\d{3})') { return $null }
    $status = [int]$Matches[1]
    $head = [string]$Text; $body = ''
    $cut = $head.IndexOf("`r`n`r`n")
    if ($cut -ge 0) { $body = $head.Substring($cut + 4); $head = $head.Substring(0, $cut) }
    $location = ''
    foreach ($line in ($head -split "`r`n")) { if ($line -match '^(?i)location:\s*(\S+)') { $location = [string]$Matches[1] } }
    $title = ''
    if ($body -match '(?is)<title[^>]*>(.*?)</title>') { $title = ConvertTo-HostPageTitle $Matches[1] }
    return @{ Status = $status; Title = $title; Location = $location }
}

function Resolve-HostPageLocation {
    # Where a web server sends the reader on to (its Location line), seen from the address that was asked:
    # @{ Scheme; Name; Port; Path } - $null when it is no web address, or one that cannot be asked for as it is
    param([string]$Location, [string]$Scheme, [string]$Name, [int]$Port)
    try {
        $from = New-Object System.Uri(('{0}://{1}:{2}/' -f $Scheme, $Name, $Port))
        $to = New-Object System.Uri($from, $Location)
    } catch { return $null }
    if ($to.Scheme -ne 'http' -and $to.Scheme -ne 'https') { return $null }
    $path = [string]$to.PathAndQuery
    if (-not $path -or $path.Length -gt 300 -or $path -notmatch '^/[\x21-\x7E]*$') { return $null }
    return @{ Scheme = [string]$to.Scheme; Name = [string]$to.Host; Port = [int]$to.Port; Path = $path }
}

function Read-HostPage {
    # ONE question to one port of one host: a connection, "GET <path>" - no logon, no cookie, nothing else - and
    # what comes back until the title of the page is in (so many bytes and so long at most).  Over TLS the
    # certificate is not looked at: an appliance signs its own, and nothing secret is sent.
    # Returns @{ Status; Title; Location } - Status 0: the port answered over TLS and no page came in that time (a
    # site that has to wake up first) - or $null when no web server answered in this way.
    param([string]$Address, [int]$Port, [string]$Scheme = 'https', [string]$HostName = '', [string]$Path = '/', [int]$TimeoutMs = 3000, [int]$MostBytes = 65536)
    $ip = $null
    if (-not [System.Net.IPAddress]::TryParse([string]$Address, [ref]$ip)) { return $null }
    $name = $HostName; if (-not $name) { $name = $Address }
    $said = $name; if (-not (($Scheme -eq 'https' -and $Port -eq 443) -or ($Scheme -eq 'http' -and $Port -eq 80))) { $said = '{0}:{1}' -f $name, $Port }
    $client = New-Object System.Net.Sockets.TcpClient
    $secure = $null; $overTls = $false; $text = ''
    try {
        $connect = $client.ConnectAsync($ip, $Port)
        if (-not $connect.Wait($TimeoutMs) -or -not $client.Connected) { return $null }
        $client.ReceiveTimeout = $TimeoutMs; $client.SendTimeout = $TimeoutMs
        $stream = $client.GetStream()
        if ($Scheme -eq 'https') {
            $secure = New-Object System.Net.Security.SslStream($stream, $false, ([System.Net.Security.RemoteCertificateValidationCallback] { param($from, $certificate, $chain, $problems) $true }))
            $secure.AuthenticateAsClient($name, $null, ([System.Security.Authentication.SslProtocols]'Tls12, Tls11, Tls'), $false)
            $stream = $secure; $overTls = $true
        }
        $ask = [System.Text.Encoding]::ASCII.GetBytes(("GET {0} HTTP/1.1`r`nHost: {1}`r`nUser-Agent: {2}`r`nAccept: text/html,*/*`r`nAccept-Encoding: identity`r`nConnection: close`r`n`r`n" -f $Path, $said, ([string]$script:Config.ToolName -replace '[^A-Za-z0-9 .-]', '')))
        $stream.Write($ask, 0, $ask.Length); $stream.Flush()
        $buffer = New-Object byte[] 8192
        $all = New-Object System.IO.MemoryStream
        $watch = [System.Diagnostics.Stopwatch]::StartNew()
        while ($all.Length -lt $MostBytes -and $watch.ElapsedMilliseconds -lt $TimeoutMs) {
            $client.ReceiveTimeout = [Math]::Max(200, $TimeoutMs - [int]$watch.ElapsedMilliseconds)
            $n = 0
            try { $n = $stream.Read($buffer, 0, $buffer.Length) } catch { break }
            if ($n -le 0) { break }
            $all.Write($buffer, 0, $n)
            $text = [System.Text.Encoding]::UTF8.GetString($all.ToArray())
            if ($text -match '(?i)</title>|</head>|<body[\s>]') { break }   # the title is in, or the page has none
            $top = $text.IndexOf("`r`n`r`n")
            if ($top -lt 0) { continue }
            if ($text -match '^HTTP/\d(?:\.\d)? 3\d\d') { break }   # sent on elsewhere: the lines on top say where
            if ($text.Substring(0, $top) -match '(?im)^content-length:\s*(\d+)\s*$' -and ($all.Length - $top - 4) -ge [long]$Matches[1]) { break }   # all of it is in
        }
    } catch { }
    finally {
        try { if ($secure) { $secure.Dispose() } } catch { }
        try { $client.Close() } catch { }
    }
    $answer = ConvertFrom-HostPageAnswer -Text $text
    if (-not $answer -and $overTls) { $answer = @{ Status = 0; Title = ''; Location = '' } }
    return $answer
}

function Get-HostPage {
    # The first page of one port of a host: asked for in the way the port is usually spoken to (-Schemes, the
    # first one first), then in the other way when nothing answered in the first; where the answer sends the
    # reader on, it is followed while it stays ON THIS HOST - its address, its name, or a name with the same first
    # label - and so many times at most.  The connection always goes to -Address: a name in an answer is never
    # looked up.
    # Returns @{ Port (asked); Scheme, EndPort (where the page came from in the end); Status (0: the port answers
    # over TLS, no page came in time); Title; Away (the other host it points to - not followed) }, or $null: no
    # web server there.
    param([string]$Address, [int]$Port, [string]$HostName = '', [string[]]$Schemes = @('https', 'http'))
    $limits = $script:PortalPageLimits
    $got = $null; $scheme = ''
    foreach ($s in @($Schemes)) {
        $answer = Read-HostPage -Address $Address -Port $Port -Scheme $s -HostName $HostName -TimeoutMs $limits.PageMs -MostBytes $limits.Bytes
        if (-not $answer) { continue }
        if (-not $got -or ([int]$got.Status -eq 400 -and [int]$answer.Status -ne 400)) { $got = $answer; $scheme = $s }
        if ([int]$answer.Status -ne 400) { break }   # 400: a web server that was spoken to in the wrong way says so
    }
    if (-not $got) { return $null }
    $endPort = $Port; $away = ''
    $name = $HostName; if (-not $name) { $name = $Address }
    $first = ''; if ($HostName -and $HostName -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { $first = $HostName.Split('.')[0] }
    for ($hop = 0; $hop -lt $limits.Hops -and [int]$got.Status -ge 300 -and [int]$got.Status -lt 400 -and $got.Location; $hop++) {
        $to = Resolve-HostPageLocation -Location ([string]$got.Location) -Scheme $scheme -Name $name -Port $endPort
        if (-not $to) { break }
        $same = [bool](@($Address, $name) -contains $to.Name -or ($first -and ([string]$to.Name).Split('.')[0] -ieq $first))
        if (-not $same) { $away = [string]$to.Name; if ($away.Length -gt 60) { $away = $away.Substring(0, 57) + '...' }; break }
        $next = Read-HostPage -Address $Address -Port $to.Port -Scheme $to.Scheme -HostName $HostName -Path $to.Path -TimeoutMs $limits.PageMs -MostBytes $limits.Bytes
        if (-not $next) { break }
        $got = $next; $scheme = [string]$to.Scheme; $endPort = [int]$to.Port
    }
    return @{ Port = $Port; Scheme = $scheme; EndPort = $endPort; Status = [int]$got.Status; Title = [string]$got.Title; Away = $away }
}

function Get-HostPagesOfOne {
    # The pages of ONE host, port after port: a host is never asked two things at the same time.  -Plain: the
    # ports that are usually spoken to without TLS.  After -Until (UTC) no further port is asked, and the last
    # thing returned is then @{ Port = 0 }: not every port was asked.
    param([string]$Address, [string]$Name = '', [int[]]$Ports = @(), [int[]]$Plain = @(), [datetime]$Until = [datetime]::MaxValue)
    foreach ($p in @($Ports)) {
        if ([datetime]::UtcNow -gt $Until) { @{ Port = 0 }; break }
        $schemes = @('https', 'http'); if (@($Plain) -contains $p) { $schemes = @('http', 'https') }
        $page = Get-HostPage -Address $Address -Port $p -HostName $Name -Schemes $schemes
        if ($page) { $page }
    }
}

function Get-HostPageWorker {
    # The text of the script one worker of Read-HostPages runs: the page functions above, word for word, and the
    # call for one host.  A worker is a second PowerShell in this process and has nothing of this window but what
    # it is given - the limits and the name of the tool.
    $text = New-Object System.Text.StringBuilder
    $null = $text.AppendLine('param($Limits, [string]$ToolName, [string]$Address, [string]$Name, [int[]]$Ports, [int[]]$Plain, [datetime]$Until)')
    $null = $text.AppendLine('$script:PortalPageLimits = $Limits; $script:Config = @{ ToolName = $ToolName }')
    foreach ($n in 'ConvertTo-HostPageTitle', 'ConvertFrom-HostPageAnswer', 'Resolve-HostPageLocation', 'Read-HostPage', 'Get-HostPage', 'Get-HostPagesOfOne') {
        $null = $text.AppendLine(('function {0} {{{1}}}' -f $n, (Get-Command -Name $n -CommandType Function).Definition))
    }
    $null = $text.AppendLine('Get-HostPagesOfOne -Address $Address -Name $Name -Ports $Ports -Plain $Plain -Until $Until')
    return $text.ToString()
}

function Read-HostPages {
    # THE ONE STEP OF "FIND PORTALS..." THAT SENDS SOMETHING TO A HOST - its tick.  Each host of -Hosts (Key, Name,
    # Address) is sent a connection to each port of -Ports - a batch of connections at a time, each closed as soon
    # as it is open - and, where a port is open, asked for its first page (Get-HostPage).  The pages of several
    # hosts are read at a time, each host by a worker of its own (Get-HostPageWorker); where the workers cannot be
    # had, one host after the other.  -Plain: the ports that are usually spoken to without TLS.  After -Seconds
    # nothing further is asked.
    # Returns @{ Pages (the key of a host -> the pages that answered: a host that was asked has an entry, be it
    # empty); Open (ports found open); Cut ($true = not everything was asked) }.
    param([object[]]$Hosts = @(), [int[]]$Ports = @(), [int[]]$Plain = @(80, 8080), [int]$Seconds = 90)
    $limits = $script:PortalPageLimits
    $out = @{ Pages = @{}; Open = 0; Cut = $false }
    $each = @(); foreach ($p in @($Ports)) { if ([int]$p -gt 0 -and [int]$p -le 65535 -and $each -notcontains [int]$p) { $each += [int]$p } }
    $pairs = @(foreach ($h in @($Hosts)) {
        $ip = $null
        if (-not $h -or -not [System.Net.IPAddress]::TryParse([string]$h.Address, [ref]$ip) -or $ip.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork) { continue }
        foreach ($p in $each) { [pscustomobject]@{ Key = [string]$h.Key; Name = [string]$h.Name; Address = [string]$h.Address; Ip = $ip; Port = $p } }
    })
    $batch = [Math]::Max(1, [int]$limits.Batch)
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $todo = [ordered]@{}   # the key of a host -> its open ports
    for ($i = 0; $i -lt $pairs.Count; $i += $batch) {
        if ($watch.Elapsed.TotalSeconds -gt $Seconds) { $out.Cut = $true; break }
        $work = @(foreach ($t in @($pairs | Select-Object -Skip $i -First $batch)) {
            $w = @{ Pair = $t; Client = $null; Task = $null }
            try { $w.Client = New-Object System.Net.Sockets.TcpClient; $w.Task = $w.Client.ConnectAsync($t.Ip, $t.Port) } catch { $w.Task = $null }
            $w
        })
        $tasks = @(foreach ($w in $work) { if ($w.Task) { $w.Task } })
        # a connection that is refused ends its task with an error: that is an answer too - closed
        if ($tasks.Count -gt 0) { try { $null = [System.Threading.Tasks.Task]::WaitAll([System.Threading.Tasks.Task[]]$tasks, ([int]$limits.ConnectMs + 500)) } catch { } }
        foreach ($w in $work) {
            $t = $w.Pair
            if (-not $out.Pages.ContainsKey($t.Key)) { $out.Pages[$t.Key] = @() }
            try {
                if ($w.Task -and $w.Task.Status -eq 'RanToCompletion' -and $w.Client.Connected) {
                    if (-not $todo.Contains($t.Key)) { $todo[$t.Key] = @{ Key = $t.Key; Name = $t.Name; Address = $t.Address; Ports = @() } }
                    $todo[$t.Key].Ports += $t.Port; $out.Open++
                }
            } catch { }
            try { if ($w.Client) { $w.Client.Close() } } catch { }
        }
    }
    if ($todo.Count -eq 0) { return $out }
    $until = [datetime]::UtcNow.AddSeconds([Math]::Max(1, $Seconds - $watch.Elapsed.TotalSeconds))
    $given = @{}   # the key of a host -> what its worker returned
    $pool = $null; $jobs = @()
    try {
        $pool = [runspacefactory]::CreateRunspacePool(1, [Math]::Max(1, [int]$limits.Workers))
        $pool.Open()
        $worker = Get-HostPageWorker
        $jobs = @(foreach ($w in @($todo.Values)) {
            $shell = [powershell]::Create(); $shell.RunspacePool = $pool
            $null = $shell.AddScript($worker).AddArgument($limits).AddArgument([string]$script:Config.ToolName).AddArgument([string]$w.Address).AddArgument([string]$w.Name).AddArgument([int[]]@($w.Ports)).AddArgument([int[]]@($Plain)).AddArgument($until)
            @{ Key = [string]$w.Key; Shell = $shell; Handle = $shell.BeginInvoke() }
        })
        # a page that is being read when the time is up may still come in: so long more, then what is not in is left
        $last = $until.AddSeconds(20)
        while (@($jobs | Where-Object { -not $_.Handle.IsCompleted }).Count -gt 0 -and [datetime]::UtcNow -lt $last) { Start-Sleep -Milliseconds 100 }
        $late = 0
        foreach ($j in $jobs) {
            if ($j.Handle.IsCompleted) { try { $given[$j.Key] = @($j.Shell.EndInvoke($j.Handle)) } catch { $given[$j.Key] = @() }; try { $j.Shell.Dispose() } catch { } }
            else { $late++; $given[$j.Key] = @(@{ Port = 0 }); try { $null = $j.Shell.BeginStop($null, $null) } catch { } }
        }
        if ($late -eq 0) { $pool.Close(); $pool.Dispose() } else { $null = $pool.BeginClose($null, $null) }
    } catch {
        # no workers on this computer: the hosts that have no answer yet, one after the other
        try { if ($pool) { $null = $pool.BeginClose($null, $null) } } catch { }
        foreach ($w in @($todo.Values)) { if (-not $given.ContainsKey([string]$w.Key)) { $given[[string]$w.Key] = @(Get-HostPagesOfOne -Address $w.Address -Name $w.Name -Ports @($w.Ports) -Plain @($Plain) -Until $until) } }
    }
    foreach ($k in @($given.Keys)) {
        foreach ($page in @($given[$k])) {
            if (-not $page) { continue }
            if ([int]$page.Port -le 0) { $out.Cut = $true; continue }
            $out.Pages[$k] = @($out.Pages[$k]) + @($page)
        }
    }
    return $out
}

function Get-PortalPagePorts {
    # The ports a host is asked on for its web page: PagePorts of the catalogue, in its order - and of them the ones
    # that are usually spoken to without TLS (80, 8080 and what a line of Appliances gives the scheme http for).
    # Returns @{ Ports; Plain }.
    param($Catalogue)
    $all = @(); foreach ($p in @($Catalogue.PagePorts)) { if ($all -notcontains [int]$p) { $all += [int]$p } }
    $plain = @(80, 8080)
    foreach ($k in @($Catalogue.Appliances)) {
        if ([string]$k.Scheme -ne 'http') { continue }
        foreach ($p in @($k.Port, $k.SeenPort)) { if ($p -and $plain -notcontains [int]$p) { $plain += [int]$p } }
    }
    return @{ Ports = $all; Plain = @($plain | Where-Object { $all -contains $_ }) }
}

function Get-PortalPageHosts {
    # The hosts in no list that are asked for their web page: those of the Hosts not in a list view but a
    # workstation and a host that is most likely gone (Test-PortalHostGone), so many at most.  Each at the address
    # the readings saw, else the one Find hosts asked it at, else the first one DNS has for its name that lies in a
    # private range or in a subnet of the fleet: a public address is never asked.
    # Returns @{ Hosts (Key, Name - '' for an address without a name -, Address); Left (why the others are not asked) }.
    param($Model)
    $limits = $script:PortalPageLimits
    $list = New-Object System.Collections.Generic.List[object]
    $left = [ordered]@{ 'workstation(s)' = 0; 'most likely gone' = 0; 'without an address in DNS' = 0; 'with a public address' = 0; 'over the limit' = 0 }
    $online = $script:HostDiscovery.Online
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    foreach ($c in @(Get-HostCandidates -Model $Model)) {
        if ($c.Kind -eq 'Workstation') { $left['workstation(s)']++; continue }
        if (Test-PortalHostGone -Candidate $c) { $left['most likely gone']++; continue }
        if ($list.Count -ge [int]$limits.Hosts) { $left['over the limit']++; continue }
        $k = [string]$c.Key
        $address = ''
        $check = $null; if ($online -and $online.ContainsKey($k)) { $check = $online[$k] }
        if (@($c.Addresses).Count -gt 0) { $address = [string]@($c.Addresses)[0] }
        elseif ($check -and $check.Address -and -not $check.Public) { $address = [string]$check.Address }
        elseif ($check -and $check.Public) { $left['with a public address']++; continue }
        elseif ($watch.Elapsed.TotalSeconds -gt [int]$limits.NamesSec) { $left['over the limit']++; continue }
        else {
            $given = @(Resolve-HostNameAddresses -Name ([string]$c.Host))
            $inside = @($given | Where-Object { (Get-NetworksMapAddressKind -Model $Model -Address ([string]$_)).Kind -in 'fleet', 'private' })
            if ($inside.Count -gt 0) { $address = [string]$inside[0] }
            elseif ($given.Count -gt 0) { $left['with a public address']++; continue }
            else { $left['without an address in DNS']++; continue }
        }
        $name = [string]$c.Host; if ($name -match '^\d{1,3}(\.\d{1,3}){3}$') { $name = '' }
        $list.Add([pscustomobject]@{ Key = $k; Name = $name; Address = $address })
    }
    return @{ Hosts = @($list.ToArray()); Left = $left }
}

function Update-PortalPages {
    # The second tick of "Find portals...": asks the hosts in no list for their web pages (Read-HostPages) and says in the
    # log what was asked and what answered.  Nothing is kept beyond the window that asked.
    # Returns @{ Read; Pages; Asked; Open; Answered; Cut; Ports }.
    param($Model = $null)
    if (-not $Model) { $Model = Get-HostsModel }
    $cat = Get-PortalCatalogue
    $what = Get-PortalPagePorts -Catalogue $cat
    $who = @{ Hosts = @(); Left = [ordered]@{} }
    if ($Model -and @($what.Ports).Count -gt 0) { $who = Get-PortalPageHosts -Model $Model }
    $notAsked = @(foreach ($k in @($who.Left.Keys)) { if ([int]$who.Left[$k] -gt 0) { '{0} {1}' -f [int]$who.Left[$k], $k } })
    $portText = (@($what.Ports) -join ', ')
    Write-PatchLog ("Find portals by {0}: asking {1} host(s) that are in no list for their web page - a connection to each of the ports {2}, and the first page of a port that is open; no logon is sent{3}" -f (Get-OperatorIdentity), @($who.Hosts).Count, $portText, $(if ($notAsked.Count -gt 0) { '; not asked: ' + ($notAsked -join ', ') } else { '' })) 'INFO'
    $got = @{ Pages = @{}; Open = 0; Cut = $false }
    if (@($who.Hosts).Count -gt 0) { $got = Read-HostPages -Hosts @($who.Hosts) -Ports @($what.Ports) -Plain @($what.Plain) -Seconds ([int]$script:PortalPageLimits.Seconds) }
    $answered = 0; foreach ($k in @($got.Pages.Keys)) { $answered += @($got.Pages[$k]).Count }
    $cut = [bool]($got.Cut -or [int]$who.Left['over the limit'] -gt 0)
    Write-PatchLog ("Find portals: {0} host(s) asked, {1} port(s) open, {2} page(s) answered{3}" -f @($got.Pages.Keys).Count, [int]$got.Open, $answered, $(if ($cut) { ' (not all were asked: the limit was reached)' } else { '' })) 'OK'
    return @{ Read = (Get-Date); Pages = $got.Pages; Asked = @($got.Pages.Keys).Count; Open = [int]$got.Open; Answered = $answered; Cut = $cut; Ports = @($what.Ports) }
}

# ---------------------------------------------------------------------
#  THE WINDOWS: one link, one licence, what Find portals... offers
# ---------------------------------------------------------------------
function Update-PortalEditorLicences {
    # The licence table of the link window, from the list the window holds
    param($State)
    $at = 0
    Set-GridRows -Grid $State.LicenceGrid -Rows @(foreach ($l in $State.Licences) { [pscustomobject]@{ Product = $l.Product; Model = $l.Model; Quantity = $l.Quantity; Ends = $l.Ends; 'Key kept at' = $l.KeyKeptAt; Note = $l.Note; Licence = $l; Index = $at }; $at++ })
}

function Get-PortalEditorRecord {
    # What the link window holds, as a link
    param($State)
    $f = $State.Fields
    return (ConvertTo-PortalRecord -Item @{
        Id = $State.Id; Name = $f.Name.Text; Url = $f.Url.Text; Category = $f.Category.Text; Vendor = $f.Vendor.Text; Note = $f.Note.Text; Found = $State.Found
        Support = @{ Phone = $f.Phone.Text; Email = $f.Email.Text; Portal = $f.Portal.Text; Account = $f.Account.Text; Contract = $f.Contract.Text; Ends = $f.Ends.Text; Hours = $f.Hours.Text; Note = $f.SupportNote.Text }
        Licences = @($State.Licences)
    })
}

function New-PortalLicenceForm {
    # One licence: product, how it is counted, how many, until when, where the key is kept.  Returns
    # @{ Form; Fields; Message }; OK is refused while the product is empty, the date is no date or a text looks like a key.
    param($Licence = $null)
    $dlg = New-ToolkitDialogForm
    $dlg.Text = $(if ($Licence) { 'Licence: ' + $Licence.Product } else { 'New licence' })
    $dlg.Size = New-Object System.Drawing.Size(560, 330); $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $fields = @{}; $y = 16
    foreach ($spec in @(@('Product', 'Product:', 400), @('Model', 'Model:', 200), @('Quantity', 'Quantity:', 120), @('Ends', 'Ends:', 90), @('KeyKeptAt', 'Key kept at:', 400), @('Note', 'Note:', 400))) {
        $label = New-Object System.Windows.Forms.Label; $label.Text = $spec[1]; $label.Location = New-Object System.Drawing.Point(16, ($y + 3)); $label.AutoSize = $true
        if ($spec[0] -eq 'Model') { $box = New-Object System.Windows.Forms.ComboBox; $box.DropDownStyle = 'DropDown'; foreach ($m in $script:PortalLicenceModels) { [void]$box.Items.Add($m) } }
        else { $box = New-Object System.Windows.Forms.TextBox }
        $box.Location = New-Object System.Drawing.Point(130, $y); $box.Width = [int]$spec[2]; $box.MaxLength = 200
        if ($Licence) { $box.Text = [string]$Licence.($spec[0]) }
        $dlg.Controls.Add($label); $dlg.Controls.Add($box); $fields[$spec[0]] = $box
        if ($spec[0] -eq 'Ends') { $hint = New-Object System.Windows.Forms.Label; $hint.Text = 'yyyy-mm-dd'; $hint.Location = New-Object System.Drawing.Point(228, ($y + 3)); $hint.AutoSize = $true; $hint.ForeColor = 'DimGray'; $dlg.Controls.Add($hint) }
        $y += 34
    }
    $msg = New-Object System.Windows.Forms.Label; $msg.Location = New-Object System.Drawing.Point(16, ($y + 2)); $msg.Size = New-Object System.Drawing.Size(516, 34); $msg.ForeColor = 'DarkRed'
    $dlg.Controls.Add($msg)
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'OK'; Result = 'OK'; Width = 90 }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $dlg.AcceptButton = $bar.Buttons[0]; $dlg.CancelButton = $bar.Buttons[1]; $dlg.ActiveControl = $fields.Product
    $state = @{ Form = $dlg; Fields = $fields; Message = $msg }
    $dlg.Tag = $state
    $dlg.Add_FormClosing({
        if ($this.DialogResult -ne 'OK') { return }
        $problem = Get-PortalLicenceProblem -Licence (Get-PortalLicenceFromForm -State $this.Tag)
        if ($problem) { $this.Tag.Message.Text = $problem; $_.Cancel = $true }
    })
    return $state
}

function Get-PortalLicenceFromForm {
    param($State)
    $f = $State.Fields
    return [pscustomobject]@{ Product = $f.Product.Text.Trim(); Model = $f.Model.Text.Trim(); Quantity = $f.Quantity.Text.Trim(); Ends = $f.Ends.Text.Trim(); KeyKeptAt = $f.KeyKeptAt.Text.Trim(); Note = $f.Note.Text.Trim() }
}

function Get-PortalLicenceProblem {
    # '' when a licence can be kept; otherwise what is wrong with it
    param($Licence)
    if (-not $Licence.Product) { return 'Give the product the licence is for.' }
    if ($Licence.Ends -and $null -eq (ConvertTo-PortalDate $Licence.Ends)) { return 'Write the end date as year-month-day, like 2027-06-30 - or leave it empty.' }
    foreach ($t in @($Licence.Product, $Licence.Model, $Licence.Quantity, $Licence.KeyKeptAt, $Licence.Note)) { $bad = Get-PortalSecretProblem -Text $t; if ($bad) { return $bad } }
    return ''
}

function Show-PortalLicenceDialog {
    # Returns the licence, or $null when the window was cancelled
    param($Licence = $null, $Owner = $null)
    $st = New-PortalLicenceForm -Licence $Licence
    try {
        if ($st.Form.ShowDialog($Owner) -ne 'OK') { return $null }
        return (Get-PortalLicenceFromForm -State $st)
    } finally { $st.Form.Dispose() }
}

function Invoke-PortalEditorLicence {
    # The three buttons beside the licence table of the link window
    param($State, [ValidateSet('Add', 'Edit', 'Remove')][string]$What)
    $row = Get-GridSelectedRow -Grid $State.LicenceGrid
    if ($What -ne 'Add' -and -not $row) { $State.Message.Text = 'Select a licence in the table first.'; return }
    $State.Message.Text = ''
    switch ($What) {
        'Add'    { $new = Show-PortalLicenceDialog -Owner $State.Form; if ($new) { [void]$State.Licences.Add($new) } }
        'Edit'   { $new = Show-PortalLicenceDialog -Licence $row.Licence -Owner $State.Form; if ($new) { $State.Licences[[int]$row.Index] = $new } }
        'Remove' { $State.Licences.RemoveAt([int]$row.Index) }
    }
    Update-PortalEditorLicences -State $State
}

function New-PortalEditorForm {
    # A link with its support details and its licences.  Returns the window's state: Form, Fields (the boxes by
    # name), LicenceGrid, Licences, Message, Id, Found.  OK is refused, with the reason, while the link cannot be kept.
    param($Record = $null)
    $dlg = New-ToolkitDialogForm
    $dlg.Text = $(if ($Record -and $Record.Id) { 'Link: ' + $Record.Name } else { 'New link' })
    $dlg.Size = New-Object System.Drawing.Size(800, 690); $dlg.StartPosition = 'CenterParent'; $dlg.FormBorderStyle = 'FixedDialog'; $dlg.MaximizeBox = $false; $dlg.MinimizeBox = $false
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $fields = @{}
    $category = New-Object System.Windows.Forms.ComboBox; $category.DropDownStyle = 'DropDown'; $category.MaxLength = 40
    foreach ($c in @(Get-PortalCategories)) { [void]$category.Items.Add($c) }
    $supportBox = New-Object System.Windows.Forms.GroupBox; $supportBox.Text = 'Support'; $supportBox.Location = New-Object System.Drawing.Point(16, 156); $supportBox.Size = New-Object System.Drawing.Size(750, 196)
    # each box: where it stands (the window or the Support frame), its name, its label, left, top, width of the label, width of the box
    $layout = @(
        @($dlg, 'Name', 'Name:', 16, 16, 126, 300), @($dlg, 'Category', 'Category:', 462, 16, 66, 226), @($dlg, 'Url', 'Address:', 16, 50, 126, 612),
        @($dlg, 'Vendor', 'Vendor:', 16, 84, 126, 300), @($dlg, 'Note', 'Note:', 16, 118, 126, 612),
        @($supportBox, 'Phone', 'Phone:', 12, 24, 114, 200), @($supportBox, 'Email', 'Email:', 350, 24, 114, 274),
        @($supportBox, 'Portal', 'Support portal:', 12, 58, 114, 612),
        @($supportBox, 'Account', 'Account number:', 12, 92, 114, 200), @($supportBox, 'Contract', 'Contract number:', 350, 92, 114, 274),
        @($supportBox, 'Ends', 'Contract ends:', 12, 126, 114, 90), @($supportBox, 'Hours', 'Hours:', 350, 126, 114, 274),
        @($supportBox, 'SupportNote', 'Note:', 12, 160, 114, 612))
    foreach ($spec in $layout) {
        $label = New-Object System.Windows.Forms.Label; $label.Text = [string]$spec[2]; $label.Location = New-Object System.Drawing.Point([int]$spec[3], ([int]$spec[4] + 3)); $label.AutoSize = $true
        if ($spec[1] -eq 'Category') { $box = $category } else { $box = New-Object System.Windows.Forms.TextBox; $box.MaxLength = 300 }
        $box.Location = New-Object System.Drawing.Point(([int]$spec[3] + [int]$spec[5]), [int]$spec[4]); $box.Width = [int]$spec[6]
        $spec[0].Controls.Add($label); $spec[0].Controls.Add($box); $fields[[string]$spec[1]] = $box
    }
    $fields.Name.MaxLength = 60
    $dateHint = New-Object System.Windows.Forms.Label; $dateHint.Text = 'yyyy-mm-dd'; $dateHint.Location = New-Object System.Drawing.Point(222, 129); $dateHint.AutoSize = $true; $dateHint.ForeColor = 'DimGray'
    $supportBox.Controls.Add($dateHint)
    $dlg.Controls.Add($supportBox)
    $grid = New-ConsoleGrid -Columns (ConvertTo-GridColumns -Spec @('Product:170', 'Model:95', 'Quantity:60', 'Ends:80', 'Key kept at:130', 'Note:60*')) -NoCheckBoxes
    $grid.Dock = 'None'; $grid.Location = New-Object System.Drawing.Point(16, 386); $grid.Size = New-Object System.Drawing.Size(624, 170)
    $head = New-Object System.Windows.Forms.Label; $head.Text = 'Licences'; $head.Location = New-Object System.Drawing.Point(16, 364); $head.AutoSize = $true; $head.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $dlg.Controls.Add($head); $dlg.Controls.Add($grid)
    $top = 386
    foreach ($spec in @(@('Add licence...', 'Add'), @('Edit licence...', 'Edit'), @('Remove licence', 'Remove'))) {
        $b = New-Object System.Windows.Forms.Button; $b.Text = $spec[0]; $b.Location = New-Object System.Drawing.Point(650, $top); $b.Size = New-Object System.Drawing.Size(116, 28); $b.Tag = $spec[1]
        Set-ButtonFace -Button $b
        $b.Add_Click({ try { Invoke-PortalEditorLicence -State $this.FindForm().Tag -What ([string]$this.Tag) } catch { $this.FindForm().Tag.Message.Text = (Get-ShortError $_) } })
        $dlg.Controls.Add($b); $top += 34
    }
    $msg = New-Object System.Windows.Forms.Label; $msg.Location = New-Object System.Drawing.Point(16, 564); $msg.Size = New-Object System.Drawing.Size(750, 36); $msg.ForeColor = 'DarkRed'
    $dlg.Controls.Add($msg)
    $licences = New-Object System.Collections.ArrayList
    if ($Record) {
        $fields.Name.Text = [string]$Record.Name; $fields.Url.Text = [string]$Record.Url; $fields.Category.Text = [string]$Record.Category; $fields.Vendor.Text = [string]$Record.Vendor; $fields.Note.Text = [string]$Record.Note
        if ($Record.Support) { foreach ($f in $script:PortalSupportFields) { $key = $f[0]; if ($key -eq 'Note') { $key = 'SupportNote' }; $fields[$key].Text = [string]$Record.Support.($f[0]) } }
        foreach ($l in @($Record.Licences)) { if ($l) { [void]$licences.Add($l) } }
    }
    if (-not $fields.Category.Text) { $fields.Category.Text = [string](Get-PortalCategories)[0] }
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'OK'; Result = 'OK'; Width = 90; Colour = 'LightGreen' }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $dlg.CancelButton = $bar.Buttons[1]; $dlg.ActiveControl = $fields.Name
    $state = @{ Form = $dlg; Fields = $fields; LicenceGrid = $grid; Licences = $licences; Message = $msg; Id = $(if ($Record) { [string]$Record.Id } else { '' }); Found = $(if ($Record) { [string]$Record.Found } else { '' }) }
    $dlg.Tag = $state
    Update-PortalEditorLicences -State $state
    $dlg.Add_FormClosing({
        if ($this.DialogResult -ne 'OK') { return }
        $st = $this.Tag
        $problems = @(Get-PortalProblems -Record (Get-PortalEditorRecord -State $st) -Id $st.Id)
        if ($problems.Count -gt 0) { $st.Message.Text = $problems[0]; $_.Cancel = $true }
    })
    return $state
}

function Show-PortalEditor {
    # Returns the saved link, or $null when the window was cancelled
    param($Record = $null)
    $st = New-PortalEditorForm -Record $Record
    try {
        if ($st.Form.ShowDialog($script:Gui['Form']) -ne 'OK') { return $null }
        return (Save-Portal -Record (Get-PortalEditorRecord -State $st))
    } finally { $st.Form.Dispose() }
}

function New-PortalFinderForm {
    # What Find portals... offers, a tick per line.  Returns @{ Form; Grid; Head; Hosts; Ask; Servers; Readings;
    # Searched; Pages }; the ticked lines are Get-PortalFinderTicked.  Beside the heading: how many, and what the
    # hosts in no list rest on.  Over the list are the two ticks that find more, both off until the administrator
    # sets them:
    #   Hosts   looks for the hosts that are in no list first - the directory and DNS, as Find hosts on the Networks
    #           tab does, without asking a host whether it is online.  Once per window: set, it stays set.
    #   Ask     the one step that sends something to a host: the hosts in no list are asked for their web page.
    # After either, the list is made again from what is known then (Update-PortalFinderOffers).
    # -Servers: the servers of the lists, for that second list.  -Readings: how many of them have a network reading.
    param([object[]]$Candidates, [int]$AlreadyLinks = 0, [string[]]$Servers = @(), [int]$Readings = -1)
    $dlg = New-ToolkitDialogForm
    $dlg.Text = 'Portals found'
    $dlg.Size = New-Object System.Drawing.Size(1240, 590); $dlg.StartPosition = 'CenterParent'; $dlg.MinimumSize = New-Object System.Drawing.Size(1000, 390)
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $grid = New-ConsoleGrid -Columns (ConvertTo-GridColumns -Spec @('Name:260', 'Address:350', 'Category:110', 'Found:480*'))
    # with both ticks set the line beside the heading is longer than the window is wide: it runs on to a second line
    $head = New-GridHeader -Heading 'OFFERED' -Detail '' -Wrap
    $bar = New-DialogButtonBar -Dialog $dlg -Buttons @(@{ Text = 'Tick all'; Width = 80 }, @{ Text = 'Untick all'; Width = 80 }, @{ Text = 'OK'; Result = 'OK'; Width = 90; Colour = 'LightGreen' }, @{ Text = 'Cancel'; Result = 'Cancel'; Width = 90 })
    $more = New-Object System.Windows.Forms.Panel; $more.Dock = 'Top'; $more.Height = 54
    $hosts = New-Object System.Windows.Forms.CheckBox
    $hosts.Text = 'Look for hosts in no list first: the directory and DNS, as Find hosts does (nothing is sent to a host)'
    $hosts.AutoSize = $true; $hosts.Location = New-Object System.Drawing.Point(12, 6); $hosts.Checked = $false
    $ask = New-Object System.Windows.Forms.CheckBox
    $ask.Text = 'Ask the hosts in no list for the title of their web page (a connection to each, no logon)'
    $ask.AutoSize = $true; $ask.Location = New-Object System.Drawing.Point(12, 29); $ask.Checked = $false
    $more.Controls.AddRange(@($hosts, $ask))
    # the list fills the window; over it the heading, then the two ticks; under it the buttons
    $dlg.Controls.Add($grid); $dlg.Controls.Add($more); $dlg.Controls.Add($head.Panel); $grid.BringToFront()
    $state = @{ Form = $dlg; Grid = $grid; Head = $head; Hosts = $hosts; Ask = $ask; Servers = @($Servers); Readings = $Readings; Searched = $false; Pages = $null }
    Set-PortalFinderRows -State $state -Candidates @($Candidates) -AlreadyLinks $AlreadyLinks
    $bar.Buttons[0].Tag = $grid; $bar.Buttons[0].Add_Click({ Set-GridChecks -Grid $this.Tag -Checked $true })
    $bar.Buttons[1].Tag = $grid; $bar.Buttons[1].Add_Click({ Set-GridChecks -Grid $this.Tag -Checked $false })
    $hosts.Tag = $state
    $hosts.Add_CheckedChanged({ try { Update-PortalFinderOffers -State $this.Tag } catch { Write-PatchLog ("Find portals: the hosts in no list could not be looked for: {0}" -f (Get-ShortError $_)) 'ERROR' } })
    $ask.Tag = $state
    $ask.Add_CheckedChanged({ try { Update-PortalFinderOffers -State $this.Tag } catch { Write-PatchLog ("Find portals: the hosts could not be asked for their web page: {0}" -f (Get-ShortError $_)) 'ERROR' } })
    $dlg.CancelButton = $bar.Buttons[3]
    return $state
}

function Set-PortalFinderRows {
    # The lines of the window: the offers, a tick on the ones that are known, and beside the heading how many there
    # are, that no server has a network reading yet where that is so, and what the hosts in no list rest on - with
    # the second tick of the window, what the hosts answered too
    param($State, [object[]]$Candidates = @(), [int]$AlreadyLinks = 0)
    Set-GridRows -Grid $State.Grid -Rows @($Candidates)
    $script:GridProgrammatic = $true
    try { foreach ($it in $State.Grid.Items) { $it.Checked = [bool]$it.Tag.Sure } } finally { $script:GridProgrammatic = $false }
    $asked = ''
    if ($State.Ask.Checked -and $State.Pages) { $asked = ('; {0} host(s) asked for their web page, {1} page(s) answered{2}' -f [int]$State.Pages.Asked, [int]$State.Pages.Answered, $(if ($State.Pages.Cut) { ' (not all were asked)' } else { '' })) }
    $unread = ''; if ([int]$State.Readings -eq 0) { $unread = 'no server has a network reading yet (Networks tab: Check network); ' }
    $State.Head.Info.Text = ('{0} found{1} - {2}hosts in no list: {3}{4}' -f @($Candidates).Count, $(if ($AlreadyLinks -gt 0) { ', {0} more are links already' -f $AlreadyLinks } else { '' }), $unread, (Get-HostDiscoveryText), $asked)
}

function Update-PortalFinderOffers {
    # A tick of the window was set or taken away - the window waits while something is asked.
    # The first tick, set: the hosts in no list are looked for (Find-NetworkHosts: the directory and DNS, no host is
    # asked whether it is online).  That is done once in a window; what it found is known to the Networks tab as
    # well, and cannot be taken back, so the tick stays set.  The pages read before are asked for again, where the
    # second tick is set: more hosts are known now.
    # The second tick, set for the first time: the hosts in no list are asked for their web page (Update-PortalPages).
    # Then the list is made again: with the second tick from what the hosts answered as well, without it as it was.
    param($State)
    $form = $State.Form
    if ($State.Hosts.Checked -and -not $State.Searched) {
        $was = $form.Cursor
        $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
        $State.Head.Info.Text = 'looking for hosts in no list: the directory and DNS ...'
        try { $form.Refresh() } catch { }
        try {
            Write-PatchLog ("Find portals by {0}: looking for the hosts in no list first - the directory and DNS; no host is asked whether it is online" -f (Get-OperatorIdentity)) 'INFO'
            $null = Find-NetworkHosts -Model (Get-HostsModel)
            $State.Searched = $true; $State.Pages = $null
        } finally { $form.Cursor = $was }
        $State.Hosts.Enabled = $false
    }
    if ($State.Ask.Checked -and -not $State.Pages) {
        $was = $form.Cursor
        $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
        $State.Head.Info.Text = 'asking the hosts in no list for their web page ...'
        try { $form.Refresh() } catch { }
        try { $State.Pages = Update-PortalPages } finally { $form.Cursor = $was }
    }
    $pages = $null; if ($State.Ask.Checked -and $State.Pages) { $pages = $State.Pages.Pages }
    $found = @(Get-PortalOffers -Servers @($State.Servers) -Pages $pages)
    Set-PortalFinderRows -State $State -Candidates @($found | Where-Object { -not $_.Saved }) -AlreadyLinks @($found | Where-Object { $_.Saved }).Count
}

function Get-PortalFinderTicked {
    param($State)
    return @(foreach ($it in $State.Grid.Items) { if ($it.Checked) { $it.Tag } })
}

function Get-PortalFleetServers {
    # Every server of every group: the fleet a portal is looked for on
    return @(Get-UniqueNames @(foreach ($g in @($script:Groups)) { $g.Servers }))
}

function Show-PortalFinder {
    # "Find portals...": the offer - what the servers of the lists host, and what the network discovery knows of the
    # hosts in no list (Get-PortalOffers) - and the ticked ones become links.  The window has two ticks of its own
    # that find more - looking for the hosts in no list, asking them for their web page (New-PortalFinderForm) - so
    # it opens although nothing is offered yet.  Returns the links added.
    $servers = @(Get-PortalFleetServers)
    $read = @($servers | Where-Object { Get-NetworkParsed -Server $_ })
    $found = @(Get-PortalOffers -Servers $servers)
    $offer = @($found | Where-Object { -not $_.Saved })
    $st = New-PortalFinderForm -Candidates $offer -AlreadyLinks ($found.Count - $offer.Count) -Servers $servers -Readings $read.Count
    try {
        if ($st.Form.ShowDialog($script:Gui['Form']) -ne 'OK') { return @() }
        return @(Add-FoundPortals -Candidates @(Get-PortalFinderTicked -State $st))
    } finally { $st.Form.Dispose() }
}

# ---------------------------------------------------------------------
#  WHAT IS SHOWN
# ---------------------------------------------------------------------
function Get-SharedLinksView {
    # The view the tree has selected: 'All', 'Cat:<category>', 'Records' (the table Support and licences), or 'Rdp'
    # (Remote Desktop to the servers, 96-SharedLinks-RemoteDesktop.ps1)
    $tree = $script:Gui['PortalTree']
    if ($tree -and $tree.SelectedNode -and $tree.SelectedNode.Tag) { return [string]$tree.SelectedNode.Tag }
    return 'All'
}

function Get-SharedLinksShown {
    # The links of the view selected that have the text typed into Find
    $view = Get-SharedLinksView
    $q = ''; if ($script:Gui['PortalFind']) { $q = [string]$script:Gui['PortalFind'].Text }
    return @(foreach ($p in @($script:Gui['PortalList'])) {
        if ($view -like 'Cat:*' -and $p.Category -ne $view.Substring(4)) { continue }
        if (Test-PortalMatch -Record $p -Text $q) { $p }
    })
}

function Get-PortalSelected {
    # The link the lower tables show and the buttons act on
    $id = [string]$script:Gui['PortalSelected']
    if (-not $id) { return $null }
    return @($script:Gui['PortalList'] | Where-Object { $_.Id -eq $id })[0]
}

function Update-SharedLinksTree {
    # All links, a line per category that has a link, then the table and Remote Desktop; the line that was selected
    # stays selected.  The last two are no category of links, and look it: bold, in the colour of the console.
    # (The tree's own font is the bold one and the other lines carry the plain one - a tree measures every line
    # with its own font, so a bold line in a plain tree is cut short.)
    $tree = $script:Gui['PortalTree']; if (-not $tree) { return }
    $want = Get-SharedLinksView
    $all = @($script:Gui['PortalList'])
    $plain = $script:Gui['PortalTreePlain']
    $tableColour = [string]$script:Config.ConsoleColours['SharedLinks']; if (-not $tableColour) { $tableColour = 'SaddleBrown' }
    $script:Gui['PortalFilling'] = $true
    $tree.BeginUpdate()
    try {
        $tree.Nodes.Clear()
        $n = $tree.Nodes.Add(('All links ({0})' -f $all.Count)); $n.Tag = 'All'; $n.NodeFont = $plain; $pick = $n
        $seen = @()
        foreach ($p in $all) {
            if ($seen -contains $p.Category) { continue }
            $seen += $p.Category
            $c = $tree.Nodes.Add(('{0} ({1})' -f $p.Category, @($all | Where-Object { $_.Category -eq $p.Category }).Count)); $c.Tag = 'Cat:' + $p.Category; $c.NodeFont = $plain
            if ($c.Tag -eq $want) { $pick = $c }
        }
        foreach ($k in $script:PortalViews.Keys) { $t = $tree.Nodes.Add([string]$script:PortalViews[$k].Text); $t.Tag = $k; $t.ForeColor = [System.Drawing.Color]::FromName($tableColour); if ($k -eq $want) { $pick = $t } }
        $r = $tree.Nodes.Add('Remote Desktop'); $r.Tag = 'Rdp'; $r.ForeColor = [System.Drawing.Color]::FromName($tableColour); if ($want -eq 'Rdp') { $pick = $r }
        $tree.SelectedNode = $pick
    } finally { $tree.EndUpdate(); $script:Gui['PortalFilling'] = $false }
}

function Clear-PortalTiles {
    $flow = $script:Gui['PortalFlow']
    foreach ($c in @($flow.Controls)) {
        foreach ($b in @($c.Controls)) { try { $script:Gui['Tips'].SetToolTip($b, $null) } catch { } }
        $flow.Controls.Remove($c); $c.Dispose()
    }
    $script:Gui['PortalTiles'] = @{}
}

function Set-PortalTileLook {
    # The selected link's button is darker and bold; the others are plain
    foreach ($id in @($script:Gui['PortalTiles'].Keys)) {
        $b = $script:Gui['PortalTiles'][$id]
        $on = ($id -eq [string]$script:Gui['PortalSelected'])
        Set-ButtonFace -Button $b -Colour $(if ($on) { 'Silver' } else { 'Gainsboro' })
        $b.Font = $(if ($on) { $script:Gui['PortalTileBold'] } else { $script:Gui['PortalTileFont'] })
    }
}

function Update-PortalTiles {
    # A button per link, under a heading per category (no heading in the view of one category: the heading of the
    # view says it).  The wide button opens the link; the narrow one beside it selects the link without opening it.
    param([object[]]$Portals, [switch]$NoHeadings)
    $flow = $script:Gui['PortalFlow']
    # the same links as are shown already: only the look of the selected one changes (a press on a link's button ends
    # in a repaint of the console, and the button that was pressed must still be there)
    $shown = $(if ($NoHeadings) { 'plain' } else { 'headed' }) + "`n" + (@(foreach ($p in @($Portals)) { '{0}|{1}|{2}|{3}' -f $p.Id, $p.Name, $p.Category, $p.Url }) -join "`n")
    if ($flow.Controls.Count -gt 0 -and [string]$script:Gui['PortalTilesShown'] -ceq $shown) { Set-PortalTileLook; return }
    $script:Gui['PortalTilesShown'] = $shown
    $flow.SuspendLayout()
    try {
        Clear-PortalTiles
        $flow.AutoScrollPosition = New-Object System.Drawing.Point(0, 0)
        $category = $null
        foreach ($p in @($Portals)) {
            if (-not $NoHeadings -and $p.Category -ne $category) {
                $category = $p.Category
                $h = New-Object System.Windows.Forms.Label
                $h.Text = $category.ToUpperInvariant(); $h.AutoSize = $false; $h.AutoEllipsis = $true; $h.Size = New-Object System.Drawing.Size(236, 20)
                $h.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold); $h.ForeColor = 'DimGray'
                $flow.Controls.Add($h)
            }
            $tile = New-Object System.Windows.Forms.Panel; $tile.Size = New-Object System.Drawing.Size(236, 36)
            $open = New-Object System.Windows.Forms.Button; $open.Text = $p.Name; $open.Location = New-Object System.Drawing.Point(0, 0); $open.Size = New-Object System.Drawing.Size(204, 36); $open.Tag = $p.Id; $open.AutoEllipsis = $true
            Set-ButtonFace -Button $open
            $pickBtn = New-Object System.Windows.Forms.Button; $pickBtn.Text = '...'; $pickBtn.Location = New-Object System.Drawing.Point(206, 0); $pickBtn.Size = New-Object System.Drawing.Size(30, 36); $pickBtn.Tag = $p.Id
            Set-ButtonFace -Button $pickBtn
            $tip = [string]$p.Url; if ($tip.Length -gt 70) { $tip = $tip.Substring(0, 67) + '...' }
            $script:Gui['Tips'].SetToolTip($open, $tip); $script:Gui['Tips'].SetToolTip($pickBtn, 'Shows its support details and licences below')
            $open.Add_Click({
                try { Select-Portal -Id ([string]$this.Tag) } catch { Write-PatchLog ("The link could not be shown: {0}" -f (Get-ShortError $_)) 'ERROR'; return }
                Invoke-GuiAction -Name 'Open portal' -ReadOnly -Action { Invoke-PortalAction -What 'Open' }
            })
            $pickBtn.Add_Click({ try { Select-Portal -Id ([string]$this.Tag) } catch { Write-PatchLog ("The link could not be shown: {0}" -f (Get-ShortError $_)) 'ERROR' } })
            $tile.Controls.Add($open); $tile.Controls.Add($pickBtn)
            $flow.Controls.Add($tile)
            $script:Gui['PortalTiles'][$p.Id] = $open
        }
    } finally { $flow.ResumeLayout() }
    Set-PortalTileLayout
    Set-PortalTileLook
}

function Set-PortalTileLayout {
    # Where the headings and the link buttons stand.  Several categories: a column each, its heading on top and its
    # buttons under it, as many columns side by side as the width takes.  One category: its buttons in rows across
    # the width.  Called when the buttons are built and when the width changes.
    $area = $script:Gui['PortalFlow']
    if (-not $area -or $script:Gui['PortalPlacing']) { return }
    $script:Gui['PortalPlacing'] = $true
    $area.SuspendLayout()
    try {
        # the width that is left beside a scroll bar, whether one shows or not: the places then do not depend on the
        # bar, which comes and goes with them
        $width = [Math]::Max(280, $area.Width - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth)
        $moved = $area.AutoScrollPosition   # a list scrolled down has moved its content up by this much
        $blocks = New-Object System.Collections.ArrayList
        $block = $null
        foreach ($c in $area.Controls) {
            if ($c -is [System.Windows.Forms.Label]) { $block = @{ Head = $c; Tiles = (New-Object System.Collections.ArrayList) }; $null = $blocks.Add($block) }
            else {
                if (-not $block) { $block = @{ Head = $null; Tiles = (New-Object System.Collections.ArrayList) }; $null = $blocks.Add($block) }
                $null = $block.Tiles.Add($c)
            }
        }
        $left = 10; $wide = 236; $gap = 12; $step = 40
        $across = [Math]::Max(1, [int][Math]::Floor(($width - $left + $gap) / ($wide + $gap)))
        $y = 8
        if ($blocks.Count -eq 1) {
            $one = $blocks[0]
            if ($one.Head) { $one.Head.Location = New-Object System.Drawing.Point(($left + $moved.X), ($y + $moved.Y)); $one.Head.Width = $width - (2 * $left); $y += 24 }
            $n = 0
            foreach ($t in $one.Tiles) {
                $x = $left + (($n % $across) * ($wide + $gap)); $ty = $y + ([int][Math]::Floor($n / $across) * $step)
                $t.Location = New-Object System.Drawing.Point(($x + $moved.X), ($ty + $moved.Y)); $n++
            }
        } else {
            $n = 0; $tall = 0
            foreach ($b in $blocks) {
                $col = $n % $across
                if ($col -eq 0 -and $n -gt 0) { $y += $tall + 14; $tall = 0 }   # the row of columns before it is finished
                $x = $left + ($col * ($wide + $gap))
                $b.Head.Location = New-Object System.Drawing.Point(($x + $moved.X), ($y + $moved.Y)); $b.Head.Width = $wide
                $ty = $y + 24
                foreach ($t in $b.Tiles) { $t.Location = New-Object System.Drawing.Point(($x + $moved.X), ($ty + $moved.Y)); $ty += $step }
                $tall = [Math]::Max($tall, $ty - $y)
                $n++
            }
        }
    } finally { $area.ResumeLayout(); $script:Gui['PortalPlacing'] = $false }
}

function Select-Portal {
    param([string]$Id)
    $script:Gui['PortalSelected'] = $Id
    Set-PortalTileLook
    Update-SharedLinksDetail
}

function Update-SharedLinksDetail {
    # The two lower tables: the selected link, and its licences
    $detail = $script:Gui['PortalDetail']; if (-not $detail) { return }
    $rec = Get-PortalSelected
    $rows = @(); $lic = @()
    if ($rec) { $rows = @(Get-PortalDetailRows -Record $rec); $lic = @(Get-PortalRecordRows -Portals @($rec) | Where-Object { $_.Kind -eq 'Licence' }) }
    Set-GridRows -Grid $detail -Rows $rows -CellColourProperty 'Cells'
    Set-GridRows -Grid $script:Gui['PortalLicences'] -Rows $lic -CellColourProperty 'Cells'
    $h = $script:Gui['PortalDetailHead']; $h.Title.Text = $(if ($rec) { 'THE SELECTED LINK: ' + $rec.Name } else { 'THE SELECTED LINK' }); $h.Info.Text = ''
    $h2 = $script:Gui['PortalLicenceHead']; $h2.Info.Text = $(if ($rec) { '{0} row(s)' -f $lic.Count } else { '' }); $h2.Info.Left = $h2.Title.PreferredWidth + 18
}

function Update-SharedLinksView {
    # The upper part: the link buttons of the view, or the table Support and licences - or, for Remote Desktop, the
    # servers over the whole height: that view has no selected link
    $tree = $script:Gui['PortalTree']; if (-not $tree) { return }
    $view = Get-SharedLinksView
    $flow = $script:Gui['PortalFlow']; $grid = $script:Gui['PortalGrid']; $head = $script:Gui['PortalHead']
    $desktop = ($view -eq 'Rdp')
    if ($script:Gui['RdpGrid']) { $script:Gui['RdpGrid'].Visible = $desktop }
    if ($script:Gui['PortalInner']) { $script:Gui['PortalInner'].Panel2Collapsed = $desktop }
    if ($desktop) {
        $flow.Visible = $false; $grid.Visible = $false
        Update-RemoteDesktopView
        $head.Info.Left = $head.Title.PreferredWidth + 18
        return
    }
    $shown = @(Get-SharedLinksShown)
    $table = $script:PortalViews.Contains($view)
    $flow.Visible = (-not $table); $grid.Visible = $table
    if ($table) {
        $rows = @(Get-PortalRecordRows -Portals $shown)
        Set-GridRows -Grid $grid -Rows $rows -CellColourProperty 'Cells'
        $head.Title.Text = [string]$script:PortalViews[$view].Heading
        $head.Info.Text = ('{0} row(s), {1} expired, {2} ending within {3} days' -f $rows.Count, @($rows | Where-Object { $_.Status -eq 'Expired' }).Count, @($rows | Where-Object { $_.Status -eq 'Ends soon' }).Count, [int]$script:Config.PortalLicenceWarnDays)
    } else {
        Update-PortalTiles -Portals $shown -NoHeadings:($view -like 'Cat:*')
        $head.Title.Text = $(if ($view -like 'Cat:*') { $view.Substring(4).ToUpperInvariant() } else { 'ALL LINKS' })
        $head.Info.Text = ('{0} link(s){1}' -f $shown.Count, $(if ($shown.Count -ne @($script:Gui['PortalList']).Count -and $view -eq 'All') { ' of {0}' -f @($script:Gui['PortalList']).Count } else { '' }))
    }
    $head.Info.Left = $head.Title.PreferredWidth + 18
    Update-SharedLinksDetail
}

function Update-SharedLinksConsole {
    # The console from the file: the links, the views on the left, then the view selected
    if (-not $script:Gui['PortalTree']) { return }
    $script:Gui['PortalList'] = @(Get-SavedPortals)
    if ($script:Gui['PortalSelected'] -and -not (Get-PortalSelected)) { $script:Gui['PortalSelected'] = '' }
    Update-SharedLinksTree
    Update-SharedLinksView
}

function Invoke-PortalAction {
    # The buttons that act on the selected link, and Add link... / Find portals...
    param([ValidateSet('Open', 'Support', 'Copy', 'Page', 'Add', 'Edit', 'Remove', 'Find')][string]$What)
    $rec = Get-PortalSelected
    if ($What -notin 'Add', 'Find' -and -not $rec) { Show-GuiNotice 'Select a link first: its button, or a line of the table.'; return }
    switch ($What) {
        'Open'    { $bad = Open-Portal -Record $rec; if ($bad) { Show-GuiNotice ("'{0}' was not opened: {1}" -f $rec.Name, $bad) } }
        'Support' {
            if (-not $rec.Support.Portal) { Show-GuiNotice ("'{0}' has no support portal yet: Edit link... has a box for it." -f $rec.Name); return }
            $bad = Open-Portal -Record $rec -Support; if ($bad) { Show-GuiNotice ("The support portal of '{0}' was not opened: {1}" -f $rec.Name, $bad) }
        }
        'Copy'    { Copy-PortalAddress -Address ([string]$rec.Url); Write-PatchLog ("Copied to the clipboard: {0}" -f $rec.Url) 'INFO' }
        'Page'    { if (Test-GuiDialogAllowed 'The page of the link') { Show-DetailsWindow -Title ('Portal: ' + $rec.Name) -Html (Get-PortalDetailsHtml -Record $rec) } }
        'Add'     { if (Test-GuiDialogAllowed 'That window') { $new = Show-PortalEditor; if ($new) { $script:Gui['PortalSelected'] = $new.Id } } }
        'Edit'    { if (Test-GuiDialogAllowed 'That window') { $null = Show-PortalEditor -Record $rec } }
        'Remove'  {
            if (-not (Test-GuiDialogAllowed 'That question')) { return }
            if ((Show-PatcherMessage -Text ("Remove the link '{0}'?`n`nIts support details and its {1} licence(s) go with it, for everybody who uses this toolkit folder." -f $rec.Name, @($rec.Licences).Count) -Title 'Remove link' -Buttons 'YesNo') -ne 'Yes') { return }
            $null = Remove-Portal -Id $rec.Id
        }
        'Find'    { if (Test-GuiDialogAllowed 'That window') { $added = @(Show-PortalFinder); if ($added.Count -gt 0) { $script:Gui['PortalSelected'] = $added[0].Id } } }
    }
}

# ---------------------------------------------------------------------
#  THE PAGE OF ONE LINK, THE REPORT, HELP
# ---------------------------------------------------------------------
function Get-PortalDetailsHtml {
    param($Record)
    $facts = @(@('Category', $Record.Category))
    if ($Record.Vendor) { $facts += , @('Vendor', $Record.Vendor) }
    if ($Record.Changed) { $facts += , @('Changed', ('{0} by {1}' -f $Record.Changed, $Record.ChangedBy)) }
    $lic = @(Get-PortalRecordRows -Portals @($Record) | Where-Object { $_.Kind -eq 'Licence' })
    $sections = @(
        @{ Heading = 'The link and its support'; Rows = @(Get-PortalDetailRows -Record $Record | Where-Object { $_.Field -ne 'Changed' }); Columns = @('Field', 'Value') },
        @{ Heading = 'Licences'; Rows = $lic; Columns = @('Status', 'Product', 'Model', 'Quantity', 'Ends', 'Days left', 'Key kept at', 'Note'); Note = 'No licence key is kept here: "Key kept at" says where it is.' })
    return (New-DetailsHtml -Title ('Portal: ' + $Record.Name) -Subtitle $Record.Url -Console 'SharedLinks' -Facts $facts -Sections $sections)
}

function Get-PortalLinksHtml {
    # The links as a list a browser can press, under a heading per category
    param([object[]]$Portals)
    $html = New-Object System.Text.StringBuilder
    $category = $null
    foreach ($p in @($Portals)) {
        if ($p.Category -ne $category) { if ($null -ne $category) { [void]$html.Append('</ul>') }; $category = $p.Category; [void]$html.Append('<h3>' + (ConvertTo-HtmlSafe $category) + '</h3><ul>') }
        $name = ConvertTo-HtmlSafe $p.Name; $url = [System.Net.WebUtility]::HtmlEncode([string]$p.Url)
        $more = ''; if ($p.Vendor) { $more += ' - ' + (ConvertTo-HtmlSafe $p.Vendor) }; if ($p.Note) { $more += ' - ' + (ConvertTo-HtmlSafe $p.Note) }
        # an address that is no web address (the file edited by hand) is text, never something to press
        if (Test-PortalAddress -Address $p.Url) { [void]$html.Append('<li>' + $name + ' - ' + $url + $more + '</li>') }
        else { [void]$html.Append('<li><a href="' + $url + '">' + $name + '</a> - ' + $url + $more + '</li>') }
    }
    if ($null -ne $category) { [void]$html.Append('</ul>') } else { [void]$html.Append('<p class="empty">(none)</p>') }
    return $html.ToString()
}

function Export-SharedLinksReport {
    $all = @(Get-SavedPortals)
    $records = @(Get-PortalRecordRows -Portals $all)
    # the summary: a line per category - how many links, and what of theirs has ended or is about to
    $summary = @(); $done = @()
    foreach ($p in $all) {
        if ($done -contains $p.Category) { continue }
        $done += $p.Category
        $mine = @($all | Where-Object { $_.Category -eq $p.Category }); $ids = @($mine | ForEach-Object { $_.Id })
        $rows = @($records | Where-Object { $ids -contains $_.Id })
        $expired = @($rows | Where-Object { $_.Status -eq 'Expired' }).Count; $soon = @($rows | Where-Object { $_.Status -eq 'Ends soon' }).Count
        $summary += [pscustomobject]@{ Category = $p.Category; Links = $mine.Count; 'With support details' = @($rows | Where-Object { $_.Kind -eq 'Support' }).Count; Licences = @($rows | Where-Object { $_.Kind -eq 'Licence' }).Count; Expired = $expired; 'Ends soon' = $soon }
    }
    $notes = @(
        ('{0} link(s) in {1} {2}; {3} support and licence row(s): {4} expired, {5} ending within {6} days.' -f $all.Count, $summary.Count, $(if ($summary.Count -eq 1) { 'category' } else { 'categories' }), $records.Count, @($records | Where-Object { $_.Status -eq 'Expired' }).Count, @($records | Where-Object { $_.Status -eq 'Ends soon' }).Count, [int]$script:Config.PortalLicenceWarnDays),
        'No password and no licence key is kept by the Shared Links tab: "Key kept at" says where a key is.')
    $sections = @(
        @{ Name = 'Links'; Html = (Get-PortalLinksHtml -Portals $all) },
        # the page has the columns of the console's table; the CSV has the hours and the support portal of each link too
        @{ Name = 'Support and licences'; Rows = $records; Columns = $script:PortalRecordColumns; PageColumns = @($script:PortalViews['Records'].Columns | ForEach-Object { ($_ -split ':')[0] }) })
    return (Export-ConsoleReport -Console 'SharedLinks' -Title 'Shared links, support and licences' -Summary $summary -SummaryColumns @('Category', 'Links', 'With support details', 'Licences', 'Expired', 'Ends soon') -Notes $notes -Sections $sections)
}

function Get-SharedLinksHelpHtml {
    $sections = @()
    $sections += @{ Heading = 'What this tab is for'; Lines = @(
        'One set of links for the whole team: the consoles of the hypervisor, the hardware, the backup, the security products, the vendors'' support sites. What one administrator adds, every administrator who uses this toolkit folder sees.',
        'A link can carry its support details - who to call, the account and the contract number, when the contract ends - and its licences: how many, counted how, until when, and where the key is kept.',
        'No password and no licence key is kept here. There is no box for one, and a text that looks like a licence key is refused: write where the key is kept instead.',
        'Everything is kept in settings\portals.json. A save reads the file first, so two administrators who each add a link both keep theirs.') }
    $sections += @{ Heading = 'The buttons of a link'; Html = (New-HelpTable -Headers @('Button', 'What it does') -Rows @(
        @((Get-HelpButton 'the name of a link'), 'Opens the link in the default browser of this computer, and shows its support details and licences in the two tables below.'),
        @((Get-HelpButton '...'), 'Shows the support details and licences of the link below without opening it.'),
        @((Get-HelpButton 'Open'), 'Opens the selected link. Only an address that starts with https:// or http:// and has no user name in it is opened.'),
        @((Get-HelpButton 'Open support portal'), 'Opens the support portal recorded for the selected link.'),
        @((Get-HelpButton 'Copy address'), 'Puts the address of the selected link on the clipboard.'),
        @((Get-HelpButton 'Page of the link'), 'The selected link with its support details and licences as one page, to read or print.'),
        @(((Get-HelpButton 'Edit link...') + ' ' + (Get-HelpButton 'Remove link')), 'Changes the selected link, its support details and its licences - or takes it away, for everybody.'))) }
    $sections += @{ Heading = 'The buttons at the top'; Html = (New-HelpTable -Headers @('Button', 'What it does') -Rows @(
        @((Get-HelpCell 'Find'), 'Type a part of a name, an address, a vendor, an account number or a product: the links and the table show what has it. In the Remote Desktop view: a part of a server, a group or an account.'),
        @((Get-HelpButton 'Add link...'), 'A new link: name, address and category - support details and licences as far as they are known.'),
        @((Get-HelpButton 'Find portals...'), 'Offers the web sites and portals the servers of the groups host, from what the Network check of the Networks tab has read, and the consoles of the hosts in no server list that the Networks tab knows. The ticked ones become links. Nothing is sent to a server. The window has two ticks that find more, both unset when it opens: the first looks for the hosts in no list (the directory and DNS), the second asks those hosts for their web page.'),
        @((Get-HelpButton 'Report (HTML + CSV)'), 'Every link as a list a browser can press, then the support details and the licences of every link as one table, by end date.'))) }
    $sections += @{ Heading = 'Support and licences'; Lines = @(
        'On the left, under the categories: one table of what every link carries. A row for the support details of a link - who to call, the account number, and the contract with its end date where there is one - and a row for each of its licences. What ends first is at the top.',
        'A line selected there is the selected link: its hours, its support portal and everything else it has are in the tables below.') }
    $sections += @{ Heading = 'What "Find portals..." offers'; Lines = @(
        'The sites of a web server (IIS), with the host name of the site where it has one - over https where the site has it.',
        'The addresses HTTP.sys answers for another program than the web server. The addresses of Windows itself (remote management, device discovery) are left out.',
        'A program of its own that listens on a web port, and the products data\portal-catalogue.psd1 knows by their program or service - add your own lines there.',
        'A web site, and a product the catalogue knows, is ticked when it is offered; the others are for you to tick.',
        ('A host that is in no server list - an appliance, a Linux server, a management card - is offered too, where the Networks tab knows it (Hosts not in a list): by its name, where the catalogue knows the name (a vCenter, a Nessus scanner ...), and by a port a listed server was seen to call it on - the port of a console the catalogue knows, or a web port. Found says which. A host known by its name alone is for you to tick - nothing is sent to a host, so what it is, is not known for certain - and is left out when its account is disabled, or has not logged on for {0} days and did not answer Find hosts. A workstation is never offered. For an address the Networks tab has not asked about yet, the DNS of this computer is asked for its name.' -f [int]$script:HostDiscoveryLimits.StaleDays),
        'The names and the ports are the Appliances lines of data\portal-catalogue.psd1 - add your own. A portal nothing here knows - a vendor''s site - is added with Add link...') }
    $sections += @{ Heading = 'The first tick of that window: look for hosts in no list'; Lines = @(
        'Unset when the window opens. Without it the window knows the hosts in no list that the Networks tab knows already: the addresses the network readings saw, and what Find hosts... read there in this window.',
        'Set, the window does what Find hosts... on the Networks tab does, without its last step: the computer accounts of the directory are read, and DNS is asked for the names of the addresses the readings saw. No host is asked whether it is online - nothing is sent to a host. The window waits meanwhile, and the list is made again with the hosts that are known then.',
        'It is done once in a window, and the tick stays set: what was found is known to the Networks tab as well (Hosts not in a list, the Network map) for as long as the toolkit window is open. The line beside the heading says when the directory was read, and names a domain that could not be read.') }
    $sections += @{ Heading = 'The second tick of that window: ask the hosts in no list'; Lines = @(
        ('Unset when the window opens. Set, each host in no list is sent a connection to the ports {0}, and a port that is open is asked for its first page. No logon is sent, and over TLS the certificate of the host is not checked - nothing secret is sent. The window waits meanwhile: {1} hosts and {2} seconds at most.' -f (@((Get-PortalPagePorts -Catalogue (Get-PortalCatalogue)).Ports) -join ', '), [int]$script:PortalPageLimits.Hosts, [int]$script:PortalPageLimits.Seconds),
        'A page that answers is offered under its own title. It is ticked when the catalogue knows a word of the title (vSphere, Nessus, iLO ...) or the port as the port of a console; another title is for you to tick. A page without a title is offered as a web address; an error and the page of a web server nothing has been put on are not offered.',
        'Not asked: a workstation, a host DNS gives a public address only, and a host that is most likely gone - its account disabled, or not logged on for the days of a stale record and no answer to Find hosts.',
        'The log says who asked, how many hosts, on which ports, and what answered. Nothing of the answers is kept after the window closes. Take the tick away and the list is as it was. Where the first tick is set after this one, the hosts are asked again: more of them are known then.',
        'The ports, the words of a title and the titles that say nothing are PagePorts, PageTitles and NotTitles of data\portal-catalogue.psd1.') }
    $sections += @{ Heading = 'Remote Desktop'; Lines = @(
        'On the left, under Support and licences: every server of the group files, a line each. A click on a line - or Enter - starts the Remote Desktop program of Windows for that server.',
        'Connects as is the account the toolkit asks that server with - the one your list of accounts has for it (Accounts...), else your Windows login. Logon says what a click does with it:') }
    $sections += @{ Heading = 'The Logon of a server'; Html = (New-HelpTable -Headers @('Value', 'A click') -Rows @(
        @((Get-HelpCell 'Left to Windows'), 'Your Windows login: nothing is handed over. Windows signs you on, or asks.'),
        @((Get-HelpCell 'Handed to Remote Desktop'), ('This window holds the password of the account: the logon is put into the credential store of your Windows session for the start, and taken back when the program has gone or after {0} seconds. It is never written to disk and never put on a command line; for those seconds the programs you run can read it.' -f [int]$script:RemoteDesktopLimits.HoldSeconds)),
        @((Get-HelpCell 'Password asked first'), 'The password of the account has not been entered in this window: the toolkit asks for it, then hands the logon over as above. No password, no session.'),
        @((Get-HelpCell 'Left to Windows: account refused' 'khaki'), 'The account was refused in this window: nothing is handed over until its password is entered again (Accounts...). Windows asks.'),
        @((Get-HelpCell 'This computer'), 'No session is started to the computer the toolkit runs on.'))) }
    $sections += @{ Heading = 'What Remote Desktop leaves alone'; Lines = @(
        'A logon you have saved for a server yourself is never changed: it is left as it is, and Windows uses it. Where Windows does not take a saved logon for Remote Desktop, it asks for the password itself.',
        'Port 3389 is what the last network reading of the Networks tab saw on the server: Listening, No listener, or No reading yet. Nothing is asked of a server for this view; a server that listens for Remote Desktop on another port is not served.',
        'Every start is a line of the log: who, which server, as which account, handed over or not - and a line when the logon is taken back.') }
    $sections += @{ Heading = 'The Status of a licence or a contract'; Html = (New-HelpTable -Headers @('Value', 'It means') -Rows @(
        @((Get-HelpCell 'Expired' 'lightcoral'), 'The end date has passed.'),
        @((Get-HelpCell 'Ends soon' 'khaki'), ('The end date is within {0} days (Settings tab, Shared Links).' -f [int]$script:Config.PortalLicenceWarnDays)),
        @((Get-HelpCell 'Current'), 'The end date is further away than that.'),
        @((Get-HelpCell 'No end date'), 'No end date is recorded: a licence that does not end, or one nobody has looked up yet.'),
        @((Get-HelpCell 'Date not understood' 'khaki'), 'The end date in the file is not written year-month-day, like 2027-06-30: correct it with Edit link...'))) }
    return (New-DetailsHtml -Title 'Help: the Shared Links console' -Subtitle 'links to the portals of the environment, with their support details and licences' -Console 'SharedLinks' -Sections $sections)
}

# ---------------------------------------------------------------------
#  THE TAB
# ---------------------------------------------------------------------
function New-SharedLinksConsole {
    param($Tabs)
    $tab = Register-ConsoleTab -Tabs $Tabs -Console 'SharedLinks' -Text 'Shared Links' -Mark 'Bolt'

    # Fill control first, then the docked edges (WinForms docks the last-added control first).
    $split = New-Object System.Windows.Forms.SplitContainer
    $split.Dock = 'Fill'; $split.Orientation = 'Vertical'; $split.FixedPanel = 'Panel1'
    $tab.Controls.Add($split)
    $script:Gui['PortalSplit'] = $split

    # ---- the views (left) ----
    $tree = New-Object System.Windows.Forms.TreeView
    $tree.Dock = 'Fill'; $tree.HideSelection = $false; $tree.ShowLines = $false; $tree.ShowRootLines = $false
    # bold is the tree's own font, for the table; the lines of the links carry the plain one (Update-SharedLinksTree)
    $tree.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold); $script:Gui['PortalTreePlain'] = New-Object System.Drawing.Font('Segoe UI', 9.5)
    $tree.Add_AfterSelect({ if ($script:Gui['PortalFilling']) { return }; try { Update-SharedLinksView } catch { Write-PatchLog ("The Shared Links view could not be shown: {0}" -f (Get-ShortError $_)) 'ERROR' } })
    $treeHead = New-GridHeader -Heading 'VIEWS'
    $split.Panel1.Controls.Add($tree); $split.Panel1.Controls.Add($treeHead.Panel); $tree.BringToFront()
    $script:Gui['PortalTree'] = $tree

    # ---- the link buttons or a table (top), the selected link and its licences (bottom) ----
    $inner = New-Object System.Windows.Forms.SplitContainer
    $inner.Dock = 'Fill'; $inner.Orientation = 'Horizontal'
    $split.Panel2.Controls.Add($inner)
    $script:Gui['PortalInner'] = $inner

    $flow = New-Object System.Windows.Forms.Panel
    $flow.Dock = 'Fill'; $flow.AutoScroll = $true; $flow.BackColor = 'White'; $flow.AutoScrollMargin = New-Object System.Drawing.Size(0, 10)
    $flow.Add_Resize({ try { Set-PortalTileLayout } catch { } })
    $grid = New-ConsoleGrid -Columns (ConvertTo-GridColumns -Spec $script:PortalViews['Records'].Columns) -NoCheckBoxes
    $grid.Visible = $false
    $grid.Add_SelectedIndexChanged({ if ($script:Gui['PortalFilling']) { return }; try { $row = Get-GridSelectedRow -Grid $this; if ($row) { Select-Portal -Id ([string]$row.Id) } } catch { Write-PatchLog ("The selected link could not be shown: {0}" -f (Get-ShortError $_)) 'ERROR' } })
    $head = New-GridHeader -Heading 'ALL LINKS' -Detail ''
    $desktop = New-RemoteDesktopGrid   # the view Remote Desktop: every server, a click starts a session (96-SharedLinks-RemoteDesktop.ps1)
    $desktop.Visible = $false
    $inner.Panel1.Controls.Add($flow); $inner.Panel1.Controls.Add($grid); $inner.Panel1.Controls.Add($desktop); $inner.Panel1.Controls.Add($head.Panel)
    $flow.BringToFront(); $grid.BringToFront(); $desktop.BringToFront()
    $script:Gui['PortalFlow'] = $flow; $script:Gui['PortalGrid'] = $grid; $script:Gui['RdpGrid'] = $desktop; $script:Gui['PortalHead'] = $head; $script:Gui['PortalTiles'] = @{}
    $script:Gui['PortalTileFont'] = New-Object System.Drawing.Font('Segoe UI', 9.5); $script:Gui['PortalTileBold'] = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)

    $low = New-Object System.Windows.Forms.SplitContainer
    $low.Dock = 'Fill'; $low.Orientation = 'Vertical'
    $detail = New-ConsoleGrid -Columns (ConvertTo-GridColumns -Spec $script:PortalDetailColumns) -NoCheckBoxes
    $detailHead = New-GridHeader -Heading 'THE SELECTED LINK' -Detail ''
    $linkBar = New-Object System.Windows.Forms.Panel; $linkBar.Dock = 'Top'; $linkBar.Height = 38
    $linkBar.Controls.Add((New-GuiButton -Text 'Open' -X 6 -Y 5 -W 70 -H 28 -ReadOnly -Tip 'Opens the selected link in the default browser' -OnClick { Invoke-GuiAction -Name 'Open portal' -ReadOnly -Action { Invoke-PortalAction -What 'Open' } }))
    $linkBar.Controls.Add((New-GuiButton -Text 'Open support portal' -X 81 -Y 5 -W 140 -H 28 -ReadOnly -Tip 'Opens the support portal recorded for the selected link' -OnClick { Invoke-GuiAction -Name 'Open support portal' -ReadOnly -Action { Invoke-PortalAction -What 'Support' } }))
    $linkBar.Controls.Add((New-GuiButton -Text 'Copy address' -X 226 -Y 5 -W 100 -H 28 -ReadOnly -Tip 'Puts the address of the selected link on the clipboard' -OnClick { Invoke-GuiAction -Name 'Copy portal address' -ReadOnly -Action { Invoke-PortalAction -What 'Copy' } }))
    $linkBar.Controls.Add((New-GuiButton -Text 'Page of the link' -X 331 -Y 5 -W 115 -H 28 -ReadOnly -Tip 'The link, its support details and licences as one page' -OnClick { Invoke-GuiAction -Name 'Page of the link' -ReadOnly -Action { Invoke-PortalAction -What 'Page' } }))
    $linkBar.Controls.Add((New-GuiButton -Text 'Edit link...' -X 451 -Y 5 -W 90 -H 28 -Tip 'Name, address, support details and licences of the link' -OnClick { Invoke-GuiAction -Name 'Edit link' -Action { Invoke-PortalAction -What 'Edit' } }))
    $linkBar.Controls.Add((New-GuiButton -Text 'Remove link' -X 546 -Y 5 -W 95 -H 28 -Tip 'Takes the selected link away, for everybody' -OnClick { Invoke-GuiAction -Name 'Remove link' -Action { Invoke-PortalAction -What 'Remove' } }))
    $low.Panel1.Controls.Add($detail); $low.Panel1.Controls.Add($detailHead.Panel); $detail.BringToFront()
    $licences = New-ConsoleGrid -Columns (ConvertTo-GridColumns -Spec $script:PortalLicenceColumns) -NoCheckBoxes
    $licenceHead = New-GridHeader -Heading 'ITS LICENCES' -Detail ''
    $low.Panel2.Controls.Add($licences); $low.Panel2.Controls.Add($licenceHead.Panel); $licences.BringToFront()
    # the buttons of the selected link run across both tables: in a narrow window half the width would cut them off
    $inner.Panel2.Controls.Add($low); $inner.Panel2.Controls.Add($linkBar); $low.BringToFront()
    $script:Gui['PortalLow'] = $low; $script:Gui['PortalDetail'] = $detail; $script:Gui['PortalDetailHead'] = $detailHead; $script:Gui['PortalLicences'] = $licences; $script:Gui['PortalLicenceHead'] = $licenceHead

    # ---- toolbar ----
    $toolbar = New-ConsoleToolbar -Tab $tab
    $findLabel = New-Object System.Windows.Forms.Label; $findLabel.Text = 'Find:'; $findLabel.Location = New-Object System.Drawing.Point(12, 20); $findLabel.AutoSize = $true
    $find = New-Object System.Windows.Forms.TextBox; $find.Location = New-Object System.Drawing.Point(50, 17); $find.Width = 175
    $find.Add_TextChanged({ if ($script:Gui['PortalFilling']) { return }; try { Update-SharedLinksView } catch { Write-PatchLog ("The Shared Links view could not be shown: {0}" -f (Get-ShortError $_)) 'ERROR' } })
    $toolbar.Controls.Add($findLabel); $toolbar.Controls.Add($find)
    $script:Gui['PortalFind'] = $find
    $toolbar.Controls.Add((New-GuiButton -Text 'Add link...' -X 235 -Y 8 -W 100 -Tip 'A new link, with its support details and licences' -OnClick { Invoke-GuiAction -Name 'Add link' -Action { Invoke-PortalAction -What 'Add' } }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Find portals...' -X 340 -Y 8 -W 110 -Tip 'Offers portals: what the servers host, and hosts in no list' -OnClick { Invoke-GuiAction -Name 'Find portals' -Action { Invoke-PortalAction -What 'Find' } }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Report (HTML + CSV)' -X 455 -Y 8 -W 150 -ReadOnly -Tip 'The links, then support and licences as one table by end date' -OnClick {
        Invoke-GuiAction -Name 'Shared Links report' -NoRepaint -ReadOnly -Action { Show-ReportDone -Report (Export-SharedLinksReport) }
    }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Open reports folder' -X 610 -Y 8 -W 140 -ReadOnly -OnClick { Invoke-GuiAction -Name 'Open reports folder' -NoRepaint -ReadOnly -Action { Open-ReportFolder } }))
    $toolbar.Controls.Add((New-GuiButton -Text 'Help' -X 755 -Y 8 -W 70 -ReadOnly -OnClick { Invoke-GuiAction -Name 'Shared Links help' -ReadOnly -Action { Show-ConsoleHelp -Console 'SharedLinks' -Html (Get-SharedLinksHelpHtml) } }))

    $null = New-ConsoleBanner -Tab $tab -Console 'SharedLinks' -Title 'SHARED LINKS' -Subtitle 'portals, support details and licences, shared by the team - no passwords, no keys - and Remote Desktop to every server'
    $split.BringToFront()
    $script:Gui['PortalList'] = @(); $script:Gui['PortalSelected'] = ''
    $script:Gui['OnFirstShow']['SharedLinks'] = {
        try { $script:Gui['PortalSplit'].SplitterDistance = 230 } catch { }
        try { $s = $script:Gui['PortalInner']; if ($s.Height -gt 300) { $s.SplitterDistance = [int]($s.Height * 0.55) } } catch { }
        try { $s = $script:Gui['PortalLow']; if ($s.Width -gt 600) { $s.SplitterDistance = [int]($s.Width * 0.42) } } catch { }
    }
    Register-ConsoleRefresher -Console 'SharedLinks' -Refresh { Update-SharedLinksConsole }
}
