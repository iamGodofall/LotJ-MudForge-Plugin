-- lotj-terminal.lua
-- Own terminal: a console window with the game's scrollback (ANSI colours
-- parsed in the page: 16, 256 and truecolour), its own command input and
-- history on up/down. It replaces MudForge's terminal while the own_terminal
-- setting is on. Lines come from the use case (src/application/terminal.lua)
-- in batches; each has an id so the room panel can take back a description
-- it recognises only after Room.Info. Lines a "line" subscriber hides never
-- reach it.

local BODY = [==[
<div class="case term">
  <div class="head"><span>TERMINAL</span><span class="grip-lines"></span></div>
  <div class="bezel"><div class="crt">
    <div id="term-out" class="term-out" role="log" aria-live="off"></div>
    <div class="term-in"><span class="term-caret">&gt;</span><input id="term-input" class="field grow" type="text" autocomplete="off" spellcheck="false" aria-label="Command"></div>
  </div></div>
</div>
]==]

local CSS = [==[
.term{padding:6px 10px 8px;gap:6px}
.term-out{flex:1;min-height:0;overflow-y:auto;overflow-x:hidden;padding:6px 9px;
  font:13px/1.25 "Fixedsys","Share Tech Mono",Consolas,"Courier New",monospace;user-select:text}
.term-out .line{white-space:pre-wrap;word-break:break-all;min-height:1.25em}
.term-out .echo{color:var(--ph-dim)}
.term-in{display:flex;align-items:center;gap:6px;padding:4px 8px 6px;border-top:1px solid var(--ph-edge)}
.term-caret{color:var(--ph-hi)}
.term-in .field{font-size:13px;padding:3px 6px}
]==]

