# =====================================================================
#  96-SharedLinks-RemoteDesktop.ps1  -  SHARED LINKS: REMOTE DESKTOP TO THE SERVERS
#  Airgap WinRM Toolkit  -  Copyright Fusetech
#  SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# ---------------------------------------------------------------------
#  The view "Remote Desktop" of the Shared Links tab: every server of every group file, a line each.  A click on
#  a line starts the Remote Desktop program of Windows (mstsc.exe) for that server, as the account the toolkit
#  asks that server with (the Accounts window: server, domain, group file, every other server, else the current
#  login - Get-ServerAccount, 05-WinRM.ps1).
#
#  THE LOGON.  The Remote Desktop program takes a logon from one place only: the credential store of Windows.
#  So for an account whose password this window holds, the logon is put there for that one start and taken back:
#    - written with the call of Windows for it (CredWriteW), never with a program that takes a password on its
#      command line, and never into a file;
#    - kept for this Windows session only (it is not written to disk, and is gone at sign-out at the latest);
#    - taken back when the Remote Desktop program has gone, after half a minute, or when the toolkit window
#      closes - whichever comes first.  The program reads it when it connects.
#  For that half minute the logon is where the programs this Windows user runs can read it.  That is said in the
#  manual, and each start is a line of the log: who, which server, as which account, handed over or not.
#  A logon the administrator has saved for a server himself is never touched: it is left as it is, and Windows
#  uses it.  Where nothing can be handed over - the current login, a store that cannot be reached, a policy of
#  Windows against saved logons - Remote Desktop is started all the same, and Windows asks.
#
#  Nothing is asked of a server here, and no setting of a server or of this computer is changed.
# ---------------------------------------------------------------------
#  REVIEW RECORD  -  96-SharedLinks-RemoteDesktop.ps1
#  New in version 2.5.  A password is never put on a command line and never into a file: the logon goes through
#  the credential store of the Windows session (the calls of Windows, reached through a type made in memory) and
#  is taken back.  Remote Desktop is started for the default port only.
#  Full code review of version 2.5, 2026-12-11 (CR22, see CODE-REVIEW.md).  Changed here: CR22-06 the logon handed
#  over is taken back whatever else the store holds for the server meanwhile (Remove-RemoteDesktopLogon).
#  ---------------------------------------------------------------------
#  HUMAN REVIEW  (fill in by hand and keep it in the file)
#  Reviewer   : ____________CF__________________   Date : __________15-12-2026____________
#  Verdict    : [X] Approved   [ ] Approved with comments   [ ] Changes required
#  Comments   :
#    -
# =====================================================================

$script:RemoteDesktopColumns = @('Server:250', 'Group:200', 'Connects as:280', 'Logon:200', 'Port 3389:110', 'Started:90*')
# How long a logon handed to Windows stays there at most; how long at least, though the program that was started
# has gone (it may have handed on to a second one); how often the window looks for a logon to take back
$script:RemoteDesktopLimits = @{ HoldSeconds = 30; LeastSeconds = 10; SweepMs = 3000 }
$script:RemoteDesktopHeld = @()       # the logons handed to Windows and not taken back yet: Server, Since, Until, Process
$script:RemoteDesktopStarted = @{}    # server (lower case) -> when a session to it was last started in this window
$script:RemoteDesktopStore = $null    # the calls of Windows for its credential store (Get-RemoteDesktopStore)
$script:RemoteDesktopNoStore = ''     # why those calls cannot be had on this computer, once it is known

