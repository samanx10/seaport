/* Bioluminescent jellyfish for the midnight zone. Drawn procedurally on a canvas. */
(() => {
  const cv = document.getElementById("jelly");
  if (!cv) return;
  const g = cv.getContext("2d");
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  let W = 0, H = 0, dpr = 1, on = false, t = 0;

  const jellies = [
    { x: 0.12, y: 0.62, s: 1.0, hue: 178, ph: 0 },
    { x: 0.86, y: 0.3, s: 0.75, hue: 268, ph: 2.1 },
    { x: 0.7, y: 0.86, s: 0.55, hue: 190, ph: 4.2 },
    { x: 0.32, y: 0.16, s: 0.42, hue: 300, ph: 1.3 },
  ].map((j) => ({ ...j, vy: 0, tail: Array.from({ length: 9 }, () => Math.random() * 6) }));

  function size() {
    dpr = Math.min(devicePixelRatio, 2);
    W = cv.clientWidth; H = cv.clientHeight;
    cv.width = W * dpr; cv.height = H * dpr;
    g.setTransform(dpr, 0, 0, dpr, 0, 0);
  }

  function draw(j) {
    const R = 70 * j.s * Math.min(1.25, Math.max(0.7, W / 1200));
    const pulse = Math.sin(t * 1.5 + j.ph);
    const wR = R * (1 + pulse * 0.1), hR = R * (0.78 - pulse * 0.08);
    const x = j.x * W, y = j.y * H;
    const col = (a, l = 70) => `hsla(${j.hue}, 95%, ${l}%, ${a})`;

    g.save();
    g.globalCompositeOperation = "lighter";

    // tentacles
    g.lineCap = "round";
    for (let i = 0; i < j.tail.length; i++) {
      const u = (i / (j.tail.length - 1) - 0.5) * 1.7;
      const sx = x + u * wR * 0.9, sy = y + 2;
      const len = R * (2.6 + (i % 3) * 0.5);
      g.beginPath(); g.moveTo(sx, sy);
      for (let k = 1; k <= 14; k++) {
        const f = k / 14;
        const sway = Math.sin(t * 1.3 - f * 4 + j.tail[i] + j.ph) * R * 0.22 * f;
        g.lineTo(sx + sway + u * f * R * 0.3, sy + f * len);
      }
      g.strokeStyle = col(0.22 - (i % 2) * 0.06); g.lineWidth = 1.2; g.stroke();
    }
    // oral arms
    for (let i = -1; i <= 1; i++) {
      g.beginPath(); g.moveTo(x + i * R * 0.15, y);
      for (let k = 1; k <= 12; k++) {
        const f = k / 12;
        g.lineTo(x + i * R * 0.15 + Math.sin(t * 1.1 - f * 5 + i + j.ph) * R * 0.16 * f, y + f * R * 1.5);
      }
      g.strokeStyle = col(0.3, 78); g.lineWidth = 3.5 * j.s; g.stroke();
    }
    // bell
    const grd = g.createRadialGradient(x, y - hR * 0.5, R * 0.05, x, y - hR * 0.3, wR * 1.1);
    grd.addColorStop(0, col(0.55, 85)); grd.addColorStop(0.5, col(0.22)); grd.addColorStop(1, col(0));
    g.beginPath();
    g.moveTo(x - wR, y);
    g.bezierCurveTo(x - wR, y - hR * 1.35, x + wR, y - hR * 1.35, x + wR, y);
    for (let k = 6; k >= 0; k--) { const px = x - wR + (k / 6) * 2 * wR; g.quadraticCurveTo(px + wR / 6, y + 7 * j.s, px, y); }
    g.fillStyle = grd; g.shadowColor = col(0.9); g.shadowBlur = 30 * j.s; g.fill();
    g.shadowBlur = 0; g.strokeStyle = col(0.45, 80); g.lineWidth = 1.2; g.stroke();
    // inner gonads glow
    g.beginPath(); g.ellipse(x, y - hR * 0.45, wR * 0.38, hR * 0.28, 0, 0, Math.PI * 2);
    g.strokeStyle = col(0.35, 88); g.lineWidth = 2; g.stroke();
    g.restore();

    // drift: rise on the pulse, sink slowly otherwise
    if (!reduce) {
      j.vy += (pulse > 0.6 ? -0.06 : 0.012) * j.s;
      j.vy *= 0.95; j.y += j.vy / H * 2;
      j.x += Math.sin(t * 0.2 + j.ph) * 0.00012;
      if (j.y < -0.15) j.y = 1.15;
    }
  }

  function frame() {
    requestAnimationFrame(frame);
    if (!on) return;
    if (!reduce) t += 1 / 60;
    g.clearRect(0, 0, W, H);
    jellies.forEach(draw);
  }

  size();
  addEventListener("resize", size);
  new IntersectionObserver(([e]) => { on = e.isIntersecting; }).observe(cv);
  requestAnimationFrame(frame);
})();
