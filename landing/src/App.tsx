import type { ReactNode } from "react";
import { CopyCommand } from "./CopyCommand";
import { HarbourScene } from "./HarbourScene";
import { faq } from "./faq";
import { commands, links } from "./links";
import { cliOutput, tuiOutput, type TerminalLine } from "./terminal-output";

const agent = navigator.userAgent;
const isWindows = /Windows/.test(agent);
const isLinux = /Linux/.test(agent) && !/Android/.test(agent);

function openWarning() {
  document.querySelector<HTMLDetailsElement>("#faq-warning")?.setAttribute("open", "");
}

function Logo() {
  return (
    <svg viewBox="0 0 32 28" aria-hidden="true" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round">
      <path d="M4 10c4-3 7 3 12 0s8 3 12 0M4 16c4-3 7 3 12 0s8 3 12 0M4 22c4-3 7 3 12 0s8 3 12 0" />
    </svg>
  );
}

function Downloads() {
  const mac = <a key="mac" className={isWindows ? "button quiet" : "button"} href={links.mac}>Download for Mac</a>;
  const windows = <a key="windows" className={isWindows ? "button" : "button quiet"} href={links.windows}>Download for Windows</a>;
  return <div className="downloads">{isWindows ? [windows, mac] : [mac, windows]}</div>;
}

function Terminal({ label, lines }: { label: string; lines: readonly TerminalLine[] }) {
  return (
    <pre className="terminal" tabIndex={0} role="region" aria-label={label}>
      {lines.map(({ text, tone }, index) => <span key={index} className={tone}>{text}{"\n"}</span>)}
    </pre>
  );
}

function Way({ name, command, children, preview }: { name: string; command: string; children: ReactNode; preview: ReactNode }) {
  return (
    <article className="way">
      <div>
        <h3>{name}</h3>
        <code>{command}</code>
        <p>{children}</p>
      </div>
      {preview}
    </article>
  );
}

export default function App() {
  return (
    <>
      <a className="skip-link" href="#main">Skip to content</a>
      <header className="masthead">
        <a className="brand" href="/"><Logo />SeaPort</a>
        <nav aria-label="Main">
          <a className="wide-only" href="#terminal">Terminal</a>
          <a className="wide-only" href="#desktop">Desktop app</a>
          <a className="wide-only" href="#faq">FAQ</a>
          <a href={links.blog}>Blog</a>
          <a href={links.github}>GitHub</a>
        </nav>
      </header>

      <main id="main">
        <section className="hero" aria-labelledby="hero-title">
          <h1 id="hero-title">See what lives on every port</h1>
          <p className="lede">
            Your computer is the sea, and every running server is a lit house in the harbour.
            SeaPort shows whose it is and lets you stop it.
          </p>
          <div className="docks">
            <section className="dock" aria-labelledby="dock-desktop">
              <h2 id="dock-desktop">Desktop app</h2>
              <p>Lives in your menu bar or system tray.</p>
              <Downloads />
              <p>{isLinux ? "No Linux app yet. Use the npm package instead." : "macOS 14+, or Windows 10 and 11. Free."}</p>
            </section>
            <section className="dock" aria-labelledby="dock-terminal">
              <h2 id="dock-terminal">Terminal and browser</h2>
              <p>One install gives you a CLI, a TUI and a browser view.</p>
              <CopyCommand command={commands.npm} />
              <p>macOS, Linux or Windows, with Node 20+. <a href={links.npm}>View on npm</a></p>
            </section>
          </div>
          <HarbourScene />
        </section>

        <section className="deep" id="terminal" aria-labelledby="terminal-title">
          <div className="wrap">
            <h2 id="terminal-title">One npm package, three ways in</h2>
            <p className="intro">
              Install <a href={links.npm}>seaport-cli</a> once, then use whichever command suits the moment.
              To try it without installing, run <code>npx seaport-cli</code>.
            </p>
            <Way name="CLI" command="seaport" preview={<Terminal label="Sample CLI output" lines={cliOutput} />}>
              For a quick answer. Add a port to filter the list, or <code>--json</code> for scripts.
            </Way>
            <Way name="TUI" command="seaport tui" preview={<Terminal label="Sample TUI screen" lines={tuiOutput} />}>
              For staying on the keyboard. Search, inspect and stop without leaving your terminal.
            </Way>
            <Way
              name="Browser"
              command="seaport ui"
              preview={<img src="/assets/site/browser-ui.png" width="1100" height="640" loading="lazy" alt="SeaPort in a browser, listing six sample ports with their process, PID, address and folder." />}
            >
              For room to click around. It runs on your computer and closes with Ctrl+C.
            </Way>
          </div>
        </section>

        <section className="desktop" id="desktop" aria-labelledby="desktop-title">
          <div className="wrap">
            <div>
              <h2 id="desktop-title">Or keep it one click away, all day</h2>
              <ul>
                <li>Names the project and framework behind each port</li>
                <li>Opens your site on a phone with a QR code</li>
                <li>Shares a public link through Cloudflare Tunnel or ngrok</li>
                <li>Pins the ports you use most</li>
              </ul>
              <Downloads />
              <h3>Prefer Homebrew?</h3>
              <CopyCommand command={commands.brew} />
              <p>The apps aren't signed yet, so your computer may <a href="#faq-warning" onClick={openWarning}>warn you the first time</a>. On Mac, Homebrew skips that step.</p>
            </div>
            <img src="/assets/site/popover-dark.png" width="920" height="1200" loading="lazy" alt="The SeaPort menu bar panel, with sample ports grouped into PostgreSQL, dev servers and databases." />
          </div>
        </section>

        <section className="faq" id="faq" aria-labelledby="faq-title">
          <div className="wrap">
            <h2 id="faq-title">Good to know</h2>
            <div>
              {faq.map(({ question, answer, id }) => (
                <details key={question} id={id}>
                  <summary>{question}</summary>
                  <p>{answer}</p>
                </details>
              ))}
            </div>
          </div>
        </section>
      </main>

      <footer>
        <p>SeaPort is free and MIT licensed.</p>
        <nav aria-label="Footer">
          <a href={links.github}>GitHub</a>
          <a href={links.npm}>npm</a>
          <a href={links.blog}>Blog</a>
          <a href={links.issues}>Report an issue</a>
          <a href={links.license}>License</a>
        </nav>
      </footer>
    </>
  );
}
