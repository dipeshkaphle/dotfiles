import Std.WP
import Std.Tactic.Do

open Std.WP Lean.Order
set_option mvcgen.warning false

namespace BinderNames

def withValue (n : Nat) (f : Nat → Id Nat) : Id Nat := f n

@[spec] theorem withValue_spec (n : Nat) (f : Nat → Id Nat)
    (Q : Nat → Prop) (E : EStack⟨⟩) :
    Triple (withValue n f)
      (∀ a, a = n → binderNameHint a f (wp (f a) Q E)) Q E := by
  constructor
  intro h
  exact h n rfl

example (n : Nat) :
    Triple (withValue n (fun chosen => pure (chosen + 1))) True
      (fun r => n < r) () := by
  vcgen
  -- Actual residual context: n chosen : Nat; x✝ : chosen = n.
  -- `chosen` is accessible, not merely a pretty-printed inaccessible name.
  guard_hyp chosen : Nat
  guard_target =ₛ n < chosen + 1
  all_goals omega

end BinderNames
