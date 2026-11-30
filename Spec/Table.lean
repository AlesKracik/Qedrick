/-!
# Decision tables and discovery

A decision table says, for one kind of thing with a life of its own (an
account, a session, a run), what every action does in every state of it. It is
the core of what a part says: each row is one requirement, in a form a person
can read and correct, and the table as a whole is what the questions are
generated from.

Nothing in a table is a silent default:

* a cell that no row fills is an open question. "The account stays open" is an
  answer like any other (`Outcome.unchanged`), and a person gives it. It says
  that the thing stays in its state, not that nothing else happens: what else
  happens is the row's `note`;
* every row and every other answer says where it comes from (`Provenance`):
  from the draft, confirmed by a person, or inferred by the agent. What the
  agent inferred is an open question until a person confirms it.

Discovery is a set of finite checklists made from the table (`Table.checklist`).
Each item is either answered in the table or is a question for the person:

* cells: every state against every action, under every combination of the
  conditions that action's rows mention;
* conditions: each condition that decides one action, asked of every other
  action on the same thing;
* ways out: a way out of every state;
* opposites: for every move from one state to another, the move back
  (lock and unlock);
* who: who may take each action;
* inputs: for each input of an action, what happens when it does not fit;
* never arrives: for each state, what happens when nothing that leaves it
  ever arrives;
* inferred: everything the agent inferred and nobody confirmed.

The lists are finite, so "how much is still open" is a number, and it is
recorded with the part.

This file is plain data and functions over it: no model is needed to draw a
table from a draft and ask its questions. `Spec.Check` binds a table to a
model, and the rows are then checked like every other requirement.
-/

namespace Spec

/-- Where an answer comes from. -/
inductive Provenance where
  /-- It is in the draft the table was drawn from; say where. -/
  | draft (source : String)
  /-- A person said or confirmed it; say who and when. -/
  | confirmed (who : String)
  /-- The agent filled it in; say why. It is an open question until a person confirms it. -/
  | inferred (why : String)
  deriving Repr, DecidableEq

def Provenance.kind : Provenance → String
  | .draft _ => "draft" | .confirmed _ => "confirmed" | .inferred _ => "inferred"

def Provenance.text : Provenance → String
  | .draft s => s!"from the draft: {s}"
  | .confirmed w => s!"confirmed by {w}"
  | .inferred w => s!"inferred by the agent, not confirmed: {w}"

/-- Still a question for the person. -/
def Provenance.isOpen : Provenance → Bool
  | .inferred _ => true
  | _ => false

/-- What an action does to the thing in one situation. There is no default:
a situation without a row is a question. -/
inductive Outcome where
  /-- The thing goes to this state. -/
  | to (state : String)
  /-- The action is accepted and the thing stays in the state it is in. Whatever
  else the action does is said in the row's `note`. -/
  | unchanged
  /-- The action is refused. -/
  | refused
  deriving Repr, DecidableEq

/-- One cell of the table, or a part of one when conditions split it. -/
structure Row where
  /-- A name history can refer to; it is the id of the row's requirement. -/
  id : String
  action : String
  /-- The state the thing is in. -/
  state : String
  /-- The conditions the row depends on, each with the value it must have. A
  condition not named here makes no difference to the row. -/
  when : List (String × Bool) := []
  outcome : Outcome
  origin : Provenance
  /-- What else happens, in one plain sentence ("The count of wrong passwords starts again."). -/
  note : String := ""

/-- Something that is true or not when an action arrives, and can decide what it does. -/
structure Cond where
  name : String
  /-- The sentence for when it holds ("it is the fifth wrong password in a row"). -/
  yes : String
  /-- The sentence for when it does not. -/
  no : String

/-- Something an action carries. -/
structure Input where
  name : String
  /-- What happens when it does not fit: missing, malformed, naming nothing the system knows. -/
  misfit : Option (String × Provenance) := none

/-- An action on the thing. -/
structure Act where
  name : String
  /-- What happens, as a clause ("a wrong password is given at sign-in"). -/
  say : String
  /-- Who may take it. -/
  who : Option (String × Provenance) := none
  inputs : List Input := []
  /-- The conditions of the table that make no difference to this action. -/
  ignores : List (String × Provenance) := []

