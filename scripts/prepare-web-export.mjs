import { cp, readFile, writeFile } from "node:fs/promises";
import { resolve } from "node:path";

const publicDir = resolve("public");
const distDir = resolve("dist");
const htmlPath = resolve(distDir, "index.html");

await cp(publicDir, distDir, { recursive: true, force: true });

let html = await readFile(htmlPath, "utf8");

const headAdditions = [
  '<meta name="theme-color" content="#0B132B" />',
  '<meta name="apple-mobile-web-app-capable" content="yes" />',
  '<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent" />',
  '<meta name="apple-mobile-web-app-title" content="SoundTeam" />',
  '<link rel="manifest" href="/manifest.json" />',
  '<link rel="icon" href="/icon.svg" type="image/svg+xml" />',
].filter((tag) => !html.includes(tag));

if (headAdditions.length) {
  html = html.replace("</head>", `  ${headAdditions.join("\n  ")}\n</head>`);
}

const serviceWorker = `
<script>
  if ("serviceWorker" in navigator) {
    window.addEventListener("load", () => {
      navigator.serviceWorker.register("/sw.js").catch((error) => {
        console.warn("SoundTeam: no se pudo registrar el modo instalable", error);
      });
    });
  }
</script>`;

if (!html.includes('navigator.serviceWorker.register("/sw.js")')) {
  html = html.replace("</body>", `  ${serviceWorker}\n</body>`);
}

await writeFile(htmlPath, html);
console.log("PWA assets copied and install metadata added to dist/");
