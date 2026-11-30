import Spec.Check
import Areas.Account.Model
import Areas.Account.Draft

/-!
The account area: what it requires is one decision table, drawn from a draft
of four sentences (`Areas/Account/Draft.lean`) and filled in with the person's
answers to what discovery asked. Every row is a requirement; nothing else is.

Three things are left open on purpose, to show what an open item looks like:
the cell for the right password while a reset is pending, what ends a reset
that is never completed, and one row the agent inferred.
-/

namespace Account
open Spec

def users : List UserId := ["alice", "mallory"]

def userOf : Action → UserId
  | .login u | .login_failed u | .request_reset u | .complete_reset u | .unlock u => u

def accountView (u : UserId) (s : State) : String :=
  match s.status.get? u with
  | none => "no account"
  | some .Open => "open"
  | some .Locked => "locked"
  | some .ResetPending => "reset pending"

private def owner : Provenance := .confirmed "the product owner, 2026-11-28"

/-- The email address a sign-in or a reset names, and what was answered about one that does not fit. -/
private def address : Input :=
  { name := "the email address",
    misfit := some ("a malformed address is refused before it gets here; an address no account goes by is the state \"no account\".", owner) }

/-- The table after the answers. "no account" came out of the question about
an email address that does not fit: it is a state like the others, and every
action is decided in it. -/
def table : Table where
  entity := "account"
  states := ["no account", "open", "locked", "reset pending"]
  conditions := draft.conditions
  actions := [
    { name := "login", say := "the right password is given at sign-in",
      who := some ("anyone who can reach the sign-in page", owner),
      inputs := [address],
      ignores := [("fifth", owner)] },
    { name := "login_failed", say := "a wrong password is given at sign-in",
      who := some ("anyone who can reach the sign-in page", owner),
      inputs := [address] },
    { name := "request_reset", say := "a reset link is asked for",
      who := some ("anyone who can reach the sign-in page", owner),
      inputs := [address],
      ignores := [("fifth", owner)] },
    { name := "complete_reset", say := "a new password is set with the reset link",
      who := some ("whoever holds the reset link", owner),
      inputs := [
        { name := "the reset link", misfit := some ("a link that is not the account's latest is refused.", owner) },
        { name := "the new password", misfit := some ("a password that breaks the password rules is refused, and the reset stays pending.", owner) }],
      ignores := [("fifth", owner)] },
    { name := "unlock", say := "the account is unlocked by hand",
      who := some ("an administrator", .draft "sentence 4"),
      ignores := [("fifth", owner)] }]
  rows := [
    -- the right password
    { id := "ACC-01", action := "login", state := "open", outcome := .unchanged, origin := owner,
      note := "The count of wrong passwords starts again." },
    { id := "ACC-07", action := "login", state := "no account", outcome := .refused, origin := owner },
    { id := "ACC-08", action := "login", state := "locked", outcome := .refused, origin := owner },
    -- a wrong password
    { id := "ACC-02", action := "login_failed", state := "open", when := [("fifth", true)], outcome := .to "locked",
      origin := .draft "sentence 2" },
    { id := "ACC-03", action := "login_failed", state := "open", when := [("fifth", false)], outcome := .unchanged, origin := owner,
      note := "The count of wrong passwords goes up by one." },
    { id := "ACC-09", action := "login_failed", state := "no account", outcome := .refused, origin := owner },
    { id := "ACC-10", action := "login_failed", state := "locked", outcome := .refused, origin := owner },
    { id := "ACC-11", action := "login_failed", state := "reset pending", when := [("fifth", true)], outcome := .to "locked", origin := owner },
    { id := "ACC-12", action := "login_failed", state := "reset pending", when := [("fifth", false)], outcome := .unchanged, origin := owner,
      note := "The count of wrong passwords goes up by one." },
    -- a reset link is asked for
    { id := "ACC-04", action := "request_reset", state := "open", outcome := .to "reset pending", origin := .draft "sentence 3" },
    { id := "ACC-13", action := "request_reset", state := "no account", outcome := .unchanged, origin := owner },
    { id := "ACC-14", action := "request_reset", state := "locked", outcome := .to "reset pending", origin := owner },
    { id := "ACC-15", action := "request_reset", state := "reset pending", outcome := .unchanged,
      origin := .inferred "nobody said what a second request does; assumed that a new link replaces the first" },
    -- a new password is set
    { id := "ACC-05", action := "complete_reset", state := "reset pending", outcome := .to "open", origin := .draft "sentence 3",
      note := "The count of wrong passwords starts again." },
    { id := "ACC-16", action := "complete_reset", state := "no account", outcome := .refused, origin := owner },
    { id := "ACC-17", action := "complete_reset", state := "open", outcome := .refused, origin := owner },
    { id := "ACC-18", action := "complete_reset", state := "locked", outcome := .refused, origin := owner },
    -- unlocked by hand
    { id := "ACC-06", action := "unlock", state := "locked", outcome := .to "open", origin := .draft "sentence 4",
      note := "The count of wrong passwords starts again." },
    { id := "ACC-19", action := "unlock", state := "no account", outcome := .refused, origin := owner },
    { id := "ACC-20", action := "unlock", state := "open", outcome := .refused, origin := owner },
    { id := "ACC-21", action := "unlock", state := "reset pending", outcome := .refused, origin := owner }]
  final := [("no account", owner)]
  stuck := [
    ("open", "it stays open.", owner),
    ("locked", "it stays locked until an administrator unlocks it or a reset link is asked for.", owner)]

