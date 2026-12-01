# gnat16-toolchain — questions (append only)

## Q1 — 2026-12-01 — orchestrator — T3 (User_Code.World flow finding)
GNATprove 16 flow reports high `"User_Code.World" is not written in "User_Code"` (libs/cli/src/aclida-cli-user_code.ads:30-31);
GNATprove 15 does not, source unchanged. Options: A) `Initializes => null, Elaborate_Body` + empty `SPARK_Mode => Off`
body (Astra advisor, tested clean, negative control detected); B) accept into cli baseline (112 → 113); C) refine World
to an imported volatile object.

A1 — 2026-12-01 — human (via parent): A. Document the new empty Off body under B-CB-1 in docs/proof/boundaries.md;
fresh Terra review.

## Q2 — 2026-12-01 — orchestrator — proof baselines
prove-diff stays red on text-only GNATprove 16 message changes (common 26, style 26, cli 83). Regenerate?

A2 — 2026-12-01 — human (via parent): yes, `prove-baseline-update` in a separate commit after Q1 (cli 112).

## Q3 — 2026-12-01 — orchestrator — closing gate host
remote_gate.sh closing cannot run this branch (host sibling pin check, GNAT 15 lockfile copy).

A3 — 2026-12-01 — human (via parent): (a) run the full closing line locally in the sandbox, under the machine lock,
fresh Haiku runner, on the final rebased commit; every step listed incl. check-coverage and prove-diff; RC table + hash.

## Q4 — 2026-12-01 — orchestrator — publish termicap a5401a2
A4 — 2026-12-01 — human (via parent): yes; the parent pushes termicap a5401a2 to GitHub (nothing to do in this lot).
