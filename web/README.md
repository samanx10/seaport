# Seaport website

The homepage is a React + TypeScript application in `../landing/`, built with Vite. The production build writes static HTML, CSS and a bundled JavaScript file into `web/`; React is not loaded from a CDN at runtime. The existing blog and supporting static files remain in this directory.

## Preview

```sh
pnpm --dir landing dev --host 127.0.0.1
```

Open the local URL shown by Vite. To build the static files for the website host:

```sh
pnpm --dir landing build
```

To preview the production output instead:

```sh
python3 -m http.server 8000 --directory web
```

Open it over HTTP, not `file://`.

## Design: harbour town

A sea turtle carries a small town. Each house is a running port, and stopping one puts its lights out.
The hero offers the two installs side by side: the desktop app, and the
[`seaport-cli`](https://www.npmjs.com/package/seaport-cli) npm package with its CLI, TUI and browser view.

Source files, all in `../landing/src/`:

- `App.tsx`, `styles.css`: page content and styles.
- `HarbourScene.tsx`: the interactive scene. Its ports are samples and nothing on the visitor's machine is touched.
- `harbour.ts`: the drawing. `layoutFor` switches layouts at the same width as the CSS.
- `dither.ts`: turns greyscale drawing into a one-colour dither. It pauses off screen and under `prefers-reduced-motion`.
- `faq.ts`: the FAQ. `vite.config.ts` also turns it into the FAQPage structured data, so edit it only here.
- `terminal-output.ts`: real CLI and TUI output for sample ports. Recapture it when their layout changes.
- `links.ts`: download links and install commands.

Images, in `assets/site/`: `popover-dark.png` is copied from `../docs/`, `browser-ui.png` is `seaport ui` with
sample ports, and `og.png` is the 1200x630 social preview.

`blog/` uses `assets/css/`. The homepage no longer uses `assets/landing/` or the 3D scene, simulator and
vendor files in `assets/site/`.

## Honesty rules

The site must only claim what the shipped build does. As of v1.3.1:

- The .dmg is not notarized, so the first open needs Open Anyway. The page says so.
- Homebrew: `brew trust samanx10/tap && brew install --cask samanx10/tap/seaport`, updates with `brew upgrade --cask seaport`. The cask
  clears the quarantine flag, so Homebrew installs skip Open Anyway. The release workflow pushes the cask to
  `samanx10/homebrew-tap`.
- macOS scans listening TCP ports. Windows scans TCP and UDP endpoints. Both support cloudflared and ngrok tunnels.
- The Windows x64 release is a self-contained, unsigned single-file `.exe`. SmartScreen may warn on first launch.
- The global shortcut is ⌃⌥⌘P (it was ⌥⌘P before 1.2.0).
- Stopping a process shows no banner in the real app. Copy shows "Copied localhost:PORT".

When you release, update `softwareVersion` in `../landing/index.html` and rebuild.

## Hosting

Serve `web/` on any static host. `CNAME` keeps `seaport.samanp.xyz`.
