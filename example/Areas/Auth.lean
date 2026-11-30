import Spec.Check
import Areas.Auth.Proofs.atMostOneActiveSession
import Areas.Auth.Proofs.noSessionWhileLocked
import Areas.Auth.Proofs.noAccessWithInvalidToken
import Areas.Auth.Proofs.noEarlyLockout
import Areas.Auth.Proofs.noEarlyExpiry

/-!
The auth area: what is claimed about the model, and the scope it is searched in.

What it requires of an account is a decision table (`table`), bound to the
model (`accounts`): every row is a requirement. What it requires of a session
is still written by hand (REQ-002, REQ-004), which shows the two side by side.

The table holds what the earlier specification and the walkthroughs said, and
nothing else. Where the model does something nobody said, the row is marked
as inferred, and where nobody said anything, there is no answer: both are
open questions, and the checks below state what discovery asks.
-/

namespace Auth
open Spec

def users : List UserId := ["alice", "bob"]
def sids : List SessionId := ["s1", "s2"]

def sessionView (sid : SessionId) (s : State) : String :=
  match s.sessions.get? sid with
  | none => "no session"
  | some .Active => "active"
  | some .Expired => "expired"
  | some .LoggedOut => "logged out"

def accountView (uid : UserId) (s : State) : String :=
  if isLocked s uid then "locked" else "unlocked"


def userOf : Action → UserId
  | .login u _ | .login_failed u | .unlock_account u => u
  | _ => ""

private def quint : Provenance := .draft "the earlier Quint specification of this example"

/-- What every action on an account does, in each state of the account. -/
def table : Table where
  entity := "account"
  states := ["unlocked", "locked"]
  conditions := [
    { name := "signed in", yes := "the user already has an active session", no := "the user has no active session" },
    { name := "used", yes := "the session id was used before", no := "the session id is fresh" },
    { name := "fifth", yes := "it is the fifth wrong password in a row", no := "it is not yet the fifth wrong password in a row" }]
  actions := [
    { name := "login", say := "the right password is given at sign-in", inputs := [{ name := "the user name" }] },
    { name := "login_failed", say := "a wrong password is given at sign-in", inputs := [{ name := "the user name" }] },
    { name := "unlock_account", say := "the account is unlocked by hand", inputs := [{ name := "the user name" }],
      who := some ("an administrator", .draft "the earlier specification's journey 'Locked out'") }]
  rows := [
    { id := "ACC-01", action := "login", state := "unlocked", when := [("signed in", false), ("used", false)],
      outcome := .unchanged, origin := quint,
      note := "The session becomes active and belongs to the user, and the count of wrong passwords starts again." },
    { id := "ACC-02", action := "login", state := "unlocked", when := [("signed in", true)], outcome := .refused,
      origin := .draft "walkthrough W-001, written for this example" },
    { id := "ACC-03", action := "login", state := "unlocked", when := [("used", true)], outcome := .refused,
      origin := .inferred "the model refuses a session id that was used before, and nobody said so" },
    { id := "ACC-04", action := "login", state := "locked", outcome := .refused, origin := quint },
    { id := "ACC-05", action := "login_failed", state := "unlocked", when := [("fifth", false)], outcome := .unchanged, origin := quint,
      note := "The count of wrong passwords goes up by one." },
    { id := "ACC-06", action := "login_failed", state := "unlocked", when := [("fifth", true)], outcome := .to "locked", origin := quint,
      note := "The count of wrong passwords goes up by one, and every active session of the user ends." },
    { id := "ACC-07", action := "login_failed", state := "locked", outcome := .refused,
      origin := .inferred "the model refuses a wrong password on a locked account and counts nothing, and nobody said so" },
    { id := "ACC-08", action := "unlock_account", state := "locked", outcome := .to "unlocked",
      origin := .inferred "the journey 'Locked out' says an administrator unlocks the account; that the count starts again is what the model does, and nobody said so",
      note := "The count of wrong passwords starts again." }]

