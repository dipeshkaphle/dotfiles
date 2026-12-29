import Std.WP
import Std.Tactic.Do

open Std.WP Lean.Order
set_option mvcgen.warning false

namespace Shallow

-- A distinct program type keeps its interpretation separate from StateM.
def Counter := StateM Nat
deriving Monad, LawfulMonad

def Counter.run (x : Counter α) (s : Nat) : α × Nat := x s

instance : WPMonad Counter (Nat → Prop) EStack⟨⟩ where
  toWP _ := {
    wpTrans := fun x => ⟨fun Q _ s => Q (x.run s).1 (x.run s).2⟩
    wp_trans_monotone := fun _x _ _ _ _ _ hQ _s => hQ _ _ }
  pure_le_wp_pure _ _ _ _ := id
  bind_le_wp_bind _ _ _ _ _ := id

def advance (k : Nat) : Counter Nat := fun s => (s, s + k)

@[spec] theorem advance_spec (k : Nat) (Q : Nat → Nat → Prop) (E : EStack⟨⟩) :
    Triple (advance k) (fun s => Q s (s + k)) Q E := by
  constructor; exact fun _ => id

def twice : Counter Nat := do
  let old ← advance 2
  let _ ← advance 3
  pure old

theorem twice_spec (start : Nat) :
    Triple twice (fun s => s = start)
      (fun r s => r = start ∧ s = start + 5) () := by
  vcgen [twice] with finish

-- Explicit execution adequacy for this interpretation.
theorem sound (x : Counter α) (Q : α → Nat → Prop) (s : Nat)
    (h : wp x Q () s) : Q (x.run s).1 (x.run s).2 := h

end Shallow
