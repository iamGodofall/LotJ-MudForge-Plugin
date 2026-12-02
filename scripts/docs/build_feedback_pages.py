"""Build the shareable feedback pages from the docs.

    python scripts/docs/build_feedback_pages.py [out_dir]

Writes <out>/lotj/index.html and <out>/mudforge/index.html (default out:
dist/feedback), each with its images in img/. The pages are published as
private claude.ai artifacts and shared with the LotJ staff and the MudForge
owner; republishing to the same artifact keeps their link (docs/feedback-pages.md).
Standard library only.
"""
import html
import re
import shutil
import subprocess
import sys
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DOCS = ROOT / "docs"

PAGES = {
    "lotj": {
        "title": "LotJ Feedback",
        "lede": "What the LOTJ Companion plugin for MudForge has found while it builds a full-screen console "
                "for Legends of the Jedi: GMCP suggestions, open questions and requests for the staff.",
        "docs": [("feedback", "Suggestions", "lotj-feedback.md"), ("questions", "Questions", "lotj-questions.md"),
                 ("requests", "Requests", "lotj-admin-requests.md")],
    },
    "mudforge": {
        "title": "MudForge Feedback",
        "lede": "What the LOTJ Companion plugin has found while building a full-screen console on MudForge: "
                "wrong behaviour and errors first, then the things we could not find a way to do.",
        "docs": [("feedback", "Feedback", "mudforge-feedback.md"), ("questions", "Questions", "mudforge-questions.md")],
    },
}


def inline(text, links):
    """Inline markdown: code, images, links, bold, italics. Escapes everything else."""
    out, pos = [], 0
    for m in re.finditer(r"`([^`]+)`", text):
        out.append(spans(text[pos:m.start()], links))
        out.append("<code>" + html.escape(m.group(1)) + "</code>")
        pos = m.end()
    out.append(spans(text[pos:], links))
    return "".join(out)


def spans(text, links):
    text = html.escape(text, quote=False)
    text = re.sub(r"!\[([^\]]*)\]\(([^)]+)\)", lambda m: '<img alt="%s" src="%s">' % (m.group(1), image(m.group(2), links)), text)
    text = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", lambda m: '<a href="%s">%s</a>' % (href(m.group(2), links), m.group(1)), text)
    text = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", text)
    text = re.sub(r"(?<![\w*])\*([^*\n]+)\*(?![\w*])", r"<em>\1</em>", text)
    return text


def href(target, links):
    if target in links["docs"]:
        return "#" + links["docs"][target]
    if re.match(r"^[a-z]+://", target):
        return target
    return "https://github.com/maxjonata/LotJ-MudForge-Plugin/blob/main/docs/" + target


def image(target, links):
    name = Path(target).name
    links["images"].add(target)
    return "img/" + name


def render(markdown, prefix, links):
    """Markdown (the subset our docs use) to HTML. Headings get ids prefixed by the doc's section."""
    lines = markdown.replace("\r\n", "\n").split("\n")
    out, i, para = [], 0, []

    def flush():
        if para:
            out.append("<p>" + inline(" ".join(para), links) + "</p>")
            para.clear()

    while i < len(lines):
        line = lines[i]
        if line.startswith("```"):
            flush()
            lang, body = line[3:].strip(), []
            i += 1
            while i < len(lines) and not lines[i].startswith("```"):
                body.append(lines[i])
                i += 1
            out.append('<pre data-lang="%s"><code>%s</code></pre>' % (html.escape(lang), html.escape("\n".join(body))))
        elif re.match(r"^#{1,4} ", line):
            flush()
            level = len(line) - len(line.lstrip("#"))
            text = line[level + 1:].strip()
            anchor = prefix + "-" + re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")[:48]
            if level == 1:
                out.append('<h2 id="%s">%s</h2>' % (prefix, inline(text, links)))
            else:
                out.append('<h%d id="%s">%s</h%d>' % (level + 1, anchor, inline(text, links), level + 1))
        elif line.strip() == "---":
            flush()
        elif re.match(r"^\s*[-*] |^\s*\d+\. ", line):
            flush()
            block = []
            while i < len(lines) and (re.match(r"^\s*[-*] |^\s*\d+\. ", lines[i]) or
                                      (lines[i].startswith("  ") and lines[i].strip() and not lines[i].lstrip().startswith("```"))):
                block.append(lines[i])
                i += 1
            out.append(listing(block, links))
            continue
        elif line.startswith("|") and i + 1 < len(lines) and re.match(r"^\|[\s:|-]+\|$", lines[i + 1].strip()):
            flush()
            head = cells(line)
            i += 2
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                rows.append(cells(lines[i]))
                i += 1
            out.append('<div class="scroll"><table class="stack"><thead><tr>' + "".join("<th>%s</th>" % inline(c, links) for c in head)
                       + "</tr></thead><tbody>" + "".join("<tr>" + "".join("<td>%s</td>" % inline(c, links) for c in r) + "</tr>" for r in rows)
                       + "</tbody></table></div>")
            continue
        elif line.strip().startswith("!["):
            flush()
            out.append("<figure>" + inline(line.strip(), links) + "</figure>")
        elif not line.strip():
            flush()
        else:
            para.append(line.strip())
        i += 1
    flush()
    return "\n".join(out)


