"use strict";
// Card Art Studio front end. All state lives on the local server; this page polls it, so work started
// on one card keeps running (and shows in the list) while you look at others.

// Change: how far the new image may move from the one being changed (server.py IMAGINATION).
const IMAGINATION = ["Faithful", "Close", "Loose", "Free"];
const savedImagination = () => Math.min(4, Math.max(1, +localStorage.getItem("imagination") || 2));
const $ = (s, el = document) => el.querySelector(s);
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));

const ui = {
  cards: [],
  sel: null,          // selected card id
  detail: null,       // /api/card/<id> payload
  detailKey: "",      // last rendered payload, to skip identical re-renders
  settings: null,
  composer: null,     // {mode: "change"|"new"|"zoom"|"crop", ref: "current"|"<round>/<i>", imagination: 1-4, zoom: 0.4-2.5}
  drafts: {},         // per card: {composer: text}
};

async function api(path, body) {
  const opt = body === undefined ? {} : { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) };
  const r = await fetch(path, opt);
  const data = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(data.error || r.statusText);
  return data;
}

function toast(msg, bad = false) {
  const t = $("#toast");
  t.textContent = msg;
  t.className = bad ? "bad" : "";
  t.hidden = false;
  clearTimeout(toast.t);
  toast.t = setTimeout(() => (t.hidden = true), bad ? 6000 : 2600);
}

function draft(id) {
  return (ui.drafts[id] ??= { composer: "" });
}

// ---------------------------------------------------------------- list

function statusOf(c) {
  if (c.busy) return "busy";
  if (c.error) return "error";
  if (c.waiting) return "waiting";
  return c.status || "";
}

function matches(c) {
  const q = $("#search").value.trim().toLowerCase();
  if (q && !(`${c.id} ${c.name} ${c.race} ${c.type} ${c.category}`.toLowerCase().includes(q))) return false;
  switch ($("#filter").value) {
    case "todo": return !c.status && c.has_art;
    case "waiting": return c.waiting;
    case "busy": return c.busy;
    case "accepted": return c.status === "accepted";
    case "replaced": return c.status === "replaced";
    case "noart": return !c.has_art;
  }
  return true;
}

function renderList() {
  const ul = $("#list");
  const shown = ui.cards.filter(matches);
  ul.innerHTML = shown.map((c) => {
    const s = statusOf(c);
    const mark = s === "busy" ? `<span class="spin"></span>` : s ? `<span class="dot ${s}"></span>` : "";
    const img = c.has_art ? `<img loading="lazy" src="/thumb/${c.id}.jpg?v=${c.v}" alt="">` : `<span class="noimg"></span>`;
    return `<li data-id="${c.id}" class="${c.id === ui.sel ? "sel" : ""} ${c.disabled ? "disabled" : ""}">
      ${img}<div class="meta"><div class="name">${esc(c.name)}</div><div class="id">#${c.id}</div></div>${mark}</li>`;
  }).join("");
  const done = ui.cards.filter((c) => c.status === "accepted" || c.status === "replaced").length;
  $("#progress div").style.width = ui.cards.length ? (100 * done / ui.cards.length) + "%" : "0";
  $("#progress").title = `${done} / ${ui.cards.length}`;
}

async function loadList() {
  ui.cards = await api("/api/cards");
  renderList();
}

// ---------------------------------------------------------------- card detail

async function select(id, push = true) {
  ui.sel = id;
  ui.composer = null;
  ui.detailKey = "";
  $("#main").scrollTop = 0;
  if (push) history.replaceState(null, "", `#${id}`);
  renderList();
  $(`#list li[data-id="${id}"]`)?.scrollIntoView({ block: "nearest" });
  await loadDetail();
}

async function loadDetail() {
  if (ui.sel == null) return;
  const id = ui.sel;
  const d = await api(`/api/card/${id}`);
  if (id !== ui.sel) return;
  ui.detail = d;
  // keep the list row in step with the detail
  const i = ui.cards.findIndex((c) => c.id === id);
  if (i >= 0) { ui.cards[i] = Object.assign({}, ui.cards[i], pick(d)); renderList(); }
  const key = JSON.stringify(d);
  if (key !== ui.detailKey) { ui.detailKey = key; renderDetail(); }
}

