import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import { resolve } from "node:path";

export default defineConfig({
  root: resolve(import.meta.dirname, "."),
  plugins: [react()],
  build: {
    outDir: resolve(import.meta.dirname, "../web"),
    emptyOutDir: false,
    assetsDir: "assets/landing-build",
    rollupOptions: {
      input: resolve(import.meta.dirname, "index.html"),
      output: {
        entryFileNames: "assets/landing-build/app.js",
        chunkFileNames: "assets/landing-build/[name].js",
        assetFileNames: "assets/landing-build/[name][extname]",
      },
    },
  },
});
