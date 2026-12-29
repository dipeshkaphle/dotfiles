import Lean

/-
Portable companion examples for the lean-grind skill.
Checked with leanprover/lean4:nightly-2026-08-22.
From a configured Lean project: lake env lean <path-to-this-file>
The declarations use only Lean's bundled libraries.
-/
namespace LeanGrindSkill

-- A relevant equation can fail to fire because its selected trigger is absent.
def f (x : Nat) := x + 1
def g (x : Nat) := x - 1
theorem gf (x : Nat) : g (f x) = x := by simp [f, g]

example (a b c : Nat) (hb : f b = a) (hc : f c = a) : b = c := by
  -- This negative check isolates one trigger; ordinary discovery starts with grind.
  fail_if_success grind only [= gf]
  have hgb := gf b
  have hgc := gf c
  grind

-- Register the application that actually occurs as a custom trigger.
grind_pattern gf => f x

example (a b c : Nat) (hb : f b = a) (hc : f c = a) : b = c := by
  grind

-- Local quantified hypotheses are already available; no hint list is needed.
example (f : Nat → Nat) (h : ∀ n, f n = n + 1) : f 3 = 4 := by
  grind

-- A fully applied local proof is also a valid explicit argument.
example (f : Nat → Nat) (h : ∀ n, f n = n + 1) : f 3 = 4 := by
  grind [h 3]

-- First solve naturally, then discover and replay the dependency list.
example (xs : List Nat) : (xs ++ [7]).length = xs.length + 1 := by
  grind

example (xs : List Nat) : (xs ++ [7]).length = xs.length + 1 := by
  grind?

example (xs : List Nat) : (xs ++ [7]).length = xs.length + 1 := by
  grind only [= List.length_append, = List.length_cons, = List.length_nil]

-- A definition argument provides equation lemmas.
def bump (x : Nat) := x + 1

example (n : Nat) : bump n > n := by
  grind [bump]

-- A guarded multipattern waits for both applications and a known bound.
def monoFn (x : Nat) := 2 * x

theorem monoFn_mono (x y : Nat) : x ≤ y → monoFn x ≤ monoFn y := by
  grind [monoFn]

grind_pattern monoFn_mono => monoFn x, monoFn y where
  guard x ≤ y
  x =/= y

example (a b : Nat) (h : a ≤ b) : monoFn a ≤ monoFn b := by
  grind

-- Supplying this fact closes the shared grind goal immediately.
example (a b : Nat) (h : a ≤ b) : monoFn a ≤ monoFn b := by
  grind =>
    have hm := monoFn_mono a b h
    done

-- Inspect local theorem anchors; do not hard-code an anchor from another proof.
example (f : Nat → Nat) (h : ∀ n, f n = n + 1) : f 3 = 4 := by
  grind =>
    show_state
    show_local_thms
    finish?

-- A function annotation registers generated base and step equations.
@[grind] def fibSpec : Nat → Nat → Nat → Nat
  | 0, a, _ => a
  | n + 1, a, b => fibSpec n b (a + b)

example (a b : Nat) : fibSpec 0 a b = a := by grind

example (n a b r : Nat) (h : fibSpec n b (a + b) = r) :
    fibSpec (n + 1) a b = r := by
  grind

-- A defining equation can contain an if; known bounds select the useful branch.
@[grind] def digitSum (n : Nat) : Nat :=
  if n = 0 then 0 else n % 10 + digitSum (n / 10)

example (n : Nat) (h : 0 < n) :
    digitSum n = n % 10 + digitSum (n / 10) := by
  grind

example : digitSum 0 = 0 := by grind

-- A Prop-valued definition exposes facts behind a named specification.
@[grind] def SameCounts (xs ys : List Nat) : Prop :=
  ∀ x, xs.count x = ys.count x

example (xs ys : List Nat) (h : SameCounts xs ys) (x : Nat) :
    xs.count x = ys.count x := by
  grind

-- A scoped function annotation also works on a previously declared definition.
section
attribute [local grind] bump

example (n : Nat) : bump n > n := by grind
end

-- Arithmetic is a primary grind use case, without preliminary omega/lia calls.
example (x y : Int) : 2 * x + 6 * y ≠ 7 := by grind

example (a b : Nat) (h : b ≤ a) : a - b + b = a := by grind

example (n : Nat) : n / 7 * 7 + n % 7 = n := by grind

example (a b : Nat) : min a b ≤ max a b := by grind

example (x : Int) : x ≤ (x.natAbs : Int) := by grind

example (x y : Int) (h : 3 ∣ x - y) (hy : 3 ∣ y) : 3 ∣ x := by grind

-- The generic linear arithmetic solver also supports suitable noninteger types.
example (x y : Rat) (h : x ≤ y) : 3 * x + 1 ≤ 3 * y + 1 := by grind

-- Supply a missing nonlinear sign fact, then let grind combine it with equality.
example (x y : Int) (h : x * x = y) : y ≥ 0 := by
  have hx := Int.sq_nonneg x
  grind

-- Tutorial-inspired: default proof fields and locally automated index bounds.
namespace ProofFieldExample

structure ParallelArrays (α β : Type) where
  keys : Array α
  values : Array β
  sameSize : keys.size = values.size := by grind

attribute [local grind =] ParallelArrays.sameSize

def empty (α β : Type) : ParallelArrays α β :=
  { keys := #[], values := #[] }

def push (p : ParallelArrays α β) (a : α) (b : β) : ParallelArrays α β :=
  { keys := p.keys.push a, values := p.values.push b }

local macro_rules | `(tactic| get_elem_tactic_extensible) => `(tactic| grind)

def valueAt (p : ParallelArrays α β) (i : Nat) (_h : i < p.keys.size) : β :=
  p.values[i]

example (p : ParallelArrays α β) (a : α) (b : β) :
    (push p a b).values.size = p.keys.size + 1 := by
  grind [push]

end ProofFieldExample

end LeanGrindSkill
