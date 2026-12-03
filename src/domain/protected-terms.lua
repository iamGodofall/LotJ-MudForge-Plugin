-- I18N-05: words the on-device translator never touches (src/adapters/ui/lotj-terminal.lua
-- masks them before translating). keep: Star Wars and LotJ terms a player types
-- as keywords or reads as names, held as written both ways; capitalised words in
-- the middle of a sentence (players, ships, NPCs, planets) are kept by the page
-- without being listed. pt: from Portuguese, a Star Wars word sent as its
-- English (case counts: "Força" is the Force, "força" strength). chat: a pt-BR
-- chat abbreviation read as the plain word before translating ("kkk" and "rs"
-- become "haha" in the page).
local keep = {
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

local pt = {
  ["República"] = "Republic", ["Nova República"] = "New Republic", ["Império"] = "Empire",
  ["Força"] = "Force", ["Lado Sombrio"] = "Dark Side", ["lado sombrio"] = "dark side",
  ["hiperpropulsor"] = "hyperdrive", ["hiperespaço"] = "hyperspace", ["espaçoporto"] = "spaceport",
  ["droide"] = "droid", ["droides"] = "droids", ["dróide"] = "droid", ["dróides"] = "droids",
  ["sabre de luz"] = "lightsaber", ["sabres de luz"] = "lightsabers",
  ["caçador de recompensas"] = "bounty hunter", ["caçadores de recompensas"] = "bounty hunters",
}

local chat = {
  ["tô"] = "estou", ["to"] = "estou", ["tá"] = "está", ["pra"] = "para", ["pro"] = "para o",
  ["vc"] = "você", ["vcs"] = "vocês", ["bora"] = "vamos", ["blz"] = "beleza", ["vlw"] = "valeu",
  ["pq"] = "porque", ["tb"] = "também", ["tbm"] = "também", ["msm"] = "mesmo", ["cmg"] = "comigo",
  ["mto"] = "muito", ["mt"] = "muito", ["qdo"] = "quando", ["hj"] = "hoje", ["agr"] = "agora",
}

return { keep = keep, pt = pt, chat = chat }
