// The harbour town: greyscale drawing code for the hero scene. Coordinates are dither pixels,
// measured from the middle of the turtle at the waterline.
type Context = CanvasRenderingContext2D;
type Roof = "flat" | "gable" | "hip";

export type Home = {
  port: number;
  owner: string;
  x: number;
  width: number;
  height: number;
  roof: Roof;
};

export const homes: readonly Home[] = [
  { port: 6379, owner: "redis-server", x: -128, width: 26, height: 24, roof: "flat" },
  { port: 5173, owner: "node, in dashboard", x: -91, width: 32, height: 36, roof: "gable" },
  { port: 3000, owner: "node, in storefront", x: -50, width: 38, height: 50, roof: "gable" },
  { port: 4321, owner: "node, in docs-site", x: -6, width: 32, height: 38, roof: "hip" },
  { port: 8000, owner: "python3.12, in api", x: 76, width: 34, height: 40, roof: "gable" },
  { port: 5432, owner: "postgres", x: 116, width: 30, height: 28, roof: "flat" },
];

const ACCENT = "#f00";
const grey = (value: number) => `rgb(${value},${value},${value})`;
const shellTop = (x: number) => 12 - 66 * Math.sqrt(Math.max(0, 1 - (x / 172) ** 2));

export const bob = (time: number) => Math.sin(time * 0.8) * 2;
export const signTop = (home: Home) => shellTop(home.x) + 7 - home.height - (home.roof === "flat" ? 8 : 21);

type Stop = readonly [offset: number, value: number];

function shade(gradient: CanvasGradient, stops: readonly Stop[]) {
  for (const [offset, value] of stops) gradient.addColorStop(offset, grey(value));
  return gradient;
}

function dot(c: Context, x: number, y: number, radius: number, fill: string) {
  c.fillStyle = fill;
  c.beginPath();
  c.arc(x, y, radius, 0, Math.PI * 2);
  c.fill();
}

function polygon(c: Context, points: readonly (readonly [number, number])[]) {
  c.beginPath();
  points.forEach(([x, y], i) => (i ? c.lineTo(x, y) : c.moveTo(x, y)));
  c.fill();
}

function drawHome(c: Context, home: Home, lit: boolean) {
  const { x, width, height, roof } = home;
  const base = shellTop(x) + 7;
  const left = x - width / 2;
  const top = base - height;

  c.fillStyle = shade(c.createLinearGradient(left, 0, left + width, 0), [[0, 225], [0.55, 170], [1, 70]]);
  c.fillRect(left, top, width, height);

  c.fillStyle = grey(18);
  if (roof === "flat") {
    c.fillRect(left - 2, top - 4, width + 4, 5);
  } else {
    const ridge = roof === "hip" ? 7 : 0;
    polygon(c, [[left - 4, top + 1], [x - ridge, top - 16], [x + ridge, top - 16], [left + width + 4, top + 1]]);
  }
  if (roof === "gable") c.fillRect(x + 7, top - 18, 4, 12);

  const columns = width > 30 ? 3 : 2;
  const rows = Math.max(1, Math.floor((height - 13) / 11));
  for (let row = 0; row < rows; row++) {
    for (let column = 0; column < columns; column++) {
      const windowX = Math.round(left + (width / columns) * (column + 0.5) - 3);
      const windowY = Math.round(top + 5 + row * 11);
      c.fillStyle = grey(10);
      c.fillRect(windowX - 1, windowY - 1, 7, 8);
      if (lit) {
        c.fillStyle = ACCENT;
        c.fillRect(windowX, windowY, 5, 6);
      }
    }
  }
  c.fillStyle = grey(5);
  c.fillRect(x - 2, base - 8, 5, 8);
}

