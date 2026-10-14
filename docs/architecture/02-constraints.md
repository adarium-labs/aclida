# Constraints

## Technical Constraints

### TC-1: Ada 2012 Minimum

| Aspect | Description |
|--------|-------------|
| Constraint | Must support Ada 2012 as minimum version |
| Rationale | Wide compiler support, stable feature set |
| Impact | Cannot use Ada 2022 features in core |

### TC-2: Compiler Independence

| Aspect | Description |
|--------|-------------|
| Constraint | No compiler-specific packages (no GNAT.*) |
| Rationale | Support multiple Ada compilers |
| Impact | Must use standard library only, may need workarounds |

### TC-3: SPARK Compatibility

| Aspect | Description |
|--------|-------------|
| Constraint | Core parsing logic must be SPARK-compatible |
| Rationale | Enable formal verification for safety-critical users |
| Impact | Limited Ada features in core, no exceptions in proof scope |

### TC-4: Minimal Dependencies

| Aspect | Description |
|--------|-------------|
| Constraint | Minimize external library dependencies |
| Rationale | Portability, reduce supply chain risk |
| Impact | May need to implement utilities that exist in libraries |

### TC-5: Cross-Platform

| Aspect | Description |
|--------|-------------|
| Constraint | Must work on Linux, macOS, Windows |
| Rationale | Reach all Ada developers |
| Impact | OS-specific code must be isolated and abstracted |

## Organizational Constraints

### OC-1: Open Source

| Aspect | Description |
|--------|-------------|
| Constraint | Apache-2.0 WITH LLVM-exception license |
| Rationale | Maximum adoption, corporate-friendly |
| Impact | All code and docs must be compatible |

### OC-2: Semantic Versioning

| Aspect | Description |
|--------|-------------|
| Constraint | Follow SemVer strictly |
| Rationale | Predictable upgrade path for users |
| Impact | Breaking changes only in major versions |

### OC-3: Alire Compatibility

| Aspect | Description |
|--------|-------------|
| Constraint | Package must be Alire-compatible |
| Rationale | Standard Ada package distribution |
| Impact | Proper alire.toml structure required |

## Performance Constraints

### PC-1: Startup Time

| Aspect | Description |
|--------|-------------|
| Constraint | Framework overhead <100ms for simple CLIs |
| Rationale | CLI tools must feel responsive |
| Impact | Lazy initialization where possible |

### PC-2: Memory Footprint

| Aspect | Description |
|--------|-------------|
| Constraint | <5MB memory for typical applications |
| Rationale | Support embedded/resource-constrained systems |
| Impact | Avoid unnecessary allocations |

### PC-3: Parsing Speed

| Aspect | Description |
|--------|-------------|
| Constraint | >100,000 arguments per second |
| Rationale | Handle large argument lists efficiently |
| Impact | Optimized parsing algorithms |

## Conventions

### CV-1: Coding Style

- Follow GNAT coding standard
- Max line length: 80 characters
- Proper Ada casing conventions

### CV-2: Documentation

- All public API must be documented
- Examples for every major feature
- Changelog maintained

### CV-3: Testing

- Code-coverage target: 95% (a documented goal, ratchet-enforced against
  `tools/coverage_baseline.json`: the overall percentage may not drop and no
  file's non-exempted violation count may grow; `gmake report` runs the gate,
  `gmake coverage-baseline-update` raises the baseline as coverage improves)
- Unit tests for all public functions
- Integration tests for CLI scenarios
