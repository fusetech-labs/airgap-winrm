# Airgap WinRM Toolkit - patching, health and ISM compliance for air-gapped Windows estates

The Airgap WinRM Toolkit patches, checks and audits Windows Servers that never see the internet, from one window on
a management server. It is plain Windows PowerShell 5.1 with a Windows Forms window: nothing is installed, no agent
runs on the servers, no module is loaded, and every script can be read.

![The O/S Patching console](images/screen-os-patching.png)

*The O/S Patching console: one row per server, one column per update file, the buttons on the right and the running
log at the foot.*

## What it does

Seven consoles share one engine; with the Code Tour, Settings and About they are the ten tabs of the window. Every
action on a server is a WinRM connection to the servers in your lists.

| Console | What it is for |
|---|---|
| **O/S Patching** | Which server needs which Windows or .NET Framework update, and why a file is blocked for a server. Installs the ticked updates after a plan, a change record and your confirmations, and reboots the servers you tick when you press the button. |
| **Software** | Third-party software from a catalogue, VMware Tools first: stage, install, update and remove, with the reboot left for the patch window. |
| **Health** | Services, scheduled tasks, failed logons, disk, certificates, time, Group Policy, domain controllers, SQL Server and Certificate Services - and SOE standards of your own to compare the fleet against. |
| **Security** | An audit against the Australian Government Information Security Manual (ISM): red, amber and green per server and per control, recorded risk decisions, and Group Policy recommendations. The results are laid against the 58 actions of ASD Essentials: the toolkit places each server in its domains, rates the actions its own checks cover, and records an assessor's rating of each action beside its evidence - or, at a switch, against the Essential Eight and your maturity target. |
| **Networks** | Network, host and application discovery. How the servers hang together: subnets and routes, what listens on each server and for whom, which servers talk to which, what goes outside the fleet, and what Windows Firewall lets in on each server. Servers that work together are shown as applications with their web, application and database tiers: the ones you named, and the candidates the readings give for you to confirm, each with what links it to the others - a named one that a newly listed server is linked with is marked to review. Servers and workstations that are in no server list yet - found in the directory and in what the checks saw, and asked whether they are online - can be ticked and added to a group, or to a new one. A network map draws it from the clients that connect through to what the servers call - everything, a subnet, a server or an application. |
| **Shared Links** | The team's links to the web consoles of the environment - the hypervisor, the hardware, the backup, the vendors' support sites - each with its support contacts and its licences and contracts by end date; and Remote Desktop to any server with one click, as the account the toolkit has for it. No password and no licence key is kept. |
| **Commands** | One PowerShell command on the ticked servers, each server's answer under its name. **Task Scheduler** puts a script of the toolkit on the servers you tick in its window as a scheduled task: the Windows events you tick sent to a syslog server, a daily check of the server by itself whose results the toolkit fetches, or a script of your own at the times you set. |

What holds for all of them:

- **One port.** WinRM on TCP 5985 (or 5986 for WinRM over HTTPS), from the management server to the servers.
  What goes beyond it is started by you and named where you start it: a link or Remote Desktop from Shared Links,
  the ticked steps of host and portal discovery, a syslog task's connection from its server to your syslog server.
- **Never online.** The toolkit downloads nothing and sends nothing anywhere. Update files and installers are fetched
  on the internet side by a companion tool and carried across (see *The internet side* below).
- **Nothing left on a server.** No agent and no service. An install runs on the server as a task of its own, so it
  carries on when the window closes or the connection drops. What stays is what you put there: a task deployed with
  Task Scheduler runs on its servers until you remove it.
- **Nothing changes without you.** An install, a removal, a reboot or a command that may change a server shows its
  plan and asks for a change record first. No server is restarted by itself.
- **Every file is checked.** An update must carry Microsoft's signature and be for the server's Windows build; an
  installer must be signed by the signer its package names. Both are checked on the management server and again on
  the server. A package you register as unsigned, for a vendor that signs nothing, is held to its file's SHA256
  instead: the copy on the server must be the file on the management server.