# ---------------------------------------------------------------------
#  THE CREDENTIAL STORE OF THE WINDOWS SESSION
# ---------------------------------------------------------------------
function Get-RemoteDesktopStore {
    # The four calls of Windows for its credential store (advapi32.dll: CredWriteW, CredReadW, CredDeleteW,
    # CredFree) as a type made in memory: no file is written and no compiler runs.  $null when it cannot be made
    # on this computer - said once in the log; Remote Desktop is then started without a logon handed over.
    if ($script:RemoteDesktopStore) { return $script:RemoteDesktopStore }
    if ($script:RemoteDesktopNoStore) { return $null }
    try {
        $made = [AppDomain]::CurrentDomain.DefineDynamicAssembly((New-Object System.Reflection.AssemblyName('ToolkitCredentialStore')), [System.Reflection.Emit.AssemblyBuilderAccess]::Run)
        $type = $made.DefineDynamicModule('ToolkitCredentialStore').DefineType('ToolkitCredentialStore', [System.Reflection.TypeAttributes]'Public, Class, Sealed, Abstract')
        $import = [System.Runtime.InteropServices.DllImportAttribute]
        $ctor = $import.GetConstructor([type[]]@([string]))
        $fields = [System.Reflection.FieldInfo[]]@($import.GetField('SetLastError'), $import.GetField('CharSet'), $import.GetField('ExactSpelling'))
        $values = [object[]]@($true, [System.Runtime.InteropServices.CharSet]::Unicode, $true)
        $calls = @(
            @{ Name = 'CredWriteW'; Gives = [bool]; Takes = [type[]]@([IntPtr], [uint32]) },
            @{ Name = 'CredReadW'; Gives = [bool]; Takes = [type[]]@([string], [uint32], [uint32], [IntPtr].MakeByRefType()) },
            @{ Name = 'CredDeleteW'; Gives = [bool]; Takes = [type[]]@([string], [uint32], [uint32]) },
            @{ Name = 'CredFree'; Gives = [void]; Takes = [type[]]@([IntPtr]) })
        foreach ($c in $calls) {
            $method = $type.DefineMethod([string]$c.Name, [System.Reflection.MethodAttributes]'Public, Static, PinvokeImpl', $c.Gives, $c.Takes)
            for ($i = 0; $i -lt $c.Takes.Count; $i++) { if ($c.Takes[$i].IsByRef) { $null = $method.DefineParameter($i + 1, [System.Reflection.ParameterAttributes]::Out, $null) } }
            $method.SetCustomAttribute((New-Object System.Reflection.Emit.CustomAttributeBuilder($ctor, [object[]]@('advapi32.dll'), $fields, $values)))
        }
        $script:RemoteDesktopStore = $type.CreateType()
    } catch {
        $script:RemoteDesktopNoStore = Get-ShortError $_
        Write-PatchLog ("Remote Desktop: the credential store of Windows cannot be reached from this window ({0}) - a session is started without a logon handed over, and Windows asks" -f $script:RemoteDesktopNoStore) 'WARN'
        return $null
    }
    return $script:RemoteDesktopStore
}

function Get-RemoteDesktopStoreLayout {
    # Where the fields of a credential lie in memory (CREDENTIALW of Windows), on a 64-bit and on a 32-bit PowerShell
    if ([IntPtr]::Size -eq 8) { return @{ Size = 80; Type = 4; Target = 8; Comment = 16; BlobSize = 32; Blob = 40; Persist = 48; UserName = 72 } }
    return @{ Size = 52; Type = 4; Target = 8; Comment = 12; BlobSize = 24; Blob = 28; Persist = 32; UserName = 48 }
}

function Get-RemoteDesktopMark {
    # The comment a logon handed over by this window carries in the store: by it the window knows its own again,
    # and never takes back what it did not put there
    return ('{0}, for one Remote Desktop start (window {1})' -f [string]$script:Config.ToolName, $PID)
}

function Test-RemoteDesktopName {
    # May this name be given to the Remote Desktop program?  A host name or an address: letters, digits, dots,
    # dashes and underscores, starting with a letter or a digit - so nothing that is given can be read as a switch
    # of the program, as a port or as a second name.
    param([string]$Name)
    return [bool]([string]$Name -match '^[A-Za-z0-9][A-Za-z0-9._-]{0,252}$')
}

