"""FND-05: run the verbatim upstream regexes kept in src/domain/game-line.lua.

Each fixture in tests/fixtures/game_lines.tsv that names a room or system event
must match at least one upstream `source` of that event with Python `re`
(PCRE named groups `(?<x>` become `(?P<x>`; exactMatch rules compare the whole
line). Lines classified as other must match none. When the upstream checkout
`../refs/lotj-mudlet-ui` sits next to the repo, every source must also appear
verbatim in the trigger file it names.
"""

import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
MODULE = ROOT / "src" / "domain" / "game-line.lua"
FIXTURES = ROOT / "tests" / "fixtures" / "game_lines.tsv"
RULE = re.compile(
    r'trigger = "(?P<trigger>[^"]+)", kind = "(?P<kind>\w+)", event = "(?P<event>\w+)",\s*'
    r'source = \[\[(?P<source>.*?)\]\],\s*match = (?P<exact>exact\()?',
    re.S,
)


def rules():
    found = [m.groupdict() for m in RULE.finditer(MODULE.read_text(encoding="utf-8"))]
    for rule in found:
        rule["exact"] = bool(rule["exact"])
    return found


def matches(rule, line):
    if rule["exact"]:
        return line == rule["source"]
    return re.search(rule["source"].replace("(?<", "(?P<"), line) is not None


def fixtures():
    for row in FIXTURES.read_text(encoding="utf-8").splitlines():
        if row and not row.startswith("#"):
            kind, event, room, line = row.split("\t", 3)
            yield kind, event, room, line


class GameLineRegexTest(unittest.TestCase):
    def test_rules_were_found(self):
        self.assertGreaterEqual(len(rules()), 20)

    def test_fixtures_match_their_upstream_regex(self):
        by_event = {}
        for rule in rules():
            by_event.setdefault(rule["event"], []).append(rule)
        checked = 0
        for kind, event, _room, line in fixtures():
            if kind in ("room", "system"):
                self.assertTrue(any(matches(r, line) for r in by_event[event]), f"{event}: {line!r}")
                checked += 1
        self.assertGreaterEqual(checked, 24)

    def test_other_lines_match_no_rule(self):
        for kind, _event, room, line in fixtures():
            if kind != "other":
                continue
            for rule in rules():
                if room != "-" and rule["trigger"] == "mapper/room-amenities":
                    continue  # the regex matches; the room-name check rejects it
                self.assertFalse(matches(rule, line), f"{rule['trigger']} matched {line!r}")

    def test_sources_are_verbatim_upstream(self):
        upstream = ROOT.parent / "refs" / "lotj-mudlet-ui" / "src" / "triggers"
        if not upstream.is_dir():
            for parent in ROOT.parents:
                if (parent / "refs" / "lotj-mudlet-ui").is_dir():
                    upstream = parent / "refs" / "lotj-mudlet-ui" / "src" / "triggers"
                    break
        if not upstream.is_dir():
            self.skipTest("upstream lotj-mudlet-ui checkout not found")
        for rule in rules():
            folder, name = rule["trigger"].split("/")
            triggers = json.loads((upstream / folder / "triggers.json").read_text(encoding="utf-8"))
            patterns = [p["pattern"] for t in triggers if t["name"] == name for p in t["patterns"]]
            self.assertIn(rule["source"], patterns, rule["trigger"])


if __name__ == "__main__":
    unittest.main()
