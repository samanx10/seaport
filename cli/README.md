# SeaPort CLI

Find the process listening on a TCP port, inspect its working directory, or stop it. The CLI, terminal UI, and browser dashboard use the same local scanner.

## Run from this checkout

Requires Node.js 20 or newer. From the repository root, run `node cli/bin.mjs` or install the local package to use the `seaport` command.

```sh
npm install -g ./cli
seaport
seaport 3000
seaport 3000 --json
seaport stop 3000
seaport tui
seaport ui
```

The default command lists listening TCP ports. The optional port filters the results and returns exit status 1 when nothing matches. JSON output is an array of objects with `port`, `pid`, `name`, `address`, and `folder` (a path or `null`).

## Interactive controls

- In the terminal UI, use the arrow keys or `j` and `k` to move, `/` to filter, Enter to inspect, `r` to refresh, `s` then `y` to stop, and `q` to quit.
- The browser dashboard runs on a random loopback port. Use `seaport ui --no-open` to print the URL without launching a browser. Keep the URL private. Its fragment contains the session token needed to inspect and stop processes. Press Ctrl+C in the terminal to end the session.

Stopping a process affects all its ports. The CLI requires an interactive confirmation and rejects ambiguous ports. Use the terminal or browser UI to select a specific process when several share a port. SeaPort checks the listener again before sending SIGTERM. Windows terminates the process immediately.

## Platform support

- macOS and Linux use `lsof`. Install it first if your distribution omits it.
- Windows uses Windows PowerShell and `Get-NetTCPConnection`. Working directories are unavailable on Windows.
- Visibility and permission to stop a process depend on your account. SeaPort excludes its own PID from the results.

Run `npm test --prefix cli` from the repository root to exercise the parsers, command line, loopback API, and a temporary TCP listener.
