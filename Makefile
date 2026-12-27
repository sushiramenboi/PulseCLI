# Prefer an optional project-local Go distribution. Ordinary Go works too.
GO := go
ifneq ($(wildcard $(CURDIR)/.dev/tools/go/bin/go),)
GO := ./.dev/tools/go/bin/go
export GOCACHE := $(CURDIR)/.dev/cache
export GOPATH := $(CURDIR)/.dev/gopath
export GOTOOLCHAIN := local
endif

.PHONY: build test race vet bench demo
build:
	$(GO) build -trimpath -o pulsecli ./cmd/pulsecli
test:
	$(GO) test ./...
race:
	$(GO) test -race ./...
vet:
	$(GO) vet ./...
bench:
	$(GO) test -run '^$$' -bench=. -benchmem ./...
demo: build
	./pulsecli demo

.PHONY: smoke measure linux
smoke: build
	python3 -B scripts/smoke_terminal.py
measure: build
	python3 -B scripts/measure.py
linux:
	mkdir -p dist
	CGO_ENABLED=0 GOOS=linux GOARCH=amd64 $(GO) build -trimpath -o dist/pulsecli-linux-amd64 ./cmd/pulsecli
	CGO_ENABLED=0 GOOS=linux GOARCH=arm64 $(GO) build -trimpath -o dist/pulsecli-linux-arm64 ./cmd/pulsecli

.PHONY: verify lab package-mac
lab: build
	./pulsecli lab

verify: test vet race smoke
	./pulsecli config validate --config examples/services.local.example.json
	./pulsecli config validate --config examples/govtracts.local.example.json

# Produce a local archive only. No installation, publishing or uploads.
package-mac: build
	test "$$(uname -s)" = Darwin
	codesign --verify ./pulsecli
	mkdir -p dist
	name=pulsecli-$$(./pulsecli --version | awk '{print $$2 "-" $$3 "-" $$4}').tar.gz; \
	COPYFILE_DISABLE=1 tar -czf dist/$$name pulsecli README.md docs/usage.md docs/engineering.md examples/services.local.example.json examples/govtracts.local.example.json && \
	cd dist && shasum -a 256 $$name > $$name.sha256 && shasum -a 256 -c $$name.sha256

.PHONY: release-build release-pin release-test
release-build:
	python3 -B scripts/release.py
release-pin:
	python3 -B scripts/release.py --pin
release-test:
	CGO_ENABLED=0 $(GO) test ./internal/history
	python3 -B scripts/test_install.py