/-- The decision table of one kind of thing. -/
structure Table where
  /-- The thing, in the person's word ("account"). -/
  entity : String
  states : List String
  actions : List Act
  conditions : List Cond := []
  rows : List Row
  /-- States nothing leaves, on purpose. -/
  final : List (String × Provenance) := []
  /-- Moves with no way back, on purpose: from, to. -/
  oneWay : List (String × String × Provenance) := []
  /-- Per state: what happens when nothing that takes the thing out of it ever arrives. -/
  stuck : List (String × String × Provenance) := []

/-- One item of a checklist: answered in the table, or a question. -/
structure Item where
  list : String
  ask : String
  isOpen : Bool

namespace Table

def say (T : Table) (action : String) : String :=
  ((T.actions.find? (·.name == action)).map (·.say)).getD action

def condText (T : Table) (c : String) (v : Bool) : String :=
  match T.conditions.find? (·.name == c) with
  | some k => if v then k.yes else k.no
  | none => s!"{c} is {v}"

/-- An action arriving in a state under some conditions, in words. -/
def situation (T : Table) (action state : String) (when : List (String × Bool)) : String :=
  s!"{T.say action} while the {T.entity} is {state}" ++ String.join (when.map fun (c, v) => s!", and {T.condText c v}")

def outcomeText (T : Table) (state : String) : Outcome → String
  | .to x => s!"the {T.entity} becomes {x}"
  | .unchanged => s!"the {T.entity} stays {state}"
  | .refused => "it is refused"

/-- The row as the sentence a person confirms or rejects. -/
def sentence (T : Table) (r : Row) : String :=
  s!"When {T.situation r.action r.state r.when}, {T.outcomeText r.state r.outcome}."
    ++ (if r.note == "" then "" else " " ++ r.note)

/-- The conditions that rows of this action name. -/
def mentions (T : Table) (action : String) : List String :=
  (T.conditions.map (·.name)).filter fun c => T.rows.any fun r => r.action == action && r.when.any (·.1 == c)

/-- Every combination of values of these conditions. -/
def assignments : List String → List (List (String × Bool))
  | [] => [[]]
  | c :: rest => (assignments rest).flatMap fun a => [(c, true) :: a, (c, false) :: a]

/-- The row speaks about this action in this state under these values. -/
def covers (r : Row) (action state : String) (values : List (String × Bool)) : Bool :=
  r.action == action && r.state == state
    && r.when.all fun (c, v) => values.all fun (c', v') => c' != c || v' == v

/-- Every situation the table has to decide: each action in each state, under
each combination of the conditions that action's rows name. -/
def situations (T : Table) : List (String × String × List (String × Bool)) :=
  T.actions.flatMap fun a => T.states.flatMap fun s => (assignments (T.mentions a.name)).map fun v => (a.name, s, v)

/-- The moves between two different states, each once: from, to, and an action that makes it. -/
def moves (T : Table) : List (String × String × String) :=
  (T.rows.filterMap fun r => match r.outcome with
    | .to x => if x != r.state then some (r.state, x, r.action) else none
    | _ => none).foldl (fun acc m => if acc.any (fun o => o.1 == m.1 && o.2.1 == m.2.1) then acc else acc ++ [m]) []

/-- The actions that take the thing out of a state: every one of them, also
when two make the same move. -/
def exits (T : Table) (state : String) : List String :=
  (T.rows.filterMap fun r => match r.outcome with
    | .to x => if r.state == state && x != state then some r.action else none
    | _ => none).eraseDups

/-- No row decides this action in this state when the conditions are as `value` says. -/
def undecided (T : Table) (action state : String) (value : String → Bool) : Bool :=
  !T.rows.any fun r => r.action == action && r.state == state && r.when.all fun (c, v) => value c == v

/-- The answers that are sentences and nothing else: who may take an action,
what happens to an input that does not fit, what happens when nothing arrives.
Each with a name to refer to it by (`who unlock`, `input complete_reset: the
reset link`, `stuck locked`). Nothing in the table checks them, so a part
that binds the table says for each what carries it (`Tabled.carried`). -/
def worded (T : Table) : List (String × String) :=
  T.actions.flatMap (fun a =>
    (a.who.map fun (w, _) => (s!"who {a.name}", s!"When {a.say}: {w} may do that.")).toList
    ++ a.inputs.filterMap fun i => i.misfit.map fun (m, _) =>
      (s!"input {a.name}: {i.name}", s!"When {a.say} and {i.name} does not fit: {m}"))
  ++ T.stuck.map fun (s, w, _) => (s!"stuck {s}", s!"When the {T.entity} is {s} and nothing that takes it out of there arrives: {w}")

