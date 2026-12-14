tasks\  -  the scripts Task Scheduler puts on servers
=================================================================

The toolkit never runs a script of this folder itself.  Task
Scheduler (Commands tab) puts it on the ticked servers as a scheduled
task that runs there as SYSTEM, from the moment it is deployed and after
every start of the server.

Send-EventsToSyslog.ps1   "Windows events to syslog": sends the ticked
                          categories of Windows events to a syslog
                          server as they are written.  What it sends is
                          data\syslog-events.psd1; where to is set in
                          the window (Settings...) and kept in
                          settings\tasks.json.

Before a deployment the toolkit reads the script with the PowerShell
parser - it is not run here - and refuses one that is not valid
PowerShell, that holds anything that restarts or shuts down a server, or
that was changed after it was signed.

Sign-Toolkit.ps1 signs the scripts of this folder with the rest.  A
server starts its task from the text of the script, so an execution
policy there does not ask for a signature.

On a server the files are in C:\WinRMToolkit\tasks\<task>\ and the task
is \WinRMToolkitTasks\<task>.  The details are in MANUAL.md, under Task
Scheduler.
