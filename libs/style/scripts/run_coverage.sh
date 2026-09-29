#!/bin/bash
#------------------------------------------------------------------------------
# run_coverage.sh - Generate test coverage reports for Aclida CLI
#
# This script builds the tests with gcov instrumentation, runs the test suite,
# and generates coverage reports.
#
# Usage:
#   ./scripts/run_coverage.sh [--clean] [--html]
#
# Options:
#   --clean   Clean previous coverage data before running
#   --html    Generate HTML report (requires lcov)
#
# Output:
#   coverage/coverage_summary.txt - Text summary report
#   coverage/coverage_report.txt  - Detailed per-file coverage
#   coverage/html/               - HTML report (if --html and lcov available)
#------------------------------------------------------------------------------

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLI_DIR="$(dirname "$SCRIPT_DIR")"
TESTS_DIR="$CLI_DIR/tests"
COVERAGE_DIR="$CLI_DIR/coverage"
OBJ_DIR="$CLI_DIR/obj/coverage/${STRING_TYPE:-standard}"  # partitioned per backend (library .gpr)
TESTS_OBJ_DIR="$TESTS_DIR/obj/coverage"
SRC_DIR="$CLI_DIR/src"

# Parse arguments
CLEAN=false
HTML=false
for arg in "$@"; do
    case $arg in
        --clean) CLEAN=true ;;
        --html) HTML=true ;;
        *) echo "Unknown option: $arg"; exit 1 ;;
    esac
done

echo "=== Aclida CLI Coverage Report Generator ==="
echo ""

# Clean previous coverage data if requested
if [ "$CLEAN" = true ]; then
    echo "Cleaning previous coverage data..."
    rm -rf "$OBJ_DIR" "$TESTS_OBJ_DIR" "$COVERAGE_DIR"
    echo ""
fi

# Create coverage output directory
mkdir -p "$COVERAGE_DIR"

# Build with coverage enabled
echo "Building with coverage instrumentation..."
cd "$TESTS_DIR"
alr build -- -XACLIDA_COVERAGE=enabled

# Run tests
echo ""
echo "Running test suite..."
./bin/aclida_cli_tests 2>&1 | tee "$COVERAGE_DIR/test_output.txt"

# Check if tests passed
if ! grep -q "Failed Assertions: 0" "$COVERAGE_DIR/test_output.txt"; then
    echo ""
    echo "WARNING: Some tests failed. Coverage data may be incomplete."
fi

# Generate coverage report
echo ""
echo "Generating coverage report..."

# Stay in tests directory for alr exec context
cd "$TESTS_DIR"

# Initialize summary file
SUMMARY="$COVERAGE_DIR/coverage_summary.txt"
REPORT="$COVERAGE_DIR/coverage_report.txt"

echo "Aclida CLI Test Coverage Report" > "$SUMMARY"
echo "================================" >> "$SUMMARY"
echo "Generated: $(date)" >> "$SUMMARY"
echo "" >> "$SUMMARY"

echo "Aclida CLI Detailed Coverage Report" > "$REPORT"
echo "====================================" >> "$REPORT"
echo "Generated: $(date)" >> "$REPORT"
echo "" >> "$REPORT"

# Run gcov on all .gcda files for library source files
# Uses alr exec to ensure correct GNAT toolchain gcov is used
TOTAL_LINES=0
COVERED_LINES=0

echo "| Package | Lines | Covered | Percentage |" >> "$SUMMARY"
echo "|---------|-------|---------|------------|" >> "$SUMMARY"

