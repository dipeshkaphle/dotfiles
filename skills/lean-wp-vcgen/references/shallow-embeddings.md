# Shallow embeddings: monads and transformers

Use this reference when computations already are Lean functions/monadic values. `examples/Shallow.lean` supplies a complete small custom monad with WP laws, primitive spec, client proof, and execution soundness.

## Reuse an interpretation or introduce a new one

If the intended semantics is ordinary reader/state/error behavior, reuse Std's transformer instances and write domain-specific operations/specs. If mandatory constraints change the interpretation, introduce a distinct program type. A type alias that unfolds to `StateT` can inherit its existing WP and defeat the intended separation.

The example declares a higher-kinded wrapper:

```lean
def Counter := StateM Nat
deriving Monad, LawfulMonad
```

This is a definition at the monad constructor, not `def Counter (α) := ... deriving Monad`; the latter asks deriving to handle the saturated result type. A structure wrapper gives stronger control over constructors and abstraction; prove its monad laws by extensionality or transport them through the representation isomorphism.

Then define a `WPMonad Counter (Nat → Prop) EStack⟨⟩`. For a deterministic function `run : Counter α → Nat → α × Nat`, the interpretation is substitution:

```text
wp x Q E s = Q (run x s).1 (run x s).2
```

Monotonicity follows by applying the pointwise implication at that result/state. Pure and bind follow from the run equations. Keep a lemma exposing this equation for semantic proofs; avoid globally unfolding every WP in client verification, where registered specs provide the compositional interface.

## Transformer recipe

Given a base `WPMonad m Pred EPred`, ordinary state adds a state argument:

```text
wp (x : StateT σ m α) Q E s
  = wp (x.run s) (fun (a, s') => Q a s') E
```

For each custom transformer:

1. Define its run representation and monadic operations.
2. Specify how normal and exceptional postconditions map to the base transformer.
3. Prove transformer monotonicity from base monotonicity.
4. Prove pure/bind inequalities using the base inequalities, not assumed equalities.
5. Add run/WP bridge lemmas, primitive specs, and any justified conjunctivity or frame instances.
6. Verify a composed client over both `Id` and a nontrivial base when claiming transformer generality.

The included `Counter` is deliberately a small concrete instance. Std's `StateT.wpInst` / `StateT.instWPMonad` are the generic template. For a relation-enriched transformer, see [semantic constraints](semantic-constraints.md): extra proof obligations enter the base normal postcondition and compose via relation transitivity.

## Transformer order changes error information

| Program | Normal assertion carrier | Exceptional assertion carrier |
|---|---|---|
| `Id` | `Prop` | `EStack⟨⟩` |
| `StateT σ m` | `σ → Pred` | `EPred` |
| `ReaderT ρ m` | `ρ → Pred` | `EPred` |
| `ExceptT ε m` | `Pred` | `(ε → Pred) × EPred` |
| `OptionT m` | `Pred` | `(Unit → Pred) × EPred` |
| `EStateM ε σ` | `σ → Prop` | `ε → σ → Prop` |

For `ExceptT ε (StateM σ)`, the error layer has access to state: `ε → σ → Prop`. For `StateT σ (Except ε)`, the failed base computation returns no result/state pair, so the exceptional predicate is `ε → Prop`. Do not describe an error-state invariant that the representation does not expose.

Catch/restore/lift operations need their own correspondence laws and specs. A lift's type alone does not prove that it preserves an enriched invariant. In a transformer claimed generic over m, check what happens when the base throws before returning the state pair.

## Primitive specs and client ergonomics

For an operation returning the old state and incrementing by k, the precise primitive contract is:

```text
Triple (advance k) (fun s => Q s (s + k)) Q E
```

It directly substitutes the returned value and final state into the continuation. No extra abstract state needs to be inferred. For opaque allocation/selection, quantify the abstract result and supply its validity/freshness facts; see [spec design](spec-design.md).

Specifications for overloaded class operations (`get`, `set`, `modifyGet`, lifts) must match the actual elaborated operation. Having a spec for a wrapper function does not guarantee a class-method call will select it. Check the program shown in missing-spec diagnostics or name the desired operation/spec explicitly.

## Nondeterminism and failures

For demonic choice, every allowed result must satisfy Q: `∀ result, allowed result → Q result`. For angelic choice, some allowed result suffices. These are different semantics with different conjunctivity properties. Universal choice over an empty set can be vacuous; model availability/progress separately when empty choice means failure.

Decide whether failure invokes an exceptional postcondition, means False (rejected behavior), or means True (liberal partial correctness). These choices cannot be fixed by reshaping a spec later.

## Ghost information

Add ghost state for history, permissions, provenance, or witnessed facts when execution alone does not retain them. Prove that the enriched run projects to the executable run and that the ghost invariant is preserved. Erasure/no-op execution is not itself evidence that a ghost assertion is sound. Keep proof obligations in logical state or primitive contracts and check every operation capable of modifying that state.

If defining proof-dependent state assertions such as `(s : State) → Valid s → Prop`, first check tactic support. The validated nightly has an upstream regression documenting that dependent Pi assertion peeling is unsupported. Prefer `State → Prop` with explicit validity assumptions, or a bundled valid-state type when that matches the intended semantics.
