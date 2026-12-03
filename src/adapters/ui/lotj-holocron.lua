-- lotj-holocron.lua
-- Holocron (ONB-03): every public help topic by category. A topic shows its
-- see-also links and two actions: IN-GAME HELP sends `help <word>`, OFFICIAL PAGE
-- prints a clickable link to the official help page in the terminal.
-- Only metadata is in the plugin; the help text is never copied.

-- Host port (QA-07): the DEV harness supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local registerCommand = host.registerCommand or registerCommand

local BODY = [==[
<div class="case">
  <div class="head" data-grip><span data-t="holocron.head"></span><span class="grip-lines"></span>
    <span class="dim-ink" id="where" data-t="holocron.where"></span></div>
  <div class="bezel"><div class="crt"><div class="screen" data-scroll>
    <div class="panes">
      <nav id="categories" class="list cats" data-scroll data-t-aria="holocron.categories"></nav>
      <div id="topics" class="list" data-scroll role="listbox" data-t-aria="holocron.topics"></div>
      <section id="detail" class="detail">
        <div id="d-cat" class="dim"></div>
        <div id="d-title" class="title" data-t="holocron.pick"></div>
        <div class="softs">
          <button class="soft" type="button" id="help" data-t-tip="holocron.help.tip" disabled data-t="holocron.help"></button>
          <button class="soft" type="button" id="page" data-t-tip="holocron.page.tip" disabled data-t="holocron.page"></button>
        </div>
        <div class="dim" data-t="holocron.see"></div>
        <div id="see" class="chips"></div>
        <div class="note" data-t="holocron.note"></div>
      </section>
    </div>
    <div id="readout" class="readout" aria-live="polite" data-t="holocron.ready"></div>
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
.panes{display:flex;gap:8px;flex:1;min-height:0;flex-wrap:wrap}
.list{display:flex;flex-direction:column;gap:2px;overflow:auto;max-height:300px;min-width:0}
.cats{flex:0 0 150px}
#topics{flex:1 1 170px;border-left:1px solid var(--ph-edge);padding-left:6px}
.detail{flex:1 1 200px;display:flex;flex-direction:column;gap:6px;border-left:1px solid var(--ph-edge);padding-left:8px;min-width:0}
.group{color:var(--ph-dim,#7f8f7a);font-size:10px;margin-top:4px}
.item{text-align:left;background:none;border:0;color:var(--ph);font:inherit;padding:1px 4px;cursor:pointer}
.item[aria-selected="true"]{background:var(--ph-edge);color:var(--ph-hi)}
.title{color:var(--ph-hi);font-size:14px;word-break:break-word}
.softs,.chips{display:flex;flex-wrap:wrap;gap:4px}
.readout{margin-top:auto;border-top:1px solid var(--ph-edge);padding-top:4px;color:var(--ph-hi)}
.readout.warn{color:#ffb13b}
.gap{flex:1}
]==]

local SCRIPT = [==[<script>
(function () {
  var $ = function (id) { return document.getElementById(id); };
  var readout = $("readout");

  function el(tag, cls, text) {
    var node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text !== undefined) node.textContent = text;
    if (tag === "button") node.type = "button";
    return node;
  }
  function say(text, warn) {
    readout.textContent = text;
    if (warn) readout.classList.add("warn"); else readout.classList.remove("warn");
  }
  function select(box, index) {
    Array.prototype.slice.call(box.children).forEach(function (child) {
      if (child.getAttribute("data-index") !== null)
        child.setAttribute("aria-selected", child.getAttribute("data-index") === String(index) ? "true" : "false");
    });
  }
  function item(label, index, event) {
    var button = el("button", "item", label);
    button.setAttribute("data-index", String(index));
    button.setAttribute("aria-selected", "false");
    button.addEventListener("click", function () { LotjUi.send(event, { index: index }); });
    return button;
  }

  function renderCategories(list, current) {
    var box = $("categories"), group = null;
    box.textContent = "";
    list.forEach(function (category) {
      if (category.group !== group) { group = category.group; box.appendChild(el("div", "group", group)); }
      box.appendChild(item(category.title + " · " + category.count, category.index, "category"));
    });
    select(box, current);
  }
  function renderTopics(message) {
    var box = $("topics");
    box.textContent = "";
    message.topics.forEach(function (topic) { box.appendChild(item(topic.topic, topic.index, "topic")); });
    select($("categories"), message.index);
  }
  function renderDetail(detail) {
    var see = $("see");
    see.textContent = "";
    $("help").disabled = !detail; $("page").disabled = !detail;
    if (!detail) {
      $("d-title").textContent = LotjI18n.t("holocron.pick"); $("d-cat").textContent = "";
      return;
    }
    $("d-title").textContent = detail.topic;
    $("d-cat").textContent = detail.categoryTitle;
    $("where").textContent = detail.categoryTitle + " · " + detail.topic;
    detail.seeAlso.forEach(function (link) {
      var chip = el("button", "soft", link.topic);
      chip.addEventListener("click", function () { LotjUi.send("topic", { index: link.index }); });
      see.appendChild(chip);
    });
    if (!detail.seeAlso.length) see.appendChild(el("span", "dim", LotjI18n.t("holocron.none")));
    select($("topics"), detail.index);
  }

  $("help").addEventListener("click", function () { LotjUi.send("help", {}); });
  $("page").addEventListener("click", function () { LotjUi.send("page", {}); });

  LotjOnMessage(function (message) {
    if (LotjUi.handle(message) || !message) return;
    if (message.event === "categories") renderCategories(message.list, message.current);
    else if (message.event === "category") renderTopics(message);
    else if (message.event === "topic") renderDetail(message.detail);
    else if (message.event === "sent") say(LotjI18n.t("holocron.sent", { command: message.command }));
    else if (message.event === "offline") say(LotjI18n.t("holocron.offline"), true);
    else if (message.event === "linked") say(LotjI18n.t("holocron.linked", { topic: message.topic }));
  });
  // A new language: Lua sends the lists and the open topic again.
  LotjI18n.onChange(function () { LotjUi.send("ready", {}); });
  LotjUi.bindWindow();
  LotjUi.send("ready", {});
})();
</script>]==]

-- ports: kit, font, theme, dock, position, aurebesh, newApp(publish) -> holocron use case
local function create(ports)
  local window
  local app = ports.newApp(function(message)
    if window then window.post(message) end
  end)
  window = ports.kit.window({
    name = "lotj-holocron", title = ports.kit.t("holocron.window"), label = ports.kit.t("holocron.label"),
    position = ports.position or { x = 60, y = 100 }, size = { width = 640, height = 440 },
    zIndex = 15, visible = false,
    font = ports.font, theme = ports.theme, css = CSS, body = BODY, script = SCRIPT, dock = ports.dock,
    aurebesh = ports.aurebesh,
    onMessage = function(event, data)
      if event == "ready" then
        app.ready()
      elseif event == "category" then
        app.openCategory(data.index)
      elseif event == "topic" then
        app.openTopic(data.index)
      elseif event == "help" then
        app.help()
      elseif event == "page" then
        app.official()
      end
      if event == "help" or event == "page" then focusPrompt() end
    end,
  })
  if not window then return nil end

  local function open(args)
    if ports.dock then ports.dock.remove(window.id) end
    window.show()
    app.find(args)
  end
  registerCommand("lotj-holocron", open, ports.kit.t("holocron.command"))
  return { id = window.id, show = window.show, open = open, script = window.script }
end

return { create = create }
