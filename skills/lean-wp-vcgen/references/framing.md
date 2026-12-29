# Frames and frame procedures

Use this reference when a contract drops an unchanged fact, when assertions describe resources, or when implementing automatic frame inference. `examples/Framing.lean` checks explicit meet framing; `examples/FrameProc.lean` implements a working automatic meet-frame policy.

## The semantic rule

`WP.Frames op x F` contains:

```text
∀ Q E, op F (wp x Q E) ⊑ wp x (fun a => op F (Q a)) E
```

Here `op : Resource → Pred → Pred`. Resources need not themselves be assertions. The exceptional postcondition E is unchanged by this interface: preservation on normal return is not automatically preservation of a resource in the exception postcondition.

| Operator | Resource | Meaning |
|---|---|---|
| `meet` | Assertion F | Conjoin a preserved state fact |
| Separating conjunction | Ownership assertion F | Preserve disjoint resources |
| Cost shift | Natural number | Preserve an offset/budget according to the chosen cost semantics |

The ordinary meet frame is valid only when x preserves F. For conjunctive x, `WP.Frames.of_conjunctive` derives it from `∀ E, F ⊑ wp x (fun _ => F) E`. Its premise can be stronger than necessary for a particular fallible operation; prove `Frames` directly when appropriate.

`Framing.lean` has an operation modifying the first field of a pair. Its concrete spec omits the second field. The example first checks that the chosen unframed proof route fails, then supplies `fun s => s.2 = 7` and a preservation theorem. A precise continuation-style spec proves the same client without an explicit frame.

## Why an adjoint appears

For supremum-preserving `op F`, its upper adjoint satisfies:

```text
op F X ⊑ Q   ↔   X ⊑ upperAdjoint (op F) Q
```

The tactic uses the semantic frame theorem to reduce a target WP to:

```text
op F (wp x (fun a => upperAdjoint (op F) (Q a)) E)
```

For meet this adjoint is Heyting implication `F ⇨ Q`. For separating conjunction it is the magic wand. They are different residuals for different operators; ordinary implication is not a replacement for a separation wand.

At state-indexed predicates, a generic adjoint can lead to point-framing: a predicate gated by equality to the current state. The implementation has a special refolding path for meet's upper adjoint so it splits through the cleaner pointwise `⇨` rules.

## Explicit frames

```lean
vcgen frames
| ticket => fun s => s.2 = 7
with finish
```

Frame alternatives match program heads and arguments, not arbitrary points in a proof. Named pattern arguments can be used in the frame expression, and `_` is a wildcard. Alternatives are consumed by successful matching applications; repeated calls may need repeated alternatives. Unmatched alternatives are reported.

The default procedure uses a provided frame and otherwise declines. It does not automatically discover all unchanged state facts. A spec classified with a conjunctive precondition bypasses the frameproc path, so choosing such a spec can make a frame unnecessary. Inspect traces before interpreting an unused frame as evidence of a semantic problem.

## Internalizing the frame rule into WP

`PredTrans.frameClosure op base` is a different interpretation, characterized by:

```text
P ⊑ frameClosure(base) Q E
  ↔ ∀ r, op r P ⊑ base (fun a => op r (Q a)) E
```

Thus a spec must work under every held resource. With a unit action, the frame-closed WP is below the base WP: it can impose stricter requirements. It is not a tactic trick that proves every old contract unchanged.

`WP.of_frameClosure` constructs a WP. `WPMonad.of_frameClosure` additionally needs an action composition law and a unit action, plus supremum preservation, and constructs a lawful monadic interpretation. `WP.Frames.of_frameClosure` supplies resource framing for that interpretation.

For a separation logic, a primitive contract is commonly proved by showing the corresponding base execution triple with an arbitrary disjoint F on both sides. For cost accounting, a shift operator can reject programs that discard held cost. See upstream `vcgenSepLogic` and `vcgenTickFrames` in [sources](sources.md) for complete models.

Frame closure still observes the chosen base transformer. It does not recover a hidden trace erased by the program representation; apply the endpoint warning in [semantic constraints](semantic-constraints.md).

## Implement a frameproc in two phases

Import `Lean.Elab.Tactic.VCGen.FrameProc` and `FrameProcAttr`. Register a compiled meta definition of type `FrameProc` with `@[frameproc]`.

The record contains:

| Field | Role |
|---|---|
| `prog` | Head constant of the program type used for lookup |
| `opHead` | Frame-operator head constant |
| `mkOpAppM` | Build the operator at this goal's assertion type |
| `mkResourceTy` | Build its resource type |
| `proc` | Inference procedure in `GrindM` |

The procedure returns `.decline` or `.commit excessStates continuation`.

**Phase one:** `FrameInferenceInfo` contains the current precondition, entailment operator, WP application, optional supplied frame, selected spec name, and an operator builder. It does not yet contain the instantiated spec precondition. Commit to the state arguments at which the spec should run; the validated solver requires the same number as the original state arguments, although their values may differ.

**Phase two:** the solver has applied the frame rule and the selected spec at a schematic footprint. `FrameGoal` provides:

- `frame` and `footprint` metavariables;
- `specPre`, including its live logical variables;
- `preVC : footprint ⊑ specPre`;
- `specProof : footprint ⊑ W ...`, where W is the framed WP;
- `framedApp` and a `splitLatticeOp?` callback.

Assign the resource/footprint as needed and return `FrameSplit` with a proof of the split VC and the goals your procedure created. **The split proof must compose `specProof` into the original precondition's decomposition.** Merely assigning a frame and returning a fresh unproved split hole does not meet the protocol. The solver forwards the frame-rule/spec obligations; list only additional obligations your procedure created.

For a simple meet policy, `FrameDecision.ofFrame i frame` handles the proof plumbing using the whole precondition as footprint and the lattice splitter. `FrameProc.lean` automatically picks `fun later => later.2 = current.2` for a pair-state monad. The final proof still discharges `Frames`; registering a metaprogram does not assert preservation.

## Separation-logic cancellation

A heap-oriented procedure typically flattens separating conjunctions, matches the spec footprint against available atoms, assigns logical address/value variables, and takes the remaining atoms as the frame. Prove the partition using associativity, commutativity, unit, and monotonicity lemmas, then compose it with `specProof`.

Preserve these implementation invariants:

- Probe candidate matches without retaining assignments from failed `isDefEq` attempts; commit successful matches so spec variables stay instantiated.
- Keep unmatched resources as genuine residual obligations; syntactic cancellation alone does not establish aliasing or disjointness facts.
- Phase two cannot change its mind to `.decline`. If appropriate, fall back to the operator's unit frame with a proof.
- The solver can try a different candidate when spec application fails before phase two. Do not consume a pinned frame during an abandoned match.
- Reuse the goal's lattice/instance information and shared expressions; aggressive rebuilding and normalization can destroy performance on large programs.

Wrap a custom heap-assertion carrier when it must remain an abstract lattice. An abbreviation to `Heap → Prop` may cause the generic state-peeling path to introduce an entire heap and obscure the resource structure the frameproc needs.

The nightly's public `FrameProc` record has no field for installing arbitrary lattice rewrite rules. For a custom operator, implement the split proof using its algebra or use a supported splitter. Do not invent a `rewrites` field based on an older test comment; consult the actual record and `LatticeOp` implementation.
