# Multiplatform Mobile Software Engineering in Practice

**AGH University of Krakow**

In this course you build mobile apps for Android and iOS with **Flutter**, and you practise the engineering habits that professional teams rely on: version control, code review, verification, and working responsibly with coding agents. The **Mood Tracker** app runs through the course as the shared example; later you build an app of your own in a team.

!!! tip "Course materials repository"
    Lab exercises, starter projects and templates live in the course repository:

    **<https://github.com/MDaniolAGH/multiplatform>**

    Clone it once, then run `git pull` before each lab:

    ```bash
    git clone https://github.com/MDaniolAGH/multiplatform.git course-materials
    ```

## How the Course Works

The course has **13 meetings**. Each meeting has a **90-minute lecture** followed by a **90-minute lab**. The lecture introduces the ideas and shows them in a worked example; in the lab straight afterwards you put them into practice yourself.

Materials are published here as the course progresses.

## Available Now

| | Lecture (first) | Lab (second) |
|---|---|---|
| **Before the course** | [Getting Ready](resources/GETTING_READY.md): install the tools and check your skills | |
| **Meeting 1** | [Lecture 1: Mobile Systems and Multiplatform Development](lectures/lecture-01-mobile-systems/README.md) | [Lab 1: Terminal, Git & GitHub](labs/lab-01-terminal-git/README.md), with assignment A1 |
| **Meeting 2** | [Lecture 2: Dart, Widgets and Layout](lectures/lecture-02-dart-widgets-layout/README.md) | [Lab 2: Dart Fundamentals](labs/lab-02-dart-fundamentals/README.md), with assignment A2 |
| **Meeting 3** | Lecture 3: Engineering Workflow and Agentic SDLC, given in class; [Guide 3](guides/agentic-sdlc/README.md) describes the same workflow | [Lab 3: First Flutter Screen](labs/lab-03-first-flutter-screen/README.md), with assignment A3 |
| **Meeting 4** | [Lecture 4: Interaction, Local State and Forms](lectures/lecture-04-interaction-state-forms/README.md), with the [starter code](lectures/lecture-04-interaction-state-forms/README.md#get-the-code) | [Lab 4: Interaction and Local State](labs/lab-04-interaction-state/README.md), the first agent-assisted task |
| **Meeting 5** | [Lecture 5: Architecture, Shared State and Navigation](lectures/lecture-05-architecture-state-navigation/README.md), with the [starter code](lectures/lecture-05-architecture-state-navigation/README.md#get-the-code) | [Lab 5: Shared State and Navigation](labs/lab-05-shared-state-navigation/README.md) |
| **Meeting 6** | [Lecture 6: Asynchronous Programming, HTTP and APIs](lectures/lecture-06-async-http-apis/README.md), with the [starter code](lectures/lecture-06-async-http-apis/README.md#get-the-code) and the [course backend](mood-tracker-api/README.md) | [Lab 6: Async Data and Refresh](labs/lab-06-http-api/README.md) |
| **Meeting 7** | [Lecture 7: Persistence and Offline Synchronization](lectures/lecture-07-persistence-offline-sync/README.md), with the [starter code](lectures/lecture-07-persistence-offline-sync/README.md#get-the-code) | [Lab 7: Offline Sync Without Losing Edits](labs/lab-07-offline-sync/README.md) |

Labs 1 and 2 have a one-page cheatsheet, linked in the menu.

!!! tip "Flutter 3.50.2 or later"
    All course code now uses Flutter 3.50, the current stable release, and needs 3.50.2 or later. If you installed Flutter earlier, run `flutter upgrade` (see [Getting Ready](resources/GETTING_READY.md), Step 3).

The [course backend](mood-tracker-api/README.md), a small Mood Tracker API, is in the repository too. You need it from Lecture 6, with Python 3.11 or newer (see [Getting Ready](resources/GETTING_READY.md), Step 9).

### Guides for the team project

They follow the project from idea to launch:

1. [Idea Validation](guides/idea-validation/README.md): at the start of sprint 1, before your team chooses what to build.
2. [Product Discovery](guides/product-discovery/README.md): during sprint 1; it ends with your [project proposal](templates/project-proposal/PROPOSAL_TEMPLATE.md).
3. [Agentic SDLC](guides/agentic-sdlc/README.md): first before Lab 4, then throughout the project: how to build with a coding agent, from a goal to a merged pull request.
4. [Launch to the Market](guides/launch/README.md): before anything you build reaches real users, and before your final presentation.

## Assessment

| Component | Weight |
|-----------|--------|
| Individual foundations: assignments A1, A2 and A3, from Labs 1–3 (5% each) | 15% |
| Final project and presentation | 85% |

Sprint reviews, including the [project proposal](templates/project-proposal/PROPOSAL_TEMPLATE.md) at the end of sprint 1, are required but not graded: they give your team feedback before the final project. Peer evaluation has no weight of its own, but it can lower the project grade of a member who did not contribute.

Each assignment's task, deadline and grading criteria are in its lab workbook. Labs from Lab 4 onwards are not graded: they prepare you for the project. The [grading guide](resources/PROJECT_GRADING.md) describes the final project's minimum requirements and rubric, the sprint reviews and peer evaluation. Dates are added when this edition's calendar is confirmed.

## Working with AI Tools

- **Labs 1–3 and assignments A1–A3 are independent work: no AI coding tools.** The aim is to build a genuine understanding of the foundations. You may be asked to explain your code, or to change it without help.
- **From Lab 4 onwards** you will also work with a coding agent. The course supports **GitHub Copilot**, which is free for students verified through [GitHub Education](https://education.github.com), and **Mistral Vibe**, which has a free plan with a limited number of coding sessions. Apply for GitHub Education early: verification can take several days.
- The full rules are in the [AI tools policy](resources/ai-tools-policy.md); [Guide 3](guides/agentic-sdlc/README.md) shows the workflow.

## Prerequisites

- Basic programming experience (Python, C/C++ or similar)
- A laptop that can run Flutter (macOS, Windows or Linux)
- No prior experience with Git, the terminal or mobile development is expected

Start with [Getting Ready](resources/GETTING_READY.md).
