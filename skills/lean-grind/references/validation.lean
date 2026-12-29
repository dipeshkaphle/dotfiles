import Lean

/-
Maintenance checks for the lean-grind skill, not proof-writing templates.
Audited against Lean 4.35.0-nightly-2026-08-22, commit
fd0efc4306a7773c2cd4e079ddaa907426d0f5da.

Run with: lake env lean <path-to-this-file>
Explicit `only` calls and fail_if_success checks deliberately isolate behavior.
Ordinary proof discovery should follow examples.lean: grind, then grind?, then replay.

Coverage: all 13 custom constraints (including guard/check below), all 9 ordinary
selectors, supported gen modifiers, Iff/HEq, minimal patterns, symbol priorities,
named/scoped registrations, local hypothesis handling, annotation removal,
normalization, and selected documented failures.

Implementation checkpoints:
- Init/Grind/Attr.lean; Lean/Meta/Tactic/Grind/Parser.lean: syntax inventory.
- EMatchTheorem.lean: selector inference and detectGeneralizedPatterns?.
- EMatch.lean: checkSize, checkConstraints, isValue, instantiateTheorem.
- Types.lean: activateNextGuard, addTheoremInstance.
- Lean/Elab/Tactic/Grind/Param.lean: accepted and rejected parameters.
The unqualified filenames above are under Lean/Meta/Tactic/Grind.
-/
namespace GrindConstraintAudit

def tag (x : α) : α := x
theorem tag_eq (x : α) : tag x = x := rfl

section
local grind_pattern tag_eq => tag x where is_value x
example : tag (3 : Nat) = 3 := by grind
example (n : Nat) : tag n = n := by
  fail_if_success grind only [usr tag_eq]
  exact tag_eq n
example (n : Nat) : tag (fun x : Nat => x + n) = (fun x => x + n) := by grind
end

section
local grind_pattern tag_eq => tag x where is_strict_value x
example : tag (some (3 : Nat)) = some 3 := by grind
example : tag (fun x : Nat => x) = (fun x => x) := by
  fail_if_success grind only [usr tag_eq]
  exact tag_eq _
end

section
local grind_pattern tag_eq => tag x where not_value x
example (n : Nat) : tag n = n := by grind
example : tag (3 : Nat) = 3 := by
  fail_if_success grind only [usr tag_eq]
  exact tag_eq _
end

section
local grind_pattern tag_eq => tag x where not_strict_value x
example : tag (fun x : Nat => x) = (fun x => x) := by grind
example : tag (3 : Nat) = 3 := by
  fail_if_success grind only [usr tag_eq]
  exact tag_eq _
end

section
local grind_pattern tag_eq => tag x where is_ground x
example : tag (3 : Nat) = 3 := by grind
example (n : Nat) : tag n = n := by
  fail_if_success grind only [usr tag_eq]
  exact tag_eq _
end

section
local grind_pattern tag_eq => tag x where x =?= some _
example (n : Nat) : tag (some n) = some n := by grind
example (n : Nat) : tag n = n := by
  fail_if_success grind only [usr tag_eq]
  exact tag_eq _
end

section
local grind_pattern tag_eq => tag x where x =/= some _
example (n : Nat) : tag n = n := by grind
example (n : Nat) : tag (some n) = some n := by
  fail_if_success grind only [usr tag_eq]
  exact tag_eq _
end

section
local grind_pattern tag_eq => tag x where size x < 1
-- Current implementation allows a single counted node at budget 1.
example (n : Nat) : tag n = n := by grind
end

section
local grind_pattern tag_eq => tag x where size x < 0
example (n : Nat) : tag n = n := by
  fail_if_success grind only [usr tag_eq]
  exact tag_eq _
end

section
local grind_pattern tag_eq => tag x where depth x < 2
example (n : Nat) : tag n = n := by grind
end

section
local grind_pattern tag_eq => tag x where depth x < 0
example (n : Nat) : tag n = n := by
  fail_if_success grind only [usr tag_eq]
  exact tag_eq _
end

section
local grind_pattern tag_eq => tag x where gen < 1
-- The filter checks the maximum matched-term generation, initially zero.
example (n : Nat) : tag n = n := by grind
end

section
local grind_pattern tag_eq => tag x where gen < 0
example (n : Nat) : tag n = n := by
  fail_if_success grind only [usr tag_eq]
  exact tag_eq _
end

section
local grind_pattern tag_eq => tag x where max_insts < 2
example (n : Nat) : tag n = n := by grind
end

section
local grind_pattern tag_eq => tag x where max_insts < 1
example (n : Nat) : tag n = n := by
  fail_if_success grind only [usr tag_eq]
  exact tag_eq _
end

end GrindConstraintAudit
namespace GrindModifierAudit

def tag (x : Nat) := x
def other (x : Nat) := x
theorem eq_rule (x : Nat) : tag x = other x := rfl
theorem imp_rule (x : Nat) (h : tag x = 0) : other x = 0 := h

section
attribute [local grind =] eq_rule
example (x : Nat) : tag x = other x := by grind
end
section
attribute [local grind =_] eq_rule
example (x : Nat) : tag x = other x := by grind
end
section
attribute [local grind _=_] eq_rule
example (x : Nat) : tag x = other x := by grind
end
section
attribute [local grind ←=] eq_rule
example (x : Nat) : tag x = other x := by grind
end
section
attribute [local grind →] imp_rule
example (x : Nat) (h : tag x = 0) : other x = 0 := by grind
end
section
attribute [local grind ←] imp_rule
example (x : Nat) (h : tag x = 0) : other x = 0 := by grind
end
section
attribute [local grind .] imp_rule
example (x : Nat) (h : tag x = 0) : other x = 0 := by grind
end
section
attribute [local grind ⇒] imp_rule
example (x : Nat) (h : tag x = 0) : other x = 0 := by grind
end
section
attribute [local grind ⇐] imp_rule
example (x : Nat) (h : tag x = 0) : other x = 0 := by grind
end

