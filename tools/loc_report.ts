#!/usr/bin/env -S deno run --allow-read --allow-write --allow-run --allow-env
/**
 * loc_report.ts — Aclida source metrics, driven by `scc`.
 *
 * Collects `scc --format json --by-file` for every scannable scope of the
 * repository — each library split into production sources (src/), tests
 * (tests/src/) and examples (each example's src/), plus the standalone
 * tools under tools/ — and reports the effective ("useful") line counts.
 *
 * Two outputs, one data model:
 *   * default   — a self-contained HTML report (summary, per-language,
 *                 per-project, volume location, complexity hotspots);
 *   * --text    — a terse terminal table (per library and total).
 *
 * Only the project's own sources are counted: build artefacts (obj/, lib/,
 * bin/), dependency pin caches (alire/) and the local analysis area
 * (existing/, reference clones) are excluded.
 *
 * Usage:
 *   deno run -A tools/loc_report.ts                  # HTML to output/loc-report.html
 *   deno run -A tools/loc_report.ts --text           # terminal summary
 *   deno run -A tools/loc_report.ts --lang all       # every language, not only Ada
 *   deno run -A tools/loc_report.ts --top 40 -o report.html
 */

import { Command } from "jsr:@cliffy/command@^1.0.1";

// ────────────────────────────────────────────────────────────────────────────
// Configuration
// ────────────────────────────────────────────────────────────────────────────

const REPO_ROOT = new URL("..", import.meta.url).pathname.replace(/\/$/, "");
const EXCLUDE_DIRS = "alire,obj,lib,bin,node_modules,existing,.git";

/** Scope key → { title, glob } — resolved per library. */
const SCOPES: { key: ScopeKey; title: string; glob: string }[] = [
  { key: "source", title: "Production sources (src)", glob: "src" },
  { key: "tests", title: "Tests", glob: "tests/src" },
  { key: "examples", title: "Examples", glob: "examples/*/src" },
];

type ScopeKey = "source" | "tests" | "examples";

// ────────────────────────────────────────────────────────────────────────────
// Types
// ────────────────────────────────────────────────────────────────────────────

interface SccFile {
  Language: string;
  Filename: string;
  Location: string;
  Lines: number;
  Code: number;
  Comment: number;
  Blank: number;
  Complexity: number;
}

interface SccLanguage {
  Name: string;
  Files?: SccFile[];
}

interface Unit {
  location: string;
  filename: string;
  language: string;
  lines: number;
  code: number;
  comment: number;
  blank: number;
  complexity: number;
}

interface Aggregate {
  label: string;
  lines: number;
  code: number;
  comment: number;
  blank: number;
  complexity: number;
  files: Unit[];
}

interface Data {
  /** library name → scope key → aggregate */
  libs: Map<string, Map<ScopeKey, Aggregate>>;
  lang: Map<string, Aggregate>;
}

// ────────────────────────────────────────────────────────────────────────────
// Helpers
// ────────────────────────────────────────────────────────────────────────────

function emptyAggregate(label: string): Aggregate {
  return { label, lines: 0, code: 0, comment: 0, blank: 0, complexity: 0, files: [] };
}

function addUnits(agg: Aggregate, units: Unit[]): void {
  for (const u of units) {
    agg.lines += u.lines;
    agg.code += u.code;
    agg.comment += u.comment;
    agg.blank += u.blank;
    agg.complexity += u.complexity;
    agg.files.push(u);
  }
}

const fmt = (n: number): string => n.toLocaleString("en-US");
const pct = (part: number, whole: number): string =>
  whole ? `${((100 * part) / whole).toFixed(1)}%` : "0.0%";