function pick(d) {
  const o = {};
  for (const k of ["status", "has_prompt", "busy", "waiting", "error", "v", "has_art"]) o[k] = d[k];
  return o;
}

const STAGE = { describe: "Reading the art", change: "Working", new: "Working", again: "Working", zoom: "Working" };

// Zoom out (server.py job_zoom): 1 = framed the way the game crops it; smaller pulls the camera back.
// The slider starts at 80% (owner, 2026-12-07); the tick marks full width for square art.
const ZOOM_MIN = 40;
const fullWidthZoom = (a) => Math.min(1, (1 / a) / Math.max(1 / a, 1.5));   // a = width / height
// Zoom in (server.py crop_round): the same slider from 100% up, cropping the art; no AI.
const CROP_MAX = 250;
const isPull = (c) => !!c && (c.mode === "zoom" || c.mode === "crop");
const pullRange = (c) => (c.mode === "crop" ? [100, CROP_MAX] : [ZOOM_MIN, 100]);
// The slider moves in 5s; the − / + buttons nudge by 1 (the slider then shows the nearest 5).
function setPull(v) {
  const [lo, hi] = pullRange(ui.composer);
  v = Math.max(lo, Math.min(hi, v));
  const fw = fullWidthZoom(ui.composer.sq ? 1 : 2 / 3);
  ui.composer.zoom = v === Math.round(fw * 100) ? fw : v / 100;      // the tick is exactly full width
  $("#pullback-name").textContent = `${v}%`;
  const range = $("#pullback");
  if (+range.value !== v) range.value = v;
  layoutPullPreview();
}
function layoutPullPreview() {
  const box = $("#pullprev"), img = box && box.querySelector("img");
  if (!img || !isPull(ui.composer)) return;
  const a = img.naturalWidth && img.naturalHeight ? img.naturalWidth / img.naturalHeight : (ui.composer.sq ? 1 : 2 / 3);
  const W = 1, H = 1.5, s = Math.max(W / a, H) * ui.composer.zoom, iw = a * s, ih = s;
  const [px, py] = ui.composer.mode === "crop" ? ui.composer.pan : [0.5, 0.5];
  Object.assign(img.style, { width: `${iw / W * 100}%`, height: `${ih / H * 100}%`,
    left: `${(W - iw) * px / W * 100}%`, top: `${(H - ih) * py / H * 100}%` });
}

// Zoom in: drag the art in the preview to choose what the crop keeps; double-click centres it again.
// pan is where the crop sits in the enlarged art: 0 = its left / top edge, 0.5 = centred, 1 = right / bottom.
let panDrag = null;
$("#main").addEventListener("pointerdown", (ev) => {
  const box = ev.target.closest("#pullprev");
  if (!box || ui.composer?.mode !== "crop") return;
  ev.preventDefault();
  box.setPointerCapture(ev.pointerId);
  const img = box.querySelector("img"), b = box.getBoundingClientRect(), r = img.getBoundingClientRect();
  panDrag = { x: ev.clientX, y: ev.clientY, pan: ui.composer.pan.slice(),
              spanX: r.width - b.width, spanY: r.height - b.height };       // how far the art can move
  box.classList.add("dragging");
});
$("#main").addEventListener("pointermove", (ev) => {
  if (!panDrag || ui.composer?.mode !== "crop") return;
  const clamp = (v) => Math.max(0, Math.min(1, v));
  ui.composer.pan = [
    panDrag.spanX > 0.5 ? clamp(panDrag.pan[0] - (ev.clientX - panDrag.x) / panDrag.spanX) : 0.5,
    panDrag.spanY > 0.5 ? clamp(panDrag.pan[1] - (ev.clientY - panDrag.y) / panDrag.spanY) : 0.5];
  layoutPullPreview();
});
const endPan = () => { if (panDrag) { panDrag = null; $("#pullprev")?.classList.remove("dragging"); } };
$("#main").addEventListener("pointerup", endPan);
$("#main").addEventListener("pointercancel", endPan);
$("#main").addEventListener("dblclick", (ev) => {
  if (!ev.target.closest("#pullprev") || ui.composer?.mode !== "crop") return;
  ui.composer.pan = [0.5, 0.5];
  layoutPullPreview();
});

