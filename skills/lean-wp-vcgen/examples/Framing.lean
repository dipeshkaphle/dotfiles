import Std.WP
import Std.Tactic.Do

open Std.WP Lean.Order
set_option mvcgen.warning false

namespace Framing

def ticket : StateM (Nat × Nat) Nat := do
  let s ← get
  set (s.1 + 1, s.2)
  pure s.1

@[spec] theorem ticket_concrete (n : Nat) :
    Triple ticket (fun s => s.1 = n)
      (fun r s => r = n ∧ s.1 = n + 1) () := by
  vcgen [ticket] with finish

theorem ticket_cps (Q : Nat → (Nat × Nat) → Prop) (E : EStack⟨⟩) :
    Triple ticket (fun s => Q s.1 (s.1 + 1, s.2)) Q E := by
  vcgen [ticket] with finish

theorem ticket_preserves (k : Nat) :
    WP.Frames (· ⊓ ·) ticket (fun s => s.2 = k) := by
  apply WP.Frames.of_conjunctive
  intro E
  vcgen [ticket] with finish

-- A concrete contract drops the second component. A proven frame recovers it.
example : Triple ticket (fun s => s.1 = 0 ∧ s.2 = 7)
    (fun r s => r = 0 ∧ s.2 = 7) () := by
  fail_if_success (vcgen with finish)
  have hframe := ticket_preserves 7
  vcgen frames | ticket => fun s => s.2 = 7 with finish

-- The continuation-style contract transports the full updated state directly.
example : Triple ticket (fun s => s.1 = 0 ∧ s.2 = 7)
    (fun r s => r = 0 ∧ s.2 = 7) () := by
  vcgen [ticket_cps] with finish

end Framing
