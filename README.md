# Qedrick

Requirements as mathematical objects, so that the correctness of AI-written work does not rest on trusting the AI.

A requirement here is a statement about a state machine, written in [Lean 4](https://lean-lang.org). The machine checks it. A person reviews a generated page, not the Lean. The goal and every decision behind it are in [GOAL.md](GOAL.md).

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

Underneath, every command runs the same program, the **checker**: `lake exe check`. It is deterministic and involves no AI. The agent runs it, and so does CI. The rest of this page describes what it checks and how; you can use the framework without reading it.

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

### How strong is a claim

Each claim is reported at the strongest level it reached. The claim never changes to fit the level.

| Level | Meaning | How it is reached |
|---|---|---|
| 1 | Proven for all sizes and all steps | A kernel-checked proof is attached |
| 2 | Holds in every reachable state of the declared scope | The search finished |
| 3 | No counterexample within N steps | The search stopped at the budget |
| 5 | Not verified | The requirement never applied, or the claim is violated |

Invariants are expected to reach level 1 and requirements level 2. Anything weaker is shown as "below target". A requirement can carry a proof as well (`proven` in the area), and is then reported as proven for all sizes and steps; `/spec` tries it for every requirement, critical or not, once the search is clean: most are proven by one line, and the attempt finds claims that hold only because of the scope.

### Decision tables and discovery

A part says what it requires as decision tables, one per kind of thing with a life of its own (an account, a session, a run). A table has the thing's states, the actions on it, the conditions that can decide an action, and rows: this action, in this state, under these conditions, takes the thing to that state, leaves it as it is, or is refused. Bound to the model, every row is a requirement like any other, so the search checks the tables as it checks all requirements: a step that no row covers comes back as a question with the run that reaches it (completeness), and a row the model does not keep comes back as a violation (consistency). Two rows that decide one situation differently fail the check before any search.

Nothing in a table is a silent default.

- **An empty cell is a question.** "The account stays open" is an answer like any other, and a person gives it. It is never assumed. It says that the thing stays in its state, not that nothing else happens: what else the action does is the row's note, with a check of its own.
- **An answer in words is carried by something.** Who may take an action, what happens to an input that does not fit, and what happens when nothing arrives are sentences. For each, the part names the requirement that makes it true or the assumption that says it is not modelled, and the checker asks about one that has neither. "Final" and "no way back" are checked on every step of the search.
- **Every answer says where it comes from**: the draft, a person who confirmed it, or the agent who inferred it. What the agent inferred stays an open question until a person confirms it.

Discovery is what finds requirements nobody wrote down. From each table the checker makes finite checklists, and every item is either answered in the table or a question for the person:

| Checklist | What it asks |
|---|---|
| cells | every state against every action, under every combination of the conditions that action depends on |
| conditions | a condition that decides one action: does it make a difference to each other action on the same thing? |
| ways out | what takes the thing out of each state, or is the state final? |
| opposites | for every move from one state to another, what takes it back (lock and unlock), or is there no way back? |
| who | who may take each action |
| inputs | for each input of an action, what happens when it does not fit: missing, malformed, naming nothing the system knows |
| never arrives | for each state, what happens when nothing that leaves it ever arrives |
| inferred | everything the agent filled in and nobody confirmed |

The lists are finite, so how much is open is a number: the check line says `3 of 89 checklist items open`, the ledger records the count per list, and the readback draws each table as a grid with the origin of every cell. A table can be drawn from a draft before there is any model (`Spec.outline ... (tables := [...])`); its questions are asked all the same.

`example/Areas/Auth` is the worked example. What it requires of an account (sign-in, lockout after five wrong passwords, unlocking) is one table bound to the model; what it requires of a session is still written by hand, so both forms stand side by side. The table holds only what its sources said. Where the model does something nobody said the row is marked as inferred, and what nobody answered is left open: 17 of its 41 checklist items are questions, among them what happens to a user name no account goes by, which no source mentions. The checks next to the table state what discovery asks.

### Journeys and walkthroughs

People understand a system through what it is for, so the readback opens with the journeys. A journey is one business case, "enrolling a VM" or "a protection run", in general terms: no particular VM or customer, no counts, only the thresholds the requirements state. The readback is read from the top down. A part first shows all its journeys on one screen, each as a strip of the phases it goes through. A journey that is opened is drawn as lines: a row for each way it can go, a column for each phase, and a station where a way goes through a phase, so what the ways share and where they part is seen without reading. A station opens into its steps, and beside every step stands each way the system can turn it down. A phase is the name the model gives a run of steps (`.inPhase "copy"`); a step without one is drawn under the name of its action. The author writes only the usual course. The turned-down leaves are the area's refusal requirements for that step's action, so a negative decision cannot be forgotten, and a leaf cannot claim a refusal the model does not make. The course itself is replayed on the model, and a step the model does not take fails the check.

A walkthrough is one specific run worth knowing, told moment by moment: a run that fails and the next one, a boundary, a message that arrives twice. It is shown under the journey it is a case of, as a storyboard: one card per moment with what happens in plain words, whether the system did it or turned it down, the requirements at work, and what changed. A moment can state what must be true afterwards, and that is checked. Every turned-down leaf of a journey names the walkthroughs in which it happens, and the checker asks about a leaf that none shows. Walkthroughs are what examples and test scenarios are elsewhere; there is no separate kind.

Both are generated from the replay, so neither can say something the model does not do, and both are replayed against bound code, whatever the budget, so what a person has read is what the code was seen to follow.

A journey stays inside one area. A business case that crosses areas is told as one journey per area for now.

### Open questions

The search also finds what the requirements do not say, and reports it as questions for a person:

- an action is accepted in a situation no requirement covers;
- an action is refused in a situation no requirement covers;
- a requirement never applies anywhere in the scope;
- a requirement shows in no journey and no walkthrough, or the area has no journey at all;
- a journey's step can be turned down in a way that no walkthrough shows happening;
- for an area extracted from code, something the code offers that the model leaves out;
- anything the agent wrote down while reading documents and code: a document and the code disagree, or a document leaves something open;
- nobody has decided whether an action can interleave with others inside the implementation.

Answering a question means adding a requirement, a walkthrough, or a decision. The requirements are complete, relative to the scope, when the list is empty.

### The words

The same words are used everywhere: in the files, in what the checker prints, on the readback page and by the agent. Use these and no others for them.

| Word | Meaning |
|---|---|
| Area | What the person calls one: a piece of the system with its own purpose (`protection`). One page of the readback |
| Part | One model of an area that is too large for one, cut by a thing with a life of its own (`protection/runs`). Not a sub-area, section, module or component |
| Way in | One place where the code is entered: an endpoint, a message handler, a scheduled job |
| Outline | An area or a part with its ways in listed and no model yet. The outline of a system gives every way in to one area before anything is modelled |
| Not read | A way in that was found and that nobody has read yet. Not the same as left out, which is a decision of the person |
| Variant | One of several courses the code takes behind one way in, chosen by a kind it branches on (a workflow, a provider). Not a way in: it is told as a way of the step it changes |
| Surface | The list of an area's or a part's ways in, each with who uses it and whether it is modelled, read-only, left out, or ruled in another part |
| Journey | One business case that a person, a client of the API or a schedule starts, told as its usual course |
| Step, way | A journey's step; where a step can go several ways, each is a way of it |
| Walkthrough | One specific run, told moment by moment |
| Requirement, invariant | The two kinds of claim: what an action must do, and what holds in every state |
| Assumption | What the model takes as given or leaves out, said in one plain sentence |
| Question | What is open for the person: written by the agent, or raised by the checker |
| Readback | The pages a person reads instead of the files |

## Existing code and drift

An area can be bound to code that already exists. The binding is a table, not a program: for every action the call to make in the code, and for every observation the expression that reads it. A small per-language adapter executes the table; it judges nothing. There are adapters for Python and for Kotlin; the header of each says what the table's entries mean in that language.

On every run the checker drives the code through the model: every state of the scope, nearest first, every action the model accepts there, and every action it refuses in the state that follows. Each run starts from a fresh system, and after every step the checker compares what the code shows with what the model expects. The first difference is reported as drift, with the run that shows it:

- the model accepts an action and the code refuses it, or the other way round;
- an observation differs after a step;
- the code has an operation the model never uses (reported as an open question).

**Extraction** uses the same check. An agent reads the code, and the documents around it, and writes the model and the binding; the check then says, run by run, where that model is not what the code does. When the two agree, a person confirms the requirements and the binding on the readback page. `example/Areas/Reservation` was extracted this way from `example/app/reservation.py`.

**New code** goes the other way: the code and the binding are written from the model, and the same check says when they are done.

**Drift** is the same check failing later. A person decides which of three things happened: the code is wrong, the model is wrong, or the change is deliberate and the requirement changes first.

The code verdict sits on its own scale. Agreement on every transition of the scope, or of the first N steps when the budget runs out, is reported as level 4: model-driven runs, systematic instead of random. It is evidence, not proof: code that remembers more than the binding observes can still differ on a path the check did not take.

## Layout

The framework is a Lake package. A project is its own repository that depends on it and holds only what is the project's.

```
The framework (this repository)
  Spec/Data.lean      finite maps and sets, and the definition of "reachable"
  Spec/Check.lean     the area records and the checker
  Spec/Main.lean      the checker program and the gate on what counts as proven
  Spec/readback.html  the readback page template
  adapters/python.py  runs model-chosen action sequences against Python code
  adapters/kotlin.py  the same for Kotlin and other JVM code (compiles the binding once, then drives it)
  .claude/skills/     the four commands, one skill each
  SETUP.md            how an agent sets up a project, step by step
  example/            a complete project, laid out as below

A project (its own repository)
  lakefile.toml       requires the framework
  Main.lean           three fixed lines: `checker_main Areas.all`
  Areas.lean          the list of areas
  Areas/<Name>.lean   one area: claims, scope, binding to code
  Areas/<Name>/       its model and proofs
  ledger/             what was verified, per area (committed)
  out/readback/       the readback: index.html, <area>.html, change.html (generated, not committed)
  .spec/project.json  repositories of the system and the documents written about it
  .spec/local.json    where this developer has those repositories (not committed)
```

Code is rarely the only source. Architecture and design documents, READMEs, comments, tests and product notes say what a system is for and how it is cut into parts, and they often say it differently from the code. The framework takes both: documents tell the agent what an area is, where its code lives and what was intended; the code tells it what actually happens, and stays the reference for the model. Where a document and the code disagree, or a document promises something the code does not do, the agent does not choose: it records a question in the area (`questions`), and the question stays on the readback page until a person answers it. No particular set or layout of documents is required. A repository of architecture notes that point to code repositories works, and so does a single README.

## Changes and git

**The area is the unit of meaning; the change is the unit of work.** A change is a git branch: `change/<name>` here, and the same branch name in every code repository it touches. Git tracks the change, the pull request review is the approval, and the committed ledger is the record of what was verified. There is no other bookkeeping, so several changes can be open at once, each on its own branch. When two changes touch the same area and their ledgers conflict, re-running the checker settles it, because the ledger is generated.

Git also answers "did anything change?":

- `lake exe check --since <revision>` compares with that revision and also writes `out/readback/change.html`: every area the change touches, and in each what the change added, removed or altered. A change that crosses areas is read there in one place, and it is all a reviewer of the change has to read.
- A code check is re-run only when git reports different content for what its verdict depends on: the area's own files, the checker, the adapter and the code's files. The ledger records the state git reported when the verdict was reached; if git reports the same state now, committed or not, the verdict stands. With `--since`, the ledger of that revision is the one that counts as recorded, which is what a pull request check uses: it trusts the base branch, not the ledger the change brings. `--full` re-runs everything.
- A binding names where its code lives: this repository, or another one by name, with the local checkout given in `.spec/local.json` (`{"repo_paths": {"name": "/path"}}`, not committed). For another repository the ledger records the code commit the verdict is about, and a verdict on uncommitted code is never taken as recorded.
- Sources are read fresh. Every run first fetches the checkouts named in `.spec/local.json` that were not fetched within the project's threshold (`"fresh_within_days"` in `.spec/project.json`, one day when not given; `--fresh-within <days>` for one run: `0` fetches now, a large number uses what is there), and names every checkout that is behind its remote. Fetching takes the remote's state only; no working tree is changed.
- The ways into the code are counted from the code. The project says what a way in looks like in each repository (`"ways_in"` in `.spec/project.json`: plain marks such as an endpoint's or a listener's annotation). On every run the checker counts the lines that carry a mark and names those that no part lists, in `ledger/ways-in.json` and on the first page of the readback. A part's line says how many of its ways in are not read yet. Nothing failing is therefore not the same as done: an area is extracted when every way in of its code is in some part and none is unread. The count measures the entry points, not how far the code behind each was read: what was not read behind a way in is said in the part's assumptions, and the variants the code has behind a way in (`.branches`) are asked for until a journey shows each. The variants are counted from the code too (`"variants"` in `.spec/project.json`, marks of the places where the code has one course per kind): the checker names those that no way in names, in `ledger/variants.json` and on the first page.
- How deep the model is, is counted too. A model can list every way in and still keep little of what the code keeps: then every requirement holds, because it was written from the model, and nothing can be said about what the code stores or leaves behind. Each part lists what the code behind it keeps or makes (`kept`: stored records, things made or removed outside, copies in other services), each in the model's state or left out with what can then not be said. The part's line says "state holds 12 of 40 things the code keeps or makes", the readback shows the list, and what is left out is asked about until the person has ruled on it. With `"kept"` in `.spec/project.json` (marks of a stored record type and of a call that makes or removes something outside) the checker counts them from the code and names those no part lists, in `ledger/kept.json`. Invariants can only speak about what the state holds, and only invariants can fail: a check with nothing failed on a model with few invariants and a shallow state says little.
- An area says which commit of each repository it was read from (`readAt`). When a file it cites has changed since, in the checkout or in the remote as last fetched, the checker asks, until someone reads the file again and moves the commit. This also covers areas that are not bound to code, documents, and the code of the user interface that a way in is tied to (`.onScreen`).

## What a passing check says

When `lake exe check` passes, then for every area:

- every attached proof is accepted by the Lean kernel and rests on nothing but Lean's three standard axioms, so a claim at level 1 holds in the model for all sizes and all steps;
- every invariant and requirement held in every state the search reached: the whole declared scope at level 2, the first N steps at level 3;
- every journey and walkthrough is a run the model takes;
- for an area bound to code, on every transition the check drove, the code accepted and refused what the model does and showed what the model expects.

It does not say:

- that a requirement says what you meant. This can be narrowed, by questions and by the readback, and not proven;
- that the model is deep enough. Requirements written from a shallow model all hold; the counts of ways in, variants and what the code keeps are what show it;
- anything outside the declared scope, for a claim below level 1;
- that code and model agree on a path the check did not take. Code that remembers more than the binding observes can differ there;
- anything about what happens inside one action. The model takes each action as one step, and the code can interleave it with others;
- that something eventually happens, or how long it takes. A claim says what a step does or what holds in a state.

So a person still reads: the requirements and invariants as the readback states them, the assumptions, the scope, the binding, and what was left out. Nobody has to read the model, the proofs or the code to trust the verdict.

## What is trusted

- The Lean kernel.
- `Spec/Data.lean` and the record types in `Spec/Check.lean`: they fix what "reachable" and "proven" mean.
- `checker_main` in `Spec/Main.lean`: it rejects `sorry`, added axioms, `native_decide`, and constructs that let compiled code differ from the definitions the proofs are about. A project's `Main.lean` must stay the three fixed lines; a change to it, to the lakefile or to the CI workflow is a change to what counts as verified.
- The readback: a person approves the page and not the Lean, so the code that generates the page, with `Spec/readback.html`, is trusted to show what the model says. Tested, not proven.
- For levels 2 and 3 only: the search in `Spec/Check.lean`, the Lean compiler, and 64-bit state fingerprints (two different states can, with very small probability, be taken for one). These are argued and tested, not proven.
- For the code verdict only: the adapter for the code's language, and the binding, which a person confirms on the readback page.
- For a code verdict that is not re-run: git, which says whether anything the verdict depends on changed, and the ledger of the base branch. `--full` trusts neither.

Not trusted: the agent, and everything it writes. The model, the proofs and the code are accepted only through the checker, and the answers to questions only from a person.

## Not built yet

- Adapters for languages other than Python and Kotlin. The protocol is a few JSON messages, described at the top of `adapters/python.py`.
- Help with the surroundings of real code: a binding's `setup` has to build the system with its database, network and neighbours under the test's control, and nothing assists with that yet.
- Stronger code verdicts: every action sequence to a depth, symbolic checking, proof that the code matches the model.
- A code verdict per requirement. Today there is one per area.
- Recording a person's acceptance of a claim that stays below its target.
- Keeping a level reached by a long run when a later run has a smaller budget.
- For the model: randomized runs (level 4), and level 1 proofs for requirements.
- Checking that the requirements determine the behaviour completely, beyond the questions listed above.

## Related work

[Rattle](https://github.com/anthropics/rattle) (a research preview) proves code against its contracts, down to the bytes of the executable, for programs written in its own language. That is the top of the code ladder in [GOAL.md](GOAL.md), which nothing here reaches. Among its open questions are how a person who does not know the proof language can read a contract, and how to verify a distributed system. Qedrick works from the other end: which statements there should be, whether they are complete, and how a person reads them, for code in any language, with evidence instead of proof on the code's side. The two could meet where the code is new: a model's `step` is the contract a generated function would have to be proven against. Nothing of that is built.

## Requirements

An AI coding agent, git, and Lean through [elan](https://github.com/leanprover/elan) (the agent sets it up with your consent; the version is pinned in `lean-toolchain`). The adapters need `python3`; Kotlin code also needs `kotlinc` and `java`.

The measurements that led to this design are in [docs/spike-results.md](docs/spike-results.md).