function optionSrc(cid, img) { return `/gen/${cid}/${img}`; }

function refImage(d, ref) {
  if (!ref || ref === "current") return d.has_art ? { src: `/art/${d.id}.webp?v=${d.v}`, sq: !d.original } : null;
  const [rid, i] = ref.split("/");
  const r = d.state.rounds.find((r) => r.id === rid);
  return r && r.images[+i] ? { src: optionSrc(d.id, r.images[+i]), sq: false } : null;
}

function renderDetail() {
  const d = ui.detail;
  const c = d.card, st = d.state, dr = draft(d.id);
  const art = `/art/${d.id}.webp?v=${d.v}`;
  const busy = !!d.job;
  const COST = { ap: "AP", arcane: "Arcane", fusion: "Fusion", spirit: "Spirit" };
  const cost = c.cost != null && c.cost !== "" ? `${c.cost} ${COST[c.cost_kind] || c.cost_kind || ""}`.trim() : "";
  const stats = c.atk != null ? `${c.atk}/${c.def}` : "";
  const sub = [c.category?.replace("_", " "), c.race, c.type, cost, stats].filter(Boolean).join(" · ");
  const desc = (c.description || "").trim();
  const pill = st.status ? `<span class="pill ${st.status}">${esc(st.status)}</span>` : "";

  // The original art stays on top; once it has been replaced, the art now in the game sits below it.
  const pair = (src, label) => `<div class="compare">
       <figure class="f-sq"><div class="art-sq zoom" data-src="${src}"><img src="${src}" alt=""></div><figcaption>${label}</figcaption></figure>
       <figure class="f-23"><div class="card23 zoom" data-src="${src}"><img src="${src}" alt=""></div><figcaption>2:3</figcaption></figure></div>`;
  const compare = !d.has_art
    ? `<div class="compare"><figure class="f-sq"><div class="art-sq noart">No art</div></figure><figure class="f-23"></figure></div>`
    : d.original
      ? pair(`/backup/${d.id}/${d.original}`, "Original") + pair(art, "In game")
      : pair(art, "Current");

  let composer = "";
  if (isPull(ui.composer)) {
    const ref = refImage(d, ui.composer.ref);
    const crop = ui.composer.mode === "crop";
    const [lo, hi] = pullRange(ui.composer);
    const fw = Math.round(fullWidthZoom(ui.composer.sq ? 1 : 2 / 3) * 100);
    composer = `<section class="block"><div class="composer pull">
      ${ref ? `<div id="pullprev" class="pullprev ${crop ? "pan" : "zoom"}" data-src="${ref.src}"><img src="${ref.src}" alt="" draggable="false"></div>` : ""}
      <div class="col">
        ${crop ? "" : `<textarea id="composer-text" rows="2" placeholder="For the border (optional)">${esc(dr.composer)}</textarea>`}
        <div class="bar">
          <label class="imagination" title="Zoom">
            <span class="lv lo">${crop ? "⤢" : "⤡"}</span>
            <input type="range" id="pullback" min="${lo}" max="${hi}" step="5" value="${Math.round(ui.composer.zoom * 100)}" ${crop ? "" : `list="pull-ticks"`}>
            ${crop ? "" : `<datalist id="pull-ticks"><option value="${fw}"></option></datalist>`}</label>
          <span class="nudge">
            <button class="small" data-act="pull-nudge" data-d="-1" aria-label="Zoom out 1%">−</button>
            <b id="pullback-name">${Math.round(ui.composer.zoom * 100)}%</b>
            <button class="small" data-act="pull-nudge" data-d="1" aria-label="Zoom in 1%">+</button></span>
          <span class="grow"></span>
          <button class="ghost" data-act="close-composer">Cancel</button>
          <button class="primary" data-act="run-composer" ${busy ? "disabled" : ""}>${crop ? "Crop" : "Generate"}</button>
        </div>
      </div></div></section>`;
  } else if (ui.composer) {
    const ref = ui.composer.mode === "change" ? refImage(d, ui.composer.ref) : null;
    composer = `<section class="block"><div class="composer">
      ${ref ? `<img class="refthumb ${ref.sq ? "sq" : ""} zoom" src="${ref.src}" alt="">` : ""}
      <div class="col">
        <textarea id="composer-text" rows="3" placeholder="${ui.composer.mode === "change" ? "What should change?" : "Ideas for the new image (optional)"}">${esc(dr.composer)}</textarea>
        <div id="mentions" class="mentions">${mentionsHtml()}</div>
        <div class="bar">
          ${ref ? `<label class="imagination" title="Imagination">
            <span class="lv lo">◉</span>
            <input type="range" id="imagination" min="1" max="4" step="1" value="${ui.composer.imagination}">
            <span class="lv hi">✦</span>
            <b id="imagination-name">${IMAGINATION[ui.composer.imagination - 1]}</b></label>` : ""}
          <span class="grow"></span>
          <button class="ghost" data-act="close-composer">Cancel</button>
          <button class="primary" data-act="run-composer" ${busy ? "disabled" : ""}>Generate</button>
        </div>
      </div></div></section>`;
  }

  const job = busy ? `<div class="job"><span class="spin"></span>${esc(d.job.stage || STAGE[d.job.kind] || "Working")}…</div>` : "";
  const err = st.last_error ? `<div class="err"><span>${esc(st.last_error)}</span><button class="small ghost" data-act="dismiss-error">✕</button></div>` : "";

  const rounds = st.rounds || [];
  const roundHtml = (r) => `<div class="round">
      <div class="block-head"><span class="tag">${esc(r.mode)}</span>${r.imagination ? `<span class="tag">${IMAGINATION[r.imagination - 1]}</span>` : ""}${r.zoom ? `<span class="tag">${Math.round(r.zoom * 100)}%</span>` : ""}<span class="tag">${esc(r.created.replace("T", " "))}</span>
        <span class="grow"></span>
        ${r.mode === "crop" ? "" : `<button class="small" data-act="again" data-round="${r.id}" ${busy ? "disabled" : ""}>Regenerate</button>`}</div>
      ${r.notes ? `<div class="sub" style="margin:0 0 4px">“${esc(r.notes)}”</div>` : ""}
      ${(r.card_refs || []).length ? `<div class="mentions">${r.card_refs.map((id) => cardChip(id, false)).join("")}</div>` : ""}
      <details><summary>Prompt</summary><p>${esc(r.prompt)}</p></details>
      <div class="options">${r.images.map((img, i) => `<div class="opt">
          <div class="card23 zoom ${r.accepted === i ? "acc" : ""}" data-src="${optionSrc(d.id, img)}"><img src="${optionSrc(d.id, img)}" alt="" loading="lazy"></div>
          <div class="bar">
            <button class="ok small" data-act="use" data-round="${r.id}" data-i="${i}" ${busy ? "disabled" : ""}>Use</button>
            <button class="small" data-act="change-from" data-ref="${r.id}/${i}">Change</button>
            <button class="small" data-act="zoom-from" data-ref="${r.id}/${i}">Zoom out</button>
            <button class="small" data-act="crop-from" data-ref="${r.id}/${i}">Zoom in</button>
          </div></div>${r.raw && r.raw[i] ? `<div class="opt raw">
          <div class="card23 zoom" data-src="${optionSrc(d.id, r.raw[i])}"><img src="${optionSrc(d.id, r.raw[i])}" alt="" loading="lazy"></div>
          <div class="bar"><span class="tag">${String(r.model || "").startsWith("flux") ? "BFL" : "OpenAI"}</span></div></div>` : ""}`).join("")}</div></div>`;
  const options = rounds.length ? `<section class="block"><div class="block-head"><h3>Options</h3></div>
      ${roundHtml(rounds[0])}
      ${rounds.length > 1 ? `<details class="earlier"><summary>Earlier (${rounds.length - 1})</summary>${rounds.slice(1).map(roundHtml).join("")}</details>` : ""}
    </section>` : "";

  const backups = d.backups.length ? `<section class="block"><div class="block-head"><h3>Backups</h3></div>
      <div class="backups">${d.backups.map((b) => `<figure>
        <img class="zoom" src="/backup/${d.id}/${b}" alt="" loading="lazy">
        <figcaption>${esc(b.replace(".webp", "").replace(/^(\d{4})(\d\d)(\d\d)-(\d\d)(\d\d)(\d\d).*/, "$3/$2 $4:$5"))}</figcaption>
        <button class="small" data-act="restore" data-backup="${b}" ${busy ? "disabled" : ""}>Restore</button></figure>`).join("")}</div></section>` : "";

  $("#main").innerHTML = `
    <div class="head"><h2>${esc(c.name)}</h2><span class="cid">#${d.id}</span>${pill}</div>
    <div class="sub">${esc(sub)}</div>
    ${desc ? `<div class="card-text">${esc(desc)}</div>` : ""}
    ${compare}
    ${err}${job}
    <div class="actions">
      <button class="ok" data-act="accept-current" ${d.has_art ? "" : "disabled"}>${st.status === "accepted" ? "✓ Accepted" : "Accept"}</button>
      <button data-act="open-change" class="${ui.composer?.mode === "change" && ui.composer.ref === "current" ? "on" : ""}" ${d.has_art ? "" : "disabled"}>Change</button>
      <button data-act="open-zoom" class="${ui.composer?.mode === "zoom" && ui.composer.ref === "current" ? "on" : ""}" ${d.has_art ? "" : "disabled"}>Zoom out</button>
      <button data-act="open-crop" class="${ui.composer?.mode === "crop" && ui.composer.ref === "current" ? "on" : ""}" ${d.has_art ? "" : "disabled"}>Zoom in</button>
      <button data-act="open-new" class="${ui.composer?.mode === "new" ? "on" : ""}">New image</button>
    </div>
    ${composer}${options}${backups}`;

  const pimg = $("#pullprev img");
  if (pimg) { layoutPullPreview(); pimg.addEventListener("load", layoutPullPreview, { once: true }); }
  const focusId = renderDetail.focus;
  renderDetail.focus = null;
  if (focusId) { const el = $("#" + focusId); if (el) { el.focus(); el.setSelectionRange(el.value.length, el.value.length); } }
}

