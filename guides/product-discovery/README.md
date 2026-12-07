# Product Discovery: From Request to Recommendation

<!-- glossary-skip: record, provider -->

<div class="lab-meta" markdown>
<div class="lab-meta__row"><span class="lab-meta__label">Course</span> Multiplatform Mobile Software Engineering in Practice</div>
<div class="lab-meta__row"><span class="lab-meta__label">Type</span> Guide 2 of 4. Read it during sprint 1, the discovery sprint, and keep it open during the project</div>
<div class="lab-meta__row"><span class="lab-meta__label">Reading time</span> about 45 min, plus about 20 min of exercises</div>
<div class="lab-meta__row"><span class="lab-meta__label">Builds on</span> <span>The <a href="../idea-validation/">Idea Validation guide</a>; leads to the <a href="../agentic-sdlc/">Agentic SDLC guide</a>, which shows how to build the result</span></div>
</div>

A coding agent can build a screen in minutes, and it builds the wrong screen just as fast. It can also write a fluent analysis, twenty user stories and a cost table in minutes, and it writes them just as fluently when they are wrong. Writing code is getting cheap. **Deciding what to build is not.** The value moves to the person who can tell evidence from a plausible guess.

This guide starts when somebody asks you for something. It follows one request for the Mood Tracker from an email to a one-page recommendation, which becomes **issue #7**: the weekly summary you build in the [Agentic SDLC guide](../agentic-sdlc/README.md). All people, organisations, reviews and numbers are invented for teaching.