def whoIsNotModelled : String :=
  "Who may take an action is not modelled: every action arrives as allowed. That only an administrator may unlock an account is said in the table and checked nowhere."

/-- The table on the model. -/
def accounts : Tabled State Action where
  table := table
  about := fun
    | .login _ _ => some "login"
    | .login_failed _ => some "login_failed"
    | .unlock_account _ => some "unlock_account"
    | _ => none
  stateOf := fun s a => accountView (userOf a) s
  holds := fun c s a => match c, a with
    | "signed in", .login u _ => (activeSessionsOf s u).size != 0
    | "used", .login _ sid => s.sessions.contains sid
    | "fifth", .login_failed u => decide (attemptsOf s u + 1 ≥ MAX_FAILED_ATTEMPTS)
    | _, _ => false
  also := [
    ("ACC-01", fun _ a t => match a with
      | .login u sid => isActive t sid && t.sessionOwner.get sid == u
          && (activeSessionsOf t u).contains sid && attemptsOf t u == 0
      | _ => true),
    ("ACC-05", fun s a t => attemptsOf t (userOf a) == attemptsOf s (userOf a) + 1),
    ("ACC-06", fun s a t => attemptsOf t (userOf a) == attemptsOf s (userOf a) + 1
      && t.sessions.keySet.all fun sid => t.sessionOwner.get sid != userOf a || !isActive t sid),
    ("ACC-08", fun _ a t => attemptsOf t (userOf a) == 0)]
  carried := [("who unlock_account", whoIsNotModelled)]

private def asked (list : String) : List String := (table.questions.filter (·.list == list)).map (·.ask)

#guard table.problems.isEmpty
-- what the table leaves open, list by list: (items, open)
#guard table.measure == [
  ("cells", 14, 1), ("conditions", 6, 6), ("ways out", 2, 0), ("opposites", 2, 0),
  ("who", 3, 2), ("inputs", 3, 3), ("never arrives", 2, 2), ("inferred", 9, 3)]
-- every state against every action: nobody said what unlocking does to an account that is not locked
#guard (asked "cells").head? == some
  "When the account is unlocked by hand while the account is unlocked: what happens? No row says. \"The account stays unlocked\" is an answer too, and it is the person's to give."
-- a condition of one action is asked of the others
#guard (asked "conditions").contains
  "Whether the user already has an active session decides what happens when the right password is given at sign-in. Does it make a difference when the account is unlocked by hand?"
-- inputs that do not fit: the user nobody knows, which no source mentions
#guard (asked "inputs").head? == some
  "When the right password is given at sign-in: what happens when the user name does not fit (missing, malformed, or naming nothing the system knows)?"
-- events that never arrive: an account that nobody unlocks
#guard (asked "never arrives").contains
  "The account is locked. What if nothing that takes it out of there ever arrives (the account is unlocked by hand)? Does it stay locked for ever, or does something end the wait?"
-- what the model does and nobody said is a question, not a requirement taken as given
#guard (asked "inferred").length == 3

