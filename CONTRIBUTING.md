# Contributing to Aclida

Thank you for your interest in contributing to Aclida! This document provides guidelines for contributing.

## Ways to Contribute

### Documentation

- Review and improve existing documentation
- Add examples and tutorials
- Translate documentation
- Report unclear or missing content

### Code

- Implement new features
- Fix bugs
- Improve performance
- Write tests

### Community

- Answer questions in discussions
- Report bugs
- Suggest features
- Share your Aclida projects

## Getting Started

### 1. Fork and Clone

```bash
git clone https://github.com/YOUR_USERNAME/aclida.git
cd aclida
```

### 2. Set Up Development Environment

```bash
# Install Alire (if not already)
# See: https://alire.ada.dev/

# Build the project
alr build

# Run tests
alr run aclida_tests
```

### 3. Create a Branch

```bash
git checkout -b feature/your-feature-name
# or
git checkout -b fix/issue-number
```

## Development Guidelines

### Code Style

Follow the GNAT coding standard:

- 3-space indentation
- 80-character line limit
- Proper Ada casing (Types_Like_This, Variables_Like_This)
- Meaningful names over comments

### SPARK

Core parsing code should be SPARK-compatible:

```ada
package Aclida.CLI.Parser
  with SPARK_Mode => On
is
   ...
end Aclida.CLI.Parser;
```

### Testing

- Write tests for new features
- Maintain >95% code coverage
- Test edge cases and error conditions

```ada
-- Example test
procedure Test_Parse_Flag is
   Result : Parse_Result;
begin
   Result := Parse (App, (1 => To_US ("--verbose")));
   Assert (Result.Success, "Should parse --verbose");
   Assert (Result.Get_Flag ("verbose"), "Flag should be true");
end Test_Parse_Flag;
```

### Documentation

- Update docs for any API changes
- Add examples for new features
- Keep ADRs updated for architectural decisions
- When writing framework diagnostics or msgids, follow the
  [diagnostic message style guide](docs/contributing/diagnostic-messages.md)

## Pull Request Process

### 1. Before Submitting

- [ ] Tests pass locally
- [ ] Code follows style guidelines
- [ ] Documentation updated
- [ ] CHANGELOG entry added (for user-facing changes)
- [ ] Commit messages are clear

### 2. PR Description

Include:
- Summary of changes
- Related issue number (if any)
- Testing done
- Screenshots (if UI-related)

### 3. Review Process

- Maintainers will review within 1 week
- Address feedback promptly
- Be patient and respectful

## Commit Messages

Follow conventional commits:

```
type(scope): short description

Longer explanation if needed.

Closes #123
```

Types:
- `feat`: New feature
- `fix`: Bug fix
- `docs`: Documentation
- `test`: Tests
- `refactor`: Code refactoring
- `perf`: Performance improvement
- `chore`: Maintenance

## Issue Guidelines

### Bug Reports

Include:
- Aclida version
- Ada compiler version
- Operating system
- Minimal reproduction code
- Expected vs actual behavior

### Feature Requests

Include:
- Use case description
- Proposed API (if applicable)
- Alternatives considered

## Architecture Decisions

For significant changes, create an ADR:

1. Copy `docs/adr/template.md`
2. Number sequentially (e.g., `0006-your-decision.md`)
3. Fill in the template
4. Submit as part of your PR

## Code of Conduct

Be respectful and inclusive. We follow the [Contributor Covenant](https://www.contributor-covenant.org/).

## Questions?

- GitHub Discussions: For general questions
- GitHub Issues: For bugs and features
- Email: [maintainer email]

## License

By contributing, you agree that your contributions will be licensed under the same license as the project (Apache-2.0 WITH LLVM-exception).

---

Thank you for helping make Aclida better!
