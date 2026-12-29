---
name: lean-grind
description: Write, repair, and speed up Lean 4 proofs with grind. Use for hint selection, grind_pattern, function annotations, grind? minimization, and failed or expensive grind calls; not unrelated Lean tooling.
---

# Effective `grind` proofs

## Workflow

1. **Try `grind`.** It handles logic, equalities, linear arithmetic, polynomial equations, and combinations of these. Use an obvious `exact` or `rfl` directly. Supply induction or invariants explicitly when needed.
2. **Identify the missing step.** If the application is known, add `have hstep := lemma args`, then `grind`. For repeated instantiation, try `grind [lemma]`. For a defining equation, try `grind [functionName]`.
3. **Check the trigger.** Does its application occur after normalization, and can it determine the theorem arguments? Inspect inferred patterns with `@[grind? =]` or another selector. Supply a concrete instance or a custom pattern when matching misses.
4. **Discover, then minimize.** Once the proof works, run the corresponding `grind?` and replay its suggested replacement. Preserve modifiers, configuration, and any interactive steps. Let the tactic find the `grind only [...]` list; do not enumerate it in advance or chase a manually minimal list.
5. **Compile in context.** Check the exact replacement with the project's imports and pinned toolchain. Preserve the statement and hypotheses; remove exploratory diagnostics.

## Choose useful hints

- Local hypotheses, including quantified ones, are already available. Bare `grind [h]` rejects a local name on the audited version; use the context or an application such as `grind [h 3]`.
- `@[grind] def f ...` registers Lean's defining equations, including recursive functions and specification predicates. It saves one-step unfolding lemmas; it does not generate arbitrary properties or induction proofs.
- Prefer call-local hints or `attribute [local grind] f` until broader reuse justifies a global annotation. Equations can introduce more matching applications and conditionals, causing substantial extra work.
- E-matching selectors choose triggers, not rewrite directions. Matching a premise term does not prove the premise. Guards delay activation but still incur matching/deferred-work costs.
- `+locals` adds definitions from the current file. `+suggestions` needs a configured library suggestion engine. Use these for exploration, then replay a checked suggestion.

## Avoid unnecessary search

Do not routinely simplify or unfold everything before `grind`: that can erase useful triggers. For slow proofs, inspect instances/splits, supply a specific fact, narrow a trigger, or decompose the obligation before raising limits. Measure with tracing disabled; fewer hints are not necessarily faster.

Pure arithmetic is a primary use case. `lia` uses the same integer solver through restricted `grind`; `omega` is a separate implementation with broad overlap. Different preprocessing and theorem sets prevent universal script interchangeability. Use another tactic for an identified gap or measured benefit; consider `bv_decide` for large bit-level search. Nonlinear inequalities may need additional facts even when polynomial equations succeed.

`grind only` still uses local facts, normalization, structural mechanisms, and theory solvers. Replaying `grind?` suggestions is more reliable than collecting constants from the final proof term.

## Read only what the task needs

- [Hints](references/hints.md): all selectors/constraints, function annotations, and library design.
- [Troubleshooting](references/troubleshooting.md): traces, interactive commands, limits, and replay details.
- [Examples](references/examples.lean): checked proof-writing examples, including the IndexMap-inspired pattern.
- [Maintenance checks](references/validation.lean): version boundaries and negative tests; not proof templates.

Audited on Lean `4.35.0-nightly-2026-08-22`, commit `fd0efc4306a7773c2cd4e079ddaa907426d0f5da`. Advice is heuristic; syntax and boundaries are version-specific. Use the target project's compiler. Routine use needs no web search; consult installed source only for unresolved behavior or version differences.
