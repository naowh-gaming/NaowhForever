// Use the same analyzers as the MCP tools without launching an MCP session or downloading game files.
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

const root = process.env.NF_WOW_MCP;
if (!root) throw new Error("Set NF_WOW_MCP to the built hated-wow-mcp directory. See .github/CONTRIBUTING.md.");
const load = file => import(pathToFileURL(join(root, "dist", file)));
const { FLAVORS } = await load("config.js");
const { analyzeLua } = await load("lua/analyze.js");
const { validateToc } = await load("toc/parse.js");
const { validateXml } = await load("xml/validate.js");
const flavor = FLAVORS.forever;
const git = (...args) => execFileSync("git", args, { encoding: "utf8", maxBuffer: 32 * 1024 * 1024 });
const base = process.argv[2] && git("rev-parse", "--verify", "--end-of-options", process.argv[2] + "^{commit}").trim();
const paths = ["*.lua", "*.toc", "*.xml", ":!Tools/", ":!Libs/", ":!NaowhForever_DamageMeter/"];
const files = git("ls-files", "-z", "--", ...paths).split("\0").filter(Boolean);
const changed = base && new Set(git("diff", "--no-renames", "--name-only", "-z", base, "--", ...paths).split("\0"));
const previous = base && new Set(git("ls-tree", "-r", "--name-only", "-z", base).split("\0"));
const counts = { lua: 0, toc: 0, xml: 0 };
let errors = 0;
let review = 0;

function lua(source, file) {
    return analyzeLua(source, { file, flavor }).diagnostics;
}

// Match the line of code, not its number. Moving an unchanged line is harmless.
// Consume each match once so a second copy of the same call still gets reviewed.
function additions(file, source) {
    const before = previous.has(file) ? git("show", base + ":" + file) : "";
    const oldLines = before.split("\n");
    const newLines = source.split("\n");
    const key = (item, lines) => JSON.stringify([item.rule, item.message, lines[item.line - 1]?.trim()]);
    const seen = new Map();
    for (const item of lua(before, file)) {
        const id = key(item, oldLines);
        seen.set(id, (seen.get(id) || 0) + 1);
    }
    return lua(source, file).filter(item => {
        const id = key(item, newLines);
        if (!seen.get(id)) return true;
        seen.set(id, seen.get(id) - 1);
        return false;
    });
}

for (const file of files) {
    const ext = file.split(".").pop();
    if (ext === "lua" && base && !changed.has(file)) continue;
    counts[ext]++;
    const source = readFileSync(file, "utf8");
    let issues;
    if (ext === "toc") {
        const toc = validateToc(source, file);
        issues = toc.issues;
        const versions = (toc.parsed.get("Interface") || "").split(",").map(Number);
        if (!versions.includes(flavor.interfaceVersion)) {
            issues.push({ severity: "error", line: 1, message: "Missing Forever interface " + flavor.interfaceVersion });
        }
    } else if (ext === "xml") {
        issues = validateXml(source, file).issues;
    } else {
        issues = base ? additions(file, source) : lua(source, file);
    }
    for (const item of issues) {
        const critical = item.severity === "error" || item.rule === "event/unknown";
        if (!critical && !(base && ext === "lua")) continue;
        // The Lua analyzer cannot see secure execution paths or cross-file guards.
        const block = critical && (ext !== "lua" || base);
        if (block) errors++;
        else review++;
        console.log("%s:%d [%s] %s %s", file, item.line, block ? "error" : "review", item.rule || ext, item.message);
    }
}
if (!counts.toc || !counts.xml || (!base && !counts.lua)) throw new Error("Missing NF files. Run from the repo root.");
console.log("Forever", flavor.interfaceVersion, counts, { errors, review });
if (errors) process.exitCode = 1;
