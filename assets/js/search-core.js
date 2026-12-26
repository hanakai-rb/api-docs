// The symbol-search code used by the sidebar search (docs-search.js, one gem) and the site-wide
// modal (global-search.js, all gems). It reads the entries written by Doc::SearchEntry ({ name,
// context, type, url, snippet }, and gem in the merged index) and gives the qualified name, the
// display title, the score and the match highlight for each. It is the `HKSearch` global: this
// project has no JS bundler, so the scripts share globals and load in order (search-core.js first,
// then the two searches).
//
// The tiered scoring (exact > prefix > substring > fuzzy), the ::/#/. query modes, the case-aware
// type priority, and highlightMatch() are adapted from RDoc's Aliki theme search ranker
// (BSD-2-Clause, same as rdoc):
//   https://github.com/ruby/rdoc/blob/e4e79c46772da38a68cb1397e330a6d13633d8e6/lib/rdoc/generator/template/aliki/js/search_ranker.js
// Our changes to it:
// - Names and titles come from the Doc::SearchEntry fields.
// - A suffix tier. A qualified query that ends a symbol's name at a segment boundary (for example
//   "monads::result" for Dry::Monads::Result) ranks below an exact match and above the names nested
//   under that symbol.
// - Type priority comes from the query's separators, not its case. A "#" or "." query asks for
//   methods. A bare or "::" query asks for a class, module or constant. People type lowercase, so
//   case tells us nothing.
// - Within a tier, a bonus for matches at word starts and after ::, _, . or #. Aliki ranks fuzzy
//   matches only by length.
// - An optional match on the context, for the sidebar.
// - Lowercase names are cached per entry.
// - Entries for the gems themselves (type "gem", in the merged index only). A gem's name is words
//   joined by "-" or "_". A query that is one of the words ranks as the gem's exact name, and a
//   query that starts one of the words ranks as a prefix. A gem also gets a small bonus. So
//   "router" shows the hanami-router gem above the Hanami::Router class.
(function () {
  "use strict";

  // Highlight markers wrapped around matched characters; the UIs turn these into <em>. Private-use
  // control chars so they can't occur in real text.
  var HL_OPEN = "\u0001";
  var HL_CLOSE = "\u0002";

  // Tiers are spaced far enough apart that a better match type always wins; the smaller bonuses
  // below only change the order inside a tier.
  var SCORE_EXACT_FULL_NAME = 1000000; // query exactly equals the qualified name
  var SCORE_MATCH_SUFFIX = 100000; // qualified query ends a symbol's name at a boundary (names that symbol)
  var SCORE_MATCH_PREFIX = 10000;
  var SCORE_MATCH_SUBSTRING = 5000;
  var SCORE_MATCH_FUZZY = 1000; // query chars appear in order (subsequence)
  var SCORE_EXACT_NAME = 500; // unqualified name equals the query
  var SCORE_TYPE_PRIORITY = 100; // entry's kind matches the kind the query asks for
  var SCORE_TOP_LEVEL = 50; // top-level symbol over a namespaced one
  var SCORE_CLASS_METHOD = 10; // class method over instance method
  var SCORE_GEM = 20; // a gem over a symbol with the same match (the gem "rom" over the module ROM)
  var SCORE_CONTEXT_PENALTY = 2000; // a context-only match (sidebar) sits below any real name match
  var BOUNDARY_CAP = 200; // ceiling on the boundary bonus, well under a tier gap

  var KIND_LABEL = {
    class: "class",
    module: "module",
    instance_method: "method",
    class_method: "method",
    constant: "const",
    gem: "gem",
  };

  function isSeparator(ch) {
    return !/[a-z0-9]/.test(ch);
  }

  // The key to match against: "Foo::Bar" for namespaces/constants, "Foo#bar" for instance methods,
  // "Foo::bar" for class methods. Class methods join with "::" (RDoc's convention) because a "."
  // query is changed to "::" for matching, so both "View.expose" and "View::expose" find the
  // method.
  function qualifiedName(entry) {
    if (!entry.context) return entry.name;
    var joiner = entry.type === "instance_method" ? "#" : "::";
    return entry.context + joiner + entry.name;
  }

  // The name to show in results: the same, but class methods use "Foo.bar" (Dry::View.expose), the
  // notation Rubyists use today. qualifiedName stays the key to match against, so a "::" query
  // still finds the method.
  function displayName(entry) {
    if (!entry.context) return entry.name;
    var joiner =
      entry.type === "instance_method"
        ? "#"
        : entry.type === "class_method"
          ? "."
          : "::";
    return entry.context + joiner + entry.name;
  }

  // The sidebar's compact title: methods carry their "#"/"." sigil, everything else is the bare
  // name (the owner shows separately as the context line).
  function displayTitle(entry) {
    if (entry.type === "instance_method") return "#" + entry.name;
    if (entry.type === "class_method") return "." + entry.name;
    return entry.name;
  }

  function parseQuery(query) {
    var lower = query.toLowerCase();
    var isNamespaceQuery = query.includes("::");
    var isMethodQuery = query.includes("#") || query.includes(".");
    // Matching changes "." to "::" so "View.expose" and "View::expose" match the same key.
    // Highlighting keeps the "." so that it can mark the match in the "."-style display name.
    var normalized = query.includes(".") ? lower.replace(/\./g, "::") : lower;

    return {
      original: query,
      normalized: normalized,
      displayQuery: lower,
      // ::/#/. queries are about a specific member, so match the qualified name.
      matchesFullName: isNamespaceQuery || isMethodQuery,
      // Type priority comes from the query's separators, not its case: people type lowercase, so
      // "monads::result" must not count as a method query. A "#"/"." query names a method; other
      // queries look for a class, module or constant. Matching always ignores case.
      prioritizeMethod: isMethodQuery,
    };
  }

  function lowerName(entry) {
    return entry._name != null
      ? entry._name
      : (entry._name = entry.name.toLowerCase());
  }

  function lowerQualified(entry) {
    return entry._qual != null
      ? entry._qual
      : (entry._qual = qualifiedName(entry).toLowerCase());
  }

  function isSubsequence(target, query) {
    var ti = 0;
    for (var qi = 0; qi < query.length; qi++) {
      ti = target.indexOf(query[qi], ti);
      if (ti === -1) return false;
      ti++;
    }
    return true;
  }

  // Which match tier `query` earns against `target` (already lowercase), or 0.
  function matchTier(target, query) {
    if (target.startsWith(query)) return SCORE_MATCH_PREFIX;
    if (target.includes(query)) return SCORE_MATCH_SUBSTRING;
    if (isSubsequence(target, query)) return SCORE_MATCH_FUZZY;
    return 0;
  }

  // How `query` matches the words of a gem's name (already lowercase): 2 when it is one or more
  // whole words ("router" or "hanami-router" in "hanami-router"), 1 when it starts a word ("rout"),
  // 0 for neither.
  function gemWordMatch(name, query) {
    var best = 0;
    for (var at = name.indexOf(query); at !== -1; at = name.indexOf(query, at + 1)) {
      if (at > 0 && !isSeparator(name[at - 1])) continue;
      var end = at + query.length;
      if (end === name.length || isSeparator(name[end])) return 2;
      best = 1;
    }
    return best;
  }

  // Whether `query` names the last symbol of `qualified`: it ends `qualified`, and starts at a
  // segment boundary. "monads::result" ends "dry::monads::result" after the "::" before "monads",
  // so it names Dry::Monads::Result. It does not end "...::result::success" (a nested symbol).
  function endsAtBoundary(qualified, query) {
    if (!qualified.endsWith(query)) return false;
    var start = qualified.length - query.length;
    return (
      start === 0 || isSeparator(query[0]) || isSeparator(qualified[start - 1])
    );
  }

  // A small bonus for query chars that fall at the start, right after a separator, or next to the
  // previous matched char. It puts a fuzzy match on every word start above a scattered one, which
  // Aliki's tiebreak (by length only) does not do.
  function boundaryBonus(target, query) {
    var bonus = 0;
    var ti = 0;
    var prev = -2;
    for (var qi = 0; qi < query.length; qi++) {
      var at = target.indexOf(query[qi], ti);
      if (at === -1) break;
      if (at === 0) bonus += 60;
      else if (isSeparator(target[at - 1])) bonus += 12;
      if (at === prev + 1) bonus += 8; // consecutive run
      prev = at;
      ti = at + 1;
    }
    return bonus > BOUNDARY_CAP ? BOUNDARY_CAP : bonus;
  }

  // Score `entry` against a parsed query. Returns a number, or null for no match. opts.matchContext
  // (sidebar) lets a plain query also match the owning namespace, at a penalty, so "view" finds
  // Hanami::View's members even when a member's name does not contain "view".
  function score(entry, q, opts) {
    var name = lowerName(entry);
    var qualified = lowerQualified(entry);

    if (q.matchesFullName && qualified === q.normalized)
      return SCORE_EXACT_FULL_NAME;

    var target = q.matchesFullName ? qualified : name;
    var tier;
    if (q.matchesFullName && endsAtBoundary(qualified, q.normalized)) {
      tier = SCORE_MATCH_SUFFIX;
    } else {
      tier = matchTier(target, q.normalized);
    }
    var contextMatch = false;
    var gemWords = entry.type === "gem" ? gemWordMatch(name, q.normalized) : 0;
    if (gemWords > 0) tier = SCORE_MATCH_PREFIX;

    if (tier === 0) {
      if (opts && opts.matchContext && !q.matchesFullName) {
        tier = matchTier(qualified, q.normalized);
        if (tier === 0) return null;
        target = qualified;
        contextMatch = true;
      } else {
        return null;
      }
    }

    var s = tier + boundaryBonus(target, q.normalized);
    if (contextMatch) s -= SCORE_CONTEXT_PENALTY;

    var isMethod =
      entry.type === "instance_method" || entry.type === "class_method";
    if (q.prioritizeMethod ? isMethod : !isMethod) s += SCORE_TYPE_PRIORITY;
    if (entry.type === "class_method") s += SCORE_CLASS_METHOD;
    if (entry.type === "gem") s += SCORE_GEM;
    if (!entry.context) s += SCORE_TOP_LEVEL;
    if (name === q.normalized || gemWords === 2) s += SCORE_EXACT_NAME;
    s -= entry.name.length * 0.1; // prefer shorter names; smaller than the boundary bonus

    return s;
  }

  function escapeHTML(html) {
    return html.replace(/[&<>"`']/g, function (c) {
      return "&#" + c.charCodeAt(0) + ";";
    });
  }

  // Wrap the matched portion of `text` in the highlight markers: the contiguous run if the query
  // appears whole, otherwise each matched char. Uses the query before "." is changed to "::", so
  // that it can mark the match in the "."-style display name a caller passes in.
  function highlightMatch(text, q) {
    if (!text || !q) return text;
    var lower = text.toLowerCase();
    var query = q.displayQuery;

    var at = lower.indexOf(query);
    if (at !== -1) {
      return (
        text.slice(0, at) +
        HL_OPEN +
        text.slice(at, at + query.length) +
        HL_CLOSE +
        text.slice(at + query.length)
      );
    }

    var out = "";
    var ti = 0;
    for (var qi = 0; qi < query.length; qi++) {
      var ci = lower.indexOf(query[qi], ti);
      if (ci === -1) return text;
      out += text.slice(ti, ci) + HL_OPEN + text[ci] + HL_CLOSE;
      ti = ci + 1;
    }
    return out + text.slice(ti);
  }

  // Escape `text`, then turn the markers into <em>, to set a highlighted title as innerHTML.
  function highlightToHTML(text, q) {
    return escapeHTML(highlightMatch(text, q))
      .split(HL_OPEN)
      .join("<em>")
      .split(HL_CLOSE)
      .join("</em>");
  }

  window.HKSearch = {
    KIND_LABEL: KIND_LABEL,
    parseQuery: parseQuery,
    qualifiedName: qualifiedName,
    displayName: displayName,
    displayTitle: displayTitle,
    score: score,
    highlightMatch: highlightMatch,
    highlightToHTML: highlightToHTML,
  };
})();