// ---------------------------------------------------------------- other cards as references

function cardChip(id, removable) {
  const c = ui.cards.find((x) => x.id === id);
  if (!c) return "";
  return `<span class="chip" title="${esc(c.name)} #${id}">
    <img src="/thumb/${id}.jpg?v=${c.v}" alt="">${removable ? `<button class="x" data-act="drop-ref" data-id="${id}" aria-label="Remove">✕</button>` : ""}</span>`;
}

function mentionsHtml() {
  const cmp = ui.composer;
  if (!cmp) return "";
  return (cmp.refs || []).filter((id) => !cmp.dropped.has(id)).map((id) => cardChip(id, true)).join("");
}

async function detectMentions() {
  const cmp = ui.composer, d = ui.detail;
  if (!cmp || !d) return;
  const text = draft(d.id).composer;
  try {
    const ids = text.trim() ? await api(`/api/mentions?card=${d.id}&text=${encodeURIComponent(text)}`) : [];
    if (cmp !== ui.composer) return;
    cmp.refs = ids;
    const el = $("#mentions");
    if (el) el.innerHTML = mentionsHtml();
  } catch (e) { /* ignore */ }
}

// ---------------------------------------------------------------- actions

// `id` is the card the action was started on: never read ui.sel after an await, the owner may have
// moved to another card by then.
async function act(action, body = {}, id = ui.sel) {
  try {
    const d = await api(`/api/card/${id}/${action}`, body);
    if (id === ui.sel) { ui.detail = d; ui.detailKey = JSON.stringify(d); renderDetail(); }
    const i = ui.cards.findIndex((c) => c.id === id);
    if (i >= 0) { ui.cards[i] = Object.assign({}, ui.cards[i], pick(d)); renderList(); }
    return d;
  } catch (e) {
    toast(e.message, true);
    return null;
  }
}

