-- REL-02: the public author of both plugin tables is "Sympath".
local function author(path)
  local text = assert(io.open(path)):read("*a")
  return text:match('\nplugin%s*=%s*{.-author%s*=%s*"([^"]*)"')
end
assert(author("src/lotj.lua") == "Sympath", "release plugin author")
assert(author("dev/main.lua") == "Sympath", "DEV plugin author")
print("plugin_metadata_spec: ok")
