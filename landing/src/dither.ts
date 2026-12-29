type Draw = (ctx: CanvasRenderingContext2D, time: number, width: number, height: number) => void;
type Frame = { width: number; height: number; scale: number };
type Options = { ink: string; accent: string; frame: (cssWidth: number) => Frame; draw: Draw };

const FRAME_MS = 1000 / 12;

function bayer(size: number): number[][] {
  if (size === 1) return [[0]];
  const half = size / 2;
  const base = bayer(half);
  return Array.from({ length: size }, (_, y) =>
    Array.from({ length: size }, (_, x) => {
      const offset = y < half ? (x < half ? 0 : 2) : x < half ? 3 : 1;
      return 4 * base[y % half][x % half] + offset;
    }));
}

const THRESHOLDS = bayer(8).map((row) => row.map((value) => ((value + 0.5) / 64) * 255));

const toRgb = (hex: string) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));

/**
 * Draws greyscale art as a one-colour ordered dither. Dark areas become ink, light areas stay transparent.
 * Pure red marks pixels that should be solid accent colour.
 */
export function startDither(canvas: HTMLCanvasElement, { ink, accent, frame, draw }: Options) {
  const output = canvas.getContext("2d");
  const buffer = document.createElement("canvas");
  const context = buffer.getContext("2d", { willReadFrequently: true });
  const host = canvas.parentElement;
  if (!output || !context || !host) return { repaint: () => {}, stop: () => {} };

  const inkRgb = toRgb(ink);
  const accentRgb = toRgb(accent);
  const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
  let time = 0;
  let lastPaint = 0;
  let visible = false;
  let request = 0;

  function paint() {
    const { width, height } = buffer;
    if (!width || !height || !context || !output) return;
    context.fillStyle = "#fff";
    context.fillRect(0, 0, width, height);
    context.save();
    draw(context, time, width, height);
    context.restore();
    const image = context.getImageData(0, 0, width, height);
    const { data } = image;
    for (let y = 0, i = 0; y < height; y++) {
      const row = THRESHOLDS[y & 7];
      for (let x = 0; x < width; x++, i += 4) {
        const isAccent = data[i] > 150 && data[i + 1] < 90;
        const on = isAccent || data[i] < row[x & 7];
        const [r, g, b] = isAccent ? accentRgb : inkRgb;
        data[i] = r;
        data[i + 1] = g;
        data[i + 2] = b;
        data[i + 3] = on ? 255 : 0;
      }
    }
    output.putImageData(image, 0, 0);
  }

  function loop(now: number) {
    if (now - lastPaint >= FRAME_MS) {
      time += Math.min(now - lastPaint, 200) / 1000;
      lastPaint = now;
      paint();
    }
    request = requestAnimationFrame(loop);
  }

  function schedule() {
    cancelAnimationFrame(request);
    if (visible && !reducedMotion.matches) request = requestAnimationFrame(loop);
  }

  const resize = new ResizeObserver(([entry]) => {
    const { width, height, scale } = frame(entry.contentRect.width);
    canvas.width = buffer.width = Math.ceil(width);
    canvas.height = buffer.height = Math.ceil(height);
    canvas.style.width = `${canvas.width * scale}px`;
    canvas.style.height = `${canvas.height * scale}px`;
    paint();
  });
  const visibility = new IntersectionObserver(([entry]) => {
    visible = entry.isIntersecting;
    schedule();
  });

  resize.observe(host);
  visibility.observe(canvas);
  reducedMotion.addEventListener("change", schedule);

  return {
    repaint: paint,
    stop() {
      cancelAnimationFrame(request);
      resize.disconnect();
      visibility.disconnect();
      reducedMotion.removeEventListener("change", schedule);
    },
  };
}
