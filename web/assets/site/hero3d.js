/* Seaport hero: a real-time sea with one buoy per listening port.
   Hover a buoy to see its process, click it to stop it (it sinks).
   Scrolling dives the camera through the surface. All models are built here in code. */
import * as THREE from "./vendor/three.seaport.min.js";

const stage = document.getElementById("stage");
const canvas = document.getElementById("sea");
const tip = document.getElementById("buoyTip");
const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;

function fail() { stage.classList.add("no-gl"); }

let renderer;
try {
  renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: "high-performance" });
} catch (e) { fail(); throw e; }

renderer.setPixelRatio(Math.min(devicePixelRatio, 1.75));
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 0.92;
renderer.outputColorSpace = THREE.SRGBColorSpace;

const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(40, 1, 0.05, 2000);

/* ---------- palette ---------- */
const C = (h) => new THREE.Color(h);
const SKY_TOP = C("#2a86c4"), SKY_HORIZON = C("#c4ebf0"), DEEP = C("#07506e"), SHALLOW = C("#14b3c6");
const UNDER_FOG = C("#1c86a2"), UNDER_TINT = C("#1b7f99");
const SUN = new THREE.Vector3(0.55, 0.2, -1).normalize();

/* ---------- waves: shared by the shader and the buoys ---------- */
const WAVES = [
  { d: [1, 0.25], A: 0.17, L: 10, Q: 0.55, s: 0.85 },
  { d: [-0.35, 1], A: 0.1, L: 6, Q: 0.5, s: 1.0 },
  { d: [0.7, -0.75], A: 0.06, L: 3.4, Q: 0.45, s: 0.95 },
  { d: [-0.9, -0.3], A: 0.03, L: 1.8, Q: 0.3, s: 1.15 },
].map((w) => { const l = Math.hypot(...w.d); return { ...w, d: [w.d[0] / l, w.d[1] / l], k: (2 * Math.PI) / w.L }; });

function waveHeight(x, z, t) {
  let y = 0;
  for (const w of WAVES) y += w.A * Math.sin(w.k * (w.d[0] * x + w.d[1] * z) - Math.sqrt(9.8 * w.k) * t * w.s);
  return y;
}

const glslWaves = WAVES.map((w) => `
  { vec2 d = vec2(${w.d[0].toFixed(4)}, ${w.d[1].toFixed(4)});
    float k = ${w.k.toFixed(4)}; float a = ${w.A.toFixed(4)} * fade; float q = ${w.Q.toFixed(3)};
    float f = k * dot(d, p.xz) - ${Math.sqrt(9.8 * w.k).toFixed(4)} * uTime * ${w.s.toFixed(3)};
    g.x += d.x * q * a * cos(f); g.z += d.y * q * a * cos(f); g.y += a * sin(f); h += a * sin(f);
    n.x -= d.x * k * a * cos(f); n.z -= d.y * k * a * cos(f); n.y -= q * k * a * sin(f); }`).join("");

const skyFn = `
  uniform vec3 uSkyTop; uniform vec3 uSkyHorizon; uniform vec3 uSun;
  vec3 sky(vec3 d) {
    float t = clamp(d.y, 0.0, 1.0);
    vec3 c = mix(uSkyHorizon, uSkyTop, pow(t, 0.32));
    float s = max(dot(d, uSun), 0.0);
    c += vec3(1.0, 0.93, 0.8) * (pow(s, 900.0) * 9.0 + pow(s, 24.0) * 0.35 + pow(s, 4.0) * 0.08);
    return c;
  }`;

const common = {
  uTime: { value: 0 },
  uSkyTop: { value: SKY_TOP }, uSkyHorizon: { value: SKY_HORIZON }, uSun: { value: SUN },
};

/* ---------- sky dome ---------- */
const sky = new THREE.Mesh(
  new THREE.SphereGeometry(900, 32, 16),
  new THREE.ShaderMaterial({
    side: THREE.BackSide, depthWrite: false, uniforms: common,
    vertexShader: `varying vec3 vDir; void main(){ vec4 w = modelMatrix * vec4(position,1.); vDir = w.xyz - cameraPosition; gl_Position = projectionMatrix * viewMatrix * w; }`,
    fragmentShader: `${skyFn} varying vec3 vDir; void main(){ gl_FragColor = vec4(sky(normalize(vDir)), 1.0);
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
    }`,
  })
);
scene.add(sky);