!!! info "Who is your client in this course?"
    For your team project, the client is **a real person outside your team who has the problem**: someone from a student club, a small business, a lecturer or a library. Ask them for one meeting at the start and a short check-in after each sprint. If nobody is available, your team writes the brief itself from the conversations described in the [Idea Validation guide](../idea-validation/README.md#interviews), and one team member plays the client: they keep the client log and answer only from the interview notes. When the notes say nothing, the answer is "unknown", and the team goes back to one of the people it interviewed.

!!! tip "Starting from your own idea"
    If your team comes from the [Idea Validation guide](../idea-validation/README.md) with an idea of its own, the outputs from that guide become your inputs here: the problem statement and your client's first message become `request.md`; the conversation notes and the assumption map seed `assumptions.md` and the stakeholder table; who pays and who could block you are the stakeholders; the result of the prototype test goes into `assumptions.md` as evidence for or against an assumption. Then follow the same ten stages.

<div class="grid cards" markdown>

- :material-target:{ .lg .middle } **After reading, you can**

    ---

    - [ ] Turn a request into a decision, and keep facts, assumptions and unknowns separate
    - [ ] Notice when a feature or a sentence changes what the product promises
    - [ ] Ask only questions whose answers change your recommendation, and report what the app really does
    - [ ] Write user stories with sources, testable criteria and priorities, and define a first slice
    - [ ] Compare options by hard limits and three-point estimates, and write a one-page recommendation

- :material-map-legend:{ .lg .middle } **How to read this guide**

    ---

    | Section | What it covers |
    |---|---|
    | The request and the map | The story, on one interactive map |
    | 1–2 | The decision; facts, assumptions and people |
    | 3–4 | What the product promises; questions and observations |
    | 5–6 | User stories; criteria and priorities |
    | 7 | The first slice, and words with one meaning |
    | 8 | Options, estimates and the one-page recommendation |
    | What your team delivers | The minimum for your project |

</div>

---

## Why Discovery Comes First

A request is rarely the need. "Add charts" is one person's idea of how to solve a problem they have not described yet. Discovery turns the request into a decision the client can make, backed by evidence, before anyone writes code. Agents change who does which part of that work, but not the part that matters:

| Who | Good at | Rarely does on its own |
|---|---|---|
| **The agent** | drafts, lists, alternatives, counter-arguments, searching the code | knowing facts about the client's world; saying "I don't know"; saying no |
| **You** | choosing, checking sources, reproducing findings, writing down what was said | deciding for the client |
| **The client** | facts about their world, priorities, the decision | writing things down precisely enough to build |
| **Nobody yet** | | Many questions have no owner at first. Writing them down is part of the job. |

<div class="pg-widget" markdown>

!!! question "Before you start: which of the four is most often forgotten in product work with agents?"
    The agent, you, the client, or "nobody yet"?

    ??? success "Our answer"
        Most people underestimate **"nobody yet"**. In real projects, many decisions have no owner at first: who answers users' questions, who approves the wording, who pays for hosting next year. Writing them down as open questions is part of discovery. An agent never does this on its own: it fills the gap with a plausible answer.

</div>

---

## The Request {#the-request}

In this story, your team has taken over the **Mood Tracker**, which a small studio publishes as a free personal mood journal. The studio's product owner writes to you.

| | Who | In this story |
|---|---|---|
| **Ola** | product owner at the studio | the client: decides what the app should do |
| **Tomek** | support at the studio | answers users' emails and store reviews |
| **Users** | people who keep the journal | never in the room; you hear them through reviews and support |
| **You and your team** | | the developers who took over the Mood Tracker |
| **Copilot**, in agent mode | your coding agent; Mistral Vibe would play the same part | fast, tireless, confident; knows only what you give it |

<span id="request"></span>

```scene
Monday, 9:12: an email arrives
client Ola: Hi! Two reviews this month say "nice diary, but I can't see any trends". Our competitor has charts and AI insights. Could you add those? 🙏
you You: Thanks, Ola. Before we build anything, can we talk about what exactly needs to be decided? Tomorrow at 10?
agent Copilot: I can add `fl_chart` and a call to an AI API right now. Shall I start?
you You: Not yet. First we find out what Ola actually needs.
```

That last line is the whole of this guide in one sentence.

## The Map at a Glance {#map}

Three lanes: the **client**, **you** and the **agent**. On the left, the **evidence** your recommendation may rely on. Along the side, the **traceability** rail: every stage leaves a document that points back to its sources.

**Try it.** Press **Walk through** to follow Ola's request from the email to a decision, including the moment when no option fits. Use **Show** to add the feedback loops, the evidence flows or the paper trail. Click a stage or a piece of evidence. Use the arrow keys to step through the walkthrough.

<div class="sdlc" data-i18n='{"traced":"Highlighted: every stage this record can be traced back through, up to the request.","readKb":"Read about the evidence →"}'>
<div class="sdlc-toolbar">
<div class="sdlc-toolbar__group" role="group" aria-label="Walk through the map">
<button type="button" class="sdlc-btn" data-action="prev" aria-label="Previous step">◀</button>
<button type="button" class="sdlc-btn sdlc-btn--primary" data-action="play">▶ Walk through</button>
<button type="button" class="sdlc-btn" data-action="next" aria-label="Next step">▶</button>
<span class="sdlc-toolbar__status" aria-live="polite"></span>
</div>
<div class="sdlc-toolbar__group" role="group" aria-label="Layers">
<span class="sdlc-legend__hint">Show:</span>
<button type="button" class="sdlc-chip is-loop" data-layer="loops" aria-pressed="false">Feedback loops</button>
<button type="button" class="sdlc-chip is-knowledge" data-layer="knowledge" aria-pressed="false">Evidence flows</button>
<button type="button" class="sdlc-chip is-audit" data-layer="audit" aria-pressed="false">Paper trail</button>
</div>
</div>

<div class="sdlc-legend">
<span class="sdlc-legend__hint">Who:</span>
<button type="button" class="sdlc-chip is-client" data-actor="client" aria-pressed="false">Client</button>
<button type="button" class="sdlc-chip is-you" data-actor="you" aria-pressed="false">You and your team</button>
<button type="button" class="sdlc-chip is-agent" data-actor="agent" aria-pressed="false">Coding agent</button>
</div>

<div class="sdlc-map" role="group" aria-label="Product discovery map: ten stages from a client's request to a recommendation, with the evidence on the left" data-flows='{"loops":[{"from":"options","to":"meeting","label":"no option fits → ask","kind":"fail","layer":"base","lane":0.3,"dy":8},{"from":"meeting","to":"decision","label":"answers change the decision","kind":"loop","layer":"loops","lane":0.62,"dy":4,"wideOnly":true},{"from":"promise","to":"decision","label":"promise broken → rethink","kind":"loop","layer":"loops","lane":0.9,"dy":-6,"labelAt":"from"},{"from":"recommendation","to":"options","label":"client says no","kind":"loop","layer":"loops","lane":"near","labelAt":"from"}],"kb":[{"to":"assumptions","layer":"base"},{"from":"meeting","layer":"base"},{"to":"questions","layer":"knowledge"},{"to":"stories","layer":"knowledge"},{"to":"options","layer":"knowledge"},{"from":"recommendation","layer":"knowledge","label":"decided"},{"to":"request","layer":"knowledge","label":"next request"}]}'>
<div class="sdlc-lane is-client" style="grid-column:4" aria-hidden="true"></div>
<div class="sdlc-lane is-you" style="grid-column:5" aria-hidden="true"></div>
<div class="sdlc-lane is-agent" style="grid-column:6" aria-hidden="true"></div>
<div class="sdlc-lane-title is-knowledge" style="grid-column:2">Evidence</div>
<div class="sdlc-lane-title is-client" style="grid-column:4">Client</div>
<div class="sdlc-lane-title is-you" style="grid-column:5">You</div>
<div class="sdlc-lane-title is-agent" style="grid-column:6">Agent</div>
<div class="sdlc-rail" aria-hidden="true"><span>Traceability</span><i class="sdlc-rail__fill"></i></div>

<div class="sdlc-kb is-knowledge">
<a class="sdlc-kb__title" href="#assumptions">Evi&shy;dence</a>
<a class="sdlc-kb__doc" href="#request" data-doc="request" data-feeds="decision assumptions">Request</a>
<a class="sdlc-kb__doc" href="#meeting" data-doc="log" data-feeds="decision assumptions promise stories criteria recommendation">Client log</a>
<a class="sdlc-kb__doc" href="#promises" data-doc="product" data-feeds="promise stories options">Product card</a>
<a class="sdlc-kb__doc" href="#observations" data-doc="app" data-feeds="assumptions questions options">App &amp; code</a>
<a class="sdlc-kb__doc" href="#questions" data-doc="feedback" data-feeds="assumptions questions stories">User feed&shy;back</a>
<a class="sdlc-kb__doc" href="#options" data-doc="sources" data-feeds="options recommendation">Dated sources</a>
</div>

<a class="sdlc-stage is-client" href="#request" data-stage="request" data-order="1" data-actors="client" style="--row:2;--col:4"><span class="sdlc-stage__n">1</span><span class="sdlc-stage__t">Request</span><span class="sdlc-stage__s">the client's message</span><span class="sdlc-stage__rec">request.md</span></a>
<a class="sdlc-stage is-client-you" href="#decision" data-stage="decision" data-order="2" data-actors="client you" style="--row:3;--col:4 / 6"><span class="sdlc-stage__n">2</span><span class="sdlc-stage__t">Decision</span><span class="sdlc-stage__s">what must be decided, not built</span><span class="sdlc-stage__rec">decision.md</span></a>
<a class="sdlc-stage is-you-agent is-kb-reader" href="#assumptions" data-stage="assumptions" data-order="3" data-actors="you agent" style="--row:4;--col:5 / 7"><span class="sdlc-stage__n">3</span><span class="sdlc-stage__t">Facts and assumptions</span><span class="sdlc-stage__s">agent drafts · you check sources</span><span class="sdlc-stage__rec">assumptions.md</span></a>
<a class="sdlc-stage is-client-you" href="#promises" data-stage="promise" data-order="4" data-actors="client you" style="--row:5;--col:4 / 6"><span class="sdlc-stage__n">4</span><span class="sdlc-stage__t">What it promises</span><span class="sdlc-stage__s">purpose and claims, in four lines</span><span class="sdlc-stage__rec">product.md</span></a>
<a class="sdlc-stage is-you-agent" href="#questions" data-stage="questions" data-order="5" data-actors="you agent" style="--row:6;--col:5 / 7"><span class="sdlc-stage__n">5</span><span class="sdlc-stage__t">Questions and observations</span><span class="sdlc-stage__s">only what changes the answer</span><span class="sdlc-stage__rec">questions.md</span></a>
<a class="sdlc-stage is-client" href="#meeting" data-stage="meeting" data-order="6" data-actors="client" style="--row:7;--col:4"><span class="sdlc-stage__n">6</span><span class="sdlc-stage__t">Client meeting</span><span class="sdlc-stage__s">answers, dated</span><span class="sdlc-stage__rec">client log</span></a>
<a class="sdlc-stage is-you-agent is-kb-reader" href="#stories" data-stage="stories" data-order="7" data-actors="you agent" style="--row:8;--col:5 / 7"><span class="sdlc-stage__n">7</span><span class="sdlc-stage__t">User stories</span><span class="sdlc-stage__s">need first, a source for each</span><span class="sdlc-stage__rec">stories.md</span></a>
<a class="sdlc-stage is-client-you" href="#criteria" data-stage="criteria" data-order="8" data-actors="client you" style="--row:9;--col:4 / 6"><span class="sdlc-stage__n">8</span><span class="sdlc-stage__t">Criteria and priorities</span><span class="sdlc-stage__s">Given/When/Then · MoSCoW</span><span class="sdlc-stage__rec">AC + MoSCoW</span></a>
<a class="sdlc-stage is-you-agent" href="#options" data-stage="options" data-order="9" data-actors="you agent" style="--row:10;--col:5 / 7"><span class="sdlc-stage__n">9</span><span class="sdlc-stage__t">Options and estimates</span><span class="sdlc-stage__s">hard limits, ranges</span><span class="sdlc-stage__rec">options table</span></a>
<a class="sdlc-stage is-client-you" href="#recommendation" data-stage="recommendation" data-order="10" data-actors="client you" style="--row:11;--col:4 / 6"><span class="sdlc-stage__n">10</span><span class="sdlc-stage__t">Recommendation</span><span class="sdlc-stage__s">one page · the client decides</span><span class="sdlc-stage__rec">issue #7</span></a>
</div>

<div class="sdlc-panel" aria-live="polite"><p class="sdlc-panel__empty">Click a stage or a piece of evidence, or press <b>Walk through</b> to follow Ola's request.</p></div>

<div class="sdlc-layer-info">
<div data-layer-info="audit"><h4>Paper trail</h4><p>Every stage leaves a document that points back to its sources. Click a stage to see its record and trace it back along the rail to the request.</p></div>
<div data-layer-info="loops"><h4>Feedback loops</h4><dl><dt>No option fits</dt><dd>The client's hard limits rule out every option: go back and ask which limit can move.</dd><dt>Answers change the decision</dt><dd>A client's answer shows the decision was framed incorrectly: rewrite it.</dd><dt>Promise broken</dt><dd>A feature would make the product's promise untrue, or add a claim with legal weight: rethink the scope first.</dd><dt>Client says no</dt><dd>The recommendation is rejected: go back to the options with the reason.</dd></dl><p>Discovery is drawn top to bottom, but real projects loop. A loop here costs an email; the same loop after the code is written costs weeks.</p></div>
<div data-layer-info="knowledge"><h4>Evidence flows</h4><p>The evidence feeds the assumptions, the questions, the stories and the options. Every client meeting adds dated entries to the client log, and the decision is written down at the end, so the next request starts from it. Click a piece of evidence to see which stages read it.</p></div>
</div>

<div class="sdlc-details">
<div data-detail="request"><h4>1. Request</h4><dl><dt>Who</dt><dd>The client: Ola, the product owner</dd><dt>In</dt><dd>A problem in the client's own words, often already dressed as a solution</dd><dt>Out</dt><dd>The request and a first, dated client-log entry</dd><dt>Check</dt><dd>Is this the client's wording, not yours?</dd></dl></div>
<div data-detail="decision"><h4>2. Decision</h4><dl><dt>Who</dt><dd>You write it; the client confirms it</dd><dt>In</dt><dd>The request, the client log</dd><dt>Out</dt><dd>One sentence: who decides, between which options, by when, within which limits</dd><dt>Check</dt><dd>No feature or technology names; at least one option that needs little or no new software</dd></dl></div>
<div data-detail="assumptions"><h4>3. Facts and assumptions</h4><dl><dt>Who</dt><dd>The agent drafts; you check every source</dd><dt>In</dt><dd>The <b>evidence</b>: request, client log, user feedback, the app and its code</dd><dt>Out</dt><dd>An assumption log ranked by the damage each would do if wrong; a stakeholder table</dd><dt>Check</dt><dd>Every FACT has a source you have opened; synthetic users are never facts</dd></dl></div>
<div data-detail="promise"><h4>4. What the product promises</h4><dl><dt>Who</dt><dd>The client states it; you check what each new feature or text implies</dd><dt>In</dt><dd>The client log, the store text, the features under discussion</dd><dt>Out</dt><dd>The product's purpose and promises in four lines, quoted from the client</dd><dt>Check</dt><dd>Does a feature break a promise, or add a claim with legal weight? If so, stop and ask</dd></dl></div>
<div data-detail="questions"><h4>5. Questions and observations</h4><dl><dt>Who</dt><dd>The agent drafts and searches the code; you choose and reproduce the findings</dd><dt>In</dt><dd>The assumption log, the app, user feedback</dd><dt>Out</dt><dd>3–5 questions with "if A → X, if B → Y"; observations with evidence</dd><dt>Check</dt><dd>Would any answer change your recommendation? If not, drop the question</dd></dl></div>
<div data-detail="meeting"><h4>6. Client meeting</h4><dl><dt>Who</dt><dd>The client answers; you listen and write them down</dd><dt>In</dt><dd>Your 3–5 questions</dd><dt>Out</dt><dd>Dated client-log entries: facts, with a source</dd><dt>Check</dt><dd>Did you write down what the client said, not what you hoped?</dd></dl></div>
<div data-detail="stories"><h4>7. User stories</h4><dl><dt>Who</dt><dd>The agent drafts and critiques; you select and trace</dd><dt>In</dt><dd>The client log, the decision, the product card</dd><dt>Out</dt><dd>Stories with a source, and a separate list of ideas</dd><dt>Check</dt><dd>Every story points to a line that says what the story claims</dd></dl></div>
<div data-detail="criteria"><h4>8. Criteria and priorities</h4><dl><dt>Who</dt><dd>You write the criteria; the client ranks them</dd><dt>In</dt><dd>The stories</dd><dt>Out</dt><dd>Given/When/Then criteria with edge cases; Must, Should, Could, Won't; defined terms</dd><dt>Check</dt><dd>Each criterion can be shown to be true or false; the client, not you, set the priorities</dd></dl></div>
<div data-detail="options"><h4>9. Options and estimates</h4><dl><dt>Who</dt><dd>The agent drafts tables and argues against you; you check</dd><dt>In</dt><dd>Ranked stories, the client's hard limits, <b>dated sources</b></dd><dt>Out</dt><dd>An options table with hard limits and three-point estimates</dd><dt>Check</dt><dd>At least one option without new software; every number sourced or marked as an estimate</dd></dl></div>
<div data-detail="recommendation"><h4>10. Recommendation</h4><dl><dt>Who</dt><dd>You write one page; the client decides</dd><dt>In</dt><dd>Everything above</dd><dt>Out</dt><dd><code>docs/recommendation.md</code>, then <b>issue #7</b>, which enters the Agentic SDLC at stage 1</dd><dt>Check</dt><dd>Answer first; every reason points to evidence; a kill criterion</dd></dl></div>
<div data-detail="kb"><h4>Evidence</h4><dl><dt>What</dt><dd>Everything your recommendation may rely on, each item with a source and a date</dd><dt>Why</dt><dd>An agent writes fluent analysis whether or not it has evidence. These documents are the difference between a fact and a plausible guess.</dd><dt>Try</dt><dd>Click one piece of evidence to see which stages read it.</dd></dl></div>
</div>

<div class="sdlc-kb-details">
<div data-kb="request"><h4>Request: <code>docs/request.md</code></h4><dl><dt>Records</dt><dd>The client's message, in their words, and what they worry about</dd><dt>Read by</dt><dd>Decision, assumptions</dd></dl></div>
<div data-kb="log"><h4>Client log: <code>docs/client-log.md</code></h4><dl><dt>Records</dt><dd>Everything the client said, dated: answers, decisions, wording</dd><dt>Read by</dt><dd>Almost every stage. It is the <b>only</b> source of client facts</dd></dl></div>
<div data-kb="product"><h4>Product card: <code>docs/product.md</code></h4><dl><dt>Records</dt><dd>Who the product is for, its purpose and promises (quoted), constraints, scope</dd><dt>Read by</dt><dd>Promises, stories, options</dd></dl></div>
<div data-kb="app"><h4>The app and its code</h4><dl><dt>Records</dt><dd>What the app you took over really does, checked with invented sample data</dd><dt>Read by</dt><dd>Assumptions, questions, options</dd></dl></div>
<div data-kb="feedback"><h4>User feedback</h4><dl><dt>Records</dt><dd>Store reviews and support emails, summarised by support, without names</dd><dt>Read by</dt><dd>Assumptions, questions, stories</dd><dt>Rule</dt><dd>Personal data: anonymise it, and keep it out of AI tools</dd></dl></div>
<div data-kb="sources"><h4>Dated sources</h4><dl><dt>Records</dt><dd>Prices, rules, market facts, each with a link and a date</dd><dt>Read by</dt><dd>Options, recommendation</dd><dt>Rule</dt><dd>No source, no number: mark it [UNVERIFIED]</dd></dl></div>
</div>

<div class="sdlc-audits">
<div data-audit="request"><h4>Record: the request</h4><dl><dt>Record</dt><dd><code>docs/request.md</code> and the first client-log entry</dd><dt>Points back to</dt><dd>Ola's email</dd></dl></div>
<div data-audit="decision"><h4>Record: the decision</h4><dl><dt>Record</dt><dd><code>docs/decision.md</code>, confirmed by the client</dd><dt>Points back to</dt><dd>The request</dd></dl></div>
<div data-audit="assumptions"><h4>Record: the assumption log</h4><dl><dt>Record</dt><dd><code>docs/assumptions.md</code>: statement, type, source, impact</dd><dt>Points back to</dt><dd>Client-log lines, user feedback, <code>file:line</code> in the app</dd></dl></div>
<div data-audit="promise"><h4>Record: the product card</h4><dl><dt>Record</dt><dd>Four lines in <code>docs/product.md</code></dd><dt>Points back to</dt><dd>Client log, 2026-11-03, and the store text</dd></dl></div>
<div data-audit="questions"><h4>Record: questions and observations</h4><dl><dt>Record</dt><dd><code>docs/questions.md</code>; observations with evidence</dd><dt>Points back to</dt><dd>The assumptions they test</dd></dl></div>
<div data-audit="meeting"><h4>Record: the client log</h4><dl><dt>Record</dt><dd>Dated answers from the meeting</dd><dt>Points back to</dt><dd>The questions asked</dd></dl></div>
<div data-audit="stories"><h4>Record: the stories</h4><dl><dt>Record</dt><dd><code>docs/stories.md</code>, a source for each story</dd><dt>Points back to</dt><dd>Client-log lines, user feedback</dd></dl></div>
<div data-audit="criteria"><h4>Record: criteria and priorities</h4><dl><dt>Record</dt><dd>Criteria with IDs; the client's MoSCoW ranking, dated; defined terms</dd><dt>Points back to</dt><dd>The stories</dd></dl></div>
<div data-audit="options"><h4>Record: the options table</h4><dl><dt>Record</dt><dd>Options, hard limits, estimates, dated sources</dd><dt>Points back to</dt><dd>The decision, the ranked stories</dd></dl></div>
<div data-audit="recommendation"><h4>Record: the recommendation</h4><dl><dt>Record</dt><dd><code>docs/recommendation.md</code> and the client's decision; then issue #7</dd><dt>Points back to</dt><dd>Everything above, and on to GOAL-1 in the Agentic SDLC guide</dd></dl></div>
</div>

<ol class="sdlc-walk">
<li data-stage="request">Monday. Ola asks for charts and AI insights: two reviews say users cannot see any trends. You save the request as the first client-log entry.</li>
<li data-stage="decision">Before anyone mentions a chart, you write the <b>decision</b>: how users can notice patterns, in the app, elsewhere, or not yet. Ola confirms it.</li>
<li data-stage="kb">The agent reads the <b>evidence</b>: the request, the client log, the reviews and the code. It knows nothing else about this product.</li>
<li data-stage="assumptions">Its assumption log turns two reviews into <em>"FACT: most users want charts"</em>. You relabel it as an assumption, with a check.</li>
<li data-stage="promise">Its draft store text offers <em>"AI insights"</em>, which would send entries to a server. The product promises that entries stay on the phone: you stop and ask the client.</li>
<li data-stage="questions">Of twenty drafted questions, you keep three that would change the recommendation. You reproduce the agent's finding that nothing in <code>lib/</code> groups entries by week.</li>
<li data-stage="meeting">Tuesday. Ola keeps the on-device promise and wants 30 days in a chart; Tomek says users ask about the week. All of it goes into the client log, dated.</li>
<li data-stage="stories">Four of twelve drafted stories trace to the log; the rest go to <em>Ideas</em>.</li>
<li data-stage="criteria">Criteria include the week boundary and the empty week. Ola ranks both <b>this week</b> and <b>a 30-day chart</b> as Musts.</li>
<li data-stage="options" data-result="fail">With all four hard limits switched on, <b>no option survives</b> the board.</li>
<li data-stage="meeting">You ask which limit can move. Ola: <em>"This week first. The month can wait."</em> A new, dated entry.</li>
<li data-stage="options" data-result="pass">The weekly card survives: about <b>11 hours</b>, likely 6 to 16.</li>
<li data-stage="recommendation">One page, with a kill criterion. On Monday, the paper test passes, 5 of 5. Ola says yes: <b>issue #7</b>, and the Agentic SDLC guide takes over.</li>
</ol>
</div>

The map uses the same engine as the [Agentic SDLC map](../agentic-sdlc/README.md#the-pipeline-at-a-glance). Each stage links to the section below that explains it.

```sorter
title: Who should do this: the agent, you, the client, or nobody yet (write it as a question)?
intro: Each task comes from Ola's request. Sort it, then read why.
bin: agent | Agent | agent
bin: you | You | you
bin: client | Client | client
bin: nobody | Nobody yet | neutral
- agent | Draft twenty possible questions for Ola | Drafting is cheap and agents are good at breadth. Choosing is not cheap: that is the next task.
- you | Choose the three questions you will actually ask Ola | Client time is scarce. Only you know which answers would change your recommendation.
- client | Say whether "your entries stay on your phone" is a promise the product must keep | A fact about the client's product and its users. An agent can only guess it, and a guess here changes the whole recommendation.
- agent | Find where the app computes its summary, with file and line | A good agent task: search the code and report `file:line`. You still reproduce the finding before relying on it.
- client | Write the sentence that says what the app is for and what it promises | The product's purpose is the client's statement, with consequences for privacy labels and for which rules apply. You may draft options for the client to choose from.
- nobody | Answer users who ask what their weekly number means | Nobody owns this yet. Write it down as a question for Ola; do not let anyone, human or agent, fill the gap.
- you | Check that every user story points to a line in the client log | The agent can list sources, but checking that they exist and say what the story claims is your job.
- client | Rank the stories as Must, Should, Could or Won't | Priority is the client's decision. You can propose a ranking and explain the trade-offs.
```

## 1. The Decision Before the Solution {#decision}

<div class="stage-facts is-agent">
<span>Who</span><span><span class="sdlc-chip is-agent">Agent</span> drafts · <span class="sdlc-chip is-you">You</span> check · the <span class="sdlc-chip is-client">client</span> confirms</span>
<span>In</span><span>The request, <code>docs/client-log.md</code>, user feedback</span>
<span>Out</span><span><code>docs/decision.md</code>, <code>docs/assumptions.md</code>, a stakeholder table</span>
</div>

A client rarely needs "a feature". They need to **make a decision**. Name it before you propose anything, or the agent will name a solution for you, and every later document will be about that solution.

```scene
Monday, 11:00: asking Copilot for the decision
client Ola: Honestly, we just need charts and some AI insights.
you You: @Copilot write the decision Ola has to make. Use only the request and the client log.
agent Copilot: Decision: implement mood charts with `fl_chart` and AI-generated insights via a cloud language model API.
you You: That is a solution, with a package in it. Rewrite it as a decision: no technology names, and at least one option without new software.
agent Copilot: Ola must decide how users can notice patterns in their entries: in the app, with tools they already have, or not in this release.
client Ola: Yes. That is exactly what I need to decide. 👍
```

> *[Who] must decide whether to [option A], [option B] or [option C], so that [goal], within [key constraints].*

```text title="docs/decision.md (illustrative)"
Decision  The product owner must decide how users can notice patterns in
          their entries: in the app, with tools they already have, or not in
          this release, so that the main complaint in reviews is answered,
          before the next release, without breaking the promise that entries
          stay on the phone (to confirm: questions.md, question 1).
Options   keep as is (the history filter) | export to a spreadsheet |
          a weekly summary in the app | a 30-day chart in the app |
          AI-written insights
Sources   client log 2026-11-02 (Ola); support summary of reviews (Tomek)
```

No technology names, and at least one option that needs little or no new software. "Add charts" is a solution; it appears later, as one of the options.

```text title="Prompt (coding agent)"
Write the decision behind docs/request.md. Use only the request and
docs/client-log.md. Include at least one option that needs no new software.
Remove every feature or technology name the client did not choose. Label each
element FACT (with the log line), ASSUMPTION or UNKNOWN.
```

## 2. Facts, Assumptions and People {#assumptions}

Every recommendation rests on assumptions. Make them visible, so they can be checked before they become expensive.

- **Fact**: stated by the client, or shown in the code, the app or the data, **with a source**.
- **Assumption**: something you treat as true without confirmation. Useful only if it is specific enough to be wrong.
- **Unknown**: something you know you do not know. It becomes a question.

Rank assumptions by the **damage if they are wrong**, not by how likely they feel. Record where each came from: *validated*, *client said (date)*, *agent-generated* or *unknown*. An agent-generated statement is never a fact, however confident it sounds.

```scene
Monday, 11:20: one line in the assumption log
agent Copilot: FACT: most users want charts.
you You: Source?
agent Copilot: Two store reviews this month mention trends, and charts are a standard feature of mood apps.
you You: Two reviews are not "most users". It is an ASSUMPTION. Impact if wrong: high. Check: ask Tomek how many emails and reviews mention it, and what words people use.
```

```sorter
title: Fact, assumption or unknown?
intro: Each statement is about Ola's request.
bin: fact | Fact | tool
bin: assumption | Assumption | audit
bin: unknown | Unknown | neutral
- fact | Two store reviews this month ask for trends. | Source: the store console, as forwarded by Tomek, with dates. Still worth checking what exactly they asked for.
- assumption | Most users want charts. | Two reviews are not most users. High impact: if it is wrong, the feature solves nothing.
- unknown | Who answers users who ask what their weekly number means? | Nobody has said. Write it as a question for the client, not as an answer.
- assumption | Users would love AI insights: an AI persona, "Marta, 29", said so. | A synthetic user is a hypothesis, not a data point. It reflects the model's training data and your prompt. Never put it in the client log.
- fact | The app shows no view of a week today. | Evidence: a case-insensitive search for "week" in `lib/` finds only a sample note; the summary card shows the number of entries and their average (`lib/widgets/mood_summary.dart`).
- assumption | The competitor's AI insights are popular. | Copilot said it; nobody has opened the competitor's listing or reviews. Open them, or drop the claim.
```

!!! warning "Synthetic users are not users"
    An agent can role-play a user, a buyer or support staff in seconds. These **synthetic users** produce no new information: they reflect the model's training data and your prompt, and they tend to agree with you. Use them to prepare an interview guide or to find questions you missed. Never use them as evidence, and never write what they "said" into the client log.

### Stakeholders and data flows {#stakeholders}

Requirements come from people, and conflicts between people are often the real requirements. Include those who are affected but not paying.

| Stakeholder | Goal | Concern | Influence |
|---|---|---|---|
| Ola, product owner (client) | users keep using the app | a feature that breaks the privacy promise | decides |
| Users who keep the journal | see how their week went | their entries being read or sent elsewhere; feeling judged by a number | use it, or uninstall |
| People who share a phone with a user | none | a mood card visible to anyone who picks up the phone | none formally; affected anyway |
| Tomek, support | fewer "where are my trends?" emails | explaining what a number means | none formally; high in practice |
| The app stores | listings that match the app | claims, privacy labels | can reject a release |
| Your team (maintainers) | a change you can build, test and explain | "and a chart, and AI, while you're at it" | proposes options |

| Data | From | To | Purpose | Agreed? |
|---|---|---|---|---|
| Mood entries (score, note, time) | the phone | the summary card, on the phone | show how the week went | yes: on the phone only |
| The week's entries | the phone | a cloud AI service | write "insights" | **no**: breaks the promise |
| Whether anyone opens the card | the phone | ? | measure whether the feature works | to be decided (see the [Launch guide](../launch/README.md#measuring)) |

The second row is where most of the risk is. Sending entries to an AI service would be a new flow of personal data to another company, one the product promised never to create.

## 3. What the Product Promises {#promises}

<div class="stage-facts is-you">
<span>Who</span><span>The <span class="sdlc-chip is-client">client</span> states it · <span class="sdlc-chip is-you">You</span> check what each feature and text implies</span>
<span>In</span><span>The decision, the client log, the store text, the features under discussion</span>
<span>Out</span><span>The purpose and promises in four lines, in <code>docs/product.md</code>, quoted from the client</span>
</div>

Every product says what it is for, and every statement it makes is a **promise**: on the store page, during onboarding, in the README. Promises have consequences. "Your entries stay on your phone" must be true in the code, and the store's privacy labels must match it. Some promises also decide **which rules apply** to the whole product. Write them down before you write stories or estimate costs, because a single feature or sentence can change them.

```text title="docs/product.md: purpose and promises (illustrative)"
For whom      adults who want to keep a private record of how they feel
Situation     on their own phone, whenever they like
Action        record a mood score (1–10) and an optional note; see their entries
Promise       entries stay on the phone; the app does not interpret entries,
              diagnose anything or give advice
Quote         "A private mood journal. Your entries stay on your phone."
              (store text, confirmed by Ola, client log 2026-11-03)
```

Then, for every feature or text you are about to add, write the same four lines and compare. If the **action** or the **promise** changes, stop and ask the client.

!!! question "The Mood Tracker stays exactly the same: same code, same screens. Only the store text changes, from "a private mood journal" to "helps you manage anxiety and depression". Does anything change?"
    ??? success "Our answer"
        Possibly a lot. "Manage anxiety and depression" claims to treat or relieve an illness. In the EU, software that its maker intends for a medical purpose can be a **medical device**, with all the obligations that follow, and the app stores ask health apps for proof of their claims. Same code, different product. That is why only the client states the purpose, and why an agent must never write it.

What a sentence promises decides what follows:

| If the text promises… | then… |
|---|---|
| privacy: "stays on your phone", "we never share your data" | it must be true in the code, in the privacy policy and in the store's privacy labels |
| health benefits: diagnosing, treating, preventing or monitoring an illness | in the EU the app may be a medical device; the stores ask for evidence |
| suitability for children | children's data has stricter rules, and the stores have family policies |
| money: payments, investment advice, loans | payment and financial rules apply |
| "the best", "proven", "used by 10,000 people" | consumer law forbids misleading claims: you need evidence for each |

The [Launch guide](../launch/README.md#rules) explains what each of these sets in motion. Here, the job is to spot the promise before anyone builds the feature or publishes the text.

```sorter
title: Within the promise, a new promise, or a claim that needs advice?
intro: Sentences an agent drafted for the store page and onboarding. A teaching drill, not legal advice.
bin: ok | Within the promise | tool
bin: ask | New promise: ask the client | audit
bin: stop | Claim with legal weight: stop | you
- ok | Record how you feel in ten seconds. | It describes what the app does, and nothing more.
- ok | See how your week went at a glance. | Within the promise, once the feature exists. Not before: describing a feature that is not there is misleading.
- ask | Your entries are safely backed up in the cloud. | A new promise that contradicts the current one, with a different privacy label. The client decides, and the code must match.
- ask | Share your week with friends in one tap. | Entries would leave the phone, for other people to see: a new promise and a new flow of personal data.
- stop | Guaranteed: nobody can ever read your entries. | An absolute claim nobody can prove. Consumer law forbids misleading claims, and one leak would make it false.
- stop | Trusted by thousands of users. | A claim of fact that you must be able to prove. Stop until someone shows where the number comes from.
- stop | Perfect for kids aged 10 and up. | A new audience with stricter rules for their data, and store policies for apps aimed at children. Stop until the client decides, with advice.
```

!!! danger "Agents write claims without being asked"
    Ask an agent for a store description, a README or onboarding text, and it will often add extra claims: "AI-powered insights", "bank-level security", "loved by thousands". Each one is a promise. Put a rule in your project's `AGENTS.md`: *"Flag any change, in code or in text, that could make the purpose and promises in `docs/product.md` untrue, before writing it."*

## 4. Questions and Observations {#questions}

<div class="stage-facts is-agent">
<span>Who</span><span><span class="sdlc-chip is-agent">Agent</span> drafts and searches · <span class="sdlc-chip is-you">You</span> choose and reproduce the findings</span>
<span>In</span><span>The assumption log, the code, the app running with sample data, user feedback</span>
<span>Out</span><span><code>docs/questions.md</code> (3–5 ranked questions), observations with evidence</span>
</div>

### Questions that change the recommendation

Client time is scarce. Ask only questions whose answers change what you will propose. For each one, write down what you would do for each possible answer. If no answer would change anything, do not ask it.

```text title="docs/questions.md (illustrative)"
1. Is "entries stay on your phone" a promise the product must keep?
   Why: rules out any option that sends entries off the phone.
   If yes  → no cloud AI; whatever we add runs on the phone.
   If no   → AI insights stay on the table, after a privacy review, a new
             store text and new privacy labels.

2. Do users need this week, or the last 30 days?
   Why: decides between a summary card and a chart with a new package.
   If this week → a card computed on the phone; no new packages.
   If 30 days   → a chart, a new package, probably another sprint.

3. Who answers users who ask what their weekly number means?
   Why: nobody owns it yet; a number nobody can explain creates support work.
   If a named person → a help text written with them, and their contact.
   If nobody         → show the plain numbers only, and tell the client it is a risk.
```

A good question is **open, neutral and specific**. It does not suggest the answer ("Would a nice chart help your users?") and it asks about the client's world, not about technology they may not know.

```sorter
title: Keep, rewrite or drop?
intro: Questions for Ola about the request.
bin: keep | Keep | tool
bin: rewrite | Rewrite | audit
bin: drop | Drop | neutral
- keep | Is "entries stay on your phone" a promise we must keep? | Each answer leads to a different set of options, and one of them changes the privacy labels.
- drop | What colour should the chart be? | No answer changes the recommendation. Decide it later, in design, or let the app's theme decide.
- rewrite | Would a nice chart help your users? | Leading: it suggests the solution and invites "yes". Ask instead: "What exactly do users say when they ask for trends? Can you forward three messages?"
- keep | How many reviews and emails mention trends, and what words do people use? | It turns "users want charts" into a number and a quote, and the words show the real need.
- drop | Should we use `fl_chart` or another chart library? | A technical question for your team, not for the client. It does not change their decision.
```

!!! note "Summarising feedback with an agent"
    An agent can group a hundred reviews into themes in minutes. Insist that **every theme cites a quote**, and check that each quote exists and says what the theme claims. Emails and reviews can contain names and personal details: anonymise them before an AI tool sees them.

### The client meeting {#meeting}

You have three questions, each with "if A → X, if B → Y". The meeting is where assumptions turn into facts, or into new questions.

```scene
Tuesday, 10:00: the meeting at the studio
you You: Is "entries stay on your phone" a promise we must keep?
client Ola: Absolutely. It's why people choose us. Our privacy page says it in bold.
you You: Do users need this week, or the last 30 days?
client Ola: The reviews say "trends", so… a month at least, in a chart?
other Tomek: Actually, most emails say "I can't see how my week went". Hardly anyone mentions a month.
you You: Who answers users who ask what their number means?
client Ola: Good question… nobody, yet. I'll think about it.
you You: Noted, with today's date. I'll send you the notes to check.
```

Write down what the client **said**, not what you hoped, with the date and who said it. Then send the notes to the client to check. Those lines are now the only source of client facts:

```text title="docs/client-log.md (excerpt, illustrative)"
2026-11-03  Meeting with Ola (product owner) and Tomek (support)
- "Entries stay on your phone" is a promise the product keeps. (Ola)
- Wanted: "a month at least, in a chart". (Ola)
- Most support emails: "I can't see how my week went"; few mention a month. (Tomek)
- Who explains the weekly number to users: not decided. (Ola)
```

Notice the second and third lines: they disagree. Disagreements between stakeholders are requirements too. This one will matter on the [options board](#options).

### Observations from the app {#observations}

The app you took over is full of surprises. Report what it **does**, prove it, and say why it matters to this client. Keep three things separate:

- **Observation**: what the app or the code does, with evidence (`file:line`, or steps anyone can repeat with sample data).
- **Interpretation**: what it might mean. Label the uncertain parts.
- **Implication**: why the client should care.

Do not start from "find the bug". The word *bug* is only right when the expected behaviour was agreed and the app contradicts it. An agent is good at searching the code; you reproduce what it finds before putting it in your report.

```sorter
title: Observation, interpretation or implication?
bin: obs | Observation | agent
bin: int | Interpretation | audit
bin: imp | Implication | client
- obs | A case-insensitive search for "week" in `lib/` finds only one sample note ("Weekend hike with friends."); no code groups entries by week. | What the code contains, with a search anyone can repeat.
- int | The previous team did not think statistics mattered. | A guess about people, and an unfair one. Nothing in the code tells you why the feature is missing.
- imp | Today a user can only see how a week went by filtering and scrolling the history. | Why the observation matters to this client. Check it in the running app before you write it down.
- obs | The summary card shows the number of entries and their average score for the entries currently shown (`lib/widgets/mood_summary.dart`). | Reproducible: read the widget, then change the filter and watch the card change.
- int | The summary is probably meant to be weekly. | Plausible, but nothing supports it. Until somebody who knows says so, it is an interpretation.
```

<quiz>
The agent reports: "Bug: the app has no weekly view, which violates good practice." What is wrong with this observation?

- [ ] Nothing is wrong with it: a missing weekly view counts as a bug in any mood app
- [ ] It should have given the file and line number where the weekly view is missing
- [ ] It is too short to be useful in a report that the client will read and act on
- [x] It calls a missing feature a bug, though nobody agreed the app needs one

Nobody agreed that the app must have a weekly view; "good practice" is not a requirement, and there is no line number for something that does not exist (the evidence is the search itself). Rewrite it: *Observation*: no code groups entries by week (evidence: the search). *Implication*: users cannot see how their week went. Whether that is a problem is the client's call.
</quiz>

## 5. User Stories: From Need to Story {#stories}

<div class="stage-facts is-agent">
<span>Who</span><span><span class="sdlc-chip is-agent">Agent</span> drafts and critiques · <span class="sdlc-chip is-you">You</span> cut and trace · the <span class="sdlc-chip is-client">client</span> approves</span>
<span>In</span><span>The client log, the decision, the product card, the stakeholder table</span>
<span>Out</span><span><code>docs/stories.md</code>: stories with a source, and a separate list of ideas</span>
</div>

A **user story** is a need the client agreed to, written from the point of view of the person who has it:

> **As a** *[who]*, **I want** *[what]*, **so that** *[why]*.

Three rules matter more than the format:

1. **Need before solution.** "Users see how their week went" is a need. "A bar chart under the app bar" is an idea about how to meet it. Ideas stay ideas until the client approves them.
2. **Every story has a source**: a line in the client log, a stakeholder, an observation or a piece of user feedback. No source, no story: it goes on the *Ideas* list.
3. **Small.** A story you cannot finish and check in a few days is several stories ([section 7](#splitting)).

```scene
Wednesday, 9:30: stories from the client log
you You: @Copilot write user stories from `docs/client-log.md` only. Cite the log line for each one.
agent Copilot: Here are 12 user stories for charts and AI insights, grouped by user.
you You: How many of them cite a line that says what the story claims?
agent Copilot: Four. For the other eight I used features that mood apps usually have.
you You: Then those eight go on the Ideas list. We bring them to Ola as questions, not as a plan.
```

!!! question "What is wrong with this agent-written story? Find as many problems as you can."
    ```text
    As a user I want fl_chart mood graphs with AI insights
    so the app is engaging and the best mood app there is.
    ```

    ??? success "Our answer: six problems"
        1. **It names a solution** (a package, graphs, AI) instead of a need. The need is "I see how my week went".
        2. **It adds a package nobody agreed to.** Every package is a product decision: it must be recorded, checked and maintained.
        3. **"Engaging" cannot be tested.** Engaging for whom, measured how?
        4. **It mixes two needs**: seeing a pattern, and getting advice. They have different risks and different priorities.
        5. **"The best mood app there is" is a claim** nobody can test, and a promise the product cannot keep (see [section 3](#promises)).
        6. **It has no source.** Which line of the client log does it come from?

        Being written from the user's point of view is right, and being short is fine. The problems are in what it says.

        **A better version: three stories and some ideas**

        ```text
        S1  As a person who keeps the journal, I want to see how my current
            week went, day by day, so that I notice patterns without
            scrolling the history.
            Source: client log 2026-11-03 (Tomek: "I can't see how my week went")

        S2  As a person who keeps the journal, I want my entries to stay on my
            phone, so that nobody else can read them.
            Source: client log 2026-11-03 (Ola); store text

        S3  As a person who keeps the journal, I want to see the last 30 days
            in a chart, so that I notice longer patterns.
            Source: client log 2026-11-03 (Ola: "a month at least, in a chart")

        Ideas (not approved): AI-written weekly notes; a reminder on Sunday
        evening; drawing the chart with a particular package.
        ```

### The story is the agent's input

A good story with its criteria **is** the input for the Agentic SDLC: it becomes the goal in [stage 2](../agentic-sdlc/README.md#stage-analysis) and `ACCEPTANCE.md` in [stage 3](../agentic-sdlc/README.md#stage-requirements), and the agent plans from it. The less the agent has to guess, the better the plan. Agents are also good critics of stories, if you ask them to be:

```text title="Prompts (coding agent)"
Write user stories only from docs/client-log.md. Cite the log line for each.
Put anything without a source under "Ideas (not approved)".

Act as a strict reviewer of docs/stories.md. For each story: does it name a
solution instead of a need? Is it testable? Is it two stories in one? Is the
source real, and does it say what the story claims? Do not rewrite the
stories; list the problems.
```

!!! question "You give the agent the client log and ask for user stories. It returns twelve. The client log has four statements. What do you expect the other eight to be?"
    ??? success "Our answer"
        Mostly plausible stories nobody asked for: features that "apps like this usually have", reasonable expectations, nice-to-haves. Some may be good ideas. None is a requirement until the client agrees. The citation rule finds them: a story whose source line does not say what the story claims goes to the Ideas list.

## 6. Criteria and Priorities {#criteria}

<div class="stage-facts is-agent">
<span>Who</span><span><span class="sdlc-chip is-agent">Agent</span> drafts criteria and edge cases · <span class="sdlc-chip is-you">You</span> sharpen them · the <span class="sdlc-chip is-client">client</span> ranks them and defines terms</span>
<span>In</span><span><code>docs/stories.md</code></span>
<span>Out</span><span>Stories with Given/When/Then criteria and a priority</span>
</div>

### Given, When, Then

A story becomes testable when it has **acceptance criteria**: concrete situations with an observable result.

> **Given** *[the context]*, **when** *[an action or event]*, **then** *[an observable result]*.

Story S1, with its two riskiest criteria:

```text title="S1: acceptance criteria (excerpt)"
Given an entry made on Sunday at 23:59 and another on the next Monday at 00:00,
When the user opens the app on that Monday,
Then the "This week" card counts only the Monday entry.

Given no entries this week,
When the user opens the app,
Then the card says "No entries this week yet." instead of seven dashes.
```

These are criteria 4 and 5 of GOAL-1 in the [Agentic SDLC guide](../agentic-sdlc/README.md#stage-requirements), where `ACCEPTANCE.md` expresses the same things as numbered sentences. The story's criteria *are* the specification the agent will plan from. Agents are good at proposing edge cases; you decide which ones matter to this client. On a phone, check at least these:

- **Time:** a time-zone change while travelling, a change to or from summer time, a phone set to a locale whose weeks start on Sunday.
- **Space:** a small screen, the largest text size, landscape orientation.
- **Data:** no entries, many entries on one day, a very long note.
- **Interruptions:** no network, the app sent to the background halfway through.

Quality requirements are criteria too, as long as you can check them: *"With no network, the card still shows this week's entries"*, *"At the largest text size, every row of the card is readable without scrolling sideways"*, *"The card appears within half a second of opening the app, with a year of entries"*.

### A light INVEST check

| Letter | The story is… | Quick check |
|---|---|---|
| **I**ndependent | buildable without waiting for another story | Can it ship alone? |
| **N**egotiable | a need, not a contract for one solution | Does it name a package, a button, a vendor? |
| **V**aluable | worth something to a person | Who notices if it is missing? |
| **E**stimable | clear enough to estimate | Could you give a three-point estimate? |
| **S**mall | done and checked in a few days | Would you split it if you had to? |
| **T**estable | verifiable by a test or a run | Is there at least one Given/When/Then criterion? |

<quiz>
"As a user, I want the app to be private." Which INVEST letters does it fail most clearly?

- [x] Small and Testable: "private" hides many needs, none of them checkable
- [ ] Independent and Valuable: privacy depends on other stories being done
- [ ] Negotiable and Estimable: the story prescribes one particular solution
- [ ] Valuable and Small: few users care about privacy in a mood journal

"Private" hides a whole project: private from whom, about which data, checked how? That also makes it hard to estimate, but Small and Testable are where it fails first. Split it by data and by duty (entries stay on the phone; the summary is not visible on the lock screen; nothing personal in crash reports), then write criteria for each.
</quiz>

### Priorities: Must, Should, Could, Won't

**MoSCoW** priorities are the client's call; you propose a ranking and explain the trade-offs. *Won't (this time)* is a useful answer: it records that something was considered and left out on purpose.

```scene
Wednesday, 14:00: a quick call about priorities
you You: Ola, if we can finish only one thing this sprint: this week, day by day, or the 30-day chart?
client Ola: Both. The reviews asked for trends, so I can't drop the month.
other Tomek: The emails I answer are about the week, though.
you You: Then both are Musts for now. Tomorrow we'll see what fits in the sprint.
```

Ola's ranking on Wednesday (illustrative). It changes on Friday, when the [options board](#options) shows that not every Must fits:

| Priority | Stories | Why |
|---|---|---|
| **Must** | this week, day by day, with the week's average and count (S1); entries stay on the phone (S2); a 30-day chart (S3) | the main complaint; the product's promise; Ola's request |
| **Should** | tap a day to filter the history to that day (S4) | useful, cheap once S1 exists; Ola, client log 2026-11-04 |
| **Could** | help text that explains what the numbers mean (S5) | answers question 3 in `questions.md`, if nobody else does; Ola, client log 2026-11-04 |
| **Won't (this time)** | AI-written insights | breaks the on-device promise |

---

## 7. The First Slice and Shared Words {#first-slice}

<div class="stage-facts is-you">
<span>Who</span><span><span class="sdlc-chip is-you">You</span> propose · the <span class="sdlc-chip is-client">client</span> agrees the slice and owns the meaning of words</span>
<span>In</span><span>The ranked stories with criteria</span>
<span>Out</span><span>Small stories, a story map with the first slice, a glossary of terms</span>
</div>

### Splitting stories {#splitting}

When a story is too big, split it so that **each part still delivers value** on its own. Agents propose splits well; check that each slice is something a person would notice.

- **By rule or edge case**: a week with entries, then the empty week.
- **By data**: each day's average, then the week's average and count.
- **By user**: the person keeping the journal, then a person sharing the phone (hide the card).
- **Simple case first**: today only, then the whole week.

Splitting by technical layer ("the model", "the widget", "the tests") is not a split: none of the slices is useful on its own.

### A story map and the first slice {#story-map}

When there are more than a handful of stories, lay them out as a **story map**, using Jeff Patton's method: the user's steps from left to right, and under each step its stories, the most important at the top. Then draw a line across. Everything above the line is the **first slice**: the smallest set that lets a person go through the whole journey once. That is your first release, sometimes called the minimum viable product.

The map as it looks after Friday's decision in [section 8](#options), when the 30-day chart moves to *Won't (this time)* and heads the next release:

| | Write an entry | See the week | Look back | Keep entries safe |
|---|---|---|---|---|
| **First slice** | score and note *(exists)* | "This week" card, day by day, with the week's average and count (S1) | history filter *(exists)* | entries stay on the phone (S2) |
| **Next** | | a 30-day chart (S3) | tap a day to filter the history (S4) | export to a file *(idea)* |
| **Later** | a reminder on Sunday *(idea)* | other weeks | | backup to a server (see the [Launch guide](../launch/README.md)) |

A slice is thin across the whole journey, not finished in one corner: a beautiful 30-day chart with no way to see this week is not a first slice.

### One word, one meaning {#terms}

Many arguments are not about data but about words. A term is defined when two people, given the same case, would classify it the same way. The client owns the meaning; you find the cases that need deciding.

| Term | Proposed definition | Edge cases and the rule | Owner |
|---|---|---|---|
| **Week** | Monday 00:00 to Sunday 23:59:59, in the phone's local time | an entry at Sunday 23:59 counts; one at Monday 00:00 starts the next week; a phone whose locale starts weeks on Sunday still uses Monday | Ola: *to confirm* |
| **Day's mood** | the average score of that day's entries, to one decimal place | no entries: "–"; one entry: its score | your team proposes; Ola confirms |
| **Entry** | one saved record: a score from 1 to 10, an optional note, a time | an edited entry keeps its original time | your team proposes; Ola confirms |

!!! question "A user writes to support: "I logged my mood on Sunday night and it isn't in this week!" It is now Monday, 00:20. Is that a bug?"
    ??? success "Our answer"
        Only if nobody defined the term. With the definition above, the Sunday entry belongs to last week, and support can explain it in one sentence. Without it, support, your team and the agent will each mean something different by "week", and the bug report will be argued for days. In the Agentic SDLC guide this definition becomes a decision record, ADR-0004, *weeks start on Monday*. Definitions are cheap before release and expensive after.

## 8. Options, Estimates and the Recommendation {#options}

<div class="stage-facts is-agent">
<span>Who</span><span><span class="sdlc-chip is-agent">Agent</span> drafts tables and argues against you · <span class="sdlc-chip is-you">You</span> check and own the advice · the <span class="sdlc-chip is-client">client</span> decides</span>
<span>In</span><span>The decision, the product card, the ranked stories, the answers to your questions</span>
<span>Out</span><span>An options table, estimates, <code>docs/recommendation.md</code>; then issue #7</span>
</div>

### Options, including the ones without new software

The cheapest feature is rarely the cheapest option. Always compare at least:

- **keep as is, or simplify**;
- **change the way of working**, with little or no software change;
- **use an existing product or tool**;
- **change the app**.

Compare them by **total cost**: the one-off work, the running cost, and the **client's own time and duties** for as long as the product lives. A feature that needs a cloud service costs money every month and requires a privacy review before it ships.

!!! question "The need: users notice patterns in their entries. Before you look at the board, which option do you expect to win?"
    ??? success "Our answer"
        It depends on the client's **hard limits**, not on your preference. Each limit rules out at least one option. Switch them on below, one at a time, and watch what is left.

```optboard
need: Need: users notice patterns in their entries without scrolling the history. (Team hours are illustrative.)
limit: ondevice | Entries never leave the phone
limit: inapp | Users see the pattern inside the app
limit: month | At least the last 30 days
budget: budget | 12 | At most 12 team hours this sprint
option: A. Keep as is | Nothing changes in the code. Help text shows how to filter the history by score. | 0 1 2 | answering "where are my trends?" emails | the main complaint stays unanswered
breaks: inapp | Filtering and scrolling is not seeing a pattern.
option: B. Export to a spreadsheet | A button exports entries as a CSV file; users make their own chart in a spreadsheet. | 3 6 12 | explaining spreadsheets to users | a new package for sharing files; users send their file anywhere
breaks: inapp | The pattern is seen in another app, not in the Mood Tracker.
option: C. "This week" card in the app | One row per day, Monday to Sunday, computed on the phone. | 6 10 20 | none beyond normal upkeep | a week may be too short for some users
breaks: month | It shows the current week only.
option: D. 30-day chart in the app | A chart of the last 30 days on the home screen, drawn with a new chart package and computed on the phone. | 12 20 40 | approving and maintaining a new package | more than one sprint of work; users may misread a chart
option: E. AI-written insights | The week's entries go to a cloud AI API, which writes a short summary. | 16 30 60 | paying for the API every month; a privacy review; new store text | entries leave the phone; the model may write health claims
breaks: ondevice | Entries are sent to another company's servers.
```

Three things to notice. First, the board did not choose: the client's limits did. Second, when no option survives, the useful answer is to say **which limit would have to move**, not to pick the least bad option quietly. Third, every number on the board is an estimate, so the next question is how good the estimates are.

```scene
Thursday: no option fits
you You: Ola, with your four limits nothing fits: on the phone, in the app, 30 days, and this sprint. The weekly card fits this sprint but shows one week; the 30-day chart needs about two sprints. Which limit can move?
client Ola: Let me look at Tomek's emails again.
client Ola: (Friday) This week first. The month can wait for the next release.
you You: @Copilot argue for the option we are about to reject, as well as you can.
agent Copilot: The CSV export lets users answer any question about their data, not just this week's, and it keeps entries under their control.
you You: Fair point. We keep the weekly card, and put the export on the Ideas list for the next release.
```

Friday's answer is a new, dated line in the client log, and it changes the ranking: the 30-day chart (S3) moves from Must to *Won't (this time)*, and heads the list for the next release.

### Estimates: a range, not a number

A **three-point estimate** asks for an optimistic (O), a most likely (M) and a pessimistic (P) value, and combines them: **E = (O + 4M + P) / 6**, with a spread of about **(P − O) / 6**. The result is likely to fall within **E ± 2 spreads**. Give the client that range, not the single number. Change the values below and watch the expected value follow the pessimistic tail.

```estimate
task: Option C, the "This week" card, in team hours: build, tests, review, documentation
o: 6
m: 10
p: 20
```

Notice that the likely range, about 6 to 16 hours, crosses the 12-hour budget. Option C survived the board on its expected value, not with certainty. Say so in the recommendation, together with what you will cut if the work runs over.

Agents speed up writing code. They do not speed up asking the client, checking the agent's work, reviewing code or testing on real phones, and they add some new work of their own. Our advice: with agents, make your ranges **wider, not narrower**. An agent can draft O, M and P for each task; treat them as hypotheses. Compare them later with the time you actually spent: that is how estimates get better.

!!! note "Test the riskiest usability assumption before you build"
    The kill criterion below relies on a quick usability test: a paper mock-up of the card, shown to five users. The [Idea Validation guide](../idea-validation/README.md#prototype-test) shows how to run one in a day. It tells you whether people can read the card, not whether one week is enough for them: that is checked after release, in Tomek's support emails, as the opening of the [Launch guide](../launch/README.md#map) reports.

### The one-page recommendation {#recommendation}

The client should be able to decide after reading one page:

1. **Recommendation**: one sentence stating what you recommend.
2. **Why**: three to five reasons, each pointing to this client's evidence.
3. **Scope**: what is included and what is explicitly left out.
4. **Cost and responsibilities**: one-off, running, and what stays with the client.
5. **Risks**: the top three, and how each is handled.
6. **What would change this**: the assumptions it depends on, and the result that would make you stop (the **kill criterion**).
7. **Next step**: one concrete action, and who takes it.

```text title="docs/recommendation.md (excerpt, illustrative)"
Recommendation  Add a "This week" card above the history (option C): one row
                per day, Monday to Sunday, computed on the phone.
Why             Most support emails say users cannot see how their week went
                (client log 2026-11-03, Tomek); entries must stay on the phone
                (same entry, Ola); C fits the sprint (E ≈ 11 h, range about 6–16 h).
Scope           This week only (Ola, client log 2026-11-06). Out: charts,
                other weeks, AI text, notifications.
Risk            The range crosses the 12-hour budget: if the work runs over, the
                week's average and count move to the next sprint (Ola, client
                log 2026-11-06).
What would      If users need 30 days, a chart and a new package (a new decision).
change this     If the on-device promise is dropped, AI insights come back, with
                a privacy review first.
Kill criterion  If fewer than 4 of 5 users, shown a paper mock-up of the home
                screen, can say how their week went within 10 seconds, stop
                and keep the history filter.
Next step       Monday 2026-11-09: the paper test with five users. If it passes,
                Ola approves and the team opens issue #7.
```

An agent drafts this page well. Make it work for you, not just with you:

```text title="Prompts (coding agent)"
Argue for the option I rejected, as convincingly as you can. Use only
evidence from docs/ and the client log.

List the facts that would change this recommendation, and for each, the
cheapest way to find out. Label every number as SOURCED (with source and
date) or ESTIMATE (with its basis). Mark anything else [UNVERIFIED].
```

The first prompt protects you from an agent that agrees with whatever you seem to prefer. The second keeps invented numbers, such as prices, market sizes and statistics, out of a document your client will act on.

Once the client decides, the recommendation becomes **issue #7**, and the weekly summary enters the [Agentic SDLC at stage 1](../agentic-sdlc/README.md#stage-idea). That guide starts again from a user's sketch and replays stages 1 to 3 (idea, goal, criteria), so you can see each stage on its own. In your project, the documents from this guide are the input to stage 2 of that guide.

<quiz>
The agent's options table says: "Market research shows 72% of journaling app users prefer charts." There is no source. What do you do?

- [ ] Keep it: it supports the option the client wants anyway, so it does no harm
- [x] Remove it, or mark it [UNVERIFIED] until you find a source you can open
- [ ] Round it down to "about 70%", so that it sounds less precise and safer
- [ ] Ask the agent which study it comes from, and cite the study it names

A number without a source you have opened is not evidence; in a document the client acts on, it is a liability. Agreeing with what the client wants is exactly what makes an invented number dangerous. A rounded invented number is still invented, and agents can invent the study as well.
</quiz>

---

## What Your Team Delivers {#deliverables}

Sprint 1 is the **discovery sprint**. Its review looks at these documents, together with those from the [Idea Validation guide](../idea-validation/README.md#deliverables), and at the first slice your team will build in sprint 2. Keep them in your repository under `docs/`, and summarise them in the one-page [project proposal](../../templates/project-proposal/PROPOSAL_TEMPLATE.md) that your team presents at the review. Each one is short; the sources are what make them valuable.

<div class="pg-widget" markdown>

- [ ] `request.md` and `client-log.md`: the client's words, dated, and checked by the client
- [ ] `decision.md` and `assumptions.md`: the decision in one sentence; facts with sources; assumptions ranked by the damage if they are wrong
- [ ] `product.md`: what the product is for and what it promises, in four lines, quoted from the client
- [ ] `stories.md`: user stories with sources, Given/When/Then criteria for the top ones, the client's priorities, and a story map with the first slice marked
- [ ] An options table with three-point estimates, and `recommendation.md` on one page, with a kill criterion

</div>

At every later sprint review, show what changed in the client log since the last one, and compare your estimates with the time you actually spent.

---

## Quick Quiz

<quiz>
A gym owner writes: "We need an app with our class timetable." Which of these is the decision behind the request?

- [ ] Which Flutter packages to use for the timetable and notifications
- [x] How members find the timetable and changes: app, web page or desk
- [ ] Whether the timetable screen shows a list or a weekly grid
- [ ] Which website tool to use to put the timetable online

A decision names what the client must choose and keeps the options open, including one without new software. The others are decisions about technology or layout: they assume an option was already chosen, and they are your team's to make.
</quiz>

<quiz>
The store text is about to change from "Your entries stay on your phone" to "Your entries are safely backed up". Backup ships in the same update. What has to happen first?

- [ ] The team updates the text, since it describes a feature users asked for
- [ ] The designer makes new screenshots that show the backup screen
- [x] The client confirms the new promise; labels and inventory follow
- [ ] Support adds a line to the release notes about the change

Every sentence on the store page is a promise. A new promise is the client's decision, and it changes the privacy labels, the data inventory and possibly which rules apply. The [Launch guide](../launch/#rules) follows exactly this change.
</quiz>

<quiz>
In a corridor, Ola mentions that the store text "can't say anything about AI, ever". What do you do with it?

- [ ] Remember it, and bring it up if a feature ever touches AI
- [x] Write it in the client log with the date, and ask Ola to confirm it
- [ ] Add it to `AGENTS.md` as a rule, since it is clearly a constraint
- [ ] Ignore it until it comes up in a proper meeting with an agenda

The client log is the only source of client facts, and it only works if what was said gets into it, dated, and confirmed. Once confirmed, it can become a rule for the agent too; before that, it is your memory of a corridor chat.
</quiz>

<quiz>
For a reminder feature, your team estimates O = 2, M = 4 and P = 12 hours. What do you tell the client?

- [ ] 4 hours, because that is the most likely value
- [ ] 2 hours, if the team works well and nothing goes wrong
- [ ] 12 hours, to be safe, since estimates are always too low
- [x] About 5 hours, likely somewhere between 2 and 8 hours

E = (2 + 4 × 4 + 12) / 6 = 5, the spread is (12 − 2) / 6 ≈ 1.7, and E ± 2 spreads gives about 2 to 8. The long pessimistic tail pulls the expected value above the most likely one: that is information the client needs.
</quiz>

<quiz>
A gym wants an app to book classes. Which of these is a good first slice?

- [ ] The booking database and its API, fully tested, with screens next sprint
- [ ] A polished timetable with animations, but no way to book a class yet
- [x] Today's classes in a plain list, a Book button and a confirmation
- [ ] Booking, payments and reminders, all released together at the end

A slice goes through the whole journey for a person, however simply: see a class, book it, know it is booked. A finished layer, a polished corner or a big-bang release gives nobody anything to use or to react to.
</quiz>

---

## Sources

- Jeff Patton, *User Story Mapping* (2014).
- Bill Wake, *INVEST in Good Stories, and SMART Tasks* (2003).
- Dan North, *Introducing BDD* (2006), the origin of Given/When/Then.
- Maria Rosala and Kate Moran, *Synthetic Users: If, When, and How to Use AI-Generated "Research"*, Nielsen Norman Group (2024): [nngroup.com](https://www.nngroup.com/articles/synthetic-users/)
