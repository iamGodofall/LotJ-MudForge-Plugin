const widgetScript = require("./support/widget_script.js");
const assert = require('node:assert/strict');
const fs = require('node:fs');
const locale = require('./support/locale.js');

function element() {
  const node = {
    children: [], style: {}, classes: [],
    classList: { add(name) { this.owner.classes.push(name); }, remove(name) { const o = this.owner; o.classes = o.classes.filter(c => c !== name); } },
    appendChild(child) {
      this.children.push(child);
      child.remove = () => this.children.splice(this.children.indexOf(child), 1);
    },
    replaceChildren() { this.children.length = 0; },
    get childElementCount() { return this.children.length; },
    get firstElementChild() { return this.children[0]; },
    set innerHTML(value) { throw new Error('Unexpected HTML rendering: ' + value); },
  };
  node.classList.owner = node;
  return node;
}

const channels = ['all', 'local', 'commnet', 'clan', 'broadcast', 'ooc', 'tell', 'imm'];
const elements = new Map([['tabs', element()]]);
for (const channel of channels) {
  elements.set('tab-' + channel, element());
  if (channel !== 'all') elements.set('lotj-' + channel + '-badge', element());
}
elements.set('tab-comlinks', element());
const stats = ['damage-dealt', 'attacks', 'hits-given', 'misses', 'hits-taken', 'dodges', 'damage-taken',
  'avg-damage', 'accuracy', 'dodge-rate', 'avg-taken'];
for (const stat of stats) elements.set('stat-' + stat, { textContent: '' });
const autopilot = { html: '' };
Object.defineProperty(autopilot, 'innerHTML', { set(value) { this.html = value; } });
elements.set('autopilot-content', autopilot);
let select, receive;
elements.get('tabs').addEventListener = (event, callback) => {
  assert.equal(event, 'click');
  select = (channel) => callback({
    target: { closest: () => ({ classList: { add() {} }, getAttribute: () => channel }) },
  });
};
const posts = [];
const tabNames = ['all', 'local', 'commnet', 'clan', 'broadcast', 'ooc', 'tell', 'imm', 'stats', 'autopilot'];
const tabs = tabNames.map(name => ({ classList: { add() {}, remove() {} }, getAttribute: () => name }));
const source = fs.readFileSync('src/adapters/ui/lotj-comms-hub.lua', 'utf8');
const [ , script ] = source.match(/<script>([\s\S]+?)<\/script>/);
widgetScript.run('src/adapters/ui/lotj-comms-hub.lua', {
  LotjI18n: locale.i18n(),
  document: {
    getElementById: (id) => elements.get(id),
    createElement: element,
    querySelectorAll: (selector) => selector === '.tab' ? tabs : [],
  },
  mudforge: {
    onMessage(callback) { receive = callback; },
    escapeHTML: (text) => String(text).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;'),
    send(event, payload) {
      assert.ok(receive, 'install the receiver before announcing ready');
      posts.push([event, payload]);
    },
  },
});
const chat = (channel, text) => receive({ event: 'chatMessage', msg: { channel, sender: 'Pilot', text } });
const tab = (channel) => elements.get('tab-' + channel);
const badge = (channel) => elements.get('lotj-' + channel + '-badge');
assert.equal(posts[0][0], 'ready');

chat('local', '<img src=invalid>');
assert.equal(tab('local').childElementCount, 1);
assert.equal(tab('all').childElementCount, 1);
assert.equal(tab('all').firstElementChild.children.at(-1).textContent, '<img src=invalid>');
assert.equal(badge('local').textContent, 1);
assert.equal(posts.length, 1, 'receiving chat must not request prompt focus');
select('local');
assert.equal(posts.at(-1)[0], 'tabClick');
assert.equal(posts.at(-1)[1].tab, 'local');
chat('local', 'Still reading');
assert.equal(badge('local').style.display, 'none');

chat('nonsense', 'One copy in All');
assert.equal(tab('all').childElementCount, 3);
assert.equal(tab('local').childElementCount, 2);
for (let i = 0; i < 251; i++) chat('commnet', String(i));
assert.equal(tab('commnet').childElementCount, 250);
assert.equal(tab('all').childElementCount, 250);
assert.equal(tab('all').firstElementChild.children.at(-1).textContent, '1');
assert.equal(badge('commnet').textContent, 250);

receive({ event: 'chatReset' });
assert.equal(tab('all').childElementCount, 0);
assert.equal(tab('commnet').childElementCount, 0);
assert.equal(badge('commnet').textContent, 0);
console.log('PASS: chat mirrors once, renders text safely, tracks unread counts and bounds per-session history');

receive({ event: 'combatStats', stats: { damageDealt: 120, attacks: 9, hitsGiven: 7, misses: 2, hitsTaken: 3, dodges: 3,
  damageTaken: 40, avgDamage: '17.14', accuracy: '77.78%', dodgeRate: '50.00%', avgTaken: '13.33' } });
