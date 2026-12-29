// Real seaport-cli 1.3.2 output for sample ports. Recapture it when the CLI or TUI layout changes.
export type TerminalLine = { text: string; tone?: "strong" | "dim" | "selected" };

export const cliOutput: readonly TerminalLine[] = [
  { text: "$ seaport", tone: "strong" },
  { text: "PORT    PID      ADDRESS                     PROCESS      FOLDER" },
  { text: "3000    48211    127.0.0.1                   node         /Users/you/code/storefront" },
  { text: "4321    52817    127.0.0.1                   node         /Users/you/code/docs-site" },
  { text: "5173    48390    127.0.0.1                   node         /Users/you/code/dashboard" },
  { text: "5432    812      127.0.0.1                   postgres     /opt/homebrew/var/postgresql" },
  { text: "6379    907      127.0.0.1                   redis-server /opt/homebrew/var" },
  { text: "8000    51042    127.0.0.1                   python3.12   /Users/you/code/api" },
  { text: "" },
  { text: "$ seaport stop 3000", tone: "strong" },
  { text: "Stop node (PID 48211) on port 3000? This affects all its ports. [y/N] y" },
  { text: "Requested termination of PID 48211." },
];

export const tuiOutput: readonly TerminalLine[] = [
  { text: "  Seaport   /   Listening ports   6", tone: "strong" },
  { text: "  Search" },
  { text: "───────────────────────────────────────────────────────────────────────────────────────────", tone: "dim" },
  { text: "  PORT    PROCESS               PID      ADDRESS           FOLDER", tone: "dim" },
  { text: "  3000    node                  48211    127.0.0.1         /Users/you/code/storefront      ", tone: "selected" },
  { text: "  4321    node                  52817    127.0.0.1         /Users/you/code/docs-site" },
  { text: "  5173    node                  48390    127.0.0.1         /Users/you/code/dashboard" },
  { text: "  5432    postgres              812      127.0.0.1         /opt/homebrew/var/postgresql" },
  { text: "  6379    redis-server          907      127.0.0.1         /opt/homebrew/var" },
  { text: "  8000    python3.12            51042    127.0.0.1         /Users/you/code/api" },
  { text: "" },
  { text: "  ↑↓ Move   / Search   Enter Inspect   s Stop   r Refresh   q Quit", tone: "dim" },
];
