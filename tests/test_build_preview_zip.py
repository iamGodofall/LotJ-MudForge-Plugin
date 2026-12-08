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
            "LOTJ Companion/src/adapters/ui/lotj-scrapper-cockpit.lua": "src/adapters/ui/lotj-scrapper-cockpit.lua",
            "LOTJ Companion/src/adapters/ui/lotj-comms-hub.lua": "src/adapters/ui/lotj-comms-hub.lua",
            "LOTJ Companion/src/adapters/ui/lotj-ground-map.lua": "src/adapters/ui/lotj-ground-map.lua",
            "LOTJ Companion/src/adapters/ui/lotj-status-bar.lua": "src/adapters/ui/lotj-status-bar.lua",
            "LOTJ Companion/src/application/datapad.lua": "src/application/datapad.lua",
            "LOTJ Companion/src/domain/datapad.lua": "src/domain/datapad.lua",
            "LOTJ Companion/src/adapters/ui/lotj-datapad.lua": "src/adapters/ui/lotj-datapad.lua",
            "LOTJ Companion/src/domain/holocron-catalog.lua": "src/domain/holocron-catalog.lua",
            "LOTJ Companion/src/domain/holocron.lua": "src/domain/holocron.lua",
            "LOTJ Companion/src/application/holocron.lua": "src/application/holocron.lua",
            "LOTJ Companion/src/adapters/ui/lotj-holocron.lua": "src/adapters/ui/lotj-holocron.lua",
            "LOTJ Companion/src/adapters/ui/lotj-pad-host.lua": "src/adapters/ui/lotj-pad-host.lua",
            "LOTJ Companion/src/domain/tutorial.lua": "src/domain/tutorial.lua",
            "LOTJ Companion/src/application/tutorial.lua": "src/application/tutorial.lua",
            "LOTJ Companion/src/adapters/ui/lotj-tutorial.lua": "src/adapters/ui/lotj-tutorial.lua",
            "LOTJ Companion/src/application/settings-pad.lua": "src/application/settings-pad.lua",
            "LOTJ Companion/src/adapters/ui/lotj-settings-pad.lua": "src/adapters/ui/lotj-settings-pad.lua",
            "LOTJ Companion/src/domain/ui-colors.lua": "src/domain/ui-colors.lua",
            "LOTJ Companion/src/application/ui-colors.lua": "src/application/ui-colors.lua",
            "LOTJ Companion/src/application/chat-tabs.lua": "src/application/chat-tabs.lua",
            "LOTJ Companion/src/domain/chat-tabs.lua": "src/domain/chat-tabs.lua",
            "LOTJ Companion/src/adapters/ui/lotj-ui-font.lua": "src/adapters/ui/lotj-ui-font.lua",
            "LOTJ Companion/src/adapters/ui/lotj-icons.lua": "src/adapters/ui/lotj-icons.lua",
            "LOTJ Companion/src/adapters/ui/lotj-ui-kit.lua": "src/adapters/ui/lotj-ui-kit.lua",
            "LOTJ Companion/src/adapters/ui/lotj-window-dock.lua": "src/adapters/ui/lotj-window-dock.lua",
            "LOTJ Companion/src/domain/console-catalog.lua": "src/domain/console-catalog.lua",
            "LOTJ Companion/src/domain/command-form.lua": "src/domain/command-form.lua",
            "LOTJ Companion/src/application/station-console.lua": "src/application/station-console.lua",
            "LOTJ Companion/src/adapters/ui/lotj-station-console.lua": "src/adapters/ui/lotj-station-console.lua",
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
            "LOTJ Companion/src/domain/color-paste.lua": "src/domain/color-paste.lua",
            "LOTJ Companion/src/application/terminal-tools.lua": "src/application/terminal-tools.lua",
            "LOTJ Companion/src/domain/galaxy-systems.lua": "src/domain/galaxy-systems.lua",
            "LOTJ Companion/src/application/galaxy-map.lua": "src/application/galaxy-map.lua",
            "LOTJ Companion/src/domain/galaxy-markers.lua": "src/domain/galaxy-markers.lua",
            "LOTJ Companion/src/domain/ship-hud.lua": "src/domain/ship-hud.lua",
            "LOTJ Companion/src/domain/vitals-hud.lua": "src/domain/vitals-hud.lua",
            "LOTJ Companion/src/application/event-bus.lua": "src/application/event-bus.lua",
            "LOTJ Companion/src/adapters/gmcp/gmcp-bridge.lua": "src/adapters/gmcp/gmcp-bridge.lua",
            "LOTJ Companion/src/adapters/text/game-links.lua": "src/adapters/text/game-links.lua",
            "LOTJ Companion/src/adapters/host/plugin-file.lua": "src/adapters/host/plugin-file.lua",
            "LOTJ Companion/src/adapters/ui/lotj-launcher.lua": "src/adapters/ui/lotj-launcher.lua",
            "LOTJ Companion/src/adapters/ui/lotj-console-frames.lua": "src/adapters/ui/lotj-console-frames.lua",
            "LOTJ Companion/src/adapters/ui/lotj-console-skin.lua": "src/adapters/ui/lotj-console-skin.lua",
            "LOTJ Companion/src/domain/deck.lua": "src/domain/deck.lua",
            "LOTJ Companion/src/application/deck.lua": "src/application/deck.lua",
            "LOTJ Companion/src/adapters/ui/lotj-deck.lua": "src/adapters/ui/lotj-deck.lua",
            "LOTJ Companion/src/domain/cockpit.lua": "src/domain/cockpit.lua",
            "LOTJ Companion/src/adapters/ui/lotj-cockpit.lua": "src/adapters/ui/lotj-cockpit.lua",
            "LOTJ Companion/src/domain/skill-bar.lua": "src/domain/skill-bar.lua",
            "LOTJ Companion/src/domain/skill-bar-data.lua": "src/domain/skill-bar-data.lua",
            "LOTJ Companion/src/adapters/ui/lotj-graphics.lua": "src/adapters/ui/lotj-graphics.lua",
            "LOTJ Companion/src/domain/opponent-panel.lua": "src/domain/opponent-panel.lua",
            "LOTJ Companion/src/application/opponent-panel.lua": "src/application/opponent-panel.lua",
            "LOTJ Companion/src/adapters/ui/lotj-opponent.lua": "src/adapters/ui/lotj-opponent.lua",
            "LOTJ Companion/src/domain/combat-line.lua": "src/domain/combat-line.lua",
            "LOTJ Companion/src/domain/event-feed.lua": "src/domain/event-feed.lua",
            "LOTJ Companion/src/application/event-feed.lua": "src/application/event-feed.lua",
            "LOTJ Companion/src/adapters/ui/lotj-event-feed.lua": "src/adapters/ui/lotj-event-feed.lua",
            "LOTJ Companion/src/domain/comlinks.lua": "src/domain/comlinks.lua",
            "LOTJ Companion/src/application/comlinks.lua": "src/application/comlinks.lua",
            "LOTJ Companion/src/domain/i18n.lua": "src/domain/i18n.lua",
            "LOTJ Companion/src/domain/i18n-interpolate.lua": "src/domain/i18n-interpolate.lua",
            "LOTJ Companion/src/domain/locale-en.lua": "src/domain/locale-en.lua",
            "LOTJ Companion/src/domain/locale-pt-BR.lua": "src/domain/locale-pt-BR.lua",
            "LOTJ Companion/src/domain/pt-commands.lua": "src/domain/pt-commands.lua",
            "LOTJ Companion/src/domain/game-phrases.lua": "src/domain/game-phrases.lua",
            "LOTJ Companion/src/domain/protected-terms.lua": "src/domain/protected-terms.lua",
            "LOTJ Companion/src/application/speech-translation.lua": "src/application/speech-translation.lua",
            "LOTJ Companion/src/application/language.lua": "src/application/language.lua",
            "LOTJ Companion/src/domain/game-links.lua": "src/domain/game-links.lua",
            "LOTJ Companion/src/application/game-links.lua": "src/application/game-links.lua",
            "LOTJ Companion/src/domain/session-log.lua": "src/domain/session-log.lua",
            "LOTJ Companion/src/application/session-log.lua": "src/application/session-log.lua",
            "LOTJ Companion/src/domain/data-backlog.lua": "src/domain/data-backlog.lua",
            "LOTJ Companion/src/application/data-backlog.lua": "src/application/data-backlog.lua",
            "LOTJ Companion/src/domain/combat-stats.lua": "src/domain/combat-stats.lua",
            "LOTJ Companion/src/application/combat-stats.lua": "src/application/combat-stats.lua",
            "LOTJ Companion/src/domain/game-line.lua": "src/domain/game-line.lua",
            "LOTJ Companion/src/domain/room.lua": "src/domain/room.lua",
            "LOTJ Companion/src/domain/ground-mapper.lua": "src/domain/ground-mapper.lua",
            "LOTJ Companion/src/application/ground-mapper.lua": "src/application/ground-mapper.lua",
            "LOTJ Companion/src/domain/room-status.lua": "src/domain/room-status.lua",
            "LOTJ Companion/src/application/room-panel.lua": "src/application/room-panel.lua",
            "LOTJ Companion/src/adapters/ui/lotj-room-panel.lua": "src/adapters/ui/lotj-room-panel.lua",
            "LOTJ Companion/src/domain/holomap.lua": "src/domain/holomap.lua",
            "LOTJ Companion/src/domain/item-kind.lua": "src/domain/item-kind.lua",
            "LOTJ Companion/src/domain/starter-map.lua": "src/domain/starter-map.lua",
            "LOTJ Companion/src/application/holomap.lua": "src/application/holomap.lua",
            "LOTJ Companion/src/adapters/ui/lotj-holomap.lua": "src/adapters/ui/lotj-holomap.lua",
            "LOTJ Companion/src/domain/terminal-buffer.lua": "src/domain/terminal-buffer.lua",
            "LOTJ Companion/src/domain/command-outcome.lua": "src/domain/command-outcome.lua",
            "LOTJ Companion/src/adapters/ui/lotj-holocast.lua": "src/adapters/ui/lotj-holocast.lua",
            "LOTJ Companion/src/domain/game-tip.lua": "src/domain/game-tip.lua",
            "LOTJ Companion/src/adapters/text/status-output.lua": "src/adapters/text/status-output.lua",
            "LOTJ Companion/src/application/game-state.lua": "src/application/game-state.lua",
            "LOTJ Companion/src/domain/bot.lua": "src/domain/bot.lua",
            "LOTJ Companion/src/domain/autorepair.lua": "src/domain/autorepair.lua",
            "LOTJ Companion/src/domain/autoflight.lua": "src/domain/autoflight.lua",
            "LOTJ Companion/src/domain/autocargo.lua": "src/domain/autocargo.lua",
            "LOTJ Companion/src/domain/gmcp-log.lua": "src/domain/gmcp-log.lua",
            "LOTJ Companion/src/domain/deck-themes.lua": "src/domain/deck-themes.lua",
            "LOTJ Companion/src/adapters/text/character-output.lua": "src/adapters/text/character-output.lua",
            "LOTJ Companion/src/application/character.lua": "src/application/character.lua",
            "LOTJ Companion/src/domain/room-hints.lua": "src/domain/room-hints.lua",
            "LOTJ Companion/src/domain/command-words.lua": "src/domain/command-words.lua",
            "LOTJ Companion/src/application/hail.lua": "src/application/hail.lua",
            "LOTJ Companion/src/domain/hail.lua": "src/domain/hail.lua",
            "LOTJ Companion/src/application/quick-actions-tip.lua": "src/application/quick-actions-tip.lua",
            "LOTJ Companion/src/adapters/ui/lotj-canopy-art.lua": "src/adapters/ui/lotj-canopy-art.lua",
            "LOTJ Companion/src/adapters/ui/lotj-canopy-art-1.lua": "src/adapters/ui/lotj-canopy-art-1.lua",
            "LOTJ Companion/src/adapters/ui/lotj-canopy-art-2.lua": "src/adapters/ui/lotj-canopy-art-2.lua",
            "LOTJ Companion/src/application/automation.lua": "src/application/automation.lua",
            "LOTJ Companion/src/domain/prompt-info.lua": "src/domain/prompt-info.lua",
            "LOTJ Companion/src/application/bot.lua": "src/application/bot.lua",
            "LOTJ Companion/src/application/autorepair.lua": "src/application/autorepair.lua",
            "LOTJ Companion/src/application/autoflight.lua": "src/application/autoflight.lua",
            "LOTJ Companion/src/application/autocargo.lua": "src/application/autocargo.lua",
            "LOTJ Companion/src/domain/action-requirements.lua": "src/domain/action-requirements.lua",
            "LOTJ Companion/src/domain/requirements.lua": "src/domain/requirements.lua",
            "LOTJ Companion/src/application/terminal.lua": "src/application/terminal.lua",
            "LOTJ Companion/src/adapters/ui/lotj-terminal.lua": "src/adapters/ui/lotj-terminal.lua",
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
                # MudForge refuses an import with a module file over 1 MB or a plugin over 8 MB (guide 16.4).
                sizes = {info.filename: info.file_size for info in archive.infolist()}
                for member, size in sizes.items():
                    self.assertLess(size, 1_000_000, member + " is over MudForge's 1 MB module file limit")
                self.assertLess(sum(sizes.values()), 8_000_000, "the plugin is over MudForge's 8 MB limit")


if __name__ == "__main__":
    unittest.main()
