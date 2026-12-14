# AI Tools Policy

**Course:** Multiplatform Mobile Software Engineering in Practice

This policy says when you may use AI tools, and how. It depends on the kind of work, not on the week:

| Work | AI coding tools |
|---|---|
| Labs 1–3 and assignments A1–A3 | **Not allowed** (independent work) |
| From Lab 4: parts a lab marks as independent work | **Not allowed** |
| From Lab 4: parts a lab marks as agent-assisted, and the team project | **Allowed**, under the four rules below |
| Sprint retrospectives, peer evaluations, interview notes and other evidence about people | **Not allowed** to write them (see Rule 4) |

The course supports two coding agents: **GitHub Copilot** (free for students verified through GitHub Education) and **Mistral Vibe** (free plan with a limited number of coding sessions). The rules apply to any AI tool you use, including chat assistants.

---

## 1. Independent Work: No AI Coding Tools

Labs 1–3, assignments A1–A3, and any lab part marked as independent work are done **without AI coding assistants** (GitHub Copilot, Mistral Vibe, ChatGPT, Claude, Gemini, Cursor or similar tools).

### Why

The first labs build foundations: the terminal, Git, Dart and your first Flutter screens. These skills need practice: typing commands yourself, making mistakes and debugging them. Without that practice, you can produce code but struggle to debug, change or explain it when something goes wrong. In fields where software errors affect people, such as healthcare or finance, that matters even more.

By the end of Lab 3 you will have:

- used the core Git commands and the pull-request workflow yourself;
- written Dart code and a Flutter screen from scratch;
- started to build the debugging instincts that come from solving problems unaided.

The instructor may ask you to explain your code, or to change it without help.

---

## 2. Agent-Assisted Work: Four Rules

From Lab 4, a lab says which of its parts are agent-assisted. In those parts, and in your team project, you **may** use AI tools under four rules. The [Agentic SDLC guide](../guides/agentic-sdlc/README.md) (Guide 3) shows the workflow in detail: a written goal and acceptance criteria, a plan you approve, a diff you review, and checks you run yourself.

### Rule 1: The explain rule

> **Before you accept AI-generated code, make sure you can explain it. If you cannot, do not use it.**

AI tools can generate code that compiles but is wrong, insecure or unsuitable for your app. You are responsible for every line in your repository.

**In practice:**

- Read the plan before the agent starts, and the diff before you accept it.
- Ask for an explanation of anything you do not understand, and check it against the documentation.
- If the code uses a pattern or package you have not met, learn it before you merge.

### Rule 2: The teammate rule

> **Any teammate may ask "Why did you write it this way?" during code review. "The AI wrote it" is not an acceptable answer.**

If you cannot defend a piece of code in a pull-request review or a sprint review, you do not understand your own codebase. You cannot debug it, and your team cannot maintain it.

**In practice:**

- Before you open a pull request, make sure you can explain every function, widget and data flow it changes.
- In code reviews, ask genuine questions; do not just approve.
- If you realise you do not understand a section, rework it until you do.

### Rule 3: The attribution rule

> **When an AI tool contributed to a change, record it in the pull request description, together with the checks you ran.**

This is about transparency, not punishment: knowing which parts were AI-assisted tells reviewers where to look closely.

**In practice:**

- Use the pull-request template from Guide 3, or the one your lab gives: which agent you used, for what, what you changed in its output, and the results of `flutter analyze`, `flutter test` and your own run of the app.
- You do not need to record every autocomplete suggestion. The threshold: if you would not have written this code without the AI, record it.
- No full chat transcript is needed.

### Rule 4: The learning rule

> **Use AI to learn faster and to delegate work you understand, not to skip understanding.**

**Good use: a tutor, or a bounded task you specify and verify:**

- _"Explain the difference between `StatefulWidget` and `StatelessWidget` with an example."_
- _"I wrote this function but it throws a null error. Help me understand why."_
- An agent implements one issue with written acceptance criteria; you approve its plan, review the diff and run the checks yourself.

**Bad use: handing over the goal and accepting what comes back:**

- _"Build my whole app from this idea."_
- _"Generate the state management for my app."_ (no criteria, no plan review, code pasted in unread)
- _"Write my sprint retrospective"_ or _"Write my peer evaluation."_
- Presenting AI output as evidence about people: an AI persona or an invented interview is not user evidence ([Idea Validation](../guides/idea-validation/README.md), Guide 1).

---

## 3. Examples

### Good use

1. **Debugging help.** Your function that parses JSON from the course API throws a type error. You ask an AI tool to help you understand the mismatch, then fix the code yourself.

2. **Learning a new package.** You need local persistence and have not used `sqflite` before. You ask for an explanation of how it works, check it against the package documentation, then write or delegate the change with acceptance criteria you understand.

3. **Review before a pull request.** You ask an AI tool to look for common Flutter mistakes. It flags that you call `setState` after an `await` without checking `mounted`. You look up why that matters and fix it.

4. **A bounded delegation.** You write an issue with acceptance criteria for an empty-state message, let the agent propose a plan, correct one step, review the diff, and run `flutter analyze` and `flutter test` yourself before you merge.

### Bad use

1. **Wholesale feature generation.** You prompt _"Build me a complete mood dashboard with charts, data fetching and navigation"_ and paste the result in without reading it. At the sprint review, you cannot explain how the chart is drawn.

2. **Skipping understanding.** An agent writes your Riverpod providers. You have never used Riverpod, but the code compiles, so you merge it. A teammate asks why a screen watches a `NotifierProvider` rather than an `AsyncNotifierProvider`, and you cannot answer.

3. **Fabricating process artefacts.** You ask an AI tool to write your sprint retrospective, your peer evaluation or interview notes. These must record your real experience and real people; generated versions defeat their purpose.

4. **Ignoring the explain rule.** The agent moves work into a background isolate with `compute()`. You do not know what an isolate is, but the code works, so you merge it. Later a bug appears there and nobody in the team can debug it.

---

## 4. Consequences of Violation

The policy uses a **two-step** model.

### First violation: written warning

- The instructor has a private conversation with you.
- The violation is documented.
- You are asked to demonstrate your understanding of the code or artefact.
- No grade penalty is applied, but the incident is recorded.

### Second and later violations: grade reduction

- A deduction of **up to 10 percentage points** is applied to the relevant graded work (an individual assignment or the final project).
- In severe cases (for example, a whole feature was AI-generated and you cannot explain any of it), the affected assignment or project component may receive **zero**.
- The instructor may hold an **oral examination** on any submitted code to verify understanding.

### How violations are found

- At sprint reviews and the final presentation, the instructor asks targeted questions about code decisions and implementation details.
- Pull-request history and commit patterns are reviewed. A sudden large commit of sophisticated code from someone who previously contributed simpler work may be flagged.
- Peer evaluations may raise concerns about a teammate's understanding of their own contributions.

---

## Why This Policy Exists

AI tools can make you feel productive because code appears quickly, while the mental models you need for new problems, unfamiliar errors and design decisions do not grow. Apps that handle personal data, whether mood entries, health records or payments, need developers who understand what their software does and why.

This policy is not against AI. AI tools will be part of your professional toolkit. The aim is that you **direct** the tool rather than being directed by it, and the difference is understanding.

---

_If you are unsure whether a particular use of AI tools is allowed, ask the instructor before you go ahead. When in doubt, do the work yourself._