function escapeHtml(s: string): string {
  return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

// ────────────────────────────────────────────────────────────────────────────
// scc invocation
// ────────────────────────────────────────────────────────────────────────────

async function sccAvailable(): Promise<boolean> {
  try {
    const { code } = await new Deno.Command("scc", { args: ["--version"] }).output();
    return code === 0;
  } catch {
    return false;
  }
}

async function runScc(paths: string[], onlyAda: boolean): Promise<SccFile[]> {
  if (paths.length === 0) return [];
  const cmd = new Deno.Command("scc", {
    args: [
      "--no-cocomo",
      "--format",
      "json",
      "--by-file",
      "--exclude-dir",
      EXCLUDE_DIRS,
      ...(onlyAda ? ["--include-ext", "ads,adb"] : []),
      ...paths,
    ],
  });
  const { code, stdout, stderr } = await cmd.output();
  if (code !== 0) {
    throw new Error(`scc failed: ${new TextDecoder().decode(stderr)}`);
  }
  const text = new TextDecoder().decode(stdout).trim();
  if (!text) return [];
  const languages = JSON.parse(text) as SccLanguage[];
  return languages.flatMap((l) =>
    (l.Files ?? []).map((f) => ({ ...f, Language: f.Language || l.Name }))
  );
}

function toUnits(files: SccFile[]): Unit[] {
  return files.map((f) => ({
    location: f.Location,
    filename: f.Filename,
    language: f.Language,
    lines: f.Lines,
    code: f.Code,
    comment: f.Comment,
    blank: f.Blank,
    complexity: f.Complexity,
  }));
}

// ────────────────────────────────────────────────────────────────────────────
// Collection
// ────────────────────────────────────────────────────────────────────────────

async function resolveScope(libPath: string, glob: string): Promise<string[]> {
  if (glob.includes("*")) {
    const base = glob.slice(0, glob.indexOf("/*"));
    const leaf = glob.slice(glob.indexOf("/*") + 3);
    const root = `${libPath}/${base}`;
    const paths: string[] = [];
    try {
      for await (const entry of Deno.readDir(root)) {
        if (entry.isDirectory && entry.name !== "alire") {
          const candidate = `${root}/${entry.name}/${leaf}`;
          try {
            const stat = await Deno.stat(candidate);
            if (stat.isDirectory) paths.push(candidate);
          } catch { /* absent */ }
        }
      }
    } catch { /* root absent */ }
    return paths.sort();
  }
  const target = `${libPath}/${glob}`;
  try {
    const stat = await Deno.stat(target);
    return stat.isDirectory ? [target] : [];
  } catch {
    return [];
  }
}

async function collect(onlyAda: boolean): Promise<Data> {
  const libs = new Map<string, Map<ScopeKey, Aggregate>>();
  const libsDir = `${REPO_ROOT}/libs`;

  const libEntries: string[] = [];
  for await (const entry of Deno.readDir(libsDir)) {
    if (entry.isDirectory) libEntries.push(entry.name);
  }
  libEntries.sort();

  for (const name of libEntries) {
    const libPath = `${libsDir}/${name}`;
    const byScope = new Map<ScopeKey, Aggregate>();
    for (const scope of SCOPES) {
      const paths = await resolveScope(libPath, scope.glob);
      const units = toUnits(await runScc(paths, onlyAda));
      if (units.length > 0) {
        const agg = emptyAggregate(scope.key);
        addUnits(agg, units);
        byScope.set(scope.key, agg);
      }
    }
    if (byScope.size > 0) libs.set(name, byScope);
  }

  // Standalone tools (tools/<crate>/src).
  const toolSrcs: string[] = [];
  try {
    for await (const entry of Deno.readDir(`${REPO_ROOT}/tools`)) {
      if (!entry.isDirectory) continue;
      const src = `${REPO_ROOT}/tools/${entry.name}/src`;
      try {
        if ((await Deno.stat(src)).isDirectory) toolSrcs.push(src);
      } catch { /* no src dir */ }
    }
  } catch { /* no tools dir */ }
  if (toolSrcs.length > 0) {
    const units = toUnits(await runScc(toolSrcs.sort(), onlyAda));
    if (units.length > 0) {
      const agg = emptyAggregate("source");
      addUnits(agg, units);
      libs.set("tools", new Map<ScopeKey, Aggregate>([["source", agg]]));
    }
  }

  // Per-language roll-up across every scope.
  const lang = new Map<string, Aggregate>();
  for (const byScope of libs.values()) {
    for (const agg of byScope.values()) {
      for (const u of agg.files) {
        let la = lang.get(u.language);
        if (!la) {
          la = emptyAggregate(u.language);
          lang.set(u.language, la);
        }
        la.files.push(u);
      }
    }
  }
  for (const la of lang.values()) {
    for (const u of la.files) {
      la.lines += u.lines;
      la.code += u.code;
      la.comment += u.comment;
      la.blank += u.blank;
      la.complexity += u.complexity;
    }
  }

  return { libs, lang };
}

// ────────────────────────────────────────────────────────────────────────────
// Terminal output
// ────────────────────────────────────────────────────────────────────────────

function pad(s: string, n: number): string {
  return s.length >= n ? s : s + " ".repeat(n - s.length);
}
function lpad(s: string, n: number): string {
  return s.length >= n ? s : " ".repeat(n - s.length) + s;
}

function renderText(data: Data): string {
  let out = "Aclida — source metrics (scc, Code = effective source lines)\n";
  out += `repo: ${REPO_ROOT}\n`;

  for (const [name, byScope] of data.libs) {
    out += `\n== ${name} ==\n`;
    out += `${pad("scope", 24)}${lpad("files", 9)}${lpad("lines", 12)}${lpad("code", 12)}${lpad("comment", 10)}${lpad("blank", 10)}${lpad("complexity", 12)}\n`;
    for (const scope of SCOPES) {
      const agg = byScope.get(scope.key);
      if (!agg) continue;
      out += `${pad(scope.glob, 24)}${lpad(fmt(agg.files.length), 9)}${lpad(fmt(agg.lines), 12)}${lpad(fmt(agg.code), 12)}${lpad(fmt(agg.comment), 10)}${lpad(fmt(agg.blank), 10)}${lpad(fmt(agg.complexity), 12)}\n`;
    }
  }

  const total = emptyAggregate("total");
  for (const byScope of data.libs.values()) {
    for (const agg of byScope.values()) addUnits(total, agg.files);
  }
  out += `\n== TOTAL (framework) ==\n`;
  out += `${pad("all scopes", 24)}${lpad(fmt(total.files.length), 9)}${lpad(fmt(total.lines), 12)}${lpad(fmt(total.code), 12)}${lpad(fmt(total.comment), 10)}${lpad(fmt(total.blank), 10)}${lpad(fmt(total.complexity), 12)}\n`;

  return out;
}

// ────────────────────────────────────────────────────────────────────────────
// HTML output
// ────────────────────────────────────────────────────────────────────────────

const CSS = `
:root{--bg:#0f1115;--panel:#171a21;--panel2:#1e222b;--ink:#e6e9ef;--dim:#9aa3b2;
--line:#2a2f3a;--accent:#6aa9ff;--accent2:#7ee0b8;--warn:#ffb86b;--bad:#ff7b72}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--ink);
font:14px/1.5 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Helvetica,Arial,sans-serif}
header{padding:28px 32px;border-bottom:1px solid var(--line);
background:linear-gradient(180deg,#151922,#0f1115)}
h1{margin:0 0 4px;font-size:22px;font-weight:650;letter-spacing:.2px}
h2{margin:34px 0 12px;font-size:16px;font-weight:600;
border-left:3px solid var(--accent);padding-left:10px}
h3{margin:22px 0 8px;font-size:14px;font-weight:600;color:var(--dim);
text-transform:uppercase;letter-spacing:.08em}
.sub{color:var(--dim);font-size:13px}
main{padding:8px 32px 64px;max-width:1200px}
.cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;margin:18px 0}
.card{background:var(--panel);border:1px solid var(--line);border-radius:10px;padding:14px 16px}
.card .v{font-size:24px;font-weight:700;font-variant-numeric:tabular-nums}
.card .k{color:var(--dim);font-size:12px;text-transform:uppercase;letter-spacing:.06em}
table{width:100%;border-collapse:collapse;margin:6px 0 20px;font-variant-numeric:tabular-nums}
th,td{padding:7px 10px;border-bottom:1px solid var(--line);text-align:right}
th:first-child,td:first-child{text-align:left}
th{color:var(--dim);font-weight:600;cursor:pointer;user-select:none;white-space:nowrap}
th:hover{color:var(--accent)}
tr:hover td{background:var(--panel2)}
.bar{height:8px;border-radius:4px;background:var(--accent);display:inline-block;vertical-align:middle}
.bar.comment{background:var(--accent2)}
.pct{color:var(--dim);font-size:12px}
.tag{display:inline-block;padding:1px 8px;border-radius:999px;font-size:12px;
border:1px solid var(--line);color:var(--dim)}
.tag.src{color:var(--accent);border-color:#2b4b7a}
.tag.tests{color:var(--warn);border-color:#5a4526}
.tag.examples{color:var(--accent2);border-color:#265a4a}
.controls{margin:10px 0 4px;display:flex;gap:10px;align-items:center}
.controls input{background:var(--panel);border:1px solid var(--line);color:var(--ink);
border-radius:8px;padding:6px 10px;min-width:260px}
.note{background:var(--panel);border:1px solid var(--line);border-left:3px solid var(--accent);
border-radius:8px;padding:10px 14px;color:var(--dim);font-size:13px;margin:14px 0}
footer{padding:24px 32px;border-top:1px solid var(--line);color:var(--dim);font-size:12px}
.top-complexity .bar{background:var(--bad)}
td.mono{font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:12.5px}
`;

const JS = `
function sortTable(t,idx,num){
  const tb=t.tBodies[0];const rows=[...tb.rows];const asc=t.dataset.asc!=='true';
  rows.sort((a,b)=>{let x=a.cells[idx].dataset.s??a.cells[idx].innerText;
    let y=b.cells[idx].dataset.s??b.cells[idx].innerText;
    if(num){x=parseFloat(x)||0;y=parseFloat(y)||0;return asc?x-y:y-x;}
    return asc?x.localeCompare(y):y.localeCompare(x);});
  t.dataset.asc=asc;rows.forEach(r=>tb.appendChild(r));}
function filterTable(inputId,tableId){
  const q=document.getElementById(inputId).value.toLowerCase();
  document.querySelectorAll('#'+tableId+' tbody tr').forEach(r=>{
    r.style.display=r.innerText.toLowerCase().includes(q)?'':'none';});}
document.addEventListener('DOMContentLoaded',()=>{
  document.querySelectorAll('table.sortable th').forEach((th,i)=>{
    const num=th.dataset.num==='1';
    th.addEventListener('click',()=>sortTable(th.closest('table'),i,num));});});
`;

function bar(part: number, whole: number, cls = ""): string {
  const w = whole ? (100 * part) / whole : 0;
  return `<span class="bar ${cls}" style="width:${w.toFixed(2)}%"></span>`;
}

function cards(items: [string, string][]): string {
  const inner = items
    .map(([k, v]) => `<div class="card"><div class="v">${v}</div><div class="k">${escapeHtml(k)}</div></div>`)
    .join("");
  return `<div class="cards">${inner}</div>`;
}

function sortableTable(id: string, headers: string[], rows: string): string {
  const ths = headers
    .map((h) => (h.endsWith("*") ? `<th data-num="1">${escapeHtml(h.slice(0, -1))}</th>` : `<th>${escapeHtml(h)}</th>`))
    .join("");
  return `<table class="sortable"${id ? ` id="${id}"` : ""}><thead><tr>${ths}</tr></thead><tbody>${rows}</tbody></table>`;
}

function totalsOf(data: Data): { all: Aggregate; prod: Aggregate } {
  const all = emptyAggregate("all");
  const prod = emptyAggregate("prod");
  for (const byScope of data.libs.values()) {
    for (const agg of byScope.values()) addUnits(all, agg.files);
    const src = byScope.get("source");
    if (src) addUnits(prod, src.files);
  }
  return { all, prod };
}

function renderSummary(data: Data): string {
  const { all, prod } = totalsOf(data);
  return (
    cards([
      ["Code lines", fmt(all.code)],
      ["Comment lines", fmt(all.comment)],
      ["Blank lines", fmt(all.blank)],
      ["Files", fmt(all.files.length)],
      ["Complexity", fmt(all.complexity)],
      ["Production code", fmt(prod.code)],
    ]) +
    `<div class="note">Totals cover every scanned scope; <b>production</b> counts only ` +
    `<span class="tag src">src</span> (${pct(prod.code, all.code)} of all code) — ` +
    `the rest is tests and examples.</div>`
  );
}

function renderLanguageTable(data: Data): string {
  const langs = [...data.lang.values()].sort((a, b) => b.code - a.code);
  const totalCode = langs.reduce((s, a) => s + a.code, 0) || 1;
  const rows = langs
    .map(
      (a) =>
        `<tr><td>${escapeHtml(a.label)}</td>` +
        `<td data-s="${a.files.length}">${fmt(a.files.length)}</td>` +
        `<td data-s="${a.lines}">${fmt(a.lines)}</td>` +
        `<td data-s="${a.code}">${fmt(a.code)}</td>` +
        `<td data-s="${a.comment}">${fmt(a.comment)}</td>` +
        `<td data-s="${a.blank}">${fmt(a.blank)}</td>` +
        `<td data-s="${a.complexity}">${fmt(a.complexity)}</td>` +
        `<td>${bar(a.code, totalCode)}</td>` +
        `<td class="pct">${pct(a.code, totalCode)}</td></tr>`,
    )
    .join("");
  return (
    "<h2>By language</h2>" +
    sortableTable("lang-table", ["Language", "Files*", "Lines*", "Code*", "Comment*", "Blank*", "Complexity*", "Share", "%"], rows)
  );
}

function renderByProject(data: Data): string {
  let out = "<h2>By project</h2>";
  for (const scope of SCOPES) {
    const entries = [...data.libs.entries()]
      .map(([name, byScope]) => ({ name, agg: byScope.get(scope.key) }))
      .filter((e): e is { name: string; agg: Aggregate } => e.agg !== undefined);
    if (entries.length === 0) continue;

    const tot = emptyAggregate("subtotal");
    for (const e of entries) addUnits(tot, e.agg.files);
    const grand = Math.max(...entries.map((e) => e.agg.code), 1);
    const rows = entries
      .sort((a, b) => b.agg.code - a.agg.code)
      .map(
        (e) =>
          `<tr><td>${escapeHtml(e.name)}</td>` +
          `<td data-s="${e.agg.files.length}">${fmt(e.agg.files.length)}</td>` +
          `<td data-s="${e.agg.lines}">${fmt(e.agg.lines)}</td>` +
          `<td data-s="${e.agg.code}">${fmt(e.agg.code)}</td>` +
          `<td data-s="${e.agg.comment}">${fmt(e.agg.comment)}</td>` +
          `<td data-s="${e.agg.blank}">${fmt(e.agg.blank)}</td>` +
          `<td data-s="${e.agg.complexity}">${fmt(e.agg.complexity)}</td>` +
          `<td>${bar(e.agg.code, grand)}</td></tr>`,
      )
      .join("");
    const subtotal =
      `<tr><td><b>subtotal</b></td><td><b>${fmt(tot.files.length)}</b></td>` +
      `<td><b>${fmt(tot.lines)}</b></td><td><b>${fmt(tot.code)}</b></td>` +
      `<td><b>${fmt(tot.comment)}</b></td><td><b>${fmt(tot.blank)}</b></td>` +
      `<td><b>${fmt(tot.complexity)}</b></td><td></td></tr>`;
    out += `<h3>${escapeHtml(scope.title)} <span class="tag">${fmt(tot.code)} code</span></h3>` +
      sortableTable("", ["Library", "Files*", "Lines*", "Code*", "Comment*", "Blank*", "Complexity*", "Share"], rows + subtotal);
  }
  return out;
}

function renderVolume(data: Data): string {
  const entries: { name: string; scope: ScopeKey; agg: Aggregate }[] = [];
  for (const [name, byScope] of data.libs) {
    for (const [scope, agg] of byScope) entries.push({ name, scope, agg });
  }
  const totalCode = entries.reduce((s, e) => s + e.agg.code, 0) || 1;
  const labels: Record<ScopeKey, string> = { source: "src", tests: "tests/src", examples: "examples" };
  const rows = entries
    .sort((a, b) => b.agg.code - a.agg.code)
    .map(
      (e) =>
        `<tr><td>${escapeHtml(e.name)}</td>` +
        `<td><span class="tag ${e.scope === "source" ? "src" : e.scope}">${labels[e.scope]}</span></td>` +
        `<td data-s="${e.agg.files.length}">${fmt(e.agg.files.length)}</td>` +
        `<td data-s="${e.agg.code}">${fmt(e.agg.code)}</td>` +
        `<td>${bar(e.agg.code, totalCode)}</td>` +
        `<td class="pct">${pct(e.agg.code, totalCode)}</td></tr>`,
    )
    .join("");
  return "<h2>Where the volume sits</h2>" +
    sortableTable("", ["Library", "Scope", "Files*", "Code*", "Share", "%"], rows);
}

function renderHotspots(data: Data, top: number): string {
  const all: Unit[] = [];
  for (const byScope of data.libs.values()) {
    for (const agg of byScope.values()) all.push(...agg.files);
  }
  const table = (units: Unit[], caption: string, id: string, cls: string): string => {
    const rows = units
      .slice(0, top)
      .map(
        (u) =>
          `<tr><td class="mono">${escapeHtml(u.location)}</td><td>${escapeHtml(u.language)}</td>` +
          `<td data-s="${u.code}">${fmt(u.code)}</td><td data-s="${u.comment}">${fmt(u.comment)}</td>` +
          `<td data-s="${u.blank}">${fmt(u.blank)}</td><td data-s="${u.complexity}">${fmt(u.complexity)}</td></tr>`,
      )
      .join("");
    return `<h3>${escapeHtml(caption)}</h3>` +
      `<table class="sortable ${cls}" id="${id}"><thead><tr><th>File</th><th>Language</th>` +
      `<th data-num="1">Code</th><th data-num="1">Comment</th><th data-num="1">Blank</th>` +
      `<th data-num="1">Complexity</th></tr></thead><tbody>${rows}</tbody></table>`;
  };
  const byComplex = [...all].sort((a, b) => b.complexity - a.complexity);
  const byCode = [...all].sort((a, b) => b.code - a.code);
  return (
    "<h2>Hotspots</h2>" +
    `<div class="controls"><input id="hot-filter" placeholder="filter files…" ` +
    `oninput="filterTable('hot-filter','hot-complex');filterTable('hot-filter','hot-code')"></div>` +
    table(byComplex, `Top ${top} files by complexity`, "hot-complex", "top-complexity") +
    table(byCode, `Top ${top} files by code lines`, "hot-code", "")
  );
}

function renderHtml(data: Data, onlyAda: boolean, top: number): string {
  const stamp = new Date().toISOString().replace("T", " ").slice(0, 16);
  const langNote = onlyAda ? "Ada sources only (ads/adb)" : "all languages";
  return `<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Aclida — source metrics</title><style>${CSS}</style></head>
<body>
<header>
<h1>Aclida — source metrics report</h1>
<div class="sub">Generated ${stamp} · scc · scope: ${langNote} · repo: ${escapeHtml(REPO_ROOT)}</div>
</header>
<main>
<h2>Summary</h2>
${renderSummary(data)}
${renderLanguageTable(data)}
${renderByProject(data)}
${renderVolume(data)}
${renderHotspots(data, top)}
</main>
<footer>Click a column header to sort. Production = <span class="tag src">src</span>;
tests and examples are reported separately. Dependency caches and build artefacts are excluded.</footer>
<script>${JS}</script>
</body></html>`;
}

// ────────────────────────────────────────────────────────────────────────────
// CLI
// ────────────────────────────────────────────────────────────────────────────

await new Command()
  .name("loc_report")
  .description("Aclida source metrics (scc); HTML report or terminal summary.")
  .option("-o, --output <path:string>", "HTML output path (default output/loc-report.html).", {
    default: `${REPO_ROOT}/output/loc-report.html`,
  })
  .option("--text", "Print a terminal summary instead of writing HTML.")
  .option("--lang <lang:string>", "Count only Ada sources (default) or every language.", { default: "ada" })
  .option("--top <n:number>", "Hotspot table size.", { default: 25 })
  .option("--open", "Open the HTML report in the default browser.")
  .action(async ({ output, text, lang, top, open }) => {
    if (lang !== "ada" && lang !== "all") {
      console.error(`loc_report: --lang accepts 'ada' or 'all', got '${lang}'`);
      Deno.exit(2);
    }
    if (!(await sccAvailable())) {
      console.error("loc_report: 'scc' not found in PATH (brew install scc)");
      Deno.exit(3);
    }

    const onlyAda = lang === "ada";
    const data = await collect(onlyAda);

    if (text) {
      await Deno.stdout.write(new TextEncoder().encode(renderText(data)));
      return;
    }

    const html = renderHtml(data, onlyAda, top);
    const path = output;
    // A bare output name (e.g. `-o report.html`) has no slash: its parent is
    // the current directory.  Naive `path.replace(/\/[^/]*$/, "")` would
    // leave the name intact, create a directory named after the file, and
    // then fail to write into it.
    const dir = path.includes("/")
      ? (path.slice(0, path.lastIndexOf("/")) || "/")
      : ".";
    await Deno.mkdir(dir, { recursive: true });
    await Deno.writeTextFile(path, html);
    console.log(`loc_report: wrote ${path}`);

    if (open) {
      const opener = Deno.build.os === "darwin" ? "open" : Deno.build.os === "windows" ? "explorer" : "xdg-open";
      new Deno.Command(opener, { args: [path] }).spawn();
    }
  })
  .parse(Deno.args);
