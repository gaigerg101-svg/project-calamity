#!/usr/bin/env python3
"""Run 21 lead: docs/goal21/APPROVE.md -> docs/goal21/approve.html (the page GG ticks; published as a private artifact).
Ticks and notes stay in the viewer's browser; "Copy my answers" puts a plain-text summary on the clipboard to paste into the chat.
  python tools/r21/lead_approve_page.py
"""
from __future__ import annotations

import html
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "docs" / "goal21" / "APPROVE.md"
OUT = ROOT / "docs" / "goal21" / "approve.html"


def table(s: str, after: str) -> list[list[str]]:
    i = s.index(after)
    rows: list[list[str]] = []
    for ln in s[i:].split("\n")[1:]:
        if ln.startswith("|---"):
            continue
        if not ln.startswith("|"):
            if rows:
                break
            continue
        rows.append([c.strip() for c in ln.strip().strip("|").split("|")])
    return rows


def md(t: str) -> str:
    t = html.escape(t)
    t = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)
    t = re.sub(r"`(.+?)`", r"<code>\1</code>", t)
    return t


def main() -> None:
    s = SRC.read_text(encoding="utf-8")
    items = table(s, "| # | Row (first said)")
    new = table(s, "| Row (F2 tab > name)")
    tabs = table(s, "| Tab | On/off rows")
    stamp = re.search(r"_Updated (.+?)\._", s)
    out: list[str] = []
    for r in items:
        n, row, what, press, judge = r[0], r[1], r[2], r[3], r[4]
        code, _, rest = row.partition(":")
        out.append(f'''<li class="item" data-key="i{n}">
  <div class="num">{html.escape(n)}</div>
  <div class="body">
    <h3><span class="code">{md(code)}</span>{md(rest)}</h3>
    <p class="what">{md(what)}</p>
    <dl><div><dt>Press</dt><dd>{md(press)}</dd></div><div><dt>Judge</dt><dd>{md(judge)}</dd></div></dl>
    <div class="answer"><label><input type="checkbox" id="ok-i{n}"> OK, close it</label><input type="text" id="note-i{n}" placeholder="or say what's wrong" aria-label="note for item {html.escape(n)}"></div>
  </div>
</li>''')
    nw: list[str] = []
    for k, r in enumerate(new):
        name, does, press, keep = r[0], r[1], r[2], r[3]
        box = f'<label><input type="checkbox" id="ok-n{k}"> keep</label>' if keep.strip() != "-" else '<span class="muted">number only</span>'
        nw.append(f'<tr data-key="n{k}"><th scope="row">{md(name)}</th><td>{md(does)}</td><td>{md(press)}</td><td class="tick">{box}</td></tr>')
    tb: list[str] = []
    for k, r in enumerate(tabs):
        tab, onoff, nums, rec, why = r[0], r[1], r[2], r[3], r[4]
        cls = "keep" if rec.startswith("KEEP") else ("del" if rec.startswith("DELETE") else "none")
        box = f'<label><input type="checkbox" id="ok-t{k}"> accept</label>' if cls != "none" else '<span class="muted">-</span>'
        tb.append(f'<tr data-key="t{k}"><th scope="row">{html.escape(tab)}</th><td class="n">{onoff}</td><td class="n">{nums}</td><td><span class="pill {cls}">{html.escape(rec)}</span></td><td class="why">{md(why)}</td><td class="tick">{box}</td></tr>')
    page = TEMPLATE.replace("%ITEMS%", "\n".join(out)).replace("%NEW%", "\n".join(nw)).replace("%TABS%", "\n".join(tb)).replace(
        "%STAMP%", html.escape(stamp.group(1) if stamp else "Run 21")).replace("%NTABS%", str(len(tabs)))
    OUT.write_text(page, encoding="utf-8")
    print(f"wrote {OUT.relative_to(ROOT)}: {len(items)} items, {len(new)} new rows, {len(tabs)} tabs")


