# W4-CLOSE — integration state at the close of W4 (build system, scripts, examples, CI)

Integration `track2/w2-integration` after merging every W4 line and the work sequenced with it:
W4-RD `5ad1944`, W4-RC `e777999`, W4-RB `d98e132`, W4-RE2 `d1372c9`, W4-RE1 `9bb143a`, A39 shell
backends `ced97e7` (+ coverage task `326e361`), W4-RC2 `3987572`, W4-RA `4b9393b`, PROV-SENS
`39f0aa4`; then `.pot` reference refresh `5d4c519` and the coverage baseline ratchet `e0d508b`.
Human decisions A58-A95 (`questions.md` on `track2/w2-review`). Gate re-run by the orchestrator.

| # | Step | Exit | Result |
|---|---|---|---|
| 1-2 | builds dev / release | 0 / 0 | zero compiler messages (`-gnatwe` on every first-party library, test and example project) |
| 3 | `gmake test` | 0 | cli 2245, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28 — 0 failures |
| 4 | `run-all-backends.sh` | 0 | ok ×5 + probes |
| 5-6 | e2e TERM=dumb / xterm-256color | 0 / 0 | 161 ok / 0 FAIL each |
| 7 | format | 0 | no drift |
| 8-9 | validate-reqs / trace-check | 0 / 0 | 0 errors; NO uncovered statement |
| 10 | check-workflow | 0 | ok |
| 11 | `.pot` check | 1 → 0 | stale `#:` references after the PROV-SENS merge; regenerated (`5d4c519`, references only) |
| 12 | `gmake report` | 0 | stmt+mcdc 82.37 % (21882 / 26564), ratchet green; baseline raised 82.06 % → 82.37 % (`e0d508b`) |
| 13 | flow | 1 (KI-039) | 300 unique — unchanged |

W4 outcome: CI at full parity against published sibling pins (fail-closed checkout); reproducible
tracer (exact pins + drift check); coverage gate with complete inventory and ratchet; fail-closed
script gates (bash 3.2); `-gnatwe` everywhere; honest example goldens; the A39 shell-backends
feature; PROV-SENS (provider / declared sensitivity masked in every diagnostic, excerpt redaction,
display-width excerpts; residual limits KI-041). Carried: CI never executed on a GitHub runner
(untested items listed in W4-RA-report); Linux tracer solve untested; weak-test backlog (W3 list).
