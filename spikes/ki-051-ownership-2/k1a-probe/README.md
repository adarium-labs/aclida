# K1a feasibility probe (review T2)

A temporary change of `libs/cli` in the study worktree, measured, then reverted (`git checkout -- libs/`). Nothing
of it is committed under `libs/`. The change is `k1a.patch`: the command registry
(`Aclida.CLI.Command.Command_Vectors`, `aclida-cli-command.ads:813-814, 823`) becomes a
`SPARK.Containers.Formal.Unbounded_Vectors` of the real `Command` record (which holds a `Category_Access`, an
access-to-constant component), and `Commands : Command_Vector (Max_Commands)` loses its preallocation. The four calls
of the body (`Length`, `Append`, `Clear`, `Replace_Element`, `aclida-cli-command.adb:385-424`) are unchanged: the
unbounded container has the same operations, and `Append`'s precondition is the same bound (`Command_Id` has 256
values).

## Commands (repository root, `ulimit -v 6000000`, one job at a time)

```bash
# control, unmodified tree
alr -n -C libs/cli build                                                   > control-build.txt
PROOF_JOBS=2 tools/prove.sh cli -- -k --mode=flow                          > control-prove-flow.txt
tools/ci/check_prove_flow.sh control-prove-flow.txt tools/proof_baseline/cli.txt cli > control-check.txt
# probe, k1a.patch applied
alr -n -C libs/cli build                                                   > k1a-build.txt
PROOF_JOBS=2 tools/prove.sh cli -- -k --mode=flow                          > k1a-prove-flow.txt
tools/ci/check_prove_flow.sh k1a-prove-flow.txt tools/proof_baseline/cli.txt cli > k1a-check.txt
PROOF_JOBS=2 gmake prove-unit UNIT=libs/cli/src/aclida-cli-command.adb     > k1a-prove-unit.txt
gmake prove-diff CRATE=cli                                                 > k1a-prove-diff.txt
git checkout -- libs/
```

## Results

| step | control | K1a |
|---|---|---|
| `alr build` (development profile, `-gnatwe`) | rc 0 | rc 0, no compiler message on the changed unit |
| `prove.sh cli -- -k --mode=flow` | rc 0 | rc 0 |
| `check_prove_flow.sh` | "ok — no finding beyond the baseline", 30 findings | same, 30 findings |
| finding lines, normalised (no line numbers) | 35 | 35, identical (`diff` empty) |

The `comm: … not in sorted order` lines in the check outputs come from the existing script on this machine (they
also appear in the control) and do not change the verdict.

### Unit proof (`k1a-prove-unit.txt`, `k1a-prove-diff.txt`)

`prove-unit` on `aclida-cli-command.adb` (spec and body, level of `tools/prove.sh`): "ok cli (340s)", 32 findings,
0 errors, 32 unproved checks, the same count as the baseline's findings for this unit. `prove-diff CRATE=cli`:
**FAIL — 3 NEW findings**, all three `spark-containers-parameter_checks.ads:32,37,42 … postcondition might fail, in
instantiation at spark-containers-formal-unbounded_vectors.ads:114, in instantiation at aclida-cli-command.ads:814`.

They are not new defects. The baseline holds the same three checks for the bounded instance
(`tools/proof_baseline/cli.txt`: "in instantiation at spark-containers-formal-vectors.ads:N, in instantiation at
aclida-cli-command.ads:N", three lines), and those are gone from this run. They are the equivalence obligations
(`Eq_Reflexive`, `Eq_Symmetric`, `Eq_Transitive`) of `Commands_Equal`, declared without a visible body
(`aclida-cli-command.ads:501`). The normalised finding includes the instance path, so moving the instance shows up
as three removed and three added findings.

### Verdict and plan B

- The formal route works on the real `Command` record: no compiler message, flow gate unchanged, unit proof
  unchanged in count. The 2026-11-28 lesson does not apply: its errors came from the container's default equality
  on an `access all` element component (`Nullable_Argument_Access`, `aclida-cli-arguments.ads:154`); here the
  equality is the supplied `Commands_Equal` and `Category_Access` is `access constant` (`:193`).
- To keep `prove-diff` green, K1a must either supply the three equivalence lemmas of `Commands_Equal` (or give it
  an expression completion GNATprove can use), which removes the three checks for good (a net decrease), or ask
  the human for a baseline update (a rename). The first is recommended; it costs about half a day of proof work.
- Plan B (an `Ada.Containers.Vectors` registry behind a `SPARK_Mode => Off` private part) is not needed. It would also
  cost more: `aclida-cli-command` is a SPARK unit whose registry queries are proved, and hiding the registry would
  turn every query that reads it into an `Off` boundary.
- Not measured by this probe: the size gain and the vss suite (the protocol of SYNTHESIS.md § 5.3 does that in K1).
  The worktree's `.proof-cache/…/cli/last-run.txt` is the K1a capture; re-run `tools/prove.sh cli` before using
  `prove-diff` in this worktree again.
