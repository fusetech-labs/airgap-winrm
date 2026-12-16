settings\  -  what the Settings tab saved
=================================================================

settings.json is written by the Settings tab (Save settings) and read at
every start: its values are laid over the defaults in lib\01-Config.ps1.
It holds only what differs from those defaults:

  * the pre-action confirmations: which products are used here (VMware
    snapshot, Trellix Solidcore Update Mode, Airlock, any other step),
    so which Yes/No pop-ups come before every install and removal
  * change records: the change management system, the fields that must
    be filled in, and per action - change record required, a change
    record or a maintenance activity, or not recorded
  * the running log: command and reasoning lines, size, log retention
  * warnings, safety limits and Health thresholds
  * the Networks console (how long a connection that is not seen again
    is kept, the Migration view, the public address ranges your network
    uses inside) and the Shared Links console (when a licence or a
    contract counts as ending soon)

Change it on the Settings tab rather than by hand: every value is
checked there, and every change is written to the log with who made it.
A hand edit that does not fit is skipped at start-up with a warning in
the log, and the default stays.  Delete the file to go back to the
defaults.

software-shown.json (beside it) holds the packages the Software console
shows when the library has more than MaxSoftwareColumns - chosen in its
Software library window.  Delete it to show the first packages by name.

applications.json (beside it) holds the applications the administrators
named on the Networks tab: the name, its servers, a note, the servers
an administrator looked at and left apart from it (Reviewed), and - only
where the Migration view is in use - the strategy recorded for it.

portals.json (beside it) holds the links of the Shared Links tab, each with
its category, its support details and its licences and contracts.  No
password and no licence key belongs in it: the tab has no box for one,
and a licence row says where the key is kept instead.

tasks.json (beside it) holds the settings of the tasks of Task Scheduler
on the Commands tab: for "Windows events to syslog" its destinations -
for each the syslog server, the port and protocol, the format of a
message, its limits, the ticked categories of events, and the group
files and servers that send to it; for "Daily check" when it runs and
whether its results are fetched when the toolkit starts; and the tasks
made with "Add task...", for each its name, what it is for, when it
runs and who added it.  The script of such a task is not in the file:
it is tasks\custom\<name>.ps1.  No password belongs in it: every task
runs as SYSTEM.

applications.json, portals.json and tasks.json are shared by everybody
who uses this toolkit folder, and each is written by its own window:
change them there.  One that was edited by hand and can no longer be
read is shown as empty, and the next save keeps it aside as
<name>.unreadable-<when>.json before it writes a new one.

accounts\ (beside it) holds one file per administrator, named after the
Windows account the toolkit runs as: the accounts of their list on the
O/S Patching tab (Accounts...) and what each is for - group files,
domains, servers, every other server.  Names only: no password is ever
written to it, and each window asks for a password once, when it is
first needed.  Change it in the Accounts window.

patch-runs.json (beside it) is the tool's note of every OS patch run it
has handed to a server as a SYSTEM task and not recorded yet: server,
run stamp, KBs, files, who, when, the change record.  The O/S Patching
grid shows those rows as INSTALLING from it, also after a restart, and
nothing else is installed on such a server until a status check has
read the result from it.  Written and cleared by the tool; delete it
only if a server's run is certainly over and the row will not clear
(a status check or "Analyse a failure" normally does that).

spoke.json (beside it) is written by Start-WinRMToolkit.ps1 -Spoke on a
server the hub cannot reach over WinRM: the hub folder (the toolkit
folder of the hub, a share or a copy, holding patches\ and software\)
and the results folder (where that copy writes its results file).  The
spoke asks for both at every start and offers these as the answers.

settings\*.json and settings\accounts\ are git-ignored: they describe
YOUR environment.
