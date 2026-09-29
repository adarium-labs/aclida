# Aclida Reflow Examples

This directory contains example applications demonstrating the Aclida Reflow lib.

## Examples Overview

| App | Demonstrates | Requirements |
|-----|-------------|--------------|
| `paragraph_demo` | `Wrap` (width, indents, `Long_Word_Policy`); `Fill` (blank-line runs preserved); `Indent` / `Dedent` round-trip; `Truncate` (default `…` and custom ellipsis); ANSI preservation across wrap points | FUNC-REFLOW-005..017, 020..034, 040..046 |

## Building

Build all examples at once from this directory:

```bash
alr build
```

Or build and run an individual example:

```bash
cd paragraph_demo && alr build && ./bin/paragraph_demo
```

## License

Apache-2.0 WITH LLVM-exception
