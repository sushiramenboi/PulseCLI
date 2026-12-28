# PulseCLI

Monitor websites, APIs and local services in one terminal dashboard. Rewind the last 60 seconds to compare failed requests with CPU, memory, logs and dependency errors.

## Install or update

**macOS and Linux** · Bash or Zsh

```sh
curl -fsSL --retry 3 https://github.com/sushiramenboi/PulseCLI/releases/latest/download/install.sh | sh && export PATH="$HOME/.local/bin:$PATH"
```

**Windows** · PowerShell

```powershell
Invoke-RestMethod -UseBasicParsing https://github.com/sushiramenboi/PulseCLI/releases/latest/download/install.ps1 | Invoke-Expression
```

The [shell](install.sh) and [PowerShell](install.ps1) installers select x64 or ARM64, verify the download with SHA-256 and add PulseCLI to your user PATH. No Go, Git or administrator access needed.

## Try it

```sh
pulsecli lab                      # Investigate a sample outage offline
pulsecli                          # Monitor this computer
pulsecli web https://example.org  # Check any website you can reach
```

Press **7** for incidents, **8** to rewind, **9** for the dependency map and **q** to quit.

[Downloads](https://github.com/sushiramenboi/PulseCLI/releases/latest) · [Platform details and usage](docs/usage.md) · [Architecture and benchmarks](docs/engineering.md)