- **Results stay.** The last result of every check is kept per server and shown again at the next start. Every
  console writes its report as HTML and CSV.
- **Several administrators, one folder.** Windows opened on the same toolkit folder see each other, and a server
  that one administrator is updating is held for the others.

![The Security console](images/screen-security-servers.png)

*The Security console: every server against the ISM controls of your profile, and under the grid the ASD Essentials
ratings and the compliance of each group.*

## What you need

- A management server or administrator PC inside the network, with Windows PowerShell 5.1. No internet access, there
  or on the servers.
- WinRM reachable on the servers (TCP 5985) and an account that is a local administrator on them. No other port is
  needed.
- The servers by their full names (FQDNs).
- Built for Windows Server 2022; update files for Server 2016, 2019 and 2025 are recognised and matched to the right
  servers.

## Install

Nothing is installed: the toolkit is its folder.

1. **Get the folder.** On a PC with internet, download this repository from GitHub (*Code*, *Download ZIP*) and carry
   the zip across.
2. **Give it a folder of its own** on a local disk of the management server, named for its version:
   `C:\airgap-winrm-toolkit v2.5\`. Every administrator starts this one copy, so each of them needs the right to
   change files in it - and nobody else should have that right: what is in the folder runs as you on every server.
3. **Unblock the scripts.** Windows marks every file of a downloaded zip. In a PowerShell window in the folder:

   ```powershell
   Get-ChildItem .\Start-WinRMToolkit.ps1, .\Sign-Toolkit.ps1, .\lib\*.ps1 | Unblock-File
   ```

4. **Start it**, as the account that is a local administrator on the servers:

   ```powershell
   powershell.exe -ExecutionPolicy Bypass -File .\Start-WinRMToolkit.ps1
   ```

   Where the execution policy is AllSigned, or application control trusts only signed scripts, sign the scripts with
   your own certificate first: `Sign-Toolkit.ps1`, or the buttons of the About tab once the window is open.
   `README.txt` has every command for a PC where the tool will not start.
5. **List your servers.** `PatchGroup-A.txt`, `PatchGroup-B.txt` and `PatchGroup-C.txt` are sample lists: one server
   name per line. Every `.txt` file of server names in the folder is a group, named after the file.
6. **Bring in the update files.** Windows updates go in `patches\Windows\`, .NET Framework updates in
   `patches\DotNet\`, installers in `software\<package>\`. The companion tools fetch and check them on the internet
   side (below).
7. **Run the first checks.** On the O/S Patching tab press **Check status (all shown)**; then **Check health (ticked
   or all)** on the Health tab and **AUDIT (ticked or all)** on the Security tab. The Settings tab decides which
   confirmations are asked before a change and what a change record must hold.

## Upgrade to a new version

A new version goes into a folder of its own beside the one in use, never over it. The new version then brings your
data across itself.

1. **Install the new version** as above (steps 1 to 4), in its own folder: `C:\airgap-winrm-toolkit v2.5\` beside
   `C:\airgap-winrm-toolkit v2.4\`. Where the scripts are signed, sign the new copy: a signature belongs to its file.
2. **Close the windows of the old version.** Everyone moves together: windows see each other only inside one folder.
3. **Start the new version** and open the About tab. **Migrate from a previous version...** offers the folder of the
   version before it; press **Compare**.
4. **Step through what it found**, one kind of data at a time: the server lists, the patch library, the software
   library, the security profile with its tailoring and ratings, the SOE standards, the settings and open install
   runs, the saved results, the change log with the logs and reports. Every row says **Not here yet**, **Same** or
   **Differs**, and carries a tick. Tick what to bring; a double-click shows a row in full.
5. **Copy.** The last step adds up the ticks and the disk space they need. **Copy the ticked items** asks once and
   then copies.
6. **Answer the question about the servers**, when it comes. Version 2.5 keeps its folder on a server at
   `C:\WinRMToolkit`; the versions before it kept `C:\PatchStaging`. **Yes** asks for a change record, then moves
   the records of the old folder into the new one and deletes the old folder, on every server of the lists. **No**
   leaves it for later: `Remove-OldToolkitFolder`, in the cheat sheet of the Commands tab.
7. **Read the report** that opens. Its first part is what is left for you: the servers to check again with the new
   version, and anything that was changed by hand in the old folder.

The old folder is only read. Nothing in it is changed, moved or deleted, and nothing of it is run, so it still starts
as before if you need to go back. A file of the new folder is replaced only when ticked, and the file that was there
is kept first in `state\migration\`. Everything that comes across is read again by the new version - a patch file is
vetted again, a setting goes through the new version's own rules. No server is contacted along the way, apart from
that one question, and only after a Yes.

## The internet side: the Download Toolkit and the simple companion

The update files and installers come from the internet, and the toolkit never goes there. The `companion\` folder is
for the machine that does. Copy that folder to it: it holds two tools, and which one to use depends on what that
machine lets PowerShell do.

| The internet-side machine | Use |
|---|---|
| PowerShell scripts may run: a DMZ server, an administrator's workstation | The **Airgap Download Toolkit** |
| Locked down: application control holds PowerShell in ConstrainedLanguage mode, or scripts are blocked altogether | The **simple companion**, in a browser |

**The Airgap Download Toolkit** (`Start-DownloadToolkit.ps1`, version 1.2) does the work by itself. You say what the
site runs - the Windows builds, the .NET Framework lines, the ESXi line, the software - and it finds the newest
appropriate file of each product: Windows and .NET cumulative updates from the Microsoft Update Catalog, VMware
Tools, and software such as Microsoft Edge, PuTTY, WinSCP, Wireshark, Notepad++ and Firefox ESR from each vendor's
own source. It downloads each file and checks it - the size, the hash the source publishes, the Authenticode
signature - then records a SHA256 of its own and keeps the library in the folder layout the toolkit reads. It runs
by hand or as a scheduled task, as an ordinary user: nothing is installed and nothing asks for elevation.

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Start-DownloadToolkit.ps1
```

