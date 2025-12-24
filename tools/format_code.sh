#!/bin/bash

# format_code.sh
# Script to format Ada code in different projects of the repository

# Exit immediately if a command exits with a non-zero status
set -e

echo "=== Code Formatter ==="

cd libs/cli
alr exec -- gnatformat -P aclida_cli.gpr

echo "=== Code formatting complete ==="