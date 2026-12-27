go vet ./internal/citest ./scripts/ci-test && gofmt -l internal/citest
go test -trimpath -count=1 ./internal/citest/... ./scripts/ci-result/... ./bench/check-budgets/... > /tmp/t.log 2>&1; rc=$?
tail -40 /tmp/t.log; echo "RESULT citest rc=$rc"
exit $rc