/* ---------- underwater dome: same tone mapping as the water, so there's no seam ---------- */
const deepDome = new THREE.Mesh(
  new THREE.SphereGeometry(800, 32, 16),
  new THREE.ShaderMaterial({
    side: THREE.BackSide, depthWrite: false, uniforms: { uFog: { value: UNDER_FOG } },
    vertexShader: `varying vec3 vDir; void main(){ vec4 w = modelMatrix * vec4(position,1.); vDir = w.xyz - cameraPosition; gl_Position = projectionMatrix * viewMatrix * w; }`,
    fragmentShader: `uniform vec3 uFog; varying vec3 vDir; void main(){ vec3 d = normalize(vDir);
      gl_FragColor = vec4(mix(uFog, uFog * 0.35, clamp(-d.y * 1.4, 0.0, 1.0)), 1.0);
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
    }`,
  })
);
deepDome.visible = false;
scene.add(deepDome);

/* ---------- water ---------- */
const waterGeo = new THREE.PlaneGeometry(420, 420, 420, 420);
waterGeo.rotateX(-Math.PI / 2);
const water = new THREE.Mesh(waterGeo, new THREE.ShaderMaterial({
  side: THREE.DoubleSide,
  uniforms: { ...common, uDeep: { value: DEEP }, uShallow: { value: SHALLOW }, uUnderFog: { value: UNDER_FOG }, uUnderTint: { value: UNDER_TINT } },
  vertexShader: `
    uniform float uTime; varying vec3 vWorld; varying vec3 vNormal; varying float vH;
    void main(){
      vec3 p = (modelMatrix * vec4(position, 1.0)).xyz;
      float fade = 1.0 - smoothstep(25.0, 110.0, distance(p.xz, cameraPosition.xz));
      vec3 g = p; vec3 n = vec3(0.0, 1.0, 0.0); float h = 0.0;
      ${glslWaves}
      vWorld = g; vNormal = n; vH = h;
      gl_Position = projectionMatrix * viewMatrix * vec4(g, 1.0);
    }`,
  fragmentShader: `
    ${skyFn}
    uniform float uTime; uniform vec3 uDeep; uniform vec3 uShallow; uniform vec3 uUnderFog; uniform vec3 uUnderTint;
    varying vec3 vWorld; varying vec3 vNormal; varying float vH;
    float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
    void main(){
      vec3 N = normalize(vNormal);
      vec3 toCam = cameraPosition - vWorld; float dist = length(toCam); vec3 V = toCam / dist;
      vec3 col;
      if (gl_FrontFacing) {
        float fres = 0.02 + 0.98 * pow(1.0 - max(dot(N, V), 0.0), 5.0);
        vec3 R = reflect(-V, N); R.y = abs(R.y);
        vec3 body = mix(uDeep, uShallow, clamp(0.38 + vH * 2.2, 0.0, 1.0));
        body += uShallow * 0.35 * pow(max(dot(-V, uSun) * 0.5 + 0.5, 0.0), 6.0) * clamp(vH * 4.0 + 0.4, 0.0, 1.0);
        col = mix(body, sky(R), fres);
        float glint = pow(max(dot(R, uSun), 0.0), 700.0) * 6.0;
        float sparkle = step(0.9975, hash(floor(vWorld.xz * 9.0) + floor(uTime * 3.0))) * pow(max(dot(R, uSun), 0.0), 30.0) * 3.0;
        col += vec3(1.0, 0.95, 0.85) * (glint + sparkle);
        col = mix(col, uSkyHorizon, 1.0 - exp(-dist * 0.0075));
      } else {
        N = -N; vec3 I = -V;
        float cosT = max(I.y, 0.0);
        float window = smoothstep(0.55, 0.8, cosT + (N.x + N.z) * 0.12);
        vec3 inside = mix(vec3(0.62, 0.9, 0.92), vec3(0.95, 1.0, 0.98), pow(max(dot(I, uSun), 0.0), 3.0));
        col = mix(uUnderTint * (0.75 + 0.5 * cosT), inside, window);
        col += vec3(1.0, 0.96, 0.85) * pow(max(dot(I, uSun), 0.0), 60.0) * 2.5 * window;
        col = mix(col, uUnderFog, 1.0 - exp(-dist * 0.045));
      }
      gl_FragColor = vec4(col, 1.0);
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
    }`,
}));
scene.add(water);