function openComposer(mode, ref = "current") {
  const same = ui.composer && ui.composer.mode === mode && ui.composer.ref === ref;
  ui.composer = same ? null : { mode, ref, imagination: savedImagination(), refs: [], dropped: new Set() };
  if (isPull(ui.composer)) {
    ui.composer.sq = !!refImage(ui.detail, ref)?.sq;
    ui.composer.zoom = mode === "crop" ? 1.1 : 0.8;
    ui.composer.pan = [0.5, 0.5];
  }
  renderDetail.focus = ui.composer ? "composer-text" : null;
  renderDetail();
  if (ui.composer) { ($("#composer-text") || $("#pullprev"))?.scrollIntoView({ block: "center", behavior: "smooth" }); if (!isPull(ui.composer)) detectMentions(); }
}

$("#main").addEventListener("click", async (ev) => {
  const z = ev.target.closest(".zoom");
  if (z && !ev.target.closest("button")) {
    const src = z.dataset.src || z.getAttribute("src") || z.querySelector("img")?.src;
    if (src) { $("#lightbox img").src = src; $("#lightbox").hidden = false; }
    return;
  }
  const b = ev.target.closest("button[data-act]");
  if (!b) return;
  const d = ui.detail, dr = draft(d.id), id = d.id;
  switch (b.dataset.act) {
    case "accept-current":
      if (d.state.status === "accepted") await act("clear-status", {}, id);
      else if (await act("accept-current", {}, id) && ui.sel === id) nextCard();
      break;
    case "open-change": openComposer("change", "current"); break;
    case "open-new": openComposer("new", ""); break;
    case "change-from": openComposer("change", b.dataset.ref); break;
    case "open-zoom": openComposer("zoom", "current"); break;
    case "zoom-from": openComposer("zoom", b.dataset.ref); break;
    case "open-crop": openComposer("crop", "current"); break;
    case "crop-from": openComposer("crop", b.dataset.ref); break;
    case "pull-nudge": setPull(Math.round(ui.composer.zoom * 100) + +b.dataset.d); break;
    case "close-composer": ui.composer = null; renderDetail(); break;
    case "run-composer": {
      const cmp = ui.composer;
      if (cmp.mode === "crop") {
        if (await act("crop", { reference: cmp.ref, zoom: cmp.zoom, pan_x: cmp.pan[0], pan_y: cmp.pan[1] }, id) && ui.composer === cmp) {
          ui.composer = null;
          if (ui.sel === id) renderDetail();
        }
        break;
      }
      const notes = $("#composer-text").value.trim();
      if (cmp.mode === "zoom") {
        if (await act("generate", { mode: "zoom", notes, reference: cmp.ref, zoom: cmp.zoom }, id)) {
          dr.composer = "";
          if (ui.composer === cmp) { ui.composer = null; if (ui.sel === id) renderDetail(); }
        }
        break;
      }
      if (cmp.mode === "change" && !notes) { toast("Say what should change.", true); return; }
      clearTimeout(detectMentions.t);
      const found = notes ? await api(`/api/mentions?card=${id}&text=${encodeURIComponent(notes)}`).catch(() => cmp.refs) : [];
      const cardRefs = found.filter((r) => !cmp.dropped.has(r));
      const ok = await act("generate", { mode: cmp.mode, notes, reference: cmp.ref, imagination: cmp.imagination, card_refs: cardRefs }, id);
      if (ok) {
        dr.composer = "";
        if (ui.composer === cmp) { ui.composer = null; if (ui.sel === id) renderDetail(); }
      }
      break;
    }
    case "drop-ref":
      ui.composer.dropped.add(+b.dataset.id);
      $("#mentions").innerHTML = mentionsHtml();
      break;
    case "again": await act("generate", { mode: "again", round: b.dataset.round }, id); break;
    case "use":
      if (await act("accept-option", { round: b.dataset.round, index: +b.dataset.i }, id)) toast("Replaced in the game. Original backed up.");
      break;
    case "dismiss-error": await act("dismiss-error"); break;
    case "restore":
      if (await act("restore", { backup: b.dataset.backup }, id)) toast("Restored. The replaced art is backed up too.");
      break;
  }
});

