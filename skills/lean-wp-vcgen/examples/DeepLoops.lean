import Std.WP
import Std.Tactic.Do

open Std.WP Lean.Order
set_option mvcgen.warning false

namespace DeepLoops

inductive Cmd where
  | action (f : Nat → Nat)
  | seq (a b : Cmd)
  | while (g : Nat → Bool) (body : Cmd)

-- An invariant-based partial-correctness interpretation. No termination
-- assertion is hidden in the while case.
def wlp : Cmd → (Nat → Prop) → Nat → Prop
  | .action f, Q, s => Q (f s)
  | .seq a b, Q, s => wlp a (wlp b Q) s
  | .while g b, Q, s => ∃ I : Nat → Prop,
      I s ∧ (∀ t, I t → g t = true → wlp b I t) ∧
        (∀ t, I t → g t = false → Q t)

theorem mono (c : Cmd) {Q R : Nat → Prop} (hQR : ∀ s, Q s → R s) :
    ∀ s, wlp c Q s → wlp c R s := by
  induction c generalizing Q R with
  | action f => intro s h; exact hQR _ h
  | seq a b iha ihb => exact iha (ihb hQR)
  | «while» g b _ =>
    intro s h
    obtain ⟨I, hs, step, out⟩ := h
    exact ⟨I, hs, step, fun t ht hg => hQR t (out t ht hg)⟩

instance : WP Cmd Unit (Nat → Prop) EStack⟨⟩ where
  wpTrans c := ⟨fun Q _ => wlp c (Q ())⟩
  wp_trans_monotone c _ _ _ _ _ hQ := mono c (hQ ())

@[spec] theorem action_spec (f : Nat → Nat) (Q : Unit → Nat → Prop) (E : EStack⟨⟩) :
    Triple (Cmd.action f) (fun s => Q () (f s)) Q E := by
  constructor; exact fun _ => id

@[spec] theorem seq_spec (a b : Cmd) (Q : Unit → Nat → Prop) (E : EStack⟨⟩) :
    Triple (Cmd.seq a b) (wp a (fun _ => wp b Q E) E) Q E := by
  constructor; exact fun _ => id

@[spec_invariant_type] def Invariant := Nat → Prop

@[spec] theorem while_spec (g : Nat → Bool) (body : Cmd) (I : Invariant)
    (Q : Unit → Nat → Prop) (E : EStack⟨⟩)
    (step : Triple body (fun s => I s ∧ g s = true) (fun _ s => I s) E)
    (out : ∀ s, I s → g s = false → Q () s) :
    Triple (Cmd.while g body) (fun s => I s) Q E := by
  constructor
  intro s hs
  exact ⟨I, hs, fun t ht hg => step.le_wp t ⟨ht, hg⟩, out⟩

def countdown : Cmd := .while (fun s => s != 0) (.action Nat.pred)

example : Triple countdown (fun _ => True) (fun _ s => s = 0) () := by
  constructor
  intro s _
  refine ⟨fun _ => True, trivial, ?_, ?_⟩
  · intro _ _ _; trivial
  · intro t _ hg; simpa using hg

inductive Eval : Cmd → Nat → Nat → Prop where
  | action : Eval (.action f) s (f s)
  | seq : Eval a s mid → Eval b mid t → Eval (.seq a b) s t
  | done : g s = false → Eval (.while g b) s s
  | more : g s = true → Eval b s mid → Eval (.while g b) mid t → Eval (.while g b) s t

theorem sound (he : Eval c s t) (hwp : wlp c Q s) : Q t := by
  induction he generalizing Q with
  | action => exact hwp
  | seq _ _ iha ihb => exact ihb (iha hwp)
  | done hg =>
    obtain ⟨I, hs, _, out⟩ := hwp
    exact out _ hs hg
  | more hg _ _ ihb ihloop =>
    obtain ⟨I, hs, step, out⟩ := hwp
    exact ihloop ⟨I, ihb (step _ hs hg), step, out⟩

-- Deliberately divergent: partial correctness can prove any exit condition.
def forever : Cmd := .while (fun _ => true) (.action id)

theorem divergent_wlp : Triple forever (fun _ => True) (fun _ _ => False) () := by
  constructor
  intro s _
  refine ⟨fun _ => True, trivial, ?_, ?_⟩
  · intro _ _ _; trivial
  · intro _ _ hg; contradiction

end DeepLoops
