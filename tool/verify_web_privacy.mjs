import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";

const html = readFileSync("docs/index.html", "utf8");
const forbidden = [
  /\blocalStorage\b/,
  /\bsessionStorage\b/,
  /\bindexedDB\b/,
  /\bdocument\s*\.\s*cookie\b/,
  /\bsendBeacon\b/,
  /\bfetch\s*\(/,
  /\bEventSource\b/,
  /\bXMLHttpRequest\b/,
  /\bWebSocket\b/,
  /\bcaches\s*\./,
  /\bnavigator\s*\.\s*storage\b/,
  /\bserviceWorker\s*\.\s*register\b/,
];

for (const file of authoredRuntimeFiles("docs")) {
  const source = readFileSync(file, "utf8");
  for (const pattern of forbidden) {
    if (pattern.test(source)) {
      throw new Error(
        `Persistent/network API is forbidden in ${file}: ${pattern}`,
      );
    }
  }
}

if (!html.includes("connect-src 'none'")) {
  throw new Error("CSP must prohibit all authored network connections.");
}
if (!html.includes("script-src 'self'")) {
  throw new Error("CSP must restrict scripts to self-hosted assets.");
}
const app = readFileSync("docs/app.js", "utf8");
if (!app.includes("clearStatement") || !app.includes("wipeSourceBytes")) {
  throw new Error("Explicit statement and byte clearing must remain implemented.");
}

for (const file of [
  "docs/vendor/pdf.min.js",
  "docs/vendor/pdf.worker.min.js",
  "docs/vendor/LICENSE",
  "docs/assets/spendlens.png",
]) {
  if (statSync(file).size === 0) throw new Error(`${file} is empty.`);
}

const registrySource = readFileSync("docs/bank-registry.js", "utf8");
const registryMatch = registrySource.match(
  /export const bankRegistry = (\[[\s\S]*\]);/,
);
if (!registryMatch) throw new Error("Generated bank registry is malformed.");
const bankRegistry = JSON.parse(registryMatch[1]);
if (bankRegistry.length !== 78) {
  throw new Error(`Expected 78 banks, found ${bankRegistry.length}.`);
}

console.log("Web privacy contract verified: zero persistence, self-hosted runtime, 78 banks.");

function authoredRuntimeFiles(directory) {
  const files = [];
  for (const entry of readdirSync(directory, { withFileTypes: true })) {
    if (entry.name === "vendor") continue;
    const path = join(directory, entry.name);
    if (entry.isDirectory()) {
      files.push(...authoredRuntimeFiles(path));
    } else if (entry.isFile() && entry.name.endsWith(".js")) {
      files.push(path);
    }
  }
  return files;
}
