import Spec.Data

/-! The account model: sign-in, lockout after wrong passwords, password reset,
and a name no account goes by. -/

namespace Account
open Spec
-- an action's parameter its guard and effect never read is still its own
set_option linter.unusedVariables false

abbrev UserId := String

inductive Status where
  | Open
  | Locked
  | ResetPending
  deriving DecidableEq, Repr, Inhabited, Hashable

def MAX_FAILED_ATTEMPTS : Int := 5

structure State where
  /-- The accounts there are. A user who is not a key has no account. -/
  status : FMap UserId Status
  failedAttempts : FMap UserId Int
  deriving DecidableEq, Repr, Hashable

def attemptsOf (s : State) (u : UserId) : Int :=
  if s.failedAttempts.contains u then s.failedAttempts.get u else 0

/-- This wrong password is the fifth in a row, or a later one. -/
def isFifth (s : State) (u : UserId) : Bool :=
  decide (attemptsOf s u + 1 ≥ MAX_FAILED_ATTEMPTS)

inductive Action where
  | login (u : UserId)
  | login_failed (u : UserId)
  | request_reset (u : UserId)
  | complete_reset (u : UserId)
  | unlock (u : UserId)
  deriving Repr

/-- One account, alice's. Accounts are made elsewhere. -/
def init : State :=
  { status := (FMap.empty : FMap UserId Status).set "alice" .Open,
    failedAttempts := FMap.empty }

/-- A wrong password: one more in a row, and the account is locked at the fifth.
The count stops at five: past that it says nothing more. -/
def failed (s : State) (u : UserId) : State :=
  { s with
    failedAttempts := s.failedAttempts.set u (if isFifth s u then MAX_FAILED_ATTEMPTS else attemptsOf s u + 1)
    status := if isFifth s u then s.status.set u .Locked else s.status }

/-- One step. `none` = the action is refused. -/
def apply : Action → State → Option State
  | .login u, s =>
    match s.status.get? u with
    | some .Open => some { s with failedAttempts := s.failedAttempts.set u 0 }
    -- what the right password does while a reset is pending is not decided: refused until it is
    | _ => none
  | .login_failed u, s =>
    match s.status.get? u with
    | some .Open => some (failed s u)
    | some .ResetPending => some (failed s u)
    | _ => none
  | .request_reset u, s =>
    match s.status.get? u with
    | none => some s  -- accepted, and nothing happens: the answer does not tell whether there is an account
    | some _ => some { s with status := s.status.set u .ResetPending }
  | .complete_reset u, s =>
    match s.status.get? u with
    | some .ResetPending => some { s with
        status := s.status.set u .Open
        failedAttempts := s.failedAttempts.set u 0 }
    | _ => none
  | .unlock u, s =>
    match s.status.get? u with
    | some .Locked => some { s with
        status := s.status.set u .Open
        failedAttempts := s.failedAttempts.set u 0 }
    | _ => none

end Account
