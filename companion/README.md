# Airgap Download Toolkit - the internet side of the Airgap WinRM Toolkit

The Airgap WinRM Toolkit patches and manages Windows Servers that never see the internet. This companion runs on the
side that does: it fetches the newest appropriate update of every product, checks every file, and keeps the library in
the folders the WinRM toolkit reads. Carry the library across; the WinRM toolkit does the rest.

* **Windows and .NET Framework cumulative updates** from the Microsoft Update Catalog, one per Windows build and .NET
  line the site runs.
* **VMware Tools** from the VMware package site, the version the site's ESXi line ships (or the newest of that line, the
  newest there is, or a pinned one).
* **Software installed offline**, each from its vendor's own source and checked against the SHA256 the vendor
  publishes: Microsoft Edge, PuTTY, WinSCP, Wireshark, Notepad++ and Firefox ESR. OpenSSH for Windows is in the list
  but not ticked: the supported OpenSSH is the one inside Windows Server. 7-Zip is in the list but not ticked: its
  installers carry no signature, so the SHA256 of its author's release list is the only check.
* **Splunk Universal Forwarder** from a link a person gives: the version is the Splunk administrator's decision, so
  the tool reads no Splunk page; it fetches the pasted link and checks it against Splunk's checksum file.
* **SQL Server Management Studio 22**, its installer only (in the list, not ticked): from version 21 on Management
  Studio has no installer file that holds the product. The tool reads the newest release from Microsoft's channel
  list, fetches Microsoft's small installer and checks its signature; building the offline folder with it stays a
  person's step (*Management Studio* below).
* **Any product with a fixed download link or a vendor index page**, described in `data\products.psd1`.