function Get-RemoteDesktopTarget {
    # The name under which Windows keeps the Remote Desktop logon of a server
    param([string]$Server)
    return ('TERMSRV/' + ([string]$Server).Trim())
}

function Get-RemoteDesktopLogon {
    # What the credential store of this Windows session holds for a server - asked, never changed, and the
    # password in it is not looked at.  Returns @{ State; User }:
    #   'none'     nothing is kept for it          'ours'   a logon this toolkit handed over (any of its windows)
    #   'other'    a logon the administrator saved himself, or another program did
    #   'unknown'  the store could not be asked
    # -OwnOnly: only the generic logon is looked at - the kind this toolkit hands over - whatever else is kept for
    # the server (Remove-RemoteDesktopLogon).
    param([string]$Server, [switch]$OwnOnly)
    $store = Get-RemoteDesktopStore
    if (-not $store -or -not (Test-RemoteDesktopName -Name $Server)) { return @{ State = 'unknown'; User = '' } }
    $at = Get-RemoteDesktopStoreLayout
    $prefix = ('{0}, for one Remote Desktop start' -f [string]$script:Config.ToolName)
    $found = @{ State = 'none'; User = '' }
    # 1 = a generic logon (what is handed over here, and what cmdkey /generic keeps); 2 = a domain logon (what the
    # Remote Desktop program keeps itself when the administrator has it remember him)
    foreach ($kind in $(if ($OwnOnly) { , 1 } else { 1, 2 })) {
        $ptr = [IntPtr]::Zero
        $ok = $false; $code = 0
        try { $ok = $store::CredReadW((Get-RemoteDesktopTarget -Server $Server), [uint32]$kind, [uint32]0, [ref]$ptr); $code = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error() }
        catch { return @{ State = 'unknown'; User = '' } }
        if (-not $ok) {
            if ($code -eq 1168 -or $code -eq 1312) { continue }   # not found; or this session keeps no logons of that kind
            return @{ State = 'unknown'; User = '' }
        }
        try {
            $comment = [System.Runtime.InteropServices.Marshal]::PtrToStringUni([System.Runtime.InteropServices.Marshal]::ReadIntPtr($ptr, $at.Comment))
            $user = [System.Runtime.InteropServices.Marshal]::PtrToStringUni([System.Runtime.InteropServices.Marshal]::ReadIntPtr($ptr, $at.UserName))
        } finally { $store::CredFree($ptr) }
        if ($kind -eq 1 -and ([string]$comment).StartsWith($prefix)) { $found = @{ State = 'ours'; User = [string]$user; Mine = ([string]$comment -eq (Get-RemoteDesktopMark)) }; continue }
        return @{ State = 'other'; User = [string]$user }
    }
    return $found
}