for gcda_file in "$OBJ_DIR"/*.gcda; do
    [ -f "$gcda_file" ] || continue
    filename=$(basename "$gcda_file")

    if [[ "$filename" == aclida-cli*.gcda || "$filename" == aclida-*.gcda ]]; then
        # Skip test files
        if [[ "$filename" == *_tests.gcda ]]; then
            continue
        fi

        # Get base name (without extension)
        base_name="${filename%.gcda}"

        # Run gcov using alr exec to use correct GNAT toolchain
        gcov_output=$(alr exec -- gcov -n "$gcda_file" 2>/dev/null || true)

        # Extract coverage percentage - look for our source files only
        if [ -n "$gcov_output" ]; then
            # Parse gcov output for our source file coverage
            src_file_found=false
            while IFS= read -r line; do
                # Check if this is our source file
                if [[ "$line" == *"/aclida/libs/cli/src/"*".adb"* || "$line" == *"/aclida/libs/common/src/"*".adb"* ]]; then
                    src_file_found=true
                fi
                if [[ "$src_file_found" == true && "$line" == *"Lines executed:"* ]]; then
                    pct=$(echo "$line" | grep -oE '[0-9]+\.[0-9]+%' | head -1)
                    lines=$(echo "$line" | grep -oE 'of [0-9]+' | head -1 | grep -oE '[0-9]+')
                    if [ -n "$pct" ] && [ -n "$lines" ]; then
                        pct_num=$(echo "$pct" | tr -d '%')
                        covered=$(echo "$lines * $pct_num / 100" | bc 2>/dev/null || echo "0")
                        covered=${covered%.*}  # Remove decimal

                        echo "| $base_name | $lines | $covered | $pct |" >> "$SUMMARY"

                        TOTAL_LINES=$((TOTAL_LINES + lines))
                        COVERED_LINES=$((COVERED_LINES + covered))
                    fi
                    src_file_found=false
                fi
            done <<< "$gcov_output"

            # Add detailed output to report
            echo "=== $base_name ===" >> "$REPORT"
            echo "$gcov_output" >> "$REPORT"
            echo "" >> "$REPORT"
        fi
    fi
done

# Calculate overall coverage
if [ $TOTAL_LINES -gt 0 ]; then
    OVERALL_PCT=$(echo "scale=2; $COVERED_LINES * 100 / $TOTAL_LINES" | bc)
else
    OVERALL_PCT="0.00"
fi

echo "" >> "$SUMMARY"
echo "Overall Coverage" >> "$SUMMARY"
echo "----------------" >> "$SUMMARY"
echo "Total Lines:    $TOTAL_LINES" >> "$SUMMARY"
echo "Covered Lines:  $COVERED_LINES" >> "$SUMMARY"
echo "Coverage:       ${OVERALL_PCT}%" >> "$SUMMARY"
echo "" >> "$SUMMARY"

# Target check
if (( $(echo "$OVERALL_PCT >= 80" | bc -l) )); then
    echo "✓ Target achieved: Coverage is above 80%" >> "$SUMMARY"
else
    echo "✗ Target not met: Coverage is below 80%" >> "$SUMMARY"
fi

# Generate HTML report if requested and lcov is available
if [ "$HTML" = true ]; then
    if command -v lcov &> /dev/null && command -v genhtml &> /dev/null; then
        echo ""
        echo "Generating HTML coverage report..."
        mkdir -p "$COVERAGE_DIR/html"

        # First, generate .gcov files using gcov directly for all .gcda files
        # This ensures we have the intermediate format that lcov can process
        echo "Capturing coverage data from $OBJ_DIR"
        cd "$OBJ_DIR"
        for gcda_file in *.gcda; do
            [ -f "$gcda_file" ] || continue
            # Run gcov from alr context to use correct toolchain
            cd "$TESTS_DIR"
            alr exec -- gcov -o "$OBJ_DIR" "$OBJ_DIR/$gcda_file" > /dev/null 2>&1 || true
        done

        # Now use geninfo with explicit gcov tool specification
        cd "$TESTS_DIR"
        GCOV_TOOL=$(alr exec -- which gcov)
        echo "geninfo cmd: 'geninfo $OBJ_DIR --toolname lcov"
        echo " --output-filename $COVERAGE_DIR/coverage.info --ignore-errors empty --ignore-errors gcov --ignore-errors source'"
        geninfo "$OBJ_DIR" \
            --output-filename "$COVERAGE_DIR/coverage.info" \
            --ignore-errors empty,gcov,source,inconsistent \
            --rc geninfo_gcov_tool="$GCOV_TOOL" 2>&1 || {
                echo "WARNING: geninfo failed, trying alternative approach..."
                # Alternative: use lcov --capture with base directory
                lcov --capture \
                    --directory "$OBJ_DIR" \
                    --base-directory "$CLI_DIR" \
                    --output-file "$COVERAGE_DIR/coverage.info" \
                    --ignore-errors empty,gcov,source,negative,inconsistent \
                    --rc geninfo_gcov_tool="$GCOV_TOOL" 2>&1 || {
                        echo "ERROR: Could not generate coverage.info file"
                        exit 1
                    }
            }

        # Check if coverage.info has data
        if [ -s "$COVERAGE_DIR/coverage.info" ]; then
            # Generate HTML
            genhtml "$COVERAGE_DIR/coverage.info" \
                --output-directory "$COVERAGE_DIR/html" \
                --ignore-errors source 2>&1

            echo "HTML report generated: $COVERAGE_DIR/html/index.html"
        else
            echo "WARNING: No coverage data captured. HTML report not generated."
            echo "This may happen if gcov cannot find source files or if there's a version mismatch."
        fi
    else
        echo ""
        echo "WARNING: lcov/genhtml not found. Skipping HTML report."
        echo "Install with: brew install lcov"
    fi
fi

# Print summary
echo ""
echo "=== Coverage Summary ==="
cat "$SUMMARY"
echo ""
echo "Reports saved to:"
echo "  - $SUMMARY"
echo "  - $REPORT"
