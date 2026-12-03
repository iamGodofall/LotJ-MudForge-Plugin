-- lotj-datapad.lua
-- Datapad device (DATA-01, design "Datapad · files (device)"): a physical
-- datapad window drawn with the UI kit. Every key sends one datamem/datastat
-- command through the datapad use case. Game replies stay in the main window:
-- their format is not known without a live session, so nothing is faked here.

-- Host port (QA-07): a plugin cannot reassign MudForge API names, so the DEV
-- harness (dev/harness.lua) supplies recorders through LotjHost. Release: nil.
local host = LotjHost or {}
local registerCommand = host.registerCommand or registerCommand

local BODY = [==[
<div class="case">
  <div class="head" data-grip><span data-t="datapad.head"></span><span class="grip-lines"></span>
    <span class="dim-ink"><span data-t="datapad.slot"></span> <b id="slot-head">1</b></span></div>
  <div class="bezel"><div class="crt"><div class="screen" data-scroll>
    <div class="tabs" role="tablist">
      <button class="tab" type="button" role="tab" data-tab="files" data-t-tip="datapad.tab.files.tip" aria-selected="true" data-t="datapad.tab.files"></button>
      <button class="tab" type="button" role="tab" data-tab="inbox" data-t-tip="datapad.tab.inbox.tip" aria-selected="false" data-t="datapad.tab.inbox"></button>
      <button class="tab" type="button" role="tab" data-tab="disks" data-t-tip="datapad.tab.disks.tip" aria-selected="false" data-t="datapad.tab.disks"></button>
      <button class="tab" type="button" role="tab" data-tab="security" data-t-tip="datapad.tab.security.tip" aria-selected="false" data-t="datapad.tab.security"></button>
      <button class="tab" type="button" role="tab" data-tab="status" data-t-tip="datapad.tab.status.tip" aria-selected="false" data-t="datapad.tab.status"></button>
      <span class="grow"></span>
      <label class="dim"><span data-t="datapad.slot"></span> <input id="slot" data-t-tip="datapad.slot.tip" class="field num" inputmode="numeric" value="1" data-t-aria="datapad.slot.aria"></label>
    </div>

    <section data-panel="files" class="cols">
      <div class="col">
        <div class="dim"># <span data-t="datapad.slot"></span> <b class="slot-label">1</b> · <span data-t="datapad.file"></span></div>
        <div class="softs">
          <button class="soft" type="button" data-act="view" data-t-tip="datapad.view.tip" data-t="datapad.view"></button>
          <button class="soft" type="button" data-act="write" data-t-tip="datapad.write.tip" data-t="datapad.write"></button>
          <button class="soft" type="button" data-act="send" data-t-tip="datapad.send.tip" data-t="datapad.send"></button>
          <button class="soft" type="button" data-act="download" data-t-tip="datapad.download.tip" data-t="datapad.download"></button>
          <button class="soft" type="button" data-act="eject" data-t-tip="datapad.eject.tip" data-t="datapad.eject"></button>
          <button class="soft danger" type="button" data-act="delete" data-t-tip="datapad.delete.tip" data-t="datapad.delete"></button>
        </div>
        <div class="row"><span class="dim" data-t="datapad.target"></span><input id="target" data-t-tip="datapad.target.tip" class="field" data-t-aria="datapad.target.aria">
          <button class="soft" type="button" data-act="show" data-t-tip="datapad.show.tip" data-arg="target" data-t="datapad.show"></button></div>
        <div class="row"><span class="dim" data-t="datapad.amount"></span><input id="amount" data-t-tip="datapad.amount.tip" class="field num" placeholder="1" data-t-aria="datapad.amount.aria">
          <button class="soft" type="button" data-act="copy" data-t-tip="datapad.copy.tip" data-arg="amount" data-t="datapad.copy"></button></div>
        <div class="note" data-t="datapad.files.note"></div>
      </div>
      <div class="col">
        <div class="dim"><span data-t="datapad.compose"></span> · <span data-t="datapad.slot"></span> <b class="slot-label">1</b></div>
        <div class="row"><span class="dim" data-t="datapad.to"></span><input id="to" data-t-tip="datapad.to.tip" class="field" data-t-aria="datapad.to.aria">
          <button class="soft" type="button" data-act="to" data-t-tip="datapad.set.to.tip" data-arg="text" data-input="to" data-t="datapad.set"></button></div>
        <div class="row"><span class="dim" data-t="datapad.from"></span><input id="from" data-t-tip="datapad.from.tip" class="field" data-t-aria="datapad.from.aria">
          <button class="soft" type="button" data-act="from" data-t-tip="datapad.set.from.tip" data-arg="text" data-input="from" data-t="datapad.set"></button></div>
        <div class="row"><span class="dim" data-t="datapad.subject"></span><input id="subject" data-t-tip="datapad.subject.tip" class="field" data-t-aria="datapad.subject.aria">
          <button class="soft" type="button" data-act="subject" data-t-tip="datapad.set.subject.tip" data-arg="text" data-input="subject" data-t="datapad.set"></button></div>
        <button class="soft wide" type="button" data-act="new" data-t-tip="datapad.new.tip" data-t="datapad.new"></button>
        <div class="note" data-t="datapad.compose.note"></div>
      </div>
    </section>
    <section data-panel="inbox" hidden>
      <button class="soft" type="button" data-act="receive" data-t-tip="datapad.receive.tip" data-t="datapad.receive"></button>
      <div class="note" data-t="datapad.inbox.note"></div>
    </section>
    <section data-panel="disks" hidden>
      <div class="row"><span class="dim" data-t="datapad.keyword"></span><input id="keyword" data-t-tip="datapad.keyword.tip" class="field" data-t-aria="datapad.keyword.aria">
        <button class="soft" type="button" data-act="load" data-t-tip="datapad.load.tip" data-arg="keyword" data-t="datapad.load"></button></div>
      <div class="note" data-t="datapad.disks.note"></div>
    </section>
    <section data-panel="security" hidden>
      <button class="soft" type="button" data-act="setbiometrics" data-t-tip="datapad.setbiometrics.tip" data-t="datapad.setbiometrics"></button>
      <div class="note" data-t="datapad.security.note"></div>
    </section>
    <section data-panel="status" hidden>
      <button class="soft" type="button" data-act="datastat" data-t-tip="datapad.datastat.tip" data-t="datapad.datastat"></button>
      <div class="note" data-t="datapad.status.note"></div>
    </section>
    <div id="readout" class="readout" aria-live="polite" data-t="datapad.ready"></div>
  </div></div></div>
  <div class="keys">
    <button class="key amber" type="button" data-step="-1" data-t-tip="datapad.key.prev.tip"><span class="lbl" data-t="datapad.key.prev"></span><span class="well"><span class="cap"></span></span></button>
    <button class="key amber" type="button" data-step="1" data-t-tip="datapad.key.next.tip"><span class="lbl" data-t="datapad.key.next"></span><span class="well"><span class="cap"></span></span></button>
    <button class="key green" type="button" data-act="view" data-t-tip="datapad.view.tip"><span class="lbl" data-t="datapad.key.open"></span><span class="well"><span class="cap"></span></span></button>
    <button class="key blue" type="button" data-act="receive" data-t-tip="datapad.receive.tip"><span class="lbl" data-t="datapad.key.receive"></span><span class="well"><span class="cap"></span></span></button>
    <button class="key white" type="button" data-goto="disks" data-t-tip="datapad.tab.disks.tip"><span class="lbl" data-t="datapad.key.load"></span><span class="well"><span class="cap"></span></span></button>
    <span class="gap"></span>
    <button class="key white" type="button" data-window="dock" data-t-tip="kit.dock.tip"><span class="lbl" data-t="kit.dock"></span><span class="well"><span class="cap"></span></span></button>
    <button class="key red" type="button" data-window="off" data-t-tip="kit.off.tip"><span class="lbl" data-t="kit.off"></span><span class="well"><span class="cap"></span></span></button>
  </div>
</div>
]==]

