"""Test combat and log regexes against synthetic lines using Python re.

CASES are inherited draft patterns the plugin does not register. UPSTREAM are
the combatstats.mpackage patterns that src/domain/combat-line.lua copies; the
shared fixture file tests/fixtures/combat-lines.tsv must classify the same way
here and in tests/domain/combat_line_spec.lua. Real LOTJ lines still need a
check in the client.
"""

import re
import unittest
from pathlib import Path


# Name, pattern, example line, expected captures, and a nonmatching line.
CASES = (
    (
        "damage.weapon", r"^Your (.*?) (misses|barely scratches|hits|slams|strikes).*?\((.*?)\)$",
        "Your blaster hits the droid (42)", ("blaster", "hits", "42"),
        "Your blaster blocks the droid (42)",
    ),
    (
        "damage.direct", r"^You hit (.*?) for (\d+).*$",
        "You hit a scout for 35 damage.", ("a scout", "35"), "You hit a scout for no damage.",
    ),
    (
        "damage.miss", r"^Your attack on (.*?) misses\.$",
        "Your attack on the droid misses.", ("the droid",), "Your attack on the droid misses!",
    ),
    (
        "damage.dodge", r"^You dodge (.*?)'s attack\.$",
        "You dodge the guard's attack.", ("the guard",), "You dodge the guards' attack.",
    ),
    (
        "force.channel", r"^You channel the Force into (.*?)\.$",
        "You channel the Force into the crystal.", ("the crystal",),
        "A Jedi says: You channel the Force into the crystal.",
    ),
    (
        "force.power", r"^You use (.*?) Force power\.$",
        "You use Battle Meditation Force power.", ("Battle Meditation",),
        "You use Battle Meditation Force power again.",
    ),
    (
        "force.pool", r"^Your Force pool: (\d+)/(.*?)$",
        "Your Force pool: 32/90", ("32", "90"), "Your Force pool: full/90",
    ),
    (
        "ship.damage", r"^Your ship takes (\d+) damage from (.*?)\.$",
        "Your ship takes 24 damage from a laser.", ("24", "a laser"),
        "Your ship takes heavy damage from a laser.",
    ),
    (
        "ship.hull", r"^Your hull integrity: (\d+)%\.$",
        "Your hull integrity: 91%.", ("91",), "Your hull integrity: 91 percent.",
    ),
    (
        "ship.shields", r"^Your shields: (\d+)% \| Recharging in (\d+)s\.$",
        "Your shields: 20% | Recharging in 8s.", ("20", "8"),
        "Your shields: 20% / Recharging in 8s.",
    ),
    (
        "prompt.with_force",
        r"^HP: (\d+)/(\d+)\s+MV: (\d+)/(\d+)\s+Mana: (\d+)/(\d+)\s+Force: (\d+)/(\d+)$",
        "HP: 100/120  MV: 40/90 Mana: 0/0 Force: 12/30",
        ("100", "120", "40", "90", "0", "0", "12", "30"),
        "HP: 100/120  MV: 40/90 Mana: 0/0",
    ),
    (
        "prompt.without_force", r"^HP: (\d+)/(\d+)\s+MV: (\d+)/(\d+)\s+Mana: (\d+)/(\d+)$",
        "HP: 18/100 MV: 32/50 Mana: 0/0", ("18", "100", "32", "50", "0", "0"),
        "HP: 18/100 MV: 32/50 Mana: 0/0 Force: 12/30",
    ),
    (
        "faction.standing", r"^Your standing with (.*?) is now (\d+).*$",
        "Your standing with New Republic is now 3 points.", ("New Republic", "3"),
        "Your standing with New Republic is now neutral.",
    ),
    (
        "faction.alert", r"^Faction alert: (.*?) has declared (.*?)\.$",
        "Faction alert: New Republic has declared peace.", ("New Republic", "peace"),
        "Faction news: New Republic has declared peace.",
    ),
    (
        "faction.mission", r"^New mission available: (.*?)\.$",
        "New mission available: Cargo delivery.", ("Cargo delivery",), "Mission complete: Cargo delivery.",
    ),
    (
        "crafting.start", r"^You begin crafting (.*?)\.$",
        "You begin crafting a comlink.", ("a comlink",), "You stop crafting a comlink.",
    ),
    (
        "crafting.progress", r"^Your craft of (.*?) is (\d+)% complete\.$",
        "Your craft of a comlink is 75% complete.", ("a comlink", "75"),
        "Your craft of a comlink is nearly complete.",
    ),
    (
        "crafting.success", r"^You successfully craft (.*?)\.$",
        "You successfully craft a comlink.", ("a comlink",), "You fail to craft a comlink.",
    ),
    (
        "crafting.failure", r"^Your craft of (.*?) fails\.$",
        "Your craft of a comlink fails.", ("a comlink",), "Your craft of a comlink succeeds.",
    ),
)