$("#main").addEventListener("input", (ev) => {
  if (!ui.detail) return;
  const dr = draft(ui.detail.id);
  if (ev.target.id === "pullback" && ui.composer) { setPull(+ev.target.value); return; }
  if (ev.target.id === "imagination" && ui.composer) {
    ui.composer.imagination = +ev.target.value;
    localStorage.setItem("imagination", ev.target.value);
    $("#imagination-name").textContent = IMAGINATION[ui.composer.imagination - 1];
    return;
  }
  if (ev.target.id === "composer-text") {
    dr.composer = ev.target.value;
    clearTimeout(detectMentions.t);
    detectMentions.t = setTimeout(detectMentions, 250);
  }
});
$("#main").addEventListener("change", (ev) => {

});

function nextCard(step = 1) {
  const shown = ui.cards.filter(matches);
  const i = shown.findIndex((c) => c.id === ui.sel);
  const n = shown[i + step];
  if (n) select(n.id);
}

$("#list").addEventListener("click", (ev) => {
  const li = ev.target.closest("li[data-id]");
  if (li) select(+li.dataset.id);
});
window.addEventListener("hashchange", () => {
  const h = parseInt(location.hash.slice(1), 10);
  if (ui.cards.some((c) => c.id === h) && h !== ui.sel) select(h, false);
});
$("#search").addEventListener("input", renderList);
$("#filter").addEventListener("change", renderList);
$("#lightbox").addEventListener("click", () => ($("#lightbox").hidden = true));
document.addEventListener("keydown", (ev) => {
  if (ev.key === "Escape") $("#lightbox").hidden = true;
  if (/^(INPUT|TEXTAREA|SELECT)$/.test(document.activeElement?.tagName)) return;
  if (ev.key === "ArrowDown") { ev.preventDefault(); nextCard(1); }
  if (ev.key === "ArrowUp") { ev.preventDefault(); nextCard(-1); }
});

