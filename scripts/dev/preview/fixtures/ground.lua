-- On the ground in a spaceport bay, with company and chat (Figma 19:1871).
return {
  title = "Ground · Docking Bay 94",
  calls = {
    { "vitals", { hp = { text = "1600/1600", pct = 100 }, move = { text = "979/1000", pct = 98 },
      force = { text = "210/400", pct = 52 } } },
    { "room", { name = "Docking Bay 94 | Mos Eisley", planet = "Tatooine",
      description = { "A wide hangar opens under a rusted dome. Fuel lines snake toward a",
        "battered YT-1300, its ramp lowered." },
      entities = { "Dock master Ruhn", "Kessa Vorr", 'YT-1300 "Lucky Dice"', "a fuel canister" },
      exits = { { dir = "north", name = "Spaceport corridor | Mos Eisley" }, { dir = "east", name = "Blast door" },
        { dir = "up", name = "Control tower" } } } },
    { "map", { area = "Mos Eisley Spaceport", floor = 2, floors = { 1, 2 }, current = 2, width = 80, height = 50,
      links = { { x1 = 20, y1 = 25, x2 = 40, y2 = 25 }, { x1 = 40, y1 = 25, x2 = 55, y2 = 17 } },
      trail = { { age = 1, x1 = 20, y1 = 25, x2 = 40, y2 = 25 } },
      nodes = { { num = 1, name = "Spaceport cantina", sx = 20, sy = 25 }, { num = 2, name = "Docking Bay 94", sx = 40, sy = 25 },
        { num = 3, name = "Customs office", sx = 55, sy = 17, up = true }, { num = 4, name = "Spaceport cantina", sx = 20, sy = 35 } } } },
  },
  lines = {
    { text = "Ruhn says, 'Bay fee is fifty credits, pilot.'",
      chat = { channel = "local", sender = "Ruhn", text = '"Bay fee is fifty credits, pilot."' } },
    { text = "Ruhn taps the terminal with a greasy finger." },
    { text = "You say 'Put it on the Lucky Dice's tab.'",
      chat = { channel = "local", sender = "you", text = '"Put it on the Lucky Dice\'s tab."' } },
    { text = "Varn tells you 'meet at bay 2 at dawn'", chat = { channel = "tell", sender = "Varn → you", text = "meet at bay 2 at dawn" } },
    { text = "\27[1;33mTwo troopers march in from the north corridor.\27[0m" },
    { text = "look ruhn", kind = "echo" },
  },
}
