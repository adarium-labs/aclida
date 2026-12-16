#!/usr/bin/env python3
"""gate_detach.py - detached gate runs: launch them, wait for them, read their state.

Why this exists
---------------
An agent's shell cuts any foreground command at about 110 s, and a gate client that
waits for its steps in the foreground dies with it. This tool lets the client start
itself detached (remote_gate.sh --detach) and returns at once with a run id; the
state of the run is then read with `wait`, in bounded polls, without any ssh.

Subcommands
-----------
    gate_detach.py launch --kind {remote,local} --script PATH --cwd DIR [--sha SHA] [--state DIR] -- ARGV...
        Creates the run state, starts the pilot in a new session and waits (at most
        10 s) for its acknowledgement: the pilot wrote its pid, which it does only
        once it holds the run lock. Prints `state=accepted run=<id>` and a `wait:`
        hint (remote-gate-wait or local-gate-wait), exit 0. An acknowledgement that
        does not come (or a pilot that dies first) prints a message, exit 1.
        --state (local runs) is the absolute state dir the dead message names.

    gate_detach.py wait RUN [--seconds N]
        Waits at most N seconds (0..90, default 90; 0 = look once) and prints the state.
        Polls every 2 s. Never runs ssh.

    gate_detach.py pilot RUNDIR
        Internal: started by `launch`. Holds the run lock for its whole life, runs
        `bash SCRIPT [--expect-sha SHA] ARGV...` (cwd and the kind's option from
        request.json), relays SIGINT, SIGTERM and SIGHUP to that script, and writes
        final.rc after the report is closed. The script's own traps and detached host
        steps are not touched.

Test hooks: GATE_DETACH_TEST_ACCEPT_TIMEOUT (seconds), GATE_DETACH_TEST_PILOT_STALL (seconds
before the pilot acknowledges) and GATE_DETACH_TEST_CRASH_BEFORE_ACK (exit code of a pilot that
dies before acknowledging) are honoured only when GATE_DETACH_TEST_HOOKS=1, as in run_detached.py.

Run state: $ACLIDA_GATE_RUNS, or ~/.cache/aclida-gate/runs; one directory per run,
created 0700 and exclusively (uuid4 hex id):
    request.json  kind, script, cwd, argv, sha, date
    pid           pid of the pilot
    lock          write lock (fcntl.lockf) held by the pilot until it ends
    report        stdout of the script
    driver.log    stderr of the script and of the pilot
    final.rc      exit status of the script (128+N when it died from signal N)

`wait` prints the report and, when the script failed or left no table, the last 30
lines of driver.log, then the final line `state=<s> run=<id>` (plus ` gate_rc=<n>`
once final.rc exists). States and exit codes of `wait`:
    ok 0 | failed 1 | running 10 | dead 11 | unknown 12 | usage 2
dead: no final.rc and no lock holder (the pilot ended without a result).

Portable: Python 3 standard library only (Linux and macOS).
"""

import argparse
import errno
import fcntl
import json
import os
import re
import shlex
import signal
import subprocess
import sys
import time
import uuid
from datetime import datetime, timezone

RUN_ID_RE = re.compile(r"^[0-9a-f]{32}$")
SHA_RE = re.compile(r"^[0-9a-f]{40}$")
TABLE_HEADER_RE = re.compile(r"^step\s+\|\s+RC\s+\|", re.MULTILINE)
KINDS = ("remote", "local")
# Option through which a kind receives the commit its pilot must run (ref-moved check).
EXPECT_ARG = {"remote": "--expect-sha", "local": "--expect-sha"}
# make target that reads a run of a kind (printed as the wait hint).
WAIT_TARGET = {"remote": "remote-gate-wait", "local": "local-gate-wait"}
# How a run of a kind is resumed by hand: make target and its argument variable.
RESUME_MAKE = {"remote": ("remote-gate", "REMOTE_ARGS")}
NOT_DONE_NOTE = {"remote": "une étape distante peut encore tourner", "local": "une étape locale peut encore tourner"}
# Where a local run keeps its per-step results when the launcher did not say (see cmd_launch --state).
LOCAL_STATE_DEFAULT = "~/.cache/aclida-local-gate/<branche>"
ACCEPT_TIMEOUT = 10.0
WAIT_MAX = 90
POLL_SECONDS = 2.0
TAIL_LINES = 30
STATE_CODES = {"ok": 0, "failed": 1, "running": 10, "dead": 11, "unknown": 12}
LOCK_BUSY_ERRNOS = (errno.EAGAIN, errno.EACCES)