function Set-RemoteDesktopLogon {
    # Hands the logon of one server to the credential store of this Windows session - for this session only,
    # nothing on disk - so that the Remote Desktop program finds it when it connects.  The password goes from the
    # memory of this window to the call of Windows and nowhere else; the copy made for the call is wiped.
    # $true when Windows took it.
    param([string]$Server, [System.Management.Automation.PSCredential]$Credential)
    $store = Get-RemoteDesktopStore
    if (-not $store -or -not $Credential -or -not (Test-RemoteDesktopName -Name $Server)) { return $false }
    $at = Get-RemoteDesktopStoreLayout
    $marshal = [System.Runtime.InteropServices.Marshal]
    $record = [IntPtr]::Zero; $blob = [IntPtr]::Zero; $target = [IntPtr]::Zero; $comment = [IntPtr]::Zero; $user = [IntPtr]::Zero
    try {
        $record = $marshal::AllocHGlobal([int]$at.Size)
        for ($i = 0; $i -lt $at.Size; $i += 4) { $marshal::WriteInt32($record, $i, 0) }
        $target = $marshal::StringToHGlobalUni((Get-RemoteDesktopTarget -Server $Server))
        $comment = $marshal::StringToHGlobalUni((Get-RemoteDesktopMark))
        $user = $marshal::StringToHGlobalUni([string]$Credential.UserName)
        $blob = $marshal::SecureStringToGlobalAllocUnicode($Credential.Password)
        $marshal::WriteInt32($record, $at.Type, 1)                                   # a generic logon
        $marshal::WriteIntPtr($record, $at.Target, $target)
        $marshal::WriteIntPtr($record, $at.Comment, $comment)
        $marshal::WriteInt32($record, $at.BlobSize, ($Credential.Password.Length * 2))
        $marshal::WriteIntPtr($record, $at.Blob, $blob)
        $marshal::WriteInt32($record, $at.Persist, 1)                                # for this Windows session only
        $marshal::WriteIntPtr($record, $at.UserName, $user)
        return [bool]$store::CredWriteW($record, [uint32]0)
    } catch { return $false }
    finally {
        if ($blob -ne [IntPtr]::Zero) { $marshal::ZeroFreeGlobalAllocUnicode($blob) }
        foreach ($p in $target, $comment, $user, $record) { if ($p -ne [IntPtr]::Zero) { $marshal::FreeHGlobal($p) } }
    }
}

function Remove-RemoteDesktopLogon {
    # Takes back the logon this WINDOW handed over for a server.  What somebody else put there - the administrator
    # himself, another program, another window of the toolkit - stays.  $true when a logon was taken back.
    # Decided on the generic logon alone: a logon the Remote Desktop program saved for the same server meanwhile (the
    # administrator had it remember him) is of another kind, stays, and does not keep this one in the store.
    param([string]$Server)
    $have = Get-RemoteDesktopLogon -Server $Server -OwnOnly
    if ($have.State -ne 'ours' -or -not $have.Mine) { return $false }
    try { return [bool](Get-RemoteDesktopStore)::CredDeleteW((Get-RemoteDesktopTarget -Server $Server), [uint32]1, [uint32]0) } catch { return $false }
}

# ---------------------------------------------------------------------
#  ONE SESSION
# ---------------------------------------------------------------------
function Start-RemoteDesktopClient {
    # Starts the Remote Desktop program of Windows for one server and returns its process.  The name of the server
    # is the only thing it is given.
    param([string]$Server)
    if (-not (Test-RemoteDesktopName -Name $Server)) { throw "'$Server' is no name the Remote Desktop program can be given" }
    $program = Join-Path $env:SystemRoot 'System32\mstsc.exe'
    if (-not (Test-Path -LiteralPath $program)) { throw 'the Remote Desktop program of Windows (mstsc.exe) is not on this computer' }
    return (Start-Process -FilePath $program -ArgumentList ('/v:' + $Server) -PassThru)
}

function Get-RemoteDesktopPlan {
    # What a click on the line of a server will do - worked out, nothing done.  Returns @{ Account (Get-ServerAccount);
    # User (the name for the line and the log); Way; Logon (the word of the Logon column) }.  Way:
    #   'here'     the server is this computer: no session
    #   'windows'  the current login: nothing is handed over, Windows signs on or asks
    #   'hand'     an account whose password this window holds: the logon is handed to Windows for the start
    #   'ask'      an account whose password has not been entered in this window: asked for first
    #   'refused'  an account that was refused in this window: not handed over, Windows asks
    param([string]$Server)
    $account = Get-ServerAccount -ComputerName $Server
    $user = "$env:USERDOMAIN\$env:USERNAME"
    if ($account.Scope -ne 'login') { $user = Get-ServerAccountText -ComputerName $Server }
    $way = 'windows'; $logon = 'Left to Windows'
    if (Test-ThisComputer -Name $Server) { $way = 'here'; $logon = 'This computer' }
    elseif ($account.Scope -ne 'login') {
        $tried = Get-AccountTried -Key $account.Key
        if ($account.Need) { $way = 'ask'; $logon = 'Password asked first' }
        elseif ($tried -and $tried.State -eq 'refused') { $way = 'refused'; $logon = 'Left to Windows: account refused' }
        elseif ($account.Credential) { $way = 'hand'; $logon = 'Handed to Remote Desktop' }
    }
    return @{ Account = $account; User = $user; Way = $way; Logon = $logon }
}