// ---------------------------------------------------------------- settings

async function loadSettings() {
  ui.settings = await api("/api/settings");
  return ui.settings;
}

async function openSettings() {
  const s = await loadSettings();
  $("#s-key").value = "";
  $("#s-key").placeholder = s.has_key ? "Saved" : "sk-…";
  $("#s-key-hint").textContent = s.key_hint;
  $("#s-akey").value = "";
  $("#s-akey").placeholder = s.has_anthropic_key ? "Saved" : "sk-ant-…";
  $("#s-akey-hint").textContent = s.anthropic_hint;
  $("#s-bkey").value = "";
  $("#s-bkey").placeholder = s.has_bfl_key ? "Saved" : "For Zoom out";
  $("#s-bkey-hint").textContent = s.bfl_hint;
  $("#s-prompt").value = s.prompt_model;
  $("#s-image").value = s.image_model;
  $("#s-size").value = s.image_size || "1024x1536";
  $("#s-quality").value = s.image_quality || "high";
  $("#s-tone").checked = s.match_tone !== false;
  $("#s-msg").textContent = "";
  $("#settings").showModal();
  if (!s.has_anthropic_key) $("#s-akey").focus();
  else if (!s.has_key) $("#s-key").focus();
}

$("#settings-btn").addEventListener("click", openSettings);
$("#s-save").addEventListener("click", async () => {
  const body = { prompt_model: $("#s-prompt").value, image_model: $("#s-image").value, image_size: $("#s-size").value, image_quality: $("#s-quality").value, match_tone: $("#s-tone").checked };
  const k = $("#s-key").value.trim();
  if (k) body.api_key = k;
  const ak = $("#s-akey").value.trim();
  if (ak) body.anthropic_key = ak;
  const bk = $("#s-bkey").value.trim();
  if (bk) body.bfl_key = bk;
  try {
    await api("/api/settings", body);
    await loadSettings();
    $("#settings").close();
    toast("Saved");
  } catch (e) { $("#s-msg").textContent = e.message; $("#s-msg").className = "msg bad"; }
});
$("#s-models").addEventListener("click", async () => {
  const k = $("#s-key").value.trim(), ak = $("#s-akey").value.trim();
  const msg = $("#s-msg");
  msg.className = "msg"; msg.textContent = "Loading…";
  try {
    const keys = {};
    if (k) keys.api_key = k;
    if (ak) keys.anthropic_key = ak;
    if (k || ak) await api("/api/settings", keys);
    const m = await api("/api/models");
    $("#dl-prompt").innerHTML = m.prompt.map((x) => `<option value="${esc(x)}">`).join("");
    $("#dl-image").innerHTML = m.image.map((x) => `<option value="${esc(x)}">`).join("");
    msg.textContent = m.errors.length ? m.errors.join(" · ") : `${m.prompt.length} Claude models, ${m.image.length} image models`;
    msg.className = m.errors.length ? "msg bad" : "msg";
    await loadSettings();
    $("#s-key-hint").textContent = ui.settings.key_hint;
    $("#s-akey-hint").textContent = ui.settings.anthropic_hint;
  } catch (e) { msg.textContent = e.message; msg.className = "msg bad"; }
});

