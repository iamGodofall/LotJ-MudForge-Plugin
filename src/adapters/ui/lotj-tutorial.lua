-- lotj-tutorial.lua
-- Guided tutorial (ONB-01): one step at a time with its buttons, Previous and
-- Next, SKIP (hide and remember) and FINISH (close). It never opens by
-- itself: the GUIDE launcher key or `lotj-tutorial` opens it where it stopped.

-- Host port (QA-07): the DEV harness supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local registerCommand = host.registerCommand or registerCommand
local hideWidget = host.hideWidget or hideWidget

local BODY = [==[
<div class="case">
  <div class="head" data-grip><span data-t="tutorial.head"></span><span class="grip-lines"></span>
    <span class="dim-ink"><span data-t="tutorial.step"></span> <b id="count">1/1</b></span></div>
  <div class="bezel"><div class="crt"><div class="screen" data-scroll>
    <div id="title" class="title"></div>
    <div id="dots" class="dots" aria-hidden="true"></div>
    <p id="text" class="text"></p>
    <div id="actions" class="softs"></div>
    <div id="readout" class="readout" aria-live="polite" data-t="tutorial.hint"></div>
    <div class="nav">
      <button class="soft" type="button" id="prev" data-t-tip="tutorial.prev.tip" data-t="tutorial.prev"></button>
      <button class="soft danger" type="button" id="skip" data-t-tip="tutorial.skip.tip" data-t="tutorial.skip"></button>
      <span class="grow"></span>
      <button class="soft" type="button" id="next" data-t-tip="tutorial.next.tip"></button>
      <button class="soft" type="button" id="finish" data-t-tip="tutorial.finish.tip" hidden data-t="tutorial.finish"></button>
    </div>
  </div></div></div>
  <div class="keys">
    <span class="gap"></span>
    <button class="key white" type="button" data-window="dock" data-t-tip="kit.dock.tip"><span class="lbl" data-t="kit.dock"></span><span class="well"><span class="cap"></span></span></button>
    <button class="key red" type="button" data-window="off" data-t-tip="kit.off.tip"><span class="lbl" data-t="kit.off"></span><span class="well"><span class="cap"></span></span></button>
  </div>
</div>
]==]

local CSS = [==[
.dim-ink{color:var(--hull-ink);font-size:10px}
.title{color:var(--ph-hi);font-size:15px;letter-spacing:.04em}
.dots{display:flex;gap:4px;margin:4px 0}
.dot{width:14px;height:4px;background:var(--ph-edge)}
.dot.on{background:var(--ph-hi)}
.text{margin:4px 0 8px;line-height:1.45;color:var(--ph)}
.softs{display:flex;flex-wrap:wrap;gap:6px}
.soft.done::after{content:" ✓"}
.readout{margin-top:auto;border-top:1px solid var(--ph-edge);padding-top:4px;color:var(--ph-dim,#7f8f7a);font-size:11px}
.readout.warn{color:#ffb13b}
.nav{display:flex;gap:6px;align-items:center;margin-top:6px}
.grow,.gap{flex:1}
]==]

local SCRIPT = [==[<script>
(function () {
  var $ = function (id) { return document.getElementById(id); };

  function el(tag, cls, text) {
    var node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text !== undefined) node.textContent = text;
    if (tag === "button") node.type = "button";
    return node;
  }
  function say(text, warn) {
    $("readout").textContent = text;
    if (warn) $("readout").classList.add("warn"); else $("readout").classList.remove("warn");
  }

  function render(step) {
    $("count").textContent = step.index + "/" + step.total;
    $("title").textContent = step.title;
    $("text").textContent = step.body;
    var dots = $("dots");
    dots.textContent = "";
    for (var i = 1; i <= step.total; i++) dots.appendChild(el("span", i <= step.index ? "dot on" : "dot"));
    var box = $("actions");
    box.textContent = "";
    step.actions.forEach(function (action, index) {
      var button = el("button", action.tried ? "soft done" : "soft", action.label);
      button.addEventListener("click", function () { LotjUi.send("act", { index: index + 1 }); });
      box.appendChild(button);
    });
    $("prev").disabled = step.first;
    $("next").textContent = LotjI18n.t(step.first ? "tutorial.start" : "tutorial.next");
    $("next").hidden = step.last;
    $("finish").hidden = !step.last;
    $("skip").hidden = step.last;
  }

  $("prev").addEventListener("click", function () { LotjUi.send("prev", {}); });
  $("next").addEventListener("click", function () { LotjUi.send("next", {}); });
  $("skip").addEventListener("click", function () { LotjUi.send("skip", {}); });
  $("finish").addEventListener("click", function () { LotjUi.send("finish", {}); });

  LotjOnMessage(function (message) {
    if (LotjUi.handle(message) || !message) return;
    if (message.event === "step") render(message.step);
    else if (message.event === "offline") say(LotjI18n.t("tutorial.offline"), true);
  });
  // A new language: Lua sends the step again, in it.
  LotjI18n.onChange(function () { LotjUi.send("ready", {}); });
  LotjUi.bindWindow();
  LotjUi.send("ready", {});
})();
</script>]==]

-- ports: kit, font, theme, dock, position, aurebesh,
--        newApp({ publish, show, hide }) -> tutorial use case
local function create(ports)
  local window
  local function show()
    if not window then return end
    if ports.dock then ports.dock.remove(window.id) end
    window.show()
  end
  local app = ports.newApp({
    publish = function(message) if window then window.post(message) end end,
    show = show,
    -- UI-16: a pad inside the deck hides through its own handle.
    hide = function()
      if window and window.hide then window.hide() elseif window then hideWidget(window.id) end
    end,
  })
  window = ports.kit.window({
    name = "lotj-tutorial", title = ports.kit.t("tutorial.window"), label = ports.kit.t("tutorial.label"),
    position = ports.position or { x = 120, y = 80 }, size = { width = 520, height = 340 },
    zIndex = 25, visible = false,
    font = ports.font, theme = ports.theme, css = CSS, body = BODY, script = SCRIPT, dock = ports.dock,
    aurebesh = ports.aurebesh,
    onMessage = function(event, data)
      if event == "ready" then
        app.ready()
      elseif event == "next" then
        app.move(1)
      elseif event == "prev" then
        app.move(-1)
      elseif event == "skip" then
        app.skip()
      elseif event == "finish" then
        app.finish()
      elseif event == "act" then
        app.act(data.index)
      end
    end,
  })
  if not window then return nil end

  registerCommand("lotj-tutorial", app.resume, ports.kit.t("tutorial.command"))
  return { id = window.id, start = app.start, open = function() app.resume() end, script = window.script }
end

return { create = create }
