/* Seaport site: toast, depth gauge, header ink, bubbles, copy buttons. */
(() => {
  const $ = (s, r = document) => r.querySelector(s);
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;

  const toast = $("#toast");
  let toastT;
  window.seaportToast = (msg) => {
    toast.textContent = msg;
    toast.classList.add("show");
    clearTimeout(toastT);
    toastT = setTimeout(() => toast.classList.remove("show"), 2600);
  };

  /* depth gauge (reads in port numbers) + header ink */
  const sections = [...document.querySelectorAll("main > section[data-depth]")];
  const header = $(".site-header"), stage = $("#stage");
  const num = $("#gaugeNum"), zone = $("#gaugeZone"), fill = $("#gaugeFill"), bubbles = $("#bubbles");
  const sectionAt = (y) => { let i = 0; sections.forEach((s, k) => { if (s.offsetTop <= y) i = k; }); return i; };
  const iana = (p) => (p < 1024 ? "well-known" : p < 49152 ? "registered" : "dynamic");

  let ticking = false;
  function onScroll() {
    ticking = false;
    const y = scrollY, mid = y + innerHeight / 2;
    const i = sectionAt(mid), s = sections[i], next = sections[i + 1];
    const a = +s.dataset.depth, b = next ? +next.dataset.depth : a;
    const span = next ? next.offsetTop - s.offsetTop : s.offsetHeight;
    const t = Math.min(1, Math.max(0, (mid - s.offsetTop) / span));
    const atBottom = y + innerHeight >= document.documentElement.scrollHeight - 4;
    const port = atBottom ? 65535 : Math.round(a + (b - a) * t);
    num.textContent = ":" + port;
    zone.textContent = s.dataset.zone;
    zone.title = iana(port) + " ports";
    const total = document.documentElement.scrollHeight - innerHeight;
    fill.style.height = (total > 0 ? (y / total) * 100 : 0) + "%";

    const top = sections[sectionAt(y + 40)];
    const light = top.classList.contains("dive") ? stage.dataset.under === "1" : top.dataset.ink === "light";
    document.body.dataset.ink = light ? "light" : "dark";
    header.classList.toggle("scrolled", y > 30);
    bubbles.classList.toggle("on", light);
  }
  addEventListener("scroll", () => { if (!ticking) { ticking = true; requestAnimationFrame(onScroll); } }, { passive: true });
  addEventListener("resize", onScroll);
  onScroll();

  $("#surface").addEventListener("click", () => scrollTo({ top: 0, behavior: reduce ? "auto" : "smooth" }));

  if (!reduce) {
    for (let k = 0; k < 16; k++) {
      const b = document.createElement("i");
      const size = 4 + Math.random() * 12;
      b.style.cssText = `left:${Math.random() * 100}%;width:${size}px;height:${size}px;animation-duration:${14 + Math.random() * 18}s;animation-delay:${-Math.random() * 30}s;--sway:${(Math.random() - 0.5) * 80}px`;
      bubbles.appendChild(b);
    }
  }

  document.querySelectorAll("[data-copy]").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const el = document.getElementById(btn.dataset.copy);
      try { await navigator.clipboard.writeText(el.textContent); window.seaportToast("Copied to your clipboard"); }
      catch {
        const r = document.createRange(); r.selectNodeContents(el);
        const sel = getSelection(); sel.removeAllRanges(); sel.addRange(r);
        window.seaportToast("Selected. Press ⌘C to copy");
      }
    });
  });
})();
