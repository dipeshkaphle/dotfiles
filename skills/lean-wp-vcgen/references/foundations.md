# Foundations: what a WP instance actually promises

Use this reference when selecting assertions, proving an interpretation lawful, or assessing what a verification theorem establishes. See [sources](sources.md) for the validated nightly and implementation locations.

## The layers

| Layer | Purpose | Obligation |
|---|---|---|
| `Assertion Pred` | Assertion carrier, an alias class for `CompleteLattice Pred` | Supply its order, arbitrary meets/joins and laws |
| `PredTrans Pred EPred Value` | A transformer taking normal and exceptional postconditions | The raw structure does not itself certify monotonicity |
| `WP Prog Value Pred EPred` | Assign a transformer to each program | `wp_trans_monotone` in both postconditions |
| `WPMonad m Pred EPred` | A lawful monad with a `WP` for every result type | `LawfulMonad`, `pure_le_wp_pure`, `bind_le_wp_bind` |
| `Triple x P Q E` | A contract | A proof of `P ⊑ wp x Q E` |
| `WPConjunctive x` | Combining independently established normal/error postconditions | Additional meet-preservation inequality |
| Operational soundness | Connect the chosen interpretation to execution | A theorem about returned values, errors, traces, etc. |

`Prog` can be `m α`, an AST, or another program representation. The other three parameters of `WP` are `outParam`s: instance search uses the program type to determine the value and assertion types. A special interpretation therefore needs a distinct program type or an explicitly supplied instance. Merely choosing a different desired postcondition does not select a different interpretation.

`WPMonad.toWP` exposes its interpretations through a low-priority instance. Avoid having a bespoke `WP` disagree with the `toWP` used by your `WPMonad`; generic monadic rules must refer to the same interpretation as the goal.

## Order and logic

`P ⊑ Q` means that P entails Q. For `Prop`, it is implication. For `State → Prop`, it is pointwise implication. Stronger requirements are lower in this order; `⊥` entails everything, and everything entails `⊤`.

| Assertion expression | At `Prop` | At a state predicate |
|---|---|---|
| `⌜p⌝` | The proposition p | State-independent p |
| `P ⊓ Q` | Conjunction | Both predicates on the same state |
| `P ⊔ Q` | Disjunction | Either predicate on the same state |
| `⨅ x, P x` | Universal quantification | Pointwise universal quantification |
| `⨆ x, P x` | Existential quantification | Pointwise existential quantification |
| `P ⇨ Q` | Implication | Pointwise Heyting implication |

Complete-lattice structure alone does not make all intuitionistic implication laws available. `himp P Q` is defined as the candidate upper adjoint of `meet P`; its counit needs `PreservesSup (meet P)`. `Heyting Pred` abbreviates `∀ P, PreservesSup (meet P)`. Prop and ordinary function lattices over Prop have the intended laws. For a custom assertion lattice, state the needed assumptions rather than silently assuming distributivity.

Meet does not mean disjoint ownership. A separation logic supplies its own operator and laws; see [framing](framing.md).

## The monadic laws are inequalities

Suppressing explicit instance arguments:

```text
Q a ⊑ wp (pure a) Q E
wp x (fun a => wp (f a) Q E) E ⊑ wp (x >>= f) Q E
```

The nested WP is sufficient for the composite WP. The reverse implication is not a field of the class. Likewise, `wp (pure a) Q E = Q a` is not available from `WPMonad` alone. Std's concrete state interpretation has stronger equations, but an enriched interpretation can have a strict bind inequality.

For example, require an initial/final relation R in a state transformer's normal postcondition. Two nested WPs require R on each subcomputation; a composite WP may require only R between the outer endpoints. Reflexivity validates pure; transitivity validates bind. See the checked counterexample in `examples/Constraints.lean` and [semantic constraints](semantic-constraints.md).

## Conjunctivity is extra structure

Monotonicity gives the direction from a WP of a meet to each separate WP. `WPConjunctive x` supplies the converse combination direction:

```text
wp x Q₁ E₁ ⊓ wp x Q₂ E₂
  ⊑ wp x (fun a => Q₁ a ⊓ Q₂ a) (E₁ ⊓ E₂)
```

This supports combining specifications and meet-based preservation arguments. Deterministic substitution is conjunctive. Demonic universal choice generally supports conjunction; angelic existential choice need not, because different witnesses can establish the two conjuncts. Prove the property for the actual interpretation.

The tactic's `conjunctivePre` flag is a separate, syntactic classification of a spec in its schematic postconditions. It is an optimization affecting framing, not a typeclass proof of `WPConjunctive`.

## Triples and errors

```lean
Triple x P Q E
-- notation:
⦃ P ⦄ x ⦃ Q; E ⦄
```

The structure has a single field, `Triple.le_wp`. Use `constructor` or `Triple.iff.mpr` to establish it. Omitting the exceptional postcondition in notation sets it to `⊥`, not `⊤`. For an exception-aware standard interpretation, bottom rules out exceptional outcomes; top places no restriction on them. `EStack⟨⟩` is the empty exception stack, with its single inhabitant `estack⟨⟩` (also `()`).

A state transformer adds a state parameter to normal assertions, while an exception transformer adds a layer to `EPred`. Their order determines whether errors carry state; see [shallow embeddings](shallow-embeddings.md).

## Adequacy, safety, and termination

The class laws validate reasoning *inside an interpretation*. They do not alone relate it to an evaluator. For example, the constant-top transformer is monotone and satisfies the two inequalities but proves no useful execution property by itself.

Std's `LawfulWPMonadAttach` supplies a returned-value soundness bridge using `MonadAttach.CanReturn`. The `of_canReturn_run_wp` and `of_run_eq_wp` families specialize this to transformers and concrete runs. These returned-value statements do not automatically establish termination, absence of errors, or an arbitrary trace invariant.

For a custom evaluator, prove a direct bridge such as:

```text
P s → Triple c P Q E → Eval c s (.ok a s') → Q a s'
```

and an error branch where relevant. If nontermination or stuck states matter, state their treatment explicitly. Universal quantification over terminating runs is vacuous when there are none; total correctness requires more. The finite AST example proves a big-step soundness theorem, and the loop example explicitly demonstrates partial correctness.
