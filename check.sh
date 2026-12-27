#!/bin/bash
# Tests of commit layers of worktrees: the indexer half with these tests, the store catalog and the views.
set -uo pipefail
go version; part="${1:-${PART:-1}}"
go test -count=1 -timeout 50m -tags 'gortex_indexer_sharded gortex_indexer_shard1' ./internal/indexer -run 'Commit|Parent|Branch|Layer|Checkout|Pinned|Worktree|Below' > a.txt 2>&1; a=$?
go test -count=1 -timeout 30m ./internal/graphview ./internal/graph/store_sqlite -run 'Generation|View|Catalog|Capab' > b.txt 2>&1; b=$?
for f in a b; do echo "== $f"; grep -E '^(ok|FAIL|panic|--- FAIL|    --- FAIL)|_test.go:[0-9]+:' $f.txt | cut -c1-400 | tail -40; done
echo "RESULT layer tests indexer rc=$a, store and views rc=$b"
[ $a = 0 ] && [ $b = 0 ]
