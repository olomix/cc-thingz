# background-job-terminal Specification

## Purpose

Defines where the council and the review rounds of an opsx-flow run open when the run is a Claude Code background job, whose environment belongs to another terminal, and what happens when no terminal can be reached.

## Requirements

### Requirement: Inherited terminal variables are ignored in a background job
In a background job the plugin's scripts SHALL use none of the inherited agterm and Rex variables to decide where a window opens or who sends a message. A run is a background job when `CLAUDE_JOB_DIR` is set and not empty.

#### Scenario: The daemon was started in Rex
- **WHEN** a background job with `REX_BLOCK` set starts a review round
- **THEN** no Rex command runs and the round does not open in that block

#### Scenario: The daemon was started in agterm
- **WHEN** a background job has the agterm variables of a session that is closed or belongs to other work
- **THEN** the council and the reviews do not open beside or over that session

#### Scenario: A message to the council
- **WHEN** a background job sends a later batch to the council
- **THEN** the message goes out without a sender address, and the chair receives it

### Requirement: Other sessions keep their behavior
Outside a background job the council SHALL open beside the driver's session, and a review round SHALL go through revmux's launcher, as before this change.

#### Scenario: A session in agterm
- **WHEN** `CLAUDE_JOB_DIR` is unset and the run is inside agterm
- **THEN** the council opens after the driver's session and the review runs in the launcher's overlay

#### Scenario: A session in Rex
- **WHEN** `CLAUDE_JOB_DIR` is unset and the run is in a Rex block
- **THEN** the review opens through the launcher's Rex split

### Requirement: The council check of a background job asks agterm itself
In a background job `council.sh check` SHALL succeed when the council's tools are installed and a running agterm reports an open window of this machine, and SHALL otherwise exit 5. It SHALL open nothing. A window that mirrors another host does not count.

#### Scenario: agterm runs
- **WHEN** a background job without any agterm variable runs the check, and agterm answers with an open window
- **THEN** the check exits 0 and no workspace or session was created

#### Scenario: agterm does not answer
- **WHEN** `agtermctl` is installed but the app does not run
- **THEN** the check exits 5 and its message says that this is a background job and that agterm does not answer

#### Scenario: agterm has no open window
- **WHEN** agterm answers and every window is closed
- **THEN** the check exits 5 and its message says so

#### Scenario: Only a mirrored window is open
- **WHEN** the only open window mirrors another host
- **THEN** the check exits 5, and no command of the council reaches that host

#### Scenario: agterm hangs
- **WHEN** agterm accepts a request and never answers it
- **THEN** the check ends within a limited time and exits 5

### Requirement: The check decides who gets a question
The skill SHALL send a finding that needs a decision to the council when `council.sh check` passes, whether or not the run has the variables of an agterm session, and to the user otherwise. Questions that the skill reserves for the user SHALL still go to the user.

#### Scenario: A background job that can reach agterm
- **WHEN** a background job without agterm variables triages a non-obvious finding and the check passes
- **THEN** the finding goes to the council

#### Scenario: A reserved question
- **WHEN** the same run has a question about the branch
- **THEN** the user is asked

### Requirement: The windows of a background job share one workspace
The council and the review rounds of a background job SHALL open as sessions in one agterm workspace whose name is `opsx-flow: <change> (<job id>)`. It SHALL be created when it does not exist, found again in whichever open window holds it, and the user's selection and focus SHALL stay as they are.

#### Scenario: The first window of the run
- **WHEN** a background job opens its first review round and no such workspace exists
- **THEN** the workspace is created in the frontmost window of this machine and the session is in it, not selected

#### Scenario: Another window is in front
- **WHEN** the workspace exists in one window and the user looks at another window
- **THEN** the next session opens in the existing workspace and no second one is created

#### Scenario: A mirrored window is in front
- **WHEN** the frontmost window mirrors another host and a window of this machine is open too
- **THEN** the workspace is created in the window of this machine

#### Scenario: A second change in the same job
- **WHEN** one background job runs a second change while the workspace of the first still exists
- **THEN** the second change gets a workspace with its own name

#### Scenario: Two jobs
- **WHEN** two background jobs run the same change
- **THEN** each has a workspace of its own

### Requirement: The council of a background job stays reachable
In a background job every council command SHALL find the council session in any open agterm window, and a start that fails SHALL leave no session behind and, when it is empty, no workspace.

#### Scenario: Another window is in front during the debate
- **WHEN** the user looks at another agterm window while the driver waits for the decision
- **THEN** the wait goes on and the council does not count as closed

#### Scenario: The start fails
- **WHEN** a member of the council does not start
- **THEN** the session is closed, the empty workspace is removed, and the command exits 1 with the reason

