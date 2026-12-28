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

Open it over HTTP, not `file://`: the 3D hero is an ES module.

## Design: harbour to seabed

The page is one dive. It opens on the surface of a live 3D sea, where every buoy is a listening port.
Scrolling sinks the camera through the waterline. The next section is a working copy of the app on a
Mac desktop, and the page ends on the seabed with the download.

- **Hero (`hero3d.js`)**: three.js scene, every model built in code, no model files. It has a Gerstner-wave
  shader sea, a sky dome with a sun, and six buoys with port plates. Coral buoys are dev servers and yellow
  ones are databases. Hover a buoy to see its process; click it to stop it, and it sinks, then comes back
  after 9 s. The `.dive` section is 260vh with a sticky stage, and the scroll drives the camera underwater:
  Snell's window, mooring chains, light shafts and marine snow.
- **Try it (`sim.js`, `sim.css`)**: the main point of the page is to let people use Seaport as they would
  on their Mac. It's a fake desktop with a menu bar, a Terminal and a faithful copy of the Seaport panel,
  rebuilt from `SeaPort/Views` with the app's exact strings. It covers search (⌘K), sections and list view,
  pin presets, ⌘R, inspect with a real QR code, open in a mock browser, copy, share through cloudflared
  or ngrok (with the authtoken flow), the stop alert, and Settings (theme, badge, refresh, provider,
  "only real servers"). The Terminal tells a short story: `npm run dev` fails with EADDRINUSE :3000 until
  you stop that process in Seaport, then it starts. A "Things to try" checklist tracks 6 tasks.
  Nothing on the visitor's machine is touched; tunnel URLs are made up.
- **Deep (`deep.js`)**: canvas jellyfish. The anglerfish and kelp on the seabed are inline SVG in `index.html`.
- **Depth gauge and header (`site.js`)**: a fixed gauge (wide screens) reads the scroll depth in port
  numbers, from :0 to :65535. The header ink follows the section. Copy buttons and the toast are here too.
- **Type**: Fraunces (display, SOFT axis, weight 680), Instrument Sans (body), Geist Mono (data).
  All self-hosted in `assets/site/fonts/`, latin subset.
- All motion stops under `prefers-reduced-motion`.

### Fallbacks

- **No WebGL**: `hero3d.js` adds `.no-gl` to the stage. The page then shows `sea-still.jpg` (a still of the
  same scene), hides the "hover a buoy" hint, and collapses the dive to one screen.
- **Small screens**: the desktop sim stacks the Terminal under the panel. The anglerfish is hidden.

## Files

- `index.html`: copy, FAQ, SEO and JSON-LD. Keep the FAQ and the FAQPage JSON-LD in sync.
- `assets/site/site.css`, `site.js`: page styles and behaviour.
- `assets/site/hero3d.js`: the 3D sea.
- `assets/site/sim.css`, `sim.js`: the in-browser app.
- `assets/site/deep.js`: jellyfish.
- `assets/site/vendor/three.seaport.min.js`: three.js r169, trimmed to the classes `hero3d.js` uses (see below).
- `assets/site/vendor/qrcode.js`: QR encoder for the inspect pane.
- `assets/site/wallpaper.jpg`: the sim's desktop wallpaper. `sea-still.jpg`: the no-WebGL hero. `og.png`: social
  preview, 1200×630. All three were rendered from the 3D scene.
- `assets/site/popover-light.png`: real app screenshot, copied from `../docs/`.
- `assets/landing/`: the v1 landing page's assets, no longer used by `index.html`. `assets/css/blog.css` is still used by `blog/`.

### Rebuilding the three.js bundle

`three.seaport.min.js` exports only what `hero3d.js` uses, so it's about 500 KB instead of 690 KB
(128 KB gzipped instead of 170 KB). If you use a new `THREE.*` class in `hero3d.js`, rebuild it:

```sh
mkdir /tmp/three && cd /tmp/three && npm i three@0.169.0 esbuild
syms=$(grep -o 'THREE\.[A-Za-z0-9_]*' <repo>/web/assets/site/hero3d.js | sed 's/THREE\.//' | sort -u | paste -sd, -)
echo "export { $syms } from 'three';" > entry.js
npx esbuild entry.js --bundle --format=esm --minify --legal-comments=inline --outfile=<repo>/web/assets/site/vendor/three.seaport.min.js
```

## Honesty rules

The site must only claim what the shipped build does. As of v1.3.1:

- The .dmg is not notarized, so the first open needs Open Anyway. The page says so.
- Homebrew: `brew trust samanx10/tap && brew install --cask samanx10/tap/seaport`, updates with `brew upgrade --cask seaport`. The cask
  clears the quarantine flag, so Homebrew installs skip Open Anyway. The release workflow pushes the cask to
  `samanx10/homebrew-tap`.
- macOS scans listening TCP ports. Windows scans TCP and UDP endpoints. Both support cloudflared and ngrok tunnels.
- The Windows x64 release is a self-contained, unsigned single-file `.exe`. SmartScreen may warn on first launch.
- The global shortcut is ⌃⌥⌘P (it was ⌥⌘P before 1.2.0).
- Stopping a process shows no banner in the real app. Copy shows "Copied localhost:PORT". The sim matches.

When you release, update the version and size in the hero, the download facts and the JSON-LD.

## Hosting

Serve `web/` on any static host. `CNAME` keeps `seaport.samanp.xyz`.