function drawLighthouse(c: Context, time: number) {
  const x = 36;
  const base = shellTop(x) + 6;
  const top = base - 84;
  const sweep = Math.sin(time * 0.5) * 0.12;

  for (const side of [-1, 1]) {
    const end = x + side * 250;
    const drift = side * sweep * 180;
    c.fillStyle = shade(c.createLinearGradient(x, 0, end, 0), [[0, 175], [1, 255]]);
    polygon(c, [[x, top - 7], [end, top - 38 + drift], [end, top + 12 + drift]]);
  }

  c.fillStyle = shade(c.createLinearGradient(x - 10, 0, x + 10, 0), [[0, 250], [0.5, 190], [1, 60]]);
  polygon(c, [[x - 7, top], [x + 7, top], [x + 12, base], [x - 12, base]]);
  c.fillStyle = grey(25);
  for (const position of [0.18, 0.5, 0.82]) {
    const radius = 7 + 5 * position;
    c.fillRect(x - radius, top + 84 * position, radius * 2, 9);
  }
  c.fillStyle = grey(0);
  c.fillRect(x - 10, top - 2, 20, 3);
  c.fillRect(x - 7, top - 13, 14, 12);
  polygon(c, [[x - 9, top - 13], [x, top - 22], [x + 9, top - 13]]);
  c.fillStyle = ACCENT;
  c.fillRect(x - 4, top - 11, 8, 8);
}

type Flipper = { from: [number, number]; out: [number, number]; tip: [number, number]; back: [number, number]; to: [number, number] };

function drawFlipper(c: Context, { from, out, tip, back, to }: Flipper, dark: number, light: number) {
  c.fillStyle = shade(c.createLinearGradient(...from, ...tip), [[0, dark], [1, light]]);
  c.beginPath();
  c.moveTo(...from);
  c.quadraticCurveTo(...out, ...tip);
  c.quadraticCurveTo(...back, ...to);
  c.fill();
}

function drawHead(c: Context, time: number) {
  c.fillStyle = shade(c.createLinearGradient(0, -52, 0, 20), [[0, 225], [0.5, 140], [1, 40]]);
  c.beginPath();
  c.moveTo(140, 14);
  c.quadraticCurveTo(172, 8, 178, -20);
  c.quadraticCurveTo(184, -46, 212, -44);
  c.quadraticCurveTo(240, -40, 241, -22);
  c.quadraticCurveTo(240, -10, 222, -8);
  c.quadraticCurveTo(204, -4, 200, 24);
  c.lineTo(140, 26);
  c.fill();

  const spots = [[193, -32, 3.5], [200, -38, 3], [190, -22, 3], [184, -6, 3.5], [190, 4, 3], [176, 2, 3], [199, -24, 2.5]];
  for (const [x, y, radius] of spots) dot(c, x, y, radius, grey(60));

  dot(c, 217, -29, 6, grey(255));
  const blinking = time % 5 > 4.8;
  if (blinking) {
    c.fillStyle = grey(0);
    c.fillRect(212, -30, 11, 2);
  } else {
    dot(c, 218.5, -29, 4, grey(0));
    c.fillStyle = grey(255);
    c.fillRect(219, -32, 2, 2);
  }
  c.strokeStyle = grey(0);
  c.lineWidth = 1.6;
  c.beginPath();
  c.moveTo(239, -19);
  c.quadraticCurveTo(226, -13, 218, -18);
  c.stroke();
}

function drawShell(c: Context) {
  c.fillStyle = shade(c.createRadialGradient(-50, -50, 10, 0, 10, 185), [[0, 190], [0.5, 115], [1, 20]]);
  c.beginPath();
  c.ellipse(0, 12, 172, 66, 0, Math.PI, 0);
  c.lineTo(178, 18);
  c.quadraticCurveTo(0, 44, -178, 18);
  c.fill();

  c.save();
  c.clip();
  c.strokeStyle = grey(20);
  c.lineWidth = 2;
  c.beginPath();
  c.ellipse(0, 20, 160, 44, 0, Math.PI, 0);
  c.stroke();
  for (let i = -3; i <= 3; i++) {
    c.beginPath();
    c.moveTo(i * 42, -26 + Math.abs(i) * 6);
    c.lineTo(i * 54, 22);
    c.stroke();
  }
  c.restore();

  c.strokeStyle = grey(0);
  c.lineWidth = 2.5;
  c.beginPath();
  c.ellipse(0, 12, 172, 66, 0, Math.PI, 0);
  c.stroke();
}

