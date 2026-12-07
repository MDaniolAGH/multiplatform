# Idea Validation: Is the Problem Worth Solving?

<!-- glossary-skip: record, provider -->

<div class="lab-meta" markdown>
<div class="lab-meta__row"><span class="lab-meta__label">Course</span> Multiplatform Mobile Software Engineering in Practice</div>
<div class="lab-meta__row"><span class="lab-meta__label">Type</span> Guide 1 of 4. Read it at the start of sprint 1, the discovery sprint, before your team chooses what to build</div>
<div class="lab-meta__row"><span class="lab-meta__label">Reading time</span> about 30 min, plus the exercises</div>
<div class="lab-meta__row"><span class="lab-meta__label">Leads to</span> <span>The <a href="../product-discovery/">Product Discovery guide</a>, for when somebody asks you to build something</span></div>
</div>

Many products fail because nobody needs them, not because the code is bad. A coding agent makes ideas, documents and prototypes cheap. Evidence that people need the product, and that someone will pay for it, is still expensive. This guide shows how to gather that evidence before the costly work begins.

It follows one fictional idea, a campus app, from a single message to a decision to continue or stop. At every step, it shows what AI does well and where it misleads you. All people, organisations and numbers are invented for teaching.

!!! abstract "Four guides, from idea to market"
    **Idea Validation** (is the problem worth solving?) → [Product Discovery](../product-discovery/README.md) (what exactly should we build?) → [Agentic SDLC](../agentic-sdlc/README.md) (build it with an agent) → [Launch to the Market](../launch/README.md) (put it in people's hands and keep it there). The other three follow one product, the Mood Tracker; this one follows a new idea, because the Mood Tracker already exists.

<div class="grid cards" markdown>

- :material-target:{ .lg .middle } **After reading, you can**

    ---

    - [ ] State a problem without naming a solution, and find out what people do about it today
    - [ ] Use an AI model as a sparring partner, and keep its invented facts, numbers and users out of your evidence
    - [ ] Ask about past behaviour instead of opinions, and identify who uses, chooses and pays for a product
    - [ ] Find the riskiest assumption and test it cheaply, with a stop criterion set in advance
    - [ ] Test a prototype with five people and report both what you learned and what you did not test

- :material-map-legend:{ .lg .middle } **How to read this guide**

    ---

    | Section | What it covers |
    |---|---|
    | 1–2 | The problem, and AI as a sparring partner |
    | 3–4 | Desk research, and conversations about past behaviour |
    | 5–6 | Who pays, and the business model on one page |
    | 7–8 | The riskiest assumption; stop, change or continue |
    | 9 | A prototype test with five people |
    | What your team delivers | The minimum for your project |

</div>

---

```scene
Tuesday 16 June, 22:10: a message from Kuba
other Kuba: Exam session again. Went to the library at 10, every group room "booked"… and half of them EMPTY 😤 You do apps, right? Someone should make an app that shows free rooms.
you You: Sounds like a real problem. Can I ask you a few questions next week? Not about apps, about what happened.
other Kuba: Sure. Bring coffee ☕
```

In an hour, a chatbot could give you a name, a logo, a feature list and a pitch deck. None of that would tell you whether the problem is common, who would pay to solve it, or whether the library would let you near its booking system. Finding those answers is what this guide is about.

| Who | In this story |
|---|---|
| **Kuba**, a second-year student | noticed the problem; would use the app |
| **Ms Nowak**, head of the library's reading rooms | runs the group study rooms; would choose a solution |
| **The library director** | would have to pay from the library's budget |
| **University IT** | runs the room-booking system and student login |
| **A chatbot** | fast, fluent, eager to please |

## 1. Problem First, Not an App {#problem}

"An app that shows free rooms" is a solution. Before you can judge it, write down the problem it is meant to solve: who has it, what goes wrong, when, what it costs, and what people do about it today.

```text title="Problem statement, first version"
Who        students who need a group study room, and the staff who manage the rooms
What       rooms show as booked but stand empty; students cannot find a free one
When       in the exam session, mostly 10:00–16:00
Cost       students lose time searching, or give up; staff answer the same
           question at the desk again and again
Today      the library's booking page, walking from room to room, asking at the desk
Evidence   one student's story, so far
```

The last line matters most. At this point, the whole statement is a hypothesis.

Clayton Christensen's *jobs to be done* framework is a useful way to think about this: people "hire" a product to make progress in their situation. Kuba's job is *get two quiet hours with my group before the exam*. Ms Nowak's job is *share the rooms fairly, with as little desk work as possible*. Neither of them has the job *use an app*. If walking round the floor does the job well enough, walking is your competitor.

```sorter
title: A problem, or a solution in disguise?
intro: A solution in disguise names the answer before the question. Sort each sentence.
bin: problem | Problem | client
bin: solution | Solution in disguise | agent
- solution | Students need an app that shows free study rooms. | It names the answer. Ask instead: what goes wrong for them without it?
- problem | Group rooms are booked for three hours and used for forty minutes. | Who, what and when, and you can count it.
- solution | The university needs a smart campus platform. | A product category, not a problem. Nobody wakes up needing a platform.
- problem | In the exam session, staff answer "Is any room free?" many times a day. | A cost in time that you can observe and measure.
- problem | First-year students do not know that rooms can be booked online. | A problem, though still a guess until you hear it from students or see it happen.
- solution | Students need an AI assistant to plan their study time. | A technology looking for a use. Which decisions? Who makes them today?
```

AI is useful here to **widen** your thinking before you narrow it:

```text title="Prompt: widen before you narrow"
Here is my problem statement. List ten different ways to solve this problem,
including at least four without new software. Then list five reasons why the
problem might not be worth solving. Do not recommend anything.
```

## 2. AI as a Sparring Partner {#sparring}

A chatbot will happily develop any idea you give it. That is the danger. Models are tuned on human ratings, and people generally rate agreement highly. A 2023 study by Sharma and colleagues found that widely used assistants tend to tell users what matches their views, even when that is wrong. This is called **sycophancy**. If your question shows what you hope to hear, you will probably hear it.

!!! question "You ask a chatbot: "Is my app idea good?" It answers: "What a fantastic idea!" What have you learned about the idea?"
    ??? success "Our answer"
        Nothing. The answer reflects the question, not the library. Turn the model against the idea instead: ask it to imagine the idea has failed and explain why, to play a sceptical buyer, or to list what people already do today. Each of these gives you something you can check.

Compare three ways of asking. The answers are typical of what a model gives, written for this guide.

=== "The cheerleader (avoid)"

    ```text title="Prompt"
    Is my app idea good? An app that shows which group study rooms in the
    library are free right now.
    ```

    > *"What a great idea! Students everywhere struggle to find study space. You could add AI predictions of busy hours, gamification with badges for punctual students, and a social feature to find study partners…"*

    **What you can check:** nothing. It praises the idea and adds features.

=== "The pre-mortem"

    ```text title="Prompt"
    It is one year later and the free-room app has failed. Write the five most
    likely reasons, each one something I could check this month.
    ```

    > *"1. IT would not give access to the booking data. 2. The app showed rooms as free while people sat in them. 3. Students needed it two months a year and forgot about it in between. 4. Nobody paid for hosting after the first year. 5. The library changed its booking rules instead."*

    **What you can check:** all five. Each is something you can check with IT, the library or the data.

=== "The sceptical buyer"

    ```text title="Prompt"
    You are the library director. I am asking you to pay for this app.
    Ask me the ten hardest questions you would ask before saying yes.
    ```

    > *"What does this cost us per year, and from which budget? What does it do that our booking system does not? Who supports it when you graduate? Which student data does it touch, and has our data protection officer seen it?…"*

    **What you can check:** the questions a buyer will ask. Answer them before you meet one.

The pre-mortem is Gary Klein's technique: imagine the project has already failed and explain why. Klein uses it with teams before a project starts. With a model, it turns fluent text into a list of risks you can check.

| Good uses of AI at this stage | Bad uses |
|---|---|
| lists of alternatives | facts and numbers |
| counter-arguments | competitor names you have not checked |
| the questions a buyer would ask | predictions of what people will do |
| search terms in English and Polish | deciding whether to continue |
| a first draft of a canvas, to tear apart | |

## 3. Desk Research: What Is Already Known {#desk-research}

Before you talk to anyone, find out what is already known. Is the problem described anywhere? What does the library offer today? Who already sells something similar? Which rules apply? Research tools with web search can save you hours here. Treat everything they return as a **lead, not a fact**. Open the source and check who measured it, where and when. **No number without a source you have opened.**

| Question | Where to look | How AI helps |
|---|---|---|
| Is the problem known? | other universities' library reports, student union surveys, Google Scholar | search terms; summaries of sources **you have opened** |
| What do people do today? | the library itself, student forums and group chats | a list of alternatives to check |
| Who sells something similar? | room-booking products, app stores, other universities' websites, public tenders on the e-Zamówienia platform | candidate names; you open each website |
| Which rules apply? | the GDPR (logins, booking history), the university's IT and data protection rules | explaining terms; the [Launch guide](../launch/README.md#rules) has the process |
| What do users of similar apps complain about? | one- to three-star reviews of similar apps, in both stores | grouping reviews into themes, each with a quote you can verify |
| How big is it? | the university's own figures; Statistics Poland (GUS) for numbers of universities and students | the arithmetic, never the inputs |

Market size is often presented as **TAM, SAM and SOM**: the total market, the part you could serve, and the part you could realistically win soon. AI is very good at filling in the first one with a big number ("there are millions of students in Europe"). Buyers and investors care about the third one, and you can only work it out **bottom-up**, starting from one customer:

| Input | Value (illustrative) | Source |
|---|---|---|
| Group rooms in one library | 12 | library website; confirm with Ms Nowak |
| Price per room per month | 20 PLN | **assumption**: nobody has named a price |
| Revenue from one library per year | 12 × 20 × 12 = 2,880 PLN | arithmetic |
| Libraries you could sign in two years | 5 | **assumption** |
| What you could realistically win (SOM) | about 14,400 PLN a year | arithmetic |

The arithmetic is the easy part. Two of the three inputs have no source, and the result is small compared with the cost of building and running an app (try the [cost calculator](../launch/README.md#business-case) in the Launch guide). That is a finding, not a failure: it suggests this may belong inside an existing booking product, run as a free library tool, or need a different business model.

## 4. Talk to People: Past Behaviour, Not Opinions {#interviews}

Desk research tells you what is written down. Interviews tell you what actually happens. Rob Fitzpatrick's *The Mom Test* is a short book about one problem: people are polite, so when you ask about your idea, they tell you what you want to hear. The fix is to ask about their lives and about specific things that happened **in the past**. Do not ask about your idea or about the future.

```sorter
title: Keep the question, or rewrite it?
intro: Questions for students and library staff. Apply the Mom Test.
bin: keep | Keep | tool
bin: rewrite | Rewrite | audit
- rewrite | Would you use an app that shows free rooms? | About the future and about your idea: people say yes to be polite. Ask instead: "Tell me about the last time you looked for a room. What happened?"
- keep | When did you last look for a room, and what did you do when none was free? | A specific event in the past. The answer is behaviour, not opinion.
- rewrite | How much would you pay for it? | A guess about the future. Ask instead: "What do you use today, and what does it cost you, in time or money?"
- rewrite | Don't you think the booking page is terrible? | Leading: it tells them the answer you want. Ask: "How did you book last time?"
- keep | Who else in your group looked for a room that day? | Past and specific, and it points you to the next person to talk to.
```

Talk to people in every role from [section 5](#who-pays): students, library staff, the person who would pay, and the people who could block you (IT, the data protection officer). Teresa Torres recommends talking to customers continuously, in short weekly conversations rather than one big study. Keep going until you stop hearing new things.

```scene
A week later, Tuesday, 13:10: coffee with Ms Nowak at the library
you You: Tell me about the last day all the group rooms were booked. What happened?
other Ms Nowak: Yesterday. Fourteen people at the desk before noon. But the rooms weren't really full. People book three hours "just in case"; some never turn up, others leave after forty minutes, and nobody cancels: you can only cancel on the desktop page.
you You: How often does a booking end up empty?
other Ms Nowak: Honestly? I don't know. We record check-ins at the desk, so IT could count it. And to be fair, in March nobody needs the rooms at all.
```

Write down each insight with the quote it rests on, so anyone can check it and you notice when an insight has no quote at all:

```text title="docs/discovery/insights.md (excerpt, illustrative)"
Insight   Rooms are booked "just in case"; some are never used, others
          are left early; nobody cancels.
Quote     "People book three hours 'just in case'; some never turn up,
          others leave after forty minutes, and nobody cancels: you can
          only cancel on the desktop page." (head of reading rooms,
          interview 2026-06-23)
Changes   the problem: ghost bookings, not finding a room
Check     count them in the booking log (section 7)
```

One conversation changed two things. First, the problem may be **ghost bookings**, not finding a room. An app that shows "booked" rooms would not fix that, whereas a rule such as "a booking is released if nobody checks in within 15 minutes" might. Second, demand is **seasonal**, which affects who would pay for a year of hosting. Both findings are worth more than a hundred polite "yes, I would use it" answers.

!!! warning "Access, consent and personal data"
    Talking to staff about their work is an ordinary part of discovery. Surveys or recordings of students need the university's approval. Interview notes about identifiable people are personal data under the GDPR: leave out names and details you do not need, and keep the notes out of AI tools unless they are anonymised and your university allows the tool.

| | AI helps | Your job |
|---|---|---|
| Before | drafting the interview guide; checking your questions against the Mom Test; rehearsing with a role-play | choosing whom to ask and getting access |
| During | nothing | listening and asking about the last time it happened |
| After | grouping **anonymised** notes into themes | linking every theme to a quote; noticing what surprised you |

**Synthetic users** are chatbots asked to role-play your customers. They are useful for rehearsing an interview. They are not evidence. Nielsen Norman Group tested synthetic users against its own research with real people and found their answers shallow, overly positive and one-dimensional: much less useful than talking to real users, and unable to capture how real people differ.

## 5. Who Uses It, Who Chooses It, Who Pays {#who-pays}

In many consumer apps, one person downloads the app, decides it is worth it and pays. For many other products, these are different people, and still others can block the purchase without paying anything. A business model has to say who pays, and why it is worth it **to them**.

| Role | In the free-room idea | What they need to hear |
|---|---|---|
| **Uses** | students | it saves time in the exam session |
| **Chooses** | Ms Nowak, head of the reading rooms | fewer questions at the desk, rooms shared more fairly |
| **Pays** | the library director, from the library's budget | an annual cost that fits a budget line, and a better reason than "students like it" |
| **Can block** | University IT; the data protection officer | how you access the booking data, and which personal data you touch |

Other common models:

- **Advertising.** Users do not pay; advertisers do. That pulls the product towards collecting more data about its users, which has its own rules and its own cost in trust.
- **Business to business to consumer.** A company or university pays so its people can use the app, as in the example above.
- **Freemium and subscriptions.** A few users pay for everyone. The question becomes: what do they pay for, and how many of them are there?

## 6. The Business Model on One Page {#canvas}

Ash Maurya's **Lean Canvas** puts a business model on one page in nine boxes. It adapts Osterwalder and Pigneur's Business Model Canvas for products that do not exist yet. A chatbot can fill one in for you in ten seconds. That is exactly the problem: it looks finished, so it feels true. Compare the chatbot's first draft with the checked version.

=== "The chatbot's first draft"

    | Box | Draft |
    |---|---|
    | Problem | Students waste hours finding study space |
    | Customer segments | Every university student in Europe |
    | Unique value proposition | Real-time AI-powered room availability |
    | Solution | App with live occupancy, predictions, gamification |
    | Channels | App stores, social media, student ambassadors |
    | Revenue streams | Freemium subscription, university licences, ads |
    | Cost structure | Cloud hosting, development, marketing |
    | Key metrics | Downloads, daily active users |
    | Unfair advantage | First mover with AI |

    It reads like a real business. Not one box has a source, "every student in Europe" is not a segment anyone can sell to, and "AI-powered" and "first mover" are claims, not advantages.

=== "The checked version"

    | Box | Checked | Status |
    |---|---|---|
    | Problem | ghost bookings in the exam session; staff time at the desk | **assumption**, from one interview; to be counted from the log |
    | Customer segments | one library's reading rooms (chooses); its students (use) | **evidence** for one library |
    | Unique value proposition | "A free room when you need one, without asking at the desk" | **assumption** |
    | Solution | release unused bookings; show real availability | **assumption**; may need no app at all |
    | Channels | the library's website and desk; student group chats | **assumption** |
    | Revenue streams | unknown: who would pay, and how much? | **unknown** |
    | Cost structure | hosting, upkeep, support during the exam session | **assumption**; see the Launch guide |
    | Key metrics | share of bookings never used; questions at the desk per day | **unknown** until counted; the library's log has the data |
    | Unfair advantage | none yet | **unknown** |

If you use AI to draft a canvas, give it your notes and forbid it from filling in the gaps:

```text title="Prompt: a canvas from your notes only"
Fill in a Lean Canvas using only the interview notes below. Where the notes
say nothing, write "unknown" instead of guessing. After each box, mark it as
evidence (with the note it comes from), assumption, or unknown.
```

## 7. Test the Riskiest Assumption First {#riskiest-assumption}

An idea makes sense when it is **desirable** (people want it), **viable** (someone pays enough), **feasible** (you can build and run it) and **allowed** (the rules, the organisation and the law permit it). Every box of the canvas hides assumptions about these four areas. You cannot test them all at once, and you do not need to. David Bland and Alexander Osterwalder suggest mapping them: how bad would it be if an assumption were wrong, and how much evidence do you have today? Start with the assumptions that would kill the idea and have no evidence.

```amap
item: D | 1 | 0 | Ghost bookings (booked, never used) are a large share of exam-session bookings. | If the rooms are really full, showing free rooms solves nothing. So far it is one person's impression. | Ask IT for three weeks of bookings and desk check-ins, as totals only, with no names. A few days, and free.
item: D | 1 | 0 | Students will check their phone for free rooms before they walk to the library. | If they do not, nothing reaches them, and you have no data on this. | Concierge test: for two weeks, staff post the free rooms in a student group chat by hand, every hour. Count how many students come because of a post.
item: V | 1 | 0 | The library will pay for fewer empty bookings and less desk work. | Without a payer there is no product, however useful it is. | Ask what the current booking system costs and which budget pays for it. Then ask for a letter of intent with a price.
item: R | 1 | 0 | IT will let us read the booking data. | Without the data, the app can only guess. | One email to IT: how did the last supplier connect, and what would they need from us?
item: R | 1 | 1 | We can show which rooms are booked without showing who booked them. | There is some evidence: room status needs no names. The data protection officer should still confirm it. | List every field the app would show and check the list with the data protection officer before building.
item: F | 1 | 1 | We can build a first version in Flutter in one semester. | You have built the Mood Tracker, so you have evidence. Keep checking as the scope grows. | Time-box a thin slice: one floor, one list of rooms, one status.
item: D | 0 | 0 | Students prefer a native app to a web page. | A web page may be enough. Decide after the concierge test shows whether students look at anything. | Nothing yet.
item: F | 0 | 0 | Rooms can be fitted with sensors that detect people. | Expensive, and not needed for a first version: a check-in rule may do the same job. | Park it.
off: A "fake door" that takes money: a paid "priority booking" button for a feature that does not exist. Measuring clicks and then explaining is fine; charging people or collecting their data under a false promise is not.
off: Scraping the booking system, or using a friend's login to get the data.
off: Publishing who booked which room, to shame ghost bookers.
off: Pasting booking logs with names or student numbers into a chatbot to "analyse the problem".
```

The cheapest tests rarely need code:

- data the organisation already has;
- interviews;
- a **concierge** test, where you deliver the service by hand to a few people;
- a **Wizard of Oz** test, where a prototype looks automatic but a person runs it behind the scenes;
- a clickable prototype, shown to three to five people;
- a letter of intent, or a paid pilot.

**Feasible on a phone.** For a mobile app, "can we build it?" hides constraints you can check in an afternoon, before anyone promises a feature:

- **permissions** people must grant, and may refuse: notifications, location, camera;
- **background limits**: Android and iOS restrict what an app may do when it is not on screen, so "tell me when a room frees up" probably needs push notifications sent by a server;
- **offline use**: a library basement may have no signal;
- **store rules**: some features need a declaration or closer review (the [Launch guide](../launch/README.md#store-review) lists them).

Put each one on the map as an assumption, and test a risky one with a small spike of code, not by building the whole app.

## 8. Stop, Change or Continue {#stop-or-continue}

Before each test, write down what result would make you stop. Decide this **before** you see the data; otherwise, every result will look encouraging. Eric Ries calls this moment *pivot or persevere*: change part of the idea, or keep going. The Launch guide does the same with a [pilot's success criteria](../launch/README.md#pilot).

```text title="Stop criterion, written before the test"
Continue only if at least 1 in 5 exam-session bookings is never used
(three weeks of last winter's exam-session log, counted by IT, totals only).
```

The log comes back: **243 of 900** exam-session bookings (27%) were never used. The criterion is met, so you continue to the next assumption on the map: *students will check their phone for free rooms before they walk to the library.* The map suggests a concierge test, so you write its criterion first:

```text title="Stop criterion for the concierge test, written before it starts"
For the last two weeks of the exam session, staff post the free rooms in
the student group chat by hand, every hour. Continue only if at least 30
students a week say at the desk that a post sent them (tally kept by staff).
```

The tally: 41 students in the first week, 38 in the second. Students do look before they walk, at least at a group chat. Still untested: whether the library would pay (assumption 3) and whether IT would share the booking data (assumption 4). They go to the top of your list of questions for the first meeting with the library.

!!! question "And if the log had shown only 3% of bookings never used, with most booked hours genuinely full? What then?"
    ??? success "Our answer"
        Stop, or change direction, before writing any code. The real problem may be that there are **too few rooms**, which is not a software problem. A few days of checking cost almost nothing; building would have cost a semester. Another library might show a different picture, and first-year students not knowing about online booking might be a better problem to solve. Do not go looking for people who will say the problem is bigger: the log is better evidence than more opinions.

## 9. Prototype and Test with Five People {#prototype-test}

Students will look. Money and data wait for the meeting with the library; meanwhile, the next question is whether students can **use** what you would build: can they find a free room on a screen quickly and without help? That is a usability question, and you can test it in a day or two without writing the real app. Build only what the test needs:

| Prototype | Answers | Effort |
|---|---|---|
| Paper sketches of three to five screens | Do people understand the idea at all? | an hour |
| A clickable mock-up in a design tool, such as Figma | Can people find their way through a task? | a day |
| A throwaway Flutter or web mock-up with invented data | Does it work in the hand, on a real phone? | a day or two |

Then run a short **usability test**:

1. **Write two or three tasks** from real situations, without naming buttons: *"It is 11:00 and you need a room for four people. Find one"* rather than *"Tap Search"*.
2. **Find five people** from the group who would use it. Jakob Nielsen's rule of thumb: a test with five users finds about 85% of the usability problems, so three rounds of five, with fixes in between, teach you more than one round of fifteen.
3. **Ask them to think aloud** while they do the task. Do not help and do not explain: when someone is stuck, ask what they expected to find, and wait.
4. **Write down what they did**, not what you think it means: where they hesitated, what they tapped first, where they gave up, and their own words.
5. **Count afterwards**: how many people finished each task without help? Which three problems came up most often?

```scene
Thursday, 12:30: the paper prototype, in the library
other Student 3: So the green rooms are free, and grey is booked? What does striped mean?
you You: What would you expect it to mean?
other Student 3: No idea. Honestly, I'd just walk upstairs and look.
you You: (notes: "striped" not understood, 3 of 3 so far; prefers walking: ask why at the end)
```

After five sessions: four of five found a free room without help; three of five did not understand the striped rooms; two said they would rather walk. You change the legend and test again with five more people. Walking stays on the list as a competitor.

An agent can help you draft the tasks and turn your notes into a table. It cannot watch people for you, and it must never invent what they did. Report what you learned **and what you did not test**: a usability test tells you whether people can understand and use the screens, not whether they want the product (that was the concierge test), and not whether the real app will be fast, reliable or secure. Throw the prototype away afterwards. It has no architecture, tests or review, so it is never the starting point for the real code.

<div class="pg-widget" markdown>

**Before you write a line of code**

- [ ] I can state the problem without naming a solution.
- [ ] I have heard specific past examples of it from users and from the person who would choose it.
- [ ] I know who uses it, who chooses it and who pays, and the payer has said more than "nice idea".
- [ ] Every number in my estimate has a source I opened, or is marked as an assumption.
- [ ] I know my riskiest assumption and the cheapest test for it, and I set the stop criterion before testing.
- [ ] No personal data from interviews or logs has gone into an AI tool.

</div>

---

## What Your Team Delivers {#deliverables}

Sprint 1 is the **discovery sprint**: your team decides what to build, and building starts in sprint 2. By the sprint 1 review, have these in your repository, for example in `docs/discovery/`, together with the deliverables from the [Product Discovery guide](../product-discovery/README.md#deliverables), and summarise them in the one-page [project proposal](../../templates/project-proposal/PROPOSAL_TEMPLATE.md):

<div class="pg-widget" markdown>

- [ ] **Problem statement**: who, what, when, what it costs, what people do today, and the evidence so far
- [ ] **Notes from at least five conversations** about real past events, covering users and the person who chooses, anonymised, with every insight linked to a quote
- [ ] **Who uses, chooses and pays**, and who could block you
- [ ] **Assumption map**: the riskiest assumption, its cheapest test, and the stop criterion, written before the test
- [ ] **One test of your riskiest open assumption that you can finish within the sprint** (days, not weeks): the stop criterion written before it, the result, and your decision (stop, change or continue); if the assumption is about a screen, a usability test with five people

</div>

If you continue, these documents are what you bring to the first meeting with your client, where the [Product Discovery guide](../product-discovery/README.md) takes over. If you stop, that is a valid result, not a failure: report it at the sprint 1 review with its evidence, and bring the idea you will test next.

---

## Quick Quiz

<quiz>
You ask a chatbot whether your app idea is good, and it is enthusiastic. What is the most useful next prompt?

- [ ] "Are you sure? Be completely honest with me this time."
- [ ] "Write a ten-slide pitch deck for this idea, for investors."
- [x] "Imagine the app failed. List five reasons I can check now."
- [ ] "Rate the idea from 1 to 10 and explain your score in detail."

A model tends to say what it thinks you want to hear. A pre-mortem turns its fluency into a list of risks you can check. "Are you sure?" only signals doubt, so the model may simply switch sides; a score or a pitch deck gives you nothing to check.
</quiz>

<quiz>
A team wants to build an app for sharing rides to a ski resort. Which interview question follows the Mom Test?

- [x] How did you get to the mountains last time, and how did it go?
- [ ] Would you use an app that matches you with drivers to the resort?
- [ ] How much would you pay per trip for a reliable shared ride?
- [ ] Wouldn't it be easier if all the drivers were in one place?

Ask about a specific event in the past, not about your idea or the future. The others invite polite answers, guesses, or the answer you want to hear.
</quiz>

<quiz>
You ask a chatbot to role-play 20 students, and 18 of them say they would love your app. What does this tell you?

- [ ] About 90% of real students will probably use the app
- [ ] Students want it, though you should still check the price
- [ ] The other two students need a different version of it
- [x] Nothing about real students; use it to rehearse interviews

The "students" are one model writing plausible text: there is no population behind the percentage. Synthetic users give shallow, overly positive answers. Use them to practise your questions, then talk to real people.
</quiz>

<quiz>
In a usability test, a participant cannot find the list of free rooms and asks you where it is. What do you do?

- [ ] Show them where it is, so that the rest of the test can continue
- [x] Ask where they expected to find it, note the answer, and wait
- [ ] Explain how the app is meant to work, then start the task again
- [ ] End the session, because this participant is clearly not typical

Being stuck is the finding. Helping or explaining hides it, and one stuck participant is exactly what the test is for. Note where they looked and what they expected, then let them carry on or give up.
</quiz>

<quiz>
The ride-sharing team plans a concierge test: for two weeks they match drivers and passengers by hand in a group chat. Which stop criterion should they write down first?

- [ ] Stop if fewer than 3 of the 5 team members still like the idea after 2 weeks
- [ ] Stop if more than half of the 20 people in the chat say they dislike it
- [ ] Stop if a chatbot rates the two weeks of chat logs below 6 out of 10
- [x] Stop if fewer than 10 rides are shared in 2 weeks, counted in the chat

A useful criterion measures what people **do**, with a threshold and a source, and is fixed before anyone sees the data. The team's feelings, people's opinions and a chatbot's score all have numbers too, but none of them measures whether anyone shares a ride.
</quiz>

---

## Sources

- Eric Ries, *The Lean Startup* (2011).
- Ash Maurya, *Running Lean*, 3rd ed. (2022).
- Alexander Osterwalder and Yves Pigneur, *Business Model Generation* (2010).
- David J. Bland and Alexander Osterwalder, *Testing Business Ideas* (2019).
- Rob Fitzpatrick, *The Mom Test* (2013).
- Teresa Torres, *Continuous Discovery Habits* (2021).
- Clayton M. Christensen et al., "Know Your Customers' 'Jobs to Be Done'", *Harvard Business Review* (2016).
- Gary Klein, "Performing a Project Premortem", *Harvard Business Review* (2007).
- Mrinank Sharma et al., *Towards Understanding Sycophancy in Language Models* (2023): [arxiv.org/abs/2310.13548](https://arxiv.org/abs/2310.13548)
- Maria Rosala and Kate Moran, *Synthetic Users: If, When, and How to Use AI-Generated "Research"*, Nielsen Norman Group (2024): [nngroup.com](https://www.nngroup.com/articles/synthetic-users/)
- Jakob Nielsen, *Why You Only Need to Test with 5 Users*, Nielsen Norman Group (2000): [nngroup.com](https://www.nngroup.com/articles/why-you-only-need-to-test-with-5-users/)