def area : Area State Action where
  name := "auth"
  init := init
  step := apply
  actions :=
    (users.flatMap fun u => sids.map fun sid => Action.login u sid)
      ++ sids.map .logout ++ users.map .login_failed ++ sids.map .expire_session
      ++ users.map .unlock_account ++ [.tick]
  -- the clock is unbounded; the search stops one tick past the timeout
  bound := fun s => s.idleFor.keySet.all fun sid => decide (idleOf s sid ≤ MAX_SESSION_AGE + 1)
  invariants := [
    { id := "INV-001",
      sources := ["the earlier Quint specification of this example"], text := "A user has at most one active session.",
      holds := atMostOneActiveSession,
      proof := some ⟨Proofs.atMostOneActiveSession.atMostOneActiveSession_holds⟩ },
    { id := "INV-002",
      sources := ["the earlier Quint specification of this example"], text := "A locked account has no active session.",
      holds := noSessionWhileLocked,
      proof := some ⟨Proofs.noSessionWhileLocked.noSessionWhileLocked_holds⟩ },
    { id := "INV-003",
      sources := ["the earlier Quint specification of this example"], text := "An expired or logged-out session is never in a user's active set.",
      holds := noAccessWithInvalidToken,
      proof := some ⟨Proofs.noAccessWithInvalidToken.noAccessWithInvalidToken_holds⟩ },
    { id := "INV-004",
      sources := ["the earlier Quint specification of this example"], text := "Below five failed attempts the account stays unlocked.",
      holds := noEarlyLockout,
      proof := some ⟨Proofs.noEarlyLockout.noEarlyLockout_holds⟩ },
    { id := "INV-005",
      sources := ["the earlier Quint specification of this example"], text := "No session expires before it has been idle longer than the timeout.",
      holds := noEarlyExpiry,
      proof := some ⟨Proofs.noEarlyExpiry.noEarlyExpiry_holds⟩ }]
  tables := [accounts]
  requirements := accounts.requirements ++ [
    { id := "REQ-002",
      sources := ["the earlier Quint specification of this example"],
      text := "When the user logs out of an active session, the session is logged out.",
      when := fun s a => match a with
        | .logout sid => isActive s sid
        | _ => false,
      shall := fun _ a t => match a with
        | .logout sid => statusOf t.sessions sid == .LoggedOut
        | _ => true },
    { id := "REQ-004",
      sources := ["the earlier Quint specification of this example"],
      text := "When an active session has been idle longer than the timeout and is expired, it becomes expired.",
      when := fun s a => match a with
        | .expire_session sid => isActive s sid && decide (idleOf s sid > MAX_SESSION_AGE)
        | _ => false,
      shall := fun _ a t => match a with
        | .expire_session sid => statusOf t.sessions sid == .Expired
        | _ => true }]
  journeys := [
    { id := "J-001",
      about := "Session",
      sources := ["written for this example"], title := "Signing in and out",
      goal := "A user wants to use the service and then leave it.",
      steps := [
        .step "The user signs in." [.login "alice" "s1"],
        .step "The user signs out." [.logout "s1"]] },
    { id := "J-002",
      about := "Session",
      sources := ["written for this example"], title := "A session left idle expires",
      goal := "A user signs in and walks away; the service ends the session by itself.",
      given := "A user is signed in.",
      setup := [.login "alice" "s1"],
      steps := [
        .step "Time passes with nothing happening in the session." [.tick, .tick, .tick, .tick],
        .step "The session expires." [.expire_session "s1"]] },
    { id := "J-003",
      about := "Account",
      sources := ["the earlier specification's journey 'Locked out'"], title := "Wrong passwords lock an account",
      goal := "Someone keeps trying wrong passwords on an account; the account is locked until an administrator opens it again.",
      steps := [
        .step "A wrong password is tried on the account; the fifth one locks it." (List.replicate 5 (.login_failed "bob")),
        .step "An administrator unlocks the account." [.unlock_account "bob"],
        .step "The user signs in again." [.login "bob" "s1"]] }]
  walkthroughs := [
    { id := "W-001", journey := "J-001",
      sources := ["written for this example"], title := "Signing in twice",
      goal := "Alice wants to use the service and then leave it.",
      moments := [
        .outcome "Alice signs in; she has exactly this one session." (.login "alice" "s1")
          (fun s => isActive s "s1" && activeSessionsOf s "alice" == FSet.ofList ["s1"]),
        .refusal "She tries to sign in a second time while still signed in, and is turned away." (.login "alice" "s2"),
        .outcome "She signs out." (.logout "s1") (fun s => statusOf s.sessions "s1" == .LoggedOut),
        .refusal "She tries the session she just left again, and is turned away." (.login "alice" "s1"),
        .step "Later she signs in again." (.login "alice" "s2")] },
    { id := "W-002", journey := "J-003",
      sources := ["the earlier specification's journey 'Locked out'"], title := "Locked out while signed in",
      goal := "Someone tries wrong passwords on Alice's account while she is signed in.",
      moments := [
        .step "Alice signs in." (.login "alice" "s1"),
        .step "A wrong password is tried on her account." (.login_failed "alice"),
        .step "And a second one." (.login_failed "alice"),
        .step "A third." (.login_failed "alice"),
        .outcome "A fourth. The account is still open." (.login_failed "alice") (fun s => !isLocked s "alice"),
        .outcome "The fifth wrong password locks the account and ends her session." (.login_failed "alice")
          (fun s => isLocked s "alice" && !isActive s "s1" && attemptsOf s "alice" == 5),
        .refusal "Alice tries to sign in again and is turned away." (.login "alice" "s2"),
        .refusal "Another wrong password is turned away too." (.login_failed "alice"),
        .step "An administrator unlocks the account." (.unlock_account "alice"),
        .step "Alice signs in again." (.login "alice" "s2")] },
    { id := "W-003", journey := "J-002",
      sources := ["written for this example"], title := "Left idle",
      goal := "Alice signs in and then walks away from her desk.",
      moments := [
        .step "Alice signs in." (.login "alice" "s1"),
        .step "Time passes." .tick,
        .step "More time passes." .tick,
        .outcome "And more: she has now been idle for three time units, and is still signed in." .tick
          (fun s => isActive s "s1" && idleOf s "s1" == 3),
        .refusal "That is not yet long enough for the session to expire." (.expire_session "s1"),
        .step "One more time unit passes." .tick,
        .outcome "Now the session expires." (.expire_session "s1") (fun s => statusOf s.sessions "s1" == .Expired),
        .step "Back at her desk, Alice signs in again." (.login "alice" "s2")] }]
  views := sids.map (fun x => (s!"session {x}", sessionView x))
    ++ users.map (fun u => (s!"account of {u}", accountView u))
    ++ users.map (fun u => (s!"failed sign-ins of {u}", fun s => toString (attemptsOf s u)))
  lifecycles := [
    ("session", fun s => sids.map (sessionView · s)),
    ("account", fun s => users.map (accountView · s))]
  assumptions := [
    "Two users (alice, bob) and two sessions (s1, s2) stand for any number of them.",
    "Time is counted in ticks while a session is idle; the search stops one tick past the session timeout, so nothing is claimed about what happens long after a session expired.",
    "Checking the password is outside the model: a login arrives already known to be right or wrong.",
    whoIsNotModelled]
  code := some {
    adapter := ["python3", "adapters/python.py"]
    paths := ["app/auth.py"]
    setup := "from app.auth import AuthService
class Clock:
    now = 0
    def tick(self):
        self.now += 1
clock = Clock()
system = AuthService(lambda: clock.now)"
    actions := [
      ("login", "system.login({0}, {1})"),
      ("login_failed", "system.record_failed_login({0})"),
      ("logout", "system.logout({0})"),
      ("expire_session", "system.expire({0})"),
      ("unlock_account", "system.unlock({0})"),
      ("tick", "clock.tick()")]
    observe := users.flatMap (fun u => [
        (s!"locked {u}", fun s => toString (isLocked s u), s!"system.is_locked('{u}')"),
        (s!"failed attempts {u}", fun s => toString (attemptsOf s u), s!"system.failed_attempts('{u}')"),
        (s!"active session {u}", fun s => (activeSessionsOf s u).elems.headD "none", s!"system.active_session('{u}')")])
      ++ sids.flatMap (fun x => [
        (s!"status {x}", fun s => if s.sessions.contains x then (match statusOf s.sessions x with
            | .Active => "active" | .Expired => "expired" | .LoggedOut => "logged_out") else "none",
          s!"system.session_status('{x}')"),
        (s!"user {x}", fun s => if s.sessionOwner.contains x then s.sessionOwner.get x else "none", s!"system.session_user('{x}')"),
        (s!"idle {x}", fun s => toString (idleOf s x), s!"system.idle_time('{x}')")])
    budget := 100000 }

def entry : Entry := area.entry

end Auth
