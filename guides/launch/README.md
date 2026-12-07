# Launch to the Market: From Merge to Users

<!-- glossary-skip: record, provider -->

<div class="lab-meta" markdown>
<div class="lab-meta__row"><span class="lab-meta__label">Course</span> Multiplatform Mobile Software Engineering in Practice</div>
<div class="lab-meta__row"><span class="lab-meta__label">Type</span> Guide 4 of 4. Read it before anything you build reaches real users, and before your final presentation</div>
<div class="lab-meta__row"><span class="lab-meta__label">Reading time</span> about 55 min, best read in three parts: sections 1–3 when you add accounts to your app; 4–5 (with the release checklist in section 7) before your pilot; and 6–8 before the final presentation</div>
<div class="lab-meta__row"><span class="lab-meta__label">Builds on</span> <span>The <a href="../product-discovery/">Product Discovery guide</a> (what the product promises) and the <a href="../agentic-sdlc/">Agentic SDLC guide</a> (the paper trail from goal to merge)</span></div>
</div>

In the Product Discovery guide, you decided what to build. In the Agentic SDLC guide, you built it, tested it and merged it. This guide covers everything between "it works on my phone" and "a thousand strangers use it safely, and someone can prove it": which rules apply, what happens to people's data, how the app gets through store review and onto phones, whether it is worth what it costs, and who looks after it afterwards.

A working app is not a product yet. Launching is a chain of decisions and records, and most of them are not about code.

The example is the Mood Tracker again, a few weeks after the weekly summary from issue #7 was merged. The app is already in the stores. This time the studio adds optional accounts with backup to its server: an update that changes what the app does with people's data, which makes it almost a new launch. All people, numbers and messages are invented for teaching. **Nothing here is legal advice**: rules change, and for a real launch, you check them on the day with someone qualified.

!!! info "In this course"
    Your team prepares a **release candidate**: a signed release build tested on real phones, a draft store listing with privacy labels, and the release file. Publishing, even to TestFlight or a Google Play testing track, is optional and at your team's own cost; no part of the course depends on it. [Sections 4](#release-engineering) and [5](#free-pilot) show what you can do without a paid developer account.

<div class="grid cards" markdown>

- :material-target:{ .lg .middle } **After reading, you can**

    ---

    - [ ] Identify which rules apply to an app from what it does and promises, and who decides
    - [ ] Build a data inventory, and make users' rights, such as deleting their account, work in the code
    - [ ] Write a risk table that starts from harm to a person, and check an app and its API against OWASP
    - [ ] Prepare a release that passes store review: listing, privacy labels, declarations, builds
    - [ ] Calculate the total cost of a product and run a pilot with success criteria fixed in advance
    - [ ] Plan for incidents, updates and the end of the product's life

- :material-map-legend:{ .lg .middle } **How to read this guide**

    ---

    | Section | What it covers |
    |---|---|
    | The route at a glance | Ten stages on one interactive map |
    | 1. Promises and rules | What the product says, and what follows from it |
    | 2–3. Data, risk, security | GDPR, threats and harm, OWASP, the release file |
    | 4. Release engineering | Signing, environments, a release pipeline |
    | 5. Beta and pilot | Testing channels, a pilot without a store, criteria fixed in advance |
    | 6. Business case | Total cost, go or no-go |
    | 7. Store review and rollout | What the stores check, gradual release |
    | 8. After launch | Monitoring, incidents, updates, the end |
    | What your team delivers | The minimum for your project |

</div>

---

## The Route to Market at a Glance {#map}

```scene
Thursday, three weeks later
client Ola: The weekly card worked: Tomek hasn't had a single "how was my week" email since it shipped. Next: optional accounts with backup to our server, so entries survive a lost phone. It works on the test server. Can every user have it by March? We'd like a thousand people on backup by summer.
you You: It runs, yes. But this update sends people's entries to our server for the first time. Before we release it, we need to check which rules apply, what happens to their data, how store review will see it, and who looks after it next year.
client Ola: Oh. I thought it was just another update. 😅
you You: For the stores, it is. For the users, it's almost a new app. Let's walk through it together.
```

!!! question "Before you look at the map: list everything you think must happen between "backup works on the test server" and "every user can turn it on"."
    ??? success "Compare with the map"
        Most people list the store upload and maybe a privacy policy. The map has ten stages: the product card, the rules that apply, data and GDPR, risk and security, the release file, a closed beta, a pilot, the go/no-go decision, store review and a gradual rollout, and life after launch. Count how many of yours were there, and which ones surprised you.

Three lanes: the **client** (the studio, which publishes the app and is responsible for it), **you**, and the **outside world** (app stores, authorities, users). On the left, the **release file**: the records that launching depends on. Along the side, **accountability**: being able to show what you did and why.

**Try it.** Press **Walk through** to take the backup update from the test server to every user, including a store rejection. Use **Show** for the feedback loops, the evidence flows and the records. Click a stage or a document.

<div class="sdlc" data-i18n='{"traced":"Highlighted: every stage this record can be traced back through, up to the product card.","readKb":"Read about the release file →"}'>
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
<button type="button" class="sdlc-chip is-audit" data-layer="audit" aria-pressed="false">Records</button>
</div>
</div>

<div class="sdlc-legend">
<span class="sdlc-legend__hint">Who:</span>
<button type="button" class="sdlc-chip is-client" data-actor="client" aria-pressed="false">Client</button>
<button type="button" class="sdlc-chip is-you" data-actor="you" aria-pressed="false">You and your team</button>
<button type="button" class="sdlc-chip is-tool" data-actor="outside" aria-pressed="false">Outside world</button>
</div>

<div class="sdlc-map" role="group" aria-label="Launch map: ten stages from the product card to life after launch, with the release file on the left" data-flows='{"loops":[{"from":"listing","to":"file","label":"rejected → fix","kind":"fail","layer":"base","lane":0.3,"dy":6},{"from":"rules","to":"card","label":"rule changes the promise","kind":"loop","layer":"loops","lane":"near","labelAt":"from","labelDx":16,"labelDy":16},{"from":"pilot","to":"card","label":"criteria missed → rethink","kind":"loop","layer":"loops","lane":0.62,"dy":6,"wideOnly":true},{"from":"after","to":"risk","label":"incident → update","kind":"loop","layer":"loops","lane":0.9,"dy":-6,"labelDy":40,"wideOnly":true}],"kb":[{"from":"file","layer":"base"},{"to":"listing","layer":"base"},{"from":"data","layer":"knowledge"},{"from":"risk","layer":"knowledge"},{"to":"decision","layer":"knowledge"},{"from":"after","layer":"knowledge","label":"kept current"},{"to":"card","layer":"knowledge","label":"next version"}]}'>
<div class="sdlc-lane is-client" style="grid-column:4" aria-hidden="true"></div>
<div class="sdlc-lane is-you" style="grid-column:5" aria-hidden="true"></div>
<div class="sdlc-lane is-tool" style="grid-column:6" aria-hidden="true"></div>
<div class="sdlc-lane-title is-knowledge" style="grid-column:2">File</div>
<div class="sdlc-lane-title is-client" style="grid-column:4">Client</div>
<div class="sdlc-lane-title is-you" style="grid-column:5">You</div>
<div class="sdlc-lane-title is-tool" style="grid-column:6">Outside</div>
<div class="sdlc-rail" aria-hidden="true"><span>Accountability</span><i class="sdlc-rail__fill"></i></div>

<div class="sdlc-kb is-knowledge">
<a class="sdlc-kb__title" href="#release-file">Release file</a>
<a class="sdlc-kb__doc" href="#rules" data-doc="card" data-feeds="card rules data risk listing">Product card</a>
<a class="sdlc-kb__doc" href="#data" data-doc="data" data-feeds="data listing after">Data inventory</a>
<a class="sdlc-kb__doc" href="#risk" data-doc="risk" data-feeds="risk beta after">Risk table</a>
<a class="sdlc-kb__doc" href="#release-file" data-doc="trace" data-feeds="file after">Trace &amp; packages</a>
<a class="sdlc-kb__doc" href="#release-file" data-doc="tests" data-feeds="file pilot">Test reports</a>
<a class="sdlc-kb__doc" href="#store-review" data-doc="store" data-feeds="listing after">Listing &amp; labels</a>
</div>

