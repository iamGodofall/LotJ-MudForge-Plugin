"""translation_bench.py: print a console snippet that runs the pt-BR quality set
(tests/fixtures/translation-quality-pt.tsv) through the deck page's translator.

Paste the output in the console of the deck's page (the frame with
LotjTranslate) in the MudForge client. Nothing is sent to the game. It prints one
JSON line per sentence and a summary; grade each one as right, awkward or wrong
against the reference.
Usage: python scripts/i18n/translation_bench.py [bergamot] > bench.js
  bergamot: the snippet first switches the page to the offline translator
  (LotjTranslate.use("bergamot")), so the same set grades both engines.
"""
import json
import pathlib
import sys

FIXTURE = pathlib.Path(__file__).resolve().parents[2] / "tests" / "fixtures" / "translation-quality-pt.tsv"


def rows():
    out = []
    for line in FIXTURE.read_text(encoding="utf-8").splitlines():
        if not line or line.startswith("#"):
            continue
        ident, command, pt, reference, probe = line.split("\t")
        out.append({"id": ident, "command": command, "pt": pt, "ref": reference, "probe": probe})
    return out


SNIPPET = """(async () => {
  LotjTranslate.use(%s);
  const rows = %s;
  const results = [];
  for (const row of rows) {
    const start = performance.now();
    let got;
    try { got = await LotjTranslate.outgoing(row.command, row.pt); } catch (error) { got = "ERROR " + (error.kind || error); }
    results.push({ id: row.id, command: row.command, pt: row.pt, ref: row.ref, got, ms: Math.round(performance.now() - start) });
  }
  const times = results.map(r => r.ms);
  console.log(JSON.stringify({ engine: LotjTranslate.engine(), avgMs: Math.round(times.reduce((a, b) => a + b, 0) / times.length),
    maxMs: Math.max(...times), results }));
})();"""


def main():
    engine = "bergamot" if sys.argv[1:] == ["bergamot"] else None
    print(SNIPPET % (json.dumps(engine), json.dumps(rows(), ensure_ascii=False)))


if __name__ == "__main__":
    main()
