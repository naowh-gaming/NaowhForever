// Use the same analyzers as the MCP tools without launching an MCP session or downloading game files.
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { gunzipSync } from "node:zlib";
import { pathToFileURL } from "node:url";

const root = process.env.NF_WOW_MCP;
if (!root) throw new Error("Set NF_WOW_MCP to the built hated-wow-mcp directory. See .github/CONTRIBUTING.md.");
const load = file => import(pathToFileURL(join(root, "dist", file)));
const { FLAVORS } = await load("config.js");
const { analyzeLua } = await load("lua/analyze.js");
const { codeTokens, tokenize } = await load("lua/tokenizer.js");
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

// A method name can have multiple owners. A match is a prompt to check the
// receiver and data flow in game, never proof that this call returns a secret.
function secretRules(path) {
    const snapshot = JSON.parse(gunzipSync(readFileSync(path)));
    if (snapshot.source.channel !== "forever" || !snapshot.functions?.length) throw new Error("Expected a Forever snapshot");
    console.log("Reviewing secret values against Forever", snapshot.source.version);
    const rules = new Map();
    for (const fn of snapshot.functions) {
        const flags = Object.entries(fn.metadata).filter(([name, value]) => value &&
            (/^Secret(Returns|When|In)/.test(name) || name === "RequiresUnitAuraAccess" ||
                (name === "SecretArguments" && value === "NotAllowed")));
        const reasons = flags.map(([name, value]) => value === true ? name : name + "=" + value);
        if (fn.returns.some(r => r.ConditionalSecret || r.ConditionalSecretContents)) reasons.push("ConditionalSecret");
        if (!reasons.length) continue;
        const key = fn.owner ? ":" + fn.name : fn.fullName;
        if (!rules.has(key)) rules.set(key, new Set());
        for (const reason of reasons) rules.get(key).add(reason);
    }
    if (!rules.has(":IsShown")) throw new Error("Missing Forever widget restrictions");
    return rules;
}

const snapshot = process.env.NF_WOW_SNAPSHOT;
const rules = base && snapshot && secretRules(snapshot);
if (base && !rules) console.warn("No NF_WOW_SNAPSHOT. Review changed calls manually with Koodattu.");

function lua(source, file) {
    const issues = analyzeLua(source, { file, flavor }).diagnostics;
    if (!rules) return issues;
    const tokens = codeTokens(tokenize(source).tokens);
    for (let i = 0; i < tokens.length; i++) {
        const token = tokens[i];
        if (token.type !== "name") continue;
        const separator = tokens[i - 1]?.value;
        let key = token.value;
        if (separator === ".") key = tokens[i - 2]?.value + "." + key;
        else if (separator === ":") key = ":" + key;
        if (!rules.has(key) || (separator !== "." && tokens[i + 1]?.value !== "(")) continue;
        issues.push({ rule: "review/secret-value", severity: "info", line: token.line,
            message: key + " - " + [...rules.get(key)].join(", ") });
    }
    return issues;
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
