tasks\  -  the scripts Task Scheduler puts on servers
=================================================================

The toolkit never runs a script of this folder itself.  Task
Scheduler (Commands tab) puts it on the ticked servers as a scheduled
task that runs there as SYSTEM.

Send-EventsToSyslog.ps1   "Windows events to syslog": sends the ticked
                          categories of Windows events to a syslog
                          server as they are written.  It runs all the
                          time: from the moment it is deployed, and
                          after every start of the server.  What it
                          sends is data\syslog-events.psd1; where to is
                          set in the window (Settings...) and kept in
                          settings\tasks.json.

Run-DailyCheck.ps1        "Daily check": once a day it runs the checks
                          of every console on the server itself and
                          keeps what they found in a file beside
                          itself.  The toolkit fetches that file over
                          WinRM: with Check in the window, and by itself
                          when it starts.

Start-CustomTask.ps1      Runs a task of your own on a server: a script
                          of custom\, at the times of its schedule.  It
                          keeps what the script wrote and how the run
                          ended.

custom\                   The scripts of the tasks made with "Add
                          task..." in the window, <name>.ps1 each.  The
                          rest of such a task - what it is for, when it
                          runs - is in settings\tasks.json.  The folder
                          is the team's own and git-ignored.

Before a deployment the toolkit reads the script with the PowerShell
parser - it is not run here - and refuses one that is not valid
PowerShell, that holds a restart or a shutdown of the server, or that
was changed after it was signed.  A command such as Restart-Computer or
shutdown counts, a switch such as -Restart, and wusa, msiexec or dism
installing without /norestart in the same command.  A script of custom\
is held to the same when its task is saved.

Sign-Toolkit.ps1 signs the scripts of this folder with the rest.  A
server starts its task from the text of the script, so an execution
policy there does not ask for a signature.

On a server the files are in C:\WinRMToolkit\tasks\<task>\ and the task
is \WinRMToolkitTasks\<task>.  A server that sends to a second syslog
server has a second task: its folder and its name end with a number
(EventsToSyslog-2).  A task of your own has its name for both.  The
details are in MANUAL.md, under Task Scheduler.
