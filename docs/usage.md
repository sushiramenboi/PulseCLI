# PulseCLI usage guide

Follow an HTTP failure through your application's dependencies, inspect the preceding minute and reopen the incident later. PulseCLI monitors HTTP(S) targets and can correlate them with optional local metrics, databases, Docker containers and logs.

## Installation

Use the [one-line installer for your shell](../README.md#install-or-update) or download a matching [release executable](https://github.com/sushiramenboi/PulseCLI/releases/latest). Both x64 (amd64) and ARM64 are available. PulseCLI runs as a single user process. It needs no account, background service or setup file.

| Platform | Requirements and install location | Host monitoring |
| --- | --- | --- |
| macOS 13+ | `curl`, `shasum` and Bash or Zsh. Installs to `~/.local/bin/pulsecli`. | Apple Silicon or Intel. Uses native macOS counters and SQLite for recordings. |
| Linux | `curl`, `sha256sum` or `shasum`, and a POSIX shell. Installs to `~/.local/bin/pulsecli`. | Uses procfs, sysfs and the root filesystem. Restricted containers may hide metrics. |
| Windows | Windows PowerShell 5.1 or PowerShell 7. Installs to `%LOCALAPPDATA%\Programs\PulseCLI\pulsecli.exe`. | Uses Windows APIs for CPU, memory, system drive capacity, uptime and network. Disk transfer rates and Docker named pipes are unavailable. Use a console with virtual terminal support. |

The v0.3.0 release was built on Apple Silicon. Both Mac binaries ran the offline lab there. Linux and Windows builds passed cross-compilation and static checks. Native testing on those systems is pending. The macOS builds have ad hoc signatures without Apple notarization. Windows executables are unsigned.

Review [install.sh](../install.sh) or [install.ps1](../install.ps1) before running it. Each installer checks the executable against a SHA-256 digest embedded in the script. Rerun the same command to update. The installer refuses to replace a different executable unless it matches the saved installation receipt.

If needed, the installer adds its directory to the user's PATH via Bash or Zsh startup files or the Windows user environment. Set `PULSECLI_NO_PATH=1` before installing to skip persistent PATH changes. For other shells, add the installation directory to PATH yourself. Run `pulsecli --version` from any directory to verify.

To uninstall, close PulseCLI and remove the installed executable and its adjacent `.pulsecli.sha256` receipt. You can also remove the marked PulseCLI entry from your shell profile or the specific PulseCLI directory from your Windows user PATH. Keep shared directories used by other tools.

## Try a 30-second investigation

Run the self-contained HTTP lab from any directory.

```sh
pulsecli lab
```

1. A storefront returned **502**. Follow the suggested path through the catalog to storage. Storage had already returned **503** two seconds earlier on the lab clock.
2. Press **Enter** to jump to the first storefront error. Tap **←** to see what went wrong before that check. Press **l** to return to the end.
3. Press **3** to find the separate members endpoint. It returned **403** on every probe. The server answered, but it denied access, so this check never opened an outage.
4. Press **9** to browse the dependency map. Use **↑ ↓** and **Enter** to inspect samples. **q** exits.

The lab sends actual HTTP/1.1 requests through in-memory connections. It stages the fault and advances a logical clock. No port, DNS query or internet connection is needed. For a simulated database lock and proxy timeout, run `pulsecli demo` and press **7**. Govtracts is one optional example. Both scenarios are isolated from live sources.

## Monitor a website

```sh
pulsecli web https://example.org/
pulsecli web https://example.org/ https://example.com/
pulsecli web --url api=http://127.0.0.1:8000/health
```

The Web tab opens directly. Press **Enter** to see latency history and response phases. **1** combines all services with the resources of the machine running PulseCLI. Monitoring an external URL gives you the HTTP view from your machine. The other server's CPU, containers, code and database activity require their own instrumentation.

A positional URL uses its hostname as a service label, adding a number for duplicates. Give a target an explicit, non-sensitive name with `--url NAME=URL` for stable dependency links or private hosts. The `dashboard`, `check` and `watch` commands also accept URLs.

| State | Interpretation |
| --- | --- |
| OK | HTTP 200–399 within the latency threshold. A redirect is reported without following it. |
| SLOW | The request crossed the configured threshold or a sustained latency spike was detected. Other collectors report resource pressure or lock waits here. |
| DENIED | A server replied with 401, 403, 407 or 451. Access is restricted. |
| LIMITED | HTTP 429. Reduce the check frequency or review the service limits. |
| REJECTED | Other client errors such as 404. Check the endpoint path. |
| DOWN | This check failed. Examples include HTTP 408, 5xx, DNS errors, TLS errors, refused connections and timeouts. Failures can be local to the observer. |
| UNKNOWN | An unavailable collector, missing permission or stale sample leaves the state uncertain. |

Denied, limited and rejected requests appear under **restricted**. They are excluded from successful latency statistics, incident triggers and supporting failure signals. An existing incident only clears when an OK observation arrives.

## Save and replay an investigation

```sh
pulsecli lab --record lab.pulse
pulsecli history lab.pulse
pulsecli replay lab.pulse --id 1
pulsecli report lab.pulse
pulsecli replay lab.pulse --json
```

Choose a fresh filename for each recording. Without `--record`, live history stays in memory. The recorder saves a window roughly every 30 seconds and once on normal exit. Linux and Windows write portable recordings that all three platforms can open. macOS writes SQLite recordings that require the macOS build with cgo for replay. A one-shot or lab run saves one window. Replay opens the latest window by default. It never launches collectors. The report deduplicates repeated observations across frames and overlapping windows. JSON output includes an inspection path when there is supporting evidence.

Files are unencrypted. Unix requests owner-only permissions. Windows inherits access controls from the destination folder. Choose a private folder. They contain service labels, dependency links, measurements, timestamps, state changes and event metadata. Application log text is replaced with a placeholder, including inside incidents. Credentials, raw URLs, file paths and response bodies are excluded. Service labels can identify a host. Inspect recordings before sharing.

The default retention is 24 hours. `--retain` accepts 1 minute to 168 hours. Each write removes whole windows whose first frame predates the cutoff. Up to 64 MiB of compressed payloads are kept. SQLite may retain reusable pages. The bound applies to frames, not the age of contextual evidence attached to them. A closed file remains on disk until you remove it.

## Stream local alerts

```sh
pulsecli watch --demo --duration 10s
pulsecli watch --duration 5m --record local.pulse --retain 5m
pulsecli report local.pulse --json
```

`watch` prints newline-delimited JSON to standard output. It emits initial readings and changes in state, HTTP result, status code or certificate warning. It suppresses unchanged observations and excludes raw logs. It observes rendered sample intervals, so very short transitions between frames can be missed. Omit `--duration` to continue until Ctrl+C. PulseCLI sends no alerts to outside services.

## Connect your own sources

The default launch reads the host only. Every application, log, endpoint and optional integration is opt-in. Use a terminal of at least 54×14, ideally 100×28. Pass `--no-color` or set `NO_COLOR` for a monochrome display.

| Command | What it does |
| --- | --- |
| `pulsecli` | Monitor local CPU, memory, disk and network |
| `pulsecli doctor` | Show optional client and local socket availability without connecting |
| `pulsecli web --url api=http://127.0.0.1:8000/health` | Check a local API |
| `pulsecli --url site=https://example.org/ --url web=http://localhost:3000/` | Check multiple endpoints concurrently |
| `pulsecli docker --container api --container postgres` | Inspect selected containers on the local engine |
| `pulsecli db --postgres --mysql` | Check database protocols on local default ports |
| `pulsecli logs --log api=./api.log --log web=./web.log` | Follow new lines from two files |
| `pulsecli logs --docker-log api` | Follow output from one local container |
| `pulsecli check --json` | Write a single typed snapshot without log messages |
| `pulsecli incidents --demo --once` | Print the simulated investigation without opening the interactive screen |

Only use endpoints you own or have permission to check. The addresses above are examples. Use a safe, inexpensive, read-only health endpoint. A GET still reaches the application and can be logged.

### Configure an application

[The generic example](../examples/services.local.example.json) links two local HTTP checks. [The Govtracts example](../examples/govtracts.local.example.json) assumes a *local* web app, API, PostgreSQL and MySQL. These are illustrative targets. Adapt them before live use. Remove unused targets and integrations. No configuration is read automatically.

```sh
pulsecli config validate --config examples/govtracts.local.example.json
pulsecli config init > pulse.local.json
pulsecli --config pulse.local.json
```

Validation does not connect to services. The first command assumes a source checkout. The second writes an example via shell redirection, so choose a new filename. In Windows PowerShell 5.1, use `pulsecli config init | Set-Content -Encoding Ascii pulse.local.json` for this ASCII example. This is a complete configuration for an API with an optional log file and local database.

```json
{
  "targets": [
    {"name": "api", "url": "http://127.0.0.1:8000/health", "interval_seconds": 5, "timeout_seconds": 3, "slow_ms": 750}
  ],
  "logs": [{"name": "api", "path": "./api.log"}],
  "databases": [{"name": "pg", "engine": "postgres", "port": 5432}],
  "docker": false,
  "depends_on": {"api": ["pg"]}
}
```

- Name the log after its service to connect error messages to failures. Log paths in JSON are relative to the config file. Command-line paths are relative to the working directory.
- Edges point from a consumer to its dependencies. For example, `"api": ["pg", "docker/api"]` lets the engine include both in an API investigation. Edges alone never create new checks.
- `"docker": true` enables local inventory. Add `"containers": ["api"]` to scope statistics and `"docker_logs": ["api"]` to subscribe to output. A container's source name in the dashboard is `docker/api`.
- The JSON parser rejects unknown fields. Names use letters, digits, underscores, periods and hyphens. Use unique names beginning with a letter or digit. The names `host` and `docker` are reserved.
- Limits are 128 HTTP targets, 16 files, 8 databases, 16 monitored containers, 8 Docker log streams, 80 graph entries and 32 dependencies per entry.
- `check` exits 0 if all checked sources are OK, 1 for any other state, and 2 for invalid arguments or configuration. `--json` omits URLs, file paths, credentials and log messages. Outside an interactive terminal the dashboard prints a single snapshot. Use `watch` for continuous output.

### Reading the dashboard

| Keys | Action |
| --- | --- |
| **1–9**, **Tab** | Overview, Host, Web, Docker, DB, Logs, Incidents, Rewind, Map |
| **g** | Focus the map on a service or incident |
| **↑ ↓** or **k j** | Move the selection |
| **Enter** | Inspect a service or jump to an incident |
| **s** | Toggle status and latency/CPU sorting |
| **/** then **Enter** | Search logs by text or source |
| **e**, **f**, **Esc** | Toggle warnings and errors, filter selected service, clear filters |
| **Space** | Pause the view while live collection continues |
| **r**, **← →**, **[ ]** | Rewind ten seconds, move one second, move ten seconds |
| **l** | Return to live data or the end of an offline session |
| **?**, **q** | Help and quit |

`OK` describes the configured check. `SLOW` also covers measured resource pressure or database lock waits. `DOWN` is a failed observation from this machine. `UNKNOWN` covers stale data, permission problems and unavailable collectors. The charts show peaks in time buckets. A middle dot means no measurement. A dash means unavailable. Negative rate and timing sentinels in JSON have the same meaning.

### Integration boundaries

**Mac host.** The host samples every 500 ms. CPU uses deltas of per-processor ticks. RAM estimates active, wired and compressed pages, so it can differ from Activity Monitor. Disk usage is capacity minus available space on the Data volume. Read/write rates come from visible block storage drivers. Network rates sum active en interfaces, excluding loopback, bridges and VPN interfaces.

**HTTP.** Go sends a GET with TLS verification, no credentials, no automatic redirects and a response body cap of 256 KiB plus one detection byte. HTTP 200–399 counts as reachable. A redirect only establishes that the redirecting server replied. The trace shows DNS, TCP, TLS, time to first byte and elapsed time for the sampled response. Reused connections may skip individual phases. This measures requests, excluding browser rendering. Defaults are 5 seconds locally and 30 seconds externally. Minimum intervals are 1 and 5 seconds respectively. The timeout defaults to the shorter of 4 seconds and the interval. It cannot exceed 30 seconds or the interval. Median uses successful samples, with P95 shown from 20 successful samples onward. Retry-After on 429 and 503 can extend this target's polling delay by up to 24 hours. Certificates with 14 days or less remaining generate a warning. Adaptive latency detection uses 12 to 60 prior successful probes per target. Two consecutive spikes are required. See the [algorithm notes](engineering.md) for the threshold.

**Docker on macOS and Linux.** The client uses GET requests on the local Desktop socket or the local system socket. It ignores remote contexts and `DOCKER_HOST`. Socket access is privileged. Enable it only on trusted machines. There are no container management actions. Container CPU uses consecutive samples and can exceed 100% across multiple cores. The first measurement can be blank. Without a name filter, inventory includes stopped containers and is capped at 16. Logs depend on driver support. A missing socket leaves the rest of the dashboard operational.

**Databases.** By default PulseCLI checks PostgreSQL and MySQL protocol greetings on IPv4 loopback every 30 seconds. A greeting confirms only the listener. These unauthenticated connections may appear in server logs. To request session, active and lock-wait estimates, use a dedicated read-only account and an installed `psql` or `mysql` client. Add the following fields to a configured database.

```json
{"name":"pg","engine":"postgres","user":"monitor","database":"govtracts","password_env":"PULSE_PG_PASSWORD"}
```

Supply the credential outside the project through the named environment variable. Only names beginning with `PULSE_` are accepted. The child client receives its password in its environment. Use a trusted local account and restrict access to that environment. Client support varies. Failed or unauthorized queries are shown as unknown. Authenticated polling runs every five seconds. PostgreSQL samples the selected database. MySQL samples visible server sessions and approximates lock waits from process states. A sample can miss short operations. No SQL text or individual row activity is collected.

**Logs.** The file follower starts at the end, detects replacement or observed truncation, and watches new lines every 200 ms. It accepts regular files, excluding symlink endpoints. Docker output follows new lines only. Common credentials, SQL, IPs, query parameters and terminal control characters are filtered before display. Free text may still contain private information. Only attach sources you trust. Logs remain in memory. Recordings keep only event metadata and a placeholder for application log messages.

## Build and verify

Use Go 1.23 or later. macOS host metrics require cgo and Apple developer tools. Linux uses procfs. The Makefile recognizes the optional local Go toolchain under `.dev/tools/go` and otherwise uses Go from PATH. No third-party Go modules are required. The executable can be copied on its own to a compatible machine.

```sh
make build
make verify
make test
make race
make vet
make smoke
make bench
make measure
make package-mac
```

Run `./pulsecli lab` from a source checkout after `make build`. The `verify` target runs unit, race and terminal tests, static checks and configuration validation. Python 3 is used by the terminal smoke test, launch measurements and release tooling.

### Build a release on macOS

Run `make release-build` to create six executables and `SHA256SUMS` in `dist/v<VERSION>/`. After reviewing the builds, `make release-pin` checks the manifest, updates the version and digests in both installers and copies them into the release directory. Run `make release-test` to exercise installation with local fixtures and temporary home directories. None of these commands publishes anything. Upload the six executables, `SHA256SUMS`, `install.sh` and `install.ps1` as assets of the matching GitHub release. Keep these nine filenames stable so the one-line commands continue to work.

See the [engineering notes](engineering.md) for performance measurements, algorithms and failure modes. There is no remote agent or cloud notification integration in this version.
