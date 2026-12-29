import Std.WP
import Std.Tactic.Do

open Std.WP Lean.Order
set_option mvcgen.warning false

namespace Workflow

def bump (k : Nat) : StateM Nat Unit := modify (· + k)

@[spec] theorem bump_spec (k : Nat) (Q : Unit → Nat → Prop) (E : EStack⟨⟩) :
    Triple (bump k) (fun s => Q () (s + k)) Q E := by
  vcgen [bump] with finish

def program : StateM Nat Nat := do
  let start ← get
  bump 2
  pure start

example : Triple program (fun s => s = 3) (fun r s => r = 3 ∧ s = 5) () := by
  vcgen [program] with finish

example : Triple program (fun s => s = 3) (fun r s => r = 3 ∧ s = 5) () := by
  vcgen [program] with ((try intro); finish)

example : Triple program (fun s => s = 3) (fun r s => r = 3 ∧ s = 5) () := by
  sym => vcgen [program] <;> finish

example : Triple program (fun s => 0 + s = 3) (fun r s => r = 3 ∧ s = 5) () := by
  vcgen [program] simplifying_assumptions [Nat.zero_add] with finish

-- Ordinary tactic after vcgen, rather than a grind-mode step in `with`.
example : Triple program (fun s => s = 3) (fun r s => r = 3 ∧ s = 5) () := by
  vcgen [program] <;> omega

-- Stop at a selected call, then resume verification of the residual WP.
example : Triple program (fun s => s = 3) (fun r s => r = 3 ∧ s = 5) () := by
  vcgen [program] until bump _
  all_goals vcgen [bump_spec] with finish

-- A named local contract can be used without globally registering it.
example (k : Nat) (h : Triple (bump k) (fun s => s = 0) (fun _ s => s = k) ()) :
    Triple (bump k) (fun s => s = 0) (fun _ s => s = k) () := by
  vcgen [h] with finish

end Workflow