local CSS = [==[
.dim-ink{color:var(--hull-ink);font-size:10px}
.cols{display:flex;flex-wrap:wrap;gap:10px}
.col{flex:1 1 220px;display:flex;flex-direction:column;gap:5px;min-width:0}
.col+.col{border-left:1px solid var(--ph-edge);padding-left:10px}
.softs{display:flex;flex-wrap:wrap;gap:4px}
.row{display:flex;align-items:center;gap:5px}
.row .dim{width:56px;flex:none}
.row .field{flex:1}
.num{width:44px;flex:none!important}
.wide{align-self:flex-start;padding:5px 14px}
section{display:flex;flex-direction:column;gap:6px}
.readout{margin-top:auto;border-top:1px solid var(--ph-edge);padding-top:4px;color:var(--ph-hi)}
.readout.warn{color:#ffb13b}
.gap{width:18px}
]==]

local SCRIPT = [==[<script>
(function () {
  var slotInput = document.getElementById("slot");
  var readout = document.getElementById("readout");
  var current = 1;

  function all(selector) { return Array.prototype.slice.call(document.querySelectorAll(selector)); }
  function say(text, warn) {
    readout.textContent = text;
    if (warn) readout.classList.add("warn"); else readout.classList.remove("warn");
  }
  // label(action): the key's own (translated) text; fieldName(id): the field's
  // translated name, or the id for a value with no field on the page.
  function label(action) { return LotjI18n.t("datapad." + action).toUpperCase(); }
  function fieldName(id) {
    var name = all('[data-t="datapad.' + id + '"]')[0];
    return (name ? name.textContent : String(id)).toUpperCase();
  }
  function disarm() { all(".armed").forEach(function (el) { el.classList.remove("armed"); }); }
  function showTab(name) {
    all("[data-tab]").forEach(function (tab) {
      tab.setAttribute("aria-selected", tab.getAttribute("data-tab") === name ? "true" : "false");
    });
    all("[data-panel]").forEach(function (panel) { panel.hidden = panel.getAttribute("data-panel") !== name; });
  }
  function setSlot(slot) {
    current = slot;
    slotInput.value = String(slot);
    document.getElementById("slot-head").textContent = String(slot);
    all(".slot-label").forEach(function (el) { el.textContent = String(slot); });
  }

  all("[data-tab]").forEach(function (tab) {
    tab.addEventListener("click", function () { showTab(tab.getAttribute("data-tab")); });
  });
  all("[data-goto]").forEach(function (key) {
    key.addEventListener("click", function () {
      showTab(key.getAttribute("data-goto"));
      document.getElementById("keyword").focus();
    });
  });
  all("[data-step]").forEach(function (key) {
    key.addEventListener("click", function () { LotjUi.send("step", { delta: Number(key.getAttribute("data-step")) }); });
  });
  all("[data-act]").forEach(function (button) {
    button.addEventListener("click", function () {
      var args = {};
      var arg = button.getAttribute("data-arg");
      if (arg) args[arg] = document.getElementById(button.getAttribute("data-input") || arg).value;
      LotjUi.send("command", { action: button.getAttribute("data-act"), args: args });
    });
  });
  slotInput.addEventListener("change", function () { LotjUi.send("select", { slot: slotInput.value }); });

  LotjOnMessage(function (message) {
    if (LotjUi.handle(message) || !message) return;
    if (message.event === "slot") {
      setSlot(message.slot); disarm();
    } else if (message.event === "confirm") {
      disarm();
      all('[data-act="' + message.action + '"]').forEach(function (el) { el.classList.add("armed"); });
      say(LotjI18n.t("datapad.again", { action: label(message.action), command: message.command }), true);
    } else if (message.event === "sent") {
      disarm(); all(".field.invalid").forEach(function (el) { el.classList.remove("invalid"); });
      say(LotjI18n.t("datapad.sent", { command: message.command }));
    } else if (message.event === "invalid") {
      disarm();
      var field = document.getElementById(message.field);
      if (field) { field.classList.add("invalid"); field.focus(); }
      if (message.field === "slot") setSlot(current);
      say(LotjI18n.t("datapad.check", { field: fieldName(message.field) }), true);
    } else if (message.event === "offline") {
      disarm(); say(LotjI18n.t("datapad.offline"), true);
    }
  });
  LotjUi.bindWindow();
  LotjUi.send("ready", {});
})();
</script>]==]

-- ports: kit, font, theme, dock, position, newApp(publish) -> datapad use case
local function create(ports)
  local window
  local app = ports.newApp(function(message)
    if window then window.post(message) end
  end)
  window = ports.kit.window({
    name = "lotj-datapad", title = ports.kit.t("datapad.window"), label = ports.kit.t("datapad.label"),
    position = ports.position or { x = 20, y = 60 }, size = { width = 600, height = 470 },
    zIndex = 15, visible = false,
    font = ports.font, theme = ports.theme, css = CSS, body = BODY, script = SCRIPT, dock = ports.dock,
    aurebesh = ports.aurebesh,
    onMessage = function(event, data)
      if event == "ready" then
        window.post({ event = "slot", slot = app.slot() })
      elseif event == "command" then
        app.run(data.action, data.args)
      elseif event == "select" then
        app.select(data.slot)
      elseif event == "step" then
        app.step(data.delta)
      end
    end,
  })
  if not window then return nil end

  registerCommand("lotj-datapad", function()
    if ports.dock then ports.dock.remove(window.id) end
    window.show()
  end, ports.kit.t("datapad.command"))
  return window
end

return { create = create }
