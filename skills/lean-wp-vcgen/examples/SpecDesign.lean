import Std.WP
import Std.Tactic.Do

open Std.WP Lean.Order
set_option mvcgen.warning false

namespace SpecDesign

def next (n : Nat) : Id Nat := n + 1

-- The same operation, described by a concrete contract and by a continuation.
theorem next_concrete (n : Nat) :
    Triple (next n) True (fun r => r = n + 1) () := by
  constructor; intro _; rfl

theorem next_cps (n : Nat) (Q : Nat → Prop) :
    Triple (next n) (Q (n + 1)) Q () := by
  constructor; exact id

example (n : Nat) : Triple (next n) True (fun r => n < r) () := by
  vcgen [next_concrete]
  all_goals omega

example (n : Nat) : Triple (next n) True (fun r => n < r) () := by
  vcgen [next_cps]
  all_goals omega

-- The stronger precondition is intentional: requirements are checked even
-- though this executable operation is just pure. The theorem is sound but
-- this spec alone does not redefine the Id semantics.
def checkedNext (n : Nat) : Id Nat := n + 1

@[spec] theorem checkedNext_spec (n : Nat) (Q : Nat → Prop) :
    Triple (checkedNext n)
      (⌜n < 10⌝ ⊓ (⌜n < n + 1⌝ ⇨ Q (n + 1))) Q () := by
  constructor
  simp only [ofProp_prop_eq, meet_prop_eq_and, himp_prop_eq_imp]
  intro ⟨_, hQ⟩
  exact hQ (by omega)

example (n : Nat) (h : n < 10) :
    Triple (checkedNext n) True (fun r => n < r) () := by
  vcgen
  all_goals omega

-- Generalizing a concrete triple, explicitly and without tactic internals.
theorem generalize {Prog Value Pred EPred : Type}
    [Assertion Pred] [Assertion EPred] [WP Prog Value Pred EPred]
    {x : Prog} {P pre : Pred} {R Q : Value → Pred} {E F : EPred}
    (spec : Triple x P R E) (hpre : pre ⊑ P)
    (hpost : ∀ a, R a ⊑ Q a) (hepost : E ⊑ F) :
    Triple x pre Q F := by
  constructor
  exact PartialOrder.rel_trans hpre
    (PartialOrder.rel_trans spec.le_wp (WP.wp_consequence_econs x R Q E F hpost hepost))

end SpecDesign
