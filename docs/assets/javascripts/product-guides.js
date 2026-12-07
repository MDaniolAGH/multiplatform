/*
 * Product Discovery and Launch to the Market guides: the product widgets.
 * Sorter, options board, three-point estimator, cost calculator and
 * assumption map. Plain DOM code, no framework. Each widget reads its data
 * from its own markup, so without JavaScript the page still shows the
 * content (answers, reasons, inputs); the script adds the interaction.
 * The stage maps use the engine in agentic-sdlc.js.
 */
(function () {
  "use strict";

  function all(root, sel) { return Array.prototype.slice.call(root.querySelectorAll(sel)); }
  function fill(text, vars) {
    var out = String(text);
    Object.keys(vars).forEach(function (k) { out = out.split("{" + k + "}").join(vars[k]); });
    return out;
  }
  function once(node) {
    if (node.dataset.ready) return false;
    node.dataset.ready = "1";
    node.classList.add("is-js");
    return true;
  }

  /* ---------- Sorter: each statement goes into one bin ---------- */

  function initSorter(sorter) {
    if (!once(sorter)) return;
    var items = all(sorter, ".sorter__item");
    var score = sorter.querySelector(".sorter__score");
    var summary = sorter.querySelector(".sorter__summary");

    function render() {
      var done = items.filter(function (i) { return i.dataset.done; }).length;
      var right = items.filter(function (i) { return i.dataset.done === "right"; }).length;
      score.textContent = right + " / " + items.length;
      sorter.classList.toggle("is-done", done === items.length);
      summary.textContent = right === items.length
        ? fill("All {n} right. Can you explain each one?", { n: right })
        : fill("{n} of {total} right first time. Read the explanations for the others.", { n: right, total: items.length });
    }

    items.forEach(function (item) {
      all(item, ".sorter__bin").forEach(function (btn) {
        btn.addEventListener("click", function () {
          if (item.dataset.done) return;
          var right = btn.dataset.key === item.dataset.bin;
          item.dataset.done = right ? "right" : "wrong";
          btn.classList.add(right ? "is-right" : "is-wrong");
          var answer = item.querySelector('.sorter__bin[data-key="' + item.dataset.bin + '"]');
          if (answer) answer.classList.add("is-answer");
          item.querySelector(".sorter__verdict").textContent = right ? "Right. " : "Not quite: ";
          render();
        });
      });
    });

    sorter.querySelector('[data-sorter="reset"]').addEventListener("click", function () {
      items.forEach(function (item) {
        delete item.dataset.done;
        all(item, ".sorter__bin").forEach(function (b) { b.classList.remove("is-right", "is-wrong", "is-answer"); });
      });
      render();
    });
    render();
  }

  /* ---------- Options board: hard limits strike out options ---------- */

  function initOptionsBoard(board) {
    if (!once(board)) return;
    var opts = all(board, ".optboard__opt");
    var boxes = all(board, "input[data-limit]");
    var out = board.querySelector(".optboard__out");
    var budgetKey = board.dataset.budgetKey;
    var budget = Number(board.dataset.budget);

    function render() {
      var on = boxes.filter(function (b) { return b.checked; }).map(function (b) { return b.dataset.limit; });
      var alive = 0;
      opts.forEach(function (o) {
        var broken = {};
        (o.dataset.breaks || "").split(" ").forEach(function (k) { if (k && on.indexOf(k) >= 0) broken[k] = true; });
        if (budgetKey && on.indexOf(budgetKey) >= 0 && Number(o.dataset.e) > budget) broken[budgetKey] = true;
        var n = Object.keys(broken).length;
        o.classList.toggle("is-out", n > 0);
        all(o, ".optboard__why li").forEach(function (li) { li.hidden = !broken[li.dataset.limit]; });
        if (!n) alive++;
      });
      if (!on.length) {
        out.innerHTML = "Switch on the client's hard limits. An option that breaks one is out, however cheap it is.";
      } else if (alive === 0) {
        out.innerHTML = "<b>No option survives.</b> Tell the client which limit would have to move, or recommend " +
          "doing nothing for now. “No” is a valid result.";
      } else {
        out.innerHTML = fill("<b>{n} of {total} options survive.</b> Compare those on the client's other " +
          "criteria, not on cost alone.", { n: alive, total: opts.length });
      }
    }
    boxes.forEach(function (b) { b.addEventListener("change", render); });
    render();
  }

  /* ---------- Three-point (PERT) estimate ---------- */

  function initEstimator(box) {
    if (!once(box)) return;
    var unit = box.dataset.unit || "hours";
    var out = box.querySelector(".estimator__out");
    function get(k) { return Number(box.querySelector('input[data-k="' + k + '"]').value); }
    function fmt(x) { return String(Math.round(x * 10) / 10); }

    function render() {
      var o = get("o"), m = get("m"), p = get("p");
      if (!(o <= m && m <= p) || p <= 0) {
        out.innerHTML = "<b>Check the order:</b> optimistic ≤ most likely ≤ pessimistic.";
        box.classList.add("is-invalid");
        return;
      }
      box.classList.remove("is-invalid");
      var e = (o + 4 * m + p) / 6;
      var sd = (p - o) / 6;
      var lo = Math.max(0, e - 2 * sd), hi = e + 2 * sd;
      var max = Math.max(p, hi) * 1.08;
      function pos(x) { return (x / max) * 100 + "%"; }
      box.querySelector(".estimator__range").style.cssText = "left:" + pos(lo) + ";width:calc(" + pos(hi) + " - " + pos(lo) + ")";
      var vals = { o: o, m: m, p: p };
      ["o", "m", "p"].forEach(function (k) {
        var t = box.querySelector('.estimator__tick[data-t="' + k + '"]');
        t.style.left = pos(vals[k]);
        t.dataset.label = k.toUpperCase() + " " + fmt(vals[k]);
      });
      var eb = box.querySelector(".estimator__e");
      eb.style.left = pos(e);
      eb.textContent = "E " + fmt(e);
      var skew = p - m > 2 * (m - o) ? " The pessimistic tail is long: say what could go wrong, and plan for it." : "";
      out.innerHTML = fill("<b>Expected: about {e} {unit}</b>, likely between {lo} and {hi} (E ± 2 × {sd}). " +
        "Give the client the range, not the single number.", { e: fmt(e), unit: unit, lo: fmt(lo), hi: fmt(hi), sd: fmt(sd) }) + skew;
    }
    all(box, "input").forEach(function (i) { i.addEventListener("input", render); });
    render();
  }

  /* ---------- Cost calculator: total cost of ownership ---------- */

  function initCostCalc(box) {
    if (!once(box)) return;
    var cur = box.dataset.currency || "PLN";
    function get(k) {
      var input = box.querySelector('input[data-k="' + k + '"]');
      return input ? Math.max(0, Number(input.value) || 0) : 0;
    }
    function fmt(x) { return Math.round(x).toLocaleString("en"); }

    function render() {
      var rate = get("rate");
      var months = get("months");
      var oneOff = get("oneOff") * rate;
      var running = months * (get("hosting") + get("support") * rate) + get("fees") * Math.max(1, Math.ceil(months / 12));
      var total = oneOff + running;
      var people = get("people");
      var per = people && months ? total / people / months : 0;
      box.querySelector('[data-out="total"]').textContent = fmt(total) + " " + cur;
      box.querySelector('[data-out="per"]').textContent = (per < 10 ? per.toFixed(2) : fmt(per)) + " " + cur;
      var share = total ? Math.round((running / total) * 100) : 0;
      all(box, ".costcalc__split .is-oneoff").forEach(function (i) { i.style.width = (100 - share) + "%"; });
      all(box, ".costcalc__split .is-running").forEach(function (i) { i.style.width = share + "%"; });
      box.querySelector(".costcalc__note").textContent =
        fill("Running costs are {p}% of the total. They are the part people forget.", { p: share });
    }
    all(box, "input").forEach(function (i) { i.addEventListener("input", render); });
    render();
  }

  /* ---------- Assumption map: what to test first ---------- */

  function initAssumptionMap(box) {
    if (!once(box)) return;
    var items = all(box, ".amap__item");
    var compare = box.querySelector('[data-act="compare"]');
    var again = box.querySelector('[data-act="again"]');
    var score = box.querySelector(".amap__score");
    var off = box.querySelector(".amap__off");
    var state = items.map(function () { return {}; });

    all(box, ".amap__reveal").forEach(function (r) { r.hidden = true; });
    if (off) off.hidden = true;

    // Fixed slots inside each quadrant, so numbers never sit on top of each other.
    function place(dot, crit, ev, k) {
      var col = k % 4, row = Math.floor(k / 4);
      dot.style.left = (ev ? 55 : 6) + col * 10.5 + "%";
      dot.style.top = (crit ? 22 : 72) + row * 13 + "%";
      dot.hidden = false;
    }
    function placed(s) { return s.crit !== undefined && s.ev !== undefined; }

    function update() {
      items.forEach(function (it, k) {
        var dot = box.querySelector('.amap__dot:not(.is-ours)[data-k="' + k + '"]');
        if (placed(state[k])) place(dot, state[k].crit, state[k].ev, k);
        else dot.hidden = true;
      });
      compare.disabled = !state.every(placed);
    }

    items.forEach(function (it, k) {
      all(it, ".amap__seg").forEach(function (seg) {
        all(seg, "button").forEach(function (b) {
          b.addEventListener("click", function () {
            if (box.classList.contains("is-compared")) return;
            all(seg, "button").forEach(function (x) { x.setAttribute("aria-pressed", x === b ? "true" : "false"); });
            state[k][seg.dataset.axis] = b.dataset.v === "1";
            update();
          });
        });
      });
    });

    compare.addEventListener("click", function () {
      var n = 0;
      items.forEach(function (it, k) {
        var c = it.dataset.crit === "1", e = it.dataset.ev === "1";
        var same = state[k].crit === c && state[k].ev === e;
        if (same) n++;
        it.classList.add(same ? "is-ok" : "is-diff");
        it.querySelector(".amap__reveal").hidden = false;
        place(box.querySelector('.amap__dot.is-ours[data-k="' + k + '"]'), c, e, k);
      });
      box.classList.add("is-compared");
      score.textContent = fill("{n} of {t} placed in the same quadrant as ours.", { n: n, t: items.length });
      if (off) off.hidden = false;
      compare.hidden = true;
      again.hidden = false;
    });

    again.addEventListener("click", function () {
      box.classList.remove("is-compared");
      state.forEach(function (s) { delete s.crit; delete s.ev; });
      items.forEach(function (it) {
        it.classList.remove("is-ok", "is-diff");
        it.querySelector(".amap__reveal").hidden = true;
        all(it, ".amap__seg button").forEach(function (x) { x.setAttribute("aria-pressed", "false"); });
      });
      all(box, ".amap__dot.is-ours").forEach(function (d) { d.hidden = true; });
      score.textContent = "";
      if (off) off.hidden = true;
      compare.hidden = false;
      again.hidden = true;
      update();
    });
    update();
  }

  function init() {
    all(document, ".sorter").forEach(initSorter);
    all(document, ".optboard").forEach(initOptionsBoard);
    all(document, ".estimator").forEach(initEstimator);
    all(document, ".costcalc").forEach(initCostCalc);
    all(document, ".amap").forEach(initAssumptionMap);
  }

  if (window.document$ && typeof window.document$.subscribe === "function") {
    window.document$.subscribe(init);
  } else if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", init);
  } else {
    init();
  }
})();
