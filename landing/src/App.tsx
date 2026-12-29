import { useRef, useState } from "react";

type Platform = "mac" | "windows";

const builds = {
  mac: {
    label: "Download for Mac",
    href: "https://github.com/samanx10/seaport/releases/latest/download/SeaPort.dmg",
    requirements: "macOS 14+ · 2.8 MB · v1.3.1",
    note: "The .dmg build is not notarized yet.",
  },
  windows: {
    label: "Download for Windows",
    href: "https://github.com/samanx10/seaport/releases/latest/download/SeaPort-Windows-x64.exe",
    requirements: "Windows 10 (1809+) or 11 · x64 · 93 MB · v1.3.1",
    note: "The app is unsigned, so SmartScreen may warn the first time you open it.",
  },
} satisfies Record<Platform, { label: string; href: string; requirements: string; note: string }>;

const questions = [
  ["What does Seaport show?", "Every listening local port with its process, PID, project folder and framework when available. On Windows, Seaport also lists UDP endpoints."],
  ["Can I stop a process from Seaport?", "Yes. Seaport asks before stopping it, sends SIGTERM first on macOS, and only escalates to SIGKILL if the process will not quit."],
  ["Can I share a local port?", "Start a public link with cloudflared or ngrok. Seaport copies the link when it is ready. You can also use a LAN address or QR code to test on your phone over the same Wi-Fi."],
  ["Does it work with Docker, Vite and Next.js?", "Yes. Anything listening on a local TCP port appears in the list, including Docker's published host ports. Common frameworks such as Next.js, Vite, Astro, Django and Rails are labeled when recognised."],
  ["Does Seaport work on Windows?", "Yes. The x64 app runs on Windows 10 (1809+) or 11 and needs no installer. It is unsigned, so SmartScreen may warn on first run."],
  ["Is Seaport free?", "Yes. Seaport is free and MIT licensed, with no account, paid tier or telemetry. The source is on GitHub."],
  ["How do I install it on macOS?", "Download the .dmg and move Seaport into Applications, or use the Homebrew command below. The current .dmg build needs a one-time Open Anyway step in System Settings because it is not notarized yet. The Homebrew cask clears that block."],
  ["What does it need from my computer?", "Seaport reads local listening ports. It does not send your port list anywhere. Network sharing only starts when you choose a tunnel provider."],
] as const;

function Mark() {
  return <svg className="brand-mark" viewBox="0 0 32 32" aria-hidden="true"><path d="M4 10c4-3 7 3 12 0s8 3 12 0M4 16c4-3 7 3 12 0s8 3 12 0M4 22c4-3 7 3 12 0s8 3 12 0" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round"/><circle cx="27" cy="5" r="1.6" fill="currentColor"/></svg>;
}

function ArrowDown() {
  return <svg aria-hidden="true" viewBox="0 0 20 20"><path d="M10 3v10m0 0 4-4m-4 4L6 9M4 16h12" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round"/></svg>;
}

function PortDemo() {
  const [state, setState] = useState<"busy" | "confirm" | "free">("busy");
  const actionButton = useRef<HTMLButtonElement>(null);
  const free = state === "free";
  const action = state === "busy" ? "Stop server" : free ? "Reset demo" : "Stop process";
  const status = state === "busy"
    ? "Next.js (my-app) is using port 3000."
    : free ? "Port 3000 is available." : "Stop my-app on port 3000?";

  function cancelStop() {
    setState("busy");
    actionButton.current?.focus();
  }

  return (
    <figure className="hero-product">
      <div className="product-window">
        <div className="window-chrome">
          <span>Stop a sample server</span>
          <span>Demo</span>
        </div>
        <div className="demo-preview">
          <img
            src="/assets/site/popover-dark.png"
            width="920"
            height="1200"
            alt="Seaport showing Vite on 5173, PostgreSQL on 5432, Redis on 6379 and Python on 8080."
          />
          {free && (
            <div aria-hidden="true">
              <span className="port-count">4 ports</span>
              <span className="server-count">1</span>
              <span className="free-port">3000 &nbsp; Available</span>
            </div>
          )}
        </div>
        <div className="demo-controls">
          <p role="status">{status}</p>
          <div className="demo-actions">
            {state === "confirm" && <button onClick={cancelStop}>Cancel</button>}
            <button ref={actionButton} onClick={() => setState(state === "busy" ? "confirm" : free ? "busy" : "free")}>
              {action}
            </button>
          </div>
        </div>
      </div>
    </figure>
  );
}

