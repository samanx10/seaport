# Seaport website

Static HTML, CSS and JavaScript. No build step or runtime dependencies.

## Preview

```sh
python3 -m http.server 8000 --directory web
```

Open http://localhost:8000. From inside this directory, omit `--directory web`.

## Design

The harbor connects three numbered markers to the searchable five-process demo. Sharing a sample process draws an outbound route. The motion control pauses the lighthouse, stars and reflections. All processes and tunnels on the website are explicitly illustrative.

The full content inventory, rationale and specifications live in `../design/`. Browser evidence lives in `../evidence/harbor/`.

## Files

- `index.html`: English copy, feature sections, FAQ, SEO and structured data.
- `assets/landing/style.css`: responsive layout and component styles.
- `assets/landing/tokens.css`: shipped design tokens, synchronized from `../src/styles/tokens.css`.
- `assets/landing/app.js`: port selection, search, demo theme and clipboard.
- `assets/landing/tide.js`: harbor animation, pause control and selection feedback.
- `assets/landing/demo.css`: menu bar popover styling.
- `assets/landing/page.js`: stop/share demos, feature samples and FAQ.
- `assets/landing/strings.js`: English demo strings. Old saved language choices and URL language parameters cannot switch the page.
- `assets/landing/fonts/`: self-hosted Archivo.
- `assets/landing/og.png`: social preview rendered with the harbor art and pixel wordmark.
- `blog/`: English blog with redirects from legacy language routes and its own styles.

All landing-page assets load locally. Previous photographic assets remain on disk for rollback and are no longer requested by the landing page.

## Content updates

Update release version in the hero, download facts and JSON-LD. Homebrew command is `brew install --cask samanx10/tap/seaport`; update both HTML and clipboard logic if it changes. Keep FAQ answers and FAQPage JSON-LD synchronized. Existing release links point to GitHub's latest release.

## Hosting

Serve `web/` on a static host. `CNAME` retains `seaport.samanp.xyz`. Deployment is a separate action.