<a class="sdlc-stage is-client-you" href="#rules" data-stage="card" data-order="1" data-actors="client you" style="--row:2;--col:4 / 6"><span class="sdlc-stage__n">1</span><span class="sdlc-stage__t">Product card</span><span class="sdlc-stage__s">purpose and promises, up to date</span><span class="sdlc-stage__rec">product.md</span></a>
<a class="sdlc-stage is-client-you" href="#rules" data-stage="rules" data-order="2" data-actors="client you" style="--row:3;--col:4 / 6"><span class="sdlc-stage__n">2</span><span class="sdlc-stage__t">Rules that apply</span><span class="sdlc-stage__s">checked with an expert</span><span class="sdlc-stage__rec">rules memo</span></a>
<a class="sdlc-stage is-client-you" href="#data" data-stage="data" data-order="3" data-actors="client you" style="--row:4;--col:4 / 6"><span class="sdlc-stage__n">3</span><span class="sdlc-stage__t">Data and GDPR</span><span class="sdlc-stage__s">inventory · legal basis · rights</span><span class="sdlc-stage__rec">data inventory</span></a>
<a class="sdlc-stage is-you" href="#risk" data-stage="risk" data-order="4" data-actors="you" style="--row:5;--col:5"><span class="sdlc-stage__n">4</span><span class="sdlc-stage__t">Risk and security</span><span class="sdlc-stage__s">harm first, then code</span><span class="sdlc-stage__rec">risk table</span></a>
<a class="sdlc-stage is-you" href="#release-file" data-stage="file" data-order="5" data-actors="you" style="--row:6;--col:5"><span class="sdlc-stage__n">5</span><span class="sdlc-stage__t">Release file</span><span class="sdlc-stage__s">trace, tests, signed build</span><span class="sdlc-stage__rec">release file</span></a>
<a class="sdlc-stage is-you-tool" href="#release" data-stage="beta" data-order="6" data-actors="you outside" style="--row:7;--col:5 / 7"><span class="sdlc-stage__n">6</span><span class="sdlc-stage__t">Closed beta</span><span class="sdlc-stage__s">testing tracks, release builds</span><span class="sdlc-stage__rec">beta notes</span></a>
<a class="sdlc-stage is-client-you" href="#pilot" data-stage="pilot" data-order="7" data-actors="client you" style="--row:8;--col:4 / 6"><span class="sdlc-stage__n">7</span><span class="sdlc-stage__t">Pilot</span><span class="sdlc-stage__s">criteria set in advance</span><span class="sdlc-stage__rec">pilot report</span></a>
<a class="sdlc-stage is-client" href="#go-no-go" data-stage="decision" data-order="8" data-actors="client" style="--row:9;--col:4"><span class="sdlc-stage__n">8</span><span class="sdlc-stage__t">Go&nbsp;/ no&#8209;go</span><span class="sdlc-stage__s">business case, one page</span><span class="sdlc-stage__rec">business case</span></a>
<a class="sdlc-stage is-you-tool" href="#store-review" data-stage="listing" data-order="9" data-actors="you outside" style="--row:10;--col:5 / 7"><span class="sdlc-stage__n">9</span><span class="sdlc-stage__t">Review and rollout</span><span class="sdlc-stage__s">listing, labels, phased release</span><span class="sdlc-stage__rec">release notes</span></a>
<a class="sdlc-stage is-client-tool" href="#after-launch" data-stage="after" data-order="10" data-actors="client you outside" style="--row:11;--col:4 / 7"><span class="sdlc-stage__n">10</span><span class="sdlc-stage__t">After launch</span><span class="sdlc-stage__s">monitor · update · report · retire</span><span class="sdlc-stage__rec">monitoring log</span></a>
</div>

<div class="sdlc-panel" aria-live="polite"><p class="sdlc-panel__empty">Click a stage or a document, or press <b>Walk through</b> to take the backup update to every user.</p></div>

<div class="sdlc-layer-info">
<div data-layer-info="audit"><h4>Records</h4><p>Every stage leaves a record that points back to the product card. Click a stage to see its record and trace it back along the rail. When a reviewer, a user or an authority asks "why?", the answer is in these records, not in someone's memory.</p></div>
<div data-layer-info="loops"><h4>Feedback loops</h4><dl><dt>Rejected</dt><dd>Store review finds a problem: fix it in the app or the release file, and submit again.</dd><dt>A rule changes the promise</dt><dd>A rule you found means the product card must change: say less, or do more.</dd><dt>Criteria missed</dt><dd>The pilot misses a criterion agreed in advance: rethink before launching.</dd><dt>Incident</dt><dd>Something went wrong after launch: update the risk table.</dd></dl><p>Each loop is cheaper the earlier it starts. A rejection costs days; an incident after launch costs trust.</p></div>
<div data-layer-info="knowledge"><h4>Evidence flows</h4><p>The release file grows as you go: the data inventory and the risk table feed it, the store listing and the privacy labels are built from it, and the go/no-go decision relies on it. After launch, you keep it up to date so the next version starts from it. Click a document to see which stages need it.</p></div>
</div>

<div class="sdlc-details">
<div data-detail="card"><h4>1. Product card</h4><dl><dt>Who</dt><dd>The client states it; you keep it in <code>docs/product.md</code></dd><dt>In</dt><dd>The four lines from the Product Discovery guide, and every feature added since</dd><dt>Out</dt><dd>The purpose and promises every later stage is checked against</dd><dt>Check</dt><dd>Do the app's functions and text still match it, word for word?</dd></dl></div>
<div data-detail="rules"><h4>2. Rules that apply</h4><dl><dt>Who</dt><dd>The client decides, with an expert; you prepare the facts</dd><dt>In</dt><dd>The product card, the list of functions, the data</dd><dt>Out</dt><dd>A one-page rules memo: which domains apply, and why</dd><dt>Check</dt><dd>Does any function or sentence touch health, children, money or AI?</dd></dl></div>
<div data-detail="data"><h4>3. Data and GDPR</h4><dl><dt>Who</dt><dd>You list the data; the client, as the controller, decides the legal basis and retention</dd><dt>In</dt><dd>The code, the database, the phone, the logs, the services you use</dd><dt>Out</dt><dd>A data inventory with a purpose for every item; users' rights working in the code</dd><dt>Check</dt><dd>Every row has evidence, or is marked unknown</dd></dl></div>
<div data-detail="risk"><h4>4. Risk and security</h4><dl><dt>Who</dt><dd>You</dd><dt>In</dt><dd>The product card, the data inventory, the app and its API</dd><dt>Out</dt><dd>A risk table (harm first) and a security check against OWASP MASVS and the API Security Top 10</dd><dt>Check</dt><dd>Every control has a check you can actually run</dd></dl></div>
<div data-detail="file"><h4>5. Release file</h4><dl><dt>Who</dt><dd>You</dd><dt>In</dt><dd>The paper trail from the Agentic SDLC guide: goals, criteria, tests, pull requests</dd><dt>Out</dt><dd>Traceability, the list of packages, test reports from real phones, a signed release candidate built by CI</dd><dt>Check</dt><dd>Every requirement has a test; the package list matches the lock files</dd></dl></div>
<div data-detail="beta"><h4>6. Closed beta</h4><dl><dt>Who</dt><dd>You, through the stores' testing channels</dd><dt>In</dt><dd>Signed release builds; the first external TestFlight build passes Beta App Review</dd><dt>Out</dt><dd>A beta on TestFlight and a Google Play testing track; versioned builds with release notes</dd><dt>Check</dt><dd>Tested as a release build on real phones, not the debug build on yours</dd></dl></div>
<div data-detail="pilot"><h4>7. Pilot</h4><dl><dt>Who</dt><dd>The client runs it; you support and measure</dd><dt>In</dt><dd>Success criteria agreed <b>before</b> the start</dd><dt>Out</dt><dd>A pilot report against those criteria</dd><dt>Check</dt><dd>Were the criteria fixed before anyone saw the results?</dd></dl></div>
<div data-detail="decision"><h4>8. Go / no-go</h4><dl><dt>Who</dt><dd>The client</dd><dt>In</dt><dd>The pilot report, the business case</dd><dt>Out</dt><dd>A decision: launch, change, or stop</dd><dt>Check</dt><dd>"No" was a real option</dd></dl></div>
<div data-detail="listing"><h4>9. Review and rollout</h4><dl><dt>Who</dt><dd>You prepare it; the stores review it</dd><dt>In</dt><dd>The go decision, the build, the product card, the data inventory</dd><dt>Out</dt><dd>Store text, privacy labels, declarations; the update rolled out in phases</dd><dt>Check</dt><dd>Nothing in the listing claims more than the product card; the labels match the inventory</dd></dl></div>
<div data-detail="after"><h4>10. After launch</h4><dl><dt>Who</dt><dd>The client, you, and the outside world (stores, authorities, users)</dd><dt>In</dt><dd>Feedback, incidents, platform and package updates</dd><dt>Out</dt><dd>A monitoring log, updates, reports when required, and a plan for the end</dd><dt>Check</dt><dd>Who does this on a Friday evening, and for how long?</dd></dl></div>
<div data-detail="kb"><h4>Release file</h4><dl><dt>What</dt><dd>The records that show what the product is, what it may do, and how you know it is safe enough</dd><dt>Why</dt><dd>Outside the classroom, "it works on my phone" is not an answer. Reviewers, clients and authorities ask for records.</dd><dt>Try</dt><dd>Click a document to see which stages need it.</dd></dl></div>
</div>

