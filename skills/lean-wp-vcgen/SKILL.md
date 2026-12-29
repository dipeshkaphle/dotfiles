---
name: lean-wp-vcgen
description: Design and prove Lean Std.WP interpretations for monads or ASTs, write ergonomic @[spec] contracts, and use or extend vcgen, including invariants, semantic constraints, framing, frameproc, and binderNameHint. Use for WP semantics and verification-condition design, not unrelated Lean proof search.
---

# Lean WP and vcgen

Build a sound interpretation and specifications that expose useful verification conditions. Keep the semantics being verified explicit: a successful `vcgen` proof establishes the selected `WP` interpretation, whose connection to execution must also be justified.

## Start with the task

Read only the relevant references:

| Task | Reference and runnable example |
|---|---|
| Understand assertions, WP laws, triples, or execution soundness | [Foundations](references/foundations.md) |
| Write or improve a spec, understand concrete-to-general rule construction, or name generated binders | [Spec design](references/spec-design.md); `examples/SpecDesign.lean`, `examples/BinderNames.lean` |
| Define an interpretation for a monad or transformer | [Shallow embeddings](references/shallow-embeddings.md); `examples/Shallow.lean` |
| Verify an AST directly or design its constructor/loop rules | [Deep embeddings](references/deep-embeddings.md); `examples/Deep.lean`, `examples/DeepLoops.lean` |
| Capture invariants, allowed transitions, stable facts, traces, or safety | [Semantic constraints](references/semantic-constraints.md); `examples/Constraints.lean` |
| Preserve facts/resources across a contract or implement a frame procedure | [Framing](references/framing.md); `examples/Framing.lean`, `examples/FrameProc.lean` |
| Use `vcgen [...] with ...`, `until`, traces, or diagnose residual VCs | [vcgen workflow](references/vcgen-workflow.md); `examples/Workflow.lean` |

## Working method

1. Determine the project's Lean version and the actual `WP` instance selected for the program type. This skill is validated on `leanprover/lean4:nightly-2026-08-21`, commit `e9c0364b5bb39bf23b1a7279d4d4be29b992f368`. Adapt imports and declarations to the user's toolchain; do not change their toolchain just to fit these examples. [Source map](references/sources.md) identifies the implementation and upstream tests.
2. State the semantic guarantee before encoding it: return properties, error behavior, termination, permitted transitions, history, or resource preservation. Decide what the program representation retains and what its interpretation can observe.
3. For a new interpretation, prove monotonicity and, for monads, `LawfulMonad` plus the one-directional `pure` and `bind` WP laws. Prove an execution/operational soundness result where applicable. Do not assume `WPMonad` alone proves adequacy or equality with a mathematically weakest transformer.
4. Prefer continuation-style primitive specs when they expose precise state updates and useful facts naturally. Use concrete contracts for abstraction boundaries. Inspect how generalization and framing affect the information available to the continuation.
5. Inspect residual goals with plain `vcgen` before adding a solver. Use lattice meet for separate obligations, implication for facts made available to a continuation, and `binderNameHint` for names supplied by program continuations. Verify actual proof states instead of relying on logical equivalence alone.
6. Compile the changed declarations and representative clients. When adding a semantic constraint, also check a program that violates it; distinguish a proof-search failure from a proved semantic rejection. An endpoint relation does not automatically constrain hidden intermediate execution steps.

## Essential cautions

- `WP`'s value/assertion/exception types are output parameters: the program type selects the interpretation. Use a distinct wrapper for a genuinely different interpretation; an abbreviation may retain an existing instance.
- `Assertion` means complete lattice. Full Heyting adjunction and frame rules require the appropriate supremum-preservation assumptions; they do not follow for every complete lattice.
- A stronger primitive spec does not prevent verification through a weaker underlying WP or another spec. Put mandatory guarantees in semantics/representation and prove composition preserves them.
- `conjunctivePre` is a syntactic spec classification used to bypass frame inference, not a proof that the entire semantics is conjunctive.
- `vcgen ... with ...` expects a grind-mode step. Use `vcgen <;> tactic` for ordinary tactics. A leftover VC remains an obligation.

The example files are standalone and import only Lean's toolchain libraries. From a project using the validated toolchain, run `lake env lean /path/to/this-skill/examples/SpecDesign.lean`, and similarly for another example. They contain no admitted proofs or project imports. Exact diagnostic wording and generated case numbers are version-sensitive.