def cells(row):
    return [c.strip() for c in row.strip().strip("|").split("|")]


def listing(block, links):
    """Nested lists by indentation (two spaces); continuation lines join their item."""
    items, stack = [], []
    for raw in block:
        m = re.match(r"^(\s*)([-*]|\d+\.) (.*)$", raw)
        if m:
            items.append([len(m.group(1)) // 2, m.group(2)[0].isdigit(), m.group(3)])
        elif items:
            items[-1][2] += " " + raw.strip()
    out = []
    for depth, ordered, text in items:
        tag = "ol" if ordered else "ul"
        while stack and (stack[-1][0] > depth or (stack[-1][0] == depth and stack[-1][1] != tag)):
            out.append("</li></%s>" % stack.pop()[1])
        if stack and stack[-1][0] == depth:
            out.append("</li>")
        else:
            tag = "ol" if ordered else "ul"
            out.append("<%s>" % tag)
            stack.append((depth, tag))
        out.append("<li>" + inline(text, links))
    while stack:
        out.append("</li></%s>" % stack.pop()[1])
    return "".join(out)


STYLE = """
/* VOICE: a plain, precise field report from one engineering team to another.
   IDEA: a printed bug-report binder: tabbed sections, numbered findings, code on paper.
   PICTURE: the section tabs and each finding's numbered card are the structure.
   COLOUR and TYPE: paper and ink, one signal colour per page; IBM Plex Sans and Plex Mono.
   LAYOUT: one readable column, sticky section tabs, code blocks that scroll sideways. */
:root{color-scheme:light dark;--bg:light-dark(#f6f5f1,#121417);--card:light-dark(#ffffff,#1a1d21);--ink:light-dark(#1b1d20,#e7e5df);
  --muted:light-dark(#5d6168,#a3a7ad);--line:light-dark(#dcd9d1,#2c3035);--code:light-dark(#f0eee8,#0d0f12);--accent:%s}
:root[data-theme=light]{color-scheme:light}:root[data-theme=dark]{color-scheme:dark}
*{box-sizing:border-box;min-width:0}
body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.6 "IBM Plex Sans",system-ui,sans-serif;overflow-x:clip}
header{padding:clamp(28px,5vw,56px) max(5vw,16px) 20px;border-bottom:4px solid var(--accent)}
header h1{font-size:clamp(32px,5vw,48px);line-height:1.05;margin:0 0 12px;text-wrap:balance}
header p{max-width:68ch;margin:0 0 8px;color:var(--muted)}
.meta{font-size:13px;color:var(--muted)}
nav{position:sticky;top:0;z-index:2;background:var(--bg);border-bottom:1px solid var(--line);padding:0 max(5vw,16px)}
nav .scroll{display:flex;gap:4px;overflow-x:auto}
nav a{flex:none;padding:12px 14px;color:var(--ink);text-decoration:none;border-bottom:3px solid transparent;font-weight:600}
nav a:hover,nav a:focus-visible{border-bottom-color:var(--accent);outline:none}
main{max-width:860px;margin:0 auto;padding:12px max(5vw,16px) 64px}
h2{font-size:30px;line-height:1.1;margin:48px 0 8px;padding-top:8px;border-top:1px solid var(--line)}
h3{font-size:20px;margin:36px 0 6px;color:var(--accent)}
h4{font-size:18px;margin:28px 0 8px;padding:14px 16px 0;background:var(--card);border:1px solid var(--line);border-bottom:0;border-radius:8px 8px 0 0}
h4+*{margin-top:0}
p,li{max-width:72ch}
code{font:14px/1.4 "IBM Plex Mono",ui-monospace,monospace;background:var(--code);padding:1px 4px;border-radius:3px;overflow-wrap:anywhere}
pre{background:var(--code);border:1px solid var(--line);border-radius:6px;padding:12px 14px;overflow-x:auto}
pre code{background:none;padding:0;font-size:13px;overflow-wrap:normal;white-space:pre}
figure{margin:16px 0}figure img{max-width:100%%;height:auto;border:1px solid var(--line);border-radius:6px}
a{color:var(--accent)}
table{border-collapse:collapse;width:100%%;font-size:14px}th,td{text-align:left;padding:8px;border-bottom:1px solid var(--line);vertical-align:top}
.scroll{overflow-x:auto}html{scroll-padding-top:72px}
@media(max-width:600px){table{font-size:13px}.stack thead{display:none}.stack tr{display:grid;padding-block:10px}
  .stack td{display:flow-root;border:0;padding:3px 0;padding-inline-start:8em;text-align:start}
  .stack td::before{content:attr(data-l);float:inline-start;width:7.5em;margin-inline-start:-8em;white-space:normal;color:var(--muted)}
  .stack td:empty{display:none}}
"""
ACCENT = {"lotj": "light-dark(#a1281c,#f07a63)", "mudforge": "light-dark(#2457c5,#7fa8ff)"}


def build(key, out_dir, today):
    page = PAGES[key]
    links = {"docs": {doc: anchor for anchor, _, doc in page["docs"]}, "images": set()}
    sections = []
    for anchor, label, doc in page["docs"]:
        sections.append(render((DOCS / doc).read_text(encoding="utf-8"), anchor, links))
    nav = "".join('<a href="#%s">%s</a>' % (anchor, label) for anchor, label, _ in page["docs"])
    body = ("<!DOCTYPE html><html lang=\"en\"><head><meta charset=\"utf-8\">"
            "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>%s</title>"
            "<link rel=\"preconnect\" href=\"https://fonts.googleapis.com\">"
            "<link href=\"https://fonts.googleapis.com/css2?family=IBM+Plex+Mono&family=IBM+Plex+Sans:wght@400;600;700&display=swap\" rel=\"stylesheet\">"
            "<style>%s</style>"
            "<script>new MutationObserver(()=>{for(const c of document.querySelectorAll('.stack td:not([data-l])')){let i=0,p=c;"
            "while(p=p.previousElementSibling)i+=p.colSpan;c.dataset.l=c.closest('table').rows[0].cells[i]?.textContent||''}})"
            ".observe(document,{childList:true,subtree:true})</script></head><body>"
            "<header><h1>%s</h1><p>%s</p><p class=\"meta\">From the LOTJ Companion plugin team · updated %s</p></header>"
            "<nav><div class=\"scroll\">%s</div></nav><main>%s</main></body></html>") % (
        page["title"], STYLE % ACCENT[key], page["title"], html.escape(page["lede"]), today, nav, "\n".join(sections))
    target = out_dir / key
    (target / "img").mkdir(parents=True, exist_ok=True)
    (target / "index.html").write_text(body, encoding="utf-8")
    for img in sorted(links["images"]):
        shutil.copyfile(DOCS / img, target / "img" / Path(img).name)
    return target


def updated():
    """The date of the last commit that touched the feedback docs (today if none)."""
    try:
        stamp = subprocess.run(["git", "log", "-1", "--format=%cs", "--", "docs"], cwd=ROOT,
                               capture_output=True, text=True, check=True).stdout.strip()
        return stamp or date.today().isoformat()
    except (OSError, subprocess.CalledProcessError):
        return date.today().isoformat()


def main(argv):
    out_dir = Path(argv[1]) if len(argv) > 1 else ROOT / "dist" / "feedback"
    today = updated()
    for key in PAGES:
        print(build(key, out_dir, today) / "index.html")


if __name__ == "__main__":
    main(sys.argv)
