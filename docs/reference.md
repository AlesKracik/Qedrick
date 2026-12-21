# Reference

What [README.md](../README.md) leaves out: the details of what an area holds and of what the checker does. The same words are used everywhere, and they are listed here.

## Decision tables and discovery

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

## Journeys and walkthroughs

People understand a system through what it is for, so the readback opens with the journeys. A journey is one business case, "enrolling a VM" or "a protection run", in general terms: no particular VM or customer, no counts, only the thresholds the requirements state. The readback is read from the top down. A part first shows all its journeys on one screen, each as a strip of the phases it goes through. A journey that is opened is drawn as lines: a row for each way it can go, a column for each phase, and a station where a way goes through a phase, so what the ways share and where they part is seen without reading. A station opens into its steps, and beside every step stands each way the system can turn it down. A phase is the name the model gives a run of steps (`.inPhase "copy"`); a step without one is drawn under the name of its action. The author writes only the usual course. The turned-down leaves are the area's refusal requirements for that step's action, so a negative decision cannot be forgotten, and a leaf cannot claim a refusal the model does not make. The course itself is replayed on the model, and a step the model does not take fails the check.

A walkthrough is one specific run worth knowing, told moment by moment: a run that fails and the next one, a boundary, a message that arrives twice. It is shown under the journey it is a case of, as a storyboard: one card per moment with what happens in plain words, whether the system did it or turned it down, the requirements at work, and what changed. A moment can state what must be true afterwards, and that is checked. Every turned-down leaf of a journey names the walkthroughs in which it happens, and the checker asks about a leaf that none shows. Walkthroughs are what examples and test scenarios are elsewhere; there is no separate kind.

Both are generated from the replay, so neither can say something the model does not do, and both are replayed against bound code, whatever the budget, so what a person has read is what the code was seen to follow.

A journey stays inside one area. A business case that crosses areas is told as one journey per area for now.

## Open questions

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

## The words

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
