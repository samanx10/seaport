// Rendered on the page and, through vite.config.ts, as FAQPage structured data.
type Entry = { question: string; answer: string; id?: string };

export const faq: readonly Entry[] = [
  {
    question: "Which one should I install?",
    answer: "Get the desktop app if you want your ports one click away in the menu bar or system tray. Get the npm package if you live in the terminal, write scripts, or use Linux. You can use both.",
  },
  {
    question: "What does SeaPort show?",
    answer: "Every listening local TCP port with its process and PID, plus the project folder when available. The desktop app also names common frameworks, and on Windows it lists UDP endpoints.",
  },
  {
    question: "Is it safe to stop a process?",
    answer: "SeaPort asks first and checks that the process still owns the port. Stopping a process closes all of its ports, and unsaved work in it may be lost.",
  },
  {
    question: "Does it work on Linux?",
    answer: "The npm package does, including the TUI and browser view. It needs Node.js 20 or later and lsof. There is no Linux desktop app.",
  },
  {
    question: "Can I share a local port?",
    answer: "Yes, from the desktop app. Start a public link with cloudflared or ngrok, or scan a QR code to open the site on a phone on the same Wi-Fi.",
  },
  {
    question: "Does it work with Docker, Vite and Next.js?",
    answer: "Yes. Anything listening on a local TCP port appears in the list, including Docker's published host ports.",
  },
  {
    id: "faq-warning",
    question: "Why does my computer warn me when I open the app?",
    answer: "The Mac download is not notarized yet, so macOS blocks it once. Open System Settings, then Privacy & Security, and choose Open Anyway. Installing with Homebrew skips that step. The Windows app is unsigned, so SmartScreen may warn on first launch.",
  },
  {
    question: "Is SeaPort free?",
    answer: "Yes. It is free and MIT licensed, with no account and no telemetry. Your port list stays on your computer unless you choose to share a port.",
  },
];
