# AI use policy

Aclida accepts contributions made with generative-AI tools. This page states what is
allowed, what must be declared, and who is responsible. It applies to human contributors
and to agents.

## Transparency

Most of Aclida is drafted with generative-AI tools: Ada source, tests, examples, ADRs,
requirements, and documentation. The tools include Claude Code, Codex, OpenCode, and Pi.
The work follows one sequence: specification, tests, implementation, then proof and
traceability. A human reviews, tests, and owns every change. The AI is a tool, not an author.

## What is allowed

You may use generative-AI tools for code, tests, documentation, and debugging.

## Ownership

The human who opens a pull request is its author and is responsible for it. That person
must understand every line, explain it, and defend it in review. "The model wrote it" is
not an answer to a review comment.

The human signs off the commits under the [Developer Certificate of Origin](DCO). A tool
never signs off, and a tool is never listed as an author.

## Disclosure

Declare each substantial use of AI in the pull request description, with the tool.
Substantial use includes whole functions, generated tests, refactorings, new architecture,
and documentation text. Trivial autocompletion and renames do not need a declaration.

If a pull request is mostly generated, it starts with a `Human summary` written by the
contributor: what the change does, why it is made, and how it was checked.

Commits carry no AI trailer. Do not add `Assisted-by`, `Generated-by`, `Co-authored-by`,
or a similar line to a commit message. The declaration belongs in the pull request.

## Quality

The same gates apply to every change: the build gives no compiler message, the tests pass,
coverage does not fall and requirements stay traced. When proved code changes, the author runs
`gnatprove` and `gmake prove-diff` reports no new finding against the proof baseline (the full
`libs/cli` proof is not green yet, see KI-039); for SPARK code, the author explains the contracts.

Do not add defensive code to silence a tool. A rule is expressed as a precondition, a
subtype, or a proved invariant.

## Licensing

The terms of an AI tool must not restrict the use of its output. Do not submit output that
reproduces third-party code under a licence that is incompatible with Apache-2.0 WITH
LLVM-exception and with the split documented in [NOTICE.md](NOTICE.md). If in doubt, do not
submit it.

## Human communication

Issues, review comments, and discussions are written by a human. Translation and
proofreading with AI are allowed. Do not let an AI answer reviewers.

## Autonomous agents

An issue or a pull request opened by an autonomous agent or bot, with no named human behind
it, is closed without review. The exception is automation that a maintainer runs on their
own initiative.

## Volume and slop

Unreviewed prompt output is slop, and it is closed without review. Open one pull request
at a time. Discuss a large change in an issue first. A bug report includes a reproducer.
Report security problems in private, as [SECURITY.md](SECURITY.md) describes.

## Enforcement

Maintainers first review the change as usual. If it needs work, they ask for a rework. If
the rework does not happen, they close the pull request. A repeated violation leads to a
block.

## Prior art

- Linux kernel: <https://docs.kernel.org/process/generated-content.html>
- LLVM: <https://llvm.org/docs/AIToolPolicy.html>
- OpenInfra: <https://openinfra.org/legal/ai-policy/>
- Apache Software Foundation: <https://www.apache.org/legal/generative-tooling.html>
- Alire, pull request 2221: <https://github.com/alire-project/alire/pull/2221>
