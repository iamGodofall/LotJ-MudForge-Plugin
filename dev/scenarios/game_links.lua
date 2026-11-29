-- ONB-04: a datanet line through the real trigger engine comes back as a link.
return { name = "game links: datanet and changes lines become links", run = function(t)
  local before = #t.links()
  t.feed({ "Visit haven:/news/ today.", "( 12) Fixed hyperdrive on Kuat by Admin" }, function()
    local links = t.links()
    t.eq(#links - before, 2, "two links")
    t.eq(links[before + 1].action, "datanet haven:/news/", "datanet")
    t.eq(links[before + 2].action, "changes 12", "changes")
    t.eq(#t.sends(), 0, "links send only when clicked")
  end)
end }
