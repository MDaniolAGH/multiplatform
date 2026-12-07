"""
MkDocs hook: turn short widget blocks in the guides into the HTML that
docs/assets/javascripts/product-guides.js makes interactive.

A widget is a fenced block whose language names it:

    ```scene                      a short chat
    Monday, 9:12: an email arrives          <- first line: the title
    client Ola: Hi! Can you add charts?     <- who (client, you, agent, other), name, text
    ```

    ```sorter                     put each statement into one bin
    title: Decision or solution?
    intro: optional sentence under the title
    bin: decision | Decision | client       <- key | label | colour (you, agent, tool,
    bin: solution | Solution | neutral          client, knowledge, audit, neutral)
    - solution | Build a chart screen | Why this is the answer.
    ```

    ```optboard                   options struck out by the client's hard limits
    need: Need: users notice patterns in their entries.
    limit: ondevice | Entries never leave the phone
    budget: budget | 12 | At most 12 team hours this sprint
    option: A. Keep as is | what it is | 0 1 2 | stays with the client | main risk
    breaks: ondevice | why option A breaks this limit
    ```

    ```estimate                   three-point estimate
    task: Option C, in team hours
    o: 6
    m: 10
    p: 20
    ```

    ```costcalc                   total cost of ownership
    title: The Mood Tracker for one year
    oneOff: 80 | One-off work (hours)       <- keys: oneOff rate hosting support fees people months
    ```

    ```amap                       assumption map (kind D, V, F or R; crit and ev 1 or 0)
    item: D | 1 | 0 | assumption | why we placed it there | cheapest test
    off: a test that is off-limits
    ```

Texts may use `code`, **bold** and *italics*, or plain HTML. Every widget
also reads well without JavaScript: answers, reasons and inputs are in the
HTML, and the script only adds the interaction.
"""

import html
import re

FENCE = re.compile(
    r"^(?P<indent>[ \t]*)```(?P<kind>scene|sorter|optboard|estimate|costcalc|amap)[ \t]*\n"
    r"(?P<body>.*?)^(?P=indent)```[ \t]*$",
    re.S | re.M,
)
TONES = {"you", "agent", "tool", "client", "knowledge", "audit", "neutral"}


def inline(text):
    """Small Markdown subset for widget text: `code`, **bold**, *italics*."""
    text = text.strip()
    text = re.sub(r"`([^`]+)`", lambda m: "<code>" + html.escape(m.group(1), quote=False) + "</code>", text)
    text = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", text)
    text = re.sub(r"(?<![*\w])\*(?!\s)(.+?)(?<!\s)\*(?![*\w])", r"<em>\1</em>", text)
    return text


def attr(value):
    return html.escape(str(value), quote=True)


def fields(line, n):
    parts = [p.strip() for p in line.split("|")]
    if len(parts) != n:
        raise ValueError(f"expected {n} fields separated by '|': {line!r}")
    return parts


def keyed(body):
    """Yield (key, value) pairs from 'key: value' lines and ('-', value) for '- ' lines."""
    for raw in body.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("- "):
            yield "-", line[2:]
            continue
        key, sep, value = line.partition(":")
        if not sep:
            raise ValueError(f"expected 'key: value': {line!r}")
        yield key.strip(), value.strip()


def scene(body):
    lines = [l for l in body.splitlines() if l.strip()]
    title, msgs = lines[0].strip(), []
    for line in lines[1:]:
        who, _, rest = line.strip().partition(" ")
        name, sep, text = rest.partition(": ")
        if who not in {"client", "you", "agent", "other"} or not sep:
            raise ValueError(f"scene line must be 'who Name: text': {line!r}")
        msgs.append(
            f'<li class="scene__msg is-{who}"><span class="scene__avatar" aria-hidden="true">{html.escape(name[:1])}</span>'
            f'<div class="scene__bubble"><b class="scene__name">{html.escape(name)}</b><span>{inline(text)}</span></div></li>'
        )
    return (
        f'<figure class="scene"><figcaption class="scene__title"><span>Scene</span>{inline(title)}</figcaption>'
        f'<ol class="scene__msgs">{"".join(msgs)}</ol></figure>'
    )