local SCRIPT = [==[<script>
var LotjTerm = (function () {
  var LIMIT = 2000;
  // The LOTJ console terminal palette (src/lotj.lua LOTJ_THEME.terminalColors).
  var PALETTE = ["#0d140a", "#ff5a45", "#8ff06a", "#ffb13b", "#5aa8ff", "#d58cff", "#5fe3d8", "#c8d8b8",
    "#5c6b52", "#ff8a78", "#c8ff8a", "#ffd27a", "#8cc4ff", "#e7b2ff", "#9ff3ea", "#f0ffe0"];
  var FOREGROUND = "#a8e86a", BACKGROUND = "#070a05";
  var STEPS = [0, 95, 135, 175, 215, 255];
  // CSI (any final letter), OSC (ended by BEL or ST) and two-character escapes.
  var ESCAPES = /\x1b\[([0-9;]*)([A-Za-z])|\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)?|\x1b[@-Z\\-_=>]/g;

  function initial() { return { fg: null, bg: null, bold: false, dim: false, italic: false, underline: false, inverse: false }; }
  function copy(state) { var out = {}; for (var key in state) out[key] = state[key]; return out; }
  function rgb(r, g, b) { return "rgb(" + (r || 0) + "," + (g || 0) + "," + (b || 0) + ")"; }
  function color256(n) {
    if (n < 16) return PALETTE[n];
    if (n < 232) { n -= 16; return rgb(STEPS[Math.floor(n / 36)], STEPS[Math.floor(n / 6) % 6], STEPS[n % 6]); }
    var v = 8 + (n - 232) * 10;
    return rgb(v, v, v);
  }
  // 38/48 extended colours: ;5;n (256) or ;2;r;g;b (truecolour). Returns
  // [css colour or null, codes used].
  function extended(codes, i) {
    if (codes[i + 1] === 5 && codes[i + 2] >= 0 && codes[i + 2] < 256) return [color256(codes[i + 2]), 2];
    if (codes[i + 1] === 2) return [rgb(codes[i + 2], codes[i + 3], codes[i + 4]), 4];
    return [null, 1];
  }
  function sgr(state, text) {
    var codes = text === "" ? [0] : text.split(";").map(function (part) { return part === "" ? 0 : Number(part); });
    for (var i = 0; i < codes.length; i++) {
      var c = codes[i];
      if (c === 0) state = initial();
      else if (c === 1) state.bold = true;
      else if (c === 2) state.dim = true;
      else if (c === 3) state.italic = true;
      else if (c === 4) state.underline = true;
      else if (c === 7) state.inverse = true;
      else if (c === 22) { state.bold = false; state.dim = false; }
      else if (c === 23) state.italic = false;
      else if (c === 24) state.underline = false;
      else if (c === 27) state.inverse = false;
      else if (c >= 30 && c <= 37) state.fg = c - 30;
      else if (c === 39) state.fg = null;
      else if (c >= 40 && c <= 47) state.bg = c - 40;
      else if (c === 49) state.bg = null;
      else if (c >= 90 && c <= 97) state.fg = c - 90 + 8;
      else if (c >= 100 && c <= 107) state.bg = c - 100 + 8;
      else if (c === 38 || c === 48) {
        var found = extended(codes, i);
        if (found[0]) state[c === 38 ? "fg" : "bg"] = found[0];
        i += found[1];
      }
    }
    return state;
  }
  function paint(value, bright) {
    if (typeof value === "number") return PALETTE[bright && value < 8 ? value + 8 : value];
    return value;
  }
  function style(state) {
    var out = {};
    var fg = paint(state.fg, state.bold), bg = paint(state.bg, false);
    if (state.inverse) { var swap = fg || FOREGROUND; fg = bg || BACKGROUND; bg = swap; }
    if (fg) out.color = fg;
    if (bg) out.backgroundColor = bg;
    if (state.bold) out.fontWeight = "bold";
    if (state.dim) out.opacity = "0.7";
    if (state.italic) out.fontStyle = "italic";
    if (state.underline) out.textDecoration = "underline";
    return out;
  }
  // parse(text, state) -> { segments: [{ text, style }], state }. The state
  // carries over to the next line, as in a terminal.
  function parse(text, state) {
    state = copy(state);
    var segments = [], last = 0, match;
    function push(end) { if (end > last) segments.push({ text: text.slice(last, end), style: style(state) }); }
    ESCAPES.lastIndex = 0;
    while ((match = ESCAPES.exec(text))) {
      push(match.index);
      last = ESCAPES.lastIndex;
      if (match[2] === "m") state = sgr(state, match[1]);
    }
    push(text.length);
    return { segments: segments, state: state };
  }
  return { parse: parse, initial: initial, LIMIT: LIMIT };
})();

(function () {
  var out = document.getElementById("term-out");
  var input = document.getElementById("term-input");
  var byId = {}, ansi = LotjTerm.initial();
  var history = [], cursor = 0, draft = "", secret = false;

  function atBottom() { return out.scrollTop + out.clientHeight >= out.scrollHeight - 4; }
  function append(line) {
    var row = document.createElement("div");
    row.className = line.kind === "echo" ? "line echo" : "line";
    row.setAttribute("data-id", line.id);
    var parsed = LotjTerm.parse(String(line.text), ansi);
    ansi = parsed.state;
    parsed.segments.forEach(function (segment) {
      var span = document.createElement("span");
      span.textContent = segment.text;
      for (var key in segment.style) span.style[key] = segment.style[key];
      row.appendChild(span);
    });
    out.appendChild(row);
    byId[line.id] = row;
    while (out.children.length > LotjTerm.LIMIT) {
      var oldest = out.children[0];
      delete byId[oldest.getAttribute("data-id")];
      oldest.remove();
    }
  }
  function show(lines, pin) {
    var stick = pin || atBottom();
    lines.forEach(append);
    if (stick) out.scrollTop = out.scrollHeight;
  }
  function retract(ids) {
    ids.forEach(function (id) {
      var row = byId[id];
      if (!row) return;
      delete byId[id];
      row.remove();
    });
  }
  function setSecret(on) {
    secret = on === true;
    input.setAttribute("type", secret ? "password" : "text");
  }
  function submit() {
    var text = input.value;
    if (!secret && text !== "" && text !== history[history.length - 1]) {
      history.push(text);
      if (history.length > 100) history.shift();
    }
    cursor = history.length;
    draft = "";
    input.value = "";
    LotjUi.send("command", { text: text });
  }
  input.addEventListener("keydown", function (event) {
    if (event.key === "Enter") submit();
    else if (event.key === "ArrowUp") {
      event.preventDefault();
      if (cursor === 0) return;
      if (cursor === history.length) draft = input.value;
      cursor -= 1;
      input.value = history[cursor];
    } else if (event.key === "ArrowDown") {
      event.preventDefault();
      if (cursor >= history.length) return;
      cursor += 1;
      input.value = cursor === history.length ? draft : history[cursor];
    } else if (event.key === "Escape") input.value = "";
  });
  // A click on the scrollback types into the input, unless text is being selected to copy.
  out.addEventListener("click", function () {
    var picked = typeof getSelection === "function" ? String(getSelection()) : "";
    if (picked === "") input.focus();
  });

  LotjOnMessage(function (message) {
    if (LotjUi.handle(message) || !message) return;
    if (message.event === "lines") show(message.lines || [], false);
    else if (message.event === "retract") retract(message.ids || []);
    else if (message.event === "reset") {
      out.textContent = "";
      byId = {};
      ansi = LotjTerm.initial();
      setSecret(message.secret);
      show(message.lines || [], true);
    } else if (message.event === "secret") setSecret(message.on);
    else if (message.event === "focus") {
      if (typeof message.text === "string") input.value = message.text;
      input.focus();
    }
  });
  LotjUi.bindWindow();
  LotjUi.send("ready", {});
})();
</script>]==]

-- ports: kit, font, theme, position, size, visible, newApp(publish) → the
-- terminal use case. Returns { id, app, show, hide, focus(text?) } or nil.
local function create(ports)
  local window
  local app = ports.newApp(function(message)
    if window then window.post(message) end
  end)
  window = ports.kit.window({
    name = "lotj-terminal", title = "LOTJ Terminal", label = "TERM",
    position = ports.position or { x = 20, y = 20 }, size = ports.size or { width = 640, height = 480 },
    zIndex = 5, visible = ports.visible ~= false,
    font = ports.font, theme = ports.theme, css = CSS, body = BODY, script = SCRIPT,
    onMessage = function(event, data)
      if event == "ready" then
        app.ready()
      elseif event == "command" then
        app.submit(data.text)
      end
    end,
  })
  if not window then return nil end

  return {
    id = window.id, app = app, show = window.show,
    hide = function() hideWidget(window.id) end,
    -- focus(text?): our input takes the keyboard (and the prefill), like focusPrompt.
    focus = function(text)
      local message = { event = "focus" }
      if type(text) == "string" then message.text = text end
      window.post(message)
    end,
  }
end

return { create = create }
