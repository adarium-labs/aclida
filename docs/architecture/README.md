# Architecture Documentation

This directory contains architecture documentation for Aclida following arc42 (lite) template.

## Structure

| Document | arc42 Section | Description |
|----------|---------------|-------------|
| [01-context.md](01-context.md) | Section 3 | System context, scope, and ecosystem position |
| [02-constraints.md](02-constraints.md) | Section 2 | Technical and organizational constraints |
| [03-building-blocks.md](03-building-blocks.md) | Section 5 | Static structure, modules, packages, layer architecture |
| [04-runtime-view.md](04-runtime-view.md) | Section 6 | Runtime behavior, parsing flow, SPARK boundaries |
| [05-deployment-view.md](05-deployment-view.md) | Section 7 | Alire packages, build system, CI/CD |
| [06-shell-completion.md](06-shell-completion.md) | Technical Spec | Shell completion architecture (ADR-0014) |

## About arc42

[arc42](https://arc42.org/) is a template for architecture documentation. We use a "lite" version with 5 key sections instead of the full 12.

## Related Documentation

- **Requirements**: See `../../requirements/` (EARS YAML) for what the system
  must do. Legacy StrictDoc UIDs cited in these pages (`FUNC-CMD-009`,
  `FUNC-HELP-*`, …) are lineage: they resolve to the current statements through
  `../requirements-migration-map.md`; the `.sdoc` files under
  `../requirements/` are kept for lineage only.
- **ADRs**: See `../adr/` for why architectural decisions were made
- **User Guide**: See `../guide/` for how to use the framework