function Connect-RemoteDesktop {
    # A click on the line of a server: Remote Desktop to it, as the account the toolkit asks it with.  Where this
    # window holds the password of that account, the logon is handed to Windows for this start (the head of this
    # file) - unless Windows has a logon for the server that somebody saved himself: that one is left, and used.
    # A password that has not been entered yet is asked for first, with the toolkit's own prompt; no password, no
    # session.  Returns @{ Started; Handed; As; Why } - Why: the reason nothing was handed over, or nothing started.
    param([string]$Server)
    $name = ([string]$Server).Trim()
    $done = @{ Started = $false; Handed = $false; As = ''; Why = '' }
    if (-not (Test-RemoteDesktopName -Name $name)) { $done.Why = 'no name the Remote Desktop program can be given'; Show-GuiNotice ("Remote Desktop was not started: '{0}' is {1}." -f $name, $done.Why); return $done }
    $plan = Get-RemoteDesktopPlan -Server $name
    if ($plan.Way -eq 'here') { $done.Why = 'this computer'; Show-GuiNotice ('{0} is this computer.' -f $name); return $done }
    if ($plan.Way -eq 'ask') {
        if ($script:NoCredentialPrompt -or $script:Gui['NestedBusy']) {
            $done.Why = 'its password has not been entered in this window'
            Show-GuiNotice ("Remote Desktop to {0} was not started: the password of {1} has not been entered in this window, and it cannot be asked for now (Accounts...)." -f $name, $plan.User)
            return $done
        }
        $null = Get-PatcherCredential -Account ([string]$plan.Account.Name) -Reason ('the password of {0}, for Remote Desktop to {1}' -f $plan.Account.Name, $name)
        $plan = Get-RemoteDesktopPlan -Server $name
        if ($plan.Way -eq 'ask') { $done.Why = 'no password was entered'; Write-PatchLog ("Remote Desktop to {0} not started: no password was entered for {1}" -f $name, $plan.User) 'WARN'; return $done }
    }
    $done.As = [string]$plan.User
    if ($plan.Way -eq 'hand') {
        $have = Get-RemoteDesktopLogon -Server $name
        if ($have.State -eq 'other') { $done.Why = ('Windows has a saved logon for it{0} - left as it is' -f $(if ($have.User) { ' (' + $have.User + ')' } else { '' })) }
        elseif ($have.State -eq 'unknown') { $done.Why = 'the credential store of Windows could not be asked' }
        elseif (Set-RemoteDesktopLogon -Server $name -Credential $plan.Account.Credential) { $done.Handed = $true }
        else { $done.Why = 'the credential store of Windows did not take the logon' }
    }
    elseif ($plan.Way -eq 'refused') { $done.Why = ('{0} was refused in this window - enter its password again (Accounts...)' -f $plan.User) }
    $process = $null
    try { $process = Start-RemoteDesktopClient -Server $name }
    catch {
        if ($done.Handed) { $null = Remove-RemoteDesktopLogon -Server $name; $done.Handed = $false }
        $done.Why = Get-ShortError $_
        Write-PatchLog ("Remote Desktop to {0} could not be started: {1}" -f $name, $done.Why) 'ERROR'
        Show-GuiNotice ("Remote Desktop to {0} could not be started: {1}" -f $name, $done.Why)
        return $done
    }
    $done.Started = $true
    $script:RemoteDesktopStarted[$name.ToLowerInvariant()] = Get-Date
    $hold = [int]$script:RemoteDesktopLimits.HoldSeconds
    if ($done.Handed) {
        $script:RemoteDesktopHeld = @(@($script:RemoteDesktopHeld | Where-Object { $_ -and $_.Server -ne $name }) + @([pscustomobject]@{ Server = $name; Since = (Get-Date); Until = (Get-Date).AddSeconds($hold); Process = $process }))
        Start-RemoteDesktopWatch
        Write-PatchLog ("REMOTE DESKTOP to {0} started by {1} as {2} ({3}): the logon was handed to Windows for this start - in the credential store of this Windows session only - and is taken back within {4} seconds" -f $name, (Get-OperatorIdentity), $plan.User, (Get-AccountScopeWords -Account $plan.Account), $hold) 'OK'
    } else {
        $how = 'Windows signs on or asks'
        if ($plan.Way -ne 'windows') { $how = ('nothing was handed over, Windows asks: {0}' -f $done.Why) }
        Write-PatchLog ("REMOTE DESKTOP to {0} started by {1} as {2} ({3}): {4}" -f $name, (Get-OperatorIdentity), $plan.User, (Get-AccountScopeWords -Account $plan.Account), $how) $(if ($plan.Way -eq 'windows') { 'OK' } else { 'WARN' })
    }
    return $done
}