function drawTurtle(c: Context, time: number) {
  const flap = Math.sin(time * 1.1) * 8;
  drawFlipper(c, { from: [-120, 8], out: [-165, 14], tip: [-205, 32 + flap / 2], back: [-150, 42], to: [-96, 20] }, 70, 160);
  drawHead(c, time);
  drawShell(c);
  drawFlipper(c, { from: [84, 18], out: [112, 66 + flap], tip: [176, 60 + flap * 1.6], back: [150, 30], to: [136, 12] }, 60, 190);
}

function drawCloud(c: Context, x: number, y: number, size: number) {
  c.fillStyle = shade(c.createLinearGradient(0, y - 14 * size, 0, y + 8 * size), [[0, 238], [1, 196]]);
  c.beginPath();
  for (const [dx, dy, radius] of [[-24, 0, 9], [-8, -6, 14], [10, -3, 11], [26, 1, 8]]) {
    c.moveTo(x + (dx + radius) * size, y + dy * size);
    c.arc(x + dx * size, y + dy * size, radius * size, 0, Math.PI * 2);
  }
  c.fill();
}

function drawSea(c: Context, time: number, width: number, height: number, waterline: number) {
  const depth = c.createLinearGradient(0, waterline, 0, height);
  depth.addColorStop(0, "rgba(40,40,40,.42)");
  depth.addColorStop(0.5, "rgba(10,10,10,.82)");
  depth.addColorStop(0.86, "rgba(0,0,0,1)");
  c.fillStyle = depth;
  c.beginPath();
  c.moveTo(0, height);
  for (let x = 0; x <= width + 3; x += 3) {
    c.lineTo(x, waterline + Math.sin(x * 0.045 + time * 1.1) * 2.2 + Math.sin(x * 0.017 - time * 0.7) * 2.4);
  }
  c.lineTo(width, height);
  c.fill();

  for (let row = 0; row < 4; row++) {
    const y = waterline + 7 + row * row * 2.2 + row * 6;
    c.fillStyle = grey(255 - row * 28);
    for (let i = 0; i < width / 46; i++) {
      const x = ((i * 46 + ((i * 37 + row * 53) % 31) + time * (5 + row * 2)) % (width + 40)) - 20;
      c.fillRect(x, y + Math.sin(x * 0.05 + time) * 1.5, 12 + ((i * 13 + row * 7) % 16), 1.5);
    }
  }
}

export type Layout = { scale: number; size: number; waterline: number; height: number };

export const WIDE: Layout = { scale: 2, size: 1, waterline: 148, height: 220 };

export function layoutFor(cssWidth: number): Layout {
  if (cssWidth >= 820) return WIDE;
  const size = Math.min(1.1, cssWidth / 470);
  return { scale: 1, size, waterline: 172 * size, height: 172 * size + 76 };
}

export function drawHarbour(
  c: Context,
  time: number,
  width: number,
  height: number,
  { size, waterline }: Layout,
  isLit: (port: number) => boolean,
) {
  drawCloud(c, ((width * 0.14 + time * 2) % (width + 90)) - 40, 42, 1.2);
  drawCloud(c, ((width * 0.86 + time * 1.4) % (width + 90)) - 40, 26, 1);
  c.save();
  c.translate(width / 2, waterline + bob(time));
  c.scale(size, size);
  drawLighthouse(c, time);
  drawTurtle(c, time);
  for (const home of homes) drawHome(c, home, isLit(home.port));
  c.restore();
  drawSea(c, time, width, height, waterline);
}
