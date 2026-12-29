# Troubleshooting

- [Diagnose](#diagnose)
- [Inspect shared state](#inspect-shared-state)
- [Performance and limits](#performance-and-limits)
- [Minimization and only](#minimization-and-only)
- [Version checks](#version-checks)

## Diagnose

| Symptom | Check and repair |
| --- | --- |
| Theorem never instantiates | Check normalized trigger terms, parameter coverage, and active scope; supply a specific instance or matching pattern. |
| Instance exists but conclusion is unavailable | Prove remaining premises or specialize remaining quantifiers. |
| Opaque term blocks a solver | Supply an accessible equation or conversion/API fact. |
| Many similar instances | Look for self-recreating triggers, helper expansion, or pairwise rules; narrow scope/patterns. |
| Repeated branches | Inspect conditionals, matches, disjunctions, and eager cases; establish a discriminating fact. |
| Quantified chain stops | Expose an intermediate instance; inspect generation/round limits. |
| Arithmetic stalls | Check bounds, lawful interfaces, missing nonlinear facts, and solver budgets. |

A displayed model may reflect an abstraction or missing instances; it is not a verified counterexample to the original theorem.

## Inspect shared state

Scope one relevant trace to the proof:

```lean
set_option trace.grind.ematch.instance true in
example (f : Nat → Nat) (h : ∀ n, f n = n + 1) : f 3 = 4 := by
  grind
```

Other traces: `trace.grind.split`, `trace.grind.ematch.pattern`, `trace.grind.eqc`, `trace.grind.simp`. Pattern traces may need to surround registration.

For inspection or intervention:

```lean
example (f : Nat → Nat) (h : ∀ n, f n = n + 1) : f 3 = 4 := by
  grind =>
    show_state
    show_local_thms
    finish?
```

- `show_eqcs` / `show_cases`: equivalence classes / pending splits. Inspection can fail when the requested collection is empty.
- `instantiate`: controlled E-matching; `finish`: resume default strategy; `finish?`: suggest a minimized continuation.
- `have hstep := h args`: inject a fact; it may close the goal immediately. `done` checks closure; another solving command after closure can fail.
- For local instantiation rules, use anchors reported by `show_local_thms` or suggestions. Bare `instantiate [h]` treats the local name as a constant and fails on the audited version.

If a framework already supplies a shared grind state, use its supported operations; restarting the outer tactic can duplicate work.

## Performance and limits

Compare the same goal/context/imports/configuration before and after changing an annotation. Count instances with tracing; measure separately with tracing disabled, e.g. `set_option profiler true`, across comparable runs. Removing a lemma can increase branching, so a shorter hint list is not necessarily faster.

Prefer a specific fact, selective pattern, or explicit mathematical decomposition before raising a limit. Adjust only the implicated budget, not all settings and heartbeats together.

Defaults in the audited `Init/Grind/Config.lean`:

| Field | Default | Controls |
| --- | ---: | --- |
| `splits` | 9 | Search splits; preprocessing splits are separate. |
| `ematch` | 5 | Instantiation rounds before splitting; resets after a split. |
| `gen`, `genLocal` | 8 each | Global/local theorem generation bounds. |
| `instances` | 1000 | Instances per branch. |
| `liaSteps` | 10000 | Integer arithmetic work. |
| `ringSteps` | 100000 | Algebraic solver work. |
| `ringMaxDegree` | 1024 | Polynomial degree. |
| `acSteps` | 1000 | Associative/commutative work. |

For example, `grind (gen := 12) [lemma]` raises a generation bound; it may extend a useful chain or amplify a loop. `+qlia` uses rational relaxation and is incomplete for integrality/divisibility-dependent goals; consider it for a suitable measured case.

Before broad registration, inspect patterns and test representative applications/replays. `#grind_lint inspect theoremName` checks synthetic instantiation growth; a pass does not guarantee speed on real goals.

## Minimization and `only`

`grind?` records successful search and tries smaller selections/replays, costing additional searches. It may suggest a single call, local theorem anchors, or an interactive sequence; it does not guarantee a globally minimal premise set.

Preserve `usr` in `grind only [usr lemma]`: the custom pattern registration remains a dependency. Ordinary `grind [usr lemma]` is unsupported on the audited version.

`only` restricts ordinary global E-matching/injectivity theorem selection. It retains:

- Local facts and quantified hypotheses, unless a generated selection further restricts local instantiation.
- Normalization, simprocs, extensionality/case mechanisms, and theory solvers.
- Applicable match equations and custom patterns selected with `usr`.

Replay in the actual file. A search lemma may create a needed trigger term without appearing as an obvious final proof dependency; collecting proof constants cannot replace replay/minimization.

## Version checks

Only investigate installed source when local checks leave behavior unresolved. Use `lean-toolchain`, `lake env lean --version`, and `lake env lean --print-prefix`; paths below are relative to `src/lean`.

| Question | Source |
| --- | --- |
| Attributes, configuration, interactive/lint syntax | `Init/Grind/{Attr,Config,Interactive,Lint}.lean` |
| Pattern grammar and selection | `Lean/Meta/Tactic/Grind/{Parser,Extension,EMatchTheorem}.lean` |
| Constraints, guards, instances | `Lean/Meta/Tactic/Grind/{EMatch,Types,Theorems}.lean` |
| Tactic parameters and suggestions | `Lean/Elab/Tactic/Grind/{Param,Main}.lean` |
| Attribute elaboration, selection, search, preprocessing, replay | `Lean/Meta/Tactic/Grind/{Attr,Main,Finish,Split,Simp,EMatchAction,CollectParams}.lean` |
| Standard-library pattern examples | `Init/Data/List/{Perm,Sublist}.lean`, `Init/Data/Array/Count.lean` |

[Maintenance checks](validation.lean) preserve the audited boundary assertions; [usage examples](examples.lean) illustrate ordinary proof development.
