// The symbol search in the docs sidebar. It has no dependencies.
//
// It reads the gem's search-index.json and shows an input and kind chips (All/Classes/Methods) over
// a ranked result list. HKSearch (search-core.js) scores the results, with its context fallback on,
// so a namespace query also finds the namespace's members. With an empty query and a kind chip
// active, it lists all entries of that kind (for example, "Methods" lists every method in the gem).
// With an empty query and no chip, it shows the class/module tree.
(function () {
  "use strict";

  const root = document.getElementById("hk-search");
  if (!root) return; // no sidebar (e.g. the landing page)

  const input = document.getElementById("hk-search-input");
  const chipsEl = document.getElementById("hk-search-chips");
  const resultsEl = document.getElementById("hk-search-results");
  const treeEl = document.getElementById("hk-tree");
  const tpl = document.getElementById("hk-result-tpl");
  const SELECTED = "bg-(--hk-color-neutral-subtle)";
  const MAX = 60;
  // Each page is its own document, so a result click loads a new page. We keep the query and active
  // chip in sessionStorage (per tab, keyed to this gem's index), so the results are still there on
  // the next page.
  const STORE_KEY = "hk-search";

  let index = [];
  let kind = "all";
  let selection = -1;

  fetch(root.dataset.index)
    .then((r) => (r.ok ? r.json() : []))
    .then((data) => {
      index = data; // canonical schema: { name, context, type, url, snippet }
      restore();
      render();
    })
    .catch(() => {});

  function setKind(k) {
    kind = k;
    for (const b of chipsEl.querySelectorAll("[data-kind]")) {
      b.setAttribute("aria-pressed", String(b.dataset.kind === k));
    }
  }

  function save() {
    try {
      sessionStorage.setItem(STORE_KEY, JSON.stringify({ i: root.dataset.index, q: input.value, k: kind }));
    } catch (_) {}
  }

  // Use a saved query only for the same gem, because each gem has a different index.
  function restore() {
    let s;
    try { s = JSON.parse(sessionStorage.getItem(STORE_KEY) || "null"); } catch (_) { return; }
    if (!s || s.i !== root.dataset.index) return;
    input.value = s.q || "";
    setKind(s.k || "all");
  }

  // The chips map to type groups: Classes = class|module, Methods = instance|class methods.
  function matchesKind(e) {
    if (kind === "all") return true;
    if (kind === "class") return e.type === "class" || e.type === "module";
    if (kind === "method") return e.type === "instance_method" || e.type === "class_method";
    return e.type === kind;
  }

  function compute(q) {
    if (q === "") {
      return index
        .filter(matchesKind)
        .sort((a, b) => (a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1));
    }
    const parsed = HKSearch.parseQuery(q);
    const scored = [];
    for (const e of index) {
      if (!matchesKind(e)) continue;
      const s = HKSearch.score(e, parsed, { matchContext: true });
      if (s !== null) scored.push([s, e]);
    }
    scored.sort((a, b) => b[0] - a[0]);
    return scored.map((pair) => pair[1]);
  }

  function render() {
    const q = input.value.trim();
    selection = -1;

    // Empty query and no kind filter: show the class/module tree.
    if (q === "" && kind === "all") {
      resultsEl.classList.add("hidden");
      resultsEl.innerHTML = "";
      showTree(true);
      return;
    }

    const matches = compute(q).slice(0, MAX);
    const here = location.pathname + location.hash; // the page (+anchor) we're on
    resultsEl.innerHTML = "";
    for (const e of matches) {
      const li = tpl.content.firstElementChild.cloneNode(true);
      li.querySelector("[data-title]").textContent = HKSearch.displayTitle(e);
      li.querySelector("[data-context]").textContent = e.context;
      li.querySelector("[data-kind]").textContent = HKSearch.KIND_LABEL[e.type] || e.type;
      const a = li.querySelector("a");
      a.href = e.url;
      a.title = HKSearch.displayName(e); // hover reveals the full path when the owner truncates
      if (e.url === here) a.setAttribute("aria-current", "page");
      resultsEl.appendChild(li);
    }
    if (matches.length === 0) {
      resultsEl.innerHTML = '<li class="px-1 py-1 text-sm text-neutral-subtle">No matches</li>';
    }
    showTree(false);
    resultsEl.classList.remove("hidden");
  }

  // The tree is `hidden lg:block`, so the `hidden` class can't hide it at desktop width (lg:block
  // wins). An inline style can hide it, and clearing the style gives back the responsive default.
  function showTree(show) {
    if (treeEl) treeEl.style.display = show ? "" : "none";
  }

  function links() {
    return Array.from(resultsEl.querySelectorAll("a"));
  }

  function highlight(items) {
    items.forEach((a, i) => a.classList.toggle(SELECTED, i === selection));
    if (items[selection]) items[selection].scrollIntoView({ block: "nearest" });
  }

  // Render again when the hash changes, to mark the current symbol (a result that is an anchor on
  // this page scrolls without a reload).
  window.addEventListener("hashchange", render);

  input.addEventListener("input", () => { render(); save(); });

  chipsEl.addEventListener("click", (ev) => {
    const btn = ev.target.closest("[data-kind]");
    if (!btn) return;
    setKind(btn.dataset.kind);
    render();
    save();
    input.focus();
  });

  input.addEventListener("keydown", (ev) => {
    const items = links();
    if (ev.key === "ArrowDown") {
      selection = Math.min(selection + 1, items.length - 1);
    } else if (ev.key === "ArrowUp") {
      selection = Math.max(selection - 1, 0);
    } else if (ev.key === "Enter") {
      const target = items[selection < 0 ? 0 : selection];
      if (target) window.location.href = target.href;
      return;
    } else if (ev.key === "Escape") {
      input.value = "";
      setKind("all");
      render();
      save();
      return;
    } else {
      return;
    }
    ev.preventDefault();
    highlight(items);
  });
})();