function Invoke-RemoteDesktopSweep {
    # Takes back the logons handed to Windows whose time is up, or whose Remote Desktop program has gone (and the
    # least time has passed); -All: every one of them, now (the window closes).  Returns how many were taken back.
    param([switch]$All)
    $kept = @(); $taken = 0
    foreach ($h in @($script:RemoteDesktopHeld)) {
        if (-not $h) { continue }
        $gone = $false; try { $gone = [bool]($h.Process -and $h.Process.HasExited -and (Get-Date) -ge ([datetime]$h.Since).AddSeconds([int]$script:RemoteDesktopLimits.LeastSeconds)) } catch { }
        if (-not $All -and -not $gone -and (Get-Date) -lt [datetime]$h.Until) { $kept += $h; continue }
        if (Remove-RemoteDesktopLogon -Server ([string]$h.Server)) { $taken++; Write-PatchLog ("Remote Desktop to {0}: the logon handed to Windows was taken back" -f $h.Server) 'INFO' }
        else { Write-PatchLog ("Remote Desktop to {0}: the logon handed to Windows was not found as this window left it - nothing taken back" -f $h.Server) 'INFO' }
    }
    $script:RemoteDesktopHeld = $kept
    if ($kept.Count -eq 0 -and $script:Gui['RdpTimer']) { try { $script:Gui['RdpTimer'].Stop() } catch { } }
    return $taken
}

function Start-RemoteDesktopWatch {
    # While a logon is with Windows, the window looks every few seconds whether it can be taken back, and takes
    # every one back when it closes.  A window that is not on screen has no clock: there the caller sweeps.
    $form = $script:Gui['Form']
    if (-not $form -or $form.IsDisposed -or -not $form.Visible) { return }
    if (-not $script:Gui['RdpTimer']) {
        $timer = New-Object System.Windows.Forms.Timer
        $timer.Interval = [int]$script:RemoteDesktopLimits.SweepMs
        $timer.Add_Tick({ try { $null = Invoke-RemoteDesktopSweep } catch { } })
        $script:Gui['RdpTimer'] = $timer
        $form.Add_FormClosed({ try { $null = Invoke-RemoteDesktopSweep -All } catch { } })
    }
    $script:Gui['RdpTimer'].Start()
}