def sorter(body):
    title, intro, bins, items = "", "", [], []
    for key, value in keyed(body):
        if key == "title":
            title = value
        elif key == "intro":
            intro = value
        elif key == "bin":
            k, label, tone = fields(value, 3)
            if tone not in TONES:
                raise ValueError(f"unknown tone {tone!r}")
            bins.append((k, label, tone))
        elif key == "-":
            items.append(fields(value, 3))
    labels = {k: label for k, label, _ in bins}
    buttons = "".join(
        f'<button type="button" class="sorter__bin is-{tone}" data-key="{attr(k)}">{html.escape(label)}</button>'
        for k, label, tone in bins
    )
    rows = []
    for k, text, why in items:
        if k not in labels:
            raise ValueError(f"item bin {k!r} is not one of the bins")
        rows.append(
            f'<li class="sorter__item" data-bin="{attr(k)}"><p class="sorter__text">{inline(text)}</p>'
            f'<div class="sorter__bins" role="group" aria-label="Choose one">{buttons}</div>'
            f'<p class="sorter__why"><b class="sorter__verdict"></b><span class="sorter__answer">{html.escape(labels[k])}.</span> {inline(why)}</p></li>'
        )
    return (
        '<div class="pg-widget sorter"><div class="pg-head"><p class="pg-kicker">Sort it</p>'
        '<span class="sorter__score" aria-live="polite"></span></div>'
        f'<p class="pg-title">{inline(title)}</p>'
        + (f'<p class="pg-intro">{inline(intro)}</p>' if intro else "")
        + f'<ol class="sorter__items">{"".join(rows)}</ol>'
        '<div class="sorter__done"><span class="sorter__summary"></span>'
        '<button type="button" class="sdlc-btn" data-sorter="reset">Start again</button></div></div>'
    )


def optboard(body):
    need, limits, budget, options = "", [], None, []
    for key, value in keyed(body):
        if key == "need":
            need = value
        elif key == "limit":
            limits.append(fields(value, 2))
        elif key == "budget":
            budget = fields(value, 3)
        elif key == "option":
            name, what, omp, duties, risk = fields(value, 5)
            o, m, p = (float(x) for x in omp.split())
            options.append({"name": name, "what": what, "o": o, "m": m, "p": p,
                            "duties": duties, "risk": risk, "breaks": []})
        elif key == "breaks":
            options[-1]["breaks"].append(fields(value, 2))
    all_limits = limits + ([budget[0::2]] if budget else [])
    boxes = "".join(
        f'<label><input type="checkbox" data-limit="{attr(k)}"> <span>{inline(label)}</span></label>' for k, label in all_limits
    )
    num = lambda x: f"{x:g}"
    cards = []
    for opt in options:
        e = round((opt["o"] + 4 * opt["m"] + opt["p"]) / 6, 1)
        why = "".join(f'<li data-limit="{attr(k)}" hidden>{inline(w)}</li>' for k, w in opt["breaks"])
        if budget:
            why += f'<li data-limit="{attr(budget[0])}" hidden>Expected effort ({num(e)} h) is over the budget.</li>'
        cards.append(
            f'<article class="optboard__opt" data-e="{num(e)}" data-breaks="{attr(" ".join(k for k, _ in opt["breaks"]))}">'
            f'<header><b>{inline(opt["name"])}</b><span class="optboard__e" title="Three-point estimate in team hours">≈ {num(e)} h</span></header>'
            f'<p>{inline(opt["what"])}</p><dl><dt>O / M / P</dt><dd>{num(opt["o"])} / {num(opt["m"])} / {num(opt["p"])} h</dd>'
            f'<dt>Stays with the client</dt><dd>{inline(opt["duties"])}</dd><dt>Main risk</dt><dd>{inline(opt["risk"])}</dd></dl>'
            f'<ul class="optboard__why">{why}</ul></article>'
        )
    data = f' data-budget-key="{attr(budget[0])}" data-budget="{attr(budget[1])}"' if budget else ""
    return (
        f'<div class="pg-widget optboard"{data}><p class="pg-kicker">Options board</p><p class="pg-title">{inline(need)}</p>'
        f'<div class="optboard__limits" role="group" aria-label="Hard limits"><span class="sdlc-legend__hint">Hard limits from the client:</span>{boxes}</div>'
        f'<div class="optboard__grid">{"".join(cards)}</div><p class="optboard__out" aria-live="polite"></p></div>'
    )


def estimate(body):
    d = dict(keyed(body))
    unit = d.get("unit", "hours")
    inputs = "".join(
        f'<label><span>{label}</span><input type="number" min="0" step="0.5" value="{attr(d[k])}" data-k="{k}"></label>'
        for k, label in (("o", "Optimistic (O)"), ("m", "Most likely (M)"), ("p", "Pessimistic (P)"))
    )
    return (
        f'<div class="pg-widget estimator" data-unit="{attr(unit)}"><p class="pg-kicker">Three-point estimate</p>'
        f'<p class="pg-title">{inline(d["task"])}</p><div class="estimator__inputs">{inputs}</div>'
        '<div class="estimator__scale" aria-hidden="true"><div class="estimator__range"></div>'
        '<i class="estimator__tick" data-t="o"></i><i class="estimator__tick" data-t="m"></i><i class="estimator__tick" data-t="p"></i>'
        '<b class="estimator__e"></b></div><p class="estimator__out" aria-live="polite"></p></div>'
    )