/-! What the model leaves out, said once: the table's answers that are sentences only name these as what carries them. -/
def whoIsNotModelled : String :=
  "Who may take an action is not modelled: every action arrives as allowed. That anyone at the sign-in page may sign in or ask for a link, that only the holder of the link may set a new password, and that only an administrator may unlock an account, is said in the table and checked nowhere."
def addressIsWellFormed : String :=
  "A malformed email address is not modelled: an address arrives well formed, and either an account goes by it or none does."
def linkIsNotModelled : String :=
  "The reset link itself is not modelled, nor are the password rules: a new password that is set is one that came with the account's latest link and keeps the rules."
def timeIsNotModelled : String :=
  "Time is not modelled: nothing happens to an account unless one of the five actions arrives."

/-- The table on the model. -/
def accounts : Tabled State Action where
  table := table
  about := fun
    | .login _ => some "login"
    | .login_failed _ => some "login_failed"
    | .request_reset _ => some "request_reset"
    | .complete_reset _ => some "complete_reset"
    | .unlock _ => some "unlock"
  stateOf := fun s a => accountView (userOf a) s
  holds := fun c s a => c == "fifth" && isFifth s (userOf a)
  also :=
    let startsAgain : State → Action → State → Bool := fun _ a t => attemptsOf t (userOf a) == 0
    let oneMore : State → Action → State → Bool := fun s a t => attemptsOf t (userOf a) == attemptsOf s (userOf a) + 1
    [("ACC-01", startsAgain), ("ACC-05", startsAgain), ("ACC-06", startsAgain), ("ACC-03", oneMore), ("ACC-12", oneMore)]
  carried :=
    ["login", "login_failed", "request_reset", "complete_reset", "unlock"].map (fun a => (s!"who {a}", whoIsNotModelled))
    ++ ["login", "login_failed", "request_reset"].map (fun a => (s!"input {a}: the email address", addressIsWellFormed))
    ++ [("input complete_reset: the reset link", linkIsNotModelled), ("input complete_reset: the new password", linkIsNotModelled),
        ("stuck open", timeIsNotModelled), ("stuck locked", timeIsNotModelled)]

-- what is still open after the answers: one cell, one wait, one inferred row
#guard table.problems.isEmpty
#guard table.questions.map (·.list) == ["cells", "never arrives", "inferred"]
#guard table.measure == [
  ("cells", 24, 1), ("conditions", 4, 0), ("ways out", 4, 0), ("opposites", 6, 0),
  ("who", 5, 0), ("inputs", 5, 0), ("never arrives", 3, 1), ("inferred", 38, 1)]

