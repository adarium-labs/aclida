# utf8-u7 — closing of the UTF-8 migration (ADR-0045): anystrings/uxstrings/vss_text leave the closure
Base: main 6aeac540  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u7  Branche: feat/utf8-u7-closing
Inventory: Haiku 146a7edd (2026-12-31), summary in notes.md § Inventaire.

| # | Sous-lot | Agent / rôle | Statut | Refus | Preuve |
|---|----------|--------------|--------|-------|--------|
| 0 | Lot state (notes, questions) | Haiku 5d2735e5 | oracle-passed | 0 | 1b850c37 |
| 1 | U7-1 Manifests and siblings: `libs/cli/alire.toml:44,54` (anystrings + pin), tracer vss_text KEPT (O-2), `spikes/ki-051-*` removed (O-1), closure check in build_all_crates.sh (O-4), docgen declares `aclida_terminal`, `tools/ci/siblings.txt:32,40` + `Makefile:160` + `.github/workflows/ci.yml:3-12` in the same commit; dependency-closure proof (alr tree per crate: no anystrings/uxstrings/vss_text) | Haiku 2bef7087, review Terra 6.1 e5690b9c SHIPS | oracle-passed | 0 | d4bbc712..862848e2, build/build-all/test/check-client/pre-review RC 0 |
| 2 | U7-2 Code remnants and gates: `String_Types` comments (8) and anystring/uxstring/vss comments (43) in libs/tools; `tools/check_client_no_ada2022.sh:153` fixture; `tools/i18n_extract/src/i18n_extract-walk.adb:62,109,121` (decision O-3); promote `workflow/utf8-u5f/check_no_anystrings.sh` to a permanent tooling check (O-4); workflow/ grep scripts stay historical (O-4); check_client fixture done in 862848e2 | Haiku 46ef2570 + fix 8d9f047c; review Astra 99fab390 SHIPS, Terra 6.1 803106fd SHIPS r2 | oracle-passed | 0 | 4c7aef73..6ae87fc0, extractor/pot/build/test/test-cli/pre-review RC 0 |
| 3 | U7-3 Docs: AGENTS.md (String representation, docgen 310 → measured), CLAUDE.md (toolchain/siblings), CONTRIBUTING.md:48-50,103, README.md:235, `.opencode/ada-lessons-learned.md` § String Types, `engine/workflow/tasks/{ads,architecture,llr,test-generation}.md`, `docs/guide/explanation/design-philosophy.md:71`, `docs/guide/how-to/use-aclida-in-a-crate.md` (pin + siblings table), STATUS.md, `docs/plans/2026-11-22-road-to-1.0.0.md:89-92`, `requirements-changes.md` § 6; historical docs policy O-5 | Haiku 37f89cbf + fix 6907a009, Sonnet a5e1ed91 (escalation); Astra 628b1e39 DNS r1, Terra 6.1 954e7f83 DNS r2, Astra 1e4947ae SHIPS r3 | oracle-passed | 2 | ae9bc6a4..65169448, check-workflow/links/pre-review RC 0 |
| 4 | U7-4 Interop guide page (decision A4): how-to UTF-8 interop with String/Wide_Wide_String/VSS-like callers, examples compiled and run (Diátaxis how-to, Mermaid only) | Haiku codeur | todo | 0 | |
| 5 | U7-5 Records: KI-001/004/037/046 closed as obsolete (each checked), ADR-0045 checked against the built state (l.76, interop page l.436-438), ADR-0006/0018 tombstones checked, ADR-0019:297 dated note (check-string-types-text-io.sh removed in U7, review P3), ADR-0046 amendment for the local Assertion_Policy pragmas (62 sites; text submitted to parent before commit) | Haiku fb07d8ce + fix aaa67b07; Astra bc1f1706 DNS r1, Astra 7e1d1003 DNS r2 → Sonnet 676efbed, Astra f1b717c1 DNS r3, Sonnet 82903042, Astra 4f92bb90 DNS r4 → Opus 360fd031, Astra 167cb2f3 SHIPS r5 | oracle-passed (drafts; ADR application after parent approval) | 4 | 854b8282..875b1376 |
| 6 | U7-6 Grouped ratchet proof + coverage (candidate `tools/coverage_baseline.json:80` docgen-errors 20 → 19): exact diff to parent BEFORE commit, human decision | runner + parent | todo | 0 | |
| 7 | U7-7 Closing: rebase on main, `closing` on the tower (pc-amd@pc-amd-wsl) + `ci-local-fast` on the VPS (heziode@paseo-agents), report.md, READY-TO-MERGE | runner Haiku | todo | 0 | |

Order: 1 → 2 → 3 → 4 → 5 → 6 → 7 (one writer at a time). Each sub-lot: coder gate (build + targeted tests,
`gmake test` full for 1 and 2), fresh Astra/Terra 6.1 review, SHIPS before the next.

Open decisions (blind Codex advisor before deciding): O-1 spikes `ki-051-*` fate; O-2 ada_tracer vss_text removal;
O-3 i18n_extract `String_Types.To_String_Type` matcher; O-4 form of the permanent no-anystrings check; O-5 historical
docs (docs/tech-specs, docs/requirements .sdoc, CHANGELOG) untouched or annotated; O-6 docgen explicit aclida_terminal.
