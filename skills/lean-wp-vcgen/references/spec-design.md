# Spec design: from triples to useful proof states

Read this when writing `@[spec]`, choosing contract shape, or fixing awkward generated hypotheses. The runnable files are `examples/SpecDesign.lean`, `examples/BinderNames.lean`, `examples/Deep.lean`, and `examples/Framing.lean`.

## 1. Choose the contract boundary

A concrete contract fixes a precondition and a postcondition:

```lean
theorem next_concrete (n : Nat) :
    Triple (next n) True (fun r => r = n + 1) () := ...
```

A continuation-style contract quantifies over the caller's postcondition and mentions it in the precondition:

```lean
theorem next_cps (n : Nat) (Q : Nat → Prop) :
    Triple (next n) (Q (n + 1)) Q () := ...
```

Both describe the same `Id` operation. For state, the continuation includes the final state:

```text
Triple (update f)
  (fun s => obligations s ⊓ Q () (f s)) Q E
```

A continuation-style spec can itself be an approximation. Quantifying Q does not prove that its precondition is exactly the WP. A concrete contract can expose a full state equation and preserve all relevant information; being concrete is not inherently lossy.

## 2. How concrete triples become general backward rules

`@[spec]` stores a program-keyed theorem. `SpecTheorem.instantiate` instantiates its telescope and normalizes a `Triple` proof into an entailment via `tripleToWpProof?`:

```text
spec : P ⊑ wp x R E
```

`mkSpecBackwardProof` generalizes it for a goal with arbitrary pre/postconditions:

```text
hpre  : pre ⊑ P
hpost : ∀ a, R a ⊑ Q a
herr  : E ⊑ F
-----------------------
pre ⊑ wp x Q F
```

Normal postcondition generalization uses `WP.wp_consequence_le`, exceptional generalization uses `WP.wp_econs_le`, and precondition generalization uses order transitivity. `examples/SpecDesign.lean` includes the corresponding explicit theorem `generalize`.

Details that affect actual VCs:

- A postcondition that is already a schematic metavariable is reused and instantiated to the target continuation; no separate normal-postcondition weakening premise is added. The check occurs after theorem instantiation. A locally fixed Q is not necessarily schematic.
- Concrete normal-postcondition implications quantify over the result **and fresh final-state arguments**. In `State → Prop`, read this as `∀ r s', R r s' → Q r s'`. The precondition VC instead specializes at the current initial state.
- The precondition is always generalized, even if it was already schematic.
- Concrete exception stacks are decomposed componentwise. Schematic components are matched to the target components. A bottom exception postcondition weakens automatically, without an exception VC.
- Original theorem premises survive as additional obligations. They are not automatically moved into the current-state precondition.
- Equational specs also enter this pipeline: `lhs = rhs` gives `wp rhs Q E ⊑ wp lhs Q E`, with schematic Q/E. This is how unfolding/equality rules can expose another program.

This transformation proves a consequence of the supplied contract; it does not reconstruct the evaluator's strongest available information. A concrete contract that omits an unchanged field does not recover that field merely because its postcondition is generalized.

## 3. State the obligations and the supplied facts separately

For a primitive that requires A, returns a result/state, and establishes B, a useful shape is:

```text
fun s => ⌜A s⌝ ⊓ (⌜B result nextState⌝ ⇨ Q result nextState)
```

The meet produces a caller obligation for A and a continuation obligation under B. The primitive's spec proof must establish B before invoking the continuation.

For an abstract result, use a quantified continuation, for example at `Prop`:

```text
A ∧ (∀ result, ResultFacts result → Q result)
```

At a general assertion carrier, use `⨅ result, ⌜ResultFacts result⌝ ⇨ Q result`; ordinary `∀` builds a proposition rather than a value of an arbitrary assertion type.

| Shape | Operational effect on proof obligations |
|---|---|
| `⌜A⌝ ⊓ Q r` | Prove A and the continuation |
| `⌜B⌝ ⇨ Q r` | Verify the continuation with B available |
| `⌜A⌝ ⊓ (⌜B⌝ ⇨ Q r)` | Keep requirement and supplied fact in different roles |
| `⌜A → B⌝` | One embedded proposition; it is not a program continuation |
| `(h : A) → Triple ...` | A theorem premise; its state and scope come from its type |
| `Triple ... (fun s => ⌜A s⌝ ⊓ ...) ...` | A requirement checked at the current program state |

Do not replace `A ⊓ continuation` with `A ⇨ continuation` merely to get a convenient hypothesis. That changes a requirement into an assumption and may make verification vacuous when A is false.

At Prop, `∧` and `⊓` agree logically, as do `→` and `⇨`. Their syntactic recognition is not identical everywhere. Use `⊓`, `⇨`, `⨅` when specifying abstract assertions or targeting the tactic's lattice machinery; use plain propositions where appropriate, and check the proof state.

## 4. Follow the generated VCs

After rule application, `vcgen` introduces state arguments, lifts Prop/pure preconditions into hypotheses where justified, and decomposes supported RHS connectives. Meets split; implication contributes its antecedent to the precondition; quantification introduces binders. Nested WPs in the resulting continuation are processed recursively.