def area : Area State Action where
  name := "account"
  init := init
  step := apply
  actions := users.flatMap fun u => [.login u, .login_failed u, .request_reset u, .complete_reset u, .unlock u]
  tables := [accounts]
  requirements := accounts.requirements
  journeys := [
    { id := "J-001",
      about := "Account",
      sources := ["the draft, sentence 1"], title := "Signing in",
      goal := "A user wants to use the service.",
      steps := [
        .step "The user signs in with the right password." [.login "alice"]] },
    { id := "J-002",
      about := "Account",
      sources := ["the draft, sentences 2 and 4"], title := "Wrong passwords lock an account",
      goal := "Someone keeps trying wrong passwords on an account; the account is locked until an administrator opens it again.",
      steps := [
        .step "A wrong password is tried on the account; the fifth one in a row locks it." (List.replicate 5 (.login_failed "alice")),
        .step "An administrator unlocks the account." [.unlock "alice"]] },
    { id := "J-003",
      about := "Account",
      sources := ["the draft, sentence 3"], title := "Resetting a forgotten password",
      goal := "A user who forgot the password wants to get back in.",
      steps := [
        .step "The user asks for a reset link." [.request_reset "alice"],
        .step "The user sets a new password with the link." [.complete_reset "alice"]] }]
  walkthroughs := [
    { id := "W-001", journey := "J-002",
      sources := ["written for this example"], title := "Locked out",
      goal := "Someone tries wrong passwords on Alice's account until it locks, and Alice then tries to get in.",
      moments := [
        .step "A wrong password is tried on Alice's account." (.login_failed "alice"),
        .step "A second." (.login_failed "alice"),
        .step "A third." (.login_failed "alice"),
        .outcome "A fourth. The account is still open." (.login_failed "alice") (fun s => accountView "alice" s == "open"),
        .outcome "The fifth locks the account." (.login_failed "alice") (fun s => accountView "alice" s == "locked"),
        .refusal "Alice gives the right password and is turned away." (.login "alice"),
        .refusal "Another wrong password is turned away too, and counts for nothing." (.login_failed "alice"),
        .refusal "Nobody asked for a reset link, so a new password cannot be set." (.complete_reset "alice"),
        .outcome "An administrator unlocks the account." (.unlock "alice")
          (fun s => accountView "alice" s == "open" && attemptsOf s "alice" == 0),
        .refusal "Unlocking it a second time is turned down: it is not locked." (.unlock "alice")] },
    { id := "W-002", journey := "J-001",
      sources := ["the product owner's answer to: what happens when the email address does not fit?"],
      title := "A name no account goes by",
      goal := "Someone tries the sign-in page with an email address that has no account.",
      moments := [
        .refusal "Signing in is turned away, whatever the password." (.login "mallory"),
        .refusal "A wrong password is turned away the same way, and nothing is counted." (.login_failed "mallory"),
        .outcome "Asking for a reset link is accepted like for anyone, and nothing happens." (.request_reset "mallory")
          (fun s => accountView "mallory" s == "no account"),
        .refusal "A new password cannot be set." (.complete_reset "mallory"),
        .refusal "There is nothing for an administrator to unlock." (.unlock "mallory")] },
    { id := "W-003", journey := "J-003",
      sources := ["written for this example"], title := "Wrong passwords while a reset is pending",
      goal := "Alice asks for a reset link, and wrong passwords keep arriving before she uses it.",
      moments := [
        .outcome "Alice asks for a reset link." (.request_reset "alice") (fun s => accountView "alice" s == "reset pending"),
        .outcome "A wrong password is tried. The reset stays pending." (.login_failed "alice")
          (fun s => accountView "alice" s == "reset pending" && attemptsOf s "alice" == 1),
        .step "Alice asks for a link again." (.request_reset "alice"),
        .refusal "An administrator cannot unlock the account: it is not locked." (.unlock "alice"),
        .step "A second wrong password." (.login_failed "alice"),
        .step "A third." (.login_failed "alice"),
        .step "A fourth." (.login_failed "alice"),
        .outcome "The fifth locks the account, and the reset is off." (.login_failed "alice")
          (fun s => accountView "alice" s == "locked"),
        .outcome "Alice asks for a reset link for the locked account." (.request_reset "alice")
          (fun s => accountView "alice" s == "reset pending"),
        .outcome "She sets a new password, and the account is open again." (.complete_reset "alice")
          (fun s => accountView "alice" s == "open" && attemptsOf s "alice" == 0),
        .refusal "The link does not work a second time." (.complete_reset "alice")] }]
  views := users.map (fun u => (s!"account of {u}", accountView u))
    ++ users.map (fun u => (s!"wrong passwords in a row for {u}", fun s => toString (attemptsOf s u)))
  lifecycles := [("account", fun s => users.map (accountView · s))]
  assumptions := [
    "One user with an account (alice) and one without (mallory) stand for any number of them.",
    "Accounts are made and removed elsewhere: alice has hers from the start, and mallory never gets one.",
    "Checking the password is outside the model: a sign-in arrives already known to be right or wrong.",
    linkIsNotModelled, addressIsWellFormed, whoIsNotModelled, timeIsNotModelled,
    "Sending the email with the link is not modelled, nor is what the person is told: that sign-in and a request for a link answer the same whether or not there is an account is the product owner's answer, and nothing here checks it."]

def entry : Entry := area.entry

end Account