class DraftLogRegexTests(unittest.TestCase):
    def test_expected_capture_groups(self):
        for name, pattern, sample, expected, _ in CASES:
            with self.subTest(pattern=name):
                match = re.search(pattern, sample)
                if match is None:
                    self.fail(f"expected pattern to match {sample!r}")
                self.assertEqual(match.span(), (0, len(sample)))
                self.assertEqual(match.groups(), expected)

    def test_rejects_nonmatching_lines(self):
        for name, pattern, _, _, nonmatch in CASES:
            with self.subTest(pattern=name):
                self.assertIsNone(re.search(pattern, nonmatch))


# Upstream LotJCommunity/LOTJ-Mudlet-Scripts combatstats.mpackage (bf6be43), copied verbatim.
# Upstream lists each damage pattern twice; one copy is kept. Kills have no upstream pattern.
_VERBS = (
    r"(misses|barely scratches|scratches|nicks|grazes|bruises|hits|injures|thrashes|wounds|mauls|decimates|"
    r"devastates|maims|MUTILATES|DISEMBOWELS|MASSACRES|PULVERIZES|EVICERATES|\* OBLITERATES \*|"
    r"\*\*\* ANNIHILATES \*\*\*)"
)
UPSTREAM = (
    ("hit", (
        r"^Your (.*?) " + _VERBS + r".*?[\.|!] \((.*?)\)$",
        r"^You attempt to counter...Your (.*?) " + _VERBS + r".*?[\.|!] \((.*?)\)$",
    )),
    ("miss", (r"^(.*) dodges your attack.$", r"^You miss (.*).$")),
    ("dodge", (
        r"^You dodge (.*) attack.$",
        r"^(.*) misses you.$",
        r"^(.*) seems to move in slow motion as you swerve away from (.*) attack.$",
        r"^Your foresight reveals (.*) next move, and you step out of the way.$",
    )),
)
# combatstats.gethit.taken: plain substring triggers, upstream spelling kept ("thrases", "DISEMBOWLS").
HIT_TAKEN = (
    "nicks you", "barely scratches you", "scratches you", "grazes you", "bruises you", "hits you",
    "injures you", "wounds you", "mauls you", "thrases you", "decimates you", "devastates you", "maims you",
    "MUTILATES you", "DISEMBOWLS you", "EVISCERATES you", "MASSACRES you", "OBLITERATES you", "ANNIHILATES you",
)
ROOT = Path(__file__).resolve().parent.parent
FIXTURES = ROOT / "tests" / "fixtures" / "combat-lines.tsv"
MODULE = ROOT / "src" / "domain" / "combat-line.lua"


def upstream_classify(line):
    """First upstream trigger group that matches, in combat-line.lua's priority order."""
    for kind, patterns in UPSTREAM:
        for pattern in patterns:
            match = re.search(pattern, line)
            if match:
                return kind, match.groups()
    for needle in HIT_TAKEN:
        if needle in line:
            return "hit_taken", (needle,)
    return "none", ()


def load_fixtures():
    rows = []
    for raw in FIXTURES.read_text(encoding="utf-8").splitlines():
        if raw and not raw.startswith("#"):
            kind, line, *captures = raw.split("\t")
            rows.append((kind, line, tuple(c for c in captures if c)))
    return rows


class UpstreamCombatFixtureTests(unittest.TestCase):
    def test_fixtures_follow_upstream_patterns(self):
        rows = load_fixtures()
        self.assertGreaterEqual(len(rows), 15)
        for kind, line, captures in rows:
            with self.subTest(line=line):
                got_kind, got = upstream_classify(line)
                self.assertEqual(got_kind, kind)
                if kind == "hit":
                    got = got[-3:]  # the counter pattern has no extra group; keep weapon, verb, damage
                self.assertEqual(got, captures)

    def test_every_kind_has_a_fixture(self):
        kinds = {kind for kind, _, _ in load_fixtures()}
        self.assertEqual(kinds, {"hit", "miss", "dodge", "hit_taken", "none"})

    def test_lua_module_keeps_upstream_text_verbatim(self):
        source = MODULE.read_text(encoding="utf-8")
        for _, patterns in UPSTREAM:
            for pattern in patterns:
                with self.subTest(pattern=pattern):
                    self.assertIn(pattern, source)
        for needle in HIT_TAKEN:
            self.assertIn('"' + needle + '"', source)


if __name__ == "__main__":
    unittest.main()
