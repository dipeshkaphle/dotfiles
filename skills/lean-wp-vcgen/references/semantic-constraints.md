# Capturing semantic constraints

Use this reference before adding a stronger WP to capture monotonic state, protocol transitions, invariants, permissions, history, or safety. `examples/Constraints.lean` checks the endpoint limitation and an instrumented repair.

## Choose what must be true, and when

| Requirement | Possible encoding | What to verify |
|---|---|---|
| Valid inputs/outputs | `Valid s ⇨ wpRun (Valid s' ⊓ Q)` | Validity is assumed initially, established at normal exits |
| Initial state must itself be valid | `Valid s ⊓ ...` | Invalid initial states are rejected, not vacuous |
| Endpoint relation | Add `R s s'` to the normal postcondition | Reflexivity/transitivity for pure/bind |
| Every step follows a protocol | Trace/step semantics or cumulative safety flag | Every primitive records/checks its transition |
| Stable knowledge | Witnessed predicates plus transport across R | Stability and monotonic knowledge propagation |
| Disjoint ownership | Separation algebra and a justified frame rule | Locality, aliasing, allocation/free behavior |
| Resource budget | Cost state/trace and resource frame operator | No reset/discard operation can evade accounting |
| Relational property of two runs | Product/coupled semantics or an explicit two-run assertion | A unary input/output relation is not automatically a hyperproperty |

These are design choices, not interchangeable syntax. If a failure branch omits validity or trace checks, state clearly whether failures are outside the guarantee or add obligations there too.

## Relation-enriched state WP

For executable `run : M α → S → m (α × S)`, consider:

```text
wpRel x Q E s =
  wpBase (run x s) (fun (a, t) => ⌜R s t⌝ ⊓ Q a t) E
```

Monotonicity follows from base monotonicity and meet monotonicity. Pure needs `R s s`. Bind composes `R s mid` and `R mid final` using transitivity. Taking R to be a preorder's ≤ gives monotonic endpoint state. Taking R to be the reflexive-transitive closure of legal transitions permits a path between endpoints.

Neither choice by itself says that the *actual hidden path* is legal.

## Endpoint constraints are weaker than per-step constraints

`Constraints.lean` defines a state monad with the normal WP:

```text
s ≤ finalState ∧ Q result finalState
```

The program `put 0; put 2`, started at 1, has:

- a valid composite endpoint condition `1 ≤ 2`;
- an invalid first-step condition `1 ≤ 0`;
- therefore a direct semantic proof of the composite triple, but no successful compositional proof from the stronger per-call `put` specs.

The example proves all three relevant claims: the endpoint triple, the first-step WP's negation, and failure of the chosen VC-generation/solver route. A tactic failure alone would not prove semantic rejection.

This is allowed by the one-directional bind law. Do not claim that automatically generating a check for each visible call makes the underlying interpretation enforce it under every alternative proof or unfolding.

There is a fundamental representation issue: if the program is only an extensional state-transforming function, a bad path followed by compensation may denote the same function as a good path. No predicate of that function alone can recover discarded execution history.

## Ways to enforce step safety

1. **Instrument execution.** Thread an irreversible flag or log. The example updates `ok := ok && decide (s ≤ next)`, and proves the dip program cannot end with `ok = true`. This conclusion assumes all relevant writes use the instrumented primitive and no operation can reset the flag. Hide constructors/unchecked writes if claiming an interface-wide guarantee.
2. **Keep syntax or traces.** Define WP over an AST or trace semantics that checks every primitive transition and composes those checks. Prove the step-sensitive semantics projects to the actual evaluator.
3. **Restrict the representation.** Store proofs/capabilities that constrain operations, or use indexed computations. A proof of an endpoint relation still only certifies endpoints unless the representation also retains or restricts intermediate actions.

Choose the smallest representation that retains the required evidence. Ghost traces can supply it without changing runtime behavior, but require an adequacy/erasure theorem.

## Stable facts and witness/recall

For reflexive/transitive R:

```text
Stable p := ∀ s t, R s t → p s → p t
Witnessed p s := ∃ past, R past s ∧ p past
```

Current p gives a witness by reflexivity. Witnessed p transports to later states by transitivity. Stable p lets a witnessed fact be recalled at the current state. The example proves these three lemmas for Nat ≤.

No-op ghost operations can expose these facts in continuation specs, for example:

```text
witness: p s ⊓ (Witnessed p s ⇨ Q () s)
recall:  Witnessed p s ⊓ Stable p ⊓ (p s ⇨ Q () s)
```

A witness operation may additionally require stability as an interface policy. Logically, creating the existential witness only needs reflexivity and p; recall is where stability is essential. Distinguish a useful API discipline from a minimal theorem premise.

The continuation must retain the witnessed information across relevant steps. A concrete postcondition that drops it needs strengthening/framing; merely declaring no-op functions called witness/recall stores no knowledge.

## Combining constraints

Conjoin relations when each is reflexive/transitive. Product state can separate executable data, ghost history, and permissions. For an invariant-preserving WP, carefully distinguish assuming validity at entry from requiring it, and prove that each component's guarantee is re-established at the state passed to bind's continuation.

For exceptions, decide whether constraints cover only successful runs or also failed prefixes. An ordinary state-result WP may lose the failed state entirely. For nondeterminism, specify universal versus existential quantification. For liveness/termination, a safety invariant is insufficient.

## Validation that tests the semantics

Use a good client, a locally invalid primitive, a bad-then-compensating composite, and an exceptional/early-exit path when applicable. Prove the intended rejection as `¬ wp ...` or a contradiction from a purported triple, not just a failed tactic invocation. Check alternate specs and direct unfolding against the same interpretation. Finally, check that no public constructor bypasses instrumentation when making a universal claim about all programs of the type.
