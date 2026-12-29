import Std.WP
import Std.Tactic.Do

open Std.WP Lean.Order
set_option mvcgen.warning false

namespace Constraints

def Endpoint := StateM Nat
deriving Monad, LawfulMonad

instance : WPMonad Endpoint (Nat → Prop) EStack⟨⟩ where
  toWP _ := {
    wpTrans := fun x => ⟨fun Q _ s => s ≤ (x s).2 ∧ Q (x s).1 (x s).2⟩
    wp_trans_monotone := fun _ _ _ _ _ _ hQ _ h => ⟨h.1, hQ _ _ h.2⟩ }
  pure_le_wp_pure _ _ _ _ h := ⟨Nat.le_refl _, h⟩
  bind_le_wp_bind _ _ _ _ _ h := ⟨Nat.le_trans h.1 h.2.1, h.2.2⟩

def put (n : Nat) : Endpoint Unit := fun _ => ((), n)

@[spec] theorem put_spec (n : Nat) (Q : Unit → Nat → Prop) (E : EStack⟨⟩) :
    Triple (put n) (fun s => ⌜s ≤ n⌝ ⊓ Q () n) Q E := by
  constructor
  intro s h
  change s ≤ n ∧ Q () n
  simpa only [ofProp_prop_eq, meet_prop_eq_and] using h

def dip : Endpoint Unit := do
  put 0
  put 2

-- The composite meets the endpoint relation, starting at 1.
theorem dip_endpoint : Triple dip (fun s => s = 1) (fun _ _ => True) () := by
  constructor
  intro s hs
  subst s
  change 1 ≤ 2 ∧ True
  decide

-- But sequential VC generation insists on the stronger, per-call conditions.
example : Triple dip (fun s => s = 1) (fun _ _ => True) () := by
  fail_if_success (vcgen [dip] with finish)
  exact dip_endpoint

theorem first_step_invalid : ¬ wp (put 0) (fun _ _ => True) () 1 := by
  change ¬ (1 ≤ 0 ∧ True)
  omega

-- Retain an irreversible safety flag in the semantics. Its initial truth and
-- final truth then certify every instrumented transition was permitted.
abbrev AuditState := Nat × Bool
def auditPut (n : Nat) : StateM AuditState Unit := fun (s, ok) =>
  ((), (n, ok && decide (s ≤ n)))

def auditedDip : StateM AuditState Unit := do
  auditPut 0
  auditPut 2

theorem audited_dip_rejected :
    ¬ wp auditedDip (fun _ s => s.2 = true) () (1, true) := by
  change ¬ (false = true)
  decide

-- These pure lemmas are the substance behind witness/recall.
def Stable (p : Nat → Prop) := ∀ ⦃s t⦄, s ≤ t → p s → p t
def Witnessed (p : Nat → Prop) (s : Nat) := ∃ past, past ≤ s ∧ p past

theorem witness (p : Nat → Prop) (s : Nat) (h : p s) : Witnessed p s :=
  ⟨s, Nat.le_refl _, h⟩

theorem transport (p : Nat → Prop) {s t : Nat} (hst : s ≤ t)
    (h : Witnessed p s) : Witnessed p t := by
  obtain ⟨past, hps, hp⟩ := h
  exact ⟨past, Nat.le_trans hps hst, hp⟩

theorem recall (p : Nat → Prop) (hstable : Stable p) (s : Nat)
    (h : Witnessed p s) : p s := by
  obtain ⟨past, hps, hp⟩ := h
  exact hstable hps hp

end Constraints