def test_hook(name):
    """Value of a test-only variable; None unless GATE_DETACH_TEST_HOOKS=1 is set too."""
    if os.environ.get("GATE_DETACH_TEST_HOOKS") != "1":
        return None
    return os.environ.get(name) or None


def runs_base():
    """Directory holding one state directory per run."""
    return os.environ.get("ACLIDA_GATE_RUNS") or os.path.join(os.path.expanduser("~"), ".cache", "aclida-gate", "runs")


def log(message):
    """Message of the pilot or of a launcher, on stderr (driver.log for the pilot)."""
    print(f"gate-detach: {message}", file=sys.stderr, flush=True)


def utc_now():
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def create_run_dir(base):
    """Creates a fresh 0700 run directory; returns (run_id, path). Raises OSError."""
    os.makedirs(base, mode=0o700, exist_ok=True)
    for _ in range(8):
        run_id = uuid.uuid4().hex
        path = os.path.join(base, run_id)
        try:
            os.mkdir(path, 0o700)
        except FileExistsError:
            continue
        return run_id, path
    raise OSError(f"no free run id under {base}")


def write_atomic(path, text):
    """Writes a file through a temporary name and renames it: readers see all or nothing."""
    tmp = f"{path}.tmp.{os.getpid()}"
    try:
        with open(tmp, "w", encoding="utf-8") as handle:
            handle.write(text)
        os.replace(tmp, path)
    except OSError:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def lock_held(run_dir):
    """True while a pilot holds the run lock. A missing lock file counts as free."""
    try:
        fd = os.open(os.path.join(run_dir, "lock"), os.O_RDWR)
    except FileNotFoundError:
        return False
    try:
        try:
            fcntl.lockf(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError as exc:
            if exc.errno in LOCK_BUSY_ERRNOS:
                return True
            raise
        fcntl.lockf(fd, fcntl.LOCK_UN)
        return False
    finally:
        os.close(fd)


def read_final(run_dir):
    """Exit status of the script once final.rc exists, else None."""
    try:
        with open(os.path.join(run_dir, "final.rc"), encoding="utf-8") as handle:
            return int(handle.read().strip())
    except FileNotFoundError:
        return None


def read_request(run_dir):
    with open(os.path.join(run_dir, "request.json"), encoding="utf-8") as handle:
        return json.load(handle)


def tail_lines(path, count):
    """Last `count` lines of a text file as bytes, each ending with a newline; b'' when absent."""
    try:
        with open(path, "rb") as handle:
            lines = handle.read().splitlines(keepends=True)
    except FileNotFoundError:
        return b""
    data = b"".join(lines[-count:])
    if data and not data.endswith(b"\n"):
        data += b"\n"
    return data


def emit(data):
    sys.stdout.buffer.write(data)
    sys.stdout.buffer.flush()


def replay_report(run_dir):
    """The script's stdout, as it was printed; b'' when there is none."""
    try:
        with open(os.path.join(run_dir, "report"), "rb") as handle:
            data = handle.read()
    except FileNotFoundError:
        return b""
    if data and not data.endswith(b"\n"):
        data += b"\n"
    return data


def usage(message):
    print(f"gate-detach: {message}", file=sys.stderr)
    return 2


# ---------------------------------------------------------------------------
# launch
# ---------------------------------------------------------------------------
def cmd_launch(args):
    if args.kind not in KINDS:
        return usage(f"unknown kind '{args.kind}'")
    if args.sha is not None and not SHA_RE.match(args.sha):
        return usage(f"--sha must be a full commit id, got '{args.sha}'")
    if args.state is not None and not os.path.isabs(args.state):
        return usage(f"--state must be an absolute path, got '{args.state}'")
    if not os.path.isfile(args.script):
        return usage(f"script not found: {args.script}")
    if not os.path.isdir(args.cwd):
        return usage(f"cwd not found: {args.cwd}")
    if args.lock is not None and args.kind != "local":
        return usage("--lock is for the local kind")
    # The state lock is taken before any run state exists, without waiting: a second launch on the same
    # state dir is refused here (exit 2, no run dir). The lock then passes to the pilot, which keeps it
    # while its driver lives; this launcher closes its copy once the pilot is acknowledged (or failed).
    lock_fd = None
    if args.lock is not None:
        try:
            lock_fd = take_lock(args.lock)
        except OSError as exc:
            print(f"gate-detach: cannot take the lock {args.lock}: {exc}", file=sys.stderr)
            return 1
        if lock_fd is None:
            print(f"gate-detach: another local-gate run holds {args.lock}: wait for it to end", file=sys.stderr)
            return 2
    try:
        return launch_pilot(args, lock_fd)
    finally:
        if lock_fd is not None:
            os.close(lock_fd)


def take_lock(path):
    """Takes the state lock of a local run without waiting. Returns the descriptor (not inheritable
    unless passed on), or None when another run holds it. Creates the state dir and the lock file."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    fd = os.open(path, os.O_RDWR | os.O_CREAT, 0o600)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError as exc:
        os.close(fd)
        if exc.errno in LOCK_BUSY_ERRNOS:
            return None
        raise
    return fd


def launch_pilot(args, lock_fd):
    argv = list(args.argv)
    base = runs_base()
    try:
        run_id, run_dir = create_run_dir(base)
        request = {
            "kind": args.kind,
            "script": os.path.abspath(args.script),
            "cwd": os.path.abspath(args.cwd),
            "argv": argv,
            "sha": args.sha,
            "state": args.state,
            "state_lock_fd": lock_fd,
            "date": utc_now(),
        }
        write_atomic(os.path.join(run_dir, "request.json"), json.dumps(request, indent=2) + "\n")
    except OSError as exc:
        print(f"gate-detach: cannot create the run state under {base}: {exc}", file=sys.stderr)
        return 1
    driver_log = os.path.join(run_dir, "driver.log")
    accept_timeout = ACCEPT_TIMEOUT
    override = test_hook("GATE_DETACH_TEST_ACCEPT_TIMEOUT")
    if override:
        accept_timeout = float(override)
    with open(driver_log, "ab") as log_handle:
        pilot = subprocess.Popen(
            [sys.executable, os.path.abspath(__file__), "pilot", run_dir],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=log_handle,
            start_new_session=True,
            pass_fds=(lock_fd,) if lock_fd is not None else (),
        )
    deadline = time.monotonic() + accept_timeout
    while True:
        # The pilot writes its pid only once it holds the run lock: the pid file is the acknowledgement,
        # and it stays valid even when a fast script has already ended the pilot.
        if os.path.exists(os.path.join(run_dir, "pid")):
            break
        code = pilot.poll()
        if code is not None:
            print(f"gate-detach: the pilot ended before it was acknowledged (code {code}); see {driver_log}",
                  file=sys.stderr)
            return 1
        if time.monotonic() >= deadline:
            pilot.terminate()
            print(f"gate-detach: the pilot was not acknowledged within {accept_timeout:g} s; see {driver_log}",
                  file=sys.stderr)
            return 1
        time.sleep(0.1)
    print(f"state=accepted run={run_id}")
    print(f"wait: gmake {WAIT_TARGET[args.kind]} RUN={run_id}")
    return 0


# ---------------------------------------------------------------------------
# pilot (internal)
# ---------------------------------------------------------------------------
def cmd_pilot(args):
    run_dir = args.run_dir
    request = read_request(run_dir)
    stall = test_hook("GATE_DETACH_TEST_PILOT_STALL")
    if stall:
        time.sleep(float(stall))
    crash = test_hook("GATE_DETACH_TEST_CRASH_BEFORE_ACK")
    if crash:
        log("test hook: the pilot ends before its acknowledgement")
        return int(crash)
    child = None
    pending = []

    def relay(signum, _frame):
        # Installed before the acknowledgement, so no signal can reach the default action first.
        # A signal that comes before the script exists is kept and forwarded once it does.
        if child is None:
            pending.append(signum)
            return
        log(f"relayed signal {signum} to the script")
        try:
            child.send_signal(signum)
        except ProcessLookupError:
            pass

    for signum in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(signum, relay)
    lock_fd = os.open(os.path.join(run_dir, "lock"), os.O_RDWR | os.O_CREAT, 0o600)
    try:
        fcntl.lockf(lock_fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError as exc:
        if exc.errno in LOCK_BUSY_ERRNOS:
            log("another pilot holds the run lock; nothing launched")
            os.close(lock_fd)
            return 1
        raise
    write_atomic(os.path.join(run_dir, "pid"), f"{os.getpid()}\n")
    expect = []
    flag = EXPECT_ARG.get(request["kind"])
    if flag and request.get("sha"):
        expect = [flag, request["sha"]]
    # The state lock of a local run, taken by the launcher: the driver gets it with --lock-fd (the same
    # number, passed on), and this pilot keeps its copy until the driver has ended (see below).
    state_fd = request.get("state_lock_fd")
    state_args = ["--lock-fd", str(state_fd)] if state_fd is not None else []
    state_pass = (state_fd,) if state_fd is not None else ()
    final_path = os.path.join(run_dir, "final.rc")
    log(f"pilot {os.getpid()} started {utc_now()}: {request['kind']} {' '.join(request['argv'])}")
    with open(os.path.join(run_dir, "report"), "wb") as report:
        try:
            child = subprocess.Popen(
                ["bash", request["script"], *expect, *state_args, *request["argv"]],
                cwd=request["cwd"],
                pass_fds=state_pass,
                stdin=subprocess.DEVNULL,
                stdout=report,
            )
        except OSError as exc:
            log(f"cannot start the script: {exc}")
            if state_fd is not None:
                os.close(state_fd)
            write_atomic(final_path, "127\n")
            return 127
        for signum in pending:
            relay(signum, None)
        code = child.wait()
    # The state lock ends with the driver (a driver killed by a signal ends the wait too): closed before
    # the result is written, so that a reader who sees final.rc can start the next run at once. A killed
    # pilot does not free it while its driver lives: the driver's own copy keeps it.
    if state_fd is not None:
        os.close(state_fd)
    status = 128 - code if code < 0 else code
    write_atomic(final_path, f"{status}\n")
    log(f"pilot ended {utc_now()}: script status {status}")
    os.close(lock_fd)
    return 0


# ---------------------------------------------------------------------------
# wait
# ---------------------------------------------------------------------------
def state_line(state, run_id, gate_rc=None):
    line = f"state={state} run={run_id}"
    if gate_rc is not None:
        line += f" gate_rc={gate_rc}"
    print(line)
    return STATE_CODES[state]


def finish(run_dir, run_id, gate_rc):
    """Terminal state: the report, the driver tail when there is no table or the script failed."""
    report = replay_report(run_dir)
    emit(report)
    if gate_rc != 0 or not TABLE_HEADER_RE.search(report.decode("utf-8", "replace")):
        emit(tail_lines(os.path.join(run_dir, "driver.log"), TAIL_LINES))
    return state_line("ok" if gate_rc == 0 else "failed", run_id, gate_rc)


def resume_command(request):
    """The make command that resumes a run whose pilot died, without a second --resume.

    The value is the argv joined for a shell, then quoted as one word: a copied line runs no
    substitution, and `shlex.split` of the value gives back exactly the arguments."""
    target, variable = RESUME_MAKE.get(request["kind"], ("remote-gate", "REMOTE_ARGS"))
    argv = [token for token in request["argv"] if token != "--resume"]
    return f"gmake {target} DETACH=1 {variable}={shlex.quote(shlex.join(['--resume', *argv]))}"


def dead_lines(request):
    """What `wait` prints for a run whose pilot died without a result, before the state line."""
    if request["kind"] == "local":
        # No --resume locally: the steps that still lack a .rc are launched again by hand, nothing else.
        state = request.get("state") or LOCAL_STATE_DEFAULT
        return [
            "dead: pilote terminé sans résultat ; une étape locale peut encore tourner",
            "les étapes locales tournent dans le groupe de contrôle du pilote : elles ont pu mourir avec lui "
            "(redémarrage du démon d'agents)",
            f"lire {state}/<étape>.rc ; une étape sans .rc dont le runner tourne encore : attendre",
            "resume: relancer seulement les étapes sans .rc : "
            'gmake local-gate DETACH=1 LOCAL_ARGS="<étapes sans .rc>" (jamais closing entier)',
        ]
    note = NOT_DONE_NOTE.get(request["kind"], "une étape peut encore tourner")
    return [f"dead: pilote terminé sans résultat ; {note}", f"resume: {resume_command(request)}"]


def finish_dead(run_dir, run_id):
    emit(replay_report(run_dir))
    emit(tail_lines(os.path.join(run_dir, "driver.log"), TAIL_LINES))
    for line in dead_lines(read_request(run_dir)):
        print(line)
    return state_line("dead", run_id)


def cmd_wait(args):
    if not re.fullmatch(r"[0-9]+", args.seconds) or int(args.seconds) > WAIT_MAX:
        return usage(f"--seconds must be an integer from 0 to {WAIT_MAX}, got '{args.seconds}'")
    seconds = int(args.seconds)
    run_id = args.run
    if not RUN_ID_RE.match(run_id):
        return state_line("unknown", run_id)
    run_dir = os.path.join(runs_base(), run_id)
    if not os.path.isdir(run_dir):
        return state_line("unknown", run_id)
    deadline = time.monotonic() + seconds
    while True:
        gate_rc = read_final(run_dir)
        if gate_rc is not None:
            return finish(run_dir, run_id, gate_rc)
        if not lock_held(run_dir):
            # The pilot may have written final.rc between the two looks: read it once more.
            gate_rc = read_final(run_dir)
            if gate_rc is not None:
                return finish(run_dir, run_id, gate_rc)
            return finish_dead(run_dir, run_id)
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            return state_line("running", run_id)
        time.sleep(min(POLL_SECONDS, remaining))


# ---------------------------------------------------------------------------
# entry point
# ---------------------------------------------------------------------------
def build_parser():
    parser = argparse.ArgumentParser(prog="gate_detach.py", description=__doc__.split("\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    launch = sub.add_parser("launch", help="start a detached run")
    launch.add_argument("--kind", required=True)
    launch.add_argument("--script", required=True)
    launch.add_argument("--cwd", required=True)
    launch.add_argument("--sha")
    launch.add_argument("--state", help="absolute state dir of a local run (named in the dead message)")
    launch.add_argument("--lock", help="local runs: the state lock file, taken without waiting before the launch")
    launch.add_argument("argv", nargs="*", help="arguments of the script, after --")
    wait = sub.add_parser("wait", help="wait for a run and print its state")
    wait.add_argument("run")
    wait.add_argument("--seconds", default=str(WAIT_MAX))
    pilot_parser = sub.add_parser("pilot", help=argparse.SUPPRESS)
    pilot_parser.add_argument("run_dir")
    return parser


def main(argv=None):
    args = build_parser().parse_args(argv)
    if args.command == "launch":
        return cmd_launch(args)
    if args.command == "wait":
        return cmd_wait(args)
    return cmd_pilot(args)


if __name__ == "__main__":
    sys.exit(main())