<div class="sdlc-kb-details">
<div data-kb="card"><h4>Product card: <code>docs/product.md</code></h4><dl><dt>Records</dt><dd>Who the product is for, its purpose and promises, quoted from the client</dd><dt>Read by</dt><dd>Rules, data, risk, the store listing</dd></dl></div>
<div data-kb="data"><h4>Data inventory: <code>docs/data-inventory.md</code></h4><dl><dt>Records</dt><dd>Every data item: where it lives, who can see it, how long it is kept, and why</dd><dt>Read by</dt><dd>Data and GDPR, the privacy labels, after launch</dd></dl></div>
<div data-kb="risk"><h4>Risk table: <code>docs/risks.md</code></h4><dl><dt>Records</dt><dd>Hazards, harm, controls and how each control is checked</dd><dt>Read by</dt><dd>Risk, the beta checklist, after launch</dd></dl></div>
<div data-kb="trace"><h4>Traceability and packages</h4><dl><dt>Records</dt><dd>Goal → criteria → tests → pull request; every third-party package with its version and why it is there</dd><dt>Read by</dt><dd>The release file, after launch (security updates)</dd></dl></div>
<div data-kb="tests"><h4>Test reports</h4><dl><dt>Records</dt><dd>Unit, widget and end-to-end results, and runs on real phones</dd><dt>Read by</dt><dd>The release file, the pilot</dd></dl></div>
<div data-kb="store"><h4>Listing and labels</h4><dl><dt>Records</dt><dd>Store text, screenshots, privacy labels, declarations, as submitted</dd><dt>Read by</dt><dd>Review, after launch (every change of text is a change of promise)</dd></dl></div>
</div>

<div class="sdlc-audits">
<div data-audit="card"><h4>Record: the product card</h4><dl><dt>Record</dt><dd><code>docs/product.md</code>, dated, with the client's confirmation</dd><dt>Points back to</dt><dd>The Product Discovery guide's four lines, and the decision to add backup</dd></dl></div>
<div data-audit="rules"><h4>Record: the rules memo</h4><dl><dt>Record</dt><dd>One page: domains considered, which apply, the reasoning, who confirmed it</dd><dt>Points back to</dt><dd>The product card and the list of functions</dd></dl></div>
<div data-audit="data"><h4>Record: the data inventory</h4><dl><dt>Record</dt><dd>Rows with evidence; the controller's decisions and open questions</dd><dt>Points back to</dt><dd>The code, the database schema, the services used</dd></dl></div>
<div data-audit="risk"><h4>Record: the risk table</h4><dl><dt>Record</dt><dd>Hazard, harm, control, verification for each row</dd><dt>Points back to</dt><dd>The data inventory, the tests that verify each control</dd></dl></div>
<div data-audit="file"><h4>Record: the release file</h4><dl><dt>Record</dt><dd>Traceability, package list, test reports for this version</dd><dt>Points back to</dt><dd>Goals, criteria and pull requests in the repository</dd></dl></div>
<div data-audit="listing"><h4>Record: the listing as submitted</h4><dl><dt>Record</dt><dd>Text, labels, declarations, and the review outcome</dd><dt>Points back to</dt><dd>The product card, the data inventory</dd></dl></div>
<div data-audit="beta"><h4>Record: release notes</h4><dl><dt>Record</dt><dd>Version and build number, what changed, who approved</dd><dt>Points back to</dt><dd>The merged pull requests</dd></dl></div>
<div data-audit="pilot"><h4>Record: the pilot report</h4><dl><dt>Record</dt><dd>Criteria agreed in advance, results against each</dd><dt>Points back to</dt><dd><code>docs/pilot.md</code>, dated before the start</dd></dl></div>
<div data-audit="decision"><h4>Record: the business case</h4><dl><dt>Record</dt><dd>One page: total cost, cost per user, pilot results, the decision</dd><dt>Points back to</dt><dd>The pilot report and the cost estimates</dd></dl></div>
<div data-audit="after"><h4>Record: the monitoring log</h4><dl><dt>Record</dt><dd>Incidents, updates, decisions, with dates</dd><dt>Points back to</dt><dd>The risk table, the release notes</dd></dl></div>
</div>

<ol class="sdlc-walk">
<li data-stage="card">Ola: <em>"Next: optional accounts with backup to our server, so entries survive a lost phone. Can every user have it by March?"</em> Everything starts from the product card, and its promise is about to change: <em>"Your entries stay on your phone"</em> will no longer be true for users who turn on backup. The card, and later the store text, must say so.</li>
<li data-stage="rules">Which rules apply? The app will store personal data on a server, and notes about how people feel are sensitive. No payments, not aimed at children, no health claims, as long as the store text stays honest. You write a one-page rules memo; Ola checks it with the studio's lawyer. Not you, and not the agent.</li>
<li data-stage="data">The agent lists where data will live: the phone, the server database, backups, logs, crash reports. You check every row. The studio, as the controller, decides the legal basis and how long entries are kept. One finding: the backend has <b>no way to delete an account</b>, and both stores require one for apps with accounts.</li>
<li data-stage="risk">Harm first: what could go wrong <em>for a person</em>? Someone else reading your entries; the weekly card on screen when a friend borrows the phone. Then the code: can user A read user B's entry by changing an ID? You test it with two invented users.</li>
<li data-stage="file">The paper trail from the Agentic SDLC guide becomes the release file. You add account deletion to the app and the backend, with tests, and a web page for deletion requests, which Google Play also asks for.</li>
<li data-stage="beta">A closed beta first, on TestFlight and a Google Play testing track: version 2.0.0, build 23, tested as a release build on real phones. A TestFlight build can be tested for 90 days, so you put the next build in the calendar.</li>
<li data-stage="pilot">Four weeks, 40 testers. Criteria fixed with Ola <b>before</b> the start: no more than 2 of 40 testers a week experience a crash, at least 32 of 40 get their entries back on a second phone without help, no tester loses an entry, no data incidents.</li>
<li data-stage="decision">The beta misses one criterion. Ola agrees to test a fix with ten new testers against the same threshold (8 in 10), rather than rerunning the whole beta until it passes. One page: total cost for a year and cost per active user per month. Ola decides: <b>go</b>.</li>
<li data-stage="listing" data-result="fail">The update goes to review for everyone, and App Review <b>rejects</b> it: Apple's privacy labels, filled in from memory for this submission, say "Data Not Collected", but backup sends entries to the server. Google's Data safety form, done from the data inventory before the beta, was right.</li>
<li data-stage="file">You fill in Apple's labels the way you did Google's: from the data inventory (entries, email address, crash data), not from memory.</li>
<li data-stage="listing" data-result="pass">Approved. The listing and the labels match the product card. A phased release sends the update to users over seven days, so a bad build would reach only a few.</li>
<li data-stage="after">Life after launch: a new target API level on Google Play every year, security updates for packages, a plan for incidents and the 72-hour breach deadline, and a plan for the data if the app is ever retired.</li>
<li data-stage="kb">You keep the release file up to date. The next feature starts from these records, back in the Product Discovery guide.</li>
</ol>
</div>

```sorter
title: Does this apply to every app with accounts, or only in some cases?
bin: always | Every app with accounts | client
bin: some | Only in some cases | tool
- always | Treat the email address and the entries as personal data under the GDPR | Any information about an identifiable person is personal data, whatever the app does.
- some | Explain how to cancel a subscription before anyone pays | Only if you sell subscriptions; consumer law and the stores' subscription rules then apply.
- always | Fill in the age rating questionnaire | Both stores require an age or content rating for every app they publish.
- always | Link a privacy policy from the store listing and from inside the app | Both stores require it for every app, and it must match what the app really does.
- always | Let users delete their account from inside the app | Both stores require it for apps that support account creation, and the GDPR gives users the right to erasure.
- some | Ask for a parent's consent before a user can sign up | Only for services offered directly to children below the age the country sets (16 in Poland).
- always | Report a personal-data breach to the supervisory authority within 72 hours, unless it is unlikely to put people at risk | A duty of the controller under the GDPR, for any app that processes personal data.
- some | Meet the European Accessibility Act's requirements | It covers listed services, such as e-commerce and consumer banking, and exempts microenterprises providing services. Good accessibility is still part of this course for every app.
```

---

## 1. What You Promise and Which Rules Apply {#rules}

<div class="stage-facts is-you">
<span>Who</span><span>The <span class="sdlc-chip is-client">client</span> decides, with an expert · <span class="sdlc-chip is-you">You</span> prepare the facts</span>
<span>In</span><span>The product card, the list of functions, the data the app touches</span>
<span>Out</span><span>An up-to-date product card; a one-page rules memo</span>
</div>

