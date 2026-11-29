-- GAL-02/03: Galaxy.Systems on the Galaxy tab and the system right-click menu.
return { name = "galaxy map: Galaxy.Systems, planet and route menu", run = function(t)
  t.post("lotj-scrapper-cockpit", "ready")
  t.gmcp("Galaxy.Systems", {
    ["Kuat Sector"] = { x = 5, y = -5, Kuat = { government = "The Empire" } },
    ["Corusca Sector"] = { x = 0, y = 0, Coruscant = { government = "The New Republic" } },
  })
  local map = t.last("lotj-scrapper-cockpit", "galaxy")
  t.eq(#map.systems, 2, "Galaxy.Systems replaces the public catalogue")
  t.check(map.systems[1].color ~= map.systems[2].color, "one colour per government")
  t.gmcp("Room.Info", { planet = "Kuat", name = "Landing Pad" })
  t.eq(t.last("lotj-scrapper-cockpit", "galaxy").planet, "Kuat", "the planet is marked")
  t.menu("lotj-scrapper-cockpit", "calc:Kuat Sector")
  t.eq(t.lastSend(), "calculate '5 -5'", "Calculate route")
  t.menu("lotj-scrapper-cockpit", "ai:Kuat")
  t.eq(t.lastSend(), 'showplanet "Kuat" ai', "planet AI")
end }