**The simple companion** (`simple\Simple-Companion.html`) is one page, opened in Microsoft Edge or Google Chrome
with a double-click. A browser is all it needs. It keeps a plain text file of the versions the site has deployed,
links every product to the place it is published, says where the source has something newer, and checks each file
you download by hand: its version against the deployed one, and its hash against the one the source publishes. It
does not find or download by itself, read a signature, or run on a schedule; those stay with the Download Toolkit.

Either way the files are carried across and placed in `patches\` and `software\`. **Reload lists + patches** shows
them, and the toolkit vets every file again before it installs it. `companion\README.md` is the manual of both.

## Read more

| File | What is in it |
|---|---|
| [`MANUAL.md`](MANUAL.md) | The reference: every console, button, check and setting, code signing, servers without WinRM, fault finding. |
| [`companion\README.md`](companion/README.md) | The Download Toolkit and the simple companion. |
| [`README.txt`](README.txt) | Plain text, for when the tool will not start: how to launch, unblock and sign it from the PowerShell prompt. |
| [`CHANGELOG.md`](CHANGELOG.md) | What changed in each version. |
| [`SECURITY.md`](SECURITY.md) | How to report a vulnerability. |

Inside the window, the **Code Tour** tab explains every part with its own source code and pictures.

## Licence

PolyForm Noncommercial License 1.0.0 (`LICENSE`). Free for an organisation that runs it on its own servers, for
government, education, not-for-profit and personal use. Delivering services to others with it needs a commercial
licence: see `COMMERCIAL.md`, or write to products@fusetech.com.au.

---

Not affiliated with or endorsed by Microsoft or Trellix. WinRM, Windows, Trellix and Solidcore are trademarks of their
respective owners.
