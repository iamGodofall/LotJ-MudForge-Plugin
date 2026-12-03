"""DATA-02: the data request sheet (docs/data-request/*.csv) stays in step with its schema (schema.md).

Every sheet parses, has one header and an example row of the same width, ends with the
public/art/notes columns the plugin relies on, and every column is described in schema.md.
"""
import csv
import re
import unittest
from pathlib import Path

DIR = Path(__file__).resolve().parents[1] / "docs" / "data-request"
SHEETS = ["items", "wear_locations", "ships", "ship_components", "areas", "rooms", "planets",
          "systems", "mobs", "skills", "races", "clans", "crafting", "slicing"]


def read(name):
    with open(DIR / (name + ".csv"), newline="", encoding="utf-8") as handle:
        return list(csv.reader(handle))


def documented():
    """{sheet: [columns]} from schema.md: a '### <sheet>.csv' heading, then '| `column` | ... |' rows."""
    found, sheet = {}, None
    for line in (DIR / "schema.md").read_text(encoding="utf-8").splitlines():
        heading = re.match(r"^### (\w+)\.csv", line)
        if heading:
            sheet = heading.group(1)
            found[sheet] = []
            continue
        row = re.match(r"^\| `(\w+)` \|", line)
        if sheet and row:
            found[sheet].append(row.group(1))
    return found


class SheetTests(unittest.TestCase):
    def test_every_sheet_is_listed_in_the_request(self):
        readme = (DIR / "README.md").read_text(encoding="utf-8")
        self.assertEqual(sorted(p.stem for p in DIR.glob("*.csv")), sorted(SHEETS))
        for name in SHEETS:
            self.assertIn("(%s.csv)" % name, readme)

    def test_header_and_example_rows(self):
        for name in SHEETS:
            rows = read(name)
            self.assertEqual(len(rows), 2, name)
            header, example = rows
            self.assertEqual(len(header), len(example), name)
            self.assertEqual(len(set(header)), len(header), name)
            self.assertEqual(header[-1], "notes", name)
            self.assertTrue(example[-1].startswith("EXAMPLE"), name)
            if name != "wear_locations":
                self.assertIn("public", header, name)
                art = [c for c in header if c.endswith("_hint") or c.endswith("color") or c.startswith("color_")]
                self.assertTrue(art, name + " has an art column")

    def test_schema_documents_every_column_in_order(self):
        docs = documented()
        for name in SHEETS:
            self.assertEqual(docs.get(name), read(name)[0], name)


if __name__ == "__main__":
    unittest.main()