def costcalc(body):
    title, currency, perLabel, inputs = "", "PLN", "Per user per month", []
    for key, value in keyed(body):
        if key == "title":
            title = value
        elif key == "currency":
            currency = value
        elif key == "per":
            perLabel = value
        else:
            v, label = fields(value, 2)
            inputs.append(
                f'<label><span>{inline(label)}</span><input type="number" min="0" step="1" value="{attr(v)}" data-k="{attr(key)}"></label>'
            )
    return (
        f'<div class="pg-widget costcalc" data-currency="{attr(currency)}"><p class="pg-kicker">Business case calculator</p>'
        f'<p class="pg-title">{inline(title)}</p><div class="costcalc__inputs">{"".join(inputs)}</div>'
        '<div class="costcalc__out"><div class="costcalc__big"><span>Total cost of ownership</span><b data-out="total"></b></div>'
        f'<div class="costcalc__big is-main"><span>{html.escape(perLabel)}</span><b data-out="per"></b></div>'
        '<div class="costcalc__split" aria-hidden="true"><i class="is-oneoff"></i><i class="is-running"></i></div>'
        '<p class="costcalc__legend"><span><i class="is-oneoff"></i>one-off work</span><span><i class="is-running"></i>running costs</span></p>'
        '<p class="costcalc__note" aria-live="polite"></p></div></div>'
    )


def amap(body):
    kinds = {"D": "Desirable", "V": "Viable", "F": "Feasible", "R": "Allowed"}
    items, off = [], []
    for key, value in keyed(body):
        if key == "item":
            items.append(fields(value, 6))
        elif key == "off":
            off.append(value)
    rows, dots = [], []
    for k, (kind, crit, ev, text, why, test) in enumerate(items):
        crit_t = "the idea dies" if crit == "1" else "we adapt"
        ev_t = "some" if ev == "1" else "none"
        rows.append(
            f'<li class="amap__item" data-crit="{attr(crit)}" data-ev="{attr(ev)}">'
            f'<p class="amap__text"><span class="amap__n">{k + 1}</span><span class="amap__kind is-{attr(kind)}">{kinds[kind]}</span> {inline(text)}</p>'
            '<div class="amap__qs">'
            '<span class="amap__pair"><span class="amap__q">If it is wrong…</span><span class="amap__seg" data-axis="crit">'
            '<button type="button" data-v="1" aria-pressed="false">the idea dies</button><button type="button" data-v="0" aria-pressed="false">we adapt</button></span></span>'
            '<span class="amap__pair"><span class="amap__q">Evidence today?</span><span class="amap__seg" data-axis="ev">'
            '<button type="button" data-v="0" aria-pressed="false">none</button><button type="button" data-v="1" aria-pressed="false">some</button></span></span>'
            '</div>'
            f'<div class="amap__reveal" hidden><p><b>Ours:</b> {crit_t} · evidence: {ev_t}. {inline(why)}</p>'
            f'<p><b>Cheapest test:</b> {inline(test)}</p></div></li>'
        )
        dots.append(f'<span class="amap__dot" data-k="{k}" hidden>{k + 1}</span><span class="amap__dot is-ours" data-k="{k}" hidden>{k + 1}</span>')
    off_html = ""
    if off:
        off_html = ('<div class="amap__off" hidden><p class="amap__offtitle">Tests that are off-limits</p><ul>'
                    + "".join(f"<li>{inline(o)}</li>" for o in off) + "</ul></div>")
    return (
        '<div class="pg-widget amap"><p class="pg-kicker">Assumption map: what to test first</p>'
        '<p class="pg-intro">For each assumption, answer two questions. Its number moves on the map. Then compare with ours.</p>'
        f'<div class="amap__layout"><ol class="amap__list">{"".join(rows)}</ol>'
        '<div class="amap__side"><div class="amap__plot" role="img" aria-label="Matters if wrong, against evidence today">'
        '<span class="amap__quad is-tl">Test first</span><span class="amap__quad is-tr">Keep checking</span>'
        f'<span class="amap__quad is-bl">Park for now</span><span class="amap__quad is-br">Fine for now</span>{"".join(dots)}</div>'
        '<p class="amap__axes">↑ matters if wrong · → evidence today</p>'
        '<div class="amap__bar"><button type="button" class="sdlc-btn sdlc-btn--primary" data-act="compare" disabled>Compare with ours</button>'
        '<button type="button" class="sdlc-btn" data-act="again" hidden>Start again</button></div>'
        f'<p class="amap__score" aria-live="polite"></p></div></div>{off_html}</div>'
    )


BUILDERS = {"scene": scene, "sorter": sorter, "optboard": optboard,
            "estimate": estimate, "costcalc": costcalc, "amap": amap}


def on_page_markdown(markdown, page, config, files):
    def replace(match):
        kind = match.group("kind")
        try:
            out = BUILDERS[kind](match.group("body"))
        except (ValueError, KeyError, IndexError) as err:
            where = page.file.src_path if page is not None else "?"
            raise ValueError(f"{where}: bad ```{kind} block: {err}") from err
        # A raw HTML block must start at the margin and stand alone.
        return "\n" + out + "\n"

    return FENCE.sub(replace, markdown)