Every file is checked before it is kept: the size the source announced, the hash the source publishes (the catalogue's
SHA1 and, where it gives one, its SHA256; a vendor's SHA256), the Authenticode signature by the product's own signer, and
a SHA256 of its own recorded in `library-manifest.json` and `CHECKSUMS.txt` together with what was compared. A product
whose vendor signs none of its files is marked `Unsigned` in `data\products.psd1` (7-Zip): its file is kept without a
signature only when the SHA256 its source publishes matches. Only the newest file of each product, build and .NET
line stays. The same window, colours and habits as the WinRM toolkit; PowerShell 5.1 and WinForms, no modules, no
agents.

Not every internet-side PC lets a PowerShell tool run. For a PC where application control holds PowerShell in
ConstrainedLanguage mode, or where scripts are blocked altogether, this folder also holds the **simple companion**:
one page for a browser (`simple\Simple-Companion.html`) that keeps the versions the site has deployed, links every
product to the place it is published and checks each file fetched by hand. See *The simple companion* below.

## Running it

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Start-DownloadToolkit.ps1               # the window
powershell.exe -ExecutionPolicy Bypass -File .\Start-DownloadToolkit.ps1 -Unattended   # what the scheduled task runs
```

If PowerShell answers *"... is not digitally signed"*, see *Where PowerShell refuses the file* below.

Which one to use depends on what the PC allows (`$ExecutionContext.SessionState.LanguageMode` and
`Get-ExecutionPolicy -List` say which it is):

| On this PC | Use |
|---|---|
| PowerShell scripts run | `Start-DownloadToolkit.ps1`, as above: everything, and the scheduled task. |
| The execution policy refuses the unsigned file; the language mode is *FullLanguage* | The same tool, started from text. See *Where PowerShell refuses the file*. |
| The language mode is *ConstrainedLanguage* (application control: AppLocker, WDAC and similar), or scripts are blocked altogether | The simple companion, `simple\Simple-Companion.html`, in a browser. See *The simple companion*. |

Beside the WinRM toolkit (this folder inside its folder) the library **is** that toolkit's `patches\` and `software\`
folders: a verified download is a column in its O/S Patching or Software console at the next *Reload*. Copied elsewhere,
the library is `library\` in this folder, or any folder named on the Settings tab (a USB drive to carry across). Nothing
in this folder is executed from a download; the files are only hashed, their signatures read, and written to the library.

## First run

1. **Settings tab**, the first box (*This site*): tick the Windows builds the managed servers run, the .NET Framework
   lines in use, type the ESXi line (7.0, 8.0, 9.0 ...) and pick the VMware Tools rule. *Save settings*. Nothing outside
   these parameters is ever fetched.
2. **Products tab**: every product is a row with a tick box. Tick what this site wants fetched and take the tick away
   from what it does not: a product without a tick is never fetched. The *From* column is the address the tool reads
   for that product - click it to open the source in the browser and check it. *Installers whose link is given by
   hand* (Splunk Universal Forwarder): click *Find it on*, copy the installer link from the vendor's page and paste it
   in the box, or leave it empty - the row then says *By hand* and nothing is fetched. *Save products*.
3. **Library tab**: *Check for updates* asks every source and fills the *Latest found* column - or, when rows are
   ticked, only the ticked rows; rows that say *Download* are new. *Download ticked* fetches the ticked rows after a Yes that lists the files and sizes; *Check and download*
   does the whole run at once. Double-click a row for the candidate, the rule and the library files of the product,
   and for the vendor's release notes as a link to click (the KB article of an update, the release notes or change
   log of an installer; `ReleaseNotes` in `data\products.psd1`).
4. **Schedule tab**: *Register task* makes the unattended run a scheduled task (daily at 03:00 by default; the time, day
   and logon type are on the Settings tab). The tab shows the Task Scheduler's state and the outcome of the last run.

## Folder layout

| Path | Purpose |
|---|---|
| `Start-DownloadToolkit.ps1` | The launcher: loads `lib\` from an explicit list, opens the window, or runs unattended with `-Unattended`. |
| `lib\01-Config.ps1` | The defaults: folders, limits, the task, the console colours. The Settings tab saves its changes over them. |
| `lib\03-Products.ps1` | The products, the environment (builds, .NET lines, ESXi line) and the targets they make; the .NET and VMware rules. |
| `lib\04-Web.ps1` | The only file that talks to the internet: pages, form posts, the streamed download with progress and a stop button. |
| `lib\05-Sources.ps1` | The adapters: the Update Catalog, the VMware package site, a fixed link, an index page. |
| `lib\06-Library.ps1` | The library: manifest, verification, pruning, the rows of the grid, the unattended run. |
| `lib\08-Ratings.ps1` | What Microsoft says of each Windows cumulative update (critical, exploited), read from its Security Update Guide and written to `patches\update-ratings.json`. |
| `lib\10-Task.ps1` | The scheduled task: register, watch, run now. |
| `lib\20-...70-*.ps1` | The consoles: Library, Products, Schedule, Settings, About. |
| `data\products.psd1` | The products: where each comes from, who must have signed it, and whether it is fetched when the site has not ticked otherwise. Values only. |
| `settings\settings.json`, `settings\environment.json` | What the Settings and Products tabs saved (the second: what the site runs, the product ticks, the links given by hand). Git-ignored. |
| `settings\last-run.json` | The outcome of the last run (every run writes it). Git-ignored. |
| `simple\Simple-Companion.html` | The simple companion: one page for a browser, where the tool itself cannot run. `deployed-versions.example.txt` beside it is the versions file to start from. |
| `library\` | The library when this folder is not beside the WinRM toolkit. Git-ignored. |
| `logs\`, `reports\` | `Download-YYYYMMDD.log`, one file per day; the HTML + CSV reports. Git-ignored. |

In the library folder: `patches\Windows\`, `patches\DotNet\`, `software\<Folder>\` (the WinRM toolkit's layout),
`library-manifest.json` (every file the tool recorded: product, version, hashes, signer, source, date) and `CHECKSUMS.txt`
(`sha256  path` per file, for `Get-FileHash` or `certutil -hashfile` on the other side); in `patches\`,
`update-ratings.json` (what Microsoft says of each Windows cumulative update, see below). The window and the scheduled
task may run at the same time: one of them at a time writes the manifest (`library-manifest.json.lock` exists only
for that moment).

## How a product is found

* **Windows cumulative update**: the catalogue is searched for *"<month> Cumulative Update for <the build's catalogue
  name> for x64-based Systems"*, this month first and then earlier months. A month may hold more than one: the monthly
  security release of Patch Tuesday and, some months, an out-of-band release after it. Each is cumulative, so the
  newest of the month is taken and the row names the ones it includes; a "Cumulative Update Preview" is left. Once
  Patch Tuesday is three days behind and only an older month is found, the row says *Stale* and the run fails:
  Microsoft has most likely changed how the catalogue names or classifies its updates, and the tool needs an update
  (the reason names Microsoft's release list to compare with). The download
  link is asked for as the catalogue's own Download button asks; the link's digest, the SHA1 in the file name and the file
  itself must all agree, and so must the SHA256 the catalogue gives for the files of its newer delivery service (Server
  2025). Every page of a search is read, and a page read that fails for a moment (no answer in time, HTTP 5xx, the
  catalogue's own "error number 8DDD0010" page) is tried again as often as a download is.
* **What Microsoft says of the update** (`patches\update-ratings.json`): how long a security update may wait depends on
  whether the vendor rates a vulnerability it fixes as critical, and whether one is reported as exploited. That is
  published on the internet side only, so a run of *Check and download* reads it: Microsoft's Security Update Guide has
  a document per month, and each cumulative update the catalogue lists for the month is looked up in it by its KB
  number - how many vulnerabilities it fixes, how many of them are rated Critical for a Windows Server product of
  that build, how many are reported as exploited (with their CVE numbers). The entry also holds the build number the
  update brings and the day the catalogue says it was released. The first time, the two months before the newest are
  added the same way; entries stay for thirteen months. The file crosses with the update files, and the WinRM toolkit
  reads it from its `patches\` folder: its Security console then judges the oldest update a server lacks by what the
  vendor says of it. A month's document is about 20 MB; it is fetched again only when Microsoft has changed it (a
  small list says so). A cumulative update the document does not name - the guide names an update only with a
  vulnerability it fixes - gets no entry and is noted as *not listed*. A row's details page shows the table of its
  build. *Read what Microsoft says of the month's Windows updates* on the Settings tab switches the step off; then
  `api.msrc.microsoft.com` is never asked. When the guide does not answer, the run fails and says so, and the update
  files are not affected.
* **Server 2025**: the catalogue lists two files for the month's update, the update itself and the checkpoint cumulative
  update it builds on (KB5043080). Both are fetched; the checkpoint once, and it stays beside every later monthly update,
  because DISM needs it there on a server that has not had it.
* **Server 2016 servicing stack update**: Server 2016 still gets its servicing stack as a file of its own, one a month.
  It has its own row (only when build 14393 is ticked), and the WinRM toolkit installs it before the cumulative update.
  Server 2019 and later carry it inside the cumulative update.
* **.NET Framework cumulative update**: the same search for *.NET Framework*. A catalogue entry may hold one file per .NET
  line (Server 2022: *"3.5, 4.8 and 4.8.1"* is an `ndp48` file and an `ndp481` file, each its own KB). Each file is a
  candidate on its own; only those for the lines ticked on the Settings tab are fetched, the others show as *Held*.
* **VMware Tools**: the version map on the package site says which Tools each ESXi line ships. The rule on the Settings
  tab picks the release: `shipped` (exactly that one), `line` (the newest of that version line, the default), `latest`
  (check the Broadcom interoperability matrix first) or `pin`.
* **A fixed link** (`Source = 'url'`): the link always serves the current version, so the size and date of the link are
  compared with what was fetched last; a change means a new version. The version is read from inside the file after the
  download and becomes part of the file name.
* **An index page** (`Source = 'index'`): a regular expression in `data\products.psd1` picks the links and their versions;
  the newest wins; a checksum page, when the vendor has one, gives the SHA256 the download must have. The page may be
  HTML, a checksum list or a JSON answer (GitHub's release list). Where the page names only the version, `FileUrl` is
  the link as a template (Firefox ESR); where the link sits on a page of the file's own and carries a short-lived
  token, `FilePage` names that page and it is read again just before the download (WinSCP). Where the link's file
  name is the same for every version, `FileName` is the name the file is kept under, with the version in it
  (Management Studio's `vs_SSMS.exe`).
* **Microsoft Edge** (`Source = 'edge'`): Microsoft's list for administrators names the newest Stable release for
  Windows, its MSI and its SHA256.
* **A link given by hand** (`Source = 'manual'`): the operator pastes the installer link on the Products tab; the
  tool checks its shape, fetches it and compares it with the vendor's checksum file beside it (`{url}.sha256`).

The software entries and what each vendor publishes are in `data\products.psd1` and `SOURCES.md`. Three rules matter:
Wireshark's folder also holds development releases, so only even minor numbers are taken; Npcap is listed but
switched off, because its free licence allows five systems and no silent install; and 7-Zip is listed but not
ticked, because its installers are not signed. Its entry is marked `Unsigned`: the file is kept on the SHA256 of the
author's release list alone and deleted when none is published, the Signers column and the file's row say *not
signed*, and the WinRM toolkit installs it only from a package registered with the tick *Allow it unsigned*.

**Management Studio** is a case of its own. From version 21 on it has no installer file that holds the product:
Microsoft's `vs_SSMS.exe` (6 MB) starts the Visual Studio Installer, which fetches the packages. The entry, not
ticked, reads Microsoft's channel list for version 22, which names the newest release, and fetches that small
installer from the link of Microsoft's install page. It is checked by its size and its signature (Microsoft
publishes no hash for it) and kept as `vs_SSMS-<version>.exe`. The tool never runs it. For servers without internet
a person runs a copy of it under Microsoft's name for it, on a PC with internet:
`vs_SSMS.exe --layout <folder> --lang en-US` builds or refreshes a folder Microsoft calls a *layout*, and
Microsoft's page asks for administrator permissions for that step. The folder is what is carried across and
installed from; Microsoft's steps are at `https://learn.microsoft.com/en-us/ssms/install/create-offline`. A
*Download* verdict on the row says a new release is out and the layout is due. The WinRM toolkit has no package for
Management Studio; `SOURCES.md`, section 8, has what was read.

The verdicts: **Current** (green) the newest appropriate file is in the library and its hash still matches; **Download**
(amber) the source has a newer or missing file; **Unverified** (amber) a file of that name is in the library but a
person placed it there - *Download ticked* or a run checks it where it lies, exactly as a download is checked, and
records it when it passes (red when it did not pass; it is never deleted); **Held** (blue) the source has it but a
rule says no; **Stale** (red) only an older month's cumulative update was found although this month's must exist;
**Check failed**, **Download failed** and **Changed** (red) with the reason in the row; **Not checked**,
**Not set up** and **By hand** (grey; *By hand* = a product waiting for its link, never a failed run).

A download arrives in `_incoming\` inside the product's folder and takes its place in the library only when it has
passed every check, so a download that fails or is stopped never touches a file that was already there.

## The scheduled task

`\WinRMToolkit\Airgap Download Toolkit` runs the launcher with `-Unattended` as the account that registers it, at the
time of the Settings tab in local time, summer and winter alike. `Interactive` (the default) runs while that account
is logged on at the start time, with its full session, and needs no extra right. `S4U` (Settings tab) runs whether or
not the account is logged on and stores no password, but has no network credentials - a proxy that asks for a
password, or a library on a network drive, fails under it - and Windows may refuse it to an account without the right
to log on as a batch job. The run writes
`settings\last-run.json`, a report and the day's log; exit code 0 means nothing failed. A product the site does not
use (no ESXi version, no .NET line ticked) never fails a run.

## An ordinary user account is enough

The tool is made to run without privileges: nothing is installed, nothing asks for elevation, no machine-wide setting
is changed and nothing is signed. It writes only its own folder, the library folder and its own scheduled task (at the
Limited run level). The About tab shows what PowerShell sees for each script's signature; *not signed* is the normal
state. Where application control restricts PowerShell scripts (ConstrainedLanguage mode) the tool cannot run on that
PC: use one where it can.

## Where PowerShell refuses the file

*"Start-DownloadToolkit.ps1 cannot be loaded. The file ... is not digitally signed"* (`UnauthorizedAccess`) is the
execution policy, and it uses the same words in two cases. `Get-ExecutionPolicy -List` shows which one this PC is.

Look at the language mode first: `$ExecutionContext.SessionState.LanguageMode`. *ConstrainedLanguage* means that
application control (AppLocker, WDAC and similar) decides on this PC, not the execution policy. Nothing below helps
there - the line that starts the tool from text is answered with *"Method invocation is supported only on core types
in this language mode"*, and so is any other text given to that session. The tool then needs a PC where it may run,
or the approval of whoever runs the application control. The simple companion (see *The simple companion* below)
works in a browser and is not touched by this.

* **The scripts carry the "downloaded" mark** and the policy is RemoteSigned: the folder came out of a zip that a
  browser fetched, or it sits on a network share. Take the mark away in this folder, as the account that runs the
  tool, and start it as usual (from a share: copy the folder to a local disk):

  ```powershell
  Get-ChildItem -Recurse -Filter *.ps1 | Unblock-File
  ```

* **The policy wants every script signed** (AllSigned), or Group Policy sets the policy (the *MachinePolicy* or
  *UserPolicy* line) and the `-ExecutionPolicy Bypass` of the command line does not count. Start the tool from text,
  in a PowerShell window:

  ```powershell
  Set-Location 'C:\Tools\companion'     # the folder of Start-DownloadToolkit.ps1
  . ([scriptblock]::Create((Get-Content -Raw .\Start-DownloadToolkit.ps1)))
  ```

  The execution policy checks script files; text given to PowerShell at the prompt is not a file. The launcher sees
  that it was started this way and reads its building blocks as text too - the same files, the same list, the same
  order. The window, the checks and the log are the same; the log and the About tab say *started from text*, and a
  task registered from that session starts the same way (the *Command* row of the Schedule tab shows it).
  `$NoGui = $true` before the second line loads the functions without the window.

Starting from text needs no privilege and changes nothing on the PC. It is the operator's decision: where the owner
of the PC has asked for signed scripts on purpose, ask before using it.

## The simple companion: one page in a browser

The simple companion is for the PC where the Download Toolkit cannot run at all:

* **ConstrainedLanguage mode.** Application control (AppLocker, WDAC and similar) lets PowerShell start but holds it
  in ConstrainedLanguage mode. The toolkit needs .NET and a window, which that mode refuses, and so does any text
  given to such a session: the launcher stops with a message, and the start from text is answered with *"Method
  invocation is supported only on core types in this language mode"*.
* **Scripts blocked altogether.** A policy that runs no script at all, or no PowerShell for the account.

There `simple\Simple-Companion.html` does the part a browser can do - and a browser is all it needs. Open it in
Microsoft Edge or Google Chrome (a double-click). Nothing is installed, and no script runs outside the page. The page
offers links to click, works on the files it is given, and reads from the internet only when asked (*Check sources*,
*Read from the source*). It does by hand, and keeps straight, what the Download Toolkit does by itself: what is
deployed, where the next version is published, whether the file that was downloaded is the right one and is intact.

* **The versions file.** `deployed-versions.txt` is a plain text file that says what the site runs today, one product
  a line (`PuTTY = 0.83`, a note after `#`). `deployed-versions.example.txt` is the list to start from. Notepad works
  on the same file. The file is the site's own: it is git-ignored.
* **The page starts with a choice**: *Open versions file* carries on with the file there is; *Start a new list* gives
  the list the Download Toolkit itself starts with. There are no rows before that, so a list filled in beside an
  existing file is not saved over it by mistake - a new list saved under the name of an existing file replaces it.
* **The Settings tab** says what the site runs, as ticks: the Windows Server versions, the .NET Framework versions in
  use, the SQL Server versions and Management Studio, the software the page knows. A tick adds the rows of its
  product and taking it away removes them (after a Yes, when a row holds a version or a note). *Software of this
  site* takes anything else, with the page it is published on and its release notes when it has them; the file keeps
  those links on the product's line, between `<` and `>`. *Save* writes the file.
* **Open and Save.** *Open versions file* reads the file and *Save* writes it back: Edge and Chrome in place, other
  browsers as a download to put in place of the old file. A browser does not let a page choose the folder its file
  dialog starts in, so the first time the file is found by hand - or dragged from its folder onto the page, which
  needs no dialog. After that the page remembers the file: *Open versions file* opens the same one again (the
  browser asks whether it may), and the dialog starts in its folder.
* **Where the next version is published.** Every product the page knows has its links: the Update Catalog searched
  for the product, Microsoft's release list, the vendor's download page, the release notes. The catalogue search
  names no month, so it lists every release of the product with the newest first and never comes back empty (a
  month without a release - .NET Framework has such months - would).
* **Latest at the source, and the Status column.** *Check sources* reads the newest version where the vendor lets a
  page read its list - WinSCP, Wireshark, Notepad++, OpenSSH, Firefox ESR, 7-Zip; the same addresses and patterns as
  `data\products.psd1`. The Update Catalog, Microsoft Edge, PuTTY, VMware Tools and the others do not let a page read
  them: there the newest version is typed in from the link. The *Status* column compares it with the *Deployed*
  column: *Up to date* (green), or *Update* when the source has a newer one.
* **.NET Framework** has a row for each .NET version on each server version (4.8 and 4.8.1 on Server 2022), and each
  row's search names its version. The catalogue then lists two rows a month: the update for that version (*"3.5 and
  4.8.1"*) and one that names two versions (*"3.5, 4.8 and 4.8.1"*), which holds the files of both. The first is the
  one to take.
* **SQL Server** has a row for each version (2016 to 2025) and one for Management Studio; the Download Toolkit does
  not fetch the SQL Server updates. The catalogue lists a version's Cumulative Updates and its Security Updates
  together: the Cumulative Update, or the Security Update of the branch the servers are on (*CU* where a cumulative
  update has been installed, *GDR* where only security updates have). Management Studio from version 21 on has no
  installer file that holds the product: Microsoft's `vs_SSMS.exe` builds a folder (a *layout*) on a PC with
  internet, and that folder is what is carried across. The row's *Offline layout* link opens Microsoft's steps
  (*Management Studio* above; `SOURCES.md`, section 8).
* **A check of the downloaded file.** *Check a file* (or the file dropped on its row) reads the version of the file
  and says what the file is next to the deployed version: *Deployed* (green), *Newer*, *Older*. The version comes
  from the file name, and from inside the file as its Properties show it (*In the file*): the ProductVersion of an
  `.msi` - for Microsoft Edge and Google Chrome the version in its Comments - and the Product version of an `.exe`.
  Only the few places that hold it are read. Where the name carries no version the one inside is taken. A .NET
  Framework file names its .NET version (`ndp48`, `ndp481`, `ndp472`) and a SQL Server file its SQL Server version:
  on the row of another version it is a *Wrong file* (red). *Set as deployed* writes the file's version into the
  *Deployed* column once it is installed.
* **The file's hash against the source.** The page works out the file's SHA256 and SHA1. An Update Catalog file
  carries the catalogue's SHA1 in its name, and the page compares the two by itself. For the other files, *Read from
  the source* asks the vendor's own list for the SHA256 where a page may read it (WinSCP, Wireshark, Notepad++,
  OpenSSH, 7-Zip), and *Published hashes* opens the vendor's list for the rest (PuTTY, Firefox ESR, Microsoft Edge,
  Splunk). Such a list holds many hashes, and the page does the searching: Ctrl+A and Ctrl+C on the list, then
  *Search the copied list* (or the list pasted into the box, or its file dropped on the box or the row). The page
  looks for the file's own SHA256 in it and says what the list names beside it: the file, and its version where the
  list gives one (Microsoft's Edge list does). A hash that does not match, or a list without it, makes the row
  *Mismatch* (red). *Save CHECKSUMS.txt* writes the SHA256 of every file checked, to carry across with the files.
  7-Zip's installers carry no signature, and its row says so: for them the published SHA256 is the only check.

What the page does not do: find the newest Windows, .NET or SQL Server update by itself, download, read a file's
Authenticode signature (open the file's Properties, *Digital Signatures*: the row names who the signer must be),
keep the library or run on a schedule. Those stay with the Download Toolkit on a PC where it runs.

## Requirements

Windows PowerShell 5.1 with .NET Framework 4.x in FullLanguage mode; internet access, direct or through the system
proxy, to `catalog.update.microsoft.com`, `catalog.s.download.windowsupdate.com`,
`catalog.sf.dl.delivery.mp.microsoft.com` (the Server 2025 files), `api.msrc.microsoft.com` (the Security Update
Guide, unless the update ratings are switched off), `packages.vmware.com` and each vendor link in
`data\products.psd1`; the right to write the library folder. TLS 1.2 is used for every connection.

The hosts of the software entries, for a proxy or firewall allow-list:

| Product | Hosts |
|---|---|
| Microsoft Edge | `edgeupdates.microsoft.com`, `msedge.sf.dl.delivery.mp.microsoft.com` |
| PuTTY | `www.chiark.greenend.org.uk` (the team's page), `the.earth.li` (the download host that page links) |
| WinSCP | `winscp.net`, `cdn.winscp.net` |
| Notepad++, OpenSSH and 7-Zip (when ticked) | `api.github.com`, `github.com`, `release-assets.githubusercontent.com` |
| Wireshark | `www.wireshark.org` |
| Firefox ESR | `product-details.mozilla.org`, `archive.mozilla.org` |
| Splunk Universal Forwarder | `download.splunk.com` (the link given by hand and its `.sha256`) |
| SQL Server Management Studio (when ticked) | `aka.ms`, `download.visualstudio.microsoft.com` |

## Licence

PolyForm Noncommercial License 1.0.0, as the Airgap WinRM Toolkit (see `LICENSE` and `COMMERCIAL.md` in the toolkit
folder). Support and licensing: products@fusetech.com.au.
