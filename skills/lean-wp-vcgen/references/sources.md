# Source map and validation baseline

This material targets `Std.WP` and `vcgen` in **Lean 4.35.0-nightly-2026-08-21**, commit `e9c0364b5bb39bf23b1a7279d4d4be29b992f368`. The guidance is general-purpose. Examples import only toolchain libraries and contain no project-specific dependencies.

Read the installed sources matching the user's toolchain first. `lean --version` identifies the commit; `lean --print-prefix` locates the installation, whose source tree is normally `src/lean`. Upstream tests can be fetched at that commit if the distribution omits them. Do not assume a nearby checkout has exactly the same namespaces, record fields, or tactic behavior.

## Definitions and implementation entry points

All links are pinned to the validation commit. Relative paths are paths within Lean's own source tree, not requirements on a user's workspace layout.

| Topic | Primary source and useful declarations |
|---|---|
| WP and instance selection | [Std/WP/Basic.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Std/WP/Basic.lean): `WP`, `wp`, consequence lemmas |
| Monadic obligations | [Std/WP/Monad/Basic.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Std/WP/Monad/Basic.lean): `WPMonad` and its inequalities |
| Assertion capabilities | [Std/WP/Assertion.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Std/WP/Assertion.lean); [Heyting.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Std/Internal/Order/Heyting.lean) |
| Transformer interpretation | [Std/WP/Monad/Instances.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Std/WP/Monad/Instances.lean): `wpInst`, `wp_apply_eq`, error-stack construction |
| Execution soundness | [Std/WP/Monad/Sound.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Std/WP/Monad/Sound.lean): `LawfulWPMonadAttach`, run soundness lemmas |
| Triple structure and notation | [Std/WP/Triple/Basic.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Std/WP/Triple/Basic.lean): `Triple.le_wp`, `Triple.iff`, omitted error post defaults |
| Primitive and loop contracts | [Std/WP/Triple/SpecLemmas.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Std/WP/Triple/SpecLemmas.lean): `Spec.bind`, `Invariant`, `Variant`, `Spec.repeatM`, `Spec.forIn_loop` |
| Program-carried loop annotations | [Std/WP/Gadget/ForIn.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Std/WP/Gadget/ForIn.lean): invariant/variant gadgets and name hints |
| Concrete-to-general rule transformation | [VCGen/RuleConstruction.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Lean/Elab/Tactic/VCGen/RuleConstruction.lean): `mkSpecBackwardProof`, `mkPostPointwisePremise`, `decomposeProdRel`, equality normalization |
| Spec registration and lookup | [Do/Attr.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Lean/Elab/Tactic/Do/Attr.lean); [VCGen/SpecDB.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Lean/Elab/Tactic/VCGen/SpecDB.lean) |
| Direct-spec classification | [Do/ConjunctivePre.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Lean/Elab/Tactic/Do/ConjunctivePre.lean): `isConjunctiveInPosts` |
| Goal decomposition | [VCGen/Entails.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Lean/Elab/Tactic/VCGen/Entails.lean); [VCGen/LatticeOp.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Lean/Elab/Tactic/VCGen/LatticeOp.lean) |
| Candidate selection and framing | [VCGen/Solve.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Lean/Elab/Tactic/VCGen/Solve.lean): `applySpec`, `applySpecs`, `solve` |
| Frontend and grind integration | [VCGen/Frontend.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Lean/Elab/Tactic/VCGen/Frontend.lean); [Std/Tactic/Do/Syntax.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Std/Tactic/Do/Syntax.lean) |
| Binder names | [Init/BinderNameHint.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Init/BinderNameHint.lean); [VCGen/BinderName.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Lean/Elab/Tactic/VCGen/BinderName.lean) |
| Semantic frames and frame closure | [Std/WP/Frame.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Std/WP/Frame.lean); [Std/WP/Monad/Frame.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Std/WP/Monad/Frame.lean); [FrameClosure.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Std/Internal/Order/FrameClosure.lean) |
| Frame-procedure API | [VCGen/FrameProc.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Lean/Elab/Tactic/VCGen/FrameProc.lean); [FrameProcAttr.lean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/src/Lean/Elab/Tactic/VCGen/FrameProcAttr.lean) |

