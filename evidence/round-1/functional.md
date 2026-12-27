# Functional checks

Tested locally in an isolated Playwright Chromium session on 2026-12-27. All processes and tunnel addresses are illustrative. No local process commands ran.

| Flow | Observed result | Result |
|---|---|---|
| Dock selection | Selecting Postgres selects row 5432 and displays `/opt/homebrew/var/postgresql`, TCP IPv4 + IPv6 | PASS |
| Search empty / clear | Impossible query displays no-matching-ports and Clear search; clear restores list and focuses input | PASS |
| Rescan | Restores five rows, port3000 selected, clears route selection | PASS |
| Row sharing | Toggles aria-pressed, harbor sharing class and explicit no-real-tunnel feedback | PASS |
| Homebrew copy | Clipboard success feedback and Copied label observed after awaiting asynchronous write | PASS |
| Clipboard denied | Injected rejected write produces select-and-copy-manually toast | PASS |
| Kill | First press changes to confirmation; second stops illustrative process, shows available berth and focuses restart | PASS |
| Kill reset | Restart enables kill action and restores occupied berth | PASS |
| Cloudflare | Start exposes connecting state, then example trycloudflare address; copy feedback and stop return to start | PASS |
| ngrok | Provider selection, connecting, example ngrok address and stop return to start | PASS |
| LAN | Copy URL action uses illustrative local-network address | PASS |
| Theme | Demo appearance changes to light; smaller theme sample toggles pressed state | PASS |
| Language sample | Sample toggles English/Arabic; global language sets html lang and direction and localized page | PASS |
| Login sample | Switch toggles aria-checked through click and Space | PASS |
| FAQs | All seven expand with matching aria-expanded; opening another collapses preceding question | PASS |
| Keyboard | Shift+Tab reaches appearance, Tab reaches search; visible 2px focus outline; Enter FAQ, Space switch and Ctrl+K search work | PASS |
| Reduced motion | Tunnel resolves without animated wait, shows explicit example-address status | PASS |
| Anchors | All six internal hash links resolve to existing targets | PASS |
| Local blog | /blog/ returns HTTP200 | PASS |

External links were inspected for correct destinations; no download was initiated and release binaries were not validated. No dialogs or focus-trapping overlays exist. Homebrew and provider copy feedback was awaited in the final interaction logs. LAN toast logging can show the previous message because that initial sample preceded the clipboard promise; the handler and visible URL were inspected.