/* ---------- light ---------- */
const hemi = new THREE.HemisphereLight(0xeafaf7, 0x0b5a70, 1.6);
scene.add(hemi);
const sunLight = new THREE.DirectionalLight(0xfff1dc, 2.6);
sunLight.position.copy(SUN).multiplyScalar(50);
scene.add(sunLight);

/* ---------- buoys ---------- */
const PORTS = [
  { port: 3000, proc: "node", fw: "next.js", proj: "storefront", pid: 48211, kind: "dev", at: [-5.1, 2.6] },
  { port: 5173, proc: "node", fw: "vite", proj: "dashboard", pid: 48390, kind: "dev", at: [-2.6, 0.8] },
  { port: 5432, proc: "postgres", fw: "PostgreSQL", proj: "", pid: 812, kind: "db", at: [2.8, 1.4] },
  { port: 8000, proc: "python3.12", fw: "django", proj: "api", pid: 51042, kind: "dev", at: [5.0, 3] },
  { port: 6379, proc: "redis-server", fw: "Redis", proj: "", pid: 907, kind: "db", at: [-0.4, -3.2] },
  { port: 4321, proc: "node", fw: "astro", proj: "docs-site", pid: 52817, kind: "dev", at: [7.6, -4.5] },
];

function glowTexture() {
  const c = document.createElement("canvas"); c.width = c.height = 128;
  const g = c.getContext("2d"); const r = g.createRadialGradient(64, 64, 0, 64, 64, 64);
  r.addColorStop(0, "rgba(255,250,235,1)"); r.addColorStop(0.25, "rgba(255,236,200,.55)"); r.addColorStop(1, "rgba(255,230,190,0)");
  g.fillStyle = r; g.fillRect(0, 0, 128, 128);
  return new THREE.CanvasTexture(c);
}
const GLOW = glowTexture();

function plateTexture(p) {
  const c = document.createElement("canvas"); c.width = 512; c.height = 240;
  const g = c.getContext("2d");
  g.fillStyle = "#fbfdfc"; g.beginPath(); g.roundRect(6, 6, 500, 228, 34); g.fill();
  g.lineWidth = 6; g.strokeStyle = p.kind === "db" ? "#1d2328" : "#ff6a4d"; g.stroke();
  g.fillStyle = "#04263a"; g.textAlign = "center";
  g.font = '600 118px "Geist Mono", ui-monospace, Menlo, monospace'; g.fillText(String(p.port), 256, 138);
  g.font = '500 40px "Instrument Sans", system-ui, sans-serif'; g.fillStyle = "#3d6170"; g.fillText(p.fw, 256, 196);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; return t;
}

const bodyProfile = [[0, -0.6], [0.22, -0.57], [0.42, -0.44], [0.55, -0.18], [0.58, 0.04], [0.52, 0.2], [0.34, 0.31], [0.12, 0.36], [0, 0.37]]
  .map(([r, y]) => new THREE.Vector2(r, y));
const bodyGeo = new THREE.LatheGeometry(bodyProfile, 40);
const bandGeo = new THREE.CylinderGeometry(0.592, 0.592, 0.16, 40, 1, true);
const mastGeo = new THREE.CylinderGeometry(0.04, 0.06, 1.25, 12);
const capGeo = new THREE.ConeGeometry(0.17, 0.3, 4);
const lampGeo = new THREE.SphereGeometry(0.085, 16, 12);
const ringGeo = new THREE.TorusGeometry(0.2, 0.022, 8, 24);
const plateGeo = new THREE.PlaneGeometry(1.02, 0.48);

const buoys = [];
const hitTargets = [];

