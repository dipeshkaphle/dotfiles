import Lean
import Std.WP
import Std.Tactic.Do
import Lean.Elab.Tactic.VCGen.FrameProc
import Lean.Elab.Tactic.VCGen.FrameProcAttr

open Std.WP Lean.Order
set_option mvcgen.warning false

namespace AutoFrame

def PairCounter := StateM (Nat × Nat)
deriving Monad, LawfulMonad

instance : WPMonad PairCounter ((Nat × Nat) → Prop) EStack⟨⟩ :=
  inferInstanceAs (WPMonad (StateM (Nat × Nat)) _ _)

def ticket : PairCounter Nat := fun s => (s.1, (s.1 + 1, s.2))

@[spec] theorem ticket_spec (n : Nat) :
    Triple ticket (fun s => s.1 = n)
      (fun r s => r = n ∧ s.1 = n + 1) () := by
  constructor; intro s hs
  exact ⟨hs, congrArg (· + 1) hs⟩

theorem frames_snd (k : Nat) :
    WP.Frames (· ⊓ ·) ticket (fun s => s.2 = k) := by
  constructor
  intro Q E s h
  simp only [meet_apply, meet_prop_eq_and] at h
  change s.2 = k ∧ Q s.1 (s.1 + 1, s.2) at h
  change ((fun s : Nat × Nat => s.2 = k) ⊓ Q s.1) (s.1 + 1, s.2)
  simp only [meet_apply, meet_prop_eq_and]
  exact h

open Lean Meta Elab Tactic VCGen in
-- A bounded policy: preserve the second component at its current value.
-- The generated Frames obligation still has to prove this policy sound.
meta def inferSnd : FrameInferenceProc := fun i => do
  if let some frame := i.providedFrame? then
    return .ofFrame i frame
  let some state := i.unframedApp.excessArgs[0]? | return .decline
  let stateTy ← inferType state
  let frame ← withLocalDeclD `later stateTy fun later => do
    let lhs ← mkAppM ``Prod.snd #[later]
    let rhs ← mkAppM ``Prod.snd #[state]
    mkLambdaFVars #[later] (← mkEq lhs rhs)
  return .ofFrame i frame

open Lean Meta Elab Tactic VCGen in
@[frameproc] meta def pairFrames : FrameProc where
  prog := ``PairCounter
  opHead := ``Lean.Order.meet
  mkOpAppM info := mkAppOptM ``Lean.Order.meet #[info.Pred, none]
  mkResourceTy info := pure info.Pred
  proc := inferSnd

example : Triple ticket (fun s => s.1 = 0 ∧ s.2 = 7)
    (fun r s => r = 0 ∧ s.2 = 7) () := by
  vcgen with try finish
  all_goals exact frames_snd _

end AutoFrame
