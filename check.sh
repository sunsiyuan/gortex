#!/bin/bash
# Tests of the worktree folder check on Windows: both packages as a whole.
set -uo pipefail
go version; git --version
go test -count=1 -timeout 25m ./internal/gitstate ./internal/reconcile > out.txt 2>&1; rc=$?
grep -E '^(ok|FAIL|panic|--- FAIL|    --- FAIL)|_test.go:[0-9]+:' out.txt | cut -c1-400 | tail -40
echo "RESULT windows folder tests rc=$rc"
exit $rc
