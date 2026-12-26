"use strict";
// The quest tabs of the world editor (tools/world_editor.html, served by
// tools/world_editor.py). They edit one model, as tools/quest_files.py reads
// it: { data: data/quests.json, npcs: { id: data/npcs/<id>.json }, placed: {
// room: [things its decor file puts there] } }. The server checks it as it
// changes, renames things everywhere, plays the simulator and saves.
(() => {
const TABS = [["world", "World"], ["quests", "Quests"], ["characters", "Characters"], ["things", "Things"], ["rooms", "Rooms"],
  ["map", "Quest map"], ["simulator", "Simulator"]];
const TABLES = { item: "items", equipment: "equipment", foe: "foes", door: "doors", object: "objects", spot: "spots", breakable: "breakables", lesson: "lessons", milestone: "milestones", quest: "quests" };
const THING_NAMES = { item: "Items", equipment: "Equipment", foe: "Named enemies", door: "Doors", object: "Things to use", spot: "Spots to reach",
  breakable: "Things to break", lesson: "Lessons", milestone: "Story milestones" };
const ONE = { item: "item", equipment: "piece of equipment", foe: "named enemy", door: "door", object: "thing to use", spot: "spot", breakable: "thing to break", lesson: "lesson", milestone: "milestone",
  quest: "quest", npc: "character", step: "step", objective: "objective", talk: "conversation" };
const STATE_NAMES = { done: "is done", active: "is under way", ready: "is ready to hand in", available: "is on offer", locked: "is locked", begun: "has begun",
  not_begun: "hasn't begun", not_done: "isn't done yet" };
const OBJECTIVES = { item: "Collect items", deliver: "Bring items to someone", room: "Find a place", spot: "Reach a spot in a room", explore: "Explore",
  talk: "Talk to someone", foe: "Defeat a named enemy", defeat: "Defeat enemies", break: "Break something",
  use: "Use or change something" };
const MOVES = { scratch: "with a scratch", scratch_down: "with a downward scratch", scratch_up: "with an upward scratch", pounce: "with a pounce", slam: "with a Pounce Slam's shockwave",
  spin: "with a spin", dash_attack: "with a dash attack" };
const REWARDS = { max_heart: "One more heart", max_energy: "Max energy", max_stamina: "Max stamina", ability: "An ability", equipment: "Equipment",
  item: "An item", milestone: "Story milestone", open: "Open a door", fast_travel: "Fast travel", stamina_regen: "Faster stamina, %", stamina_cost: "Cheaper moves, %",
  reveal: "Show on the map", world: "Change the world", bed: "Open or close a bed", choice: "A choice of rewards" };
const TALKS = { "": "Small talk", offer: "Offers a quest", hand_in: "Takes a quest in", objective: "Does an objective", during: "Word on a quest under way" };
const CONDITIONS = { quest: "A quest", step: "On a quest's step", milestone: "Milestone reached", no_milestone: "Milestone not reached",
  ability: "Ability found", item: "Holding", room: "Place visited", flag: "Changed in the world",
  equipment: "Equipment owned", quests_done: "Quests done, at least", heard: "Conversation had", rested: "Rested since", cat: "Playing as", any: "Any of these", none: "None of these" };
const TILE = 16, HEAD_BACK = { cat: "#e6d2b0", mouse: "#d9dcb8", human: "#e0c4c8", spirit: "#4a6c92", dog: "#d4dcc4" };

let M = null;            // the model being edited
let C = null;            // what the server says around it: rooms, lists, problems...
let saved = "";          // the model as it's on disk
let tab = "world";
const pick = { quests: "", characters: "", talk: "", rooms: "", thing: null };
let undo = [], redo = [], last = "";
let sim = { state: null, view: null, drafts: true };
const panes = {};

// --- Small helpers -------------------------------------------------------------------
function h(tag, props, ...kids) {
  const e = document.createElement(tag);
  for (const k in props || {}) {
    const v = props[k];
    if (v === undefined || v === null || v === false) continue;
    if (k.startsWith("on")) e.addEventListener(k.slice(2), v);
    else if (k === "class") e.className = v;
    else if (k === "style") e.style.cssText = v;
    else if (k in e && k !== "list") e[k] = v;
    else e.setAttribute(k, v);
  }
  for (const kid of kids.flat(Infinity)) if (kid !== null && kid !== undefined && kid !== false) e.append(kid);
  return e;
}
async function ask(path, body) {
  const res = await fetch(path, body === undefined ? {} : { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
  const data = await res.json();
  if (data.error) throw new Error(data.error);
  return data;
}
let toastTimer = 0;
function toast(text, long) {
  let t = document.getElementById("toast");
  if (!t) { t = h("div", { id: "toast", role: "status" }); document.body.append(t); }
  t.textContent = text; t.hidden = false;
  clearTimeout(toastTimer); toastTimer = setTimeout(() => { t.hidden = true; }, long ? 7000 : 2600);
}
// A dialog: `body` elements, `buttons` [[label, value, primary]]. Resolves to
// the value picked, or null if it's put away.
function dialog(title, body, buttons) {
  return new Promise(done => {
    let answer = null;
    const d = h("dialog", {}, h("h2", {}, title), body, h("div", { class: "foot" },
      buttons.map(([label, value, primary]) => h("button", { class: primary ? "primary" : "", onclick: () => { answer = value; d.close(); } }, label))));
    d.addEventListener("close", () => { d.remove(); done(answer); });
    document.body.append(d); d.showModal();
  });
}
// Asks for an id, made up from a name as it's typed.
async function askId(title, taken, more, start) {
  const name = h("input", { value: start ? start.name || "" : "", "aria-label": "Name" }), id = h("input", { value: start ? start.id : "", "aria-label": "Id" });
  const wrong = h("div", { class: "wrong", hidden: true });
  let own = !!(start && start.id);
  name.oninput = () => { if (!own) id.value = slug(name.value); };
  id.oninput = () => { own = true; };
  for (;;) {
    const body = [start && start.noName ? null : h("div", { class: "field" }, h("label", {}, "Name"), name),
      h("div", { class: "field" }, h("label", {}, "Id (small letters, digits and _: what files and saves call it)"), id), more || null, wrong];
    const soon = dialog(title, body, [["Cancel", false], [start && start.ok || "Add", true, true]]);
    (start && start.noName ? id : name).focus();
    if (!await soon) return null;
    if (!/^[a-z][a-z0-9_]*$/.test(id.value)) wrong.textContent = "An id is small letters, digits and _, starting with a letter";
    else if (taken.includes(id.value)) wrong.textContent = "There's already one called " + id.value;
    else return { id: id.value, name: name.value.trim() || id.value };
    wrong.hidden = false;
  }
}
function slug(s) { return s.toLowerCase().replace(/['’]/g, "").replace(/[^a-z0-9]+/g, "_").replace(/^[^a-z]+|_+$/g, "").slice(0, 32); }
const quests = () => M.data.quests, talksOf = id => M.npcs[id].talks || (M.npcs[id].talks = []);
const table = kind => kind === "npc" ? M.npcs : M.data[TABLES[kind]] || (M.data[TABLES[kind]] = {});
const questOf = t => String(t.offer || t.hand_in || t.objective || t.during || "").split("/")[0];
const kindOf = t => ["offer", "hand_in", "objective", "during"].find(k => k in t) || "";
function nameOf(kind, id) {
  if (kind === "room") return C.rooms[id] ? C.rooms[id].name : id;
  if (["ability", "creature", "zone"].includes(kind)) return id.replace(/_/g, " ");
  if (kind === "cat") return { sam: "Sam", rosie: "Rosie" }[id] || id;
  if (kind === "talk") { const [who, t] = id.split("/"); return nameOf("npc", who) + ": " + t; }
  if (kind === "lesson") return "Lesson: " + id;
  const x = table(kind)[id];
  return x === undefined ? id : typeof x === "string" ? x : x.name || x.title || id;
}
const look = id => (M.npcs[id] && M.npcs[id].look) || id;
function face(id) { return h("span", { class: "head24 tiny", style: "background-image:url(art/" + look(id) + "_head.png);background-color:" + HEAD_BACK[(M.npcs[id] || {}).kind] }); }

// --- Changing the model ----------------------------------------------------------------
// Fields change it as they're typed in; `changed` notes that for undo and has
// it checked. `again`: the tab's drawn afresh (its fields have changed).
let checkTimer = 0, checking = 0;
function changed(again, joined) {
  const now = JSON.stringify(M);
  if (now === last) { if (again) draw(); return; }
  if (!joined || !undo.length || undo.joined !== joined) undo.push(last);
  undo.joined = joined || null;
  if (undo.length > 200) undo.shift();
  redo = []; last = now;
  if (again) draw(); else drawTabs();
  clearTimeout(checkTimer); checkTimer = setTimeout(check, 250);
}
async function check() {
  const mine = ++checking;
  try {
    const r = await ask("api/quests/check", { model: M });
    if (mine !== checking) return;
    C.problems = r.problems; C.notes = r.notes; drawTabs(); drawProblems();
  } catch (e) { toast("Couldn't check it: " + e.message, true); }
}
function step(from, to) {
  if (!from.length) return;
  to.push(last); last = from.pop(); M = JSON.parse(last); undo.joined = null;
  draw(); check();
}
async function onServer(what, body) {
  try { M = (await ask("api/quests/" + what, Object.assign({ model: M }, body))).model; changed(true); return true; }
  catch (e) { toast(e.message, true); return false; }
}
async function rename(kind, id, then) {
  const own = id.split("/").pop(), kindOnDisk = ["quest", "step", "objective"].includes(kind);
  const ans = await askId("Rename " + ONE[kind], [], [h("div", { class: "note" }, "Changes it everywhere it's mentioned."),
    kindOnDisk ? h("div", { class: "note" }, "Saved games part-way through this quest may lose their place in it. Titles and text are always safe to change.") : null,
    kind === "item" ? h("div", { class: "note" }, "A saved game that's picked this up will find it lying there again.") : null],
    { id: own, noName: true, ok: "Rename" });
  if (ans && ans.id !== own && await onServer("rename", { kind, id, new: ans.id })) then(id.includes("/") ? id.split("/")[0] + "/" + ans.id : ans.id);
}
async function remove(kind, id, then) {
  const { uses } = await ask("api/quests/uses", { model: M, kind, id });
  const what = nameOf(kind, id);
  const ok = await dialog("Delete " + what + "?", uses.length ? [h("div", {}, "It's mentioned in:"), h("ul", {}, uses.map(u => h("li", {}, u))),
    h("div", { class: "note" }, kind === "quest" ? "The quest's own conversations go with it. Anything else will show as a problem to fix." :
      "It'll be taken out of rooms. Anything else will show as a problem to fix.")] : h("div", {}, "Nothing else mentions it."), [["Cancel", false], ["Delete", true, true]]);
  if (ok && await onServer("delete", { kind, id })) then();
}

// --- Fields --------------------------------------------------------------------------
let fieldId = 0;
function field(label, input, extra) {
  const id = "f" + ++fieldId; input.id = id;
  return h("div", { class: "field" }, h("label", { htmlFor: id }, label), input, extra);
}
function text(box, key, opts = {}) {
  const e = h(opts.long ? "textarea" : "input", { value: box[key] || "", placeholder: opts.hint || "", "aria-label": opts.label || key, rows: opts.long ? opts.rows || 2 : undefined });
  const count = opts.count ? h("span", { class: "count" }) : null;
  const tell = () => { if (count) { const [t, over] = opts.count(e.value); count.textContent = t; count.classList.toggle("over", over); } };
  e.addEventListener("input", () => {
    if (e.value === "" && opts.optional) delete box[key]; else box[key] = e.value;
    tell(); if (opts.live) opts.live(); changed(false, e);
  });
  tell();
  return count ? [e, count] : e;
}
// A list of lines, edited as one text: a line each. None, and it's left out.
function lines(box, key, label) {
  const e = h("textarea", { value: (box[key] || []).join("\n"), "aria-label": label, rows: Math.max(2, (box[key] || []).length) });
  e.addEventListener("input", () => {
    const all = e.value.split("\n").map(s => s.trim()).filter(Boolean);
    if (all.length) box[key] = all; else delete box[key];
    changed(false, e);
  });
  return e;
}
function number(box, key, opts = {}) {
  const e = h("input", { type: "number", min: opts.min === undefined ? 1 : opts.min, value: box[key] === undefined ? "" : box[key], placeholder: "1", "aria-label": opts.label || key });
  e.addEventListener("input", () => {
    const n = parseInt(e.value, 10);
    if (Number.isNaN(n)) delete box[key]; else box[key] = n;
    changed(false, e);
  });
  return e;
}
function choose(value, options, on, label) {
  // An id that isn't there any more still shows, marked.
  const known = options.some(o => o[0] === value);
  return h("select", { "aria-label": label, onchange: e => on(e.target.value) },
    known ? null : h("option", { value: value || "", selected: true }, value ? value + " (missing)" : "Choose..."),
    options.map(([v, t]) => h("option", { value: v, selected: v === value }, t)));
}
function tick(label, on, set) { return h("label", { class: "check" }, h("input", { type: "checkbox", checked: on, onchange: e => set(e.target.checked) }), label); }
function button(label, on, cls, title) { return h("button", { class: cls || "small", onclick: on, title }, label); }
function options(kind) {
  if (kind === "room") return Object.keys(C.rooms).map(r => [r, C.rooms[r].name]).sort((a, b) => a[1].localeCompare(b[1]));
  if (kind === "ability") return C.lists.abilities.map(a => [a, nameOf("ability", a)]);
  if (kind === "creature") {
    const kinds = [...new Set(C.lists.creatures.map(c => c.split("_")[0]))];
    return kinds.map(k => [k, "Any " + k]).concat(C.lists.creatures.map(c => [c, nameOf("creature", c)]));
  }
  if (kind === "zone") return [...new Set(Object.values(C.rooms).map(r => r.zone))].sort().map(z => [z, nameOf("zone", z)]);
  if (kind === "cat") return C.lists.cats.map(c => [c, nameOf("cat", c)]);
  if (kind === "talk") return Object.keys(M.npcs).flatMap(n => talksOf(n).map(t => [n + "/" + t.id, nameOf("talk", n + "/" + t.id)]));
  // What the cat may have rested since: a quest done, or a conversation.
  if (kind === "since") return Object.keys(quests()).map(q => [q, nameOf("quest", q) + " was done"]).concat(options("talk").map(([v, t]) => [v, t + " was heard"]));
  if (kind === "flag") return flags().map(f => [f, flagName(f)]);
  return Object.keys(table(kind)).map(id => [id, nameOf(kind, id)]);
}
// The heading and the list keep up with a name as it's typed.
function retitle(name) { for (const c of ["h1", ".item.on .name"]) { const e = panes[tab].querySelector(c); if (e) e.textContent = name; } }
const picker = (kind, value, on) => choose(value, options(kind), on, ONE[kind] || kind);
function move(list, i, by) { const [x] = list.splice(i, 1); list.splice(i + by, 0, x); changed(true); }
function arrows(list, i) {
  return [button("↑", () => move(list, i, -1), "small", "Move up"), button("↓", () => move(list, i, 1), "small", "Move down")]
    .map((b, n) => { b.disabled = n ? i >= list.length - 1 : i <= 0; b.setAttribute("aria-label", n ? "Move down" : "Move up"); return b; });
}

// Conditions: a `when` or `needs` as rows, each one thing that must be so.
// "Any of these" and "none of these" have a list of conditions of their own.
const KEYED = ["quest", "step", "item"], NESTED = ["any", "none"], ONCE = ["any", "none", "quests_done", "cat"];
function rowsOf(when) {
  const rows = [];
  for (const key in when || {}) {
    const v = when[key];
    if (KEYED.includes(key)) for (const id in v) rows.push({ key, id, v: v[id] });
    else if (NESTED.includes(key)) rows.push({ key, list: v });
    else if (key === "quests_done") rows.push({ key, v });
    else for (const id of Array.isArray(v) ? v : [v]) rows.push({ key, id });
  }
  return rows;
}
function whenOf(rows) {
  const when = {};
  for (const r of rows) {
    if (KEYED.includes(r.key)) (when[r.key] = when[r.key] || {})[r.id] = r.v;
    else if (NESTED.includes(r.key)) when[r.key] = r.list;
    else if (r.key === "quests_done") when[r.key] = r.v;
    else (when[r.key] = when[r.key] || []).push(r.id);
  }
  for (const key in when) if (Array.isArray(when[key]) && !NESTED.includes(key) && when[key].length === 1) when[key] = when[key][0];
  return when;
}
// All that may have to be so first, "any of these" opened out.
const rowsDeep = when => rowsOf(when).flatMap(r => r.key === "any" ? r.list.flatMap(rowsDeep) : r.key === "none" ? [] : [r]);
function conditions(box, key, none) {
  const rows = rowsOf(box[key]);
  const put = () => { const w = whenOf(rows); if (Object.keys(w).length || Array.isArray(box)) box[key] = w; else delete box[key]; changed(true); };
  const kinds = { quest: "quest", step: "quest", milestone: "milestone", no_milestone: "milestone", ability: "ability", item: "item", room: "room", flag: "flag", equipment: "equipment",
    heard: "talk", rested: "since", cat: "cat" };
  // The first of a kind not already there (one row to each).
  const free = k => { const taken = rows.filter(r => r.key === k).map(r => r.id); const all = options(kinds[k]).map(o => o[0]); return all.find(x => !taken.includes(x)); };
  const fresh = k => { if (ONCE.includes(k) && rows.some(r => r.key === k)) return null;
    if (NESTED.includes(k)) return { key: k, list: [{}] };
    if (k === "quests_done") return { key: k, v: 1 };
    const id = free(k); return id === undefined ? null : k === "quest" ? { key: k, id, v: "done" } : k === "item" ? { key: k, id, v: 1 } :
    k === "step" ? { key: k, id, v: ((quests()[id].steps || [])[0] || {}).id || "" } : { key: k, id }; };
  const add = choose("", Object.entries(CONDITIONS), k => { const r = fresh(k); if (r) { rows.push(r); put(); } else { toast(ONCE.includes(k) ? "There's one of those already" : "There's nothing more of that kind to choose"); add.value = ""; } }, "Add a condition");
  add.options[0].textContent = "+ Add a condition";
  add.style.maxWidth = "220px";
  return h("div", {}, rows.length ? null : h("div", { class: "note" }, none), rows.map((r, i) => {
    const cut = button("Remove", () => { rows.splice(i, 1); put(); }, "small plain");
    if (NESTED.includes(r.key)) return h("div", { class: "nest" }, h("div", { class: "head" }, h("h3", {}, r.key === "any" ? "At least one of these is so" : "Not one of these is so"), h("span", { class: "push" }), cut),
      r.list.map((_, n) => [n ? h("div", { class: "cap" }, r.key === "any" ? "or" : "nor") : null, h("div", { class: "card" }, conditions(r.list, n, "Choose what has to be so."),
        r.list.length > 1 ? button("Remove this one", () => { r.list.splice(n, 1); put(); }, "small plain") : null)]),
      button("+ Another", () => { r.list.push({}); put(); }));
    const set = id => { if (rows.some(o => o !== r && o.key === r.key && o.id === id)) { toast("That's already one of the conditions"); draw(); return; } r.id = id; if (r.key === "step") r.v = ((quests()[id].steps || [])[0] || {}).id || ""; put(); };
    const bits = [h("span", { class: "count", style: "min-width:128px" }, CONDITIONS[r.key])];
    if (kinds[r.key]) bits.push(choose(r.id, options(kinds[r.key]), set, CONDITIONS[r.key]));
    if (r.key === "quest") bits.push(choose(r.v, Object.entries(STATE_NAMES), v => { r.v = v; put(); }, "How it stands"));
    if (r.key === "step") bits.push(choose(r.v, ((quests()[r.id] || {}).steps || []).map((s, n) => [s.id, "step " + (n + 1) + ": " + s.id]), v => { r.v = v; put(); }, "Step"));
    if (["item", "quests_done"].includes(r.key)) bits.push(h("input", { type: "number", min: 1, value: r.v, "aria-label": "How many", onchange: e => { r.v = Math.max(1, parseInt(e.target.value, 10) || 1); put(); } }));
    bits.push(cut);
    return h("div", { class: "line" }, bits);
  }), h("div", { class: "line" }, add));
}
// What in the world stays changed: named enemies, doors, spots, things
// broken, beds rested in, and the valves and cracked floors of the baked rooms.
const switches = () => Object.keys(C.lists.switches);
const rests = () => options("room").filter(([r]) => C.rooms[r].bed).map(([r]) => "rested:" + r);
const flags = () => [["foe", "foe:"], ["door", "door:"], ["spot", "spot:"], ["breakable", "broke:"]].flatMap(([k, at]) => Object.keys(table(k)).map(id => at + id)).concat(rests(), switches());
function flagName(f) {
  const s = C.lists.switches[f], [kind, id] = f.split(":");
  if (s) return nameOf("room", s.room) + ": " + { drain: "pool drained", gate: "gate wound open", floor: "floor broken" }[s.kind] + " (" + s.x + ", " + s.y + ")";
  return { foe: nameOf("foe", id) + " beaten", door: "Door open: " + id, spot: "Been to: " + nameOf("spot", id),
    broke: nameOf("breakable", id) + " broken", rested: "Rested in: " + nameOf("room", id) }[kind] || f;
}

// --- Problems ---------------------------------------------------------------------------
// Marked where they are: an element with data-at="kind|id|sub|where".
const real = () => C.problems.filter(p => !p.draft);
const problemsOf = (kind, id, sub) => C.problems.filter(p => p.kind === kind && p.id === id && (sub === undefined || p.sub === sub));
function wrongs(kind, id, sub, where) { return h("div", { class: "wrongs", "data-kind": kind, "data-id": id, "data-sub": sub || "", "data-where": where || "" }); }
function drawProblems() {
  document.querySelectorAll(".wrongs").forEach(e => {
    const d = e.dataset;
    const list = problemsOf(d.kind, d.id, d.sub).filter(p => d.where ? p.where === d.where : p.kind !== "quest" || !p.where.includes("/"));
    e.replaceChildren(...list.map(p => h("div", { class: "wrong" }, p.what)));
  });
  document.querySelectorAll("[data-dot]").forEach(e => {
    const [kind, id] = e.dataset.dot.split("|"), list = problemsOf(kind, id);
    e.hidden = !list.length; e.className = "dot" + (list.every(p => p.draft) ? " soft" : "");
    e.title = list.length + (list.length === 1 ? " problem" : " problems");
  });
}
const dot = (kind, id) => h("span", { class: "dot", "data-dot": kind + "|" + id, hidden: true });
async function showProblems() {
  const go = p => h("li", {}, h("button", { class: "plain", onclick: e => { e.target.closest("dialog").close(); open(p); } }, (p.where ? p.where : p.id) + ": " + p.what));
  const bad = real(), drafts = C.problems.filter(p => p.draft);
  await dialog("Problems", [bad.length ? h("ul", {}, bad.map(go)) : h("div", { class: "note" }, "Nothing's wrong with what's in the game."),
    drafts.length ? [h("h3", { style: "margin-top:12px" }, "In drafts"), h("ul", {}, drafts.map(go))] : null,
    C.notes.length ? [h("h3", { style: "margin-top:12px" }, "Worth a look"), h("ul", {}, C.notes.map(go))] : null], [["Close", true]]);
}
function open(p) {
  if (p.kind === "quest") { pick.quests = p.id; show("quests"); }
  else if (p.kind === "npc") { pick.characters = p.id; if (p.sub) pick.talk = p.sub; show("characters"); }
  else if (p.kind === "room") { pick.rooms = p.id; show("rooms"); }
  else { pick.thing = p.kind + "|" + p.id; show("things"); }
}

// --- Quests --------------------------------------------------------------------------------
async function newQuest() {
  const npc = h("select", { "aria-label": "Who gives it" }, h("option", { value: "" }, "Nobody: something else starts it"), options("npc").map(([v, t]) => h("option", { value: v }, t)));
  const ans = await askId("New quest", Object.keys(quests()), h("div", { class: "field" }, h("label", {}, "Who gives it"), npc));
  if (!ans) return;
  quests()[ans.id] = { title: ans.name, draft: true, about: "", start: npc.value ? { npc: npc.value } : {}, steps: [{ id: "first", objectives: [] }], rewards: [] };
  if (npc.value) writeTalk(npc.value, "offer", ans.id);
  pick.quests = ans.id; changed(true);
}
// A start on the conversation a quest needs somebody to have.
function writeTalk(npc, kind, target) {
  const quest = target.split("/")[0], base = { offer: quest, hand_in: quest + "_done", objective: target.split("/").pop(), during: quest + "_going" }[kind];
  const ids = talksOf(npc).map(t => t.id); let id = base;
  for (let n = 2; ids.includes(id); n++) id = base + "_" + n;
  const t = { id, [kind]: target, lines: [{ text: "" }] };
  if (kind === "offer") { t.accept = { text: "I'll do it.", then: [{ text: "" }] }; t.decline = { text: "Not now.", then: [{ text: "" }] }; }
  talksOf(npc).unshift(t);
  return id;
}
function talkLink(npc, kind, target) {
  if (!npc || !M.npcs[npc]) return null;
  const t = talksOf(npc).find(x => x[kind] === target);
  const go = id => { pick.characters = npc; pick.talk = id; show("characters"); };
  return t ? button("Conversation: " + t.id, () => go(t.id), "small plain") : button("Write the conversation", () => { const id = writeTalk(npc, kind, target); changed(); go(id); });
}
function draftTick(box, what) {
  return tick("Draft (left out of the game)", !!box.draft, on => { if (on) box.draft = true; else delete box.draft; changed(true); });
}
function drawQuests(p) {
  const ids = Object.keys(quests());
  if (!quests()[pick.quests]) pick.quests = ids[0] || "";
  const nav = h("div", { class: "nav" }, button("+ New quest", newQuest, ""), h("div", { style: "height:8px" }), ids.map(id => h("button", { class: "item" + (id === pick.quests ? " on" : ""),
    onclick: () => { pick.quests = id; draw(true); } }, h("span", { class: "name" }, quests()[id].title || id), quests()[id].draft ? h("span", { class: "tag draft" }, "draft") : null, dot("quest", id))));
  const id = pick.quests, q = quests()[id];
  if (!q) { p.replaceChildren(nav, h("div", { class: "main" }, h("div", { class: "note" }, "No quests yet."))); return; }
  q.steps = q.steps || []; q.start = q.start || {};
  const how = "npc" in q.start ? "npc" : "item" in q.start ? "item" : "room" in q.start ? "room" : q.start.auto ? "auto" : "";
  const list = Object.keys(q);
  const main = h("div", { class: "main" }, h("div", { class: "inner" },
    h("div", { class: "head" }, h("h1", {}, q.title || id), q.draft ? h("span", { class: "tag draft" }, "draft") : null,
      h("span", { class: "push" }), button("Try it", () => tryQuest(id)), button("Duplicate", () => copyQuest(id)), button("Delete", () => remove("quest", id, () => { pick.quests = ""; draw(); }), "small warn")),
    h("div", { class: "line" }, h("span", { class: "idline" }, id), button("Rename id", () => rename("quest", id, n => { pick.quests = n; draw(); }), "small plain"), draftTick(q)),
    wrongs("quest", id),
    field("Title", text(q, "title", { label: "Title", live: () => retitle(q.title || id) })),
    field("What the journal says it's about", text(q, "about", { long: true, label: "About" })),
    h("h2", {}, "How it starts"),
    h("div", { class: "line" }, choose(how, [["npc", "Talking to someone"], ["item", "Picking up an item"], ["room", "Going into a room"], ["auto", "By itself, once it's available"]], v => {
      q.start = v === "auto" ? { auto: true } : { [v]: "" }; changed(true); }, "How it starts"),
      how && how !== "auto" ? picker(how, q.start[how], v => { q.start = { [how]: v }; changed(true); }) : null,
      how === "npc" ? talkLink(q.start.npc, "offer", id) : null, how === "item" ? placeLink("item", q.start.item) : null),
    h("h2", {}, "Requirements"), conditions(q, "needs", "None: it's available from the start of the game."),
    h("h2", {}, "What the cat says to itself"), [["start", "Once it's begun"], ["done", "Once it's done"]].map(([k, label]) => {
      const said = (q.thinks || {})[k];
      return h("div", {}, h("div", { class: "cap" }, label), said ? linesEditor(said, () => { delete q.thinks[k]; if (!Object.keys(q.thinks).length) delete q.thinks; }, true)
        : button("+ A few words", () => { q.thinks = q.thinks || {}; q.thinks[k] = [{ text: "" }]; changed(true); })); }),
    h("h2", {}, "Steps"), h("div", { class: "note" }, "One after another. A step's objectives can be done in any order."),
    q.steps.map((s, i) => drawStep(id, q, s, i)),
    button("+ Add a step", () => { const used = q.steps.map(s => s.id); let n = q.steps.length + 1; while (used.includes("step_" + n)) n++; q.steps.push({ id: "step_" + n, objectives: [] }); changed(true); }),
    h("h2", {}, "How it ends"),
    h("div", { class: "line" }, choose(q.hand_in || "", [["", "By itself, after the last step"]].concat(options("npc").map(([v, t]) => [v, "Handed in to " + t])), v => { if (v) q.hand_in = v; else delete q.hand_in; changed(true); }, "Handed in to"),
      q.hand_in ? talkLink(q.hand_in, "hand_in", id) : null),
    h("h2", {}, "Rewards"), rewards(q, "rewards"),
    q.steps.some(s => (s.objectives || []).some(o => o.optional)) || (q.bonus || []).length ? [h("h2", {}, "Bonus, for doing every optional objective"), rewards(q, "bonus")] : null));
  p.replaceChildren(nav, main);
}
async function copyQuest(id) {
  const ans = await askId("Duplicate quest", Object.keys(quests()), h("div", { class: "note" }, "A draft, without the conversations: each character needs new ones."), { id: "", name: quests()[id].title });
  if (!ans) return;
  quests()[ans.id] = Object.assign(JSON.parse(JSON.stringify(quests()[id])), { title: ans.name, draft: true });
  pick.quests = ans.id; changed(true);
}
function drawStep(id, q, s, i) {
  s.objectives = s.objectives || [];
  const add = choose("", Object.entries(OBJECTIVES), type => {
    const used = q.steps.flatMap(x => (x.objectives || []).map(o => o.id)); let oid = type, n = 2;
    while (used.includes(oid)) oid = type + "_" + n++;
    s.objectives.push(Object.assign({ id: oid, type }, ["item", "deliver", "defeat"].includes(type) ? { count: 1 } : type === "explore" ? { what: "rooms", count: 1 } : {}, { text: "" })); changed(true);
  }, "Add an objective");
  add.options[0].textContent = "+ Add an objective"; add.style.maxWidth = "240px";
  return h("div", { class: "card" }, h("div", { class: "head" }, h("h3", {}, "Step " + (i + 1)), h("span", { class: "idline" }, s.id),
    button("Rename id", () => rename("step", id + "/" + s.id, () => draw()), "small plain"), h("span", { class: "push" }), arrows(q.steps, i),
    button("Delete step", () => { q.steps.splice(i, 1); changed(true); }, "small warn")),
    s.objectives.map((o, n) => drawObjective(id, s, o, n)), h("div", { class: "line" }, add));
}
function drawObjective(id, s, o, i) {
  const set = key => v => { o[key] = v; changed(true); };
  const type = choose(o.type, Object.entries(OBJECTIVES), v => {
    for (const k of ["item", "creature", "foe", "room", "object", "flag", "npc", "count", "spot", "breakable", "what", "zone", "rank", "with"]) delete o[k];
    o.type = v; if (["item", "deliver", "defeat", "explore"].includes(v)) o.count = 1; if (v === "explore") o.what = "rooms"; changed(true);
  }, "Kind of objective");
  const bits = [type];
  if (["item", "deliver"].includes(o.type)) bits.push(number(o, "count", { label: "How many" }), picker("item", o.item, set("item")));
  const may = key => v => { if (v) o[key] = v; else delete o[key]; changed(true); };
  const zones = options("zone").map(([z, t]) => ["zone:" + z, "in the " + t]);
  if (o.type === "defeat") bits.push(number(o, "count", { label: "How many" }), picker("creature", o.creature, set("creature")),
    choose(o.room ? "room:" + o.room : o.zone ? "zone:" + o.zone : "", [["", "anywhere"]].concat(zones, options("room").map(([r, t]) => ["room:" + r, "in the room: " + t])), v => {
      delete o.room; delete o.zone; if (v) { const [k, id] = v.split(":"); o[k] = id; } changed(true); }, "Where"),
    choose(o.rank || "", [["", "of any rank"], ["elite", "elite or ultra"], ["ultra", "ultra only"]], may("rank"), "Rank"),
    choose(o.with || "", [["", "in any way"]].concat(C.lists.moves.map(m => [m, MOVES[m] || m])), may("with"), "How"));
  if (o.type === "explore") bits.push(number(o, "count", { label: "How many" }), choose(o.what, [["rooms", "rooms"], ["beds", "cat beds"]], set("what"), "What to find"),
    choose(o.zone ? "zone:" + o.zone : "", [["", "anywhere"]].concat(zones), v => may("zone")(v.slice(5)), "Where"));
  if (o.type === "spot") bits.push(picker("spot", o.spot, set("spot")));
  if (o.type === "break") bits.push(picker("breakable", o.breakable, set("breakable")));
  if (o.type === "room") bits.push(picker("room", o.room, set("room")));
  if (o.type === "foe") bits.push(picker("foe", o.foe, set("foe")));
  if (["talk", "deliver"].includes(o.type)) bits.push(h("span", { class: "count" }, o.type === "deliver" ? "to" : ""), picker("npc", o.npc, set("npc")));
  if (o.type === "use") {
    const value = o.object ? "object:" + o.object : o.flag || "";
    bits.push(choose(value, options("object").map(([v, t]) => ["object:" + v, t]).concat(flags().filter(f => f.startsWith("door:")).concat(rests(), switches()).map(f => [f, flagName(f)])), v => {
      delete o.object; delete o.flag; if (v.startsWith("object:")) o.object = v.slice(7); else o.flag = v; changed(true); }, "What to use"));
  }
  // Needed, an extra, or one of a few ways (those with the same `either`).
  const groups = [...new Set(s.objectives.map(x => x.either).filter(Boolean))]; let fresh = 1;
  while (groups.includes("ways_" + fresh)) fresh++;
  const part = choose(o.either ? "either:" + o.either : o.optional ? "optional" : "", [["", "Needed"], ["optional", "Optional, for the bonus"]].concat(groups.map(g => ["either:" + g, "Any one of these will do: " + g]),
    [["either:ways_" + fresh, "Any one of these will do (new group)"]]), v => {
    delete o.optional; delete o.either; if (v === "optional") o.optional = true; else if (v) o.either = v.slice(7); changed(true); }, "How it counts");
  part.style.maxWidth = "290px";
  return h("div", { class: "card" + (o.either ? " either" : "") }, h("div", { class: "line" }, bits),
    h("div", { class: "line" }, h("div", { class: "grow" }, h("span", { class: "cap" }, "In the journal"), text(o, "text", { label: "Objective text" })),
      h("div", { class: "grow" }, h("span", { class: "cap" }, "Hint (optional)"), text(o, "hint", { optional: true, label: "Hint" }))),
    h("div", { class: "head" }, part,
      ["talk", "deliver"].includes(o.type) ? talkLink(o.npc, "objective", id + "/" + o.id) : null,
      o.type === "item" ? placeLink("item", o.item) : o.type === "foe" ? placeLink("foe", o.foe) : o.type === "spot" ? placeLink("spot", o.spot) : o.type === "break" ? placeLink("breakable", o.breakable) : o.type === "use" && o.object ? placeLink("object", o.object) : null,
      h("span", { class: "push" }), h("span", { class: "idline" }, o.id), button("Rename id", () => rename("objective", id + "/" + o.id, () => draw()), "small plain"),
      arrows(s.objectives, i), button("Delete", () => { s.objectives.splice(i, 1); changed(true); }, "small warn")),
    wrongs("quest", id, "", id + "/" + o.id));
}
const rewardsOf = q => (q.rewards || []).concat(q.bonus || []).flatMap(r => r.type === "choice" ? r.of || [] : [r]);
function rewardName(r) {
  const about = r.id ? nameOf(r.type, r.id) : r.amount;
  return r.text || (REWARDS[r.type] || r.type).replace(", %", "") + (about ? ": " + about + (r.type.startsWith("stamina_") ? "%" : "") : "");
}
// `inChoice`: these are what there is to choose from.
function rewards(box, key, inChoice) {
  const list = box[key] || [];
  const put = () => { if (list.length) box[key] = list; else delete box[key]; changed(true); };
  const add = choose("", Object.entries(REWARDS).filter(([t]) => t !== "choice" || !inChoice && key !== "gives"), type => { list.push(Object.assign({ type }, { max_energy: { amount: 25 }, max_stamina: { amount: 5 }, open: { door: "", text: "" }, stamina_regen: { amount: 25 }, stamina_cost: { amount: 10 },
    reveal: { zone: "" }, world: { flag: "", text: "" }, bed: { room: "" }, choice: { of: [] } }[type] || {})); put(); }, "Add a reward");
  add.options[0].textContent = "+ Add a reward"; add.style.maxWidth = "220px";
  return h("div", {}, list.map((r, i) => {
    const cut = button("Remove", () => { list.splice(i, 1); put(); }, "small plain");
    if (r.type === "choice") return h("div", { class: "nest" }, h("div", { class: "head" }, h("h3", {}, "The player chooses one of these"), h("span", { class: "push" }), cut), rewards(r, "of", true));
    const bits = [h("span", { class: "count", style: "min-width:110px" }, REWARDS[r.type] || r.type)];
    if (r.type === "reveal") bits.push(choose(r.zone === "" ? "" : r.zone !== undefined ? "zone:" + r.zone : "rooms", options("zone").map(([z, t]) => ["zone:" + z, "all of the " + t]).concat([["rooms", "some rooms"]]), v => {
      delete r.zone; delete r.room; if (v === "rooms") r.room = []; else r.zone = v.slice(5); changed(true); }, "Which part of the map"));
    if (r.type === "reveal" && r.zone === undefined) {
      const rooms = Array.isArray(r.room) ? r.room : [r.room];
      const more = choose("", options("room").filter(([v]) => !rooms.includes(v)), v => { r.room = rooms.concat(v); changed(true); }, "Add a room"); more.options[0].textContent = "+ Add a room";
      bits.push(rooms.map(x => button(nameOf("room", x) + " \u00d7", () => { r.room = rooms.filter(y => y !== x); changed(true); }, "small", "Take it off")), more);
    }
    if (r.type === "world") bits.push(choose(r.flag, switches().map(f => [f, flagName(f)]), v => { r.flag = v; changed(true); }, "What changes"));
    if (r.type === "bed") bits.push(choose(r.room, options("room").filter(([v]) => C.rooms[v].bed), v => { r.room = v; changed(true); }, "Whose bed"),
      choose(r.closed ? "closed" : "", [["", "opened to fast travel"], ["closed", "closed to fast travel"]], v => { if (v) r.closed = true; else delete r.closed; changed(true); }, "Open or closed"));
    if (["max_energy", "max_stamina", "stamina_regen", "stamina_cost"].includes(r.type)) bits.push(number(r, "amount", { label: "How much" }));
    if (["ability", "equipment", "item", "milestone"].includes(r.type)) bits.push(picker(r.type, r.id, v => { r.id = v; changed(true); }));
    if (r.type === "item") bits.push(number(r, "count", { label: "How many" }));
    if (r.type === "open") bits.push(picker("door", r.door, v => { r.door = v; changed(true); }));
    if (["open", "milestone", "world", "reveal", "bed"].includes(r.type)) bits.push(text(r, "text", { optional: !["open", "world"].includes(r.type), label: "What the banner says",
      hint: r.type === "milestone" ? "What the banner says (left out: nothing)" : ["reveal", "bed"].includes(r.type) ? "What the banner says (left out: which)" : "What the banner says" }));
    bits.push(cut);
    return h("div", { class: "line" }, bits);
  }), h("div", { class: "line" }, add));
}
function whereIs(kind, id) { return Object.entries(M.placed).flatMap(([room, ts]) => ts.filter(t => t.kind === kind && t.id === id).map(t => ({ room, t }))); }
function placeLink(kind, id) {
  if (!id) return null;
  const at = whereIs(kind, id);
  return button(at.length ? "In " + [...new Set(at.map(a => nameOf("room", a.room)))].join(", ") + (at.length > 1 ? " (" + at.length + ")" : "") : "Put it in a room", () => {
    if (at.length) { pick.rooms = at[0].room; room.selected = at[0].t; } else { room.adding = { kind, id }; }
    show("rooms");
  }, "small plain");
}

// --- Characters ------------------------------------------------------------------------------
async function newNpc() {
  const kind = h("select", { "aria-label": "Kind" }, C.lists.npcKinds.map(k => h("option", { value: k }, k)));
  const like = h("select", { "aria-label": "Looks like" }, options("npc").map(([v, t]) => h("option", { value: v }, t)));
  const ans = await askId("New character", Object.keys(M.npcs), [h("div", { class: "field" }, h("label", {}, "Kind"), kind),
    h("div", { class: "field" }, h("label", {}, "Borrow the look of (until it has art of its own)"), like)]);
  if (!ans) return;
  M.npcs[ans.id] = { name: ans.name, draft: true, kind: kind.value, look: look(like.value), places: [], scratched: ["Hey!"], talks: [{ id: "idle", lines: [{ text: "Hello." }] }] };
  if (kind.value === "human") M.npcs[ans.id].understands = false;
  pick.characters = ans.id; pick.talk = "idle"; changed(true);
}
function drawCharacters(p) {
  const ids = Object.keys(M.npcs);
  if (!M.npcs[pick.characters]) pick.characters = ids[0] || "";
  const nav = h("div", { class: "nav" }, button("+ New character", newNpc, ""), h("div", { style: "height:8px" }), ids.map(id => h("button", { class: "item" + (id === pick.characters ? " on" : ""),
    onclick: () => { pick.characters = id; pick.talk = ""; draw(true); } }, face(id), h("span", { class: "name" }, nameOf("npc", id)), M.npcs[id].draft ? h("span", { class: "tag draft" }, "draft") : null, dot("npc", id))));
  const id = pick.characters, n = M.npcs[id];
  if (!n) { p.replaceChildren(nav, h("div", { class: "main" })); return; }
  n.places = n.places || []; n.scratched = n.scratched || [];
  const talks = talksOf(id);
  const looks = C.lists.art.filter(a => a.endsWith("_head")).map(a => a.slice(0, -5)).filter(a => a in M.npcs || C.lists.art.includes(a));
  const main = h("div", { class: "main" }, h("div", { class: "inner" },
    h("div", { class: "head" }, face(id), h("h1", {}, n.name || id), n.draft ? h("span", { class: "tag draft" }, "draft") : null, h("span", { class: "push" }),
      button("Delete", () => remove("npc", id, () => { pick.characters = ""; draw(); }), "small warn")),
    h("div", { class: "line" }, h("span", { class: "idline" }, id), button("Rename id", () => rename("npc", id, v => { pick.characters = v; draw(); }), "small plain"), draftTick(n)),
    wrongs("npc", id),
    h("div", { class: "line" }, h("div", { class: "grow" }, field("Name", text(n, "name", { label: "Name", live: () => retitle(n.name || id) }))),
      h("div", { class: "grow" }, field("Kind", choose(n.kind, C.lists.npcKinds.map(k => [k, k]), v => { n.kind = v; changed(true); }, "Kind"))),
      h("div", { class: "grow" }, field("Drawn as", choose(look(id), looks.filter(l => l === id || l in M.npcs).map(l => [l, l === id ? "Itself" : "Borrows " + nameOf("npc", l) + "'s look"]), v => { if (v === id) delete n.look; else n.look = v; changed(true); }, "Drawn as")))),
    h("div", { class: "cap" }, "Drawn differently (another picture, laid out the same)"),
    choose((n.later || {}).art || "", [["", "Never"]].concat(C.lists.art.filter(a => !a.includes("/") && !/_head$|^mark_|^door$/.test(a) && a !== id).map(a => [a, a.replace(/_/g, " ")])),
      v => { if (v) n.later = { art: v, when: (n.later || {}).when || {} }; else delete n.later; changed(true); }, "Drawn differently"),
    n.later ? conditions(n.later, "when", "Say when.") : null,
    tick("Understands the cat (if not, it hears a meow)", n.understands !== false, on => { if (on) delete n.understands; else n.understands = false; changed(true); }),
    h("h2", {}, "Where they live"), h("div", { class: "note" }, "The first of these whose conditions are so. They move when the cat next comes into a room."),
    n.places.map((pl, i) => {
      const at = whereIs("npc", id).find(a => a.room === pl.room);
      return h("div", { class: "card" }, h("div", { class: "line" }, picker("room", pl.room, v => { pl.room = v; changed(true); }),
        pl.room ? at ? button("At " + at.t.x + ", " + at.t.y + ": show it", () => { pick.rooms = pl.room; room.selected = at.t; show("rooms"); }, "small plain") :
          button("Put them there", () => { pick.rooms = pl.room; room.adding = { kind: "npc", id }; show("rooms"); }) : null,
        h("span", { class: "push" }), arrows(n.places, i), button("Delete", () => { n.places.splice(i, 1); changed(true); }, "small warn")), conditions(pl, "when", "Always."));
    }), button("+ Add a place", () => { n.places.push({ room: "" }); changed(true); }),
    h("h2", {}, "When scratched"), n.scratched.map((_, i) => h("div", { class: "line" }, text(n.scratched, i, { label: "When scratched" }), button("Remove", () => { n.scratched.splice(i, 1); changed(true); }, "small plain"))),
    button("+ Add a line", () => { n.scratched.push(""); changed(true); }),
    h("h2", {}, "Conversations"), h("div", { class: "note" }, "Quests first (taking one in, an objective, an offer), then the first of the rest not yet heard, from the top."),
    talks.map((t, i) => drawTalk(id, t, i)),
    button("+ Add small talk", () => { const used = talks.map(t => t.id); let k = 1; while (used.includes("talk_" + k)) k++; talks.unshift({ id: "talk_" + k, lines: [{ text: "" }] }); pick.talk = "talk_" + k; changed(true); })));
  const t = talks.find(x => x.id === pick.talk);
  const aside = h("div", { class: "aside" }, h("h3", {}, "Preview"));
  if (t) preview(aside, id, t); else aside.append(h("div", { class: "note" }, "Open a conversation to play it here."));
  p.replaceChildren(nav, main, aside);
}
function drawTalk(npc, t, i) {
  const talks = talksOf(npc), kind = kindOf(t), isOpen = pick.talk === t.id;
  const first = (t.lines || []).find(l => l.text);
  const head = h("div", { class: "head" }, button(isOpen ? "▾" : "▸", () => { pick.talk = isOpen ? "" : t.id; draw(true); }, "small", isOpen ? "Close" : "Open"),
    h("b", {}, t.id), h("span", { class: "tag " + kind }, kind ? TALKS[kind] + ": " + nameOf("quest", questOf(t)) : "Small talk"), t.draft ? h("span", { class: "tag draft" }, "draft") : null,
    h("span", { class: "push" }), arrows(talks, i));
  head.firstChild.setAttribute("aria-expanded", isOpen);
  if (!isOpen) return h("div", { class: "card" + (t.draft ? " off" : "") }, head, first ? h("div", { class: "note" }, first.text) : null, wrongs("npc", npc, t.id));
  t.lines = t.lines || [];
  const target = () => {
    if (!kind) return null;
    const mine = Object.entries(quests());
    const set = v => { t[kind] = v; changed(true); };
    if (kind === "objective") return choose(t.objective, mine.flatMap(([q, info]) => (info.steps || []).flatMap(s => (s.objectives || []).filter(o => ["talk", "deliver"].includes(o.type) && o.npc === npc)
      .map(o => [q + "/" + o.id, (info.title || q) + ": " + (o.text || o.id)]))), set, "Which objective");
    return picker("quest", t[kind], set);
  };
  return h("div", { class: "card" }, head, wrongs("npc", npc, t.id),
    h("div", { class: "line" }, choose(kind, Object.entries(TALKS), v => {
      for (const k of ["offer", "hand_in", "objective", "during", "last"]) delete t[k];
      if (v) t[v] = ""; if (v === "offer") { t.accept = t.accept || { text: "I'll do it." }; t.decline = t.decline || { text: "Not now." }; } else { delete t.accept; delete t.decline; }
      changed(true); }, "Kind of conversation"), target()),
    h("div", { class: "cap" }, "Only when"), conditions(t, "when", kind ? "Whenever the quest calls for it." : "Any time."),
    kind ? null : tick("Kept for last: only when there's nothing else to say", !!t.last, on => { if (on) t.last = true; else delete t.last; changed(true); }),
    h("h2", {}, "The first time"), linesEditor(t.lines),
    kind === "offer" ? h("div", { class: "nest" }, ["accept", "decline"].map(k => { t[k] = t[k] || { text: "" }; return replyEditor(t[k], k === "accept" ? "Takes the quest" : "Turns it down (the offer stays open)"); })) : null,
    ["objective", "hand_in"].includes(kind) ? null : [h("h2", {}, "After that"), (t.again || []).length ? linesEditor(t.again, () => { delete t.again; }) :
      h("div", { class: "line" }, h("span", { class: "note" }, "Says the same again."), button("Write a shorter version", () => { t.again = [{ text: "" }]; changed(true); }))],
    h("div", { class: "head", style: "margin-top:16px" }, kind ? null : tick("Draft (left out of the game)", !!t.draft, on => { if (on) t.draft = true; else delete t.draft; changed(true); }),
      h("span", { class: "push" }), button("Rename id", () => rename("talk", npc + "/" + t.id, v => { pick.talk = v.split("/")[1]; draw(); }), "small plain"),
      button("Delete conversation", () => { talks.splice(i, 1); pick.talk = ""; changed(true); }, "small warn")));
}
// How a line fits the bubble: 27 letters across, 4 lines a page.
function pages(s) {
  const out = [[]]; let line = "";
  const put = l => { if (out[out.length - 1].length >= 4) out.push([]); out[out.length - 1].push(l); };
  for (const word of s.split(" ").filter(Boolean)) {
    const longer = line ? line + " " + word : word;
    if (longer.length > 27 && line) { put(line); line = word; } else line = longer;
  }
  put(line); return out;
}
const fits = s => { const p = pages(s); return [p.length > 1 ? p.length + " bubbles" : p[0].length + (p[0].length === 1 ? " line" : " lines"), false]; };
// `alone`: the cat, talking to itself: nobody else to speak, and no replies.
function linesEditor(list, whenEmpty, alone) {
  const live = () => replay();
  return h("div", {}, list.map((l, i) => {
    const cut = () => { list.splice(i, 1); if (!list.length && whenEmpty) whenEmpty(); changed(true); };
    if (l.replies) return h("div", { class: "card" }, h("div", { class: "head" }, h("h3", {}, "The player picks a reply"), h("span", { class: "push" }), arrows(list, i), button("Remove", cut, "small plain")),
      l.replies.map((r, n) => replyEditor(r, "Reply " + (n + 1), l.replies.length > 2 ? () => { l.replies.splice(n, 1); changed(true); } : null)),
      l.replies.length < 4 ? button("+ Add a reply", () => { l.replies.push({ text: "", then: [{ text: "" }] }); changed(true); }) : null);
    return h("div", { class: "line", style: "align-items:flex-start;flex-wrap:nowrap" },
      h("div", { style: "width:112px;flex:none" }, alone ? null : choose(l.who || "npc", [["npc", "They say"], ["cat", "The cat says"]], v => { if (v === "cat") { l.who = v; delete l.means; } else delete l.who; changed(true); }, "Who speaks"),
        h("div", { style: "height:4px" }), choose(l.mood || "plain", C.lists.moods.map(m => [m, m]), v => { if (v === "plain") delete l.mood; else l.mood = v; changed(true); }, "Mood")),
      h("div", { style: "flex:1" }, text(l, "text", { long: true, count: fits, live, label: "Line" }),
        alone || l.who === "cat" ? null : text(l, "means", { optional: true, live, label: "What it means", hint: "What it means, if it isn't in plain words (baby talk)" })), h("div", { style: "flex:none" }, arrows(list, i), " ", button("Remove", cut, "small plain")));
  }), h("div", { class: "line" }, button("+ Line", () => { list.push({ text: "" }); changed(true); }), alone ? null : button("+ Replies to pick from", () => {
    list.push({ replies: [{ text: "", then: [{ text: "" }] }, { text: "", then: [{ text: "" }] }] }); changed(true); })));
}
function replyEditor(r, label, cut) {
  const most = C.lists.replyLetters;
  r.then = r.then || [];
  return h("div", { class: "nest" }, h("div", { class: "head" }, h("span", { class: "cap" }, label), h("span", { class: "push" }), cut ? button("Remove", cut, "small plain") : null),
    h("div", { class: "line" }, text(r, "text", { label, count: s => [s.length + " of " + most, s.length > most || !s.length], live: () => replay() })),
    h("div", { class: "cap" }, "They answer"), linesEditor(r.then));
}

// --- The talk bubble ------------------------------------------------------------------------------
// Plays a conversation as the game does. `end(accepted)` when it's over.
const MEOWS = ["Mrow!", "Meow?", "Mrrp.", "Miaow!", "Mew."];
let playing = 0, replay = () => {};
function play(box, npc, t, lines, end) {
  const mine = ++playing, who = M.npcs[npc];
  let queue = JSON.parse(JSON.stringify(lines || [])), accepted = false, meow = 0, asked = null;
  if (kindOf(t) === "offer") queue.push({ offer: true });
  const bubble = (name, head, back, mood) => {
    const words = h("div", { class: "words" }), art = h("div", { class: "head24", style: "background-image:url(art/" + head + "_head.png);background-color:" + (HEAD_BACK[back] || HEAD_BACK.cat) });
    const row = Math.max(0, C.lists.moods.indexOf(mood || "plain"));
    const pose = c => { art.style.backgroundPosition = -48 * c + "px " + -48 * row + "px"; }; pose(0);
    return { el: h("div", { class: "bubble" }, name ? h("span", { class: "who" }, name) : null, art, words), words, pose };
  };
  const clock = f => { const id = setInterval(() => { if (mine !== playing || !box.isConnected) clearInterval(id); else f(id); }, 24); return id; };
  const next = () => {
    if (mine !== playing) return;
    if (!queue.length) { end(accepted); return; }
    const beat = queue.shift();
    if (beat.replies || beat.offer) return pickReply(beat.offer ? [t.accept || {}, t.decline || {}] : beat.replies, !!beat.offer);
    const said = pages(beat.text || "..."), means = beat.means ? pages("(" + beat.means + ")") : [];
    if (means.length === 1 && said[said.length - 1].length + means[0].length <= 4) said[said.length - 1].push(...means[0]); else said.push(...means);
    say(beat, said, 0);
  };
  const say = (beat, all, n) => {
    const cat = beat.who === "cat", b = cat ? bubble("", "sam", "cat", beat.mood) : bubble(who.name || npc, look(npc), who.kind, beat.mood);
    const full = all[n].join("\n"); let shown = 0; asked = b.el;
    const go = () => { if (mine !== playing) return; if (shown < full.length) shown = full.length; else if (n < all.length - 1) say(beat, all, n + 1); else next(); };
    b.el.tabIndex = 0; b.el.style.cursor = "pointer"; b.el.onclick = go;
    b.el.onkeydown = e => { if (e.key === "Enter" || e.key === " ") { e.preventDefault(); go(); } };
    const mark = h("span", { class: "go", hidden: true }, "▾"); b.el.append(mark);
    box.replaceChildren(b.el); if (document.activeElement === document.body) b.el.focus({ preventScroll: true });
    let ticks = 0;
    clock(id => { ticks++; shown = Math.min(full.length, shown + 1); b.words.textContent = full.slice(0, shown); b.pose(shown < full.length ? [2, 3, 0, 3][(ticks >> 2) % 4] : 0);
      if (shown >= full.length) { mark.hidden = false; if (!b.el.isConnected) clearInterval(id); } });
  };
  const pickReply = (replies, offer) => {
    const b = bubble("", "sam", "cat");
    replies.forEach((r, i) => b.words.append(h("button", { onclick: () => {
      if (offer && i === 0) accepted = true;
      queue = JSON.parse(JSON.stringify(r.then || [])).concat(queue);
      if (who.understands === false) queue.unshift({ who: "cat", mood: "happy", text: MEOWS[meow++ % MEOWS.length] });
      next(); } }, r.text || "...")));
    if (asked) { asked = asked.cloneNode(true); asked.classList.add("asked"); }
    box.replaceChildren(...[asked, b.el].filter(Boolean)); asked = null;
    b.words.firstChild.focus({ preventScroll: true });
  };
  next();
}
function preview(aside, npc, t) {
  const box = h("div", {}); let again = false;
  const start = () => play(box, npc, t, again && (t.again || []).length ? t.again : t.lines, accepted => {
    box.replaceChildren(h("div", { class: "note" }, kindOf(t) === "offer" ? accepted ? "The quest begins." : "The offer stays open." : "That's all."), button("Play it again", start)); });
  aside.append(h("div", { class: "head", style: "margin-top:6px" }, h("b", {}, t.id), h("span", { class: "push" }),
    (t.again || []).length ? tick("Heard before", false, on => { again = on; start(); }) : null, button("From the start", start)), box);
  let timer = 0;
  replay = () => { clearTimeout(timer); timer = setTimeout(() => { if (box.isConnected) { const f = document.activeElement; start(); if (f && f.isConnected) f.focus({ preventScroll: true }); } }, 500); };
  setTimeout(() => { if (box.isConnected) start(); }, 0);
}

// --- Things ----------------------------------------------------------------------------------------
async function newThing(kind) {
  const ans = await askId("New " + ONE[kind], Object.keys(table(kind)));
  if (!ans) return;
  const icon = C.lists.art.filter(a => a.startsWith("icons/")).map(a => a.slice(6))[0];
  table(kind)[ans.id] = { item: { name: ans.name, icon, about: "" }, equipment: { name: ans.name, slot: "collar", icon, about: "" }, foe: { name: ans.name, creature: "rat_grey", size: 2 },
    door: { locked: "Locked." }, object: { name: ans.name, prompt: "use" }, spot: { name: ans.name },
    breakable: { name: ans.name, art: C.lists.breakableArt[0] }, lesson: { text: "{jump}: jump" }, milestone: ans.name }[kind];
  pick.thing = kind + "|" + ans.id; changed(true);
}
function drawThings(p) {
  const icons = C.lists.art.filter(a => a.startsWith("icons/")).map(a => a.slice(6));
  const main = h("div", { class: "main" }, h("div", { class: "inner" }, Object.keys(THING_NAMES).map(kind => {
    const t = table(kind);
    return [h("h2", { id: "things-" + kind }, THING_NAMES[kind]), Object.keys(t).map(id => {
      const x = t[id], bits = [];
      const row = (...kids) => bits.push(h("div", { class: "line" }, kids));
      const cell = (label, el) => h("div", { class: "grow" }, h("span", { class: "cap" }, label), el);
      if (kind === "milestone") row(cell("What it means (only for you)", text(t, id, { label: "What it means" })));
      if (kind === "item" || kind === "equipment") {
        row(h("img", { class: "face", src: "art/icons/" + (x.icon || id) + ".png", alt: "" }), cell("Name", text(x, "name", { label: "Name" })),
          cell("Picture", choose(x.icon || id, icons.map(i => [i, i === id ? "Its own" : i]), v => { if (v === id) delete x.icon; else x.icon = v; changed(true); }, "Picture")),
          kind === "equipment" ? cell("Slot", choose(x.slot, C.lists.slots.map(s => [s, s]), v => { x.slot = v; changed(true); }, "Slot")) : null);
        row(cell("What the bag says about it", text(x, "about", { long: true, label: "About" })));
        if (kind === "item") bits.push(h("div", { class: "cap" }, "Gives, as it's picked up (an upgrade rather than something to carry)"), rewards(x, "gives"),
          h("div", { class: "cap" }, "Lies in its room only when"), conditions(x, "when", "From the start."));
      }
      if (kind === "foe") row(cell("Name", text(x, "name", { label: "Name" })), cell("Creature", choose(x.creature, C.lists.creatures.map(c => [c, nameOf("creature", c)]), v => {
        x.creature = v; for (const a of whereIs("foe", id)) a.t.creature = v; changed(true); }, "Creature")), cell("Size", choose(String(x.size || 1), [["1", "Normal"], ["2", "Twice as big"], ["3", "Three times"]], v => { x.size = +v; changed(true); }, "Size")));
      if (kind === "door") row(cell("What a cat's told while it's locked", text(x, "locked", { label: "While locked" })),
        cell("Bolted on", choose(x.latch || "", [["", "Neither side: a quest opens it"], ["left", "The left"], ["right", "The right"], ["above", "The top"], ["below", "The underside"]], v => { if (v) x.latch = v; else delete x.latch; changed(true); }, "Bolted on")));
      if (kind === "object") row(cell("Name", text(x, "name", { label: "Name" })), cell("The prompt (Up: ...)", text(x, "prompt", { label: "Prompt" })),
        cell("Effect", choose(x.effect || "", [["", "None"], ["notes", "Musical notes"]], v => { if (v) x.effect = v; else delete x.effect; changed(true); }, "Effect"))),
        row(cell("What the cat makes of it: a line each time, in turn (a line each)", lines(x, "says", "What it says")));
      if (kind === "breakable") {
        row(h("img", { class: "face", src: "breakable/" + x.art + ".png", alt: "" }), cell("Name", text(x, "name", { label: "Name" })),
          cell("Picture", choose(x.art, C.lists.breakableArt.map(a => [a, a.replace(/_/g, " ")]), v => { x.art = v; changed(true); }, "Picture")));
        row(cell("Breaks", choose(x.with || "", [["", "with any scratch or move"]].concat(C.lists.moves.map(m => [m, "only " + (MOVES[m] || m)])), v => { if (v) x.with = v; else { delete x.with; delete x.sturdy; delete x.solid; } changed(true); }, "Breaks")),
          x.with ? cell("Otherwise, it says", text(x, "sturdy", { optional: true, label: "Otherwise", hint: "It hardly moved." })) : null,
          cell("Shouted from another room when it goes", text(x, "shout", { optional: true, label: "Shout", hint: "Nothing" })));
        if (x.with === "pounce") row(tick("In the way: the cat stands on it, and pounces through", !!x.solid, on => { if (on) x.solid = true; else delete x.solid; changed(true); }));
        bits.push(h("div", { class: "cap" }, "Can't be broken until"), conditions(x, "when", "It can be from the start."));
        if (x.when && Object.keys(x.when).length) row(cell("Until then, it says", text(x, "early", { optional: true, label: "Until then", hint: "Not yet." })));
      }
      if (kind === "lesson") {
        row(cell("Shown while the cat's there. The controls, as they're bound: " + C.lists.controls.map(c => "{" + c + "}").join(" "), text(x, "text", { long: true, label: "Text" })));
        bits.push(h("div", { class: "cap" }, "Only when"), conditions(x, "when", "Always."));
      }
      if (kind === "spot") row(cell("Name (only for you)", text(x, "name", { label: "Name" })));
      return h("div", { class: "card", id: "thing-" + kind + "-" + id }, bits, h("div", { class: "head" }, h("span", { class: "idline" }, id), button("Rename id", () => rename(kind, id, () => draw()), "small plain"),
        ["item", "foe", "door", "object", "spot", "breakable", "lesson"].includes(kind) ? placeLink(kind, id) : null, h("span", { class: "push" }), dot(kind, id), button("Delete", () => remove(kind, id, () => draw()), "small warn")), wrongs(kind, id));
    }), button("+ Add", () => newThing(kind))];
  })));
  p.replaceChildren(h("div", { class: "nav" }, Object.keys(THING_NAMES).map(k => h("button", { class: "item", onclick: () => document.getElementById("things-" + k).scrollIntoView({ block: "start" }) },
    h("span", { class: "name" }, THING_NAMES[k]), h("span", { class: "count" }, Object.keys(table(k)).length)))), main);
  if (pick.thing) { const [k, id] = pick.thing.split("|"), e = document.getElementById("thing-" + k + "-" + id); pick.thing = null; if (e) e.scrollIntoView({ block: "center" }); }
}

// --- Rooms ------------------------------------------------------------------------------------------
const room = { selected: null, adding: null, drag: null, canvas: null, scale: 1 };
// What's placed as a block of tiles from its top left, and how big to begin with.
const BLOCKS = { door: [1, 4], spot: [3, 2], lesson: [6, 4] };
const pictures = {};
function picture(src) {
  if (!pictures[src]) { const i = pictures[src] = new Image(); i.onload = () => { i.ok = true; if (tab === "rooms") drawRoom(); }; i.src = src; }
  return pictures[src];
}
function drawRooms(p) {
  const ids = options("room").map(o => o[0]);
  if (!C.rooms[pick.rooms]) pick.rooms = room.adding && ids.find(r => (M.placed[r] || []).length) || ids[0];
  const things = M.placed[pick.rooms] = M.placed[pick.rooms] || [];
  if (!things.includes(room.selected)) room.selected = null;
  const nav = h("div", { class: "nav" }, ids.map(id => h("button", { class: "item" + (id === pick.rooms ? " on" : ""), onclick: () => { pick.rooms = id; draw(true); } },
    h("span", { class: "name" }, C.rooms[id].name), C.unbaked.includes(id) ? h("span", { class: "tag draft" }, "bake") : null, dot("room", id), h("span", { class: "count" }, (M.placed[id] || []).length || ""))));
  room.canvas = h("canvas", { tabIndex: 0, "aria-label": "Map of " + nameOf("room", pick.rooms) + ". Arrow keys move what's selected." });
  const wrap = h("div", { class: "roomcanvas" }, room.canvas);
  const t = room.selected;
  const add = [["npc", "Character"], ["item", "Item"], ["object", "Thing to use"], ["door", "Door"], ["spot", "Spot to reach"], ["breakable", "Thing to break"], ["lesson", "Lesson"], ["foe", "Named enemy"]].map(([k, label]) => {
    const s = choose("", options(k), id => { room.adding = { kind: k, id }; draw(); }, "Add: " + label);
    s.options[0].textContent = "+ " + label + "..."; return h("div", { class: "line" }, s);
  });
  const aside = h("div", { class: "aside" }, h("h1", {}, nameOf("room", pick.rooms)), h("div", { class: "idline" }, pick.rooms), wrongs("room", pick.rooms),
    room.adding ? h("div", { class: "card" }, h("b", {}, "Click where " + nameOf(room.adding.kind, room.adding.id) + " goes"), h("div", { class: "note" }, "They stand on the bottom of the tile. Pick another room on the left if it's not this one."),
      button("Cancel", () => { room.adding = null; draw(); })) : null,
    h("h2", {}, "Selected"), t ? h("div", {}, h("div", { class: "head" }, h("b", {}, nameOf(t.kind, t.id)), h("span", { class: "tag" }, ONE[t.kind])),
      h("div", { class: "line" }, "Column", number(t, "x", { min: 0, label: "Column" }), "Row", number(t, "y", { min: 0, label: "Row" })),
      BLOCKS[t.kind] ? h("div", { class: "line" }, "Wide", number(t, "w", { label: "Tiles wide" }), "Tall", number(t, "h", { label: "Tiles tall" })) : null,
      t.kind === "object" ? h("div", { class: "line" }, "Reach, px wide", number(t, "width", { label: "Width in pixels" })) : null,
      t.kind === "breakable" ? h("div", { class: "line" }, "Nudged, px: right", number(t, "dx", { min: -64, label: "Pixels right" }), "down", number(t, "dy", { min: -64, label: "Pixels down" })) : null,
      t.kind === "foe" ? h("div", { class: "line" }, "Rank", choose(t.rank, C.lists.ranks.map(r => [r, r]), v => { t.rank = v; changed(true); }, "Rank")) : null,
      t.kind === "item" ? h("div", { class: "note" }, "Moved, it can be picked up again in a saved game that already had it.") : null,
      h("div", { class: "line" }, button("Open", () => open(t.kind === "npc" ? { kind: "npc", id: t.id } : { kind: t.kind, id: t.id })), button("Take it out of the room", () => { things.splice(things.indexOf(t), 1); room.selected = null; changed(true); }, "small warn"))) :
      h("div", { class: "note" }, "Click something to select it, and drag it to move it."),
    h("h2", {}, "Put something here"), add, h("h2", {}, "Baking"),
    h("div", { class: "note" }, "Rooms that change are baked into the game when you save" + (C.godot ? "." : ", but Godot isn't on the PATH here (or set GODOT to it).")),
    C.unbaked.includes(pick.rooms) ? [h("div", { class: "wrong" }, "This room's scene is out of date."), C.godot ? button("Bake it now", async e => {
      e.target.disabled = true; e.target.textContent = "Baking...";
      const r = await ask("api/quests/bake", { room: pick.rooms }); C.unbaked = r.unbaked; toast(r.why || "Baked"); draw(); }) : null] : null);
  p.replaceChildren(nav, wrap, aside);
  bindRoom(things); drawRoom();
}
function tileAt(e) { const b = room.canvas.getBoundingClientRect(); return [Math.floor((e.clientX - b.left - room.ox) / room.scale / TILE), Math.floor((e.clientY - b.top - room.oy) / room.scale / TILE)]; }
function boxOf(t) {
  if (BLOCKS[t.kind]) return [t.x, t.y, t.w || BLOCKS[t.kind][0], t.h || BLOCKS[t.kind][1]];
  if (t.kind === "breakable") {
    const i = picture("breakable/" + (table("breakable")[t.id] || {}).art + ".png"), w = i.ok ? i.width * 2 / TILE : 1, tall = i.ok ? i.height * 2 / TILE : 1;
    return [t.x + .5 + (t.dx || 0) / TILE - w / 2, t.y + 1 + (t.dy || 0) / TILE - tall, w, tall];
  }
  const sprite = t.kind === "npc" ? spriteOf(t.id) : null, w = sprite ? sprite.cell[0] * sprite.scale / TILE : t.kind === "object" ? (t.width || 48) / TILE : t.kind === "foe" ? 2.5 : 1;
  const tall = sprite ? sprite.cell[1] * sprite.scale / TILE : t.kind === "object" ? 2 : t.kind === "foe" ? 1.6 : 1;
  return [t.x + .5 - w / 2, t.y + 1 - tall, w, tall];
}
function spriteOf(id) { const s = (M.npcs[look(id)] || {}).sprite; return s && s.cell ? s : null; }
function bindRoom(things) {
  const c = room.canvas, keep = t => { const [w, hh] = C.rooms[pick.rooms].tiles; t.x = Math.max(0, Math.min(w - 1, t.x || 0)); t.y = Math.max(0, Math.min(hh - 1, t.y || 0)); };
  c.onpointerdown = e => {
    const [x, y] = tileAt(e);
    if (room.adding) {
      const { kind, id } = room.adding, t = { kind, id, x, y }; keep(t);
      if (BLOCKS[kind]) [t.w, t.h] = BLOCKS[kind]; if (kind === "object") t.width = 48;
      if (kind === "foe") { t.creature = table("foe")[id].creature; t.rank = "ultra"; }
      // Everything but an item is in a room once; an enemy, object or door in one room only.
      if (kind !== "item") for (const r in M.placed) if (kind !== "npc" || r === pick.rooms) M.placed[r] = M.placed[r].filter(o => o.kind !== kind || o.id !== id);
      M.placed[pick.rooms].push(t);
      if (kind === "npc") { const n = M.npcs[id]; n.places = n.places || []; if (!n.places.some(pl => pl.room === pick.rooms)) n.places.push({ room: pick.rooms }); }
      room.adding = null; room.selected = t; changed(true); return;
    }
    const b = c.getBoundingClientRect(), fx = (e.clientX - b.left - room.ox) / room.scale / TILE, fy = (e.clientY - b.top - room.oy) / room.scale / TILE;
    const hit = [...things].reverse().find(t => { const [bx, by, w, hh] = boxOf(t); return fx >= bx - .3 && fx <= bx + w + .3 && fy >= by - .3 && fy <= by + hh + .3; });
    const was = room.selected; room.selected = hit || null;
    if (hit) { room.drag = { t: hit, dx: hit.x - x, dy: hit.y - y, moved: false }; c.setPointerCapture(e.pointerId); }
    if (was !== room.selected && !hit) draw(); else drawRoom();
  };
  c.onpointermove = e => {
    if (!room.drag) return;
    const [x, y] = tileAt(e), t = room.drag.t, nx = x + room.drag.dx, ny = y + room.drag.dy;
    if (nx !== t.x || ny !== t.y) { t.x = nx; t.y = ny; keep(t); room.drag.moved = true; drawRoom(); }
  };
  c.onpointerup = () => { if (room.drag) { room.drag = null; changed(true); } };
  c.onkeydown = e => {
    const d = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key], t = room.selected;
    if (!d || !t) return;
    e.preventDefault(); t.x += d[0]; t.y += d[1]; keep(t); changed(true); room.canvas.focus();
  };
}
function drawRoom() {
  const c = room.canvas, info = C.rooms[pick.rooms];
  if (!c || !c.isConnected) return;
  const dpr = window.devicePixelRatio || 1, W = c.clientWidth, H = c.clientHeight, [tw, th] = info.tiles;
  c.width = W * dpr; c.height = H * dpr;
  const g = c.getContext("2d"), s = Math.max(.2, Math.min((W - 24) / tw / TILE, (H - 24) / th / TILE, 4));
  room.scale = s; room.ox = (W - tw * TILE * s) / 2; room.oy = (H - th * TILE * s) / 2;
  g.setTransform(dpr * s, 0, 0, dpr * s, dpr * room.ox, dpr * room.oy); g.imageSmoothingEnabled = false;
  g.fillStyle = "#322c40"; g.fillRect(0, 0, tw * TILE, th * TILE);
  const sprite = (src, x, bottom, scale) => { const i = picture(src); if (i.ok) g.drawImage(i, x - i.width * scale / 2, bottom - i.height * scale, i.width * scale, i.height * scale); };
  for (const d of info.props) {
    const x = d.x * TILE + 8 + d.dx, y = (d.y + 1) * TILE + d.dy;
    if (d.name === "bed") sprite("pickup/bed_back.png", x, y, 2); else sprite("prop/" + info.zone + "/" + d.name + ".png", x, y, 2);
  }
  g.fillStyle = "#322c4055"; g.fillRect(0, 0, tw * TILE, th * TILE);  // what's placed stands out
  const COLOURS = { "#": "#5b5470", S: "#8a744a", K: "#8a7f96", "-": "#b08850", "^": "#d04848", "!": "#e06060", "~": "#3a6fc0", L: "#3a6fc0", F: "#3a6fc0", Z: "#4d7a3a", G: "#7a7f86", C: "#8a744a", X: "#7a6a90" };
  info.rows.forEach((row, y) => { for (let x = 0; x < row.length; x++) { const col = COLOURS[row[x]]; if (col) { g.fillStyle = col; g.fillRect(x * TILE, y * TILE, TILE, row[x] === "-" ? 5 : TILE); } } });
  const px = 1 / s, label = (text, x, y, col) => {
    g.font = 11 * px + "px system-ui"; const w = g.measureText(text).width; x = Math.max(2 * px, Math.min(tw * TILE - w - 6 * px, x - w / 2));
    g.fillStyle = "#15131cd0"; g.fillRect(x - 3 * px, y - 11 * px, w + 6 * px, 14 * px); g.fillStyle = col; g.fillText(text, x, y); };
  const things = M.placed[pick.rooms] || [];
  // Enemies, and how far each keeps off an NPC while one's being placed.
  const npcs = things.filter(t => t.kind === "npc"), about = room.adding && room.adding.kind === "npc" || room.drag && room.drag.t.kind === "npc" || room.selected && room.selected.kind === "npc";
  for (const e of info.enemies.concat(things.filter(t => t.kind === "foe").map(t => ({ id: t.creature, x: t.x, y: t.y, rank: t.rank, foe: t })))) {
    const x = e.x * TILE + 8, y = (e.y + 1) * TILE - (C.lists.flying.some(f => e.id.startsWith(f)) ? 56 : 0), off = C.lists.keepOff[e.id + " " + e.rank];
    const near = npcs.some(n => Math.hypot(n.x * TILE + 8 - x, (n.y + 1) * TILE - y) < off);
    if (about || near) { g.strokeStyle = near ? "#ff6a6a" : "#ff6a6a55"; g.lineWidth = 1.5 * px; g.beginPath(); g.arc(x, y, off, 0, 7); g.stroke(); }
    if (!e.foe) { g.fillStyle = "#e65a5a"; g.beginPath(); g.arc(x, y - 6, 5, 0, 7); g.fill(); label(nameOf("creature", e.id), x, y - 16, "#ffb0b0"); }
  }
  for (const t of things) {
    const x = t.x * TILE + 8, y = (t.y + 1) * TILE, [bx, by, w, hh] = boxOf(t).map(v => v * TILE);
    if (t.kind === "npc") { const sp = spriteOf(t.id), i = picture("art/" + look(t.id) + ".png"); if (sp && i.ok) g.drawImage(i, 0, 0, sp.cell[0], sp.cell[1], bx, by, w, hh); }
    else if (t.kind === "item") sprite("art/icons/" + ((table("item")[t.id] || {}).icon || t.id) + ".png", x, y - 3, 1);
    else if (t.kind === "breakable") sprite("breakable/" + (table("breakable")[t.id] || {}).art + ".png", x + (t.dx || 0), y + (t.dy || 0), 2);
    else if (t.kind === "spot" || t.kind === "lesson") { const col = t.kind === "spot" ? "#6affc0" : "#e0b24a"; g.fillStyle = col + "2a"; g.fillRect(bx, by, w, hh); g.strokeStyle = col; g.lineWidth = px; g.setLineDash([4 * px, 3 * px]); g.strokeRect(bx, by, w, hh); g.setLineDash([]); }
    else if (t.kind === "door") { const i = picture("art/door.png"); if (i.ok) g.drawImage(i, bx, by, w, hh); }
    else { g.fillStyle = t.kind === "foe" ? "#ffcf6a" : "#6ac8ff44"; if (t.kind === "foe") { g.beginPath(); g.arc(x, y - 12, 10, 0, 7); g.fill(); } else g.fillRect(bx, by, w, hh); }
    if (t === room.selected) { g.strokeStyle = "#ffd34d"; g.lineWidth = 2 * px; g.strokeRect(bx - 2, by - 2, w + 4, hh + 4); }
    label(t.kind === "door" ? t.id : nameOf(t.kind, t.id), x, by - 6 * px, t.kind === "foe" ? "#ffcf6a" : "#fff");
  }
}

// --- Quest map -----------------------------------------------------------------------------------------
// What has to come before each quest: quests it needs, and quests that give
// the milestones, items, abilities or open doors it asks for.
function before(id) {
  const out = {}, needs = rowsDeep(quests()[id].needs);
  const start = quests()[id].start || {};
  if (start.item) needs.push({ key: "item", id: start.item });
  for (const n of needs) {
    if (n.key === "rested" && !n.id.includes("/")) out[n.id] = "and a rest";
    if (["quest", "step"].includes(n.key) && !["not_begun", "not_done", "locked", "available"].includes(n.v)) out[n.id] = n.v === "done" ? "" : STATE_NAMES[n.v] || "step " + n.v;
    for (const q in quests()) for (const r of rewardsOf(quests()[q]))
      if ((r.type === n.key && r.id === n.id) || (n.key === "flag" && (r.type === "open" && n.id === "door:" + r.door || r.type === "world" && n.id === r.flag))) out[q] = r.type === "world" ? r.text : nameOf(r.type === "open" ? "door" : r.type, r.id || r.door);
  }
  delete out[id]; return out;
}
function drawMap(p) {
  const ids = Object.keys(quests()), links = Object.fromEntries(ids.map(i => [i, before(i)])), col = {};
  const depth = (i, seen) => i in col ? col[i] : seen.includes(i) || !quests()[i] ? 0 : (col[i] = Math.max(-1, ...Object.keys(links[i]).map(b => depth(b, seen.concat(i)))) + 1);
  ids.forEach(i => depth(i, []));
  const W = 230, H = 96, GX = 110, GY = 26, rows = {}, at = {};
  ids.slice().sort((a, b) => col[a] - col[b]).forEach(i => { const r = rows[col[i]] = (rows[col[i]] || 0); at[i] = [24 + col[i] * (W + GX), 24 + r * (H + GY)]; rows[col[i]]++; });
  const NS = "http://www.w3.org/2000/svg", el = (tag, a, ...kids) => { const e = document.createElementNS(NS, tag); for (const k in a) if (k.startsWith("on")) e.addEventListener(k.slice(2), a[k]); else e.setAttribute(k, a[k]); e.append(...kids.filter(x => x !== null)); return e; };
  const short = (s, n) => s.length > n ? s.slice(0, n - 1) + "…" : s;
  const width = 48 + Math.max(1, ...ids.map(i => at[i][0] + W)), height = 48 + Math.max(1, ...ids.map(i => at[i][1] + H));
  const svg = el("svg", { class: "map", width, height, viewBox: "0 0 " + width + " " + height },
    el("defs", {}, el("marker", { id: "tip", viewBox: "0 0 8 8", refX: 7, refY: 4, markerWidth: 8, markerHeight: 8, orient: "auto" }, el("path", { d: "M0 0L8 4L0 8z", fill: "#a59fc0" }))));
  for (const i of ids) for (const b in links[i]) if (at[b]) {
    const x0 = at[b][0] + W, y0 = at[b][1] + H / 2, x1 = at[i][0], y1 = at[i][1] + H / 2, m = Math.max(40, (x1 - x0) / 2);
    svg.append(el("path", { d: "M" + x0 + " " + y0 + "C" + (x0 + m) + " " + y0 + " " + (x1 - m) + " " + y1 + " " + (x1 - 2) + " " + y1, fill: "none", stroke: "#a59fc0", "stroke-width": 2, "marker-end": "url(#tip)" }));
    if (links[i][b]) svg.append(el("text", { x: (x0 + x1) / 2, y: (y0 + y1) / 2 - 6, fill: "#9a94ad", "font-size": 11, "text-anchor": "middle" }, short(links[i][b], 22)));
  }
  for (const i of ids) {
    const q = quests()[i], [x, y] = at[i], s = q.start || {}, how = s.npc ? "From " + nameOf("npc", s.npc) : s.item ? "Finding " + nameOf("item", s.item) : s.room ? "Entering " + nameOf("room", s.room) : s.auto ? "By itself" : "Nothing starts it";
    const other = rowsDeep(q.needs).filter(n => ["ability", "room", "item", "equipment"].includes(n.key)).map(n => nameOf(n.key, n.id));
    const bad = problemsOf("quest", i).length, go = () => { pick.quests = i; show("quests"); };
    svg.append(el("g", { class: "node", tabindex: 0, role: "button", onclick: go, onkeydown: e => { if (e.key === "Enter") go(); } },
      el("rect", { x, y, width: W, height: H, rx: 7, fill: "#1f1c29", stroke: bad ? "#e65a5a" : q.draft ? "#8a7430" : "#5a5480", "stroke-width": 2, "stroke-dasharray": q.draft ? "6 4" : "none" }),
      el("text", { x: x + 12, y: y + 24, fill: "#e8e4f0", "font-size": 14, "font-weight": 600 }, short(q.title || i, 27)),
      el("text", { x: x + 12, y: y + 44, fill: "#bdb6d2", "font-size": 12 }, short(how, 34)),
      el("text", { x: x + 12, y: y + 62, fill: "#9a94ad", "font-size": 12 }, (q.steps || []).length + ((q.steps || []).length === 1 ? " step" : " steps") + (q.hand_in ? ", back to " + short(nameOf("npc", q.hand_in), 16) : "")),
      el("text", { x: x + 12, y: y + 80, fill: q.draft ? "#ffe9a8" : "#9a94ad", "font-size": 12 }, q.draft ? "Draft" : other.length ? short("Also needs " + other.join(", "), 34) : "")));
  }
  p.replaceChildren(h("div", { class: "main" }, h("div", { class: "note" }, "An arrow runs to a quest from each one that has to come first. Dashed quests are drafts. Click one to edit it."), svg));
}

// --- Simulator ---------------------------------------------------------------------------------------------
async function simulate(action) {
  try {
    const r = await ask("api/quests/simulate", { model: M, state: sim.state, action, drafts: sim.drafts });
    sim.state = r.state; sim.view = r.view; if (r.view.log.length) sim.log = r.view.log.concat(sim.log || []).slice(0, 40);
  } catch (e) { toast(e.message, true); }
  if (tab === "simulator") draw();
}
function tryQuest(id) { sim = { state: null, view: null, drafts: true, log: [], first: id }; show("simulator"); simulate({ do: "quest", quest: id, state: "available" }); toast("Simulating from the start of a new game"); }
function drawSimulator(p) {
  if (!sim.view) { p.replaceChildren(h("div", { class: "main" })); simulate(null); return; }
  const v = sim.view, s = sim.state, talkBox = h("div", {});
  const set = (tbl, id) => on => simulate({ do: "set", table: tbl, id, on });
  const ids = Object.keys(v.quests).sort((a, b) => (b === sim.first) - (a === sim.first));
  const people = Object.keys(v.npcs).filter(n => v.npcs[n].room), away = Object.keys(v.npcs).filter(n => !v.npcs[n].room);
  // Talking to someone means being in their room, which may itself change what they say.
  const talkTo = async n => { sim.talking = n; await simulate({ do: "enter", room: v.npcs[n].room }); };
  const converse = n => {
    const t = talksOf(n).find(x => x.id === (v.npcs[n] || {}).talk);
    if (!t) return;
    play(talkBox, n, t, v.npcs[n].lines, accepted => simulate({ do: "talk", npc: n, talk: t.id, accepted }));
    talkBox.scrollIntoView({ block: "nearest" });
  };
  const MARK = { offer: "!", ready: "?", part: "…" };
  const main = h("div", { class: "main" }, h("div", { class: "head" }, h("h1", {}, "Simulator"), h("span", { class: "push" }), tick("Drafts included", sim.drafts, on => { sim.drafts = on; simulate(null); }),
    button("Start a new game", () => { sim = { state: null, view: null, drafts: sim.drafts, log: [] }; draw(); })),
    h("div", { class: "note" }, "Goes by the game's own rules, on what you're editing now, saved or not."),
    v.options.length ? h("div", { class: "card either" }, h("h3", {}, nameOf("quest", v.chooser) + ": choose a reward"), h("div", { class: "line" }, v.options.map((r, i) => button(rewardName(r), () => simulate({ do: "choose", which: i }))))) : null,
    h("h2", {}, "Characters"), h("div", { class: "stategrid" }, people.map(n => h("div", { class: "card" }, h("div", { class: "head" }, face(n), h("h3", {}, nameOf("npc", n)),
      v.npcs[n].mark ? h("span", { class: "tag " + (v.npcs[n].mark === "part" ? "objective" : "offer") }, MARK[v.npcs[n].mark]) : null, h("span", { class: "push" }), button("Talk", () => talkTo(n))),
      h("div", { class: "note" }, "In the " + nameOf("room", v.npcs[n].room) + ". Next: " + v.npcs[n].talk + (v.npcs[n].again ? " (heard before)" : ""))))),
    away.length ? h("div", { class: "note" }, "Nowhere just now: " + away.map(n => nameOf("npc", n)).join(", ")) : null, talkBox,
    h("h2", {}, "Quests"), h("div", { class: "stategrid" }, ids.map(q => {
      const x = v.quests[q];
      return h("div", { class: "card" }, h("div", { class: "head" }, h("h3", {}, nameOf("quest", q)), quests()[q] && quests()[q].draft ? h("span", { class: "tag draft" }, "draft") : null),
        h("div", { class: "line" }, choose(x.state === "active" ? "active " + x.step : x.state, [["locked", "Locked"], ["available", "Available"]].filter(o => o[0] === x.state || (o[0] === "available" && x.state !== "locked"))
          .concat(x.steps.map((st, i) => ["active " + i, "On step " + (i + 1) + ": " + st]), quests()[q] && quests()[q].hand_in ? [["ready", "Ready to hand in"]] : [], [["done", "Done"]]),
        val => { const [state, n] = val.split(" "); simulate({ do: "quest", quest: q, state, step: +n || 0 }); }, "How the quest stands")),
        x.objectives.map(o => h("div", { class: "line" }, h("span", { style: "flex:1" + (o.done ? ";color:var(--auto)" : "") }, (o.done ? "✓ " : "") + (o.text || o.id) + (o.progress[1] > 1 ? " (" + o.progress.join(" of ") + ")" : "") + (o.optional ? ", optional" : o.either && !o.done ? ", or another of these" : "")),
          o.done ? null : button("Do it", () => simulate({ do: "objective", quest: q, id: o.id })))));
    })));
  const checks = (title, tbl, all) => all.length ? [h("h2", {}, title), h("div", { class: "checks" }, all.map(([id, name]) => tick(name, !!s[tbl][id], set(tbl, id))))] : null;
  const aside = h("div", { class: "aside" }, h("h3", {}, "The story so far"),
    h("div", { class: "line" }, "Playing as", choose(s.cat, options("cat"), c => simulate({ do: "cat", cat: c }), "Playing as"), button("Rest in a bed", () => simulate({ do: "rest" })), h("span", { class: "count" }, "rested " + s.rests + (s.rests === 1 ? " time" : " times"))),
    h("h2", {}, "Carrying"), options("item").filter(([id]) => !(table("item")[id].gives || []).length).map(([id, name]) => h("div", { class: "line" }, h("input", { type: "number", min: 0, value: s.items[id] || 0, "aria-label": name,
    onchange: e => simulate({ do: "item", item: id, count: +e.target.value || 0 }) }), name)),
    checks("Milestones", "milestones", options("milestone")), checks("Abilities", "abilities", options("ability")),
    checks("Equipment", "gear", options("equipment")), checks("Changed in the world", "flags", flags().map(f => [f, flagName(f)])),
    h("h2", {}, "Places visited"), h("div", { class: "checks" }, options("room").map(([id, name]) => tick(name, !!s.rooms[id], on => on ? simulate({ do: "enter", room: id }) : simulate({ do: "set", table: "rooms", id, on: false })))),
    checks("Cat beds found", "beds", options("room").filter(([id]) => C.rooms[id].bed)),
    h("h2", {}, "What happened"), (sim.log || []).length ? sim.log.map(l => h("div", { class: "note" }, l)) : h("div", { class: "note" }, "Nothing yet."));
  const old = p.querySelector(".main"), top = old ? old.scrollTop : 0;
  p.replaceChildren(main, aside); main.scrollTop = top;
  if (sim.talking) { const n = sim.talking; sim.talking = null; setTimeout(() => { if (talkBox.isConnected) converse(n); }, 0); }
}

// --- Saving ---------------------------------------------------------------------------------------------------
let busy = false;
const say = p => (p.where || p.id) + ": " + p.what;
async function save() {
  if (busy) return;
  document.activeElement && document.activeElement.blur();
  try {
    const plan = await ask("api/quests/plan", { model: M, stamp: C.stamp });
    const body = [], was = JSON.parse(saved).data.quests;
    if (plan.changed) body.push(h("div", { class: "wrong" }, "These files have changed on disk since you opened them (a Git pull, or another editor). Saving puts yours over them. To keep theirs, cancel and reload the page."));
    if (plan.marked.length) body.push(h("div", {}, "Not finished, so these will be saved as drafts and left out of the game:"), h("ul", {}, plan.marked.map(([kind, id, sub]) => h("li", {}, nameOf(kind, id) + (sub ? ", conversation \"" + sub + "\"" : ""),
      h("div", { class: "note" }, real().filter(p => p.kind === kind && p.id === id && (!sub || p.sub === sub)).map(p => p.what).join("; ") || "it depends on another of these")))),);
    const dropped = Object.keys(was).filter(q => !was[q].draft && (!plan.model.data.quests[q] || plan.model.data.quests[q].draft));
    if (dropped.length) body.push(h("div", { class: "wrong" }, "Out of the game now: " + dropped.map(q => was[q].title || q).join(", ") + ". Saved games lose their progress on " + (dropped.length === 1 ? "it." : "them.")));
    if (plan.left.length) body.push(h("div", {}, "These can't be drafts, and the game's checks will fail until they're put right:"), h("ul", {}, plan.left.map(p => h("li", {}, say(p)))));
    if (body.length && !await dialog("Save?", body, [["Cancel", false], [plan.changed ? "Save over them" : "Save", true, true]])) return;
    busy = true; drawTabs();
    const r = await ask("api/quests/save", { model: plan.model, stamp: C.stamp, overwrite: plan.changed });
    if (r.changed) { toast("The files changed just now: nothing's been saved. Save again to look at it.", true); return; }
    C.stamp = r.stamp; C.unbaked = r.unbaked;
    if (Object.keys(r.refused).length) {
      await dialog("Not saved", [h("div", {}, "The room baker refused, so every file's been left as it was:"), h("ul", {}, Object.entries(r.refused).map(([id, why]) => h("li", {}, nameOf("room", id) + ": " + why)))], [["Close", true]]);
      return;
    }
    if (plan.marked.length) { M = plan.model; changed(); }
    saved = last = JSON.stringify(M);
    toast(r.written.length ? "Saved" + (r.baked.length ? ", and baked " + r.baked.map(x => nameOf("room", x)).join(", ") : "") + (r.waiting.length ? ". Rooms to bake once you've Godot: " + r.waiting.join(", ") : "") : "Nothing to save", r.waiting.length > 0);
    check(); draw();
  } catch (e) { toast("Not saved: " + e.message, true); }
  finally { busy = false; drawTabs(); }
}

// --- Tabs -------------------------------------------------------------------------------------------------------
const VIEWS = { quests: drawQuests, characters: drawCharacters, things: drawThings, rooms: drawRooms, map: drawMap, simulator: drawSimulator };
let shownWorld = false;
const isDirty = () => M !== null && last !== saved;
function drawTabs() {
  const bad = C ? real().length : 0, soft = C ? C.problems.length - bad : 0;
  document.getElementById("tabs").replaceChildren(...[TABS.map(([id, name]) => h("button", { class: id === tab ? "on" : "", "aria-current": id === tab ? "page" : undefined, onclick: () => show(id) }, name)),
    tab !== "world" && C ? h("div", { class: "right" }, isDirty() ? h("span", { class: "muted" }, "Unsaved changes") : null,
      h("button", { class: bad ? "bad" : "", onclick: showProblems }, bad ? bad + (bad === 1 ? " problem" : " problems") : soft ? soft + " in drafts" : "No problems"),
      h("button", { disabled: !undo.length, onclick: () => step(undo, redo), title: "Ctrl+Z" }, "Undo"), h("button", { disabled: !redo.length, onclick: () => step(redo, undo), title: "Ctrl+Shift+Z" }, "Redo"),
      h("button", { class: "primary", disabled: busy || !isDirty(), onclick: save, title: "Ctrl+S" }, busy ? "Saving..." : "Save")) : null].flat().filter(Boolean));
}
// Draws the tab afresh, keeping its place (`fresh`: something else is shown, so from the top).
function draw(fresh) {
  drawTabs();
  if (tab === "world") return;
  const p = panes[tab] || (panes[tab] = document.body.appendChild(h("div", { class: "pane" })));
  if (!C) { p.replaceChildren(h("div", { class: "main note" }, "Reading the quests...")); return; }
  const keep = [".main", ".nav", ".aside"].map(c => [c, (p.querySelector(c) || {}).scrollTop || 0]);
  playing++; replay = () => {};
  VIEWS[tab](p);
  for (const [c, top] of keep) { const e = p.querySelector(c); if (e && !(fresh === true && c === ".main")) e.scrollTop = top; }
  drawProblems();
}
function show(id) {
  tab = id; document.getElementById("wrap").hidden = id !== "world";
  for (const t in panes) panes[t].hidden = t !== id;
  history.replaceState(null, "", id === "world" ? location.pathname : "#" + id);
  draw(true);
  if (id === "world" && !shownWorld) { shownWorld = true; if (Object.keys(maps).length) fit(); } else if (id === "world") window.dispatchEvent(new Event("resize"));
  if (id !== "world" && id !== "simulator" && panes[id]) { const on = panes[id].querySelector(".item.on"); if (on) on.scrollIntoView({ block: "nearest" }); }
}
async function load() {
  try {
    const s = await ask("api/quests");
    C = s; M = s.model; last = saved = JSON.stringify(M); undo = []; redo = [];
    draw(true);
  } catch (e) {
    C = null; for (const t in panes) panes[t].replaceChildren(h("div", { class: "main" }, h("div", { class: "wrong" }, "Can't read the quests: " + e.message)));
    toast("Can't read the quests: " + e.message, true);
  }
}
window.addEventListener("keydown", e => {
  if (tab === "world" || !(e.ctrlKey || e.metaKey) || document.querySelector("dialog")) return;
  const k = e.key.toLowerCase();
  if (k === "s") { e.preventDefault(); if (isDirty()) save(); }
  if (k === "z") { e.preventDefault(); if (e.shiftKey) step(redo, undo); else step(undo, redo); }
  if (k === "y") { e.preventDefault(); step(redo, undo); }
});
window.addEventListener("beforeunload", e => { if (isDirty()) { e.preventDefault(); e.returnValue = ""; } });
window.addEventListener("resize", () => { if (tab === "rooms") drawRoom(); });
// The World tab's saved: the rooms (their names, and which there are) may have changed.
window.addEventListener("world-saved", async () => { try { const s = await ask("api/quests"); for (const k of ["rooms", "unbaked"]) C[k] = s[k]; check(); } catch (e) { toast(e.message, true); } });
window.addEventListener("hashchange", () => { const id = location.hash.slice(1); if (TABS.some(t => t[0] === id)) show(id); });
const at = location.hash.slice(1);
show(TABS.some(t => t[0] === at) ? at : "world");
load();
})();