assert.equal(elements.get('stat-damage-dealt').textContent, 120);
assert.equal(elements.get('stat-attacks').textContent, 9);
assert.equal(elements.get('stat-hits-given').textContent, 7);
assert.equal(elements.get('stat-misses').textContent, 2);
assert.equal(elements.get('stat-hits-taken').textContent, 3);
assert.equal(elements.get('stat-dodges').textContent, 3);
assert.equal(elements.get('stat-damage-taken').textContent, 40);
assert.equal(elements.get('stat-avg-damage').textContent, '17.14');
assert.equal(elements.get('stat-accuracy').textContent, '77.78%');
assert.equal(elements.get('stat-dodge-rate').textContent, '50.00%');
assert.equal(elements.get('stat-avg-taken').textContent, '13.33');
receive({ event: 'combatStats', stats: {} });
assert.equal(elements.get('stat-misses').textContent, 2, 'missing stats keep their values');
receive({ event: 'combatStats' });
console.log('PASS: combat stats fill their cells and ignore missing values');

receive({ event: 'autopilotRoute', route: { name: 'Kuat <run>', detail: '3 jumps & "fuel"' } });
assert.match(autopilot.html, /Kuat &lt;run&gt;/);
assert.match(autopilot.html, /3 jumps &amp; &quot;fuel&quot;/);
assert.doesNotMatch(autopilot.html, /<run>/, 'route text is escaped before innerHTML');
receive({ event: 'autopilotRoute', route: { name: 'Corellia' } });
assert.match(autopilot.html, /route-detail"><\/div>/);
receive({ event: 'autopilotRoute', route: {} });
assert.match(autopilot.html, /No active route/);
receive({ event: 'autopilotRoute' });
elements.delete('autopilot-content');
receive({ event: 'autopilotRoute', route: { name: 'Nowhere' } });
console.log('PASS: autopilot route renders escaped text or the empty state');

// COMMS-03: Alt+N picks tab N; a new unread line restarts the badge pulse.
receive({ event: 'chatReset' });
select('all');
chat('tell', 'one');
assert.deepEqual(badge('tell').classes, ['pulse-a']);
chat('tell', 'two');
assert.deepEqual(badge('tell').classes, ['pulse-b'], 'the pulse restarts on each new line');
chat('tell', 'three');
assert.deepEqual(badge('tell').classes, ['pulse-a']);
receive({ event: 'selectTab', index: 7 });
assert.equal(posts.at(-1)[0], 'tabClick');
assert.equal(posts.at(-1)[1].tab, 'tell');
assert.equal(badge('tell').style.display, 'none', 'opening the tab clears its count');
const before = posts.length;
receive({ event: 'selectTab', index: 11 });
assert.equal(posts.length, before, 'no tab 11');
console.log('PASS: Alt+N selects a tab; unread badges pulse on new lines');

// COMMS-02: the Comlinks tab lists the character's comlinks as text.
receive({ event: 'comlinks', rows: [
  { name: '<b>wrist</b> comlink', channel: 55, encryption: 9, note: 'clan' },
  { name: 'cheap comlink', channel: 3, encryption: 0 },
] });
const comlinkTab = elements.get('tab-comlinks');
assert.equal(comlinkTab.childElementCount, 2);
assert.deepEqual(comlinkTab.children[0].children.map(s => s.textContent), ['<b>wrist</b> comlink', 'ch 55 · enc 9', 'clan']);
assert.equal(comlinkTab.children[1].children.length, 2, 'no note, no note span');
receive({ event: 'comlinks', rows: [] });
assert.equal(comlinkTab.childElementCount, 1);
assert.match(comlinkTab.children[0].children[0].textContent, /No comlinks stored/);
receive({ event: 'comlinks' });
assert.equal(comlinkTab.childElementCount, 1);
console.log('PASS: the Comlinks tab lists comlinks as text and shows the empty state');

// I18N-02: a new language relabels the page and redraws the comlinks and the route.
elements.set('autopilot-content', autopilot);
receive({ event: 'comlinks', rows: [{ name: 'wrist comlink', channel: 55, encryption: 9 }] });
receive({ event: 'autopilotRoute', route: {} });
receive({ event: 'i18n', lang: 'pt-BR', strings: locale.strings('pt-BR') });
assert.equal(comlinkTab.children[0].children[1].textContent, 'canal 55 · cripto 9');
assert.match(autopilot.html, /Nenhuma rota ativa/);
receive({ event: 'comlinks', rows: [] });
receive({ event: 'i18n', lang: 'en', strings: locale.strings('en') });
assert.match(comlinkTab.children[0].children[0].textContent, /No comlinks stored/);
console.log('PASS: the hub follows a language change');

// Lua lists can arrive as {"1":..,"2":..}; the page normalises them first.
receive({ event: "unknown", list: { "1": 1, "2": { "1": "a" }, "3": null }, holes: [null, 1], map: { "1": 1, "3": 3 } });