function App() {
  const [platform, setPlatform] = useState<Platform>(() => /Windows/.test(navigator.userAgent) ? "windows" : "mac");
  const [copyState, setCopyState] = useState<"idle" | "copied" | "select">("idle");
  const build = builds[platform];

  async function copyInstallCommand() {
    const input = document.querySelector<HTMLTextAreaElement>("#brew-command");
    if (!input) return;
    try {
      await navigator.clipboard.writeText(input.value);
      setCopyState("copied");
    } catch {
      input.focus();
      input.select();
      document.execCommand("copy");
      setCopyState("select");
    }
    window.setTimeout(() => setCopyState("idle"), 2400);
  }

  return <>
    <a className="skip-link" href="#main">Skip to content</a>
    <header className="masthead" id="top">
      <div className="masthead-inner">
        <a className="wordmark" href="#top" aria-label="Seaport home"><Mark/><span>seaport</span></a>
        <span className="masthead-note">LOCAL PORT MONITOR <i>·</i> MACOS + WINDOWS</span>
        <nav aria-label="Main navigation"><a href="#how-it-works">How it works</a><a href="#faq">FAQ</a><a href="/blog/">Blog</a><a href="https://github.com/samanx10/seaport" target="_blank" rel="noreferrer">GitHub <span aria-hidden="true">↗</span></a></nav>
      </div>
    </header>

    <main id="main">
      <section className="hero" aria-labelledby="hero-title">
        <div className="hero-copy">
          <h1 id="hero-title">Port 3000<br/>already in use?</h1>
          <p className="hero-lede">Seaport shows which project is running. Open it in your browser or stop it to free the port.</p>
          <div className="hero-actions">
            <div className="platform-switch" role="group" aria-label="Choose your platform">
              <button type="button" aria-pressed={platform === "mac"} onClick={() => setPlatform("mac")}>Mac</button>
              <button type="button" aria-pressed={platform === "windows"} onClick={() => setPlatform("windows")}>Windows</button>
            </div>
            <a className="download-button" href={build.href}><ArrowDown/><span>{build.label}</span><span className="button-arrow" aria-hidden="true">↗</span></a>
            <p className="build-requirements" aria-live="polite">{build.requirements}</p>
            <p className="platform-note" aria-live="polite">{build.note}{platform === "mac" && <> <a href="#first-launch">First launch details</a>.</>}</p>
          </div>
          <p className="hero-facts">Free and open source. No account or telemetry.</p>
        </div>

        <PortDemo/>
      </section>

      <section className="workflow" id="how-it-works" aria-labelledby="workflow-title">
        <div className="workflow-heading">
          <h2 id="workflow-title">From localhost<br/><span>to your phone.</span></h2>
          <p>Open Seaport from your Mac menu bar or Windows system tray and pick the server you want to share.</p>
        </div>
        <div className="workflow-grid">
          <article>
            <h3>Find your project</h3>
            <p>Search for 3000. Check the project folder and process ID before opening the server or stopping it.</p>
          </article>
          <article>
            <h3>Test on your phone</h3>
            <p>Run the server on your local network. Connect your phone to the same Wi-Fi and scan the QR code in Seaport to open the site.</p>
          </article>
          <article>
            <h3>Send a preview link</h3>
            <p>With cloudflared or ngrok installed, start a tunnel for your port. Seaport copies the public URL so you can send it to a teammate.</p>
          </article>
        </div>
      </section>

      <section className="capabilities" aria-labelledby="capabilities-title">
        <div className="capabilities-top"><div><h2 id="capabilities-title">See the service<br/><span>behind each port.</span></h2></div><p>See your dev servers, databases and background services in one list.</p></div>
        <div className="capability-list">
          <article><div><h3>Recognises your stack</h3><p>Next.js, Vite, Astro, Django, Rails, Docker and more. Labels appear when Seaport can identify them.</p></div><span className="capability-aside">FRAMEWORKS + SERVICES</span></article>
          <article><div><h3>Pin frequently used ports</h3><p>Use grouped sections or a flat list. Pin common services, add ports and ranges, and tune refresh or startup behavior.</p></div><span className="capability-aside">YOUR PREFERENCES</span></article>
          <article><div><h3>Open Seaport from anywhere</h3><p>On Mac, open Seaport with <span className="shortcut"><kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>P</kbd></span>. On Windows, reach it from the system tray.</p></div><span className="capability-aside">MENU BAR + SYSTEM TRAY</span></article>
        </div>
      </section>

      <section className="install-section" id="install">
        <div className="install-layout">
          <div className="install-copy">
            <h2>Install Seaport</h2>
            <div className="install-downloads">
              {Object.values(builds).map(({ label, href, requirements }) => (
                <div key={label}>
                  <a href={href}><ArrowDown/>{label}</a>
                  <p>{requirements}</p>
                </div>
              ))}
            </div>
            <a className="terminal-link" href="https://github.com/samanx10/seaport/tree/main/cli">
              Try the CLI, terminal UI or browser dashboard
            </a>
            <p className="first-launch" id="first-launch">
              On Mac, drag Seaport into Applications. The .dmg is not notarized. If prompted, choose <strong>System Settings → Privacy &amp; Security → Open Anyway</strong>.
              On Windows, run the .exe directly. SmartScreen may warn you on first launch because the app is unsigned.
            </p>
          </div>
          <div className="brew-panel"><div className="brew-label"><span>Install on Mac with Homebrew</span></div><div className="command-row"><textarea id="brew-command" rows={3} value={"brew trust samanx10/tap &&\nbrew install --cask samanx10/tap/seaport"} readOnly aria-label="Homebrew install command"/><button type="button" onClick={copyInstallCommand}>{copyState === "copied" ? "COPIED" : "COPY"}<span aria-hidden="true">↗</span></button></div><p className="copy-feedback" aria-live="polite">{copyState === "select" ? "Command selected. Copy it with your keyboard." : "Update with brew upgrade --cask seaport."}</p><a className="brew-docs" href="https://github.com/samanx10/seaport" target="_blank" rel="noreferrer">VIEW SOURCE ON GITHUB <span aria-hidden="true">↗</span></a></div>
        </div>
      </section>

      <section className="faq-section" id="faq" aria-labelledby="faq-title">
        <div className="faq-heading"><h2 id="faq-title">FAQ</h2></div>
        <div className="faq-list">{questions.map(([question, answer], index) => <details key={question}><summary><span className="faq-number">{String(index + 1).padStart(2, "0")}</span><span>{question}</span><i aria-hidden="true">+</i></summary><p>{answer}</p></details>)}</div>
      </section>
    </main>

    <footer className="site-footer"><div className="footer-main"><a className="wordmark" href="#top"><Mark/><span>seaport</span></a><p>Know what’s listening.</p><a className="footer-top" href="#top">BACK TO TOP ↑</a></div><div className="footer-meta"><span>FREE · OPEN SOURCE · MIT LICENSE</span><span>© SEAPORT 2026</span><div><a href="/blog/">BLOG</a><a href="https://github.com/samanx10/seaport" target="_blank" rel="noreferrer">GITHUB</a><a href="https://github.com/samanx10/seaport/issues" target="_blank" rel="noreferrer">REPORT AN ISSUE</a><a href="https://github.com/samanx10/seaport/blob/main/LICENSE" target="_blank" rel="noreferrer">LICENSE</a></div></div></footer>
  </>;
}

export default App;