// ---------------------------------------------------------------- code changed on disk

// The server keeps running the code it started with; the page keeps what it loaded. Say which one is
// behind (server.py code_status).
async function checkStatus() {
  const s = await api("/api/status");
  if (checkStatus.static == null) checkStatus.static = s.static;
  const box = $("#stale");
  if (s.server_stale) box.innerHTML = `Studio updated: restart <code>run.sh</code>`;
  else if (s.static !== checkStatus.static) box.innerHTML = `Page updated <button class="small" data-act="reload">Reload</button>`;
  box.hidden = !(s.server_stale || s.static !== checkStatus.static);
}
$("#stale").addEventListener("click", (ev) => { if (ev.target.closest("[data-act=reload]")) location.reload(); });

// ---------------------------------------------------------------- polling

async function poll() {
  try {
    if (ui.detail?.job) await loadDetail();
    if (!(poll.n % 5)) await checkStatus();
    if (ui.cards.some((c) => c.busy) || !(poll.n++ % 5)) {
      const before = new Map(ui.cards.map((c) => [c.id, c.busy]));
      await loadList();
      for (const c of ui.cards) {
        if (before.get(c.id) && !c.busy && c.id !== ui.sel) toast(c.error ? `#${c.id} ${c.name}: failed` : `#${c.id} ${c.name}: ready`, c.error);
      }
      if (ui.sel != null && before.get(ui.sel) && !ui.cards.find((c) => c.id === ui.sel)?.busy) await loadDetail();
    }
  } catch (e) { /* server restarting; try again next tick */ }
  setTimeout(poll, 2000);
}
poll.n = 1;

(async function init() {
  await Promise.all([loadList(), loadSettings(), checkStatus().catch(() => {})]);
  const h = parseInt(location.hash.slice(1), 10);
  const first = ui.cards.find((c) => c.id === h) || ui.cards[0];
  if (first) await select(first.id, false);
  if (!ui.settings.has_key || !ui.settings.has_anthropic_key) openSettings();
  poll();
})();
