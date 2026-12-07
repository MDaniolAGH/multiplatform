# Project Proposal: Multiplatform Mobile Software Engineering in Practice

> **Instructions:** Sprint 1 is the **discovery sprint**: your team decides what to build, and building starts in sprint 2. This proposal is the one-page summary of that sprint. Fill in every section in a few lines, and link to the documents in your repository for the details (`docs/discovery/` and `docs/`, as described in the Idea Validation and Product Discovery guides). Copy this file from the course repository (`templates/project-proposal/PROPOSAL_TEMPLATE.md`) into your team's repository as `docs/proposal.md`, and fill it in by the sprint 1 review. The proposal is not graded: your team gets feedback on it at the review.

---

## Project Name

_[Your project name here]_

---

## Team Members

| # | Full Name | GitHub Username | Role |
|---|-----------|-----------------|------|
| 1 |           |                 | _e.g. Lead Developer_ |
| 2 |           |                 | _e.g. UI/UX & Frontend_ |
| 3 |           |                 | _e.g. Backend & API Integration_ |
| 4 |           |                 | _e.g. Testing & Documentation (optional 4th member)_ |

---

## Client

_Who is your client: a real person outside your team who has the problem (for example, someone from a student club, a small business, a lecturer or a library)? Name their role and organisation, and say when you met them and when you will check in after each sprint. If nobody was available, say which team member plays the client, and confirm that they answer only from your interview notes. Link to your client log (`docs/client-log.md`)._

| Client (role, organisation) | First meeting (date) | Check-ins |
|---|---|---|
| | | |

---

## Problem Statement

_State the problem without naming a solution: who has it, what goes wrong, when, what it costs, and what people do about it today. (3–5 lines; link to your problem statement.)_

---

## Evidence So Far

_What did you learn in sprint 1, and how do you know? Link every line to its document._

| | Summary | Link |
|---|---|---|
| Conversations | _How many and with which roles; the insight that changed your view most, with its quote_ | `docs/discovery/insights.md` |
| Riskiest assumption | _The assumption that would kill the idea if it were wrong_ | the assumption map in `docs/discovery/` |
| Test and stop criterion | _How you tested it, and the criterion you wrote before the test_ | |
| Result and decision | _The result, and your decision: continue, change or stop_ | |
| Still open | _Assumptions you have not tested yet, and when you will test them_ | |

---

## Who Uses, Chooses and Pays

| Role | Who in your project | What they need to hear |
|---|---|---|
| Uses | | |
| Chooses | | |
| Pays | | |
| Could block | _e.g. an IT department, a data protection officer_ | |
| Affected, not paying | _e.g. people who share a device with a user, or staff who answer users' questions_ | |

---

## What the App Promises

_Your product card, in four lines, confirmed by your client (`docs/product.md`). All later text, from the README to a store listing, must stay within it._

```text
For whom      
Situation     
Action        
Promise       
Quote         "…" (source, client-log date)
```

---

## Decision and Recommendation

_What your client had to decide, the options you compared and what you recommended. Link to `docs/decision.md`, your options table and `docs/recommendation.md`._

| | Summary |
|---|---|
| Decision | _Who decides between which options, by when, within which limits_ |
| Options compared | _At least one without new software, and the hard limit that ruled out each rejected option_ |
| Recommendation | _One sentence, and the client's answer with its client-log date_ |
| Estimate of the first slice | _O, M and P in team hours; E = (O + 4M + P) / 6, likely within E ± 2 × (P − O) / 6_ |
| Kill criterion | _The result that would make you stop, written before the test_ |

---

## First Slice and What Comes Next

_Your story map's first slice: the smallest set of stories that lets a person go through the whole journey once. This is what you build in sprint 2 and show at the sprint 2 review. Each story has a source in your client log and Given/When/Then criteria in `docs/stories.md`._

| Slice | Stories (with their IDs) |
|---|---|
| **First slice** (sprint 2) | |
| **Next** | |
| **Later** | |

_The course requires every project app to include at least 3 distinct screens, at least one API connection, and user authentication. State in which slice each one arrives:_

| Course requirement | Story or slice |
|---|---|
| Screen 1 of 3+ | |
| Screen 2 of 3+ | |
| Screen 3 of 3+ | |
| API connection | |
| Authentication | |

---

## Technical Approach

| Layer | Technology / Tool | Brief Justification |
|-------|-------------------|---------------------|
| Frontend | Flutter (Dart) | _Course requirement_ |
| Backend | _e.g. the course's FastAPI backend, Firebase, Supabase_ | |
| Data Storage | _e.g. SQLite on the phone, PostgreSQL, Firestore_ | |
| Authentication | _e.g. custom JWT, Firebase Auth_ | |
| External APIs | _e.g. any relevant third-party API_ | |
| State Management | _e.g. Riverpod_ | |
| Coding Agent | _GitHub Copilot or Mistral Vibe_ | _Where its rules live: `AGENTS.md`_ |
| Test Devices | _At least one real Android phone and, if you target iOS, one real iPhone_ | |

---

## Data, Rules and Accessibility

**Data inventory, first draft:**
_What personal data will the app collect (accounts, entries, logs, crash reports), where will it live, and why does each item exist? (2–3 lines; link to `docs/data-inventory.md` once it exists.)_

**Rules that may apply:**
_Tick what applies and explain why in one line each. Section 1 of the Launch guide explains what each one involves. You do not need full compliance now, but you must show that you know which rules apply._

- [ ] Personal data under the GDPR (every app with accounts)
- [ ] Sensitive data (for example, health, beliefs, location history)
- [ ] Users who may be children
- [ ] Payments or in-app purchases
- [ ] Claims in the app or its store text that need evidence
- [ ] Accessibility requirements for your type of service
- [ ] AI features (for example, an AI API that receives users' data)

**Accessibility:**
_How will people with visual, motor or cognitive impairments use the app: large text, screen reader labels, enough contrast, enough time? (1–2 lines)_

---

## Mock-ups and Usability Test

_Sketches or mock-ups of the screens in the first slice (at least 3), showing the main user flow. If you ran a usability test with five people, note how many finished each task without help and the three biggest problems you found._

> [Placeholder: paste images or link to Figma, draw.io or photos of hand-drawn sketches here]

---

## Risks and Challenges

| # | Risk / Challenge | Likelihood (H/M/L) | Impact if it happens (H/M/L) | Mitigation, and how you will know it worked |
|---|------------------|--------------------|-----------------------------|---------------------------------------------|
| 1 | _e.g. your client becomes unavailable mid-project_ | | | |
| 2 | _e.g. the API you depend on changes or goes down_ | | | |
| 3 | _e.g. personal data leaks through logs or crash reports_ | | | |
| 4 | _e.g. the first slice takes longer than your estimate_ | | | |

---

_Submitted on: YYYY-MM-DD_
