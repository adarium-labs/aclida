#!/usr/bin/env python3
"""run_detached.py - run a command in a new POSIX session (no controlling terminal).

Why this exists
---------------
Termicap's background-colour probe (Detect_Theme, used by libs/style) opens
/dev/tty unconditionally and waits for an OSC 11 reply. On a developer's
terminal that answers OSC 11, the probe succeeds and the style tests that
expect Unknown fail. A process started with setsid(2) has no controlling
terminal, so open("/dev/tty") fails at once and the probe reports no answer,
which leaves the COLORFGBG fallback (cleared by the test guard) to decide.

What it does
------------
- Starts ARGV in a new session (subprocess start_new_session=True) and waits.
  The child then leads its own process group, whose id is the child's pid.
- Forwards SIGINT, SIGTERM and SIGHUP to that whole process group (killpg), so
  the descendants of the command are signalled too, not only the direct child.
- After a forwarded signal, waits until the group is empty: the descendants
  have ended before the launcher returns, so the caller writes its result (and
  releases any lock the descendants inherited) only after them. A descendant
  still alive after RUN_DETACHED_GRACE_SECONDS (default 10) gets SIGKILL; if it
  survives that too, a warning is printed after 5 s and the launcher returns.
  A descendant that moved to another process group (setsid) is not reached.
- Exit status: the child's status, exactly. If the child died from signal N,
  the status is 128+N (shell convention), never 0.
- Exit 2 when no command is given; 127 when the command cannot be started.

Usage
-----
    tools/run_detached.py -- ARGV...

Test override: RUN_DETACHED_GRACE_SECONDS (seconds, a non-negative number). It is a test hook: it is
honoured only when RUN_DETACHED_TEST_HOOKS=1 is set too; otherwise the default (10 s) applies.

Portable: Python 3 standard library only (Linux and macOS).
"""

import os
import signal
import subprocess
import sys
import time

USAGE = "usage: run_detached.py -- ARGV..."
EXIT_USAGE = 2
EXIT_NOT_STARTED = 127
FORWARDED_SIGNALS = (signal.SIGINT, signal.SIGTERM, signal.SIGHUP)
GRACE_ENV = "RUN_DETACHED_GRACE_SECONDS"
TEST_HOOKS_ENV = "RUN_DETACHED_TEST_HOOKS"
DEFAULT_GRACE_SECONDS = 10.0
KILL_WAIT_SECONDS = 5.0
POLL_SECONDS = 0.1


def grace_seconds():
    """The grace delay. RUN_DETACHED_GRACE_SECONDS is ignored unless RUN_DETACHED_TEST_HOOKS=1."""
    if os.environ.get(TEST_HOOKS_ENV) != "1":
        return DEFAULT_GRACE_SECONDS
    try:
        value = float(os.environ.get(GRACE_ENV, ""))
    except ValueError:
        return DEFAULT_GRACE_SECONDS
    return value if value >= 0 else DEFAULT_GRACE_SECONDS


def group_alive(pgid):
    try:
        os.killpg(pgid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


def signal_group(pgid, signum):
    try:
        os.killpg(pgid, signum)
    except ProcessLookupError:
        pass


def drain_group(pgid, grace):
    """Waits until no process is left in the group. SIGKILL after the grace delay; False if one survives."""
    deadline = time.monotonic() + grace
    killed = False
    while group_alive(pgid):
        if time.monotonic() >= deadline:
            if killed:
                return False
            signal_group(pgid, signal.SIGKILL)
            killed = True
            deadline = time.monotonic() + KILL_WAIT_SECONDS
        time.sleep(POLL_SECONDS)
    return True


def main(argv):
    if argv and argv[0] == "--":
        argv = argv[1:]
    if not argv:
        print(f"run_detached.py: missing command; {USAGE}", file=sys.stderr)
        return EXIT_USAGE

    relayed = []
    child = None

    def forward(signum, _frame):
        relayed.append(signum)
        if child is not None:
            signal_group(child.pid, signum)

    # Installed BEFORE the launch: a caught signal is reset to its default disposition by exec, whatever
    # the caller set. bash ignores SIGINT for a background job, and that ignore would otherwise reach
    # the command and every descendant, which then would not stop on a relayed Ctrl-C.
    for signum in FORWARDED_SIGNALS:
        signal.signal(signum, forward)

    try:
        child = subprocess.Popen(argv, start_new_session=True)
    except OSError as error:
        print(f"run_detached.py: cannot start {argv[0]!r}: {error.strerror}", file=sys.stderr)
        return EXIT_NOT_STARTED
    for signum in relayed:
        signal_group(child.pid, signum)

    status = child.wait()
    if relayed and not drain_group(child.pid, grace_seconds()):
        print("run_detached.py: a descendant of the command survived SIGKILL; check the host", file=sys.stderr)
    if status < 0:
        return 128 - status
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