-- All supported generalization spellings; this example needs no generalization.
section
attribute [local grind = gen] eq_rule
attribute [local grind =_ gen] eq_rule
attribute [local grind _=_ gen] eq_rule
attribute [local grind ← gen] eq_rule
attribute [local grind . gen] eq_rule
attribute [local grind gen] eq_rule
example (x : Nat) : tag x = other x := by grind
end

-- Equality-side selectors also accept Iff and HEq conclusions.
def Pos (n : Nat) : Prop := n > 0
theorem iff_rule (n : Nat) : Pos n ↔ n > 0 := Iff.rfl
theorem heq_rule (n : Nat) : HEq (tag n) (other n) := HEq.rfl
section
attribute [local grind =] iff_rule heq_rule
example (n : Nat) (h : Pos n) : n > 0 := by grind
example (n : Nat) : tag n = other n := by grind
end

-- Minimal pattern extraction and its diagnostic form.
@[grind!? ←] theorem nested (n : Nat) : tag (other n) = n := rfl
example (n : Nat) : tag (other n) = n := by grind

-- Automatic trigger priorities and explicit custom patterns have different roles.
section
attribute [local grind symbol high] tag
attribute [local grind symbol low] other
attribute [local grind? →] imp_rule
example (n : Nat) (h : tag n = 0) : other n = 0 := by grind
end

-- Generalized dependent pattern: retains the actual scrutinee and equality proof.
@[grind? = gen] theorem pbind_some {α β : Type} {x : Option α} {a : α}
    (f : (b : α) → x = some b → Option β) (h : x = some a) :
    x.pbind f = f a h := by
  subst x
  rfl

-- Register a pattern into an already available named extension.
grind_pattern [lia] eq_rule => tag x
example (n : Nat) : tag n = other n := by grind [lia]

namespace ScopedRules
scoped grind_pattern eq_rule => other x
end ScopedRules
section
open scoped ScopedRules
example (n : Nat) : tag n = other n := by grind
end

-- Guards control activation; check additionally permits a case split.
section
local grind_pattern eq_rule => tag x where guard x = 0
example (x : Nat) (_h : x = 0) : tag x = other x := by grind
example (x : Nat) (_h : x ≠ 0) : tag x = other x := by
  fail_if_success grind only [usr eq_rule]
  exact eq_rule x
end
section
local grind_pattern eq_rule => tag x where check x = 0
example (x : Nat) (_h : x = 0) : tag x = other x := by grind
example (x : Nat) (_h : x ≠ 0) : tag x = other x := by
  fail_if_success grind only [usr eq_rule]
  exact eq_rule x
end

end GrindModifierAudit
namespace GrindOperationalAudit

def bump (n : Nat) := n + 1
example (n : Nat) : bump n > n := by
  fail_if_success grind
  grind +locals

section
attribute [local grind] bump
example (n : Nat) : bump n > n := by
  fail_if_success grind only
  fail_if_success grind [-bump]
  grind
end

example (f : Nat → Nat) (h : ∀ n, f n = n + 1) : f 3 = 4 := by
  fail_if_success grind [h]
  grind only
example (f : Nat → Nat) (h : ∀ n, f n = n + 1) : f 3 = 4 := by
  grind [h 3]

-- Normalization attributes survive `only`, but ordinary simp tags are separate.
def identN (n : Nat) := n
theorem identN_eq (n : Nat) : identN n = n := rfl
section
attribute [local simp] identN_eq
example (n : Nat) : identN n = n := by
  fail_if_success grind
  simp
end
section
attribute [local grind norm ↓] identN_eq
example (n : Nat) : identN n = n := by grind only
end
section
attribute [local grind norm ↑] identN_eq
example (n : Nat) : identN n = n := by grind only
end
section
theorem identN_rev (n : Nat) : n = identN n := rfl
attribute [local grind norm ↓ ←] identN_rev
example (n : Nat) : identN n = n := by grind only
end
section
attribute [local grind unfold] identN
example (n : Nat) : identN n = n := by grind only
end

-- A partial normalization rule can erase a useful instantiated application.
def tri (_x _y _z : Int) := (1 : Int)
theorem tri_first (x : Int) : tri x 0 1 = 1 := rfl
theorem tri_second (x : Int) : tri 1 x 1 = 1 := rfl
section
attribute [local grind norm] tri_first
attribute [local grind =] tri_second
example (c : Int) (_h : c = 1) : tri c 0 c = 1 := by
  fail_if_success grind
  exact rfl
end

-- A registered custom trigger must be retained by a generated `usr` selection.
grind_pattern identN_eq => identN n
example (n : Nat) : identN n = n := by
  fail_if_success grind [usr identN_eq]
  grind only [usr identN_eq]

-- Interactive local names and empty diagnostic collections are version-sensitive.
example (f : Nat → Nat) (h : ∀ n, f n = n + 1) : f 3 = 4 := by
  fail_if_success grind => instantiate [h]
  fail_if_success grind => show_eqcs
  grind =>
    have hh := h 3
    done

end GrindOperationalAudit