function makeBuoy(p) {
  const root = new THREE.Group();
  const tilt = new THREE.Group(); root.add(tilt);
  const isDb = p.kind === "db";
  const paint = new THREE.MeshStandardMaterial({ color: isDb ? 0xffc23d : 0xff6a4d, roughness: 0.42 });
  const body = new THREE.Mesh(bodyGeo, paint);
  const band = new THREE.Mesh(bandGeo, new THREE.MeshStandardMaterial({ color: isDb ? 0x1d2328 : 0xf7f4ee, roughness: 0.5, side: THREE.DoubleSide }));
  band.position.y = -0.02;
  const dark = new THREE.MeshStandardMaterial({ color: 0x23323a, roughness: 0.6 });
  const mast = new THREE.Mesh(mastGeo, dark); mast.position.y = 0.95;
  const ring = new THREE.Mesh(ringGeo, dark); ring.rotation.x = Math.PI / 2; ring.position.y = 1.42;
  const cap = new THREE.Mesh(capGeo, paint); cap.position.y = 1.7; cap.rotation.y = Math.PI / 4;
  const lampMat = new THREE.MeshBasicMaterial({ color: 0xfff4dc });
  const lamp = new THREE.Mesh(lampGeo, lampMat); lamp.position.y = 1.48;
  const halo = new THREE.Sprite(new THREE.SpriteMaterial({ map: GLOW, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, opacity: 0.8 }));
  halo.scale.setScalar(0.9); halo.position.y = 1.48;
  const plate = new THREE.Mesh(plateGeo, new THREE.MeshBasicMaterial({ map: plateTexture(p), side: THREE.DoubleSide, toneMapped: false, transparent: true }));
  plate.position.set(0, 0.86, 0.08);
  const plateHolder = new THREE.Group(); plateHolder.add(plate);
  // anchor chain, seen from below
  const curve = new THREE.CatmullRomCurve3([new THREE.Vector3(0, -0.55, 0), new THREE.Vector3(0.25, -4, 0.2), new THREE.Vector3(0.7, -9, 0.1), new THREE.Vector3(1.1, -18, -0.4)]);
  const chain = new THREE.Mesh(new THREE.TubeGeometry(curve, 40, 0.028, 6), dark);
  tilt.add(body, band, mast, ring, cap, lamp, halo, plateHolder, chain);
  root.position.set(p.at[0], 0, p.at[1]);
  root.userData = { p, tilt, plate: plateHolder, lampMat, halo, sink: 0, sinking: false, phase: Math.random() * 6, hover: 0 };
  [body, band, mast, cap, plate].forEach((m) => { m.userData.buoy = root; hitTargets.push(m); });
  scene.add(root);
  buoys.push(root);
}

/* ---------- underwater: light shafts and marine snow ---------- */
const shafts = new THREE.Group();
const shaftMat = new THREE.ShaderMaterial({
  transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  uniforms: { uTime: common.uTime, uO: { value: 0 } },
  vertexShader: `varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.); }`,
  fragmentShader: `varying vec2 vUv; uniform float uTime; uniform float uO;
    void main(){ float edge = smoothstep(0.0, 0.5, vUv.x) * smoothstep(1.0, 0.5, vUv.x);
      float fall = pow(vUv.y, 1.6); float flick = 0.75 + 0.25 * sin(uTime * 0.7 + vUv.x * 6.0);
      gl_FragColor = vec4(vec3(0.75, 1.0, 0.96), edge * fall * flick * 0.18 * uO); }`,
});
for (let i = 0; i < 9; i++) {
  const m = new THREE.Mesh(new THREE.PlaneGeometry(0.8 + Math.random() * 1.6, 16), shaftMat);
  m.position.set(-8 + i * 2.2 + Math.random(), -8, -4 + Math.random() * 6);
  m.rotation.z = 0.22 + Math.random() * 0.06; m.rotation.y = Math.random() * 0.6;
  shafts.add(m);
}
scene.add(shafts);

const snowGeo = new THREE.BufferGeometry();
const N = 700, pos = new Float32Array(N * 3);
for (let i = 0; i < N; i++) { pos[i * 3] = (Math.random() - 0.5) * 24; pos[i * 3 + 1] = -Math.random() * 14 - 0.4; pos[i * 3 + 2] = (Math.random() - 0.5) * 20 - 1; }
snowGeo.setAttribute("position", new THREE.BufferAttribute(pos, 3));
const snow = new THREE.Points(snowGeo, new THREE.PointsMaterial({ size: 0.035, color: 0xd9fff8, transparent: true, opacity: 0, depthWrite: false, blending: THREE.AdditiveBlending }));
scene.add(snow);

