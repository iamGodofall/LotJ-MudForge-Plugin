-- Opponent panel use case (HUD-04). Ports: enemy(packet) (vitals-hud), rules
-- (opponent-panel), publish(view), show()/hide() for the widget, send(command).
-- The panel shows when an opponent appears and hides when it leaves.

local function new(deps)
  local rules = deps.rules
  local current = rules.view(nil)

  local app = {}

  function app.observe(packet)
    local view = rules.view(deps.enemy(packet))
    if view.visible ~= current.visible then
      if view.visible then deps.show() else deps.hide() end
    end
    current = view
    deps.publish(view)
  end

  function app.refresh() deps.publish(current) end

  function app.reset() app.observe(nil) end

  -- action(id): sends the listed command while an opponent is shown.
  function app.action(id)
    local command = current.visible and rules.command(id)
    if not command then return false end
    return deps.send(command) == true
  end

  return app
end

return { new = new }
