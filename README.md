# PulseCLI

PulseCLI is a Go terminal monitor for websites, APIs, and local services. Rewind the last 60 seconds to compare failed requests with resource usage, logs, and dependency errors.

## Install on macOS

Requires Go 1.23+ and Xcode Command Line Tools. Tested on Apple Silicon.

```sh
git clone https://github.com/sushiramenboi/PulseCLI.git
cd PulseCLI
make build
```

## Run

```sh
./pulsecli lab                      # Investigate a sample outage offline
./pulsecli                          # Monitor this Mac
./pulsecli web https://example.org  # Check a website
```

Press **7** for incidents, **8** to rewind, **9** for the dependency map, and **q** to quit.

[Usage guide](docs/usage.md) · [Architecture and benchmarks](docs/engineering.md)
