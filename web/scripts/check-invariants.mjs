import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { gzipSync } from "node:zlib";

function walk(dir, out = []) {
  for (const name of readdirSync(dir)) {
    const full = join(dir, name);
    const st = statSync(full);
    if (st.isDirectory()) walk(full, out);
    else if (/\.(ts|tsx|js|mjs)$/.test(name)) out.push(full);
  }
  return out;
}

let failed = false;

function stripComments(src) {
  return src.replace(/\/\*[\s\S]*?\*\//g, "").replace(/\/\/[^\n]*/g, "");
}

// 1. Zero ctx.filter anywhere in web/src (Safari/iOS Safari disables CanvasRenderingContext2D.filter)
for (const file of walk("src")) {
  const txt = stripComments(readFileSync(file, "utf8"));
  if (/\bctx\.filter\b|\b\.filter\s*=/.test(txt)) {
    console.error(`INVARIANT VIOLATION: CanvasRenderingContext2D.filter found in ${file}`);
    failed = true;
  }
}

// 2. Zero DOM/Canvas imports or browser globals in web/src/core
for (const file of walk("src/core")) {
  const txt = readFileSync(file, "utf8");
  if (/\b(window|document|CanvasRenderingContext2D|HTMLCanvasElement|localStorage)\b/.test(txt)) {
    console.error(`INVARIANT VIOLATION: Browser/DOM symbol found in zero-DOM core file ${file}`);
    failed = true;
  }
}

// 3. First-load gzip bundle budget <= 90 KB (spec §8b.4) if dist/ exists
try {
  const assetsDir = "dist/assets";
  let totalGz = 0;
  for (const name of readdirSync(assetsDir)) {
    if (!/\.(js|css)$/.test(name)) continue;
    const raw = readFileSync(join(assetsDir, name));
    const gz = gzipSync(raw).length;
    totalGz += gz;
    console.log(`  ${name}: ${(raw.length / 1024).toFixed(1)} KB raw / ${(gz / 1024).toFixed(1)} KB gz`);
  }
  const indexGz = gzipSync(readFileSync("dist/index.html")).length;
  totalGz += indexGz;
  console.log(`Total first-load gzip: ${(totalGz / 1024).toFixed(2)} KB (budget <= 90 KB)`);
  if (totalGz > 90 * 1024) {
    console.error(`INVARIANT VIOLATION: First-load gzip ${(totalGz / 1024).toFixed(2)} KB exceeds 90 KB budget`);
    failed = true;
  }
} catch {
  // dist/ not built yet
}

if (failed) process.exit(1);
console.log("All Web Dial invariants passed.");
