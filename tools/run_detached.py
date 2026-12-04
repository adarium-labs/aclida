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
- Forwards SIGINT, SIGTERM and SIGHUP to the child, because the child is no
  longer in the terminal's foreground process group and would otherwise keep
  running after Ctrl-C.
- Exit status: the child's status, exactly. If the child died from signal N,
  the status is 128+N (shell convention), never 0.
- Exit 2 when no command is given; 127 when the command cannot be started.

Usage
-----
    tools/run_detached.py -- ARGV...

Portable: Python 3 standard library only (Linux and macOS).
"""

import signal
import subprocess
import sys

USAGE = "usage: run_detached.py -- ARGV..."
EXIT_USAGE = 2
EXIT_NOT_STARTED = 127
FORWARDED_SIGNALS = (signal.SIGINT, signal.SIGTERM, signal.SIGHUP)


def main(argv):
    if argv and argv[0] == "--":
        argv = argv[1:]
    if not argv:
        print(f"run_detached.py: missing command; {USAGE}", file=sys.stderr)
        return EXIT_USAGE

    try:
        child = subprocess.Popen(argv, start_new_session=True)
    except OSError as error:
        print(f"run_detached.py: cannot start {argv[0]!r}: {error.strerror}", file=sys.stderr)
        return EXIT_NOT_STARTED

    def forward(signum, _frame):
        try:
            child.send_signal(signum)
        except ProcessLookupError:
            pass

    for signum in FORWARDED_SIGNALS:
        signal.signal(signum, forward)

    status = child.wait()
    if status < 0:
        return 128 - status
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
