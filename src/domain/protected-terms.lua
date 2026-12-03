-- I18N-05: words the on-device translator never touches, in either direction
-- (src/adapters/ui/lotj-terminal.lua masks them before translating). Star Wars
-- and LotJ terms a player types as keywords or reads as names; capitalised
-- words in the middle of a sentence (players, ships, NPCs, planets) are kept
-- by the page without being listed here.
return {
  -- peoples and orders
  "Jedi", "Sith", "Wookiee", "Wookiees", "Twi'lek", "Twi'leks", "Rodian", "Rodians", "Trandoshan", "Hutt", "Hutts",
  "Ewok", "Ewoks", "Mon Calamari", "Bothan", "Zabrak", "Duros", "Gamorrean", "Mandalorian", "Mandalorians",
  -- things a player names in commands
  "lightsaber", "lightsabers", "blaster", "blasters", "vibroblade", "vibro-blade", "comlink", "comlinks", "datapad",
  "holocron", "hyperdrive", "hyperspace", "bacta", "speeder", "landspeeder", "swoop", "starfighter", "freighter",
  "X-wing", "Y-wing", "A-wing", "B-wing", "TIE", "astromech",
  -- places and powers
  "Coruscant", "Tatooine", "Kashyyyk", "Corellia", "Naboo", "Hoth", "Endor", "Kuat", "Bespin", "Dantooine", "Yavin",
  "Nar Shaddaa", "Mos Eisley", "Ord Mantell", "Mon Cala", "Ryloth", "Mandalore", "Kessel", "Alderaan",
  "the Force", "Republic", "New Republic", "Empire", "Imperial", "CommNet", "Holonet",
}