TEMPLATE = r'''<title>Calamity Run 21 Approvals</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Pixelify+Sans:wght@500;700&family=Inter:wght@400;500;600&family=JetBrains+Mono:wght@400;600&display=swap">
<style>
/* layout: one reading column on the game's night palette; the 10 items as a numbered ledger, the switches and tabs as tables */
:root {
  --ink: #0b0912; --night: #15111f; --panel: #1d1830; --line: #322a4a; --fg: #ece7f5; --muted: #9d95b8;
  --accent: #8f80f0; --accent-hi: #d0c8ff; --keep: #4c8fbf; --del: #c0583f; --ok: #5fae4a;
  --display: "Pixelify Sans", "Courier New", monospace; --body: "Inter", system-ui, -apple-system, "Segoe UI", sans-serif;
  --mono: "JetBrains Mono", ui-monospace, Consolas, monospace;
  color-scheme: dark;
}
body { background: var(--ink); color: var(--fg); font: 15px/1.55 var(--body); padding-left: max(16px, env(safe-area-inset-left, 0px)); padding-right: max(16px, env(safe-area-inset-right, 0px)); padding-block: 28px 64px; }
main { max-width: 980px; margin: 0 auto; display: grid; gap: 40px; }
header { display: grid; gap: 10px; }
.eyebrow { font: 600 12px/1 var(--mono); letter-spacing: .14em; text-transform: uppercase; color: var(--accent); }
h1 { font: 700 clamp(30px, 6vw, 46px)/1.05 var(--display); margin: 0; text-wrap: balance; letter-spacing: .01em; }
h2 { font: 700 24px/1.2 var(--display); margin: 0 0 6px; }
.lede { color: var(--muted); max-width: 68ch; margin: 0; }
.bar { display: flex; flex-wrap: wrap; gap: 10px; align-items: center; }
button { font: 600 14px var(--body); color: var(--ink); background: var(--accent-hi); border: 0; border-radius: 6px; padding: 10px 16px; cursor: pointer; }
button.ghost { background: transparent; color: var(--muted); border: 1px solid var(--line); }
button:focus-visible, input:focus-visible { outline: 2px solid var(--accent); outline-offset: 2px; }
.status { font: 13px var(--mono); color: var(--ok); min-height: 1em; }
section { display: grid; gap: 14px; }
.items { list-style: none; margin: 0; padding: 0; display: grid; gap: 12px; }
.item { display: grid; grid-template-columns: 44px minmax(0, 1fr); gap: 14px; background: var(--night); border: 1px solid var(--line); border-radius: 8px; padding: 16px 18px; }
.item.done { border-color: color-mix(in srgb, var(--ok) 55%, var(--line)); }
.num { font: 700 28px/1 var(--display); color: var(--accent); }
.body { display: grid; gap: 8px; min-width: 0; }
h3 { margin: 0; font: 600 16px/1.35 var(--body); text-wrap: balance; }
.code { font: 600 13px var(--mono); color: var(--accent-hi); margin-right: 6px; }
.what { margin: 0; color: var(--muted); }
dl { margin: 0; display: grid; gap: 4px; }
dl div { display: grid; grid-template-columns: 64px minmax(0, 1fr); gap: 8px; }
dt { font: 600 11px/1.9 var(--mono); letter-spacing: .1em; text-transform: uppercase; color: var(--muted); }
dd { margin: 0; }
.answer { display: flex; flex-wrap: wrap; gap: 10px 16px; align-items: center; padding-top: 4px; }
.answer label { display: inline-flex; gap: 8px; align-items: center; font-weight: 600; cursor: pointer; }
input[type=checkbox] { width: 18px; height: 18px; accent-color: var(--ok); }
input[type=text] { flex: 1 1 220px; min-width: 0; background: var(--ink); color: var(--fg); border: 1px solid var(--line); border-radius: 6px; padding: 8px 10px; font: 14px var(--body); }
code { font: 13px var(--mono); color: var(--accent-hi); }
.scroll { overflow-x: auto; border: 1px solid var(--line); border-radius: 8px; background: var(--night); }
table { border-collapse: collapse; width: 100%; min-width: 720px; font-size: 14px; }
th, td { text-align: left; vertical-align: top; padding: 10px 12px; border-bottom: 1px solid var(--line); }
thead th { font: 600 11px var(--mono); letter-spacing: .1em; text-transform: uppercase; color: var(--muted); position: sticky; top: 0; background: var(--panel); }
tbody th { font: 600 13px var(--mono); color: var(--fg); white-space: nowrap; }
td.n { font-variant-numeric: tabular-nums; text-align: right; color: var(--muted); }
td.why { color: var(--muted); }
td.tick { white-space: nowrap; }
td.tick label { display: inline-flex; gap: 6px; align-items: center; cursor: pointer; }
.pill { display: inline-block; font: 600 11px/1.6 var(--mono); padding: 1px 8px; border-radius: 99px; border: 1px solid currentColor; white-space: nowrap; }
.pill.keep { color: var(--keep); } .pill.del { color: var(--del); } .pill.none { color: var(--muted); }
.muted { color: var(--muted); }
.note { color: var(--muted); max-width: 72ch; margin: 0; }
footer { color: var(--muted); font: 12px var(--mono); }
@media (max-width: 520px) { .item { grid-template-columns: 1fr; } .num { font-size: 22px; } }
@media (prefers-reduced-motion: reduce) { * { transition: none !important; } }
</style>
<main>
  <header>
    <div class="eyebrow">Project Calamity · Demo 3 · Run 21</div>
    <h1>Approve what you've played</h1>
    <p class="lede">Ten of the oldest open asks from your ledger, outside the boss and the story. Start the game (<code>init.ps1</code>, then BEGIN), press what each one says, judge the one thing, and tick it. A tick closes that row as "GG OK". Below them: this run's new switches, and every F2 tab as one batch.</p>
    <div class="bar"><button id="copy" type="button">Copy my answers</button><button id="clear" type="button" class="ghost">Clear my ticks</button><span class="status" id="status" role="status"></span></div>
  </header>

  <section aria-labelledby="h-items">
    <h2 id="h-items">The ten oldest open items</h2>
    <ol class="items">
%ITEMS%
    </ol>
  </section>

  <section aria-labelledby="h-new">
    <h2 id="h-new">Run 21's new switches</h2>
    <p class="note">All ON by default; OFF gives you Run 20. Tick "keep" and the OFF side goes next run.</p>
    <div class="scroll"><table>
      <thead><tr><th scope="col">F2 tab › row</th><th scope="col">What it does</th><th scope="col">Press</th><th scope="col">Keep?</th></tr></thead>
      <tbody>
%NEW%
      </tbody></table></div>
  </section>

  <section aria-labelledby="h-tabs">
    <h2 id="h-tabs">Every F2 tab, one batch (%NTABS% tabs)</h2>
    <p class="note">For each tab, tick to accept my call. "Delete the side you don't play" keeps what the game does now and removes the other branch of each on/off row; number sliders always stay. "Keep both sides" changes nothing. Nothing is deleted until you tick.</p>
    <div class="scroll"><table>
      <thead><tr><th scope="col">Tab</th><th scope="col">On/off</th><th scope="col">Numbers</th><th scope="col">My call</th><th scope="col">Why</th><th scope="col">Accept?</th></tr></thead>
      <tbody>
%TABS%
      </tbody></table></div>
  </section>

  <footer>Source: docs/goal21/APPROVE.md · %STAMP% · ticks stay in this browser; use "Copy my answers" to send them.</footer>
</main>
<script>
(function () {
  var KEY = "calamity-r21-approve";
  var state = {};
  try { state = JSON.parse(localStorage.getItem(KEY) || "{}") || {}; } catch (e) { state = {}; }
  function save() { try { localStorage.setItem(KEY, JSON.stringify(state)); } catch (e) {} }
  var inputs = document.querySelectorAll("input[id^=ok-], input[id^=note-]");
  inputs.forEach(function (el) {
    if (el.type === "checkbox") { el.checked = !!state[el.id]; } else { el.value = state[el.id] || ""; }
    var li = el.closest(".item"); if (li && el.type === "checkbox") li.classList.toggle("done", el.checked);
    el.addEventListener(el.type === "checkbox" ? "change" : "input", function () {
      state[el.id] = el.type === "checkbox" ? el.checked : el.value; save();
      if (li && el.type === "checkbox") li.classList.toggle("done", el.checked);
    });
  });
  var status = document.getElementById("status");
  function summary() {
    var lines = ["Run 21 APPROVE answers:"];
    document.querySelectorAll(".item").forEach(function (li) {
      var k = li.dataset.key, n = k.slice(1), code = li.querySelector(".code").textContent.trim();
      var ok = document.getElementById("ok-" + k).checked, note = document.getElementById("note-" + k).value.trim();
      lines.push("- item " + n + " (" + code + "): " + (ok ? "OK" : "not yet") + (note ? " - " + note : ""));
    });
    var keep = [], tabs = [];
    document.querySelectorAll("tr[data-key^=n]").forEach(function (tr) { var c = document.getElementById("ok-" + tr.dataset.key); if (c && c.checked) keep.push(tr.querySelector("th").textContent.trim()); });
    document.querySelectorAll("tr[data-key^=t]").forEach(function (tr) { var c = document.getElementById("ok-" + tr.dataset.key); if (c && c.checked) tabs.push(tr.querySelector("th").textContent.trim()); });
    lines.push("- keep (delete their OFF side): " + (keep.length ? keep.join("; ") : "none"));
    lines.push("- F2 tabs, accept the call: " + (tabs.length ? tabs.join(", ") : "none"));
    return lines.join("\n");
  }
  document.getElementById("copy").addEventListener("click", function () {
    var text = summary();
    function fallback() {
      var ta = document.createElement("textarea"); ta.value = text; ta.setAttribute("readonly", ""); ta.style.width = "100%"; ta.rows = 8;
      status.textContent = "Select the text below and copy it."; status.after(ta); ta.select();
    }
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(function () { status.textContent = "Copied. Paste it into the chat."; }, fallback);
    } else { fallback(); }
  });
  document.getElementById("clear").addEventListener("click", function () {
    state = {}; save();
    inputs.forEach(function (el) { if (el.type === "checkbox") el.checked = false; else el.value = ""; });
    document.querySelectorAll(".item").forEach(function (li) { li.classList.remove("done"); });
    status.textContent = "Cleared.";
  });
})();
</script>
'''

if __name__ == "__main__":
    main()