## Upstream tests worth reading

These are research references, not dependencies of the bundled examples. Some upstream tests intentionally use axioms/admitted proofs to isolate tactic behavior; do not treat those declarations as proofs of semantic soundness.

- [vcgenImp](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/tests/elab/vcgenImp.lean): a nonmonadic imperative AST, environment, constructor specs, invariants, and named calls.
- [vcgenForallRhs](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/tests/elab/vcgenForallRhs.lean): raw quantifiers versus `iInf` and implications over state-indexed assertions.
- [vcgenFrames](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/tests/elab/vcgenFrames.lean): lossy concrete contracts, preserved state, explicit frame matching, and repeated calls.
- [vcgenSepLogic](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/tests/elab/vcgenSepLogic.lean): heap assertion algebra, frame-closed semantics, cancellation, logical-variable inference, lists/arrays, and partial cancellation.
- [vcgenTickFrames](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/tests/elab/vcgenTickFrames.lean): cost resources, shifted states during framing, frame-closure rejection of cost reset, non-Id bases, and exceptions.
- [vcgenDyLean](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/tests/elab/vcgenDyLean.lean): traceful computations and an enriched verification model. Useful for representation choices; inspect assumptions explicitly.
- [vcgenAmbientLocalSpec](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/tests/elab/vcgenAmbientLocalSpec.lean): call-site priorities, local hypotheses, unfolding, and induction hypotheses.
- [vcgenSpecInstDischarge](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/tests/elab/vcgenSpecInstDischarge.lean): fallback when a candidate's required instance is missing.
- [vcgenSpecAbbrev](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/tests/elab/vcgenSpecAbbrev.lean) and [vcgenSpecRuleCache](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/tests/elab/vcgenSpecRuleCache.lean): reducible spec wrappers and cache specialization.
- [vcgenDepAssertionLattice](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/tests/elab/vcgenDepAssertionLattice.lean): dependent Pi assertion peeling limitation.
- [vcgenFinish](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/tests/elab/vcgenFinish.lean) and [vcgenUntil](https://github.com/leanprover/lean4/blob/e9c0364b5bb39bf23b1a7279d4d4be29b992f368/tests/elab/vcgenUntil.lean): solver-context sharing and stopping patterns.

## Bundled example checks

Each file is independently checked with `lake env lean` on the pinned nightly. Markdown snippets using `...` are schematic; the `.lean` files contain complete proofs.

| File | Demonstrated behavior |
|---|---|
| `SpecDesign.lean` | Concrete/CPS contracts, obligations versus supplied facts, explicit contract generalization |
| `BinderNames.lean` | Accessible continuation binder validated with `guard_hyp` and `guard_target` |
| `Shallow.lean` | Custom monad/WPMonad and execution soundness |
| `Deep.lean` | Direct AST WP, sequenced/guarded constructor specs, big-step soundness |
| `DeepLoops.lean` | Loop rule, operational soundness, explicit partial-correctness/divergence example |
| `Constraints.lean` | Strict bind inequality, endpoint/per-step distinction, semantic rejection with instrumentation, witness transport/recall |
| `Framing.lean` | A lossy concrete spec, proven preservation frame, precise CPS alternative |
| `FrameProc.lean` | Registered automatic meet-frame procedure with checked split/preservation proof |
| `Workflow.lean` | Bracketed specs/unfolding, grind `with`, grouped steps, `sym`, ordinary tactics, assumption simplification, and `until` |

The examples do not prove a complete industrial separation logic or a general total-correctness framework. They isolate the extension points with small checked implementations; the larger upstream examples and semantic choices above supply the next steps.