In the [Product Discovery guide](../product-discovery/README.md#promises), the product card said what the app is for and what it promises. Every feature added since then risks making the card untrue. Backup to a server is exactly that kind of feature:

```text title="docs/product.md: purpose and promises, after adding backup (illustrative)"
For whom      adults who want to keep a private record of how they feel
Situation     on their own phone, whenever they like
Action        record a mood score (1–10) and an optional note; see their entries
              and how their week went
Promise       entries stay on the phone unless the user turns on backup; with
              backup, they are stored on the studio's server and can be deleted
              at any time, with the account; the app does not interpret entries,
              diagnose anything or give advice
Quote         confirmed by Ola, client log 2026-12-10
```

What the app **does** and what it **says** decide which rules apply. The publisher (here, the studio) is responsible for following them; you prepare the facts. Choose a domain to see what it involves:

=== "Personal data (every app)"

    The **GDPR** applies whenever you process personal data about people in the EU: anything that identifies a person, directly or indirectly. The publisher is usually the **controller**, who decides why and how data is processed. It needs a legal basis for each use of data, clear information for users (a privacy policy), users' rights that work in practice, a contract with every **processor** (hosting, crash reporting, email, an AI API), breach reporting within 72 hours, and a data protection impact assessment (DPIA) where the processing is likely to be high risk. In Poland, the supervisory authority is UODO.

    Some data falls into a **special category** (Article 9): health, religious beliefs, political opinions, sexual orientation, biometric and genetic data, among others. It may be processed only under an exception, most often explicit consent. Notes about how someone feels are, on the usual reading, data concerning health, and this course treats them that way, as GOAL-1 in the Agentic SDLC guide does. The controller confirms this with qualified advice. Design for it: collect little, encrypt it in transit, and never send it anywhere it is not needed.

=== "Children"

    For online services offered directly to a child, the GDPR (Article 8) accepts a child's own consent only from age 16; each country may lower this to no less than 13. **Poland uses 16**: below that age, a parent or guardian must consent.

    The stores add their own rules for apps aimed at children: Apple's Kids Category limits third-party analytics and advertising; Google Play's Families policy allows only certified ad SDKs, bans personalised ads for children, and bans SDKs not approved for apps aimed at children. If the product card does not say "for children", do not market the app to them.

=== "Payments"

    Digital content and features sold inside an app usually have to go through the store's billing system, under its rules. These rules differ between regions and change often, so check the current ones before you design pricing.

    Consumer law applies to whatever you sell: you must state a clear price, what the user gets and how to cancel a subscription. A free app with ads has its own trade-off: ads pay by using data about users, which may not fit a privacy promise.

=== "Claims"

    What the listing says can trigger rules of its own. A **health claim**, such as claiming to diagnose, treat or prevent an illness, can make software a medical device in the EU; the [Product Discovery guide](../product-discovery/README.md#promises) shows how one sentence does it. Claims of fact ("used by 10,000 people", "the safest journal") need evidence under consumer law. Keep every claim within what the product card promises.

=== "Accessibility"

    The **European Accessibility Act** (Directive (EU) 2019/882) has applied since 28 June 2025, through national law. It covers listed products and services, including e-commerce, consumer banking, e-books, electronic communications and some passenger transport services, together with their mobile apps. Microenterprises providing services are exempt.

    A free mood journal is not on the list. Selling something inside the app to consumers, such as a backup subscription, may count as an e-commerce service, unless the publisher is a microenterprise: check before you add payments. Large text, screen reader labels and enough contrast are still part of a good release, and in this course they are checked like any other requirement.

=== "AI features"

    Under the EU **AI Act**, transparency duties have applied since 2 August 2026, such as telling people when they interact with an AI system; check which ones apply to your feature on your launch date. An AI API that receives users' entries is also a **processor** under the GDPR: it needs a contract, a row in the data inventory and new privacy labels.

!!! danger "Agents write claims, and verdicts, without being asked"
    Ask an agent "May our app collect this?" or "Is it GDPR compliant?" and it will answer confidently. Neither is a question an agent, or you, can settle. Ask it instead for the **facts** an expert needs: the list of functions, what each one does with personal data (stores, shows, sends, interprets, recommends), with `file:line`, and every sentence in the app and the listing that makes a promise. Then the client decides, with someone qualified.

<quiz>
The Mood Tracker's code stays the same, but marketing wants the store text to say "Perfect for teens!". What matters most?

- [x] It aims the app at young users, with stricter data and store rules
- [ ] The age rating changes, and the team sets the new one in each console
- [ ] Store review takes longer, because marketing text is read more closely
- [ ] The privacy policy needs a sentence saying that teenagers are welcome

What the listing says decides who the product is for. Under the GDPR, Poland accepts a child's own consent only from age 16, and the stores have extra rules for apps aimed at children. Either keep the text for adults, or do that work first.
</quiz>

---

## 2. Data and Privacy {#data}

<div class="stage-facts is-you">
<span>Who</span><span><span class="sdlc-chip is-you">You</span> list and check · the <span class="sdlc-chip is-client">client</span> (the controller) decides</span>
<span>In</span><span>The code, the database, the phone, the logs, the services you use</span>
<span>Out</span><span>A data inventory; users' rights that work in the code</span>
</div>

Two roles matter:

- The **controller** (the studio) decides why and how personal data is processed: the legal basis, how long data is kept, whether a DPIA is needed.
- **You** build what makes keeping those promises possible, or impossible. You do not decide the legal basis; you make sure the system can do what the controller promises.

Start with a **data inventory**: every data item, where it lives, who can see it, how long it is kept, and **why** it exists. Data lives in more places than the database: the phone's storage, caches, logs, backups, crash reports, test data, and anything you paste into an AI tool.

```sorter
title: Which kind of data is this?
intro: Items from the Mood Tracker with backup turned on.
bin: special | Sensitive: treat as special category | you
bin: personal | Personal data | client
bin: none | Not personal on its own | neutral
- special | A mood score of 3 with the note "bad night again" | How a person feels, linked to their account. Treat it as data concerning health unless the controller, with qualified advice, decides otherwise.
- personal | The email address used to log in | It identifies a person directly.
- none | The app version 2.0.0 (23) | On its own it says nothing about a person. Next to an account ID, it becomes part of that person's record.
- personal | A server log line with an IP address and a time | IP addresses can identify people. Logs are personal data, and the most often forgotten row of the inventory.
- special | A crash report that includes the text of an entry | Crash and analytics tools can quietly copy sensitive data to another company. Check what they send.
- none | The number of entries saved yesterday, across all users | An aggregate count, with no way back to a person. This is the kind of number you can measure safely.
```

Users' rights have to work **technically**: access, correction, erasure, portability. For each one, ask: can the system do it, and how long does it take? One gap is easy to check in the course backend: `app/routers/auth_router.py` has routes to register, log in, refresh a token and read your profile, but **none to delete an account**. That is both a GDPR gap and a store requirement: both stores require apps with accounts to offer a way to delete them ([section 7](#store-review)). Fix it before the beta.

Write what only the controller can decide as **questions**, not answers. And never claim that a system "is GDPR compliant": compliance is not a property of code alone.

!!! warning "AI tools are processors too"
    Pasting users' data into an AI tool sends it to another company. Use invented data with coding agents. In a real product, any service that processes personal data on the controller's behalf (hosting, crash reporting, email, an AI API) needs a contract and a row in the data inventory.

<quiz>
Ola asks: "Is the Mood Tracker GDPR compliant?" What is the best answer?

- [ ] Encryption in transit and a server in the EU already make it compliant
- [ ] A consent banner at start-up will make the app compliant
- [ ] Here are our encryption settings; they answer the question
- [x] Here is what it can do, the gap we found, and what you must decide

Encryption, a server's location, a banner and a settings list are single controls. Compliance also depends on the legal basis, the purposes, how long data is kept and users' rights, which are not properties of code. Engineers make compliance possible: they show what the system can do, name the gaps (here, account deletion) and list what the controller must decide.
</quiz>

---

## 3. Risk and Security {#risk}

<div class="stage-facts is-you">
<span>Who</span><span><span class="sdlc-chip is-you">You</span></span>
<span>In</span><span>The product card, the data inventory, the app and its API</span>
<span>Out</span><span>A risk table, a security check, the release file</span>
</div>

### Harm first, then code

First ask **who could be harmed and how badly**; only then ask what could go wrong in the code. Two checklists help you find threats you would not think of yourself: Microsoft's **STRIDE** for security and KU Leuven's **LINDDUN** for privacy. Walk through each category and ask whether it could happen to your app:

| Checklist | Category | Could it happen to the Mood Tracker? |
|---|---|---|
| STRIDE | Spoofing | someone uses a stolen refresh token to act as another user |
| | Tampering | a request changes the score of another user's entry |
| | Repudiation | entries are deleted, and no log shows who did it |
| | Information disclosure | entry notes appear in server logs or crash reports |
| | Denial of service | one client floods `POST /moods` and the server stops answering |
| | Elevation of privilege | an ordinary account reaches an administrator endpoint |
| LINDDUN | Linking | backups and usage counts can be joined into one person's profile |
| | Identifying | an "anonymous" export still contains the email address |
| | Unawareness and unintervenability | users cannot see, export or delete what was backed up |
| | four more | non-repudiation, detecting, data disclosure, non-compliance: see [linddun.org](https://linddun.org/threat-types/) |

For each threat or failure that matters, write down how it could happen, the harm to a person, a control, and how you will check that the control works. Choose controls in this order: a safer design first, then a protective measure, then information to users.

**Risk table** (excerpt, illustrative)

| # | Threat or failure | How it happens | Harm to a person | Control | How you check it |
|---|---|---|---|---|---|
| 1 | Another user's entries shown | an entry ID in a request is not checked against the logged-in user → user A sees user B's notes | exposure of sensitive data (serious) | the server checks ownership on every request and returns 404 for other users' entries | API test with two invented users; review |
| 2 | Weekly card seen by others | the card is on the home screen → a friend who borrows the phone sees how the week went | embarrassment, loss of trust | a setting to hide the card; nothing personal in notifications | widget test; release checklist |
| 3 | Account cannot be deleted | no deletion path → a user who wants to leave cannot remove their data | a right not met; store rejection | deletion in the app and in the backend; a web page for requests | end-to-end test; store review |
| 4 | Journal lost | backup is off and the phone is lost → the entries are gone | loss of the user's own record | explain backup at the start, in plain words | onboarding text review |

!!! question "Of the four rows, which could cause the most serious harm?"
    ??? success "Our answer"
        Row 1. Showing one person's notes about how they feel to a stranger is a serious privacy harm and probably a reportable personal-data breach. It is also the row a single missing line of server code can cause. Risk analysis often moves your attention from the most complex code to the simplest check.

### Mobile and API security

Two OWASP documents cover most of it: **MASVS** for the app and the **API Security Top 10** for the server.

| MASVS group | The question for this app |
|---|---|
| STORAGE | Where does the app keep entries and tokens? Encrypted? Copied into cloud backups of the phone? |
| CRYPTO | Platform cryptography and sound key handling, not home-made? |
| AUTH | What happens on logout, and when a token expires? |
| NETWORK | TLS everywhere? Any cleartext traffic left from debugging? |
| PLATFORM | Deep links, WebViews, screenshots of sensitive screens in the app switcher? |
| CODE | Packages current? Input validated? |
| RESILIENCE | Does the threat model justify anti-tampering? Often not for a journal; say why |
| PRIVACY | Data collection minimal, transparent, under the user's control? |

!!! danger "A mobile app cannot keep a secret"
    Anything inside the app (constants, `--dart-define` values, assets) can be extracted by anyone who has the app. Never put API keys for paid services, the server's JWT secret or database passwords in the app. A development default that "only works locally" is a finding if nothing stops it from reaching production.

Test the API the way an attacker would, using requests and two invented users. The first question is almost always: **can user A read or change user B's data by changing an ID?** That is API1 in the Top 10, *Broken Object Level Authorization*. The course backend is meant to return 404 when an entry belongs to someone else (`_get_user_entry` in `app/routers/mood_router.py`). Do not take the comment's word for it: log in as two users and try.

### The release file {#release-file}

Everything from the Agentic SDLC guide becomes evidence here: goals, acceptance criteria, tests, pull requests, decision records. Regulated software requires this as **traceability** (requirement → design → code → test) and a list of every third-party component (often called an SBOM, a software bill of materials). For any app, the same file answers the questions a client, a store reviewer, an auditor or the next team will ask.

<div class="pg-widget" markdown>

**Release file: what to have before a release**

- [ ] The product card, up to date, confirmed by the client
- [ ] The rules memo, naming who confirmed it
- [ ] The data inventory, with the controller's decisions and open questions
- [ ] The risk table, showing how every control is verified
- [ ] A security check against MASVS and the API Top 10, with evidence or reasons for skipping
- [ ] Traceability: every requirement has a test, or is marked "not verified"
- [ ] The list of packages, matching the lock files exactly
- [ ] Test reports, including runs of the release build on real phones

</div>

---

## 4. Release Engineering {#release-engineering}

<div class="stage-facts is-you">
<span>Who</span><span><span class="sdlc-chip is-you">You</span> and your team</span>
<span>In</span><span>The merged code, and the quality gate from the Agentic SDLC guide</span>
<span>Out</span><span>A signed release build that anyone on the team can rebuild from a tagged commit</span>
</div>

A release is a build that anyone on the team can rebuild the same way from a commit. Three things make that possible: signing, separate environments and a pipeline.

### Signing

Phones install only signed apps, and the signature proves that an update comes from the same developer as the app it replaces.

- **Android.** You create an **upload key** in a keystore file and sign the App Bundle with it. Google Play requires new apps to use **Play App Signing**: Google keeps the key that signs what users install, and you keep only the upload key, which can be reset if it is lost. The Flutter page [Build and release an Android app](https://docs.flutter.dev/deployment/android) shows the `key.properties` set-up.
- **iOS.** Apple signing uses a certificate and a provisioning profile from your developer account; Xcode's automatic signing manages both for most teams. A free Apple ID is enough to run a release build on your own iPhone (`flutter run --release`, with the phone connected to your Mac), for seven days at a time; TestFlight and the App Store need the paid programme. See [Build and release an iOS app](https://docs.flutter.dev/deployment/ios).

Keystores, passwords and certificates never go into the repository. Keep them in a password manager, and pass them to CI as encrypted secrets.

### Environments

A debug build talks to a test server. A release build can talk to either. A pilot build you hand out yourself ([section 5](#free-pilot)) points to a test server. A build that goes through TestFlight or a Google Play testing track is usually promoted unchanged to everyone, so it points to production, and its testers' data is real personal data. Pass the settings at build time with `--dart-define`, or keep them in files such as `config/test.json` and `config/prod.json` and use `--dart-define-from-file`. When builds must also differ in app ID, name or icon, for example a "Mood Tracker β" next to the real app on a tester's phone, use Flutter **flavors**. Settings are not secrets: anything inside a build can be read by anyone who has it ([section 3](#risk)).

### Versions and builds

Every release has a **version** (what people see, such as `2.0.0`) and a **build number** (which exact build, such as `23`; it must increase with every upload). Show both in the app, so support can tell which build a user is running, and write **release notes** for every build.

```bash title="Release builds (Flutter)"
flutter build appbundle --release --build-name=2.0.0 --build-number=23 \
  --dart-define-from-file=config/prod.json
flutter build ipa --release --build-name=2.0.0 --build-number=23 \
  --dart-define-from-file=config/prod.json
```


### A pipeline, not a laptop

Build releases in CI from a tagged commit, not on one person's laptop: then every release can be traced to its commit, reproduced and built by anyone on the team. The pipeline runs the same quality gate as the [Agentic SDLC guide](../agentic-sdlc/README.md#stage-gate), and builds only if the gate passes.

```yaml title=".github/workflows/release.yml (sketch: pin your own versions)"
name: release
on:
  push:
    tags: ["v*"]                      # git tag v2.0.0 && git push origin v2.0.0
permissions:
  contents: read
jobs:
  android:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - uses: subosito/flutter-action@v2
        with:
          channel: stable             # better: the exact version your team pinned
      - run: flutter pub get
      - run: flutter analyze
      - run: flutter test
      - name: Signing config from encrypted secrets
        run: |
          echo "$UPLOAD_KEYSTORE" | base64 --decode > android/app/upload-keystore.jks
          cat > android/key.properties <<EOF
          storePassword=$KEYSTORE_PASSWORD
          keyPassword=$KEY_PASSWORD
          keyAlias=upload
          storeFile=upload-keystore.jks
          EOF
        env:
          UPLOAD_KEYSTORE: ${{ secrets.UPLOAD_KEYSTORE }}
          KEYSTORE_PASSWORD: ${{ secrets.KEYSTORE_PASSWORD }}
          KEY_PASSWORD: ${{ secrets.KEY_PASSWORD }}
      - run: flutter build appbundle --release --dart-define-from-file=config/prod.json
      - name: Stop if the bundle is signed with the debug key
        run: "! keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab | grep -q 'CN=Android Debug'"
      - run: flutter build apk --release --dart-define-from-file=config/test.json
      - uses: actions/upload-artifact@v7
        with:
          name: release-candidate
          path: |
            build/app/outputs/bundle/release/app-release.aab
            build/app/outputs/flutter-apk/app-release.apk
```

The result is your **release candidate**: a signed App Bundle, linked to a tag, with the quality gate's log alongside it. An App Bundle is for stores. For testers without a store, the pipeline also builds a signed APK that points to the test server; install it over USB or send it to them. Flutter's project template signs release builds with the debug key until you change `android/app/build.gradle.kts`; the check after the bundle stops the pipeline if you forgot. With a developer account, a further step can upload it to a testing track (with a tool such as fastlane, or the store's API). Without one, the candidate is what you hand in. An iOS job needs a macOS runner and the paid programme for signing, so many teams build the iOS release by hand on a Mac and record the steps.

---

## 5. Closed Beta and Pilot {#release}

<div class="stage-facts is-tool">
<span>Who</span><span><span class="sdlc-chip is-you">You</span> run it · the <span class="sdlc-chip is-client">client</span> agrees the criteria · <span class="sdlc-chip is-tool">testers</span> use it</span>
<span>In</span><span>The release candidate, the release file</span>
<span>Out</span><span>A beta, and a pilot report against criteria fixed in advance</span>
</div>

### How the app reaches testers

The order follows the map: a closed beta and a pilot (this section), the go/no-go decision ([section 6](#business-case)), then store review and a gradual rollout to everyone ([section 7](#store-review)).

| Channel | Good for | Watch out for |
|---|---|---|
| **TestFlight** (iOS) | closed groups: up to 100 internal testers from your App Store Connect team, up to 10,000 external testers | each build can be tested for up to **90 days**; the first build for external testers needs Beta App Review |
| **Google Play testing tracks** (internal, closed, open) | known testers on Android | the same policies as a public app, including the declarations; a **new personal developer account** (created after 13 November 2023) must run a closed test with at least **12 testers opted in for at least 14 days in a row** before it can apply for production |
| **Public listing** | anyone can find and install it | full review; the listing is public, so every word in it counts |

!!! question "The beta starts in January with build 23. Then the release to everyone slips from March to May. What happens to the iPhone testers in April if you do nothing?"
    ??? success "Our answer"
        Build 23 **expires** after 90 days, and the app stops opening for the iPhone testers. A long beta needs at least one new build, uploaded in time, and a short message to the testers. If you publish from a new personal Google Play account, production also stays closed until a 14-day closed test with at least 12 testers is done. Put both dates in the calendar before the beta starts.

### A pilot without a developer account {#free-pilot}

You do not need a store to run a pilot. With your client, find at least five people who would use the app, and:

- **on Android**, take the APK from the pipeline, or build one (`flutter build apk --release --dart-define-from-file=config/test.json`), and install it over USB, or send it to testers who allow installing apps from outside the store (Android's developer verification does not yet cover such installs, and when it does, Google offers free limited-distribution accounts for students and hobbyists covering a small number of devices);
- **on iOS**, a free Apple ID can install a release build on up to three devices connected to your Mac (`flutter run --release`), for seven days at a time: enough for pilot sessions with your own phones, not for testers at home.

Point a pilot build you hand out yourself at a test server, and tell the testers in writing what happens to their data and when it will be deleted. Before any build reaches a tester, run the [release checklist](#release-checklist) from section 7, and have the privacy policy ready.

### A pilot, with the criteria fixed first {#pilot}

The beta and the pilot involve the same forty testers: the beta gets the build onto their phones, and the pilot is the experiment you run with it. That experiment is a small, time-boxed launch answering one question: **should we go ahead?** It gives an honest answer only if you agree the success criteria **before** anyone sees the results. Otherwise, any result can be read as a success.

```scene
Monday: agreeing the beta
you You: Before the beta starts: what would make you say "go" after four weeks? And what would make you say "stop"?
client Ola: Go: it doesn't crash, and people get their entries back on a new phone without writing to us. Stop: any data incident at all.
other Tomek: Today I get about three emails a week from people who lost their entries along with their phone. Under one would be a win.
you You: Forty testers can't move that number: we'll watch it after the rollout. For the beta, every tester restores their entries once, on a second phone.
you You: Written down and dated. Forty testers, four weeks, these criteria. We report against them, even if it's a "no".
```

```text title="docs/pilot.md (illustrative)"
Beta          40 testers, 4 weeks, from 2027-01-11
Question      Should version 2.0 (accounts and backup) go to every user?
Go if         in no week do more than 2 of the 40 testers meet a crash
              (crash reports in TestFlight and Play Console)
              at least 32 of 40 testers (8 in 10) restore their entries on a
              second phone without help (weekly check-in)
              no tester reports a lost entry
Stop if       any personal-data incident
Not measured  long-term use; phones older than the test devices; support
              emails from all users (watched after the rollout)
Agreed by     Ola (product owner), 2026-12-14
```

---

## 6. Business Case and Go/No-Go {#business-case}

<div class="stage-facts is-client">
<span>Who</span><span><span class="sdlc-chip is-you">You</span> calculate · the <span class="sdlc-chip is-client">client</span> decides</span>
<span>In</span><span>Estimates, running costs, the pilot report</span>
<span>Out</span><span>Total cost of ownership; a go, change or no-go decision</span>
</div>

### What does it really cost?

The build is the visible part. The running costs are the part people forget: hosting and backups, support, updates when Android and iOS change, store fees, and the client's own time. **Total cost of ownership** adds them up over the whole period of use, and **cost per active user per month** makes it comparable with the alternatives from the [options board](../product-discovery/README.md#options).

!!! question "One year, about a thousand active users. Roughly what share of the total cost do you expect to be running costs, once the app is built?"
    ??? success "Our answer"
        In the illustrative numbers below, **almost half**, and that is for only one year. More support, more updates or a second year push it higher. Try it: change the months to 24, or the support hours to 15, and watch the share and the cost per user move.

```costcalc
title: The Mood Tracker with backup, for one year (illustrative numbers; change them)
per: Per active user per month
oneOff: 120 | One-off work (hours)
rate: 150 | Hourly rate (PLN)
hosting: 100 | Hosting and backups per month (PLN)
support: 8 | Support and upkeep per month (hours)
fees: 450 | Store and other fees per year (PLN)
people: 1000 | Active users
months: 12 | Months
```

Every number here is an assumption, so treat it as one: write down where each came from (a quote, an invoice, a guess) and give the result as a **range**, using the three-point estimates from the Product Discovery guide. The time your team actually spent on earlier features is real data for the one-off work.

Then ask who covers that cost. A free app costs its publisher money every month. The models from the [Idea Validation guide](../idea-validation/README.md#who-pays) apply: a subscription (for backup, say), someone else paying on behalf of users, or advertising. Advertising pays by using data about users, which sits badly with a privacy promise.

### Go, change or no-go {#go-no-go}

The business case is one page: the decision, the total cost and the cost per user per month, the pilot results against the criteria, the risks, and the alternatives. **"No" is a valid result**: if the app costs more than it is worth to anyone who would pay, saying so is good engineering, not a failure.

<quiz>
The beta ends: at most one tester a week experienced a crash, there were no incidents and no tester lost an entry, but only 24 of 40 testers (6 in 10) restored their entries on a second phone without help (the criterion was 32). What do you report?

- [ ] Success: the other results were very good, so overall it all balances out
- [ ] Change the criterion to 24 of 40, since that is what most betas reach
- [x] One criterion missed: report all results, propose fixes, client decides
- [ ] Nothing yet: run the beta again with new testers until it passes

Report honestly against the criteria agreed in advance, propose what could fix the miss (a clearer place for "Restore", for example), and let the client decide. Averaging, moving the target or repeating until it passes all make the beta meaningless and destroy trust in your next one.
</quiz>

---

## 7. Store Review and Rollout {#store-review}

<div class="stage-facts is-tool">
<span>Who</span><span><span class="sdlc-chip is-you">You</span> prepare · the <span class="sdlc-chip is-tool">stores</span> review</span>
<span>In</span><span>The go decision, the signed build, the product card, the data inventory</span>
<span>Out</span><span>A listing that passes review, and a gradual rollout to everyone</span>
</div>

### What the stores check

Store review is not only about crashes. The text and the data matter as much:

- **Claims.** The listing must describe what the app does, and no more. A claim the product card does not make is the fastest way to a rejection, and claims about health get extra scrutiny (Apple's Guideline 1.4.1).
- **Declarations.** Google Play asks **every** app for a health apps declaration in Play Console, including apps without health features, and for a content rating. Apple asks for an age rating.
- **Privacy labels.** Apple's *App Privacy* details and Google Play's *Data safety* section must match what the app collects. "Collect" means sending data off the phone, **including to your own server**. The exceptions are narrow: data processed only on the phone; on Google Play, data end-to-end encrypted so that you cannot read it; on the App Store, data discarded immediately after serving the request. Build the labels from your data inventory, not from memory.
- **Privacy policy.** Every app needs a link to a privacy policy, both in the store listing and inside the app, and it must say what the app collects and why.
- **Account deletion.** If the app lets people create an account, both stores require a way to delete it: Apple inside the app (Guideline 5.1.1(v)); Google Play inside the app **and** through a web link, given in the Data safety form.
- **Reviewer access.** If the app has a login, give App Review a working demo account (Guideline 2.1(a)), and give Google Play's reviewers sign-in details in Play Console. Fill the demo account with invented data, and keep the server running during review.
- **Platform and developer rules.** Each store raises its technical minimums every year, and now also asks who you are, as a developer and as a business. The current list is in the box below; check it again on the day you release.

??? info "Platform and developer rules, as of December 2026"
    - **Google Play target level.** Since 31 August 2026, new apps and updates have had to target Android 16 (API level 36), with lower levels for some device types such as Wear OS and Android TV.
    - **Xcode and iOS SDK.** Since 28 April 2026, App Store Connect has accepted only uploads built with Xcode 26 and the iOS 26 SDK.
    - **Privacy manifests.** App Store Connect rejects apps that use certain "required reason" APIs, including through packages, without declaring the reason in a privacy manifest (`PrivacyInfo.xcprivacy`); packages on Apple's list of common SDKs, Flutter itself among them, ship their own.
    - **Trader status.** Under the Digital Services Act (enforced by Apple since 17 February 2025), Apple removes apps from its EU storefronts if the developer has not declared whether they are a **trader**, and shows a trader's contact details on the product page. Google Play asks every developer account to declare trader status under EEA and UK consumer law: new accounts when they are created, existing accounts by 1 February 2027. Without the declaration, Google may block updates and remove apps from Google Play. Whether you count as a trader is a legal question; for a course project, ask before you publish.
    - **Android developer verification.** Since 30 September 2026, certified Android devices in Brazil, Indonesia, Singapore and Thailand have installed apps from Google Play and some other app stores only if the developer is verified. Google plans to extend verification to all countries in 2027, and offers free limited-distribution accounts for students and hobbyists, for installing apps on a small number of devices (up to 50 at the time of writing). Installing over USB with `adb` keeps working, and Google has announced a one-time "advanced flow" for experienced users who choose to install apps from unverified developers.

```scene
Tuesday: the review
other App Review: Your app's privacy information in App Store Connect says "Data Not Collected", but the app sends user-entered content to your server. Please update your App Privacy responses so that they are accurate.
you You: Apple's labels were filled in from memory for this submission. 🙈 Rebuilding them from the data inventory, the way we did Google's Data safety form before the beta.
client Ola: So the inventory was right all along, and we just didn't use it.
```

### Writing the listing {#listing}

The listing is the first thing people read, and reviewers check it against the app. Write it from the product card, then check every sentence against the card again:

| Field | What goes in | Watch out for |
|---|---|---|
| Name, subtitle or short description | what the app is, in a few words | both stores allow only a few dozen characters |
| Description | what the app does, for whom, what it does not do, how data is handled | every sentence is a promise ([Product Discovery, section 3](../product-discovery/README.md#promises)) |
| Screenshots | the main tasks, on real screens | invented data only; nothing the build cannot do |
| Category | where people will look for it | a category is a claim too: "Lifestyle", not "Medical" |
| Privacy policy, support contact | a link that works, an address someone reads | both are checked in review |

```text title="Store listing, draft (illustrative)"
Name          Mood Tracker: private journal
Subtitle      How you feel, in ten seconds
Description   Record how you feel on a scale from 1 to 10, add a note if you
              like, and see how your week went at a glance. Your entries stay
              on your phone. If you turn on backup, they are stored on our
              server and you can delete them, with your account, at any time.
              Mood Tracker is a journal: it does not interpret your entries or
              give advice.
Category      Lifestyle
```

After launch, answer reviews briefly and politely, and never ask for personal details in public: point people to the support address. A review that describes a bug goes into the issue tracker like any other report.

### Rolling out gradually

Roll an update out in steps, so that a bad build reaches only a few people:

- on Google Play, a **staged rollout** sends an update to a share of users that you raise over time, and you can halt it (staged rollouts are for updates, not for a first release);
- on the App Store, a **phased release** spreads an update over 7 days to users with automatic updates, and you can pause it.

Developer accounts cost money: Apple's Developer Program is 99 USD per membership year, and Google Play has a one-off registration fee of 25 USD. Check the current prices before you budget.

<span id="release-checklist"></span>

<div class="pg-widget" markdown>

**Before the build goes to users**

- [ ] Tested as a **release** build, on real phones: an older Android phone and, if you target iOS, a small iPhone
- [ ] Large text and screen reader labels checked; dark mode readable
- [ ] Only the permissions the app really needs
- [ ] No debug settings, test accounts or cleartext traffic left in the build
- [ ] Crash reporting sends no entry content
- [ ] Store screenshots made with invented data only
- [ ] Store text within the product card; declarations and privacy labels match the data inventory
- [ ] A privacy policy, linked from the listing and inside the app, that matches the data inventory
- [ ] Account deletion works in the app, and through the web link for Google Play
- [ ] A demo account with invented data for the reviewers of both stores
- [ ] Version and build number visible in the app; release notes written
- [ ] A date in the calendar for the next build, before anything expires

</div>

<quiz>
Your privacy labels say the app collects "no data", because entries go only to the studio's own server, not to third parties. Is that right?

- [ ] Right: only data sent to third parties counts as collected for labels
- [x] Wrong: data sent off the phone to your own server counts as collected
- [ ] Right: the data stays with the studio, so nobody else collects it
- [ ] Wrong, but it hardly matters: the stores rarely check the labels

Both stores define "collecting" as sending data off the device, whether to you or to a third party, with narrow exceptions. A wrong label is a policy violation and a broken promise to users: build it from evidence, like code.
</quiz>

---

## 8. After Launch {#after-launch}

<div class="stage-facts is-client">
<span>Who</span><span>The <span class="sdlc-chip is-client">client</span>, <span class="sdlc-chip is-you">you</span> and the <span class="sdlc-chip is-tool">outside world</span></span>
<span>In</span><span>Feedback, incidents, platform and package updates</span>
<span>Out</span><span>A monitoring log, updates, reports when required, a plan for the end</span>
</div>

Launch is the start of the work, not the end.

### Running the app in the field {#field}

After launch, you see the app only through what it reports. Decide before the release what you will monitor, and where:

- **Crashes and freezes.** Google Play Console shows crash and "app not responding" (ANR) rates in **Android vitals**, and Google Play shows an app to fewer people when those rates exceed its bad-behaviour thresholds. App Store Connect and Xcode's Organizer show crash reports from TestFlight testers and from users who share analytics. A crash-reporting SDK, such as Firebase Crashlytics or Sentry, gives more detail, but it is another processor: configure it to send no entry content, and add it to the data inventory and the privacy labels.
- **Which versions are out there.** People update late, or never. Decide on the oldest Android and iOS versions you will support, and test on them. Flutter sets the floor and raises it over time: in Flutter 3.50, the current stable release in December 2026, it is Android 7.0 (API level 24) and iOS 15. Check the Flutter version your team pinned; your packages may raise the floor further.
- **Old apps, new server.** The server must keep supporting every app version that is still installed. Add fields instead of renaming them, version the API when you must make a breaking change, and give the app a way to ask for an update: the server reports the oldest app version it still accepts.
- **Stopping a bad release.** Halt the staged rollout on Google Play or pause the phased release on the App Store, and switch the broken feature off with a server-side flag while the fix goes through review.

These are the sources that measured the beta's crash criterion; after the rollout they cover every user who shares diagnostics. Alongside them are Tomek's emails about lost entries, where the goal was under one a week.

### Incidents

Something will go wrong: a bug, a lost phone, a leaked log. What matters is that you know **in advance** who does what. For every app with personal data, the controller must report a personal-data breach to the supervisory authority without undue delay and, where feasible, within **72 hours** of becoming aware of it, unless the breach is unlikely to put people at risk (GDPR Article 33). Sometimes the people affected must be told as well.

Security incidents bring a second duty. Under the EU **Cyber Resilience Act**, makers of software supplied commercially (which can include a free app with ads, or one that requires personal data it does not need) have had to report actively exploited vulnerabilities and severe incidents since 11 September 2026, and will have to provide security updates from 11 December 2027; whether your app is in scope is a question for the publisher and an expert.

Write down who spots an incident, who decides, who reports it, and who can be reached on a Friday evening. Then update the risk table: every incident is a hazard you now know about.

### Updates never stop

!!! question "You change nothing in the Mood Tracker for a year. Does it keep working as it is?"
    ??? success "Our answer"
        Probably not. In a year, Android and iOS get new versions, and Google Play raises the target API level it requires for updates. Packages get security fixes, some of which you must apply. TestFlight builds expire. The backend's dependencies age too. An app with nobody looking after it slowly stops working, or becomes unsafe. Budget for upkeep in the business case.

- **Platforms:** new Android and iOS versions, new store rules, the annual increase in Google Play's target API level.
- **Packages:** follow security advisories, update deliberately, run the full quality gate and tests, and update the list of packages.
- **Your own toolchain:** pinned Flutter, Dart and Python versions, so that a build in six months is the same build.

### Which changes need a new check?

```sorter
title: After launch, the studio asks for changes. Which ones need a new look at the product card and the data inventory?
bin: check | New check: promises and data | you
bin: normal | Normal change process | tool
- normal | A new colour theme | It changes how the app looks, not what it does with data or what it promises.
- check | An analytics package to measure how many users come back | A new flow of data to another company: the data inventory, the privacy labels and possibly user consent change.
- normal | Updating a package to fix a security vulnerability | A normal change, though not a small one: update the package list, run all tests and write release notes.
- check | A new store description written by the marketing team | The listing states the promise. New text can make a new promise, or a claim with legal weight.
- check | An "AI coach" that suggests what to do when the weekly mood is low | Advice based on what someone entered: a new promise, a new data flow, and possibly a health claim.
- check | A weekly email with the user's average mood | Sensitive data leaves the app by email: a new data flow and a new promise.
```

### Measuring without leaking {#measuring}

Product teams measure everything: activation, retention, funnels, A/B tests, even session recordings. Most of the usual tools send what happens in the app to another company, and session recordings can capture what people type. Measure what you need for the decision with the least possible data: aggregated counts on your own server, with no entry content, agreed with the controller and shown in the privacy labels. In the EU, storing or reading identifiers on the phone for analytics usually needs the user's consent.

Take the question from the Product Discovery guide: does anyone open the weekly card? One answer that fits the promise: the server counts how many times the card is opened each day by users with backup turned on, storing no entries and no user IDs, and the privacy labels state this. For users without backup, ask in the beta's check-in calls instead.

### The end of the product's life

Products end: the studio closes, the app is replaced, the backend is retired. Decide early, with the controller, what happens then:

<div class="pg-widget" markdown>

**End-of-life plan**

- [ ] Users told in advance, with a way to export their entries
- [ ] The data deleted (how, with proof) or handed over (to whom, on what terms)
- [ ] The app removed from the stores, on a date users were told
- [ ] The server and backups shut down; keys revoked; access removed
- [ ] The release file archived, so that questions can still be answered later

</div>

<quiz>
Four months after launch, a user reports that the app briefly showed another user's entries. What comes first?

- [x] Tell the controller at once, to meet the 72-hour breach deadline
- [ ] Fix the bug quickly, release a new build, then tell the controller
- [ ] Ask the coding agent whether this counts as a personal-data breach
- [ ] Wait for a second report, to be sure it was not a one-off glitch

Seeing someone else's notes is a possible personal-data breach. Whether to report it is the controller's call, within 72 hours of becoming aware; your job is to tell them at once, preserve the evidence, and then fix and test. Waiting risks missing the deadline, and an agent cannot take that responsibility.
</quiz>

---

## What Your Team Delivers {#deliverables}

For the final project and presentation, include these in your repository, under `docs/release/` or next to the code they describe:

<div class="pg-widget" markdown>

- [ ] **Product card and rules memo**: what the app does and promises, and which rules apply, with your reasons
- [ ] **Data inventory**, and users' rights actually working, including account deletion if your app has accounts (most project apps do)
- [ ] **Risk table and security check**: threats with controls and how each is checked; the API tested with two invented users
- [ ] **Release candidate**: a signed Android release build made by CI from a tag; optionally, if your team targets iOS (it needs a Mac), a release build running on a real iPhone; the release checklist ticked on real phones
- [ ] **Draft store listing, privacy labels and privacy policy**, built from the product card and the data inventory
- [ ] **Business case and pilot**: total cost of ownership with sources; a pilot with at least five of your client's users, criteria fixed in advance, and a short report against them
- [ ] **After-launch plan**, half a page: what you monitor, who handles incidents, the updates you expect, and your end-of-life plan

</div>

Publishing is optional and at your own cost. If your team does publish, even to a testing track, add the store's review result and the rollout details to the release file.

---

## Quick Quiz

<quiz>
A team builds a free app for splitting restaurant bills, with accounts, that also sends money between friends inside the app. Which rules does that bring in?

- [x] The GDPR for the accounts, and payment rules for moving money
- [ ] None in particular, because the app is free for everyone to download
- [ ] Only the stores' rules, because their review replaces any legal check
- [ ] Medical-device rules, because the app stores personal data

What the app does decides which rules apply: accounts bring personal data and the GDPR; moving money between users brings payment rules, and the stores' rules on payments. Being free changes neither, and storing personal data does not make anything a medical device.
</quiz>

<quiz>
The app lets users create an account. What do both app stores require?

- [ ] A login with an Apple or Google account, alongside email and password
- [x] A way to delete the account; Google Play also wants a web link
- [ ] Two-factor authentication for every account that stores personal data
- [ ] A confirmation email that checks each new address before first use

Apple's Guideline 5.1.1(v) requires deletion inside the app; Google Play requires it inside the app and through a web link given in the Data safety form. The GDPR's right to erasure points the same way.
</quiz>

<quiz>
A tester changes `/moods/17` to `/moods/18` in a request and sees another user's entry. Which risk from the OWASP API Security Top 10 is this?

- [ ] Broken authentication: the login should have been stronger
- [ ] Injection: the ID in the address was not escaped properly
- [x] Broken object level authorization: no check of who owns entry 18
- [ ] Security misconfiguration: the server's settings are too open

The tester was logged in correctly, and the ID is a plain number, so neither authentication nor injection is the problem. The server never checked whether entry 18 belongs to the user asking: API1:2023, the first risk on the list. Test it with two invented users.
</quiz>

<quiz>
Where may the server's JWT secret be stored?

- [ ] In a `--dart-define` value, because then it is not in the source code
- [ ] In an encrypted asset file inside the app, with the key in the code
- [ ] In the app, as long as the release build is obfuscated
- [x] Only on the server, in its secret store, never in the app

Anything shipped inside an app can be extracted by anyone who has the app. Secrets stay on the server.
</quiz>

<quiz>
Halfway through a beta, 20 of 40 testers have restored their entries without help. The team proposes to change the criterion from 32 to "half the testers". What is the problem?

- [ ] None: halfway through is a good time to make the criteria more realistic
- [ ] Criteria may change, but only if the testers agree to the new ones
- [x] Moving the target after seeing the data lets any result look like success
- [ ] The new criterion is fine, but it should be 21 to be on the safe side

Criteria fixed in advance are what make a pilot an honest test. If the target moves after the data comes in, the pilot can no longer say no. Report the result against the agreed criterion, and propose a fix; the client decides.
</quiz>

<quiz>
Two options for one year. A costs 20,000 PLN to build and 500 PLN a month to run; B costs 8,000 PLN to build and 2,000 PLN a month. Which is cheaper over the year?

- [ ] B, because it costs 12,000 PLN less to build, which decides it
- [x] A, by about 6,000 PLN over the year, once running costs count
- [ ] Both cost the same, because running costs even out over a year
- [ ] B, because running costs usually fall in the months after launch

A costs 20,000 + 12 × 500 = 26,000 PLN; B costs 8,000 + 12 × 2,000 = 32,000 PLN. Over two years the gap grows to 24,000 PLN. The build is the visible part; the running costs decide.
</quiz>

---

## Sources

Store rules and EU law change. These were checked on 7 December 2026; check them again before a real launch.

- Regulation (EU) 2016/679 (GDPR), Articles 8, 9, 33 and 35: [eur-lex.europa.eu](https://eur-lex.europa.eu/eli/reg/2016/679/oj)
- UODO, the Polish data protection authority: [uodo.gov.pl](https://uodo.gov.pl/)
- Directive (EU) 2019/882, the European Accessibility Act: [eur-lex.europa.eu](https://eur-lex.europa.eu/eli/dir/2019/882/oj)
- Regulation (EU) 2024/1689, the AI Act, Articles 50 and 113: [eur-lex.europa.eu](https://eur-lex.europa.eu/eli/reg/2024/1689/oj)
- Apple, *App Review Guidelines* (1.4.1, 5.1.1(v)): [developer.apple.com](https://developer.apple.com/app-store/review/guidelines/)
- Apple, *Offering account deletion in your app*: [developer.apple.com](https://developer.apple.com/support/offering-account-deletion-in-your-app/)
- Apple, *App privacy details on the App Store*: [developer.apple.com](https://developer.apple.com/app-store/app-privacy-details/)
- Apple, *TestFlight overview*: [developer.apple.com](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview)
- Apple, *Release a version update in phases*: [developer.apple.com](https://developer.apple.com/help/app-store-connect/update-your-app/release-a-version-update-in-phases)
- Apple, *Enrollment* (programme fee): [developer.apple.com](https://developer.apple.com/support/enrollment/)
- Google Play, *Target API level requirements*: [support.google.com](https://support.google.com/googleplay/android-developer/answer/11926878)
- Google Play, *App testing requirements for new personal developer accounts*: [support.google.com](https://support.google.com/googleplay/android-developer/answer/14151465)
- Google Play, *Understanding Google Play's app account deletion requirements*: [support.google.com](https://support.google.com/googleplay/android-developer/answer/13327111)
- Google Play, *Provide information for Google Play's Data safety section*: [support.google.com](https://support.google.com/googleplay/android-developer/answer/10787469)
- Google Play, *Health apps declaration*: [support.google.com](https://support.google.com/googleplay/android-developer/answer/14738291)
- Google Play, *Release app updates with staged rollouts*: [support.google.com](https://support.google.com/googleplay/android-developer/answer/6346149)
- Google Play, *Registration fee*: [support.google.com](https://support.google.com/googleplay/android-developer/answer/6112435)
- OWASP, *Mobile Application Security Verification Standard (MASVS)*: [mas.owasp.org](https://mas.owasp.org/MASVS/)
- OWASP, *API Security Top 10, 2023*: [owasp.org](https://owasp.org/API-Security/editions/2023/en/0x11-t10/)
- Microsoft, *STRIDE threat categories*: [learn.microsoft.com](https://learn.microsoft.com/en-us/azure/security/develop/threat-modeling-tool-threats)
- KU Leuven DistriNet, *LINDDUN privacy threat types*: [linddun.org](https://linddun.org/threat-types/)
- Regulation (EU) 2024/2847, the Cyber Resilience Act: [eur-lex.europa.eu](https://eur-lex.europa.eu/eli/reg/2024/2847/oj); European Commission overview: [digital-strategy.ec.europa.eu](https://digital-strategy.ec.europa.eu/en/policies/cyber-resilience-act)
- Apple, *Upcoming requirements* (SDK minimums, trader status): [developer.apple.com](https://developer.apple.com/news/upcoming-requirements/)
- Apple, *Describing use of required reason API*: [developer.apple.com](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)
- Apple, *About your developer account* (free provisioning): [developer.apple.com](https://developer.apple.com/help/account/basics/about-your-developer-account)
- Google Play, *Trader status declaration*: [support.google.com](https://support.google.com/googleplay/android-developer/answer/17594752)
- Android, *Developer verification*: [developer.android.com](https://developer.android.com/developer-verification)
- Google Play, *Use Play App Signing*: [support.google.com](https://support.google.com/googleplay/android-developer/answer/9842756)
- Google Play, *Monitor your app's technical quality with Android vitals*: [support.google.com](https://support.google.com/googleplay/android-developer/answer/9844486)
- Flutter, *Supported deployment platforms*: [docs.flutter.dev](https://docs.flutter.dev/reference/supported-platforms); *Build and release an Android app*: [docs.flutter.dev](https://docs.flutter.dev/deployment/android); *Build and release an iOS app*: [docs.flutter.dev](https://docs.flutter.dev/deployment/ios); *Flavors*: [docs.flutter.dev](https://docs.flutter.dev/deployment/flavors)
