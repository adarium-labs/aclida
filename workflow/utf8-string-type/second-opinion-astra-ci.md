# Second opinion — Windows CI scheme (Q-W1) — Codex Astra, agent 69cd20e5, 2026-12-01

Summary relayed by the orchestrator, which adopted it as planning decision A-W1 (`questions.md`). Read-only advice.
Not re-verified in this lot: the Alire Windows manifests and the GitHub Free organization allowance are stated by
the advisor.

- **Classification.** Q-W1 is a planning decision, not a human choice. It is reversible, needs no new
  infrastructure, and stays within the $0 budget while the repository is public: standard GitHub-hosted runners are
  free for public repositories (<https://docs.github.com/en/billing/concepts/product-billing/github-actions>).
- **Runner.** GitHub-hosted `windows-latest` x64.
- **Triggers.**
  - Every pull request targeting `main` and every push to `main`, with no path filter: shared strings, build files and
    pins can break Windows ingress indirectly.
  - A weekly schedule, to catch runner-image drift.
  - Manual dispatch.
- **Required check.** The Windows check is required before U3w merges and stays required afterwards.
- **Job content.**
  - Build `libs/common` and `libs/cli` on Windows. `gnat_native` 16.1.0 and `gnatprove` 16.1.0 have Windows x86-64
    Alire manifests; installation and duration are unmeasured.
  - A child process launched through `CreateProcessW` with a UTF-16 command line and environment block covering
    empty arguments, quotes, backslashes, non-BMP characters and lone surrogates.
  - Assertions on the exact WTF-8 octets, and on the UTF-16 code units returned through a wide Windows call.
  - The pure splitter proof stays on Linux.
- **Rejected or optional.**
  - Wine on Linux hosts: optional, for local feedback only.
  - A self-hosted Windows runner: rejected (public repository with fork pull requests, no host available,
    maintenance).
- **Reopen condition.** Reopen as a human choice only if the repository goes private and the allowance forces a
  trade between spending and pre-merge coverage. The advisor's figure: a GitHub Free organization has $12/month of
  compute, about 1,200 standard Windows minutes at $0.010/min
  (<https://docs.github.com/en/billing/reference/actions-runner-pricing>).
