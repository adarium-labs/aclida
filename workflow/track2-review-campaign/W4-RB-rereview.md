VERDICT: DO NOT SHIP (blocking findings: 2)

QUESTION: `ffc3576` deliberately makes feature-scoped `check-coverage` fail on violations, but this batch makes unrestricted `gmake report` pass with 3,728 non-exempted stmt+mcdc violations (the current report is 81% fully covered), even though `docs/architecture/02-constraints.md:113` states a minimum 95% code-coverage policy. Is the release/report policy intentionally only evidence completeness, or must it enforce the stated threshold (preferably as a committed-baseline ratchet so an individual feature need not close the existing debt)? Until decided, C3 is only partially closed/reframed: empty and some truncated evidence now fail, but a green report remains compatible with repository-wide coverage non-compliance.

```json
{
  "reviewer": "pi/gpt-5.6",
  "target": "git diff 0a66e1f..58d49c9 (W4-RB)",
  "verdict": "do_not_ship",
  "findings": [
    {
      "id": "F1",
      "priority": "P1",
      "confidence": "high",
      "category": "build",
      "file": "engine/ada_tracer/alire/alire.lock:119",
      "statement": "The committed tracer lock is host-specific, so a fresh Linux clone cannot reproducibly build the tracer from this macOS/aarch64 solution.",
      "evidence": "The directly selected `gnat_native` lock entry at :121-165 is the direct `=15.1.2` dependency, but its sole binary origin at :119/:165 is `gnat-aarch64-darwin-15.1.0-2.tar.gz`; it is not a Linux GNAT archive. The same lock also fixes `VSS_OS = \"osx\"` at :877. `build-tracer` now invokes `alr build` without update (Makefile:222-223), so it consumes this host solution; the CI tracer job is Ubuntu (.github/workflows/ci.yml:69) and its cache does not supply a platform-neutral solution. The local build evidence therefore does not establish the requested fresh-clone/CI build property.",
      "suggested_fix": "Use a platform-independent tracer dependency/lock strategy, or provide and select validated locks per supported host, then prove fresh macOS and Ubuntu builds consume their respective committed solutions without `alr update`."
    },
    {
      "id": "F2",
      "priority": "P1",
      "confidence": "high",
      "category": "coverage",
      "file": "tools/check_coverage.py:89",
      "statement": "The unrestricted coverage gate still accepts materially truncated reports: it verifies only that each library contributes one measured source, not that the expected source inventory was measured.",
      "evidence": "For an unrestricted run, :89-94 append a root to `missing` only when no measured path has that root as a parent; :108-120 then reports evidence complete and returns 0. Thus a syntactically valid report containing one source under each of the six `--library-root` values passes, despite omitting the other sources (the current roots contain 11, 2, 2, 37, 2, and 118 Ada files respectively). The new Makefile wiring supplies only those six roots (Makefile:310-312, :377-379), not an expected file set or count. The worker's truncated-report probe removes whole libraries, so it does not exercise this passing partial-inventory case.",
      "suggested_fix": "Derive and validate the expected measured source set (or a committed per-root inventory/count with an explicit exclusion mechanism) before treating unrestricted coverage evidence as complete."
    }
  ]
}
```