/-- Everything in the table that carries a provenance, as the statement it makes. -/
def answers (T : Table) : List (String × Provenance) :=
  T.rows.map (fun r => (T.sentence r, r.origin))
    ++ T.actions.flatMap (fun a =>
      (a.who.map fun (w, p) => (s!"When {a.say}: {w} may do that.", p)).toList
      ++ a.inputs.filterMap (fun i => i.misfit.map fun (m, p) => (s!"When {a.say} and {i.name} does not fit: {m}", p))
      ++ a.ignores.map fun (c, p) => (s!"Whether {T.condText c true} makes no difference when {a.say}.", p))
    ++ T.final.map (fun (s, p) => (s!"Nothing takes the {T.entity} out of {s}.", p))
    ++ T.oneWay.map (fun (s, t, p) => (s!"Once the {T.entity} has gone from {s} to {t}, nothing takes it back.", p))
    ++ T.stuck.map (fun (s, w, p) => (s!"When the {T.entity} is {s} and nothing that takes it out of there arrives: {w}", p))

/-- The checklists, every item of them: what is answered and what is open. -/
def checklist (T : Table) : List Item :=
  -- every state against every action
  T.situations.map (fun (a, s, v) =>
    { list := "cells", isOpen := !T.rows.any (covers · a s v),
      ask := s!"When {T.situation a s v}: what happens? No row says. \"The {T.entity} stays {s}\" is an answer too, and it is the person's to give." })
  -- each condition, asked of the other actions on the same thing
  ++ T.conditions.flatMap (fun c =>
    match T.actions.find? fun a => (T.mentions a.name).contains c.name with
    | none => []
    | some user => (T.actions.filter fun b => !(T.mentions b.name).contains c.name).map fun b =>
      { list := "conditions", isOpen := !b.ignores.any (·.1 == c.name),
        ask := s!"Whether {c.yes} decides what happens when {user.say}. Does it make a difference when {b.say}?" })
  -- a way out of every state
  ++ T.states.map (fun s =>
    { list := "ways out", isOpen := (T.exits s).isEmpty && !T.final.any (·.1 == s),
      ask := s!"Nothing takes the {T.entity} out of {s}. Is that the end of it, or what takes it out?" })
  -- paired opposites
  ++ T.moves.map (fun (s, t, a) =>
    { list := "opposites",
      isOpen := !T.moves.any (fun m => m.1 == t && m.2.1 == s) && !T.oneWay.any (fun o => o.1 == s && o.2.1 == t),
      ask := s!"When {T.say a}, the {T.entity} can go from {s} to {t}, and nothing takes it back from {t} to {s}. What undoes it, or is there no way back?" })
  -- who may take each action
  ++ T.actions.map (fun a =>
    { list := "who", isOpen := a.who.isNone, ask := s!"When {a.say}: who may do that, and who may not?" })
  -- inputs that do not fit
  ++ T.actions.flatMap (fun a => a.inputs.map fun i =>
    { list := "inputs", isOpen := i.misfit.isNone,
      ask := s!"When {a.say}: what happens when {i.name} does not fit (missing, malformed, or naming nothing the system knows)?" })
  -- events that never arrive
  ++ (T.states.filter fun s => !(T.exits s).isEmpty).map (fun s =>
    { list := "never arrives", isOpen := !T.stuck.any (·.1 == s),
      ask := s!"The {T.entity} is {s}. What if nothing that takes it out of there ever arrives ({"; ".intercalate ((T.exits s).map T.say)})? "
        ++ s!"Does it stay {s} for ever, or does something end the wait?" })
  -- what the agent inferred is open until a person confirms it
  ++ T.answers.map (fun (what, p) =>
    { list := "inferred", isOpen := p.isOpen, ask := s!"{what} This is {p.text}. Is it right?" })

/-- The names of the checklists, in the order they are shown. -/
def lists : List String := ["cells", "conditions", "ways out", "opposites", "who", "inputs", "never arrives", "inferred"]

/-- Per checklist: how many items it has, and how many are open. -/
def measure (T : Table) : List (String × Nat × Nat) :=
  let items := T.checklist
  lists.map fun l => (l, (items.filter (·.list == l)).length, (items.filter fun i => i.list == l && i.isOpen).length)

/-- The questions for the person: the open items. -/
def questions (T : Table) : List Item := T.checklist.filter (·.isOpen)

