import { useState } from "react";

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

function App() {
  const [platform, setPlatform] = useState<Platform>("mac");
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
          <p className="hero-index"><span className="live-mark"/> PORTS / PROCESSES / PROJECTS</p>
          <h1 id="hero-title">Find what<br/>owns each port.</h1>
          <p className="hero-lede">Every port on your machine, with the process and project behind it. Find it, open it, or stop it safely.</p>
          <div className="hero-actions">
            <div className="platform-switch" role="group" aria-label="Choose your platform">
              <button type="button" aria-pressed={platform === "mac"} onClick={() => setPlatform("mac")}>Mac</button>
              <button type="button" aria-pressed={platform === "windows"} onClick={() => setPlatform("windows")}>Windows</button>
            </div>
            <a className="download-button" href={build.href}><ArrowDown/><span>{build.label}</span><span className="button-arrow" aria-hidden="true">↗</span></a>
            <p className="build-requirements" aria-live="polite">{build.requirements}</p>
            <p className="platform-note" aria-live="polite">{build.note}{platform === "mac" && <> <a href="#first-launch">First launch details</a>.</>}</p>
          </div>
          <div className="hero-facts"><span>FREE + OPEN SOURCE</span><span>NO ACCOUNT</span><span>NO TELEMETRY</span></div>
        </div>

        <figure className="hero-product">
          <div className="product-window">
            <div className="window-chrome"><div className="window-lights"><i/><i/><i/></div><span>Seaport</span></div>
            <img src="/assets/site/popover-dark.png" width="920" height="1200" alt="Seaport in dark mode showing five example ports across development servers, databases and runtimes."/>
          </div>
          <figcaption>5 EXAMPLE PORTS <b>·</b> 3 SERVICE GROUPS</figcaption>
        </figure>
      </section>

      <section className="manifest" aria-label="Seaport at a glance">
        <div className="manifest-label">A SMALL TOOL<br/>FOR A COMMON MESS</div>
        <p>That port is busy.<br/><strong>Now you know why.</strong></p>
        <div className="manifest-detail"><span>01 / FIND</span><span>Process · PID · Project</span></div>
        <div className="manifest-detail"><span>02 / ACT</span><span>Open · Copy · Stop</span></div>
      </section>

      <section className="workflow" id="how-it-works" aria-labelledby="workflow-title">
        <div className="section-kicker"><span>02 / THE WORKFLOW</span><span>ONE MENU BAR. EVERY PORT.</span></div>
        <div className="workflow-heading"><h2 id="workflow-title">From “what’s on 3000?”<br/><span>to back in the flow.</span></h2><p>Seaport puts the small, useful answers next to the work you’re already doing.</p></div>
        <div className="workflow-grid">
          <article><span className="step-no">01</span><div className="step-symbol symbol-target">⌖</div><h3>Find the process</h3><p>See the port, process name, PID, project folder and framework in one view.</p><span className="step-foot">NO TERMINAL HUNTING</span></article>
          <article><span className="step-no">02</span><div className="step-symbol symbol-open">↗</div><h3>Take the next step</h3><p>Open the service, copy its address, or inspect more detail without leaving your flow.</p><span className="step-foot">ONE CLICK AWAY</span></article>
          <article><span className="step-no">03</span><div className="step-symbol symbol-stop">⊗</div><h3>Clear it with care</h3><p>Stop a process only after confirmation. Seaport asks before it touches a running service.</p><span className="step-foot">YOU STAY IN CONTROL</span></article>
        </div>
      </section>

      <section className="capabilities" aria-labelledby="capabilities-title">
        <div className="capabilities-top"><div><div className="section-kicker"><span>03 / UNDER THE SURFACE</span><span>BUILT FOR DAILY DEVELOPMENT</span></div><h2 id="capabilities-title">See the service<br/><span>behind each port.</span></h2></div><p>From a single dev server to the services that make a project run, Seaport keeps the details close and the interface quiet.</p></div>
        <div className="capability-list">
          <article><span>01</span><div><h3>Recognises your stack</h3><p>Next.js, Vite, Astro, Django, Rails, Docker and more. Labels appear when Seaport can identify them.</p></div><span className="capability-aside">FRAMEWORKS + SERVICES</span></article>
          <article><span>02</span><div><h3>Works the way you work</h3><p>Use grouped sections or a flat list. Pin common services, add ports and ranges, and tune refresh or startup behavior.</p></div><span className="capability-aside">YOUR PREFERENCES</span></article>
          <article><span>03</span><div><h3>Share when you choose</h3><p>Use cloudflared or ngrok for a public link, or a LAN address and QR code for quick device testing.</p></div><span className="capability-aside">LOCAL BY DEFAULT</span></article>
          <article><span>04</span><div><h3>There when you need it</h3><p>On Mac, open Seaport with <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>P</kbd>. On Windows, reach it from the system tray.</p></div><span className="capability-aside">MENU BAR + SYSTEM TRAY</span></article>
        </div>
      </section>

      <section className="install-section" id="install">
        <div className="install-layout">
          <div className="install-copy"><div className="section-kicker"><span>04 / INSTALL</span><span>MACOS</span></div><h2>Install Seaport<br/><span>with Homebrew.</span></h2><p>Install Seaport alongside the rest of your Mac development tools.</p><p className="first-launch" id="first-launch">The current .dmg build is not notarized. On first open, choose <strong>System Settings → Privacy &amp; Security → Open Anyway</strong>. Homebrew clears this block for you.</p></div>
          <div className="brew-panel"><div className="brew-label"><span>TERMINAL</span><span>HOMEBREW</span></div><div className="command-row"><textarea id="brew-command" rows={2} value="brew trust samanx10/tap && brew install --cask samanx10/tap/seaport" readOnly aria-label="Homebrew install command"/><button type="button" onClick={copyInstallCommand}>{copyState === "copied" ? "COPIED" : "COPY"}<span aria-hidden="true">↗</span></button></div><p className="copy-feedback" aria-live="polite">{copyState === "select" ? "Command selected. Copy it with your keyboard." : "Updates with brew upgrade --cask seaport."}</p><a className="brew-docs" href="https://github.com/samanx10/seaport" target="_blank" rel="noreferrer">VIEW SOURCE ON GITHUB <span aria-hidden="true">↗</span></a></div>
        </div>
      </section>

      <section className="faq-section" id="faq" aria-labelledby="faq-title">
        <div className="faq-heading"><div className="section-kicker"><span>05 / DETAILS</span><span>PLAIN ANSWERS</span></div><h2 id="faq-title">What to<br/><span>know first.</span></h2><p>Good to know before you install.</p></div>
        <div className="faq-list">{questions.map(([question, answer], index) => <details key={question}><summary><span className="faq-number">{String(index + 1).padStart(2, "0")}</span><span>{question}</span><i aria-hidden="true">+</i></summary><p>{answer}</p></details>)}</div>
      </section>
    </main>

    <footer className="site-footer"><div className="footer-main"><a className="wordmark" href="#top"><Mark/><span>seaport</span></a><p>Know what’s listening.</p><a className="footer-top" href="#top">BACK TO TOP ↑</a></div><div className="footer-meta"><span>FREE · OPEN SOURCE · MIT LICENSE</span><span>© SEAPORT 2026</span><div><a href="/blog/">BLOG</a><a href="https://github.com/samanx10/seaport" target="_blank" rel="noreferrer">GITHUB</a><a href="https://github.com/samanx10/seaport/issues" target="_blank" rel="noreferrer">REPORT AN ISSUE</a><a href="https://github.com/samanx10/seaport/blob/main/LICENSE" target="_blank" rel="noreferrer">LICENSE</a></div></div></footer>
  </>;
}

export default App;
