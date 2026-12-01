#!/bin/bash

# Run every Go test in this directory and report each result.
# Usage:
# 1. Set the following environment variables before running this script:
#    GORM_ORACLEDB_USER,
#    GORM_ORACLEDB_PASSWORD,
#    GORM_ORACLEDB_CONNECTSTRING,
#    GORM_ORACLEDB_LIBDIR
# 2. Run the script: ./run-tests.sh

set -u

script_dir=$(cd "$(dirname "$0")" && pwd)
cd "$script_dir" || exit 1

# Check for required Oracle environment variables.
missing_vars=()
for var in GORM_ORACLEDB_USER GORM_ORACLEDB_PASSWORD GORM_ORACLEDB_CONNECTSTRING GORM_ORACLEDB_LIBDIR; do
    if [ -z "${!var}" ]; then
        missing_vars+=("$var")
    fi
done
if [ ${#missing_vars[@]} -ne 0 ]; then
    echo "Error: The following environment variables must be set to run the tests: ${missing_vars[*]}"
    echo "Example:"
    echo "  export GORM_ORACLEDB_USER=your_user"
    echo "  export GORM_ORACLEDB_PASSWORD=your_password"
    echo "  export GORM_ORACLEDB_CONNECTSTRING=your_connect_string"
    echo "  export GORM_ORACLEDB_LIBDIR=your_lib_dir"
    exit 1
fi

discovery_output=$(mktemp)
test_list=$(mktemp)
trap 'rm -f "$discovery_output" "$test_list"' EXIT

echo "Discovering tests..."
if ! go test -list '^Test' . > "$discovery_output"; then
    echo "Error: unable to discover tests."
    exit 1
fi

# `go test -list` still runs package initialization, which can emit database
# logs. Only retain valid top-level Go test names from its output.
tr -d '\r' < "$discovery_output" | grep -E '^Test[A-Za-z0-9_]+$' > "$test_list" || true

if [ ! -s "$test_list" ]; then
    echo "Error: no tests were discovered."
    exit 1
fi

passed_count=0
failed_count=0

echo ""
while IFS= read -r test_name; do
    [ -z "$test_name" ] && continue

    echo "Testing: $test_name"
    if go test -run "^${test_name}$" -v . > /dev/null 2>&1; then
        echo "  ✓ PASSED"
        passed_count=$((passed_count + 1))
    else
        echo "  ✗ FAILED"
        failed_count=$((failed_count + 1))
    fi
done < "$test_list"

echo ""
echo "=== SUMMARY ==="
echo "Passed tests: $passed_count"
echo "Failed tests: $failed_count"

if [ "$failed_count" -ne 0 ]; then
    exit 1
fi