/* ---------- camera path, driven by scroll ---------- */
const KEYS = [
  { p: 0.0, pos: [0, 3.0, 13], look: [0, 3.7, 0] },
  { p: 0.42, pos: [0, 1.4, 10.5], look: [0, 0.6, -2] },
  { p: 0.56, pos: [0, -0.9, 7.8], look: [0, -0.2, -2] },
  { p: 1.0, pos: [0, -4.6, 6.8], look: [0.4, 0.9, -3] },
];
const ease = (t) => t * t * (3 - 2 * t);
const v1 = new THREE.Vector3(), v2 = new THREE.Vector3(), look = new THREE.Vector3();
function cameraAt(p) {
  let i = 0; while (i < KEYS.length - 2 && p > KEYS[i + 1].p) i++;
  const a = KEYS[i], b = KEYS[i + 1]; const t = ease(Math.min(1, Math.max(0, (p - a.p) / (b.p - a.p))));
  camera.position.copy(v1.fromArray(a.pos).lerp(v2.fromArray(b.pos), t));
  look.copy(v1.fromArray(a.look).lerp(v2.fromArray(b.look), t));
}

/* ---------- interaction ---------- */
const ray = new THREE.Raycaster(); const mouse = new THREE.Vector2(); let pointer = null; let hovered = null;
const parallax = { x: 0, y: 0, tx: 0, ty: 0 };

canvas.addEventListener("pointermove", (e) => {
  const r = canvas.getBoundingClientRect();
  mouse.set(((e.clientX - r.left) / r.width) * 2 - 1, -((e.clientY - r.top) / r.height) * 2 + 1);
  pointer = { x: e.clientX - r.left, y: e.clientY - r.top };
  parallax.tx = mouse.x; parallax.ty = mouse.y;
});
canvas.addEventListener("pointerleave", () => { pointer = null; parallax.tx = parallax.ty = 0; });
canvas.addEventListener("click", () => { if (hovered) stop(hovered); });

function stop(b) {
  const u = b.userData; if (u.sinking) return;
  u.sinking = true;
  window.seaportToast?.(`Stopped ${u.p.proc} (PID ${u.p.pid}). Port ${u.p.port} is free.`);
  setTimeout(() => { u.sinking = false; window.seaportToast?.(`${u.p.fw} is back on ${u.p.port}.`); }, 9000);
}

// keyboard access: the buoy list mirrors the scene for screen readers and keyboards
document.querySelectorAll("[data-buoy]").forEach((btn) => {
  btn.addEventListener("click", () => { const b = buoys.find((x) => x.userData.p.port === +btn.dataset.buoy); if (b) stop(b); });
});

/* ---------- loop ---------- */
let progress = 0, visible = true, last = performance.now(), time = 12;
const copy1 = document.getElementById("copySurface"), copy2 = document.getElementById("copyUnder"), hint = document.getElementById("diveHint");

function readScroll() {
  const r = stage.parentElement.getBoundingClientRect();
  const span = r.height - innerHeight;
  progress = span > 0 ? Math.min(1, Math.max(0, -r.top / span)) : 0;
  const o1 = 1 - ease(Math.min(1, Math.max(0, (progress - 0.1) / 0.2)));
  copy1.style.opacity = o1; copy1.style.transform = `translateY(${(1 - o1) * -40}px)`;
  copy1.style.visibility = o1 < 0.02 ? "hidden" : "visible";
  const o2 = ease(Math.min(1, Math.max(0, (progress - 0.66) / 0.2)));
  copy2.style.opacity = o2; copy2.style.transform = `translateY(${(1 - o2) * 30}px)`;
  copy2.style.visibility = o2 < 0.02 ? "hidden" : "visible";
  hint.style.opacity = 1 - Math.min(1, progress * 8);
  stage.dataset.under = progress > 0.5 ? "1" : "0";
}

function resize() {
  const w = stage.clientWidth, h = stage.clientHeight;
  renderer.setSize(w, h, false); camera.aspect = w / h;
  camera.fov = w < 700 ? 58 : 40; camera.updateProjectionMatrix();
}