# ---------------------------------------------------------------------
#  THE VIEW
# ---------------------------------------------------------------------
function Get-RemoteDesktopRows {
    # A line per server of the group files - a server of several files once, with all of them - that has -Text in
    # its name, its group or its account: the account a click connects as, what happens to the logon, whether the
    # last network reading saw the server listen on the port of Remote Desktop, and when a session to it was last
    # started in this window.  Nothing is asked of a server, or of the credential store, for it.
    param([string]$Text = '')
    $q = ([string]$Text).Trim()
    return @(foreach ($n in @(Get-UniqueNames @(foreach ($g in @($script:Groups)) { $g.Servers }))) {
        $plan = Get-RemoteDesktopPlan -Server $n
        $groups = (@(Get-ServerGroups -Name $n | ForEach-Object { [string]$_.Name }) -join ', ')
        $as = 'current login'
        if ($plan.Account.Scope -ne 'login') { $as = ('{0} ({1})' -f $plan.User, $(switch ([string]$plan.Account.Scope) { 'server' { 'this server' } 'domain' { [string]$plan.Account.For } 'group' { 'group ' + [string]$plan.Account.Group } default { 'every other server' } })) }
        if ($q -and ('{0} {1} {2}' -f $n, $groups, $as).IndexOf($q, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { continue }
        $port = 'No reading yet'
        $reading = Get-NetworkParsed -Server $n
        if ($reading) { $port = 'No listener'; if (@($reading.Listeners | Where-Object { $_.Protocol -eq 'TCP' -and [int]$_.Port -eq 3389 -and -not $_.Local }).Count -gt 0) { $port = 'Listening' } }
        $started = ''; $when = $script:RemoteDesktopStarted[$n.ToLowerInvariant()]; if ($when) { $started = ([datetime]$when).ToString('HH:mm') }
        # yellow: the one thing here that is the administrator's to act on - an account whose password has to be entered again
        $cells = @{}; if ($plan.Way -eq 'refused') { $cells['Logon'] = 'Khaki' }
        [pscustomobject]@{ Server = $n; Group = $groups; 'Connects as' = $as; Logon = [string]$plan.Logon; 'Port 3389' = $port; Started = $started; Cells = $cells }
    })
}

function New-RemoteDesktopGrid {
    # The table of the view.  A click on a line - or Enter on it - is the start of a session to that server.
    $grid = New-ConsoleGrid -Columns (ConvertTo-GridColumns -Spec $script:RemoteDesktopColumns) -NoCheckBoxes
    $grid.MultiSelect = $false
    $grid.Activation = [System.Windows.Forms.ItemActivation]::OneClick
    $grid.Add_ItemActivate({
        $item = $this.FocusedItem; if (-not $item -and $this.SelectedItems.Count -gt 0) { $item = $this.SelectedItems[0] }
        if (-not $item -or -not $item.Tag) { return }
        $script:Gui['RdpPicked'] = [string]$item.Tag.Server
        # after the click has been dealt with by the table: the action ends by filling the table again
        $go = { Invoke-GuiAction -Name ('Remote Desktop to ' + $script:Gui['RdpPicked']) -ReadOnly -Action { $null = Connect-RemoteDesktop -Server $script:Gui['RdpPicked'] } }
        if ($this.IsHandleCreated) { $null = $this.BeginInvoke([System.Action]$go) } else { & $go }
    })
    return $grid
}

function Update-RemoteDesktopView {
    # The table from the group files and the list of accounts, narrowed by the text typed into Find
    $grid = $script:Gui['RdpGrid']; if (-not $grid) { return }
    $q = ''; if ($script:Gui['PortalFind']) { $q = [string]$script:Gui['PortalFind'].Text }
    $rows = @(Get-RemoteDesktopRows -Text $q)
    $all = @(Get-UniqueNames @(foreach ($g in @($script:Groups)) { $g.Servers })).Count
    Set-GridRows -Grid $grid -Rows $rows -CellColourProperty 'Cells'
    $head = $script:Gui['PortalHead']
    $head.Title.Text = 'REMOTE DESKTOP'
    $head.Info.Text = ('{0} server(s){1} in {2} group file(s)' -f $rows.Count, $(if ($rows.Count -ne $all) { ' of {0}' -f $all } else { '' }), @($script:Groups | Where-Object { @($_.Servers).Count -gt 0 }).Count)
}
