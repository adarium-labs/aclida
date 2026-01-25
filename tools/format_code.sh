#!/bin/bash

# format_code.sh
# Script to format Ada code in different projects of the repository

# Exit immediately if a command exits with a non-zero status
set -e

# Get the absolute path of the repository root directory
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "=== Code Formatter ==="

# Format code in the root project
cd "$REPO_ROOT/libs/cli"
alr exec -- gnatformat -P aclida_cli.gpr --no-subprojects

# Format code in the examples directory
echo -e "\n=== Formatting examples project ==="
cd "$REPO_ROOT/libs/cli/examples"
alr exec --  gnatformat -P aclida_cli_examples.gpr

# Format code in the tests directory
echo -e "\n=== Formatting tests project ==="
cd "$REPO_ROOT/libs/cli/tests"
alr exec --  gnatformat -P aclida_cli_tests.gpr

echo "=== Code formatting complete ==="