function frame(now) {
  requestAnimationFrame(frame);
  if (!visible) { last = now; return; }
  const dt = Math.min(0.05, (now - last) / 1000); last = now;
  if (!reduce) time += dt;
  common.uTime.value = time;

  parallax.x += (parallax.tx - parallax.x) * 0.04; parallax.y += (parallax.ty - parallax.y) * 0.04;
  cameraAt(progress);
  camera.position.x += parallax.x * 0.5; camera.position.y += parallax.y * 0.15;
  if (!reduce) camera.position.y += Math.sin(time * 0.6) * 0.04;
  camera.lookAt(look);

  const under = camera.position.y < waveHeight(camera.position.x, camera.position.z, time);
  sky.visible = !under; deepDome.visible = under;
  deepDome.position.copy(camera.position);
  scene.fog = under ? fogUnder : fogAbove;
  const uo = Math.min(1, Math.max(0, (progress - 0.5) / 0.25));
  shaftMat.uniforms.uO.value = uo; snow.material.opacity = uo * 0.7;
  if (!reduce) { const a = snow.geometry.attributes.position; for (let i = 0; i < N; i++) { a.array[i * 3 + 1] += Math.sin(time + i) * 0.0008 - 0.0012; if (a.array[i * 3 + 1] < -15) a.array[i * 3 + 1] = -0.5; } a.needsUpdate = true; }

  // hover only above water
  hovered = null;
  if (pointer && progress < 0.3) {
    ray.setFromCamera(mouse, camera);
    const hit = ray.intersectObjects(hitTargets, false)[0];
    if (hit && !hit.object.userData.buoy.userData.sinking) hovered = hit.object.userData.buoy;
  }
  canvas.style.cursor = hovered ? "pointer" : "";

  for (const b of buoys) {
    const u = b.userData;
    u.sink += ((u.sinking ? 1 : 0) - u.sink) * (u.sinking ? 0.018 : 0.03);
    u.hover += ((b === hovered ? 1 : 0) - u.hover) * 0.15;
    const x = b.position.x, z = b.position.z;
    const y = waveHeight(x, z, time);
    const dx = (waveHeight(x + 0.4, z, time) - waveHeight(x - 0.4, z, time)) / 0.8;
    const dz = (waveHeight(x, z + 0.4, time) - waveHeight(x, z - 0.4, time)) / 0.8;
    b.position.y = y - 0.08 - u.sink * 3.4 + u.hover * 0.12;
    u.tilt.rotation.set(Math.atan(dz) * 0.9 + u.sink * 0.5, 0, -Math.atan(dx) * 0.9 + u.sink * 0.3);
    u.plate.rotation.y = Math.atan2(camera.position.x - x, camera.position.z - z) - u.tilt.rotation.y;
    const blink = reduce ? 1 : (Math.sin(time * 2.2 + u.phase) > 0.2 ? 1 : 0.25);
    const on = (1 - u.sink) * Math.max(blink, u.hover);
    u.lampMat.color.setScalar(0.4 + on * 0.6); u.halo.material.opacity = on * 0.9; u.halo.scale.setScalar(0.8 + u.hover * 0.5);
  }

  if (hovered && pointer) {
    const p = hovered.userData.p;
    tip.innerHTML = `<b>${p.port}</b> <span>${p.proc}${p.fw ? " · " + p.fw : ""}${p.proj ? " · " + p.proj : ""} · PID ${p.pid}</span><em>Click to stop</em>`;
    tip.style.transform = `translate(${pointer.x + 18}px, ${pointer.y - 14}px)`;
    tip.classList.add("on");
  } else tip.classList.remove("on");

  renderer.render(scene, camera);
}

const fogAbove = new THREE.FogExp2(SKY_HORIZON, 0.008);
const fogUnder = new THREE.FogExp2(UNDER_FOG, 0.075);

/* ---------- start ---------- */
(async () => {
  try { await Promise.race([Promise.all([document.fonts.load('600 118px "Geist Mono"'), document.fonts.load('500 40px "Instrument Sans"')]), new Promise((r) => setTimeout(r, 1500))]); } catch {}
  PORTS.forEach(makeBuoy);
  resize(); readScroll();
  addEventListener("resize", () => { resize(); readScroll(); });
  addEventListener("scroll", readScroll, { passive: true });
  new IntersectionObserver(([e]) => { visible = e.isIntersecting; }).observe(stage);
  document.addEventListener("visibilitychange", () => { visible = !document.hidden; });
  requestAnimationFrame(frame);
  stage.classList.add("gl-ready");
})();
