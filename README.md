# Qedrick

Requirements as mathematical objects, so that the correctness of AI-written work does not rest on trusting the AI.

A requirement here is a statement about a state machine, written in [Lean 4](https://lean-lang.org). The machine checks it. A person reviews a generated page, not the Lean. The goal and every decision behind it are in [GOAL.md](GOAL.md).

![Two loops over three lanes, the agent at the top, the person in the middle and the checker at the bottom: in the requirements loop the agent writes, the checker checks and generates the readback, and the person reads it; in the code loop the agent writes the code, the checker drives it through the model, and the person decides on a difference](docs/img/loop.svg)

## Working with it

Everything is done by talking to an AI coding agent; the commands are skills in the Agent Skills format, written for Claude Code. You do not write Lean, edit configuration or run tools. You need the agent, git, and the address of this repository:

```
https://github.com/AlesKracik/qedrick
```

### 1. Start a project

Open the agent where the requirements should live: a new repository, or a directory in an existing one. Tell it:

> Set up a Qedrick project here. The framework is at https://github.com/AlesKracik/qedrick. Read `SETUP.md` there and follow it.

It will ask you for a name, which repositories hold the code and where you have them, and what is written about the system (documents of any kind; none are required). It may ask to install Lean. It ends by running the checker once. From then on the four commands below are available.

### 2. Describe a part of the system, or have it extracted from code

Use `/spec` and say what you want in your own words:

> /spec We sell seats for events. A customer can put a seat on hold for a short time, then buy it or lose it.

> /spec Extract the billing component from the existing code. Start from docs/billing.md.

The agent asks which business cases that part of the system serves, takes each as a journey, and writes the requirements behind them. Then it checks its own work and comes back with what the check found: a run in which two requirements contradict each other, a situation no requirement covers, a place where a document and the code say different things. It asks these one at a time. You answer in plain words; it never answers for you.

### 3. Read it back

> /spec-readback

The readback is the model in a form you can read and correct. It is cut two ways, and both are generated: one page per area, the area as it stands; and one page per change, across every area the change touches. Each area's page opens with the journeys, each business case drawn as a graph, then the assumptions the model makes, every requirement with how strongly it is verified and where it comes from, the open questions that are yours to answer, and the decisions already taken. The page of a change shows only what that change did. The agent generates it and tells you what to look at. Say what is wrong and the agent goes back to step 2. Approving the pull request is the approval.

![A grid of areas against changes: a column is the page of an area, the area as it stands; a row is the page of a change, only what the change did](docs/img/cuts.svg)

![A journey with the ways its last step is turned down, and a walkthrough of it opened at the moment the account locks](docs/img/journey.png)

One journey of the example, `example/Areas/Auth`, as the readback shows it.

### 4. Have the code written

> /spec-code-generate

The agent asks where the code goes and in which language, writes it from the requirements, and connects it to them. For code that already exists this step is skipped.

### 5. Check the code against the requirements

> /spec-code-verify

The checker drives the code through the model and compares every step. When they differ, the agent shows you the run and you decide: the code is wrong, the requirement is wrong, or the change is intended and the requirement changes first.

### Later

A change is the same loop on a new branch:

> /spec Holds should last 15 minutes, not 2.

The readback then shows only what the change did, and the code check re-runs only where git shows something changed. Several changes can be in progress at once.

To use a newer version of the framework:

> Move this project to the latest framework revision, following SETUP.md.

### The stages at a glance

They are dependencies rather than a schedule: any stage can be re-entered at any time, and a change to the requirements sends the later ones round again.

| Stage | Command | What happens | Done when |
|---|---|---|---|
| Spec | `/spec` | Write or change the model and its claims with the person; check; prove; answer open questions. For existing code, extract the model from it. | No violated claim; questions answered or knowingly left open |
| Readback | `/spec-readback` | Generate the readback, the model as a page a person can read (journeys, assumptions, claims, open questions, decisions), and walk the person through it | The person has no corrections; the pull request review approves |
| Code generation | `/spec-code-generate` | Write the code and its binding from the model, on the change's branch in the code repository | Code committed, binding in place |
| Code validation | `/spec-code-verify` | Drive the code through the model; resolve any drift with the person | The ledger records agreement |

The agent writes the model, the proofs and the code, and none of them needs to be trusted. A proof that is wrong does not compile. A requirement that the model breaks comes back with the shortest run that breaks it. Code that differs from the model comes back with the run that shows it. What the agent cannot settle is whether a requirement says what you meant, which is what the readback is for.

Underneath, every command runs the same program, the **checker**: `lake exe check`. It is deterministic and involves no AI. The agent runs it, and so does CI. The rest of this page describes what it checks and how; you can use the framework without reading it. The words, the layout of a project and the details are in the [reference](docs/reference.md).

## How it works

Everything about one piece of a system lives in an **area**. An area that is too large for one model is told in **parts**, named `<area>/<part>` (`protection/runs`); each part is a model of its own with everything in the table below, and the readback shows the parts of an area together on the area's page. The checker takes no other shape of name, and an area with parts has no model of its own.

| It holds | What it is |
|---|---|
| Model | The state, the actions, and one function `step : action → state → new state or refused` |
| Invariants | What must hold in every reachable state |
| Requirements | "When this holds and that action arrives, the system shall …" or "… shall refuse" |
| Decision tables | The requirements as a grid: per kind of thing, what every action does in every state. Each row is a requirement, and the questions about what is missing are generated from the table |
| Journeys | The business cases a person recognises the area by, each as its usual course: steps in order, a loop where a step repeats, and every way the system turns a step down |
| State machines | The principal state machines: one per kind of thing with a life of its own, generic over all instances, drawn from what the search saw |
| Walkthroughs | Specific runs worth knowing, told moment by moment in the person's words, with the outcome checked where it matters: a failure and what follows, a boundary, a message that arrives twice |
| Scope | The finite set of actions (and an optional bound on states) the search explores |
| Code (optional) | How the area maps onto existing code: what to run for each action, what to read after each step |

Every requirement, invariant, journey and walkthrough also records where it comes from, as a history: extracted from the code, later changed by a person, confirmed against a document. The reviewer sees that history next to the claim.

The checker (`lake exe check`) goes through every area and does four things.

1. **Audits the proofs.** The program cannot even be built unless every attached proof is accepted by the Lean kernel and rests on nothing but Lean's three standard axioms.
2. **Searches the scope.** It runs the model through every reachable state of the scope, or until the budget is spent, and checks every invariant and requirement on the way; journeys and walkthroughs are replayed step by step.
3. **Checks the code**, for areas bound to code (see below).
4. **Reports.** It writes `ledger/<area>.json` (committed, so a change in what is verified shows up in the diff) and the readback under `out/readback/` (the pages a person reads: one per area, and one per change), and fails if anything is violated.

![The top of an area's page: no claims violated, none below target, 15 ok, 0 of 10 requirements proven for all sizes, 3 journeys and 3 walkthroughs ok, 22 open questions, scope exhausted at 27,121 states, code agrees](docs/img/summary.png)

The top of the page of `auth` in the example: what a run found, before anything else.

### Journeys and walkthroughs

People understand a system through what it is for, so the readback opens with the journeys and is read from the top down, in four levels. The pictures are the example's pages, as generated.

**1. Every business case on one screen.** A journey is one business case in general terms: no particular customer, no counts. Each is a strip of the phases it goes through; an amber dot marks a phase where the system can turn a step down.

![The three journeys of auth, each as a strip of its phases with the number of its walkthroughs](docs/img/journey-cases.png)

**2. A case opens into the ways it can go.** A row for each way, a column for each phase, and a station where a way goes through a phase, so what the ways share and where they part is seen without reading.

![Cancelling a subscription drawn as three lines: at once, the billing provider does not answer at first, the billing provider declines at first; all three go through cancel_subscription and expire_period](docs/img/journey-ways.png)

**3. A station opens into its steps.** Beside every step stands each way the system can turn it down. The author writes only the usual course; the turned-down leaves are the area's refusal requirements for that step's action, so a negative decision cannot be forgotten, and each names the walkthroughs that show it.

![Buying a seat, opened at hold: the step, that it can repeat, its requirement, and two ways it is turned down](docs/img/journey-steps.png)

**4. A walkthrough is one specific run worth knowing**, told moment by moment: a failure and what follows, a boundary, a message that arrives twice. One card per moment says what happens in plain words, the requirements at work and what changed; where it matters, the outcome is checked.

![A walkthrough of four moments, opened at the first: Bob cancels, the provider does not answer in time, he is still subscribed and billed; the outcome is checked](docs/img/walkthrough.png)

Both are generated from a replay on the model, so neither can say something the model does not do, and both are replayed against bound code. [More](docs/reference.md#journeys-and-walkthroughs).

### How strong is a claim

Each claim is reported at the strongest level it reached. The claim never changes to fit the level.

![Two ladders, strongest at the top. Model: 1 proven for all sizes and steps, 2 holds in every reachable state of the declared scope, 3 no counterexample within N steps, 4 randomized runs (not built), 5 not verified. Code: 1 proof that the code matches the model (not built; possible with Rattle), 2 every path to a bound (not built), 3 every action sequence to a depth (not built), 4 driven through every transition of the scope, 5 journeys and walkthroughs replayed, 6 not checked](docs/img/ladders.svg)

There are two ladders: one for whether a claim is true of the model, one for whether the code does what the model does. Invariants are expected to reach level 1 and requirements level 2. Anything weaker is shown as "below target". A requirement can carry a proof as well (`proven` in the area), and is then reported as proven for all sizes and steps; `/spec` tries it for every requirement, critical or not, once the search is clean: most are proven by one line, and the attempt finds claims that hold only because of the scope.

![Three requirements, each with its statement, what the search found, where it is shown, where it comes from, and level 2 against target 2](docs/img/requirements.png)

Three requirements of `example/Areas/Reservation`, as the readback shows them: the statement, what the search found, the journeys and walkthroughs that show it, where it comes from, and the level reached against the target.

### Decision tables and discovery

A part says what it requires as decision tables, one per kind of thing with a life of its own: what every action does in every state. Each row is a requirement, and the search checks it like any other. Nothing in a table is a silent default: an empty cell is a question for the person, and so is everything the agent filled in and nobody confirmed.

![The decision table of an account: one cell not decided, three inferred by the agent](docs/img/table.png)

This is the account in `example/Areas/Auth`, as the readback shows it. From each table the checker makes finite checklists (every state against every action, who may take each action, what happens to an input that does not fit, what happens when nothing arrives), so how much is open is a number: `3 of 89 checklist items open`. The checklists are in the [reference](docs/reference.md#decision-tables-and-discovery).

### Open questions

The search also finds what the requirements do not say (an action accepted or refused in a situation no requirement covers, a requirement that never applies, something the code offers and the model leaves out) and reports each as a question for a person. The requirements are complete, relative to the scope, when the list is empty. [The full list](docs/reference.md#open-questions).

## Existing code and drift

An area can be bound to code that already exists. The binding is a table, not a program: for every action the call to make in the code, and for every observation the expression that reads it. A small per-language adapter executes the table; it judges nothing. There are adapters for Python and for Kotlin; the header of each says what the table's entries mean in that language.

On every run the checker drives the code through the model: every state of the scope, nearest first, every action the model accepts there, and every action it refuses in the state that follows. Each run starts from a fresh system, and after every step the checker compares what the code shows with what the model expects. The first difference is reported as drift, with the run that shows it:

- the model accepts an action and the code refuses it, or the other way round;
- an observation differs after a step;
- the code has an operation the model never uses (reported as an open question).

**Extraction** uses the same check. An agent reads the code, and the documents around it, and writes the model and the binding; the check then says, run by run, where that model is not what the code does. When the two agree, a person confirms the requirements and the binding on the readback page. `example/Areas/Reservation` was extracted this way from `example/app/reservation.py`.

**New code** goes the other way: the code and the binding are written from the model, and the same check says when they are done.

**Drift** is the same check failing later. A person decides which of three things happened: the code is wrong, the model is wrong, or the change is deliberate and the requirement changes first.

The code verdict sits on its own ladder, the right one in the picture under [How strong is a claim](#how-strong-is-a-claim). Agreement on every transition of the scope, or of the first N steps when the budget runs out, is reported as level 4: model-driven runs, systematic instead of random. It is evidence, not proof: code that remembers more than the binding observes can still differ on a path the check did not take.

## Changes and git

**The area is the unit of meaning; the change is the unit of work.** A change is a git branch, `change/<name>`, with the same name in every code repository it touches. Git tracks the change, the pull request review is the approval, and the committed ledger is the record of what was verified. There is no other bookkeeping, so several changes can be open at once.

![A change is a branch of the same name in the requirements repository and in the code repository; the commands leave their commits on it, a person reviews the pull requests, and both merge into main](docs/img/change.svg)

Git also says what has to be checked again, and the checker counts from the code what the model has not covered yet: ways in, variants, and what the code keeps. How, with the files and options, is in the [reference](docs/reference.md#changes-and-git).

## What a passing check says

When `lake exe check` passes, then for every area:

<table>
<tr><th width="50%">✅ It says</th><th width="50%">❌ It does not say</th></tr>
<tr><td valign="top">

- **Proofs.** Every attached proof is accepted by the Lean kernel and rests on nothing but Lean's three standard axioms, so a claim at level 1 holds in the model for all sizes and all steps.
- **Search.** Every invariant and requirement held in every state the search reached: the whole declared scope at level 2, the first N steps at level 3.
- **Journeys.** Every journey and walkthrough is a run the model takes.
- **Code.** For an area bound to code, on every transition the check drove, the code accepted and refused what the model does and showed what the model expects.

</td><td valign="top">

- **Meaning.** That a requirement says what you meant. This can be narrowed, by questions and by the readback, and not proven.
- **Depth.** That the model is deep enough. Requirements written from a shallow model all hold; the counts of ways in, variants and what the code keeps are what show it.
- **Outside the scope.** Anything outside the declared scope, for a claim below level 1.
- **Paths not taken.** That code and model agree on a path the check did not take. Code that remembers more than the binding observes can differ there.
- **Inside one action.** The model takes each action as one step, and the code can interleave it with others.
- **Time.** That something eventually happens, or how long it takes. A claim says what a step does or what holds in a state.

</td></tr>
</table>

![How far each level reaches: level 1 covers every size and every step; level 2 every reachable state of the declared scope; level 3 the first N steps; the code check covers the transitions it drove](docs/img/reach.svg)

| A person still reads | Nobody has to read |
|---|---|
| the requirements and invariants as the readback states them · the assumptions · the scope · the binding · what was left out | the model · the proofs · the code |

## What is trusted

![Trusted with nothing checking it: the Lean kernel, the definitions of reachable and proven, the gate. Trusted, argued and tested but not proven: the search, the Lean compiler, state fingerprints, the readback generator, the adapter and the binding, git and the ledger. Not trusted: the model, the proofs, the code and everything else the agent writes](docs/img/trust.svg)

<details>
<summary>The trusted parts, exactly</summary>

- The Lean kernel.
- `Spec/Data.lean` and the record types in `Spec/Check.lean`: they fix what "reachable" and "proven" mean.
- `checker_main` in `Spec/Main.lean`: it rejects `sorry`, added axioms, `native_decide`, and constructs that let compiled code differ from the definitions the proofs are about. A project's `Main.lean` must stay the three fixed lines; a change to it, to the lakefile or to the CI workflow is a change to what counts as verified.
- The readback: a person approves the page and not the Lean, so the code that generates the page, with `Spec/readback.html`, is trusted to show what the model says. Tested, not proven.
- For levels 2 and 3 only: the search in `Spec/Check.lean`, the Lean compiler, and 64-bit state fingerprints (two different states can, with very small probability, be taken for one). These are argued and tested, not proven.
- For the code verdict only: the adapter for the code's language, and the binding, which a person confirms on the readback page.
- For a code verdict that is not re-run: git, which says whether anything the verdict depends on changed, and the ledger of the base branch. `--full` trusts neither.

</details>

Not trusted: the agent, and everything it writes. The model, the proofs and the code are accepted only through the checker, and the answers to questions only from a person.

## Not built yet

- Adapters for languages other than Python and Kotlin. The protocol is a few JSON messages, described at the top of `adapters/python.py`.
- Help with the surroundings of real code: a binding's `setup` has to build the system with its database, network and neighbours under the test's control, and nothing assists with that yet.
- Stronger code verdicts: every action sequence to a depth, symbolic checking, proof that the code matches the model.
- A code verdict per requirement. Today there is one per area.
- Recording a person's acceptance of a claim that stays below its target.
- Keeping a level reached by a long run when a later run has a smaller budget.
- For the model: randomized runs (level 4).
- Checking that the requirements determine the behaviour completely, beyond the questions listed above.

## Related work

[Rattle](https://github.com/anthropics/rattle) (a research preview) proves code against its contracts, down to the bytes of the executable, for programs written in its own language. That is the top of the code ladder in [GOAL.md](GOAL.md), which nothing here reaches. Among its open questions are how a person who does not know the proof language can read a contract, and how to verify a distributed system. Qedrick works from the other end: which statements there should be, whether they are complete, and how a person reads them, for code in any language, with evidence instead of proof on the code's side. The two could meet where the code is new: a model's `step` is the contract a generated function would have to be proven against. Nothing of that is built.

## Requirements

An AI coding agent, git, and Lean through [elan](https://github.com/leanprover/elan) (the agent sets it up with your consent; the version is pinned in `lean-toolchain`). The adapters need `python3`; Kotlin code also needs `kotlinc` and `java`.

The measurements that led to this design are in [docs/spike-results.md](docs/spike-results.md).