### Requirement: A review of a background job fills its own session
In a background job a review round SHALL run revmux as the main program of a new agterm session, not in an overlay, and the session SHALL close when revmux ends, unless the user added a pane or a companion session to it.

#### Scenario: A round
- **WHEN** a background job starts a review round and agterm answers
- **THEN** a session opens in the workspace with revmux's interface as its main screen, and no overlay is opened, and the session is the only review session of the job

#### Scenario: The next round
- **WHEN** a round has ended and another one starts
- **THEN** the session of the first round is gone and the new round has a new session

### Requirement: A round in its own session reports like the launcher
Such a round SHALL print revmux's report on stdout and exit with revmux's status. When revmux wrote no report, the exit status SHALL never be 0 or 1. When revmux did not run or its session closed early, the status SHALL be 3.

#### Scenario: The review found something
- **WHEN** revmux writes its report and exits 1
- **THEN** the report is on stdout, unchanged, and the exit status is 1

#### Scenario: The user closes the session
- **WHEN** the review's session is closed before revmux ends
- **THEN** the command exits 3 and says that the session closed before the review finished

#### Scenario: revmux fails without a report
- **WHEN** revmux exits 2 and writes no report
- **THEN** the exit status is 2 and revmux's error text is on stderr

#### Scenario: revmux is not installed
- **WHEN** `revmux` is not on `PATH`
- **THEN** the command exits 127 and opens no session

### Requirement: A review that does not start leaves nothing behind
When the session of a review was opened and revmux does not start in it, the command SHALL close exactly that session and remove the workspace when it is empty. After revmux has started the command SHALL NOT close the session. A signal that stops the command SHALL close nothing.

#### Scenario: The display sleeps
- **WHEN** agterm creates the session but does not start its program
- **THEN** the command gives up after a limited time, closes the session, removes the empty workspace and exits 3

#### Scenario: agterm refuses the session
- **WHEN** agterm answers and the new session is refused
- **THEN** the command exits 3 and no empty workspace remains

#### Scenario: The user added a split
- **WHEN** the user added a split to the review session and the review's pane is closed before revmux ends
- **THEN** the command exits 3 with the message of an early end, and the session with the user's shell stays open

#### Scenario: The command is stopped while the review runs
- **WHEN** a signal stops the command while revmux runs
- **THEN** the session stays open and the review runs to its end

#### Scenario: agterm starts the session's command again
- **WHEN** agterm runs the command of a review session a second time, for example after a restart
- **THEN** revmux does not run again

### Requirement: A review session gets the caller's environment
revmux in such a session SHALL run in the caller's directory, with the caller's `PATH` and the same configuration variables that revmux's launcher forwards. No environment value SHALL appear in a command line.

#### Scenario: Reviewers outside the default PATH
- **WHEN** `claude` and `codex` are in a folder that only the caller's `PATH` holds
- **THEN** the revmux in the session finds them

#### Scenario: A path with spaces
- **WHEN** the caller's directory or an argument contains spaces or quotes
- **THEN** revmux gets both unchanged

### Requirement: A round that agterm cannot show runs without a window
When a background job cannot reach agterm or cannot start the review there, the command SHALL try no other terminal and SHALL exit 3 with a message that names the background job. The skill SHALL then run that round without a window at once and tell the user how to follow it.

#### Scenario: agterm does not run
- **WHEN** a background job starts a review round and agterm does not answer
- **THEN** the round runs with `--no-tui` without a second attempt at a window, and the user gets the reason and the command to follow the log

#### Scenario: The user closed the review
- **WHEN** the review ran and its session was closed before the end
- **THEN** the message does not name this case, and the skill's ordinary steps for a failed window apply

### Requirement: The user learns where the windows are
When the run opens a session in a background job, the skill SHALL give the user the session's `agterm://session/<id>` link at once.

#### Scenario: A review starts
- **WHEN** a review round of a background job opens its session
- **THEN** the command prints the link on stderr while the review runs, and the skill passes it to the user

#### Scenario: The council starts
- **WHEN** the council of a background job is up
- **THEN** the skill passes the link from the output of `council.sh start` to the user

### Requirement: The workspace is removed only when it is empty
At the end of a run, and when the user stops it, the skill SHALL remove the workspace of the background job if it holds no session, and SHALL leave it otherwise.

#### Scenario: Everything is closed
- **WHEN** the run ends and the council and the reviews are closed
- **THEN** the workspace is gone

#### Scenario: The user's session is in it
- **WHEN** the user moved a session of their own into the workspace
- **THEN** the workspace and that session stay

#### Scenario: Not a background job
- **WHEN** the removal runs outside a background job, or no workspace exists
- **THEN** it changes nothing and succeeds
