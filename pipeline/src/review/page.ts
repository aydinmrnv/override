// The review tool's single page. Plain HTML and JS, no build step. All content is escaped.
export const REVIEW_PAGE = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Content review</title>
<style>
  :root { color-scheme: light dark; --ok:#1a7f37; --bad:#cf222e; --warn:#9a6700; --line:#8884; }
  body { font: 15px/1.45 -apple-system, system-ui, sans-serif; margin: 0; display: grid; grid-template-columns: 260px 1fr; height: 100vh; }
  nav { border-right: 1px solid var(--line); overflow: auto; padding: 12px; }
  main { overflow: auto; padding: 16px 24px 80px; }
  button { font: inherit; padding: 6px 12px; border-radius: 6px; border: 1px solid var(--line); background: none; cursor: pointer; min-height: 32px; }
  button:disabled { opacity: .4; cursor: not-allowed; }
  button.primary { background: var(--ok); color: #fff; border-color: var(--ok); }
  button.danger { color: var(--bad); }
  .batch { display: block; width: 100%; text-align: left; margin-bottom: 6px; }
  .batch.active { outline: 2px solid currentColor; }
  .muted { opacity: .7; font-size: 13px; }
  .pill { display: inline-block; padding: 1px 8px; border-radius: 99px; font-size: 12px; border: 1px solid var(--line); }
  .approved { color: var(--ok); } .rejected { color: var(--bad); } .pending { color: var(--warn); }
  .check.fail { color: var(--bad); } .check.warn { color: var(--warn); } .check.pass { opacity: .6; }
  .card { border: 1px solid var(--line); border-radius: 10px; padding: 12px 14px; margin: 12px 0; }
  .sentence { display: grid; grid-template-columns: 36px 1fr; gap: 6px; }
  .claim { padding: 4px 6px; border-radius: 6px; margin: 2px 0; }
  .claim.unsupported { background: #cf222e22; } .claim.supported { background: #1a7f3718; }
  .key { font-weight: 600; } .key::before { content: "\\2713  "; color: var(--ok); }
  pre, textarea { font: 13px/1.4 ui-monospace, Menlo, monospace; white-space: pre-wrap; }
  textarea { width: 100%; height: 50vh; }
  table { border-collapse: collapse; width: 100%; } td, th { border-bottom: 1px solid var(--line); padding: 4px 6px; vertical-align: top; text-align: left; }
  .output { max-height: 9em; overflow: auto; }
  .bar { position: fixed; bottom: 0; left: 260px; right: 0; padding: 10px 24px; border-top: 1px solid var(--line); background: Canvas; display: flex; gap: 8px; align-items: center; }
  kbd { border: 1px solid var(--line); border-radius: 4px; padding: 0 4px; font-size: 12px; }
  .focus { outline: 2px solid var(--warn); }
</style>
</head>
<body>
<nav>
  <h3>Batches</h3>
  <div id="batches" class="muted">Loading...</div>
  <h3>Recorded runs by unit</h3>
  <form id="unitForm"><input id="unitId" placeholder="u03" size="6" aria-label="Unit id"> <button>Open</button></form>
  <p class="muted"><kbd>j</kbd>/<kbd>k</kbd> next/previous, <kbd>a</kbd> approve, <kbd>r</kbd> reject, <kbd>u</kbd> undo to pending, <kbd>e</kbd> edit, <kbd>m</kbd> move approved into content. Label mode: <kbd>0</kbd> to <kbd>3</kbd> label the focused output, <kbd>n</kbd> none, <kbd>[</kbd>/<kbd>]</kbd> move between outputs.</p>
</nav>
<main id="main"><p class="muted">Pick a batch.</p></main>
<div class="bar" id="bar" hidden></div>
<script>
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
const state = { batch: null, index: 0, editing: false, focusOutput: 0, started: Date.now() };
async function api(path, body) {
  const res = await fetch(path, body ? { method: "POST", headers: { "content-type": "application/json", "x-review": "1" }, body: JSON.stringify(body) } : {});
  const data = await res.json();
  if (!res.ok) throw new Error(data.error || res.statusText);
  return data;
}
async function loadBatches() {
  const list = await api("/api/batches");
  document.getElementById("batches").innerHTML = list.length ? list.map((b) =>
    '<button class="batch' + (state.batch && state.batch.id === b.id ? " active" : "") + '" data-batch="' + esc(b.id) + '">' + esc(b.id) +
    '<br><span class="muted">' + b.items + " to review: " + b.approved + " approved, " + b.rejected + " rejected" + (b.failed ? ", " + b.failed + " failed" : "") + "</span></button>").join("") : "No batches in content/drafts.";
}
async function openBatch(id) {
  state.batch = await api("/api/batch/" + encodeURIComponent(id));
  state.index = state.batch.items.findIndex((i) => i.decision.status === "pending");
  if (state.index < 0) state.index = 0;
  state.started = Date.now();
  await loadBatches();
  render();
}
function renderItem(it) {
  const p = it.payload || {};
  const opts = (xs, key) => (xs || []).map((o, i) => '<li class="' + (i === key ? "key" : "") + '">' + esc(o) + "</li>").join("");
  switch (it.type) {
    case "spotHallucination": {
      const src = (p.source || []).map((s) => '<div class="sentence"><b>' + esc(s.id) + "</b><span>" + esc(s.text) + "</span></div>").join("");
      const ans = (p.answer || []).map((a) => '<div class="claim ' + (a.supportedBy.length ? "supported" : "unsupported") + '">' + esc(a.text) +
        ' <span class="muted">' + (a.supportedBy.length ? "from " + esc(a.supportedBy.join(", ")) : "UNSUPPORTED") + "</span></div>").join("");
      return '<p><b>Task:</b> ' + esc(p.task) + '</p><div class="card"><h4>Source</h4>' + src + '</div><div class="card"><h4>AI answer</h4>' + ans + "</div>" +
        (p.hallucinationType ? "<p>Type: " + esc(p.hallucinationType) + "</p>" : "<p>All supported</p>") +
        (p.diagnosisOptions ? "<h4>Diagnose</h4><ol start=0>" + opts(p.diagnosisOptions, p.diagnosisAnswerIndex) + "</ol>" : "") +
        (p.fixOptions ? "<h4>Fix</h4><ol start=0>" + opts(p.fixOptions, p.fixAnswerIndex) + "</ol>" : "");
    }
    case "multipleChoice": return "<p>" + esc(p.prompt).replace(/\\n/g, "<br>") + "</p><ol start=0>" + opts(p.options, p.answerIndex) + "</ol>";
    case "pickBetterPrompt": return "<p><b>Goal:</b> " + esc(p.goal) + "</p><ol start=0>" + opts(p.options, p.answerIndex) + "</ol><p class=muted>" + esc(p.whyBetter) + "</p>";
    case "buildThePrompt": return "<p><b>Goal:</b> " + esc(p.goal) + "</p><h4>Slots</h4><ul>" + (p.slots || []).map((s) => "<li>" + esc(s.label) + (s.required ? " (required)" : "") + ": " + esc(s.accepted.join(", ")) + "</li>").join("") +
      "</ul><h4>Chips</h4><ul>" + (p.chips || []).map((c) => "<li><b>" + esc(c.id) + "</b> " + esc(c.text) + (c.never ? " (never)" : "") + "</li>").join("") + "</ul>";
    case "predictAISays": return "<p>" + (p.spans || []).map((s) => esc(s.text)).join(" ") + "</p><p><b>" + esc(p.question) + "</b></p><ol start=0>" + opts(p.options, p.answerIndex) + "</ol>";
    default: return "<pre>" + esc(JSON.stringify(p, null, 2)) + "</pre>";
  }
}
function renderRuns(r) {
  if (!r.runs) return "";
  const isPredict = r.item.type === "predictAISays";
  let n = 0;
  const rows = r.runs.map((run) => run.outputs.map((o, i) => {
    const idx = n++;
    const labels = isPredict ? (r.item.payload.options || []).map((_, k) => '<button data-label="' + k + '" data-model="' + esc(run.model) + '" data-out="' + i + '"' + (o.label === k ? ' class="primary"' : "") + ">" + k + "</button>").join(" ") +
      ' <button data-label="none" data-model="' + esc(run.model) + '" data-out="' + i + '"' + (o.label === null ? ' class="primary"' : "") + ">none</button>" : "";
    return '<tr data-output="' + idx + '" class="' + (isPredict && idx === state.focusOutput ? "focus" : "") + '"><td>' + esc(run.model) + "</td><td>" + esc(run.option) + '</td><td><div class="output">' + esc(o.text).replace(/\\n/g, "<br>") + "</div></td><td>" + labels + "</td></tr>";
  }).join("")).join("");
  return '<div class="card"><h4>Recorded runs' + (isPredict ? " (label mode)" : "") + "</h4><table><tr><th>Model</th><th>Prompt</th><th>Output</th><th></th></tr>" + rows + "</table></div>";
}
function render() {
  const b = state.batch, main = document.getElementById("main"), bar = document.getElementById("bar");
  if (!b) return;
  if (!b.items.length) { main.innerHTML = "<h2>" + esc(b.id) + "</h2><p>Nothing left to review.</p>" + failedList(b); bar.hidden = true; return; }
  const r = b.items[state.index], it = r.item;
  const done = b.items.filter((x) => x.decision.status !== "pending").length;
  const mins = ((Date.now() - state.started) / 60000).toFixed(1);
  if (state.editing) {
    main.innerHTML = "<h2>Edit " + esc(it.id) + '</h2><p class="muted">Saving re-runs verification. <kbd>Ctrl</kbd>+<kbd>Enter</kbd> saves, <kbd>Esc</kbd> cancels.</p><textarea id="editor" aria-label="Item JSON">' + esc(JSON.stringify(it, null, 2)) + "</textarea>";
    document.getElementById("editor").focus();
    return;
  }
  const checks = r.results.map((c) => '<div class="check ' + c.status + '">' + (c.status === "pass" ? "ok" : c.status.toUpperCase()) + " " + esc(c.id) + (c.message ? ": " + esc(c.message) : "") + "</div>").join("");
  main.innerHTML = "<h2>" + esc(it.id) + ' <span class="pill">' + esc(it.type) + '</span> <span class="pill ' + r.decision.status + '">' + r.decision.status + "</span></h2>" +
    '<p class="muted">' + (state.index + 1) + " of " + b.items.length + ", " + done + " decided, " + mins + " min" + (b.readOnly ? ", read only" : "") + "</p>" +
    '<div class="card">' + checks + r.hints.map((h) => '<div class="check warn">REVIEW ' + esc(h) + "</div>").join("") + "</div>" +
    renderItem(it) + "<p><b>Explanation:</b> " + esc(it.explanation) + "</p>" +
    '<p class="muted">Concepts: ' + esc((it.concepts || []).join(", ")) + ". Sources: " + (it.basedOn || []).map((s) => '<a href="' + esc(s.url) + '" target="_blank" rel="noreferrer">' + esc(s.label) + "</a>").join(", ") + "</p>" +
    renderRuns(r) + (r.decision.note ? "<p>Note: " + esc(r.decision.note) + "</p>" : "");
  bar.hidden = false;
  bar.innerHTML = b.readOnly ? '<span class="muted">Recorded runs view: label outputs here, review the items in their PR.</span>' :
    '<button class="primary" id="approve"' + (r.passed ? "" : " disabled") + '>Approve (a)</button><button class="danger" id="reject">Reject (r)</button><button id="edit">Edit (e)</button><button id="move">Move approved into content (m)</button><span class="muted" id="msg"></span>';
}
function failedList(b) {
  return b.failed.length ? "<h3>Failed verification (never published)</h3><ul>" + b.failed.map((f) => "<li>" + esc(f.id) + ": " + esc(f.reasons.join("; ")) + "</li>").join("") + "</ul>" : "";
}
function msg(t) { const m = document.getElementById("msg"); if (m) m.textContent = t; else alertBox(t); }
function alertBox(t) { document.getElementById("main").insertAdjacentHTML("afterbegin", '<p class="check fail">' + esc(t) + "</p>"); }
async function act(status) {
  const r = state.batch.items[state.index];
  const note = status === "rejected" ? (prompt("Why reject? (optional)") || undefined) : undefined;
  try {
    state.batch.items[state.index] = await api("/api/batch/" + encodeURIComponent(state.batch.id) + "/decide", { itemId: r.item.id, status, note });
    if (status !== "pending") state.index = Math.min(state.index + 1, state.batch.items.length - 1);
    render(); loadBatches();
  } catch (e) { msg(e.message); }
}
async function saveEdit() {
  const r = state.batch.items[state.index];
  let item;
  try { item = JSON.parse(document.getElementById("editor").value); } catch (e) { alert("Not valid JSON: " + e.message); return; }
  try {
    state.batch.items[state.index] = await api("/api/batch/" + encodeURIComponent(state.batch.id) + "/edit", { itemId: r.item.id, item });
    state.editing = false; render();
  } catch (e) { alert(e.message); }
}
async function move() {
  try {
    const out = await api("/api/batch/" + encodeURIComponent(state.batch.id) + "/move", {});
    await openBatch(state.batch.id);
    msg("Moved " + out.moved.length + " into content/exercises/static" + (out.skipped.length ? ", skipped " + out.skipped.map((s) => s.id + " (" + s.reason + ")").join(", ") : ""));
  } catch (e) { msg(e.message); }
}
async function setLabel(model, out, value) {
  const r = state.batch.items[state.index];
  await api("/api/label", { itemId: r.item.id, model, outputIndex: Number(out), label: value === "none" ? null : Number(value) });
  const id = state.batch.id, index = state.index, focus = state.focusOutput;
  await openBatch(id); state.index = index; state.focusOutput = focus + 1; render();
}
document.addEventListener("click", (e) => {
  const t = e.target.closest("button"); if (!t) return;
  if (t.dataset.batch) openBatch(t.dataset.batch);
  else if (t.dataset.label) setLabel(t.dataset.model, t.dataset.out, t.dataset.label);
  else if (t.id === "approve") act("approved");
  else if (t.id === "reject") act("rejected");
  else if (t.id === "edit") { state.editing = true; render(); }
  else if (t.id === "move") move();
});
document.getElementById("unitForm").addEventListener("submit", (e) => { e.preventDefault(); const u = document.getElementById("unitId").value.trim(); if (u) openBatch("@" + u); });
document.addEventListener("keydown", (e) => {
  if (!state.batch) return;
  if (state.editing) {
    if (e.key === "Escape") { state.editing = false; render(); }
    if (e.key === "Enter" && (e.ctrlKey || e.metaKey)) saveEdit();
    return;
  }
  if (e.target.tagName === "INPUT") return;
  const n = state.batch.items.length, r = state.batch.items[state.index];
  if (e.key === "j") { state.index = Math.min(state.index + 1, n - 1); state.focusOutput = 0; render(); }
  else if (e.key === "k") { state.index = Math.max(state.index - 1, 0); state.focusOutput = 0; render(); }
  else if (state.batch.readOnly) {
    if (!r || !r.runs || r.item.type !== "predictAISays") return;
    const flat = r.runs.flatMap((run) => run.outputs.map((_, i) => [run.model, i]));
    if (e.key === "]") { state.focusOutput = Math.min(state.focusOutput + 1, flat.length - 1); render(); }
    else if (e.key === "[") { state.focusOutput = Math.max(state.focusOutput - 1, 0); render(); }
    else if (/^[0-3n]$/.test(e.key) && flat[state.focusOutput]) setLabel(flat[state.focusOutput][0], flat[state.focusOutput][1], e.key === "n" ? "none" : e.key);
  }
  else if (e.key === "a") act("approved");
  else if (e.key === "r") act("rejected");
  else if (e.key === "u") act("pending");
  else if (e.key === "e") { state.editing = true; render(); }
  else if (e.key === "m") move();
});
loadBatches().catch((e) => alertBox(e.message));
</script>
</body>
</html>
`;
