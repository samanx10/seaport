import { useRef, useState } from "react";

type State = "idle" | "copied" | "selected";

const labels: Record<State, string> = { idle: "Copy", copied: "Copied", selected: "Selected" };

export function CopyCommand({ command }: { command: string }) {
  const [state, setState] = useState<State>("idle");
  const code = useRef<HTMLElement>(null);

  async function copy() {
    try {
      await navigator.clipboard.writeText(command);
      setState("copied");
    } catch {
      if (code.current) getSelection()?.selectAllChildren(code.current);
      setState("selected");
    }
    window.setTimeout(() => setState("idle"), 2000);
  }

  return (
    <div className="command">
      <code ref={code}>{command}</code>
      <button type="button" onClick={copy} aria-label={`Copy: ${command}`}>{labels[state]}</button>
      <span className="visually-hidden" role="status">{state === "idle" ? "" : labels[state]}</span>
    </div>
  );
}
