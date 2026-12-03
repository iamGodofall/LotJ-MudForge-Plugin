// The locale tables (src/domain/locale-*.lua) for widget tests (I18N-02):
// strings("en") is the flat table page() gives a page as LotjStrings. It reads
// the tables' own format: ["key"] = "text" (.. "more"), or a { one = ..,
// other = .. } plural table; comments and blank lines are skipped.
const fs = require("node:fs");

const BACKSLASH = String.fromCharCode(92);
const ESCAPES = { n: "\n", t: "\t", '"': '"' };
ESCAPES[BACKSLASH] = BACKSLASH;

// unquote(body): a Lua double-quoted string's body as text.
function unquote(body) {
  let out = "";
  for (let i = 0; i < body.length; i++) {
    if (body[i] === BACKSLASH && i + 1 < body.length) { i++; out += ESCAPES[body[i]] || body[i]; } else out += body[i];
  }
  return out;
}

function parse(source) {
  const out = {};
  const code = source.replace(/--[^\n]*/g, "");
  let i = 0;
  function skip() { while (i < code.length && /\s/.test(code[i])) i++; }
  function literal() {
    if (code[i] !== '"') throw new Error("locale: string expected at " + code.slice(i, i + 40));
    let j = i + 1;
    while (code[j] !== '"') j += code[j] === BACKSLASH ? 2 : 1;
    const body = code.slice(i + 1, j);
    i = j + 1;
    return unquote(body);
  }
  function str() {
    let value = "";
    for (;;) {
      skip();
      value += literal();
      skip();
      if (code.startsWith("..", i)) { i += 2; continue; }
      return value;
    }
  }
  const entry = /\[\s*"([^"]+)"\s*\]\s*=\s*/y;
  for (i = code.indexOf("{") + 1; i < code.length;) {
    skip();
    entry.lastIndex = i;
    const m = entry.exec(code);
    if (!m) { i++; continue; }
    i = entry.lastIndex;
    if (code[i] === "{") {
      i++;
      const plural = {};
      for (;;) {
        skip();
        if (code[i] === "}") { i++; break; }
        const name = /^(\w+)\s*=\s*/.exec(code.slice(i));
        i += name[0].length;
        plural[name[1]] = str();
        if (code[i] === ",") i++;
      }
      out[m[1]] = plural;
    } else {
      out[m[1]] = str();
    }
  }
  return out;
}

const cache = {};
function table(lang) {
  if (!cache[lang]) cache[lang] = parse(fs.readFileSync(`src/domain/locale-${lang}.lua`, "utf8"));
  return cache[lang];
}
// strings(lang): pt-BR over en, as src/domain/i18n.lua strings() builds it.
function strings(lang = "en") {
  return lang === "en" ? { ...table("en") } : { ...table("en"), ...table(lang) };
}
// install(env, lang): what page() puts before the kit script.
function install(env, lang = "en") {
  env.LotjStrings = strings(lang);
  env.LotjLang = lang;
  return env;
}

// i18n(lang): the kit's own LotjI18n (src/adapters/ui/lotj-ui-kit.lua,
// between its LotjI18n markers) with the tables, for a page test whose DOM
// is a stub: what the kit's localize() puts in those pages.
function i18n(lang = "en") {
  const vm = require("node:vm");
  const kit = fs.readFileSync("src/adapters/ui/lotj-ui-kit.lua", "utf8");
  const code = /\/\/ <LotjI18n>([\s\S]*?)\/\/ <\/LotjI18n>/.exec(kit)[1];
  const context = {
    LotjStrings: strings(lang), LotjLang: lang, Number, String, Math,
    document: { querySelectorAll: () => [], documentElement: { setAttribute() {} } },
  };
  vm.runInNewContext(code, context);
  return context.LotjI18n;
}

module.exports = { parse, strings, install, i18n };
