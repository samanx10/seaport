import { defineConfig, type Plugin } from "vite";
import react from "@vitejs/plugin-react";
import { resolve } from "node:path";
import { faq } from "./src/faq";

const faqStructuredData: Plugin = {
  name: "faq-structured-data",
  transformIndexHtml: () => [{
    tag: "script",
    attrs: { type: "application/ld+json" },
    injectTo: "head",
    children: JSON.stringify({
      "@context": "https://schema.org",
      "@type": "FAQPage",
      "@id": "https://seaport.samanp.xyz/#faq",
      mainEntity: faq.map(({ question, answer }) => ({
        "@type": "Question",
        name: question,
        acceptedAnswer: { "@type": "Answer", text: answer },
      })),
    }),
  }],
};

export default defineConfig({
  root: resolve(import.meta.dirname, "."),
  plugins: [react(), faqStructuredData],
  publicDir: resolve(import.meta.dirname, "../web"),
  build: {
    outDir: resolve(import.meta.dirname, "../web"),
    emptyOutDir: false,
    copyPublicDir: false,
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
