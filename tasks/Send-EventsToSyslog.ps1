# =====================================================================
#  Send-EventsToSyslog.ps1  -  WINDOWS EVENTS TO A SYSLOG SERVER
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  Runs ON A SERVER, as a scheduled task of the toolkit (Task Scheduler
#  on the Commands console deploys it).  It reads the event logs named
#  in its configuration, each through the query written there, and sends
#  every event that the query lets through to a syslog server as one
#  line.  Windows PowerShell 5.1 and the .NET Framework only: no module,
#  nothing compiled, nothing installed.
#
#  WHAT IS SENT is decided by the queries: an event query of Windows
#  (the same kind an Event Forwarding subscription holds), worked out by
#  the Event Log service itself.  An event the query leaves out is never
#  read by this script.
#
#  WHERE IT STANDS is kept per log as the number of the last record
#  dealt with (state.json beside the configuration).  The Windows log is
#  the buffer: while the syslog server cannot be reached nothing moves
#  on, and the events are sent when it is back.  Records that left a log
#  before they were read are counted as a gap.  Events older than
#  CatchUpHours are counted and not sent, so a long outage does not end
#  in a flood.
#
#  WHAT A LINE LOOKS LIKE is the configuration's Body: the event as one
#  JSON object (json), as name=value pairs (keyvalue), as the line of a
#  Snare agent (snare), as the event's XML (xml) or in the Common Event
#  Format (cef).  Format-SenderLines says what each holds.
#
#  HOW IT SENDS:
#    tcp   one line per event (Framing newline) or a length before each
#          (Framing octet).  A break shows at a later write only: the
#          lines of the last write that went through are sent again,
#          and events of the moments before it may not have arrived.
#    tls   as tcp, inside TLS 1.2; the server's certificate must be
#          valid for TlsName on this computer, or be the one certificate
#          whose SHA256 is TlsPin.
#    udp   one datagram per event, cut to UdpMaxBytes (4,000 unless the
#          configuration says otherwise); nothing tells whether it
#          arrived.  A datagram of more than about 1,400 bytes travels
#          in parts on an Ethernet network.
#    With UdpFallback, three failed connections in a row switch to UDP
#    until a later try (once a minute) gets through.
#
#  MODES:
#    Run             the task: runs until it is ended
#    Once            one pass over the logs, then the state as an object
#    Estimate        counts what each query would have sent in the last
#                    -Hours; reads only, sends nothing
#    TestConnection  one connection to the syslog server; sends nothing
#    Functions       defines the functions and returns
#  The configuration is a JSON file (-ConfigPath) or its text
#  (-ConfigJson, which writes nothing to disk).
# =====================================================================
param(
    [string]$ConfigPath = '',
    [ValidateSet('Run', 'Once', 'Estimate', 'TestConnection', 'Functions')][string]$Mode = 'Run',
    [string]$ConfigJson = '',
    [int]$Hours = 24,
    [int]$BudgetSeconds = 60
)

$SenderVersion = '1.2'
$SenderName = 'Send-EventsToSyslog'
# What a JSON string may not hold as it stands, and what each such character becomes.  Used by every line: the
# pattern is looked for first, and a value without one is written as it is.
$SenderUnsafe = New-Object System.Text.RegularExpressions.Regex('["\\]|[^\x20-\x7E]', [System.Text.RegularExpressions.RegexOptions]::Compiled)
$SenderEscape = [System.Text.RegularExpressions.MatchEvaluator] {
    param($m)
    $n = [int][char]$m.Value
    if ($n -eq 34) { '\"' } elseif ($n -eq 92) { '\\' } elseif ($n -eq 10) { '\n' } elseif ($n -eq 13) { '\r' } elseif ($n -eq 9) { '\t' } else { '\u' + $n.ToString('x4') }
}
# What a name in the syslog header may not hold, what a name of a name=value pair may not hold, and what puts a
# value of such a pair in quotes.
$SenderNotName = New-Object System.Text.RegularExpressions.Regex('[^\x21-\x7E]', [System.Text.RegularExpressions.RegexOptions]::Compiled)
$SenderNotKey = New-Object System.Text.RegularExpressions.Regex('[^A-Za-z0-9_.-]', [System.Text.RegularExpressions.RegexOptions]::Compiled)
$SenderQuoted = New-Object System.Text.RegularExpressions.Regex('[\s"=\\]|[^\x20-\x7E]', [System.Text.RegularExpressions.RegexOptions]::Compiled)
# One text builder and one XML document for all lines: making new ones for each event costs more than the line.
$SenderBuilder = New-Object System.Text.StringBuilder 4096
$SenderXml = New-Object System.Xml.XmlDocument
$SenderLenient = New-Object System.Xml.XmlReaderSettings
$SenderLenient.CheckCharacters = $false
# Everything goes out as UTF-8.  A JSON or name=value line is ASCII; a Snare, XML or CEF line keeps a character
# outside ASCII as it is, so its size is its count of bytes.
$SenderUtf8 = New-Object System.Text.UTF8Encoding($false)
# The characters that would end a line or a value of a Snare line early: tab, line feed, carriage return.
$SenderBreaks = [char[]]@([char]9, [char]10, [char]13)
$SenderEpoch = New-Object System.DateTime(1970, 1, 1, 0, 0, 0, [System.DateTimeKind]::Utc)
# CEF: what is escaped in a part of the header and in a value of the extension, what a key may not hold, and the
# keys a line carries itself (an event's value of the same name gets a count behind it).
$SenderCefHead = New-Object System.Text.RegularExpressions.Regex('[\\|\r\n]', [System.Text.RegularExpressions.RegexOptions]::Compiled)
$SenderCefHeadEscape = [System.Text.RegularExpressions.MatchEvaluator] {
    param($m)
    $n = [int][char]$m.Value
    if ($n -eq 92) { '\\' } elseif ($n -eq 124) { '\|' } else { ' ' }
}
$SenderCefUnsafe = New-Object System.Text.RegularExpressions.Regex('[\\=\r\n]', [System.Text.RegularExpressions.RegexOptions]::Compiled)
$SenderCefEscape = [System.Text.RegularExpressions.MatchEvaluator] {
    param($m)
    $n = [int][char]$m.Value
    if ($n -eq 92) { '\\' } elseif ($n -eq 61) { '\=' } elseif ($n -eq 10) { '\n' } else { '\r' }
}
$SenderCefNotKey = New-Object System.Text.RegularExpressions.Regex('[^A-Za-z0-9_]', [System.Text.RegularExpressions.RegexOptions]::Compiled)
$SenderCefOwn = New-Object 'System.Collections.Generic.HashSet[string]' -ArgumentList ([string[]]@('rt', 'externalId', 'cat', 'dvchost', 'dvcpid', 'outcome', 'msg', 'Provider', 'RecordId', 'Level', 'Task', 'Opcode',
    'Keywords', 'UserSid', 'Truncated')), ([System.StringComparer]::OrdinalIgnoreCase)
$SenderCefSeen = New-Object 'System.Collections.Generic.HashSet[string]' -ArgumentList ([string[]]@()), ([System.StringComparer]::OrdinalIgnoreCase)
# The accounts that the SIDs of Snare lines stand for (Get-SenderAccountName): Known holds each answer of Windows
# until ClearAt, and no SID is asked before HoldUntil.
$SenderNames = @{ Known = @{}; ClearAt = [datetime]::MinValue; HoldUntil = [datetime]::MinValue }

function Read-SenderConfig {
    # The configuration with every value in its place and in range.  A value the file does not give keeps its
    # default.
    param([string]$Path, [string]$Json)
    if (-not $Json) { $Json = [System.IO.File]::ReadAllText($Path) }
    $raw = ConvertFrom-Json -InputObject $Json
    $c = @{ Server = ''; Port = 514; Protocol = 'tcp'; UdpFallback = $false; UdpPort = 0; Framing = ''; Format = 'rfc5424'; Body = 'json'; Description = $false
        Facility = 13; PollSeconds = 5; MaxPerSecond = 200; MaxBytes = 8000; UdpMaxBytes = 4000; HeartbeatMinutes = 10; CatchUpHours = 24; BackfillHours = 0
        TlsName = ''; TlsPin = ''; Logs = @() }
    foreach ($p in $raw.PSObject.Properties) { if ($c.ContainsKey($p.Name) -and $null -ne $p.Value) { $c[$p.Name] = $p.Value } }
    $problems = @()
    foreach ($name in 'Server', 'Protocol', 'Framing', 'Format', 'Body', 'TlsName', 'TlsPin') { $c[$name] = ([string]$c[$name]).Trim() }
    foreach ($name in 'Protocol', 'Framing', 'Format', 'Body') { $c[$name] = $c[$name].ToLower() }
    $c.TlsPin = ($c.TlsPin -replace '[^0-9A-Fa-f]', '').ToUpper()
    $ranges = @{ Port = @(1, 65535); UdpPort = @(0, 65535); Facility = @(0, 23); PollSeconds = @(1, 300); MaxPerSecond = @(1, 5000); MaxBytes = @(480, 65000)
        UdpMaxBytes = @(480, 8000); HeartbeatMinutes = @(0, 1440); CatchUpHours = @(0, 8760); BackfillHours = @(0, 8760) }
    foreach ($name in @($ranges.Keys)) {
        $n = 0
        if (-not [int]::TryParse([string]$c[$name], [ref]$n) -or $n -lt $ranges[$name][0] -or $n -gt $ranges[$name][1]) { $problems += ('{0} is ''{1}'' ({2} to {3})' -f $name, $c[$name], $ranges[$name][0], $ranges[$name][1]) }
        $c[$name] = $n
    }
    $c.UdpFallback = ($c.UdpFallback -eq $true); $c.Description = ($c.Description -eq $true)
    if ($c.Protocol -notin 'tcp', 'udp', 'tls') { $problems += "Protocol is '$($c.Protocol)' (tcp, udp or tls)" }
    if (-not $c.Framing) { $c.Framing = $(if ($c.Protocol -eq 'tls') { 'octet' } else { 'newline' }) }
    if ($c.Framing -notin 'newline', 'octet') { $problems += "Framing is '$($c.Framing)' (newline or octet)" }
    if ($c.Format -notin 'rfc5424', 'rfc3164') { $problems += "Format is '$($c.Format)' (rfc5424 or rfc3164)" }
    if ($c.Body -notin 'json', 'keyvalue', 'snare', 'xml', 'cef') { $problems += "Body is '$($c.Body)' (json, keyvalue, snare, xml or cef)" }
    # a Snare line is the description of the event
    if ($c.Body -eq 'snare') { $c.Description = $true }
    if ($c.Server -match '[\s/\\]') { $problems += "Server is '$($c.Server)' (a name or an address, nothing else)" }
    if ($c.TlsPin -and $c.TlsPin.Length -ne 64) { $problems += 'TlsPin is not a SHA256 (64 hexadecimal digits)' }
    if ($c.UdpPort -eq 0) { $c.UdpPort = $c.Port }
    if (-not $c.TlsName) { $c.TlsName = $c.Server }
    if ($c.Protocol -eq 'udp') { $c.UdpFallback = $false }
    $logs = @()
    foreach ($l in @($c.Logs)) { if ($l -and $l.Name -and $l.Query) { $logs += @{ Name = [string]$l.Name; Query = [string]$l.Query; Label = [string]$l.Label } } }
    $c.Logs = $logs
    # this computer's full name, from its own settings (nothing is asked of the network)
    $c.ThisComputer = ([string]$env:COMPUTERNAME).ToLower()
    try {
        $own = [System.Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties()
        if ($own.HostName) { $c.ThisComputer = $own.HostName.ToLower(); if ($own.DomainName) { $c.ThisComputer += '.' + $own.DomainName.ToLower() } }
    } catch { }
    $c.ThisShort = ($c.ThisComputer -split '\.')[0]
    if ($problems.Count -gt 0) { throw ('the configuration cannot be used: ' + ($problems -join '; ')) }
    return $c
}

function Get-SenderFacts {
    # What the lines are made of, read from the event records: one set of facts for each record, in their order.
    # The work is done for a whole read in one call: a call for each event costs more than reading the event does.
    # The values an event carries come by name: <Data Name="x"> of EventData (one without a name is Data1, Data2 ...
    # by its place), and the innermost elements of UserData or of another part.  A name that comes twice gets its
    # count behind it.  The get_ form asks the XML object itself: by its plain name PowerShell would first hand back
    # a child element or an attribute that happens to be called LocalName, InnerText and so on.
    # The description (the event's text as Event Viewer shows it) is long and costs time to build: it is read only
    # when the configuration asks for it.  -Body is the form of the lines: the category (the name of the event's
    # task) is read for a Snare or CEF line, and the event's XML is kept for an XML line.
    param($Records, [bool]$Description, [string]$Body = '')
    $wantCategory = ($Body -eq 'snare' -or $Body -eq 'cef'); $keepXml = ($Body -eq 'xml')
    $list = New-Object System.Collections.Generic.List[object]
    $doc = $SenderXml
    $element = [System.Xml.XmlNodeType]::Element
    foreach ($record in $Records) {
        $level = 4; $v = $record.Level; if ($null -ne $v) { $level = [int]$v }
        $keywords = [long]0; $v = $record.Keywords; if ($null -ne $v) { $keywords = [long]$v }
        $levelName = 'Information'
        if (($keywords -band 0x10000000000000) -ne 0) { $levelName = 'Audit Failure' } elseif (($keywords -band 0x20000000000000) -ne 0) { $levelName = 'Audit Success' }
        elseif ($level -eq 1) { $levelName = 'Critical' } elseif ($level -eq 2) { $levelName = 'Error' } elseif ($level -eq 3) { $levelName = 'Warning' } elseif ($level -eq 5) { $levelName = 'Verbose' }
        $f = @{ EventID = [int]$record.Id; Channel = [string]$record.LogName; Provider = [string]$record.ProviderName; RecordId = [long]0; Level = $level; LevelName = $levelName
            Task = 0; Opcode = 0; Keywords = ('0x' + $keywords.ToString('x16')); Computer = [string]$record.MachineName; UserSid = ''; ProcessId = 0; Time = [datetime]::Now
            Data = $null; Description = ''; Category = ''; Xml = ''; Cut = $false }
        $v = $record.RecordId; if ($null -ne $v) { $f.RecordId = [long]$v }
        $v = $record.Task; if ($null -ne $v) { $f.Task = [int]$v }
        $v = $record.Opcode; if ($null -ne $v) { $f.Opcode = [int]$v }
        $v = $record.ProcessId; if ($null -ne $v) { $f.ProcessId = [int]$v }
        $v = $record.TimeCreated; if ($null -ne $v) { $f.Time = [datetime]$v }
        $v = $record.UserId; if ($v) { $f.UserSid = [string]$v.Value }
        $data = [ordered]@{}
        try {
            $xml = $record.ToXml()
            if ($keepXml) { $f.Xml = $xml }
            try { $doc.LoadXml($xml) }
            catch {
                # a character that XML 1.0 does not allow (an event can hold one): read again without that check
                $lenient = [System.Xml.XmlReader]::Create((New-Object System.IO.StringReader($xml)), $SenderLenient)
                try { $doc.Load($lenient) } finally { $lenient.Close() }
            }
            foreach ($part in $doc.get_DocumentElement().get_ChildNodes()) {
                $kind = $part.get_LocalName()
                if ($kind -eq 'System' -or $kind -eq 'RenderingInfo') { continue }
                if ($kind -eq 'EventData') {
                    $place = 0
                    foreach ($d in $part.get_ChildNodes()) {
                        if ($d.get_NodeType() -ne $element) { continue }
                        $place++
                        $name = $d.get_LocalName()
                        if ($name -eq 'Data') { $name = $d.GetAttribute('Name'); if (-not $name) { $name = 'Data' + $place } }
                        $key = $name; $n = 1
                        while ($data.Contains($key)) { $n++; $key = $name + $n }
                        $data[$key] = $d.get_InnerText()
                    }
                } else {
                    # every element of the part that holds no element of its own, in the order of the event
                    $leaves = $part.SelectNodes('.//*[not(*)]')
                    foreach ($leaf in $leaves) {
                        $name = $leaf.get_LocalName()
                        $key = $name; $n = 1
                        while ($data.Contains($key)) { $n++; $key = $name + $n }
                        $data[$key] = $leaf.get_InnerText()
                    }
                    if ($leaves.Count -eq 0) { $text = $part.get_InnerText(); if ($text) { $data[$kind] = $text } }
                }
            }
        } catch { $x = $_.Exception; while ($x.InnerException) { $x = $x.InnerException }; $data = [ordered]@{ Unreadable = $x.Message }; $f.Xml = '' }
        $f.Data = $data
        if ($Description) { try { $f.Description = [string]$record.FormatDescription() } catch { } }
        if ($wantCategory) { try { $f.Category = [string]$record.TaskDisplayName } catch { } }
        $list.Add($f)
    }
    return , $list
}

function Format-SenderLines {
    # Each set of facts as one line: the syslog header, then the event in the form the configuration names (Body).
    #   json      one JSON object
    #   keyvalue  name=value pairs
    #   snare     the line of a Snare agent: MSWinEventLog and fourteen values with a tab before each - criticality,
    #             log, record number, time, event id, provider, account, kind of account, kind of event, computer,
    #             category, data (empty), the description on one line, record number.  It has a header of its own,
    #             RFC 3164 with the day in two digits and no tag.  The account is the name Windows gives for the SID
    #             the event carries (Get-SenderAccountName), N/A for an event that carries none.
    #   xml       the event's XML as Windows renders it, a line break or a tab inside it as a character reference.
    #             With the description, a RenderingInfo element holds it, as an event that was forwarded with its
    #             text does.
    #   cef       ArcSight's Common Event Format: the header (Microsoft, Microsoft Windows, provider:event id, the
    #             category as the name, a severity of 1 to 9), rt, externalId (the event id), cat (the log), dvchost,
    #             dvcpid, outcome for an audit event, then Provider, RecordId, Level, Task, Opcode, Keywords, UserSid
    #             and every value of the event under its name: first letter in upper case, so that it is never a key
    #             of the CEF dictionary, and a count behind a name the line holds already.  An empty value is left
    #             out.  With an RFC 3164 header there is no tag: CEF: follows the computer.
    # The header is RFC 5424 (UTC time, the computer's full name, the provider as the application, the event id as
    # the message id) or RFC 3164 (local time without a year, the short name, the provider as the tag).  The computer
    # in the header is this computer by its full name; an event that names another computer (a forwarded one) keeps
    # that name.  The severity is the event's Windows level, and for an audit event whether it failed.
    # A line longer than -Limit is made shorter.  A JSON or name=value line is ASCII (a character is a byte); the
    # other forms keep a character outside ASCII as it is, and their size is their count of UTF-8 bytes.
    # -App: a line of the sender's own (the heartbeat).  It has the form of the others; as CEF it names the sender,
    # not Windows, as the product.
    param($Config, $Facts, [int]$Limit = 0, [bool]$Cut = $false, [string]$App = '', [string]$MessageId = '')
    $lines = New-Object System.Collections.Generic.List[string]
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $sb = $SenderBuilder
    $form = [string]$Config.Body
    $json = ($form -eq 'json'); $snare = ($form -eq 'snare'); $cef = ($form -eq 'cef'); $asXml = ($form -eq 'xml')
    $old = ($Config.Format -eq 'rfc3164')
    $facility = [int]$Config.Facility * 8
    $mine = [string]$Config.ThisComputer; $mineShort = [string]$Config.ThisShort
    $names = 'EventID', 'Channel', 'Provider', 'RecordId', 'Level', 'Task', 'Opcode', 'Keywords', 'Computer', 'UserSid', 'ProcessId', 'Time'
    $tab = [char]9
    $culture = [System.Globalization.CultureInfo]::CurrentCulture.Name
    foreach ($f in $Facts) {
        $sb.Length = 0
        $severity = 6; $levelName = [string]$f.LevelName; $level = $f.Level
        if ($levelName -eq 'Audit Failure') { $severity = 4 }
        elseif ($levelName -ne 'Audit Success') { if ($level -eq 1) { $severity = 2 } elseif ($level -eq 2) { $severity = 3 } elseif ($level -eq 3) { $severity = 4 } elseif ($level -eq 5) { $severity = 7 } }
        $eventComputer = [string]$f.Computer
        $computer = $eventComputer
        if ($mine) {
            $dot = $computer.IndexOf('.'); $short = $computer; if ($dot -gt 0) { $short = $computer.Substring(0, $dot) }
            if ($short -eq $mineShort) { $computer = $mine }
        }
        if ($SenderNotName.IsMatch($computer)) { $computer = $SenderNotName.Replace($computer, '_') }
        if (-not $computer) { $computer = '-' }
        $tag = $App; if (-not $tag) { $tag = [string]$f.Provider }
        if ($SenderNotName.IsMatch($tag)) { $tag = $SenderNotName.Replace($tag, '_') }
        if (-not $tag) { $tag = '-' }
        $time = $f.Time
        if ($snare) {
            # criticality on Snare's scale: 4 critical, 3 priority, 2 warning, 1 information, 0 clear
            $rank = 1; if ($severity -eq 4) { $rank = 2 } elseif ($severity -eq 3) { $rank = 3 } elseif ($severity -eq 2) { $rank = 4 } elseif ($severity -eq 7) { $rank = 0 }
            $kind = $levelName; if ($levelName -eq 'Audit Success') { $kind = 'Success Audit' } elseif ($levelName -eq 'Audit Failure') { $kind = 'Failure Audit' }
            $who = [string]$f.UserSid; if ($who) { $who = Get-SenderAccountName -Sid $who } else { $who = 'N/A' }
            $category = [string]$f.Category; if (-not $category) { $category = 'None' }
            $number = [string]$f.RecordId
            # the description; an event without one gives its values in its place
            $text = [string]$f.Description
            if (-not $text -and $f.Data) {
                $parts = foreach ($pair in $f.Data.GetEnumerator()) { [string]$pair.Key + '=' + [string]$pair.Value }
                $text = @($parts) -join '  '
            }
            if (-not $text) { $text = 'N/A' }
            if ($text.IndexOfAny($SenderBreaks) -ge 0) { $text = $text.Replace("`r", ' ').Replace("`n", ' ').Replace("`t", ' ') }
            [void]$sb.Append('<').Append([string]($facility + $severity)).Append('>').Append($time.ToString('MMM dd HH:mm:ss', $inv)).Append(' ').Append($computer).Append(' MSWinEventLog')
            foreach ($part in @([string]$rank, [string]$f.Channel, $number, $time.ToString('ddd MMM dd HH:mm:ss yyyy', $inv), [string]$f.EventID, [string]$f.Provider, $who, 'N/A', $kind, $eventComputer, $category, '')) {
                if ($part.IndexOfAny($SenderBreaks) -ge 0) { $part = $part.Replace("`r", ' ').Replace("`n", ' ').Replace("`t", ' ') }
                [void]$sb.Append($tab).Append($part)
            }
            [void]$sb.Append($tab)
            $head = $sb.ToString()
            $line = $head + $text + $tab + $number
            if ($Limit -gt 0 -and $SenderUtf8.GetByteCount($line) -gt $Limit) {
                # the description ends early and says, as a Snare agent does, how much of it is missing
                $all = $SenderUtf8.GetByteCount($text)
                $kept = Get-SenderCutText -Text $text -Bytes ($Limit - $SenderUtf8.GetByteCount($head) - $number.Length - 29)
                $line = $head + $kept + ('<truncated {0} bytes>' -f ($all - $SenderUtf8.GetByteCount($kept))) + $tab + $number
                $f.Cut = $true
            }
            $lines.Add($line)
            continue
        }
        if ($old) {
            $dot = $computer.IndexOf('.'); if ($dot -gt 0) { $computer = $computer.Substring(0, $dot) }
            if ($tag.Length -gt 32) { $tag = $tag.Substring(0, 32) }
            [void]$sb.Append('<').Append([string]($facility + $severity)).Append('>').Append($time.ToString('MMM', $inv)).Append(' ').Append(([string]$time.Day).PadLeft(2))
            [void]$sb.Append(' ').Append($time.ToString('HH:mm:ss', $inv)).Append(' ').Append($computer).Append(' ')
            if (-not $cef) { [void]$sb.Append($tag).Append(': ') }
        } else {
            if ($tag.Length -gt 48) { $tag = $tag.Substring(0, 48) }
            $procId = '-'; if ($f.ProcessId -gt 0) { $procId = [string]$f.ProcessId }
            $id = $MessageId; if (-not $id) { $id = [string]$f.EventID }
            [void]$sb.Append('<').Append([string]($facility + $severity)).Append('>1 ').Append($time.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.ffffffZ', $inv))
            [void]$sb.Append(' ').Append($computer).Append(' ').Append($tag).Append(' ').Append($procId).Append(' ').Append($id).Append(' - ')
        }
        if ($asXml) {
            $head = $sb.ToString()
            $raw = [string]$f.Xml
            if (-not $raw) { $raw = Get-SenderEventXml -Facts $f }
            $whole = $raw
            if ($f.Description -and $raw.EndsWith('</Event>')) {
                $whole = $raw.Substring(0, $raw.Length - 8) + "<RenderingInfo Culture='" + $culture + "'><Message>" + [System.Security.SecurityElement]::Escape([string]$f.Description) + '</Message></RenderingInfo></Event>'
            }
            if ($whole.IndexOfAny($SenderBreaks) -ge 0) { $whole = $whole.Replace("`r", '&#13;').Replace("`n", '&#10;').Replace("`t", '&#9;') }
            $line = $head + $whole
            if ($Limit -gt 0 -and $SenderUtf8.GetByteCount($line) -gt $Limit) {
                # without the description; and if that is still too long, with its longest values cut
                $f.Cut = $true
                $line = $head + (Get-SenderShortXml -Text $raw -Limit ($Limit - $head.Length))
            }
            $lines.Add($line)
            continue
        }
        if ($cef) {
            $eventId = [string]$f.EventID
            if ($App) {
                $id = $MessageId; if (-not $id) { $id = $eventId }
                [void]$sb.Append('CEF:0|Airgap WinRM Toolkit|').Append($tag).Append('|').Append([string]$SenderVersion).Append('|').Append($id).Append('|').Append($id).Append('|1|')
            } else {
                $provider = [string]$f.Provider
                $title = [string]$f.Category; if (-not $title) { $title = $provider }
                if ($SenderCefHead.IsMatch($title)) { $title = $SenderCefHead.Replace($title, $SenderCefHeadEscape) }
                $class = $provider; if ($SenderCefHead.IsMatch($class)) { $class = $SenderCefHead.Replace($class, $SenderCefHeadEscape) }
                $rank = 3; if ($severity -eq 4) { $rank = 5 } elseif ($severity -eq 3) { $rank = 7 } elseif ($severity -eq 2) { $rank = 9 } elseif ($severity -eq 7) { $rank = 1 }
                [void]$sb.Append('CEF:0|Microsoft|Microsoft Windows||').Append($class).Append(':').Append($eventId).Append('|').Append($title).Append('|').Append([string]$rank).Append('|')
            }
            [void]$sb.Append('rt=').Append([string][long][math]::Floor(($time.ToUniversalTime().Ticks - $SenderEpoch.Ticks) / 10000))
            if (-not $App) { [void]$sb.Append(' externalId=').Append($eventId) }
            $v = [string]$f.Channel
            if ($v -and -not $App) { if ($SenderCefUnsafe.IsMatch($v)) { $v = $SenderCefUnsafe.Replace($v, $SenderCefEscape) }; [void]$sb.Append(' cat=').Append($v) }
            $v = $eventComputer
            if ($v) { if ($SenderCefUnsafe.IsMatch($v)) { $v = $SenderCefUnsafe.Replace($v, $SenderCefEscape) }; [void]$sb.Append(' dvchost=').Append($v) }
            if ($f.ProcessId -gt 0) { [void]$sb.Append(' dvcpid=').Append([string]$f.ProcessId) }
            if (-not $App) {
                if ($levelName -eq 'Audit Success') { [void]$sb.Append(' outcome=success') } elseif ($levelName -eq 'Audit Failure') { [void]$sb.Append(' outcome=failure') }
                $v = [string]$f.Provider
                if ($v) { if ($SenderCefUnsafe.IsMatch($v)) { $v = $SenderCefUnsafe.Replace($v, $SenderCefEscape) }; [void]$sb.Append(' Provider=').Append($v) }
                [void]$sb.Append(' RecordId=').Append([string]$f.RecordId).Append(' Level=').Append($levelName).Append(' Task=').Append([string]$f.Task).Append(' Opcode=').Append([string]$f.Opcode).Append(' Keywords=').Append([string]$f.Keywords)
                if ($f.UserSid) { [void]$sb.Append(' UserSid=').Append([string]$f.UserSid) }
            }
            if ($Cut) { [void]$sb.Append(' Truncated=true') }
            if ($f.Data) {
                $seen = $SenderCefSeen; $seen.Clear()
                foreach ($pair in $f.Data.GetEnumerator()) {
                    $v = [string]$pair.Value
                    if ($v.Length -eq 0) { continue }
                    $k = [string]$pair.Key
                    if ($SenderCefNotKey.IsMatch($k)) { $k = $SenderCefNotKey.Replace($k, '_') }
                    if (-not $k) { $k = 'Data' }
                    if ([char]::IsLower($k, 0)) { $k = [string][char]::ToUpperInvariant($k[0]) + $k.Substring(1) }
                    $stem = $k; $n = 1
                    while ($SenderCefOwn.Contains($k) -or -not $seen.Add($k)) { $n++; $k = $stem + $n }
                    if ($SenderCefUnsafe.IsMatch($v)) { $v = $SenderCefUnsafe.Replace($v, $SenderCefEscape) }
                    [void]$sb.Append(' ').Append($k).Append('=').Append($v)
                }
            }
            if ($f.Description) {
                $v = [string]$f.Description
                if ($SenderCefUnsafe.IsMatch($v)) { $v = $SenderCefUnsafe.Replace($v, $SenderCefEscape) }
                [void]$sb.Append(' msg=').Append($v)
            }
            $line = $sb.ToString()
            if ($Limit -gt 0 -and $SenderUtf8.GetByteCount($line) -gt $Limit) { $line = Get-SenderShortLine -Config $Config -Facts $f -Limit $Limit -App $App -MessageId $MessageId }
            $lines.Add($line)
            continue
        }
        $stamp = $time.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ', $inv)
        $values = @([string]$f.EventID, [string]$f.Channel, [string]$f.Provider, [string]$f.RecordId, $levelName, [string]$f.Task, [string]$f.Opcode, [string]$f.Keywords, $eventComputer, [string]$f.UserSid, [string]$f.ProcessId, $stamp)
        if ($json) {
            # the numbers go in as they are; a text goes through the escape only when it holds something to escape
            for ($i = 0; $i -lt 12; $i++) {
                $v = $values[$i]
                if ($i -eq 0) { [void]$sb.Append('{"') } else { [void]$sb.Append(',"') }
                if ($i -eq 0 -or $i -eq 3 -or $i -eq 5 -or $i -eq 6 -or $i -eq 10) { [void]$sb.Append($names[$i]).Append('":').Append($v); continue }
                if ($SenderUnsafe.IsMatch($v)) { $v = $SenderUnsafe.Replace($v, $SenderEscape) }
                [void]$sb.Append($names[$i]).Append('":"').Append($v).Append('"')
            }
            if ($Cut) { [void]$sb.Append(',"Truncated":true') }
            [void]$sb.Append(',"Data":{')
            $first = $true
            if ($f.Data) {
                foreach ($pair in $f.Data.GetEnumerator()) {
                    $k = [string]$pair.Key; $v = [string]$pair.Value
                    if ($SenderUnsafe.IsMatch($k)) { $k = $SenderUnsafe.Replace($k, $SenderEscape) }
                    if ($SenderUnsafe.IsMatch($v)) { $v = $SenderUnsafe.Replace($v, $SenderEscape) }
                    if ($first) { $first = $false; [void]$sb.Append('"') } else { [void]$sb.Append(',"') }
                    [void]$sb.Append($k).Append('":"').Append($v).Append('"')
                }
            }
            [void]$sb.Append('}')
            if ($f.Description) {
                $v = [string]$f.Description
                if ($SenderUnsafe.IsMatch($v)) { $v = $SenderUnsafe.Replace($v, $SenderEscape) }
                [void]$sb.Append(',"Message":"').Append($v).Append('"')
            }
            [void]$sb.Append('}')
        } else {
            # name=value; a value that is empty, or holds a blank, a quote, an equals sign, a backslash or anything
            # outside the printable ASCII range, stands in quotes and is escaped as a JSON text is
            for ($i = 0; $i -lt 12; $i++) {
                $v = $values[$i]
                if ($v.Length -eq 0 -or $SenderQuoted.IsMatch($v)) { if ($SenderUnsafe.IsMatch($v)) { $v = $SenderUnsafe.Replace($v, $SenderEscape) }; $v = '"' + $v + '"' }
                if ($i -gt 0) { [void]$sb.Append(' ') }
                [void]$sb.Append($names[$i]).Append('=').Append($v)
            }
            if ($Cut) { [void]$sb.Append(' Truncated=true') }
            if ($f.Data) {
                foreach ($pair in $f.Data.GetEnumerator()) {
                    $k = [string]$pair.Key; $v = [string]$pair.Value
                    if ($SenderNotKey.IsMatch($k)) { $k = $SenderNotKey.Replace($k, '_') }
                    if ($v.Length -eq 0 -or $SenderQuoted.IsMatch($v)) { if ($SenderUnsafe.IsMatch($v)) { $v = $SenderUnsafe.Replace($v, $SenderEscape) }; $v = '"' + $v + '"' }
                    [void]$sb.Append(' ').Append($k).Append('=').Append($v)
                }
            }
            if ($f.Description) {
                $v = [string]$f.Description
                if ($SenderUnsafe.IsMatch($v)) { $v = $SenderUnsafe.Replace($v, $SenderEscape) }
                [void]$sb.Append(' Message="').Append($v).Append('"')
            }
        }
        $line = $sb.ToString()
        if ($Limit -gt 0 -and $line.Length -gt $Limit) { $line = Get-SenderShortLine -Config $Config -Facts $f -Limit $Limit -App $App -MessageId $MessageId }
        $lines.Add($line)
    }
    return , $lines
}

function Get-SenderAccountName {
    # The account a SID stands for as Windows names it (DOMAIN\name), for the account of a Snare line; the SID itself
    # where Windows knows no account for it.  Windows is asked once for each SID, and for the SID of a domain account
    # it asks a domain controller.  The answers are kept for an hour, so an account that was renamed, or one that was
    # not known, is asked again then.  An answer that took more than two seconds stops the asking for a minute: the
    # SIDs of that minute are written as they are, and one that got no name in that time is asked again afterwards.
    param([string]$Sid)
    $now = [datetime]::UtcNow
    if ($now -gt $SenderNames.ClearAt -or $SenderNames.Known.Count -gt 5000) { $SenderNames.Known.Clear(); $SenderNames.ClearAt = $now.AddHours(1) }
    $name = $SenderNames.Known[$Sid]
    if ($null -ne $name) { return $name }
    if ($now -lt $SenderNames.HoldUntil) { return $Sid }
    $clock = [System.Diagnostics.Stopwatch]::StartNew()
    $found = ''
    try { $found = [string](New-Object System.Security.Principal.SecurityIdentifier($Sid)).Translate([System.Security.Principal.NTAccount]).Value } catch { }
    $slow = ($clock.ElapsedMilliseconds -gt 2000)
    if ($slow) { $SenderNames.HoldUntil = [datetime]::UtcNow.AddMinutes(1) }
    if (-not $found) { if (-not $slow) { $SenderNames.Known[$Sid] = $Sid }; return $Sid }
    if ($found.IndexOfAny($SenderBreaks) -ge 0) { $found = $found.Replace("`r", ' ').Replace("`n", ' ').Replace("`t", ' ') }
    $SenderNames.Known[$Sid] = $found
    return $found
}

function Get-SenderShortLine {
    # A JSON, name=value or CEF line that is too long loses its description first; then its longest values are cut in
    # half, with "Truncated" set, until it fits.  The facts are marked as cut.  A line that still does not fit ends
    # at the limit.
    param($Config, $Facts, [int]$Limit, [string]$App = '', [string]$MessageId = '')
    $Facts.Cut = $true
    $work = @{}; foreach ($k in @($Facts.Keys)) { $work[$k] = $Facts[$k] }
    $work.Description = ''
    $data = [ordered]@{}
    if ($Facts.Data) { foreach ($pair in $Facts.Data.GetEnumerator()) { $data[[string]$pair.Key] = [string]$pair.Value } }
    $work.Data = $data
    $line = ''
    for ($round = 0; $round -lt 24; $round++) {
        $line = (Format-SenderLines -Config $Config -Facts @($work) -Cut $true -App $App -MessageId $MessageId)[0]
        if ($SenderUtf8.GetByteCount($line) -le $Limit) { return $line }
        $longest = $null; $size = 16
        foreach ($k in @($data.Keys)) { if ($data[$k].Length -gt $size) { $size = $data[$k].Length; $longest = $k } }
        if ($null -eq $longest) { break }
        $data[$longest] = $data[$longest].Substring(0, [int]($size / 2)) + '...'
    }
    return (Get-SenderCutText -Text $line -Bytes $Limit)
}

function Get-SenderCutText {
    # The start of a text, as much of it as fits in so many UTF-8 bytes.
    param([string]$Text, [int]$Bytes)
    if ($Bytes -le 0) { return '' }
    if ($Text.Length -gt $Bytes) { $Text = $Text.Substring(0, $Bytes) }
    while ($Text.Length -gt 0) {
        $over = $SenderUtf8.GetByteCount($Text) - $Bytes
        if ($over -le 0) { break }
        $Text = $Text.Substring(0, $Text.Length - [math]::Max(1, [int][math]::Floor($over / 3)))
    }
    return $Text
}

function Get-SenderEventXml {
    # An event as XML in the layout of Windows, made from its facts: for a line of the sender's own, and for an event
    # whose own XML could not be read.
    param($Facts)
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $t = New-Object System.Text.StringBuilder 512
    [void]$t.Append("<Event xmlns='http://schemas.microsoft.com/win/2004/08/events/event'><System><Provider Name='").Append([System.Security.SecurityElement]::Escape([string]$Facts.Provider)).Append("'/>")
    [void]$t.Append('<EventID>').Append([string]$Facts.EventID).Append('</EventID><Level>').Append([string]$Facts.Level).Append('</Level><Task>').Append([string]$Facts.Task).Append('</Task><Opcode>').Append([string]$Facts.Opcode).Append('</Opcode>')
    [void]$t.Append('<Keywords>').Append([string]$Facts.Keywords).Append("</Keywords><TimeCreated SystemTime='").Append(([datetime]$Facts.Time).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ', $inv)).Append("'/>")
    [void]$t.Append('<EventRecordID>').Append([string]$Facts.RecordId).Append("</EventRecordID><Execution ProcessID='").Append([string]$Facts.ProcessId).Append("'/>")
    [void]$t.Append('<Channel>').Append([System.Security.SecurityElement]::Escape([string]$Facts.Channel)).Append('</Channel><Computer>').Append([System.Security.SecurityElement]::Escape([string]$Facts.Computer)).Append('</Computer>')
    if ($Facts.UserSid) { [void]$t.Append("<Security UserID='").Append([System.Security.SecurityElement]::Escape([string]$Facts.UserSid)).Append("'/>") } else { [void]$t.Append('<Security/>') }
    [void]$t.Append('</System><EventData>')
    if ($Facts.Data) {
        foreach ($pair in $Facts.Data.GetEnumerator()) {
            [void]$t.Append("<Data Name='").Append([System.Security.SecurityElement]::Escape([string]$pair.Key)).Append("'>").Append([System.Security.SecurityElement]::Escape([string]$pair.Value)).Append('</Data>')
        }
    }
    [void]$t.Append('</EventData></Event>')
    return $t.ToString()
}

function Get-SenderShortXml {
    # An event's XML as one line of at most -Limit bytes: as it is when that fits; else its longest value is cut by
    # what the line is too long, then the next longest, each ending in "...[truncated]", until it does.  An event
    # that is too long with every value short loses its last values, and a comment in their place says how many:
    # the line still reads as XML.  What the System part holds (the log, the computer, the time) is never cut, and
    # the attributes keep the single quotes Windows writes them with.  XML that cannot be read, or whose System
    # part alone is too long, ends at the limit.
    param([string]$Text, [int]$Limit)
    $flat = {
        param([string]$Plain)
        if ($Plain.IndexOfAny($SenderBreaks) -ge 0) { $Plain = $Plain.Replace("`r", '&#13;').Replace("`n", '&#10;').Replace("`t", '&#9;') }
        $Plain
    }
    $line = & $flat $Text
    $over = $SenderUtf8.GetByteCount($line) - $Limit
    if ($over -le 0) { return $line }
    $mark = '...[truncated]'
    try {
        $doc = New-Object System.Xml.XmlDocument
        $doc.PreserveWhitespace = $true
        try { $doc.LoadXml($Text) }
        catch {
            $lenient = [System.Xml.XmlReader]::Create((New-Object System.IO.StringReader($Text)), $SenderLenient)
            try { $doc.Load($lenient) } finally { $lenient.Close() }
        }
        $write = {
            # the document on one line, its attributes in single quotes
            $out = New-Object System.IO.StringWriter
            $writer = New-Object System.Xml.XmlTextWriter($out)
            $writer.QuoteChar = [char]39
            $doc.WriteTo($writer); $writer.Flush()
            & $flat $out.ToString()
        }
        for ($round = 0; $round -lt 64; $round++) {
            # the value that is longer than eight characters and the mark by the most
            $longest = $null; $size = 8 + $mark.Length
            foreach ($node in $doc.SelectNodes("/*/*[local-name()!='System']//text()")) { $n = ([string]$node.get_Value()).Length; if ($n -gt $size) { $size = $n; $longest = $node } }
            if ($null -eq $longest) { break }
            $v = [string]$longest.get_Value()
            if ($v.EndsWith($mark)) { $v = $v.Substring(0, $v.Length - $mark.Length) }
            $longest.set_Value($v.Substring(0, [math]::Max(8, $v.Length - $over - $mark.Length)) + $mark)
            $line = & $write
            $over = $SenderUtf8.GetByteCount($line) - $Limit
            if ($over -le 0) { return $line }
        }
        # the last values go, from the end, by what the line is too long; the comment takes the place of the first
        $leaves = @($doc.SelectNodes("/*/*[local-name()!='System']//*[not(*)]"))
        $note = $doc.CreateComment('')
        $gone = 0; $at = $leaves.Count - 1
        while ($at -ge 0) {
            $room = $over; if ($gone -eq 0) { $room += 48 }
            while ($at -ge 0 -and $room -gt 0) {
                $node = $leaves[$at]; $at--
                $size = $SenderUtf8.GetByteCount($node.OuterXml); if ($node.NamespaceURI) { $size -= 9 + $node.NamespaceURI.Length }
                if ($gone -eq 0) { [void]$node.ParentNode.ReplaceChild($note, $node) } else { [void]$node.ParentNode.RemoveChild($node) }
                $gone++; $room -= [math]::Max(1, $size)
            }
            $note.Value = 'truncated: {0} values left out' -f $gone
            $line = & $write
            $over = $SenderUtf8.GetByteCount($line) - $Limit
            if ($over -le 0) { return $line }
        }
    } catch { }
    return (Get-SenderCutText -Text $line -Bytes $Limit)
}

function Write-SenderLog {
    # One line into the sender's own log beside its configuration (1 MB, then the file becomes .old).  Without a
    # folder - a mode that writes nothing to disk - the line is dropped.
    param([string]$Folder, [string]$Text, [string]$Level = 'INFO')
    if (-not $Folder) { return }
    try {
        $path = Join-Path $Folder 'sender.log'
        if ((Test-Path -LiteralPath $path) -and (Get-Item -LiteralPath $path).Length -gt 1MB) { Move-Item -LiteralPath $path -Destination ($path + '.old') -Force }
        Add-Content -LiteralPath $path -Value ('{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Text) -Encoding UTF8
    } catch { }
}

function Close-SenderStream {
    param($Link)
    foreach ($name in 'Stream', 'Client') { if ($Link[$name]) { try { $Link[$name].Close() } catch { }; $Link[$name] = $null } }
}

function Test-SenderStreamOpen {
    # A syslog server sends nothing back: a connection that can be read from and holds no data has been closed by it.
    param($Link)
    if (-not $Link.Client -or -not $Link.Stream) { return $false }
    try {
        $socket = $Link.Client.Client
        if (-not $socket.Connected) { return $false }
        if ($socket.Poll(0, [System.Net.Sockets.SelectMode]::SelectRead) -and $socket.Available -eq 0) { return $false }
        return $true
    } catch { return $false }
}

function Open-SenderTcp {
    # One connection to the syslog server: TCP, and for tls the TLS 1.2 handshake on it.  Returns the client, the
    # stream to write to and, for tls, what the server's certificate was; throws with the reason when it does not
    # get through.
    param($Config, [int]$TimeoutMs = 5000)
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $wait = $client.BeginConnect([string]$Config.Server, [int]$Config.Port, $null, $null)
        if (-not $wait.AsyncWaitHandle.WaitOne($TimeoutMs)) { throw ('no answer from {0} port {1} within {2} s' -f $Config.Server, $Config.Port, [int]($TimeoutMs / 1000)) }
        $client.EndConnect($wait)
        $client.SendTimeout = 15000
        $client.Client.SetSocketOption([System.Net.Sockets.SocketOptionLevel]::Socket, [System.Net.Sockets.SocketOptionName]::KeepAlive, $true)
        $stream = $client.GetStream()
        $seen = @{ Subject = ''; NotAfter = $null; Sha256 = ''; Errors = '' }
        if ($Config.Protocol -eq 'tls') {
            $pin = [string]$Config.TlsPin
            $check = {
                param($from, $certificate, $chain, $policy)
                $seen.Errors = [string]$policy
                if ($certificate) {
                    $cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 $certificate
                    $seen.Subject = $cert.Subject; $seen.NotAfter = $cert.NotAfter
                    $sha = [System.Security.Cryptography.SHA256]::Create()
                    try { $seen.Sha256 = ([System.BitConverter]::ToString($sha.ComputeHash($cert.RawData)) -replace '-', '') } finally { $sha.Dispose() }
                }
                if ($pin) { return ($seen.Sha256 -eq $pin) }
                return ($policy -eq [System.Net.Security.SslPolicyErrors]::None)
            }.GetNewClosure()
            $ssl = New-Object System.Net.Security.SslStream($stream, $false, [System.Net.Security.RemoteCertificateValidationCallback]$check)
            try { $ssl.AuthenticateAsClient([string]$Config.TlsName, $null, [System.Security.Authentication.SslProtocols]::Tls12, $false) }
            catch {
                $x = $_.Exception; while ($x.InnerException) { $x = $x.InnerException }
                $why = $x.Message
                if ($seen.Sha256 -and $pin -and $seen.Sha256 -ne $pin) { $why = 'the server''s certificate is not the one of TlsPin (it is ' + $seen.Sha256 + ')' }
                elseif ($seen.Errors -and $seen.Errors -ne 'None') { $why = 'the server''s certificate is not accepted for ' + $Config.TlsName + ' (' + $seen.Errors + ')' }
                throw ('TLS with {0} port {1}: {2}' -f $Config.Server, $Config.Port, $why)
            }
            $stream = $ssl
        }
        return @{ Client = $client; Stream = $stream; Certificate = $seen }
    } catch {
        try { $client.Close() } catch { }
        $x = $_.Exception; while ($x.InnerException) { $x = $x.InnerException }
        throw $x.Message
    }
}

function Open-SenderLink {
    # Makes sure there is a way to send.  udp: a socket.  tcp and tls: the open connection, or a new one - a failed
    # try is followed by the next after 5, 10, 15 ... 60 seconds.  With UdpFallback, three failed tries in a row
    # switch to UDP, and the tries go on once a minute until one gets through.  Returns $false while nothing can be
    # sent.
    param($Config, $Link, [string]$Folder = '')
    $now = Get-Date
    $needUdp = ($Config.Protocol -eq 'udp' -or $Link.Fallback)
    if ($Config.Protocol -ne 'udp') {
        if (Test-SenderStreamOpen -Link $Link) { return $true }
        if ($Link.Stream) { Close-SenderStream -Link $Link; Write-SenderLog -Folder $Folder -Text ('the connection to {0} port {1} has closed' -f $Config.Server, $Config.Port) -Level 'WARN' }
        if ($now -ge $Link.NextTry) {
            try {
                $made = Open-SenderTcp -Config $Config
                $Link.Client = $made.Client; $Link.Stream = $made.Stream; $Link.Kind = $Config.Protocol; $Link.Fails = 0; $Link.Error = ''; $Link.Since = $now
                Write-SenderLog -Folder $Folder -Text ('connected to {0} port {1} ({2}){3}' -f $Config.Server, $Config.Port, $Config.Protocol, $(if ($Link.Fallback) { ' - back from UDP' } else { '' }))
                $Link.Fallback = $false
                return $true
            } catch {
                $Link.Fails++; $Link.Error = $_.Exception.Message; $Link.ErrorAt = $now
                $Link.NextTry = $now.AddSeconds([math]::Min(60, 5 * $Link.Fails))
                if ($Link.Fails -le 3 -or ($Link.Fails % 30) -eq 0) { Write-SenderLog -Folder $Folder -Text ('not connected (try {0}): {1}' -f $Link.Fails, $Link.Error) -Level 'WARN' }
                if ($Config.UdpFallback -and $Link.Fails -ge 3 -and -not $Link.Fallback) {
                    $Link.Fallback = $true; $Link.Since = $now; $needUdp = $true
                    Write-SenderLog -Folder $Folder -Text ('three tries failed: sending by UDP to port {0} until {1} answers again' -f $Config.UdpPort, $Config.Protocol) -Level 'WARN'
                }
            }
        }
        if (-not $Link.Fallback) { return $false }
    }
    if ($needUdp) {
        # the name is looked up when the socket is made: a new one every ten minutes follows a changed address
        if ($Link.Udp -and $Link.UdpMade -lt $now.AddMinutes(-10)) { try { $Link.Udp.Close() } catch { }; $Link.Udp = $null }
        if (-not $Link.Udp) {
            try {
                $udp = New-Object System.Net.Sockets.UdpClient
                $udp.Connect([string]$Config.Server, [int]$(if ($Config.Protocol -eq 'udp') { $Config.Port } else { $Config.UdpPort }))
                $Link.Udp = $udp; $Link.UdpMade = $now
                if ($Config.Protocol -eq 'udp' -and -not $Link.Since) { $Link.Since = $now }
            } catch { $Link.Error = $_.Exception.Message; $Link.ErrorAt = $now; return $false }
        }
        $Link.Kind = 'udp'
        return $true
    }
    return $false
}

function New-SenderLink {
    return @{ Kind = ''; Client = $null; Stream = $null; Udp = $null; UdpMade = [datetime]::MinValue; Fails = 0; Fallback = $false; NextTry = [datetime]::MinValue; Since = $null; Error = ''; ErrorAt = $null }
}

function Send-SenderLines {
    # Hands the lines to the network in one write, as UTF-8.  $true = all of them were written (TCP, TLS) or sent
    # (UDP); $false = none counts as sent, and the caller keeps its place in the log.
    param($Config, $Link, [string[]]$Lines)
    if (@($Lines).Count -eq 0) { return $true }
    $wire = $SenderUtf8
    try {
        if ($Link.Kind -eq 'udp') {
            foreach ($line in $Lines) { $bytes = $wire.GetBytes($line); [void]$Link.Udp.Send($bytes, $bytes.Length) }
            return $true
        }
        $buffer = New-Object System.IO.MemoryStream
        foreach ($line in $Lines) {
            $bytes = $wire.GetBytes($line)
            if ($Config.Framing -eq 'octet') { $lead = $wire.GetBytes(([string]$bytes.Length) + ' '); $buffer.Write($lead, 0, $lead.Length); $buffer.Write($bytes, 0, $bytes.Length) }
            else { $buffer.Write($bytes, 0, $bytes.Length); $buffer.WriteByte(10) }
        }
        $all = $buffer.ToArray()
        $Link.Stream.Write($all, 0, $all.Length)
        $Link.Stream.Flush()
        return $true
    } catch {
        $Link.Error = $_.Exception.Message; if ($_.Exception.InnerException) { $Link.Error = $_.Exception.InnerException.Message }
        $Link.ErrorAt = Get-Date
        if ($Link.Kind -eq 'udp') { try { $Link.Udp.Close() } catch { }; $Link.Udp = $null } else { Close-SenderStream -Link $Link }
        return $false
    }
}

function Get-SenderNewest {
    # The newest record of a log, whatever it is: its number and a bookmark of it.  $null for an empty log.
    param([string]$LogName)
    $query = New-Object System.Diagnostics.Eventing.Reader.EventLogQuery($LogName, [System.Diagnostics.Eventing.Reader.PathType]::LogName, '*')
    $query.ReverseDirection = $true
    $reader = New-Object System.Diagnostics.Eventing.Reader.EventLogReader($query)
    try {
        $record = $reader.ReadEvent()
        if (-not $record) { return $null }
        try { return @{ Id = [long]$record.RecordId; Bookmark = $record.Bookmark } } finally { $record.Dispose() }
    } finally { $reader.Dispose() }
}

function Find-SenderPlace {
    # After a start: the bookmark of the record the state names (the last one dealt with).  When that record has left
    # the log, the records between it and the oldest one still there are counted as a gap, and reading starts at the
    # oldest.
    param($Entry)
    $Entry.Bookmark = $null
    if ($Entry.LastId -le 0) { return }
    $info = [System.Diagnostics.Eventing.Reader.EventLogSession]::GlobalSession.GetLogInformation($Entry.Name, [System.Diagnostics.Eventing.Reader.PathType]::LogName)
    if ($null -ne $info.OldestRecordNumber -and [long]$info.OldestRecordNumber -gt $Entry.LastId) {
        # that record is no longer there (looking for it would mean going through the whole log): read from the oldest
        $lost = [long]$info.OldestRecordNumber - $Entry.LastId - 1
        if ($lost -gt 0) { $Entry.GapRecords += $lost; $Entry.GapAt = Get-Date; $Entry.Note = ('{0} record(s) left the log before they were read' -f $lost) }
        return
    }
    $query = New-Object System.Diagnostics.Eventing.Reader.EventLogQuery($Entry.Name, [System.Diagnostics.Eventing.Reader.PathType]::LogName, ('*[System[(EventRecordID <= {0})]]' -f $Entry.LastId))
    $query.ReverseDirection = $true
    $reader = New-Object System.Diagnostics.Eventing.Reader.EventLogReader($query)
    try {
        $record = $reader.ReadEvent([timespan]::FromSeconds(60))
        if ($record) { try { $Entry.Bookmark = $record.Bookmark } finally { $record.Dispose() } }
    } finally { $reader.Dispose() }
}

function Read-SenderLog {
    # One read of a log: the records after the entry's place that its query lets through, at most -Max of them.
    # The newest record of the log is looked at first.  When the read reached the end of the log (Drained), the place
    # can move to that newest record even though the query let nothing through - the next read then starts there and
    # does not go over the same records again.
    param($Entry, [int]$Max)
    $out = @{ Records = (New-Object System.Collections.Generic.List[object]); Drained = $true; TopId = [long]-1; TopBookmark = $null }
    $top = Get-SenderNewest -LogName $Entry.Name
    if (-not $top) { return $out }
    $out.TopId = $top.Id; $out.TopBookmark = $top.Bookmark
    if ($Entry.LastId -eq $top.Id) { return $out }
    if ($Entry.LastId -gt $top.Id) {
        # the newest record is older than the last one dealt with: the log has been replaced, its numbers start again
        $Entry.LastId = [long]0; $Entry.Bookmark = $null; $Entry.Placed = $true; $Entry.Note = 'the log was replaced: read from its start'
    }
    if (-not $Entry.Placed) { Find-SenderPlace -Entry $Entry; $Entry.Placed = $true }
    $query = New-Object System.Diagnostics.Eventing.Reader.EventLogQuery($Entry.Name, [System.Diagnostics.Eventing.Reader.PathType]::LogName, $Entry.Query)
    if ($Entry.Bookmark) { $reader = New-Object System.Diagnostics.Eventing.Reader.EventLogReader($query, $Entry.Bookmark) }
    else { $reader = New-Object System.Diagnostics.Eventing.Reader.EventLogReader($query) }
    try {
        while ($true) {
            $record = $reader.ReadEvent([timespan]::FromSeconds(30))
            if (-not $record) { break }
            $out.Records.Add($record)
            if ($out.Records.Count -ge $Max) { $out.Drained = $false; break }
        }
    } finally { $reader.Dispose() }
    return $out
}

function Get-SenderState {
    # The positions a run before this one left: per log the number of the last record dealt with.
    param([string]$Path)
    $known = @{}
    if ($Path -and (Test-Path -LiteralPath $Path)) {
        try {
            $old = ConvertFrom-Json -InputObject ([System.IO.File]::ReadAllText($Path))
            foreach ($l in @($old.Logs)) { if ($l -and $l.Name) { $known[[string]$l.Name] = @{ LastId = [long]$l.LastId; GapRecords = [long]$l.GapRecords; Sent = [long]$l.Sent; Skipped = [long]$l.Skipped } } }
        } catch { }
    }
    return $known
}

function Save-SenderState {
    # state.json: what the toolkit's Check reads, and where the next start takes its positions from.  Written beside
    # the file and moved over it, so a reader never finds half a file.
    param([string]$Path, $Run)
    if (-not $Path) { return }
    $link = $Run.Link; $config = $Run.Config
    $transport = 'not connected'
    if ($link.Kind -eq 'udp' -and $link.Fallback) { $transport = 'udp (fallback)' } elseif ($link.Kind -eq 'udp' -and $link.Udp) { $transport = 'udp' } elseif ($link.Stream) { $transport = $link.Kind }
    $stamp = { param($when) if ($when) { ([datetime]$when).ToString('yyyy-MM-dd HH:mm:ss') } else { '' } }
    $logs = @()
    foreach ($e in $Run.Entries) {
        $logs += [ordered]@{ Name = $e.Name; State = $e.State; LastId = $e.LastId; Sent = $e.Sent; Skipped = $e.Skipped; GapRecords = $e.GapRecords; GapAt = (& $stamp $e.GapAt)
            LastEventAt = (& $stamp $e.LastEventAt); Behind = [bool]$e.Behind; Note = [string]$e.Note }
    }
    $state = [ordered]@{ Version = $Run.Version; Computer = $Run.Computer; ProcessId = $PID; Started = (& $stamp $Run.Started); Updated = (& $stamp (Get-Date))
        Server = ('{0}:{1}' -f $config.Server, $config.Port); Protocol = $config.Protocol; Transport = $transport; Since = (& $stamp $link.Since)
        LastSentAt = (& $stamp $Run.LastSentAt); Sent = $Run.Sent; Skipped = $Run.Skipped; Truncated = $Run.Truncated; Heartbeats = $Run.Heartbeats
        LastError = [string]$link.Error; LastErrorAt = (& $stamp $link.ErrorAt); Logs = $logs }
    $text = ConvertTo-Json -InputObject $state -Depth 5
    $temp = $Path + '.new'
    [System.IO.File]::WriteAllText($temp, $text, (New-Object System.Text.UTF8Encoding($false)))
    if (Test-Path -LiteralPath $Path) { [System.IO.File]::Replace($temp, $Path, [NullString]::Value) } else { [System.IO.File]::Move($temp, $Path) }
}

function Set-SenderLogProblem {
    # A log that is not on this server, or that the Event Log service will not read: the log's state says which, one
    # line goes to sender.log, and the log is tried again an hour later.
    param($Run, $Entry, $Problem, [datetime]$Now)
    $x = $Problem.Exception; if ($x.InnerException) { $x = $x.InnerException }
    $Entry.State = $(if ($x -is [System.Diagnostics.Eventing.Reader.EventLogNotFoundException]) { 'not on this server' } else { 'not read: ' + $x.Message })
    if (-not $Entry.RetryAt) { Write-SenderLog -Folder $Run.Folder -Text ('{0}: {1}' -f $Entry.Name, $Entry.State) -Level 'WARN' }
    $Entry.RetryAt = $Now.AddHours(1)
}

function Set-SenderFirstPlace {
    # A log that was never read on this server gets its place - its newest record - whether the syslog server answers
    # or not: what is written from then on waits in the log until it can be sent.  With BackfillHours the place is
    # the start of the log, and the first read sets it (Invoke-SenderPass).
    param($Run, [datetime]$Now)
    if ([int]$Run.Config.BackfillHours -gt 0) { return }
    foreach ($e in $Run.Entries) {
        if ($e.LastId -ge 0) { continue }
        if ($e.RetryAt -and $Now -lt $e.RetryAt) { continue }
        try {
            $top = Get-SenderNewest -LogName $e.Name
            if ($top) { $e.LastId = $top.Id; $e.Bookmark = $top.Bookmark } else { $e.LastId = [long]0 }
            $e.Placed = $true; $e.State = 'reading'; $e.RetryAt = $null; $Run.Changed = $true
        } catch { Set-SenderLogProblem -Run $Run -Entry $e -Problem $_ -Now $Now }
    }
}

function Invoke-SenderPass {
    # One pass over the logs.  Each log is read from its place; what its query lets through is turned into lines and
    # handed to the network, at most MaxPerSecond a second; only then does the log's place move.  A log that is not on
    # this server, or whose query the Event Log service refuses, is noted and tried again an hour later.
    # When a write fails part of the way through a read, the place moves past the lines written before the last write
    # that went through.  The lines of that last write go again with the rest: a break shows at a later write only,
    # and they are the ones that may not have arrived.
    param($Run)
    $config = $Run.Config; $link = $Run.Link
    $now = Get-Date
    Set-SenderFirstPlace -Run $Run -Now $now
    if (-not (Open-SenderLink -Config $config -Link $link -Folder $Run.Folder)) { return }
    $limit = [int]$config.MaxBytes; if ($link.Kind -eq 'udp') { $limit = [int]$config.UdpMaxBytes }
    $budget = [math]::Max(100, [int]$config.MaxPerSecond * [int]$config.PollSeconds)
    foreach ($e in $Run.Entries) {
        if ($budget -le 0) { $e.Behind = $true; continue }
        if ($e.RetryAt -and $now -lt $e.RetryAt) { continue }
        $read = $null
        try {
            if ($e.LastId -lt 0) {
                # still without a place (Set-SenderFirstPlace): with BackfillHours the first read starts the log
                if ([int]$config.BackfillHours -le 0) { continue }
                $e.LastId = [long]0; $e.Placed = $true; $e.FirstPass = $true
            }
            $read = Read-SenderLog -Entry $e -Max ([math]::Min($budget, 2000))
            $e.State = 'reading'; $e.RetryAt = $null
        } catch { Set-SenderLogProblem -Run $Run -Entry $e -Problem $_ -Now $now; continue }
        try {
            $hours = [int]$config.CatchUpHours; if ($e.FirstPass) { $hours = [int]$config.BackfillHours }
            $cutoff = [datetime]::MinValue; if ($hours -gt 0) { $cutoff = $now.AddHours(-$hours) }
            $keep = New-Object System.Collections.Generic.List[object]
            $old = New-Object System.Collections.Generic.List[long]
            $skipped = 0; $cut = 0; $lastTime = $null
            foreach ($record in $read.Records) {
                $when = $record.TimeCreated
                if ($null -ne $when -and [datetime]$when -lt $cutoff) { $skipped++; $old.Add([long]$record.RecordId) } else { $keep.Add($record) }
            }
            $facts = Get-SenderFacts -Records $keep -Description ([bool]$config.Description) -Body ([string]$config.Body)
            $lines = Format-SenderLines -Config $config -Facts $facts -Limit $limit
            foreach ($f in $facts) { if ($f.Cut) { $cut++ } }
            if ($facts.Count -gt 0) { $lastTime = $facts[$facts.Count - 1].Time }
            $sentAll = $true; $written = 0; $step = [int]$config.MaxPerSecond
            for ($at = 0; $at -lt $lines.Count -and $sentAll; $at += $step) {
                $clock = [System.Diagnostics.Stopwatch]::StartNew()
                $count = [math]::Min($step, $lines.Count - $at)
                $sentAll = Send-SenderLines -Config $config -Link $link -Lines $lines.GetRange($at, $count).ToArray()
                if ($sentAll) { $written = $at + $count }
                if ($sentAll -and $written -lt $lines.Count) { $rest = 1000 - [int]$clock.ElapsedMilliseconds; if ($rest -gt 0) { Start-Sleep -Milliseconds $rest } }
            }
            if (-not $sentAll) {
                # the lines in front of the last write that went through count as sent, and the place moves past them
                $done = [math]::Max(0, $written - $step)
                if ($done -gt 0) {
                    $last = $keep[$done - 1]; $e.LastId = [long]$last.RecordId; $e.Bookmark = $last.Bookmark
                    $passed = 0; foreach ($id in $old) { if ($id -le $e.LastId) { $passed++ } }
                    for ($i = 0; $i -lt $done; $i++) { if ($facts[$i].Cut) { $Run.Truncated++ } }
                    $e.Sent += $done; $e.Skipped += $passed; $Run.Sent += $done; $Run.Skipped += $passed
                    $e.LastEventAt = $facts[$done - 1].Time; $Run.LastSentAt = Get-Date; $Run.Changed = $true
                }
                Write-SenderLog -Folder $Run.Folder -Text ('{0}: {1} line(s) not sent ({2}) - they stay in the log and go out with the next connection' -f $e.Name, ($lines.Count - $done), $link.Error) -Level 'WARN'
                $e.Behind = $true
                return
            }
            if ($read.Records.Count -gt 0) { $last = $read.Records[$read.Records.Count - 1]; $e.LastId = [long]$last.RecordId; $e.Bookmark = $last.Bookmark }
            if ($read.Drained -and $read.TopId -gt $e.LastId) { $e.LastId = $read.TopId; $e.Bookmark = $read.TopBookmark }
            if ($read.Drained) { $e.FirstPass = $false }
            $e.Behind = (-not $read.Drained)
            $e.Sent += $lines.Count; $e.Skipped += $skipped
            $Run.Sent += $lines.Count; $Run.Skipped += $skipped; $Run.Truncated += $cut
            if ($lines.Count -gt 0) { $e.LastEventAt = $lastTime; $Run.LastSentAt = Get-Date; $Run.Changed = $true }
            if ($skipped -gt 0) { $Run.Changed = $true }
            $budget -= $read.Records.Count
        } finally { foreach ($record in $read.Records) { try { $record.Dispose() } catch { } } }
    }
}

function Send-SenderHeartbeat {
    # A line of the sender's own, every HeartbeatMinutes: a syslog server that hears nothing from a server for longer
    # knows that the sender there has stopped.  It carries the counts since the start.
    param($Run)
    $config = $Run.Config
    if (-not $Run.Link.Kind) { return }
    $behind = @($Run.Entries | Where-Object { $_.Behind }).Count
    $gaps = [long]0; foreach ($e in $Run.Entries) { $gaps += [long]$e.GapRecords }
    $data = [ordered]@{}
    $data['Version'] = $Run.Version; $data['Sent'] = [string]$Run.Sent; $data['Skipped'] = [string]$Run.Skipped; $data['GapRecords'] = [string]$gaps
    $data['LogsBehind'] = [string]$behind; $data['Transport'] = $(if ($Run.Link.Fallback) { 'udp (fallback)' } else { [string]$Run.Link.Kind })
    $facts = @{ EventID = 0; Channel = $SenderName; Provider = $SenderName; RecordId = [long]0; Level = 4; LevelName = 'Information'; Task = 0; Opcode = 0; Keywords = '0x0000000000000000'
        Computer = $Run.Computer; UserSid = ''; ProcessId = $PID; Time = [datetime]::Now; Data = $data; Description = ''; Category = ''; Xml = ''; Cut = $false }
    $line = (Format-SenderLines -Config $config -Facts @($facts) -App $SenderName -MessageId 'heartbeat')[0]
    if (Send-SenderLines -Config $config -Link $Run.Link -Lines @($line)) { $Run.Heartbeats++; $Run.Changed = $true }
}

function Get-SenderWindowStart {
    # For the estimate: where the last -Hours of a log begin.  Bookmark = the newest record that is older (a read
    # placed on it goes through the records of those hours only), From = the moment they begin, Hours = how many
    # they are.  A log that holds nothing that old is read from its start, and Hours says how far back it goes.  In
    # a log too busy to find the place within -Seconds the hours are made an eighth as many, twice at most.
    param([string]$LogName, [double]$Hours, [double]$Seconds)
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $byName = [System.Diagnostics.Eventing.Reader.PathType]::LogName
    $out = @{ Bookmark = $null; Hours = $Hours; From = (Get-Date).AddHours(-$Hours) }
    $window = $Hours; $late = $false
    for ($round = 0; $round -lt 3; $round++) {
        $from = (Get-Date).AddHours(-$window)
        $late = $false
        $older = "*[System[TimeCreated[@SystemTime<'{0}']]]" -f $from.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ', $inv)
        $query = New-Object System.Diagnostics.Eventing.Reader.EventLogQuery($LogName, $byName, $older)
        $query.ReverseDirection = $true
        $reader = New-Object System.Diagnostics.Eventing.Reader.EventLogReader($query)
        try {
            $clock = [System.Diagnostics.Stopwatch]::StartNew()
            $record = $null
            try { $record = $reader.ReadEvent([timespan]::FromSeconds($Seconds)) }
            catch [System.Diagnostics.Eventing.Reader.EventLogNotFoundException] { throw }
            catch { if ($clock.Elapsed.TotalSeconds -lt ($Seconds - 1)) { throw }; $late = $true }
            if ($record) {
                try { $out.Bookmark = $record.Bookmark } finally { $record.Dispose() }
                $out.Hours = $window; $out.From = $from
                return $out
            }
        } finally { $reader.Dispose() }
        if (-not $late) { break }
        $window = $window / 8
    }
    if ($late) { throw ('too many events to count: where the last {0} hour(s) begin was not found in {1} s' -f [math]::Round($window * 8, 2).ToString($inv), [int]$Seconds) }
    $query = New-Object System.Diagnostics.Eventing.Reader.EventLogQuery($LogName, $byName, '*')
    $reader = New-Object System.Diagnostics.Eventing.Reader.EventLogReader($query)
    try {
        $record = $reader.ReadEvent([timespan]::FromSeconds(10))
        if ($record) {
            try {
                if ($null -ne $record.TimeCreated) {
                    $out.From = [datetime]$record.TimeCreated
                    $out.Hours = [math]::Min($window, [math]::Max(0.01, ([datetime]::Now - $out.From).TotalHours))
                }
            } finally { $record.Dispose() }
        }
    } finally { $reader.Dispose() }
    return $out
}

function Invoke-SenderEstimate {
    # Reads only.  Per entry of the configuration: how many events of the last -Hours its query lets through, and how
    # long their lines are (the first 25 are built to measure).  A log is gone through from where those hours begin
    # (Get-SenderWindowStart), not to its end.  An entry gets its share of -BudgetSeconds; one that is not done in
    # that time says "partial" with the hours its count covers (0: nothing was found in the part gone through), and
    # is read once more with the time the other entries left.
    # Lines: label|log|count|average line length|state|hours covered
    # (state: ok, partial, not on this server, or the reason the log was not read)
    param($Config, [int]$Hours, [int]$BudgetSeconds)
    $entries = @($Config.Logs)
    $total = [System.Diagnostics.Stopwatch]::StartNew()
    $starts = @{}
    $patience = [math]::Max(3.0, [math]::Min(10.0, $BudgetSeconds / 6.0))
    $readOne = {
        param($Entry, [double]$Share)
        $got = @{ Count = 0; Average = 0; State = 'ok'; Covered = [double]$Hours }
        $clock = [System.Diagnostics.Stopwatch]::StartNew()
        $bytes = [long]0; $measured = 0; $last = $null
        $sample = New-Object System.Collections.Generic.List[object]
        try {
            if (-not $starts.ContainsKey($Entry.Name)) {
                try { $starts[$Entry.Name] = Get-SenderWindowStart -LogName $Entry.Name -Hours $Hours -Seconds $patience }
                catch { $starts[$Entry.Name] = @{ Failed = $_.Exception } }
            }
            $start = $starts[$Entry.Name]
            if ($start.Failed) { throw $start.Failed }
            $got.Covered = [double]$start.Hours
            $query = New-Object System.Diagnostics.Eventing.Reader.EventLogQuery($Entry.Name, [System.Diagnostics.Eventing.Reader.PathType]::LogName, $Entry.Query)
            if ($start.Bookmark) { $reader = New-Object System.Diagnostics.Eventing.Reader.EventLogReader($query, $start.Bookmark) }
            else { $reader = New-Object System.Diagnostics.Eventing.Reader.EventLogReader($query) }
            try {
                while ($true) {
                    $left = $Share - $clock.Elapsed.TotalSeconds
                    if ($left -le 0) { $got.State = 'partial'; break }
                    $record = $null
                    try { $record = $reader.ReadEvent([timespan]::FromSeconds([math]::Max(1.0, $left))) }
                    catch [System.Diagnostics.Eventing.Reader.EventLogNotFoundException] { throw }
                    catch { if ($clock.Elapsed.TotalSeconds -ge ($Share - 1)) { $got.State = 'partial'; break }; throw }
                    if (-not $record) { break }
                    $kept = $false
                    try {
                        $got.Count++
                        if ($null -ne $record.TimeCreated) { $last = [datetime]$record.TimeCreated }
                        if ($sample.Count -lt 25) { $sample.Add($record); $kept = $true }
                    } finally { if (-not $kept) { $record.Dispose() } }
                }
                if ($sample.Count -gt 0) {
                    $built = Format-SenderLines -Config $Config -Facts (Get-SenderFacts -Records $sample -Description ([bool]$Config.Description) -Body ([string]$Config.Body)) -Limit ([int]$Config.MaxBytes)
                    foreach ($line in $built) { $measured++; $bytes += $SenderUtf8.GetByteCount($line) }
                }
            } finally { $reader.Dispose(); foreach ($record in $sample) { try { $record.Dispose() } catch { } } }
            if ($got.State -eq 'partial') {
                # the count covers the hours from the start of the window to the last event counted
                $got.Covered = 0.0
                if ($got.Count -gt 0 -and $null -ne $last) { $got.Covered = [math]::Max(0.01, ($last - [datetime]$start.From).TotalHours) }
            }
        } catch {
            $x = $_.Exception; if ($x.InnerException) { $x = $x.InnerException }
            $got.Count = 0; $got.Covered = [double]$Hours
            $got.State = $(if ($x -is [System.Diagnostics.Eventing.Reader.EventLogNotFoundException]) { 'not on this server' } else { 'not read: ' + (($x.Message -replace '[\r\n|]+', ' ').Trim()) })
        }
        if ($measured -gt 0) { $got.Average = [int]($bytes / $measured) }
        return $got
    }
    $results = @{}
    for ($i = 0; $i -lt $entries.Count; $i++) {
        $slice = [math]::Max(2.0, ($BudgetSeconds - $total.Elapsed.TotalSeconds) / ($entries.Count - $i))
        $results[$i] = & $readOne $entries[$i] $slice
    }
    $again = @(0..($entries.Count - 1) | Where-Object { $entries.Count -gt 0 -and $results[$_].State -eq 'partial' })
    for ($n = 0; $n -lt $again.Count; $n++) {
        $slice = ($BudgetSeconds - $total.Elapsed.TotalSeconds) / ($again.Count - $n)
        if ($slice -lt 4.0) { break }
        $second = & $readOne $entries[$again[$n]] $slice
        if ($second.State -ne 'partial' -or $second.Covered -ge $results[$again[$n]].Covered) { $results[$again[$n]] = $second }
    }
    $lines = @()
    for ($i = 0; $i -lt $entries.Count; $i++) {
        $e = $entries[$i]; $g = $results[$i]
        $lines += ('{0}|{1}|{2}|{3}|{4}|{5}' -f (([string]$e.Label) -replace '\|', ' '), $e.Name, $g.Count, $g.Average, $g.State, [math]::Round([double]$g.Covered, 2).ToString([System.Globalization.CultureInfo]::InvariantCulture))
    }
    return $lines
}

function Test-SenderConnection {
    # One connection to the syslog server as the configuration names it, closed again at once: nothing is sent.
    # Lines: OK or FAIL or INFO|what was tried|what happened.  UDP has no connection to try: the line says so.
    param($Config)
    $lines = @()
    $target = ('{0} port {1}' -f $Config.Server, $Config.Port)
    if ($Config.Protocol -eq 'udp') { return @(('INFO|udp to {0}|UDP has no connection to try: nothing tells whether a line arrives' -f $target)) }
    $clock = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $made = Open-SenderTcp -Config $Config
        $took = [int]$clock.ElapsedMilliseconds
        $peer = ''; try { $peer = [string]$made.Client.Client.RemoteEndPoint } catch { }
        $text = ('connected to {0} in {1} ms' -f $peer, $took)
        if ($Config.Protocol -eq 'tls') {
            $c = $made.Certificate
            $text += ('; certificate {0}, valid until {1:yyyy-MM-dd}, SHA256 {2}, accepted {3}' -f $c.Subject, $c.NotAfter, $c.Sha256, $(if ($Config.TlsPin) { 'as the one of TlsPin' } else { 'for ' + $Config.TlsName }))
        }
        try { $made.Stream.Close(); $made.Client.Close() } catch { }
        $lines += ('OK|{0} to {1}|{2}' -f $Config.Protocol, $target, ($text -replace '[\r\n|]+', ' '))
    } catch { $lines += ('FAIL|{0} to {1}|{2}' -f $Config.Protocol, $target, (($_.Exception.Message -replace '[\r\n|]+', ' ').Trim())) }
    if ($Config.UdpFallback) { $lines += ('INFO|udp to {0} port {1}|the fallback: UDP has no connection to try' -f $Config.Server, $Config.UdpPort) }
    return $lines
}

function Start-SenderRun {
    # Run and Once.  One copy at a time for a configuration folder (a mutex named after the folder); the positions of
    # the run before; then pass after pass, the state written when something moved and at least every 30 seconds.  An
    # error inside a pass is logged and the next pass follows: the loop ends only when the task is ended.
    param($Config, [string]$Folder, [bool]$Once)
    $statePath = ''; if ($Folder) { $statePath = Join-Path $Folder 'state.json' }
    $mutex = $null
    if (-not $Once) {
        $name = 'Global\AirgapWinRMToolkit-' + (([string]$Folder).ToLower() -replace '[^a-z0-9]', '_')
        if ($name.Length -gt 240) { $name = $name.Substring(0, 240) }
        $mine = $false
        try { $mutex = New-Object System.Threading.Mutex($false, $name); $mine = $mutex.WaitOne(0) }
        catch [System.Threading.AbandonedMutexException] { $mine = $true }
        catch { $mine = $false }      # held by a copy that runs as another account
        if (-not $mine) { Write-SenderLog -Folder $Folder -Text 'another copy is running: this one ends'; if ($mutex) { $mutex.Dispose() }; return $null }
    }
    try {
        $computer = [string]$Config.ThisComputer
        $known = Get-SenderState -Path $statePath
        $entries = @()
        foreach ($l in @($Config.Logs)) {
            $e = @{ Name = $l.Name; Query = $l.Query; LastId = [long]-1; Bookmark = $null; Placed = $false; FirstPass = $false; State = 'not read yet'; RetryAt = $null; Sent = [long]0; Skipped = [long]0
                GapRecords = [long]0; GapAt = $null; LastEventAt = $null; Behind = $false; Note = '' }
            if ($known.ContainsKey($l.Name)) { $e.LastId = $known[$l.Name].LastId; $e.GapRecords = $known[$l.Name].GapRecords }
            $entries += $e
        }
        $run = @{ Config = $Config; Link = (New-SenderLink); Entries = $entries; Folder = $Folder; Version = $SenderVersion; Computer = $computer; Started = (Get-Date)
            Sent = [long]0; Skipped = [long]0; Truncated = [long]0; Heartbeats = [long]0; LastSentAt = $null; Changed = $true }
        Write-SenderLog -Folder $Folder -Text ('started: version {0}, {1} log(s), to {2} port {3} by {4}{5}' -f $SenderVersion, $entries.Count, $Config.Server, $Config.Port, $Config.Protocol, $(if ($Config.UdpFallback) { ' (UDP when it does not answer)' } else { '' }))
        $saved = [datetime]::MinValue; $beat = Get-Date
        while ($true) {
            $clock = [System.Diagnostics.Stopwatch]::StartNew()
            try { Invoke-SenderPass -Run $run } catch { Write-SenderLog -Folder $Folder -Text ('a pass failed: ' + $_.Exception.Message) -Level 'ERROR' }
            if ([int]$Config.HeartbeatMinutes -gt 0 -and ((Get-Date) - $beat).TotalMinutes -ge [int]$Config.HeartbeatMinutes) { $beat = Get-Date; try { Send-SenderHeartbeat -Run $run } catch { } }
            if ($run.Changed -or ((Get-Date) - $saved).TotalSeconds -ge 30) { try { Save-SenderState -Path $statePath -Run $run; $saved = Get-Date; $run.Changed = $false } catch { Write-SenderLog -Folder $Folder -Text ('state.json not written: ' + $_.Exception.Message) -Level 'WARN' } }
            if ($Once) { break }
            $behind = @($run.Entries | Where-Object { $_.Behind }).Count -gt 0
            $rest = ([int]$Config.PollSeconds * 1000) - [int]$clock.ElapsedMilliseconds
            if ($behind -and $run.Link.Kind) { $rest = [math]::Min($rest, 200) }
            if ($rest -gt 0) { Start-Sleep -Milliseconds $rest }
        }
        # Once: the connection is closed, so everything written has left this computer when the mode returns
        Close-SenderStream -Link $run.Link
        if ($run.Link.Udp) { try { $run.Link.Udp.Close() } catch { }; $run.Link.Udp = $null }
        return $run
    } finally {
        if ($mutex) { try { $mutex.ReleaseMutex() } catch { }; $mutex.Dispose() }
    }
}

if ($Mode -eq 'Functions') { return }

$ErrorActionPreference = 'Stop'
$senderFolder = ''
if ($ConfigPath) { $senderFolder = Split-Path -Path $ConfigPath -Parent }
try { $senderConfig = Read-SenderConfig -Path $ConfigPath -Json $ConfigJson }
catch { Write-SenderLog -Folder $senderFolder -Text $_.Exception.Message -Level 'ERROR'; throw }
if ($Mode -eq 'Estimate') { return (Invoke-SenderEstimate -Config $senderConfig -Hours $Hours -BudgetSeconds $BudgetSeconds) }
if (-not $senderConfig.Server) { $problem = 'the configuration names no syslog server'; Write-SenderLog -Folder $senderFolder -Text $problem -Level 'ERROR'; throw $problem }
if ($Mode -eq 'TestConnection') { return (Test-SenderConnection -Config $senderConfig) }
$senderRun = Start-SenderRun -Config $senderConfig -Folder $senderFolder -Once ($Mode -eq 'Once')
if ($Mode -eq 'Once') { return $senderRun }
