import { useEffect, useRef, useState } from "react";
import { startDither } from "./dither";
import { WIDE, bob, drawHarbour, homes, layoutFor, signTop, type Home } from "./harbour";

const INK = "#0b3436";
const LAMP = "#f5a524";

export function HarbourScene() {
  const [stopped, setStopped] = useState<ReadonlySet<number>>(new Set());
  const [message, setMessage] = useState("Six sample ports are running. Pick one to stop it.");
  const canvas = useRef<HTMLCanvasElement>(null);
  const signs = useRef<HTMLDivElement>(null);
  const stoppedRef = useRef(stopped);
  const repaint = useRef(() => {});

  useEffect(() => {
    if (!canvas.current) return;
    let layout = WIDE;
    const scene = startDither(canvas.current, {
      ink: INK,
      accent: LAMP,
      frame(cssWidth) {
        layout = layoutFor(cssWidth);
        return { width: cssWidth / layout.scale, height: layout.height, scale: layout.scale };
      },
      draw(context, time, width, height) {
        drawHarbour(context, time, width, height, layout, (port) => !stoppedRef.current.has(port));
        signs.current?.style.setProperty("--bob", `${bob(time) * WIDE.scale}px`);
      },
    });
    repaint.current = scene.repaint;
    return scene.stop;
  }, []);

  useEffect(() => {
    stoppedRef.current = stopped;
    repaint.current();
  }, [stopped]);

  function toggle({ port, owner }: Home) {
    const next = new Set(stopped);
    const restarting = next.delete(port);
    if (!restarting) next.add(port);
    setStopped(next);
    setMessage(restarting ? `${port} is running again: ${owner}.` : `${port} is free. Pick it again to restart it.`);
  }

  return (
    <div className="scene">
      <canvas ref={canvas} role="img" aria-label="A sea turtle carrying a small harbour town. Each house is a running port." />
      <div className="signs" ref={signs} role="group" aria-label="Sample ports">
        {homes.map((home) => (
          <button
            key={home.port}
            type="button"
            aria-pressed={!stopped.has(home.port)}
            aria-label={`Port ${home.port}, ${home.owner}`}
            style={{ left: home.x * WIDE.scale, top: (WIDE.waterline + signTop(home)) * WIDE.scale }}
            onClick={() => toggle(home)}
            onPointerEnter={() => {
              if (!stopped.has(home.port)) setMessage(`${home.port} is ${home.owner}. Pick it to stop it.`);
            }}
          >
            {home.port}
          </button>
        ))}
      </div>
      <p className="scene-status" role="status">{message}</p>
    </div>
  );
}
