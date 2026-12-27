/* Seaport, rebuilt for the browser from the app's SwiftUI views (SeaPort/Views).
   Strings, layout and flows follow the app. Processes, tunnels and the LAN address are samples. */
(() => {
  const $ = (s, r = document) => r.querySelector(s);
  const mac = $("#mac");
  if (!mac) return;
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const touch = matchMedia("(hover: none)").matches;
  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));

  /* ---------- icons (SF Symbol look-alikes) ---------- */
  const P = 'fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"';
  const I = {
    waves: `<svg viewBox="0 0 20 20" ${P} stroke-width="1.7"><path d="M3 7.5c2-1.6 3.5 1.6 7 0s5 1.6 7 0M3 11.5c2-1.6 3.5 1.6 7 0s5 1.6 7 0M3 15.5c2-1.6 3.5 1.6 7 0s5 1.6 7 0"/></svg>`,
    search: `<svg viewBox="0 0 16 16" ${P}><circle cx="7" cy="7" r="4.6"/><path d="m10.4 10.4 3.4 3.4"/></svg>`,
    xfill: `<svg viewBox="0 0 16 16"><circle cx="8" cy="8" r="6.5" fill="currentColor"/><path d="m5.8 5.8 4.4 4.4m0-4.4-4.4 4.4" stroke="var(--sp-bg-solid)" stroke-width="1.4" stroke-linecap="round"/></svg>`,
    chev: `<svg viewBox="0 0 16 16" ${P} stroke-width="1.9"><path d="m6 3.5 4.5 4.5L6 12.5"/></svg>`,
    pinFill: `<svg viewBox="0 0 16 16" fill="currentColor"><path d="M5.5 2h5l-.6 4.2 2.1 2.3v1H8.6V14L8 15l-.6-1V9.5H4v-1l2.1-2.3z"/></svg>`,
    pin: `<svg viewBox="0 0 16 16" ${P}><path d="M5.5 2h5l-.6 4.2 2.1 2.3v1H4v-1l2.1-2.3zM8 9.5V15"/></svg>`,
    globe: `<svg viewBox="0 0 20 20" ${P}><circle cx="10" cy="10" r="7"/><path d="M3 10h14M10 3c-2.2 2-3.2 4.4-3.2 7s1 5 3.2 7c2.2-2 3.2-4.4 3.2-7s-1-5-3.2-7"/></svg>`,
    drive: `<svg viewBox="0 0 20 20" ${P}><path d="M3 11.5 5 5h10l2 6.5v3.5H3z"/><path d="M3 11.5h14"/><circle cx="14" cy="13.3" r=".6" fill="currentColor"/></svg>`,
    terminal: `<svg viewBox="0 0 20 20" ${P}><rect x="2.5" y="4" width="15" height="12" rx="2.5"/><path d="m6 8.5 2.3 1.8L6 12M10 12.2h4"/></svg>`,
    app: `<svg viewBox="0 0 20 20" ${P}><rect x="3" y="5" width="12" height="12" rx="3"/><circle cx="15.5" cy="4.5" r="2.2" fill="currentColor" stroke="none"/></svg>`,
    gear2: `<svg viewBox="0 0 20 20" ${P}><circle cx="8" cy="11" r="2.3"/><path d="M8 5.8v1.6m0 7.2v1.6M2.8 11h1.6m7.2 0h1.6M4.3 7.3l1.1 1.1m5.2 5.2 1.1 1.1m0-7.4-1.1 1.1m-5.2 5.2-1.1 1.1"/><circle cx="15" cy="5.5" r="1.4"/></svg>`,
    network: `<svg viewBox="0 0 20 20" ${P}><rect x="7.5" y="2.5" width="5" height="4" rx="1"/><rect x="2.5" y="13.5" width="5" height="4" rx="1"/><rect x="12.5" y="13.5" width="5" height="4" rx="1"/><path d="M10 6.5v3.5M5 13.5V10h10v3.5"/></svg>`,
    open: `<svg viewBox="0 0 20 20" ${P}><rect x="3.5" y="3.5" width="13" height="13" rx="2.5"/><path d="M8 12l5-5m-3.6 0H13v3.6"/></svg>`,
    copy: `<svg viewBox="0 0 20 20" ${P}><path d="M7 6.5V4.8c0-.7.6-1.3 1.3-1.3h5.3l2.9 2.9v7.3c0 .7-.6 1.3-1.3 1.3H13"/><rect x="3.5" y="6.5" width="9.5" height="10" rx="1.3"/></svg>`,
    share: `<svg viewBox="0 0 20 20" ${P}><path d="M10 12.5V3m-3 3 3-3 3 3M6.5 9H5.3c-.7 0-1.3.6-1.3 1.3v5.4c0 .7.6 1.3 1.3 1.3h9.4c.7 0 1.3-.6 1.3-1.3v-5.4c0-.7-.6-1.3-1.3-1.3h-1.2"/></svg>`,
    stopc: `<svg viewBox="0 0 20 20" ${P}><circle cx="10" cy="10" r="7"/><rect x="7.4" y="7.4" width="5.2" height="5.2" rx=".8" fill="currentColor" stroke="none"/></svg>`,
    xc: `<svg viewBox="0 0 20 20" ${P}><circle cx="10" cy="10" r="7"/><path d="m7.5 7.5 5 5m0-5-5 5"/></svg>`,
    info: `<svg viewBox="0 0 20 20" ${P}><circle cx="10" cy="10" r="7"/><path d="M10 9v4.5M10 6.4v.1"/></svg>`,
    warn: `<svg viewBox="0 0 20 20" ${P}><path d="M10 3.2 17.5 16H2.5z"/><path d="M10 8v3.6m0 2v.1"/></svg>`,
    clock: `<svg viewBox="0 0 16 16" ${P}><circle cx="8" cy="8" r="6"/><path d="M8 4.8V8l2 1.4"/></svg>`,
    refresh: `<svg viewBox="0 0 16 16" ${P}><path d="M13 8a5 5 0 1 1-1.5-3.6M13 2.5v2.8h-2.8"/></svg>`,
    sections: `<svg viewBox="0 0 16 16" ${P}><path d="M3 3.5h10M3 6.5h10"/><rect x="3" y="9" width="10" height="4.5" rx="1"/></svg>`,
    list: `<svg viewBox="0 0 16 16" ${P}><path d="M6 4h7.5M6 8h7.5M6 12h7.5"/><circle cx="3" cy="4" r=".6" fill="currentColor"/><circle cx="3" cy="8" r=".6" fill="currentColor"/><circle cx="3" cy="12" r=".6" fill="currentColor"/></svg>`,
    gear: `<svg viewBox="0 0 16 16" ${P}><circle cx="8" cy="8" r="2.2"/><path d="M8 1.8v1.7m0 9v1.7M1.8 8h1.7m9 0h1.7M3.6 3.6l1.2 1.2m6.4 6.4 1.2 1.2m0-8.8-1.2 1.2m-6.4 6.4-1.2 1.2"/></svg>`,
    folder: `<svg viewBox="0 0 20 20" ${P}><path d="M3 6.2c0-.9.7-1.7 1.6-1.7h3.2l1.6 1.8h6c.9 0 1.6.7 1.6 1.6v6.4c0 .9-.7 1.7-1.6 1.7H4.6c-.9 0-1.6-.8-1.6-1.7z"/></svg>`,
    check: `<svg viewBox="0 0 16 16" ${P} stroke-width="1.8"><path d="m3.5 8.3 3 3 6-6.6"/></svg>`,
    okc: `<svg viewBox="0 0 20 20"><circle cx="10" cy="10" r="7.5" fill="currentColor"/><path d="m6.6 10.2 2.3 2.3 4.6-5" fill="none" stroke="#fff" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>`,
    infoc: `<svg viewBox="0 0 20 20"><circle cx="10" cy="10" r="7.5" fill="currentColor"/><path d="M10 9v4.6M10 6.3v.1" stroke="#fff" stroke-width="1.8" stroke-linecap="round"/></svg>`,
    warnf: `<svg viewBox="0 0 20 20"><path d="M10 2.6 18.2 16.6H1.8z" fill="currentColor"/><path d="M10 8v3.8m0 2.1v.1" stroke="#fff" stroke-width="1.7" stroke-linecap="round"/></svg>`,
    key: `<svg viewBox="0 0 20 20" fill="currentColor"><path d="M12.5 2.5a5 5 0 0 0-4.8 6.4L2.5 14v3.5H6V16h1.7v-1.7h1.7l1.7-1.8a5 5 0 1 0 1.4-10m1.5 2.6a1.4 1.4 0 1 1 0 2.8 1.4 1.4 0 0 1 0-2.8"/></svg>`,
    tunnel: `<svg viewBox="0 0 20 20" ${P}><circle cx="4.5" cy="15" r="1.8"/><circle cx="15.5" cy="15" r="1.8"/><circle cx="10" cy="4.5" r="1.8"/><path d="M5.6 13.4 9 6.1m2 0 3.4 7.3M6.4 15h7.2" stroke-dasharray="1.6 2"/></svg>`,
  };

  /* ---------- data ---------- */
  const CAT = {
    dev: { title: "Dev servers", icon: "globe" }, db: { title: "Databases", icon: "drive" },
    runtime: { title: "Runtimes", icon: "terminal" }, app: { title: "App helpers", icon: "app" },
    system: { title: "System services", icon: "gear2" }, unknown: { title: "Other", icon: "network" },
  };
  const CAT_ORDER = ["dev", "db", "runtime", "app", "system", "unknown"];

  const PRESETS = [
    ["nextjs", "Next.js", [3000, 3001]], ["react", "React (CRA)", [3000]], ["vite", "Vite", [5173, 5174]],
    ["tanstack", "TanStack Start", [3000, 4000]], ["astro", "Astro", [4321]], ["svelte", "SvelteKit", [5173, 4173]],
    ["nuxt", "Nuxt", [3000, 24678]], ["remix", "Remix", [3000, 8002]], ["express", "Express / Fastify", [3000, 4000, 5000]],
    ["django", "Django", [8000]], ["flask", "Flask", [5000, 8000]], ["rails", "Rails", [3000, 3001]],
    ["spring", "Spring Boot", [8080, 8081]], ["laravel", "Laravel", [8000, 8001]], ["dotnet", ".NET", [5000, 5001, 7000, 7001]],
    ["gohttp", "Go (net/http)", [8080, 8888]], ["actix", "Rust (Actix/Rocket)", [8000, 8080]],
    ["postgres", "PostgreSQL", [5432, 5433]], ["mysql", "MySQL / MariaDB", [3306, 3307]], ["mongo", "MongoDB", [27017, 27018, 27019]],
    ["redis", "Redis", [6379, 6380]], ["elasticsearch", "Elasticsearch", [9200, 9300]], ["cassandra", "Cassandra", [9042, 7000, 7001, 9160]],
    ["couchdb", "CouchDB", [5984]], ["influx", "InfluxDB", [8086, 8088]], ["neo4j", "Neo4j", [7474, 7687]],
    ["supabase", "Supabase (local)", [], [54321, 54324]], ["firebase", "Firebase Emulators", [4000, 4400, 4500, 8080, 9000, 9099, 5001, 9199]],
    ["appwrite", "Appwrite", [80, 443, 8080]], ["kafka", "Kafka", [9092, 2181, 9093]], ["rabbitmq", "RabbitMQ", [5672, 15672]],
    ["nats", "NATS", [4222, 8222]], ["docker", "Docker dev range", [], [8000, 8999]],
  ].map(([id, name, ports, range]) => ({ id, name, ports, range }));
  const presetHas = (pr, port) => pr.ports.includes(port) || (pr.range && port >= pr.range[0] && port <= pr.range[1]);

  const node = "/opt/homebrew/bin/node";
  const BASE = () => [
    { port: 3000, proc: "node", pid: 48211, cat: "dev", fw: "next.js", proj: "storefront", cwd: "~/dev/storefront", exe: node, files: 38, http: [200, 12], page: "storefront" },
    { port: 4321, proc: "node", pid: 52817, cat: "dev", fw: "astro", proj: "docs-site", cwd: "~/dev/docs-site", exe: node, files: 29, http: [200, 8], page: "docs" },
    { port: 5173, proc: "node", pid: 48390, cat: "dev", fw: "vite", proj: "dashboard", cwd: "~/dev/dashboard", exe: node, files: 41, http: [200, 5], page: "dashboard" },
    { port: 8000, proc: "python3.12", pid: 51042, cat: "dev", fw: "django", proj: "api", cwd: "~/dev/api", exe: "/opt/homebrew/bin/python3.12", files: 22, http: [200, 31], page: "api" },
    { port: 5432, proc: "postgres", pid: 812, cat: "db", fw: null, proj: "", cwd: "/opt/homebrew/var/postgresql@16", exe: "/opt/homebrew/opt/postgresql@16/bin/postgres", files: 17, http: null, page: "empty" },
    { port: 6379, proc: "redis-server", pid: 907, cat: "db", fw: null, proj: "", cwd: "/opt/homebrew/var/db/redis", exe: "/opt/homebrew/opt/redis/bin/redis-server", files: 11, http: null, page: "empty" },
    { port: 27017, proc: "mongod", pid: 2218, cat: "db", fw: null, proj: "", cwd: "/opt/homebrew/var/mongodb", exe: "/opt/homebrew/bin/mongod", files: 64, http: null, page: "empty" },
    { port: 5000, proc: "ControlCenter", pid: 611, cat: "system", fw: null, proj: "", cwd: "/", exe: "/System/Library/CoreServices/ControlCenter.app/Contents/MacOS/ControlCenter", files: 92, http: [403, 2], page: "forbidden" },
    { port: 7000, proc: "ControlCenter", pid: 611, cat: "system", fw: null, proj: "", cwd: "/", exe: "/System/Library/CoreServices/ControlCenter.app/Contents/MacOS/ControlCenter", files: 92, http: [403, 2], page: "forbidden" },
    { port: 57621, proc: "Spotify", pid: 3302, cat: "app", fw: null, proj: "", cwd: "/", exe: "/Applications/Spotify.app/Contents/MacOS/Spotify", files: 140, http: null, page: "empty" },
  ];

  const S = {
    open: false, theme: "system", badge: "count", refresh: "s3", rowDisplay: "both", provider: "auto", onlyReal: true, launch: true,
    view: "sections", search: "", pinned: ["postgres"], collapsed: new Set(), collapsedSearch: new Set(), expanded: new Set(),
    tunnels: {}, ngrokToken: false, ports: BASE(), lastScan: Date.now(), banner: null, alert: null,
    pinMenu: false, termRunning: false,
  };
  const words = ["tidal", "coral", "harbor", "reef", "kelp", "lagoon", "brine", "anchor", "drift", "pearl", "shoal", "current", "jetty", "buoy"];
  const pick = () => words[Math.floor(Math.random() * words.length)];

  /* ---------- tasks (the guided tour under the Mac) ---------- */
  const tasks = new Set();
  const done = (id) => {
    if (tasks.has(id)) return;
    tasks.add(id);
    const li = document.querySelector(`[data-task="${id}"]`);
    if (li) li.classList.add("done");
    const c = $("#taskCount"); if (c) c.textContent = `${tasks.size} of 6`;
  };

  /* ---------- derived ---------- */
  const visiblePorts = () => S.ports.filter((p) => !S.onlyReal || !["app", "system"].includes(p.cat) || S.pinned.some((id) => presetHas(PRESETS.find((x) => x.id === id), p.port)));
  const matches = (p, q) => [p.port, p.proc, p.pid, p.fw || "", p.proj].join(" ").toLowerCase().includes(q);
  const filtered = () => {
    const q = S.search.trim().toLowerCase();
    return visiblePorts().filter((p) => !q || matches(p, q)).sort((a, b) => a.port - b.port);
  };
  const sectioned = (ports) => {
    const out = []; const used = new Set();
    for (const id of S.pinned) {
      const pr = PRESETS.find((x) => x.id === id);
      const inG = ports.filter((p) => !used.has(p) && presetHas(pr, p.port));
      inG.forEach((p) => used.add(p));
      if (inG.length) out.push({ id: "g:" + id, title: pr.name, pinned: true, ports: inG });
    }
    for (const c of CAT_ORDER) {
      const inC = ports.filter((p) => !used.has(p) && p.cat === c);
      if (inC.length) out.push({ id: "c:" + c, title: CAT[c].title, pinned: false, ports: inC });
    }
    return out;
  };
  const resolvedTheme = () => (S.theme === "system" ? (matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light") : S.theme);
  const activeProvider = () => (S.provider === "ngrok" ? "ngrok" : "cloudflared");

  /* ---------- elements ---------- */
  const panel = $("#sp"), list = $("#spList"), head = $("#spMeta"), foot = $("#spFoot"), search = $("#spSearch"), clear = $("#spClear");
  const banner = $("#spBanner"), icon = $("#mbSeaport"), badge = $("#mbBadge"), alertBox = $("#macAlert");
  const term = $("#termBody"), browser = $("#winBrowser"), settings = $("#winSettings");

  /* ---------- rendering ---------- */
  function rowHTML(p) {
    const t = S.tunnels[p.port];
    const ex = S.expanded.has(p.port);
    const showIcon = S.rowDisplay !== "labelOnly", showName = S.rowDisplay !== "iconOnly";
    const meta = [p.fw || (!showName ? p.proc : null), p.proj || null, `PID ${p.pid}`].filter(Boolean).join(" · ");
    let status = "";
    if (t?.status === "running") status = `<span class="sp-public"><i></i>Public</span>`;
    else if (t?.status === "starting") status = `<span class="sp-spin" aria-label="Starting tunnel"></span>`;
    else if (t?.status === "failed") status = `<span class="sp-warnic">${I.warn}</span>`;
    const tIcon = t?.status === "failed" ? I.info : t ? I.stopc : I.share;
    const tTitle = t?.status === "failed" ? "Review tunnel error" : t ? "Stop public tunnel" : "Share publicly through a tunnel";
    return `<div class="sp-row${ex ? " ex" : ""}" data-port="${p.port}">
      <div class="sp-main">
        <button class="sp-rowbtn" data-a="expand" aria-expanded="${ex}" aria-label="${ex ? "Collapse details" : "Show details"} for port ${p.port}">
          ${showIcon ? `<span class="sp-cat">${I[CAT[p.cat].icon]}</span>` : ""}
          <span class="sp-text"><span class="sp-l1"><b class="sp-port">${p.port}</b>${showName ? `<span class="sp-proc">${esc(p.proc)}</span>` : ""}${status}</span>
          <span class="sp-meta">${esc(meta)}</span></span>
          <span class="sp-chev">${I.chev}</span>
        </button>
        <span class="sp-pills">
          <button class="sp-pill acc" data-a="open" title="Open localhost in browser" aria-label="Open localhost:${p.port}">${I.open}</button>
          <button class="sp-pill acc" data-a="copy" title="Copy localhost address" aria-label="Copy localhost:${p.port}">${I.copy}</button>
          <button class="sp-pill pos" data-a="tunnel" title="${tTitle}" aria-label="${tTitle}">${tIcon}</button>
          <button class="sp-pill dan" data-a="kill" title="Kill PID ${p.pid}" aria-label="Kill PID ${p.pid}">${I.xc}</button>
        </span>
      </div>${ex ? inspectHTML(p, t) : ""}</div>`;
  }

  function tunnelHTML(p, t) {
    if (!t) {
      return `<button class="sp-link tint" data-a="tstart">${I.tunnel}${activeProvider() === "ngrok" ? "Start ngrok tunnel" : "Start Cloudflare Tunnel"}</button>`;
    }
    if (t.status === "starting") return `<div class="sp-tline"><span class="sp-spin"></span><small>Starting tunnel…</small><span class="sp-grow"></span><button class="sp-link dan" data-a="tstop">${I.stopc}Stop</button></div>`;
    if (t.status === "running") return `<div class="sp-turl"><i></i><code title="${t.url}">${t.url}</code></div>
      <div class="sp-tline"><button class="sp-link" data-a="topen">${I.open}Open</button><button class="sp-link" data-a="tcopy">${I.copy}Copy URL</button><button class="sp-link" data-a="tshare">${I.share}Share</button><span class="sp-grow"></span><button class="sp-link dan" data-a="tstop">${I.stopc}Stop</button></div>`;
    return `<div class="sp-auth">
      <div class="sp-tline"><span class="tint">${I.key}</span><b>Set up ngrok</b><span class="sp-grow"></span><button class="sp-link" data-a="tstop" aria-label="Dismiss error">✕</button></div>
      <p>ngrok needs an authtoken once. Open the dashboard, copy your token, and paste it below.</p>
      <button class="sp-link tint" data-a="ngdash">${I.open}Open ngrok dashboard</button>
      <form class="sp-tline" data-form="token"><input type="password" class="sp-token" placeholder="Paste authtoken here" aria-label="ngrok authtoken" autocomplete="off"><button class="sp-btn" type="submit">Save &amp; retry</button></form>
      <small class="sp-muted">Sample: any text works here, and nothing is sent anywhere.</small></div>`;
  }

  function inspectHTML(p, t) {
    const lan = `http://192.168.1.24:${p.port}`;
    let qr = "";
    try { const q = qrcode(0, "M"); q.addData(lan); q.make(); qr = q.createSvgTag({ cellSize: 2, margin: 0, scalable: true }); } catch { qr = ""; }
    const kv = (k, v, cls = "") => `<span class="sp-k">${k}</span><span class="sp-v ${cls}">${v}</span>`;
    const http = p.http ? kv("HTTP", `${p.http[0]} · ${p.http[1]}ms`, p.http[0] < 400 ? "ok" : "warnc") : "";
    return `<div class="sp-inspect">
      <div class="sp-kv">
        ${kv("Directory", `<code title="${p.cwd}">${esc(p.cwd)}</code><button class="sp-mini" data-a="finder" title="Reveal in Finder" aria-label="Reveal in Finder">${I.folder}</button>`)}
        ${kv("Executable", `<code title="${p.exe}">${esc(p.exe)}</code>`)}
        ${kv("Files", `${p.files} open`)}${http}
        ${kv("User", p.cat === "system" ? "you" : "you")}${kv("Protocol", "IPv4 + IPv6")}${kv("Process", `${esc(p.proc)} · PID ${p.pid}`)}
      </div>
      <hr><div class="sp-sec"><span class="sp-cap">Share publicly</span>${tunnelHTML(p, t)}</div>
      <hr><div class="sp-sec sp-lan"><div><span class="sp-cap">Test on phone</span><code>${lan}</code><button class="sp-link" data-a="lancopy">${I.copy}Copy URL</button><small class="sp-muted">Sample address on a sample Wi-Fi.</small></div><span class="sp-qr" role="img" aria-label="QR code for ${lan}">${qr}</span></div>
    </div>`;
  }

  function renderList() {
    const ports = filtered();
    if (!ports.length) {
      list.innerHTML = S.search
        ? `<div class="sp-empty">${I.search}<b>No matching ports</b><button class="sp-btn" data-a="clearsearch">Clear search</button></div>`
        : `<div class="sp-empty">${I.network}<b>No listening ports</b><button class="sp-btn" data-a="refresh">Scan now</button></div>`;
    } else if (S.view === "list") {
      list.innerHTML = ports.map(rowHTML).join("");
    } else {
      const col = S.search ? S.collapsedSearch : S.collapsed;
      list.innerHTML = sectioned(ports).map((s) => `
        <button class="sp-sechead${col.has(s.id) ? "" : " open"}" data-a="section" data-id="${s.id}" aria-expanded="${!col.has(s.id)}">
          <span class="sp-chev">${I.chev}</span>${s.pinned ? `<span class="sp-pinic">${I.pinFill}</span>` : ""}<span>${esc(s.title)}</span><span class="sp-count">${s.ports.length}</span>
        </button>${col.has(s.id) ? "" : s.ports.map(rowHTML).join("")}`).join("");
    }
    renderHead();
    renderBadge();
  }

  function age() {
    const s = Math.max(0, (Date.now() - S.lastScan) / 1000);
    return s < 1 ? "just now" : s < 60 ? `${Math.floor(s)}s ago` : `${Math.floor(s / 60)}m ago`;
  }
  function renderHead() {
    const n = filtered().length;
    head.textContent = `${n} ${n === 1 ? "port" : "ports"} · scanned ${age()}`;
  }
  function renderFoot() {
    const label = { s1: "Scanning every 1s", s3: "Scanning every 3s", s10: "Scanning every 10s", manual: "Manual scan only" }[S.refresh];
    foot.innerHTML = `<span class="sp-cad">${I.clock}${label}</span><span class="sp-grow"></span>
      <button class="sp-fbtn" data-a="refresh" title="Refresh now (⌘R)" aria-label="Refresh now">${I.refresh}</button>
      <span class="sp-pinwrap"><button class="sp-fbtn" data-a="pinmenu" title="Pin or unpin a preset group" aria-label="Pin or unpin a preset group" aria-expanded="${S.pinMenu}">${I.pin}</button>
      ${S.pinMenu ? `<div class="sp-menu" role="menu"><div class="sp-menu-h">Pin a preset group</div>${PRESETS.map((pr) => `<button role="menuitemcheckbox" aria-checked="${S.pinned.includes(pr.id)}" data-a="pin" data-id="${pr.id}"><span class="sp-mchk">${S.pinned.includes(pr.id) ? I.check : ""}</span>${esc(pr.name)}</button>`).join("")}</div>` : ""}</span>
      <span class="sp-seg"><button class="sp-fbtn${S.view === "sections" ? " sel" : ""}" data-a="view" data-v="sections" title="Group by category" aria-label="Group by category" aria-pressed="${S.view === "sections"}">${I.sections}</button><button class="sp-fbtn${S.view === "list" ? " sel" : ""}" data-a="view" data-v="list" title="Flat list" aria-label="Flat list" aria-pressed="${S.view === "list"}">${I.list}</button></span>
      <button class="sp-fbtn" data-a="settings" title="Preferences…" aria-label="Preferences">${I.gear}</button>`;
  }
  function renderBadge() {
    const n = visiblePorts().length;
    badge.textContent = S.badge === "count" ? String(n) : "";
    badge.className = "mb-badge " + S.badge;
  }
  function applyTheme() { panel.dataset.theme = resolvedTheme(); alertBox.dataset.theme = resolvedTheme(); settings.dataset.theme = resolvedTheme(); }
  function render() { renderList(); renderFoot(); applyTheme(); }

  let bannerT;
  function showBanner(msg, kind = "success") {
    S.banner = { msg, kind };
    banner.className = "sp-banner on " + kind;
    banner.innerHTML = `<span class="sp-bic">${kind === "success" ? I.okc : kind === "error" ? I.warnf : I.infoc}</span><span>${esc(msg)}</span>`;
    clearTimeout(bannerT); bannerT = setTimeout(() => banner.classList.remove("on"), 3200);
  }

  /* ---------- open / close ---------- */
  function openPanel(v = !S.open) {
    S.open = v;
    panel.hidden = !v; icon.classList.toggle("on", v); icon.setAttribute("aria-expanded", v);
    mac.classList.add("touched");
    if (v) {
      done("open"); render();
      if (!touch) setTimeout(() => search.focus(), 30);
    } else { S.pinMenu = false; }
  }
  icon.addEventListener("click", (e) => { e.stopPropagation(); openPanel(); });

  /* ---------- actions ---------- */
  const byPort = (n) => S.ports.find((p) => p.port === n);
  const copyText = async (t) => { try { await navigator.clipboard.writeText(t); } catch {} };

  function startTunnel(p) {
    const prov = activeProvider();
    if (prov === "ngrok" && !S.ngrokToken) {
      S.tunnels[p.port] = { status: "failed", reason: "auth" }; S.expanded.add(p.port); render(); return;
    }
    S.tunnels[p.port] = { status: "starting", auto: true }; render();
    setTimeout(() => {
      const t = S.tunnels[p.port]; if (!t || t.status !== "starting") return;
      t.status = "running";
      t.url = prov === "ngrok" ? `https://${Math.random().toString(16).slice(2, 10)}-${pick()}.ngrok-free.app` : `https://${pick()}-${pick()}-${pick()}-${Math.floor(10 + Math.random() * 89)}.trycloudflare.com`;
      render(); done("share");
      if (t.auto) showBanner(`Tunnel ready: ${t.url} copied to clipboard (sample link)`);
    }, reduce ? 300 : 1700);
  }

  function killPort(p) {
    S.ports = S.ports.filter((x) => x.pid !== p.pid);
    delete S.tunnels[p.port]; S.expanded.delete(p.port);
    if (browserPort === p.port) renderBrowser();
    S.lastScan = Date.now(); render();
    if (p.port === 3000) { done("free3000"); termAfterKill(p); }
  }

  function askKill(p) {
    S.alert = p;
    $("#alertMsg").textContent = `Stopping ${p.proc} (PID ${p.pid}) will close port ${p.port} and any other ports this process uses.`;
    alertBox.hidden = false; $("#alertStop").focus();
  }
  $("#alertCancel").addEventListener("click", () => { alertBox.hidden = true; S.alert = null; });
  $("#alertStop").addEventListener("click", () => { const p = S.alert; alertBox.hidden = true; S.alert = null; if (p) killPort(p); });

  panel.addEventListener("click", (e) => {
    e.stopPropagation();
    const b = e.target.closest("[data-a]"); if (!b) { if (S.pinMenu && !e.target.closest(".sp-menu")) { S.pinMenu = false; renderFoot(); } return; }
    const a = b.dataset.a; const row = b.closest(".sp-row"); const p = row && byPort(+row.dataset.port);
    if (a !== "pinmenu" && a !== "pin" && S.pinMenu) { S.pinMenu = false; renderFoot(); }
    switch (a) {
      case "expand": S.expanded.has(p.port) ? S.expanded.delete(p.port) : S.expanded.add(p.port); done("inspect"); renderList(); list.querySelector(`[data-port="${p.port}"] [data-a="expand"]`)?.focus(); break;
      case "section": { const col = S.search ? S.collapsedSearch : S.collapsed; col.has(b.dataset.id) ? col.delete(b.dataset.id) : col.add(b.dataset.id); renderList(); list.querySelector(`[data-id="${b.dataset.id}"]`)?.focus(); break; }
      case "open": openBrowser(p.port, `http://localhost:${p.port}`); break;
      case "copy": copyText(`localhost:${p.port}`); showBanner(`Copied localhost:${p.port}`); break;
      case "tunnel": {
        const t = S.tunnels[p.port];
        if (t?.status === "failed") { S.expanded.add(p.port); renderList(); }
        else if (t) { delete S.tunnels[p.port]; renderList(); }
        else startTunnel(p);
        break;
      }
      case "tstart": startTunnel(p); S.tunnels[p.port] && (S.tunnels[p.port].auto = false); break;
      case "tstop": delete S.tunnels[p.port]; renderList(); break;
      case "topen": openBrowser(p.port, S.tunnels[p.port].url); break;
      case "tcopy": showBanner("Copied to clipboard"); break;
      case "tshare": showBanner("Opens the macOS share sheet in the app", "info"); break;
      case "ngdash": showBanner("Opens dashboard.ngrok.com in your browser", "info"); break;
      case "kill": askKill(p); break;
      case "finder": showBanner(`Reveals ${p.cwd} in Finder`, "info"); break;
      case "lancopy": copyText(`http://192.168.1.24:${p.port}`); showBanner("Copied to clipboard"); break;
      case "clearsearch": search.value = ""; S.search = ""; clear.hidden = true; renderList(); search.focus(); break;
      case "refresh": S.lastScan = Date.now(); renderHead(); showBanner("Scanned just now", "info"); break;
      case "pinmenu": S.pinMenu = !S.pinMenu; renderFoot(); panel.querySelector(".sp-menu button")?.focus(); break;
      case "pin": { const id = b.dataset.id; S.pinned = S.pinned.includes(id) ? S.pinned.filter((x) => x !== id) : [...S.pinned, id]; S.pinMenu = false; done("pin"); render(); break; }
      case "view": S.view = b.dataset.v; render(); break;
      case "settings": openSettings(); break;
    }
  });
  panel.addEventListener("submit", (e) => {
    e.preventDefault();
    const f = e.target; const row = f.closest(".sp-row"); const p = byPort(+row.dataset.port);
    if (!f.querySelector("input").value.trim()) return;
    S.ngrokToken = true; delete S.tunnels[p.port]; startTunnel(p);
  });

  search.addEventListener("input", () => {
    S.search = search.value; clear.hidden = !S.search; S.collapsedSearch.clear(); renderList();
  });
  clear.addEventListener("click", (e) => { e.stopPropagation(); search.value = ""; S.search = ""; clear.hidden = true; renderList(); search.focus(); });

  /* ---------- keyboard ---------- */
  document.addEventListener("keydown", (e) => {
    const k = e.key.toLowerCase();
    if (e.ctrlKey && e.altKey && e.metaKey && k === "p") { e.preventDefault(); openPanel(); return; }
    if (!S.open) return;
    if (e.key === "Escape") {
      if (!alertBox.hidden) { alertBox.hidden = true; S.alert = null; return; }
      if (S.pinMenu) { S.pinMenu = false; renderFoot(); panel.querySelector('[data-a="pinmenu"]')?.focus(); return; }
      openPanel(false); icon.focus(); return;
    }
    if (S.pinMenu && ["ArrowDown", "ArrowUp", "Home", "End"].includes(e.key)) {
      const items = [...panel.querySelectorAll(".sp-menu button")]; if (!items.length) return;
      e.preventDefault();
      const i = items.indexOf(document.activeElement), n = items.length;
      const j = e.key === "Home" ? 0 : e.key === "End" ? n - 1 : e.key === "ArrowDown" ? (i + 1) % n : (i - 1 + n) % n;
      items[j].focus(); return;
    }
    if ((e.metaKey || e.ctrlKey) && !e.altKey) {
      if (k === "k") { e.preventDefault(); search.focus(); search.select(); }
      else if (k === "r") { e.preventDefault(); S.lastScan = Date.now(); renderHead(); }
      else if (k === ",") { e.preventDefault(); openSettings(); }
    }
  });
  mac.addEventListener("click", (e) => {
    if (S.open && !e.target.closest("#sp, #macAlert, .win, #mbSeaport")) openPanel(false);
  });

  /* ---------- live scan clock ---------- */
  setInterval(() => {
    const iv = { s1: 1000, s3: 3000, s10: 10000, manual: Infinity }[S.refresh];
    if (Date.now() - S.lastScan >= iv) S.lastScan = Date.now();
    if (S.open) renderHead();
    $("#mbClock").textContent = clock();
  }, 1000);
  function clock() {
    const d = new Date();
    return d.toLocaleDateString("en-US", { weekday: "short", month: "short", day: "numeric" }) + "  " + d.toLocaleTimeString("en-US", { hour: "numeric", minute: "2-digit" });
  }

  /* ---------- terminal ---------- */
  const PROMPT = `<span class="t-p">~/dev/storefront-v2</span> <span class="t-d">$</span> `;
  function termLine(html) { term.insertAdjacentHTML("beforeend", html + "\n"); term.scrollTop = term.scrollHeight; }
  function termInit() {
    term.innerHTML = "";
    termLine(`${PROMPT}npm run dev`);
    termLine(`\n<span class="t-dim">&gt; storefront-v2@0.4.0 dev\n&gt; next dev</span>\n`);
    termLine(`<span class="t-err"> ⨯ Failed to start server\nError: listen EADDRINUSE: address already in use :::3000</span>\n<span class="t-dim">    at Server.setupListenHandle [as _listen2] (node:net:1908:16)\n    at listenInCluster (node:net:1965:12)</span>\n`);
    term.insertAdjacentHTML("beforeend", `${PROMPT}<span class="t-cur"></span>`);
    $("#termHint").hidden = false; $("#termRun").hidden = true;
  }
  function termAfterKill() {
    $("#termHint").hidden = true;
    term.querySelector(".t-cur")?.remove();
    setTimeout(() => {
      termLine(`npm run dev`);
      setTimeout(() => {
        termLine(`\n  <b>▲ Next.js 15.1.0</b>\n  - Local:        http://localhost:3000\n\n <span class="t-ok">✓</span> Ready in 1.4s`);
        S.ports.push({ port: 3000, proc: "node", pid: 61377, cat: "dev", fw: "next.js", proj: "storefront-v2", cwd: "~/dev/storefront-v2", exe: node, files: 35, http: [200, 9], page: "storefront2" });
        S.termRunning = true; S.lastScan = Date.now(); render();
      }, reduce ? 100 : 900);
    }, reduce ? 50 : 500);
  }
  // when the v2 server is stopped from Seaport, the terminal gets its prompt back
  const _kill = killPort;
  killPort = function (p) {
    if (p.pid === 61377) {
      S.ports = S.ports.filter((x) => x.pid !== p.pid); delete S.tunnels[p.port]; S.expanded.delete(p.port); render();
      term.insertAdjacentHTML("beforeend", `\n<span class="t-dim">^C</span>\n${PROMPT}<span class="t-cur"></span>`); term.scrollTop = term.scrollHeight;
      $("#termRun").hidden = false; S.termRunning = false; return;
    }
    _kill(p);
  };
  $("#termRun").addEventListener("click", () => { $("#termRun").hidden = true; term.querySelector(".t-cur")?.remove(); termAfterKill(); });

  /* ---------- browser window ---------- */
  let browserPort = null;
  const PAGES = {
    storefront: (h) => `<div class="pg shop"><header><b>Storefront</b><nav>Shop · Journal · Cart (2)</nav></header><h1>Linen, salt and sea air.</h1><div class="grid"><i></i><i></i><i></i></div><small>${h}</small></div>`,
    storefront2: (h) => `<div class="pg shop v2"><header><b>Storefront <em>v2</em></b><nav>Shop · Journal · Cart (2)</nav></header><h1>The new storefront, finally on :3000.</h1><div class="grid"><i></i><i></i><i></i></div><small>${h}</small></div>`,
    docs: (h) => `<div class="pg docs"><aside><b>Docs</b><span>Getting started</span><span>Configuration</span><span>Deploying</span></aside><article><h1>Getting started</h1><p>Install the CLI, then run the dev server.</p><pre>npm create docs-site@latest</pre></article></div>`,
    dashboard: (h) => `<div class="pg dash"><header><b>Dashboard</b><span>Last 7 days</span></header><div class="bars">${[40, 62, 48, 80, 66, 92, 74].map((v) => `<i style="height:${v}%"></i>`).join("")}</div></div>`,
    api: (h) => `<div class="pg json"><pre>{\n  "status": "ok",\n  "service": "api",\n  "version": "2.4.1",\n  "db": "connected"\n}</pre></div>`,
    empty: (h) => `<div class="pg err"><h2>This page isn’t working</h2><p><b>${h}</b> didn’t send any data.</p><small>ERR_EMPTY_RESPONSE</small><p class="why">Databases speak their own protocol, not HTTP. Seaport’s Open button is for web servers.</p></div>`,
    forbidden: (h) => `<div class="pg err"><h2>Access to ${h} was denied</h2><small>HTTP ERROR 403</small><p class="why">That’s macOS AirPlay Receiver (ControlCenter). Turn it off in System Settings → General → AirDrop &amp; Handoff to free ports 5000 and 7000.</p></div>`,
    gone: (h) => `<div class="pg err"><h2>This site can’t be reached</h2><p><b>${h}</b> refused to connect.</p><small>ERR_CONNECTION_REFUSED</small></div>`,
  };
  function openBrowser(port, url) { browserPort = port; browser.dataset.url = url; renderBrowser(); browser.hidden = false; front(browser); }
  function renderBrowser() {
    if (browserPort == null) return;
    const p = byPort(browserPort); const url = browser.dataset.url;
    const host = url.replace(/^https?:\/\//, "");
    $("#brUrl").textContent = host;
    $("#brTab").textContent = p ? (p.page === "storefront" || p.page === "storefront2" ? "Storefront" : p.proj || p.proc) : "localhost";
    $("#brBody").innerHTML = (p ? PAGES[p.page] : PAGES.gone)(host);
  }

  /* ---------- settings window ---------- */
  function openSettings() { settings.hidden = false; front(settings); S.pinMenu = false; renderSettings(); }
  function renderSettings() {
    settings.querySelectorAll("[data-set]").forEach((el) => {
      const k = el.dataset.set;
      if (el.type === "checkbox") el.checked = !!S[k]; else el.value = S[k];
    });
  }
  settings.addEventListener("change", (e) => {
    const el = e.target.closest("[data-set]"); if (!el) return;
    const k = el.dataset.set; S[k] = el.type === "checkbox" ? el.checked : el.value;
    if (k === "theme" && resolvedTheme() === "dark") done("dark");
    if (k === "provider") Object.keys(S.tunnels).forEach((p) => { if (S.tunnels[p].status === "failed") delete S.tunnels[p]; });
    render();
  });
  settings.querySelectorAll("[data-pane]").forEach((b) => b.addEventListener("click", () => {
    settings.querySelectorAll("[data-pane]").forEach((x) => x.setAttribute("aria-selected", x === b));
    settings.querySelectorAll(".set-pane").forEach((x) => (x.hidden = x.id !== "pane-" + b.dataset.pane));
  }));
  matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => S.theme === "system" && applyTheme());

  /* ---------- windows: close, focus, drag ---------- */
  let z = 10;
  function front(w) { w.style.zIndex = ++z; }
  document.querySelectorAll(".win").forEach((w) => {
    w.addEventListener("pointerdown", () => front(w));
    w.querySelector("[data-close]")?.addEventListener("click", (e) => { e.stopPropagation(); w.hidden = true; if (w === browser) browserPort = null; });
    const bar = w.querySelector(".win-bar");
    bar.addEventListener("pointerdown", (e) => {
      if (e.target.closest("button, input") || matchMedia("(max-width: 860px)").matches) return;
      const desk = $("#desk").getBoundingClientRect(); const r = w.getBoundingClientRect();
      const ox = e.clientX - r.left, oy = e.clientY - r.top;
      bar.setPointerCapture(e.pointerId);
      const move = (ev) => {
        w.style.left = Math.min(desk.width - 80, Math.max(-r.width + 80, ev.clientX - desk.left - ox)) + "px";
        w.style.top = Math.min(desk.height - 40, Math.max(0, ev.clientY - desk.top - oy)) + "px";
      };
      bar.addEventListener("pointermove", move);
      bar.addEventListener("pointerup", () => bar.removeEventListener("pointermove", move), { once: true });
    });
  });

  /* ---------- reset ---------- */
  $("#simReset").addEventListener("click", () => {
    Object.assign(S, { ports: BASE(), tunnels: {}, expanded: new Set(), search: "", pinned: ["postgres"], view: "sections", ngrokToken: false, termRunning: false });
    search.value = ""; clear.hidden = true; browser.hidden = true; browserPort = null; alertBox.hidden = true;
    termInit(); render();
  });

  termInit(); render();
  $("#mbClock").textContent = clock();
})();
