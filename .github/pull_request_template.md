## Summary

<!-- What changes, and why. -->

Related issue: <!-- #number, or "none" with a short justification -->

> Pull requests are open to collaborators only for now. Open an issue first
> (see CONTRIBUTING.md).

## AI use

See AI_POLICY.md. Declare substantial use; trivial autocompletion needs no declaration.

- [ ] None: no generative-AI tool was used for this change
- [ ] Assisted: an AI tool helped with part of the change, listed below
- [ ] Mostly generated: a `Human summary` is written at the top of this description

Tools: <!-- for example Claude Code or Codex; no version needed -->

- [ ] I can explain every line of this change and I have tested it

## Checks

- [ ] `cd libs/cli && alr build` and `alr build --release` give no compiler messages
- [ ] The CLI suite passes on the backends touched (`libs/cli/tests`;
  `libs/cli/tests/scripts/run-all-backends.sh` for string code)
- [ ] `gmake validate-reqs` and `gmake trace-check` pass when requirements or traceability change
- [ ] `gmake prove-diff` reports no new finding when proved code changes
- [ ] The coverage ratchet is not lowered (`gmake check-coverage`)
- [ ] New Ada files carry the SPDX licence header
- [ ] Documentation updated; `CHANGELOG.md` entry under `Unreleased` for a user-visible change
- [ ] Commit messages follow Conventional Commits
- [ ] All commits are signed off (DCO): `git commit -s` (see CONTRIBUTING.md)
