"""Regression tests for the native LOTJ plugin-only ZIP."""

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import zipfile


ROOT = Path(__file__).resolve().parents[1]
BUILDER = ROOT / "scripts/build_preview_zip.py"


class PreviewZipTests(unittest.TestCase):
    def test_project_archive_has_only_exact_runtime_files(self):
        expected = {
            "LOTJ Companion.lua": "src/lotj.lua",
            "LOTJ Companion/src/application/scrapper-cockpit.lua": "src/application/scrapper-cockpit.lua",
            "LOTJ Companion/src/application/target-cockpit.lua": "src/application/target-cockpit.lua",
            "LOTJ Companion/src/domain/chat-line.lua": "src/domain/chat-line.lua",
            "LOTJ Companion/src/domain/public-galaxy.lua": "src/domain/public-galaxy.lua",
            "LOTJ Companion/src/domain/radar-scan.lua": "src/domain/radar-scan.lua",
            "LOTJ Companion/src/domain/ship-position.lua": "src/domain/ship-position.lua",
            "LOTJ Companion/src/domain/target-lock.lua": "src/domain/target-lock.lua",
            "LOTJ Companion/src/widgets/lotj-scrapper-cockpit.lua": "src/widgets/lotj-scrapper-cockpit.lua",
            "LOTJ Companion/src/widgets/lotj-comms-hub.lua": "src/widgets/lotj-comms-hub.lua",
            "LOTJ Companion/src/widgets/lotj-ground-map.lua": "src/widgets/lotj-ground-map.lua",
            "LOTJ Companion/src/widgets/lotj-status-bar.lua": "src/widgets/lotj-status-bar.lua",
            "LOTJ Companion/src/application/datapad.lua": "src/application/datapad.lua",
            "LOTJ Companion/src/domain/datapad.lua": "src/domain/datapad.lua",
            "LOTJ Companion/src/widgets/lotj-datapad.lua": "src/widgets/lotj-datapad.lua",
            "LOTJ Companion/src/domain/holocron-catalog.lua": "src/domain/holocron-catalog.lua",
            "LOTJ Companion/src/domain/holocron.lua": "src/domain/holocron.lua",
            "LOTJ Companion/src/application/holocron.lua": "src/application/holocron.lua",
            "LOTJ Companion/src/widgets/lotj-holocron.lua": "src/widgets/lotj-holocron.lua",
            "LOTJ Companion/src/domain/tutorial.lua": "src/domain/tutorial.lua",
            "LOTJ Companion/src/application/tutorial.lua": "src/application/tutorial.lua",
            "LOTJ Companion/src/widgets/lotj-tutorial.lua": "src/widgets/lotj-tutorial.lua",
            "LOTJ Companion/src/widgets/lotj-ui-font.lua": "src/widgets/lotj-ui-font.lua",
            "LOTJ Companion/src/widgets/lotj-ui-kit.lua": "src/widgets/lotj-ui-kit.lua",
            "LOTJ Companion/src/widgets/lotj-window-dock.lua": "src/widgets/lotj-window-dock.lua",
            "LOTJ Companion/src/domain/console-catalog.lua": "src/domain/console-catalog.lua",
            "LOTJ Companion/src/domain/command-form.lua": "src/domain/command-form.lua",
            "LOTJ Companion/src/application/station-console.lua": "src/application/station-console.lua",
            "LOTJ Companion/src/widgets/lotj-station-console.lua": "src/widgets/lotj-station-console.lua",
            "LOTJ Companion/src/domain/live-readout.lua": "src/domain/live-readout.lua",
            "LOTJ Companion/src/application/live-readout.lua": "src/application/live-readout.lua",
            "LOTJ Companion/src/domain/settings.lua": "src/domain/settings.lua",
            "LOTJ Companion/src/application/settings.lua": "src/application/settings.lua",
            "LOTJ Companion/src/application/gmcp-support.lua": "src/application/gmcp-support.lua",
            "LOTJ Companion/src/domain/flight-events.lua": "src/domain/flight-events.lua",
            "LOTJ Companion/src/application/flight-status.lua": "src/application/flight-status.lua",
            "LOTJ Companion/src/domain/flight-gates.lua": "src/domain/flight-gates.lua",
            "LOTJ Companion/src/domain/keybinds.lua": "src/domain/keybinds.lua",
            "LOTJ Companion/src/application/keybinds.lua": "src/application/keybinds.lua",
            "LOTJ Companion/src/domain/gradient.lua": "src/domain/gradient.lua",
            "LOTJ Companion/src/application/terminal-tools.lua": "src/application/terminal-tools.lua",
            "LOTJ Companion/src/domain/galaxy-systems.lua": "src/domain/galaxy-systems.lua",
            "LOTJ Companion/src/application/galaxy-map.lua": "src/application/galaxy-map.lua",
            "LOTJ Companion/src/domain/galaxy-markers.lua": "src/domain/galaxy-markers.lua",
            "LOTJ Companion/src/domain/ship-hud.lua": "src/domain/ship-hud.lua",
            "LOTJ Companion/src/domain/vitals-hud.lua": "src/domain/vitals-hud.lua",
            "LOTJ Companion/src/application/event-bus.lua": "src/application/event-bus.lua",
            "LOTJ Companion/src/domain/opponent-panel.lua": "src/domain/opponent-panel.lua",
            "LOTJ Companion/src/application/opponent-panel.lua": "src/application/opponent-panel.lua",
            "LOTJ Companion/src/widgets/lotj-opponent.lua": "src/widgets/lotj-opponent.lua",
            "LOTJ Companion/src/domain/combat-line.lua": "src/domain/combat-line.lua",
            "LOTJ Companion/src/domain/event-feed.lua": "src/domain/event-feed.lua",
            "LOTJ Companion/src/application/event-feed.lua": "src/application/event-feed.lua",
            "LOTJ Companion/src/widgets/lotj-event-feed.lua": "src/widgets/lotj-event-feed.lua",
            "LOTJ Companion/src/domain/comlinks.lua": "src/domain/comlinks.lua",
            "LOTJ Companion/src/application/comlinks.lua": "src/application/comlinks.lua",
            "LOTJ Companion/src/domain/game-links.lua": "src/domain/game-links.lua",
            "LOTJ Companion/src/application/game-links.lua": "src/application/game-links.lua",
            "LOTJ Companion/src/domain/session-log.lua": "src/domain/session-log.lua",
            "LOTJ Companion/src/application/session-log.lua": "src/application/session-log.lua",
            "LOTJ Companion/src/domain/combat-stats.lua": "src/domain/combat-stats.lua",
            "LOTJ Companion/src/application/combat-stats.lua": "src/application/combat-stats.lua",
            "LOTJ Companion/src/domain/game-line.lua": "src/domain/game-line.lua",
            "LOTJ Companion/src/domain/room.lua": "src/domain/room.lua",
            "LOTJ Companion/src/domain/ground-mapper.lua": "src/domain/ground-mapper.lua",
            "LOTJ Companion/src/application/ground-mapper.lua": "src/application/ground-mapper.lua",
            "LOTJ Companion/src/domain/room-status.lua": "src/domain/room-status.lua",
            "LOTJ Companion/src/application/room-panel.lua": "src/application/room-panel.lua",
            "LOTJ Companion/src/widgets/lotj-room-panel.lua": "src/widgets/lotj-room-panel.lua",
        }
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "preview.zip"
            result = subprocess.run(
                [sys.executable, str(BUILDER), str(output)],
                cwd=tmp, capture_output=True, text=True,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            with zipfile.ZipFile(output) as archive:
                self.assertCountEqual(archive.namelist(), expected)
                self.assertIsNone(archive.testzip())
                for member, source in expected.items():
                    with self.subTest(member=member):
                        self.assertEqual(archive.read(member), (ROOT / source).read_bytes())


if __name__ == "__main__":
    unittest.main()