For the `next` examples with target `n < r`, the essential residuals are:

```text
concrete:      r : Nat, h : r = n + 1 ⊢ n < r
continuation:                         ⊢ n < n + 1
```

Case labels and trivial discharged premises depend on the version. `SpecDesign.lean` checks both proofs; inspect plain `vcgen` to see the residuals before a solver runs.

For a custom AST branch, a precondition using a plain `if` around WPs can remain as an ordinary proposition containing WPs. A useful decomposable alternative is:

```text
(⌜guard = true⌝ ⇨ wp yes Q E) ⊓
(⌜guard = false⌝ ⇨ wp no Q E)
```

`Deep.lean` uses this shape and proves its soundness. It yields separate guarded branch obligations whose WPs remain visible to `vcgen`.

## 5. Continuation shape and framing

The `isConjunctiveInPosts` analysis computes the spec's `conjunctivePre` flag. On this nightly it recognizes schematic Q/E applications in supported contexts: lambdas, meet, `And`, `iInf`, the consequent of `himp`, certain projections, nested WP postconditions, and `binderNameHint` payloads. Occurrence in the program or in a theorem binder's type rejects the direct classification. Plain `∀`/`→` is handled by goal decomposition but is not a recognized arm of this syntactic classifier.

When classified, the solver applies the spec directly and skips the frame procedure. Otherwise a frame procedure may run, and declining still allows direct spec application. This is not a semantic completeness test: logically equivalent statements can classify differently.

Avoid putting continuation-dependent branch triples into separate premises unless that interface is necessary. For example, separate `Pyes ⊑ wp yes Q E` / `Pno ⊑ wp no Q E` premises require choosing their preconditions over all states. Putting the guarded WPs directly inside the main precondition keeps them at the current state and carries its context naturally. Loop induction principles often need separate premises; supply the invariant explicitly there.

Concrete contracts often need a frame when the target refers to state omitted by the postcondition. `Framing.lean` checks failure of an unframed lossy contract, success with a proven frame, and success with a precise continuation contract. See [framing](framing.md).

## 6. Accessible names with binderNameHint

`binderNameHint v binder payload` is definitionally `payload`. It carries a naming request, not a proposition or extra proof premise. The second argument is a **binder-bearing expression**, not a string: typically a program continuation `f`, which becomes `fun chosen => ...` when instantiated.

The standard bind spec uses:

```text
wp x (fun a => binderNameHint a f (wp (f a) Q E)) E
```

For `let chosen ← x; ...`, the instantiated f supplies the accessible name `chosen` for the fresh a. This remains useful when a spec abstracts the return value rather than substituting an explicit expression.

`BinderNames.lean` proves a custom higher-order spec with precondition:

```lean
∀ a, a = n → binderNameHint a f (wp (f a) Q E)
```

Applying it to `withValue n (fun chosen => pure (chosen + 1))` leaves:

```text
case vc1
n chosen : Nat
x✝ : chosen = n
⊢ n < chosen + 1
```

The example uses `guard_hyp chosen : Nat` and `guard_target` to verify that the name is accessible in the proof, not just pretty-printed.

Implementation details worth preserving:

- `vcgen` has dedicated support in `consumeBinderNameHint?`; ordinary `apply` does not implement this naming behavior.
- It consumes head-position hints on the target or either side of an entailment, including chained hints. Put the marker where decomposition will expose it; a deeply hidden marker is not an arbitrary recursive rename instruction.
- The variable must be a local free variable. Already accessible names are retained: the first successful hint wins.
- The binder expression is inspected for a usable lambda name after the relevant instantiation/beta reduction. An opaque function constant may not supply one.
- Right-nested tuple leaves can receive names from a state lambda's tuple-matching alternative when arities match. Std's loop gadgets chain hints for prefix, suffix, current element, and accumulator/state names.
- The classifier ignores the marker and examines its payload, so a hint does not by itself destroy conjunctive-precondition recognition.

Do not globally change transparency or simplify away all hints before `vcgen` processes them. The nightly deliberately keeps this marker visible to tactics while making it trivial for kernel conversion. Use `case`/`rename_i` for ad hoc proof-local renaming; use hints in reusable specs to preserve program/invariant names.

## 7. Registration and selection

Register theorems with `@[spec]`, or provide a theorem locally in `vcgen [my_spec]`. Definitions in brackets contribute equations/unfolding rules; bracketed equalities can rewrite programs. A bare pure theorem about arithmetic is normally a solver lemma, not a WP contract; supply it to `finish [...]` or a later tactic as appropriate.

Candidates are matched by program and sorted by priority. The first whose backward rule applies is used; this is not a search over all specs until their resulting arithmetic VCs close. Missing required typeclass instances can cause fallback to another candidate. Ordinary proof premises are not such an automatic semantic fallback mechanism.

Named call-site specs, `*`-collected hypotheses, and bracketed unfolding have distinct priority bands above ordinary `@[spec high]`; deliberately larger numeric priorities can exceed those bands. See [workflow](vcgen-workflow.md) before relying on ordering. Keep a single predictable default spec and name alternatives explicitly when possible.