/-- What is wrong with the table itself. Consistency: no situation gets two
different outcomes. The rest is a table that contradicts itself or names
something it does not have. -/
def problems (T : Table) : List String :=
  let states := T.states
  let acts := T.actions.map (·.name)
  let conds := T.conditions.map (·.name)
  let twice (l : List String) : List String := (l.filter fun x => (l.filter (· == x)).length > 1).eraseDups
  (twice (T.rows.map (·.id))).map (s!"the row id {·} is used twice")
  ++ (twice states).map (s!"the state \"{·}\" is listed twice")
  ++ (twice acts).map (s!"the action `{·}` is listed twice")
  ++ T.rows.flatMap (fun r =>
    (if acts.contains r.action then [] else [s!"{r.id} names the action `{r.action}`, which the table does not have"])
    ++ (if states.contains r.state then [] else [s!"{r.id} names the state \"{r.state}\", which the table does not have"])
    ++ (match r.outcome with
      | .to x => if !states.contains x then [s!"{r.id} goes to the state \"{x}\", which the table does not have"]
        else if x == r.state then [s!"{r.id} goes to the state it is in; say `.unchanged`"] else []
      | _ => [])
    ++ ((r.when.filter fun (c, v) => r.when.contains (c, !v)).map (·.1)).eraseDups.map (fun c =>
      s!"{r.id} wants `{c}` both to hold and not to hold, so it never applies")
    ++ (r.when.filter fun (c, _) => !conds.contains c).map fun (c, _) => s!"{r.id} names the condition `{c}`, which the table does not have")
  ++ T.situations.filterMap (fun (a, s, v) =>
    let rs := T.rows.filter (covers · a s v)
    if (rs.map (·.outcome)).eraseDups.length > 1
    then some s!"{", ".intercalate (rs.map (·.id))} say different things for one situation: {T.situation a s v}"
    else none)
  ++ T.actions.flatMap (fun a => (a.ignores.filter fun (c, _) => (T.mentions a.name).contains c).map fun (c, _) =>
    s!"`{a.name}` is said not to depend on `{c}`, and a row of it does")
  ++ (T.final.filter fun (s, _) => !(T.exits s).isEmpty).map (fun (s, _) =>
    s!"\"{s}\" is said to be final, and a row leaves it")
  ++ (conds.filter fun c => !T.rows.any fun r => r.when.any (·.1 == c)).map (fun c =>
    s!"the condition `{c}` is listed and no row names it")
  -- the other answers name states and conditions of the table too
  ++ ((T.final.map (·.1) ++ T.stuck.map (·.1) ++ T.oneWay.flatMap (fun (s, t, _) => [s, t])).filter (!states.contains ·)).eraseDups.map (fun s =>
    s!"`final`, `oneWay` or `stuck` names the state \"{s}\", which the table does not have")
  ++ T.actions.flatMap (fun a => (a.ignores.filter fun (c, _) => !conds.contains c).map fun (c, _) =>
    s!"`{a.name}` is said not to depend on `{c}`, which the table does not have")
  ++ (T.oneWay.filter fun (s, t, _) => T.moves.any fun m => m.1 == t && m.2.1 == s).map (fun (s, t, _) =>
    s!"from \"{s}\" to \"{t}\" is said to have no way back, and a row goes back")

end Table

/-! ## The engine on a small table

A lock that is drawn from one sentence: "a wrong code locks the door". -/

private def door : Table where
  entity := "door"
  states := ["open", "locked"]
  conditions := [{ name := "third", yes := "it is the third wrong code", no := "it is not yet the third wrong code" }]
  actions := [
    { name := "wrong_code", say := "a wrong code is entered", inputs := [{ name := "the code" }] },
    { name := "right_code", say := "the right code is entered" }]
  rows := [
    { id := "D-1", action := "wrong_code", state := "open", when := [("third", true)], outcome := .to "locked",
      origin := .draft "sentence 1" },
    { id := "D-2", action := "right_code", state := "open", outcome := .unchanged,
      origin := .inferred "the draft does not say; nothing seemed to change" }]

private def openOf (l : String) : List String := ((door.questions.filter (·.list == l)).map (·.ask))

-- every state against every action: 2 × 2 for the action with a condition, 2 for the other; "unchanged" is not assumed
#guard door.measure.lookup "cells" == some (6, 4)
#guard (openOf "cells").head? == some
  "When a wrong code is entered while the door is open, and it is not yet the third wrong code: what happens? No row says. \"The door stays open\" is an answer too, and it is the person's to give."
