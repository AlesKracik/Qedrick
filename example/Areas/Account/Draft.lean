import Spec.Table

/-!
# The account table as first drawn from the draft, and what discovery asks about it

The draft was four sentences:

1. A user signs in with an email address and a password.
2. After five wrong passwords in a row the account is locked.
3. A user who forgot the password asks for a reset link and sets a new password with it.
4. An administrator can unlock a locked account.

The table below holds what those sentences say and nothing else, apart from
two cells the agent filled in, marked as inferred. The checks after it are the
test of the discovery engine on a real case: they state what it asks. Among
the questions is the one about an email address that fits no account, which
the draft never mentions.

`Areas/Account.lean` has the table after the person's answers.
-/

namespace Account
open Spec

def draft : Table where
  entity := "account"
  states := ["open", "locked", "reset pending"]
  conditions := [
    { name := "fifth", yes := "it is the fifth wrong password in a row, or a later one",
      no := "it is not yet the fifth wrong password in a row" }]
  actions := [
    { name := "login", say := "the right password is given at sign-in", inputs := [{ name := "the email address" }] },
    { name := "login_failed", say := "a wrong password is given at sign-in", inputs := [{ name := "the email address" }] },
    { name := "request_reset", say := "a reset link is asked for", inputs := [{ name := "the email address" }] },
    { name := "complete_reset", say := "a new password is set with the reset link",
      inputs := [{ name := "the reset link" }, { name := "the new password" }] },
    { name := "unlock", say := "the account is unlocked by hand",
      who := some ("an administrator", .draft "sentence 4") }]
  rows := [
    { id := "ACC-01", action := "login", state := "open", outcome := .unchanged,
      origin := .inferred "sentence 1 says the user signs in, and nothing about the account" },
    { id := "ACC-02", action := "login_failed", state := "open", when := [("fifth", true)], outcome := .to "locked",
      origin := .draft "sentence 2" },
    { id := "ACC-03", action := "login_failed", state := "open", when := [("fifth", false)], outcome := .unchanged,
      origin := .inferred "sentence 2 speaks of the fifth wrong password only" },
    { id := "ACC-04", action := "request_reset", state := "open", outcome := .to "reset pending",
      origin := .draft "sentence 3" },
    { id := "ACC-05", action := "complete_reset", state := "reset pending", outcome := .to "open",
      origin := .draft "sentence 3" },
    { id := "ACC-06", action := "unlock", state := "locked", outcome := .to "open",
      origin := .draft "sentence 4" }]

private def asked (list : String) : List String := (draft.questions.filter (·.list == list)).map (·.ask)

#guard draft.problems.isEmpty
-- what the four sentences leave open, list by list: (items, open)
#guard draft.measure == [
  ("cells", 18, 12), ("conditions", 4, 4), ("ways out", 3, 0), ("opposites", 4, 0),
  ("who", 5, 4), ("inputs", 5, 5), ("never arrives", 3, 3), ("inferred", 7, 2)]
-- every state against every action: the draft locks the account and never says what a locked one does
#guard (asked "cells").contains
  "When the right password is given at sign-in while the account is locked: what happens? No row says. \"The account stays locked\" is an answer too, and it is the person's to give."
#guard (asked "cells").contains
  "When a reset link is asked for while the account is locked: what happens? No row says. \"The account stays locked\" is an answer too, and it is the person's to give."
-- the count of wrong passwords decides one action; it is asked of the others
#guard (asked "conditions").contains
  "Whether it is the fifth wrong password in a row, or a later one decides what happens when a wrong password is given at sign-in. Does it make a difference when a new password is set with the reset link?"
-- inputs that do not fit: this is where the user nobody knows comes up
#guard (asked "inputs").head? == some
  "When the right password is given at sign-in: what happens when the email address does not fit (missing, malformed, or naming nothing the system knows)?"
-- events that never arrive: a reset link that is never used
#guard (asked "never arrives").contains
  "The account is reset pending. What if nothing that takes it out of there ever arrives (a new password is set with the reset link)? Does it stay reset pending for ever, or does something end the wait?"
-- "unchanged" that the agent filled in is a question, not an answer
#guard asked "inferred" == [
  "When the right password is given at sign-in while the account is open, the account stays open. This is inferred by the agent, not confirmed: sentence 1 says the user signs in, and nothing about the account. Is it right?",
  "When a wrong password is given at sign-in while the account is open, and it is not yet the fifth wrong password in a row, the account stays open. This is inferred by the agent, not confirmed: sentence 2 speaks of the fifth wrong password only. Is it right?"]

end Account
