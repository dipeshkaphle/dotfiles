import Std.WP
import Std.Tactic.Do

open Std.WP Lean.Order
set_option mvcgen.warning false

namespace Deep

inductive Cmd where
  | skip
  | set (n : Nat)
  | seq (first second : Cmd)
  | branch (guard : Nat → Bool) (yes no : Cmd)

def run : Cmd → Nat → Nat
  | .skip, s => s
  | .set n, _ => n
  | .seq a b, s => run b (run a s)
  | .branch g a b, s => if g s then run a s else run b s

instance : WP Cmd Unit (Nat → Prop) EStack⟨⟩ where
  wpTrans c := ⟨fun Q _ s => Q () (run c s)⟩
  wp_trans_monotone _ _ _ _ _ _ hQ _ := hQ _ _

@[spec] theorem skip_spec (Q : Unit → Nat → Prop) (E : EStack⟨⟩) :
    Triple Cmd.skip (Q ()) Q E := by
  constructor; exact fun _ => id

@[spec] theorem set_spec (n : Nat) (Q : Unit → Nat → Prop) (E : EStack⟨⟩) :
    Triple (Cmd.set n) (fun _ => Q () n) Q E := by
  constructor; exact fun _ => id

@[spec] theorem seq_spec (a b : Cmd) (Q : Unit → Nat → Prop) (E : EStack⟨⟩) :
    Triple (Cmd.seq a b) (wp a (fun _ => wp b Q E) E) Q E := by
  constructor; exact fun _ => id

@[spec] theorem branch_spec (g : Nat → Bool) (a b : Cmd)
    (Q : Unit → Nat → Prop) (E : EStack⟨⟩) :
    Triple (Cmd.branch g a b)
      (fun s => (⌜g s = true⌝ ⇨ wp a Q E s) ⊓
        (⌜g s = false⌝ ⇨ wp b Q E s)) Q E := by
  constructor
  intro s h
  simp only [ofProp_prop_eq, meet_prop_eq_and, himp_prop_eq_imp] at h
  change Q () (if g s then run a s else run b s)
  cases hg : g s with
  | true => simp only [↓reduceIte]; exact h.1 hg
  | false => simp only [Bool.false_eq_true, ↓reduceIte]; exact h.2 hg

example : Triple (Cmd.seq (.set 3) (.set 9)) (fun _ => True)
    (fun _ s => s = 9) () := by
  vcgen

example : Triple (Cmd.branch (fun s => s == 0) (.set 4) (.set 4))
    (fun _ => True) (fun _ s => s = 4) () := by
  vcgen with finish

-- A separate big-step semantics and its connection to the WP interpretation.
inductive Eval : Cmd → Nat → Nat → Prop where
  | skip : Eval .skip s s
  | set : Eval (.set n) s n
  | seq : Eval a s mid → Eval b mid final → Eval (.seq a b) s final
  | yes : g s = true → Eval a s final → Eval (.branch g a b) s final
  | no : g s = false → Eval b s final → Eval (.branch g a b) s final

theorem eval_eq_run (h : Eval c s t) : run c s = t := by
  induction h with
  | skip => rfl
  | set => rfl
  | seq _ _ ha hb => simp [run, ha, hb]
  | yes hg _ ih => simp [run, hg, ih]
  | no hg _ ih => simp [run, hg, ih]

theorem sound (h : Triple c P Q ()) (hp : P s) (he : Eval c s t) : Q () t := by
  have hw := h.le_wp s hp
  change Q () (run c s) at hw
  rwa [eval_eq_run he] at hw

end Deep
