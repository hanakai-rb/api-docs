// The site-wide symbol search. It has no dependencies. It is a ⌘K modal over the merged
// search-index.json from Steps::WriteSearchIndex (its URL is the modal's data-index). HKSearch
// (search-core.js) does the scoring, the highlighting and the names. This file does the fetch, the
// same-gem bonus, the rendering and the keyboard navigation. It uses the hk-gsearch-* ids and
// data-* attributes in templates/_global_search.html.erb, and the header's .search-activate-button
// elements. It also keeps the "Search the guides" link current: the link goes to the site's own
// search, with the typed text in its `search` parameter. It remembers the typed text for an hour, as
// the site's search does, so that the search shows the same results when it opens on the next page.
(function () {
  "use strict";

  const root = document.getElementById("hk-gsearch");
  if (!root) return;

  const input = document.getElementById("hk-gsearch-input");
  const resultsEl = document.getElementById("hk-gsearch-results");
  const backdrop = document.getElementById("hk-gsearch-backdrop");
  const closeBtn = document.getElementById("hk-gsearch-close");
  const tpl = document.getElementById("hk-gsearch-result-tpl");
  const messageEl = document.getElementById("hk-gsearch-message");
  const guidesLink = document.getElementById("hk-gsearch-guides");
  const guidesLabel = guidesLink.querySelector("[data-label]");
  const SELECTED = "bg-(--hk-color-neutral-subtle)";
  const MAX_RESULTS = 30;
  // Puts symbols from the current gem first when scores are almost equal. It is larger than the
  // core's name-length adjustment and much smaller than the gap between its scoring tiers, so it
  // does not put a weaker match above a better one.
  const SAME_GEM_BONUS = 3;
  // Where the browser keeps the typed text, and how long it stays current. The site's search keeps
  // its own text under another key, for the same time.
  const STORAGE_KEY = "hk-api-search";
  const EXPIRY_MS = 60 * 60 * 1000;

  // The gem whose docs we're on (pages live at <base path>/<gem>/<minor> and below), "" on the landing
  // page. The template gives the base path ("/api").
  const basePath = root.dataset.basePath || "";
  const currentGem = location.pathname.startsWith(basePath + "/")
    ? location.pathname.slice(basePath.length).split("/")[1] || ""
    : "";

  let index = null;
  let loading = null;
  let open = false;
  let selection = 0;

  function saveQuery() {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify({ search: input.value, timestamp: Date.now() }));
    } catch {
      // The browser gives no storage (private mode, or a full disk). The search works without it.
    }
  }

  // The remembered text, or "" when there is none or it is too old.
  function savedQuery() {
    try {
      const { search, timestamp } = JSON.parse(localStorage.getItem(STORAGE_KEY));
      return typeof search === "string" && Date.now() - timestamp < EXPIRY_MS ? search : "";
    } catch {
      return "";
    }
  }

  // Fetch the merged index once, when the modal first opens, so that a page load does not fetch it.
  function load() {
    loading ||= fetch(root.dataset.index)
      .then((r) => (r.ok ? r.json() : []))
      .then((data) => { index = data; render(); })
      .catch(() => { index = []; });
    return loading;
  }

  function openModal() {
    if (open) return;
    open = true;
    load();
    root.removeAttribute("inert");
    root.classList.add("active");
    document.documentElement.style.overflow = "hidden";
    input.focus();
    input.select();
  }

  function closeModal() {
    if (!open) return;
    open = false;
    saveQuery();
    root.setAttribute("inert", "");
    root.classList.remove("active");
    document.documentElement.style.overflow = "";
  }

  // Score the whole index and add the same-gem bonus before taking the top N, so that the cut does
  // not remove a same-gem result that the bonus would lift. Returns the top N and the count of all
  // matches.
  function compute(parsed) {
    const scored = [];
    for (const e of index) {
      const s = HKSearch.score(e, parsed);
      if (s === null) continue;
      scored.push([currentGem && e.gem === currentGem ? s + SAME_GEM_BONUS : s, e]);
    }
    scored.sort((a, b) => b[0] - a[0]);
    return { matches: scored.slice(0, MAX_RESULTS).map((pair) => pair[1]), total: scored.length };
  }

  // Put the typed text in the link to the site's search, and in the link's label.
  function updateGuidesLink(query) {
    const url = new URL(guidesLink.href);
    url.searchParams.set("search", query);
    guidesLink.href = url.href;
    guidesLabel.textContent = query === "" ? "Search the guides" : "Search the guides for \u201c" + query + "\u201d";
  }

  function render() {
    const query = input.value.trim();
    selection = 0;
    resultsEl.innerHTML = "";
    messageEl.textContent = "";
    updateGuidesLink(query);

    if (query === "" || !index) {
      input.setAttribute("aria-expanded", "false");
      return;
    }

    const parsed = HKSearch.parseQuery(query);
    const { matches, total } = compute(parsed);
    matches.forEach((e, i) => {
      const li = tpl.content.firstElementChild.cloneNode(true);
      li.id = "hk-gsearch-opt-" + i;
      const display = HKSearch.displayName(e);
      const a = li.querySelector("a");
      a.href = e.url;
      a.title = display;
      li.querySelector("[data-title]").innerHTML = HKSearch.highlightToHTML(display, parsed);
      li.querySelector("[data-kind]").textContent = HKSearch.KIND_LABEL[e.type] || e.type;
      // A gem's own entry already shows the gem's name as its title.
      if (e.type === "gem") li.querySelector("[data-gem]").remove();
      else li.querySelector("[data-gem]").textContent = e.gem;
      const snippet = li.querySelector("[data-snippet]");
      if (e.snippet) {
        snippet.innerHTML = e.snippet; // docstring HTML that we render, as on the pages
      } else {
        snippet.remove();
      }
      resultsEl.appendChild(li);
    });

    // The wording of the site's search.
    if (total === 0) {
      messageEl.textContent = "No results for " + query;
    } else if (total > matches.length) {
      messageEl.textContent = "Top " + matches.length + " of " + total + " results for " + query;
    } else {
      messageEl.textContent = total + (total === 1 ? " result for " : " results for ") + query;
    }
    input.setAttribute("aria-expanded", "true");
    highlight();
  }

  function options() {
    return Array.from(resultsEl.querySelectorAll("[role=option]"));
  }

  function highlight() {
    const items = options();
    items.forEach((li, i) => {
      const selected = i === selection;
      li.setAttribute("aria-selected", String(selected));
      li.querySelector("a").classList.toggle(SELECTED, selected);
    });
    const current = items[selection];
    input.setAttribute("aria-activedescendant", current ? current.id : "");
    if (current) current.scrollIntoView({ block: "nearest" });
  }

  input.addEventListener("input", render);

  input.addEventListener("keydown", (ev) => {
    const items = options();
    if (ev.key === "ArrowDown") {
      selection = Math.min(selection + 1, items.length - 1);
    } else if (ev.key === "ArrowUp") {
      selection = Math.max(selection - 1, 0);
    } else if (ev.key === "Enter") {
      const target = items[selection] && items[selection].querySelector("a");
      if (target) window.location.href = target.href;
      return;
    } else {
      return;
    }
    ev.preventDefault();
    highlight();
  });

  // ⌘K/Ctrl-K anywhere; "/" when not already typing somewhere; Escape backs out of the query first,
  // then the modal. We listen in the capture phase, so that a focused input can't stop the
  // shortcuts (as the site's search does).
  window.addEventListener(
    "keydown",
    (ev) => {
      if ((ev.metaKey || ev.ctrlKey) && ev.key === "k") {
        ev.preventDefault();
        open ? closeModal() : openModal();
        return;
      }
      if (ev.key === "/" && !open) {
        const t = ev.target;
        if (t instanceof Element && (t.closest("input, textarea, select") || t.closest("[contenteditable=true]"))) return;
        ev.preventDefault();
        openModal();
        return;
      }
      if (ev.key === "Escape" && open) {
        if (input.value !== "") {
          input.value = "";
          render();
        } else {
          closeModal();
        }
      }
    },
    { capture: true }
  );

  for (const button of document.querySelectorAll(".search-activate-button")) {
    button.addEventListener("click", openModal);
  }
  backdrop.addEventListener("click", closeModal);
  closeBtn.addEventListener("click", closeModal);

  // Remember the text when the reader leaves the page, such as by a click on a result. iOS Safari
  // does not always send `pagehide`, so `visibilitychange` covers it there.
  window.addEventListener("pagehide", saveQuery);
  document.addEventListener("visibilitychange", () => {
    if (document.visibilityState === "hidden") saveQuery();
  });

  // Start with the remembered text. The results come when the modal first opens and the index
  // loads. The open modal selects the text, so typing replaces it.
  input.value = savedQuery();
  updateGuidesLink(input.value.trim());
})();