-- the condition of one action is asked of the other
#guard openOf "conditions" == ["Whether it is the third wrong code decides what happens when a wrong code is entered. Does it make a difference when the right code is entered?"]
-- lock without unlock, and a state nothing leaves
#guard openOf "opposites" == ["When a wrong code is entered, the door can go from open to locked, and nothing takes it back from locked to open. What undoes it, or is there no way back?"]
#guard openOf "ways out" == ["Nothing takes the door out of locked. Is that the end of it, or what takes it out?"]
#guard door.measure.lookup "who" == some (2, 2)
#guard openOf "inputs" == ["When a wrong code is entered: what happens when the code does not fit (missing, malformed, or naming nothing the system knows)?"]
#guard (openOf "never arrives").length == 1
-- an inferred row fills its cell and stays a question
#guard openOf "inferred" == ["When the right code is entered while the door is open, the door stays open. This is inferred by the agent, not confirmed: the draft does not say; nothing seemed to change. Is it right?"]
#guard door.problems.isEmpty

/-- The same table with every item answered by a person. -/
private def doorAnswered : Table :=
  let ann := Provenance.confirmed "Ann, 2026-11-28"
  { door with
    actions := [
      { name := "wrong_code", say := "a wrong code is entered", who := some ("anyone at the door", ann),
        inputs := [{ name := "the code", misfit := some ("it counts as a wrong code.", ann) }] },
      { name := "right_code", say := "the right code is entered", who := some ("anyone at the door", ann),
        ignores := [("third", ann)] }]
    rows := [
      { id := "D-1", action := "wrong_code", state := "open", when := [("third", true)], outcome := .to "locked", origin := .draft "sentence 1" },
      { id := "D-2", action := "right_code", state := "open", outcome := .unchanged, origin := ann },
      { id := "D-3", action := "wrong_code", state := "open", when := [("third", false)], outcome := .unchanged, origin := ann },
      { id := "D-4", action := "wrong_code", state := "locked", outcome := .refused, origin := ann },
      { id := "D-5", action := "right_code", state := "locked", outcome := .to "open", origin := ann }]
    stuck := [("open", "it stays open.", ann), ("locked", "it stays locked.", ann)] }

#guard doorAnswered.questions.isEmpty
#guard doorAnswered.problems.isEmpty
-- consistency: two rows that decide one situation differently
#guard ({ doorAnswered with rows := doorAnswered.rows ++ [
    ({ id := "D-6", action := "wrong_code", state := "locked", outcome := .unchanged, origin := .draft "sentence 2" } : Row)] }).problems
  == ["D-4, D-6 say different things for one situation: a wrong code is entered while the door is locked, and it is the third wrong code",
      "D-4, D-6 say different things for one situation: a wrong code is entered while the door is locked, and it is not yet the third wrong code"]
#guard ({ doorAnswered with final := [("locked", .draft "sentence 3")] }).problems == ["\"locked\" is said to be final, and a row leaves it"]
-- a name the table does not have, in an answer that is not a row
#guard ({ doorAnswered with final := [("lokced", .draft "sentence 3")] }).problems
  == ["`final`, `oneWay` or `stuck` names the state \"lokced\", which the table does not have"]
-- a row that can never apply, a row that goes where it is, a condition nobody uses
#guard ({ doorAnswered with
    conditions := doorAnswered.conditions ++ [({ name := "night", yes := "it is night", no := "it is day" } : Cond)]
    rows := doorAnswered.rows.drop 2 ++ [
      ({ id := "D-1", action := "wrong_code", state := "open", when := [("third", true), ("third", false)], outcome := .to "locked", origin := .draft "1" } : Row),
      { id := "D-2", action := "right_code", state := "open", outcome := .to "open", origin := .draft "1" }] }).problems
  == ["D-1 wants `third` both to hold and not to hold, so it never applies", "D-2 goes to the state it is in; say `.unchanged`",
      "the condition `night` is listed and no row names it"]
-- two actions that make the same move are both ways out
#guard ({ doorAnswered with
    actions := doorAnswered.actions ++ [({ name := "master_key", say := "the master key is used" } : Act)]
    rows := doorAnswered.rows ++ [
      ({ id := "D-7", action := "master_key", state := "locked", outcome := .to "open", origin := .draft "1" } : Row)] }).exits "locked"
  == ["right_code", "master_key"]
#guard doorAnswered.worded.map (·.1) == ["who wrong_code", "input wrong_code: the code", "who right_code", "stuck open", "stuck locked"]

end Spec
