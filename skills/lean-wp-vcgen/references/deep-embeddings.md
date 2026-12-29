# Deep embeddings: direct AST verification

Use `WP` directly when the program is syntax. It does not need to be a monad. `examples/Deep.lean` provides a finite language with sequencing/branching and a big-step soundness proof; `examples/DeepLoops.lean` adds invariant-based partial-correctness loops.

## Keep syntax visible to spec selection

Define a program type with constructors for the language. Choose `Value`, `Pred`, and `EPred` independently of monadic notation. For a command that returns no value, a useful choice is:

```text
WP Cmd Unit (State → Prop) EStack⟨⟩
```

Put read-only environments in the assertion when useful: `Env → State → Prop`. Then the program remains a bare constructor-headed `Cmd`, so specs can be indexed by `.assign`, `.seq`, `.call`, etc. A theorem about a particular named function can match `.call name` and expose its contract without unfolding every caller.

## Three interpretation routes

| Route | Useful when | Required connection |
|---|---|---|
| Substitution through a total evaluator | Finite deterministic syntax | Prove evaluator agrees with the language semantics |
| Direct semantic predicate transformer | Loops, nondeterminism, stuckness, or trace constraints matter | Prove its relation to operational behavior |
| Interpret into a WP monad | A semantic monad already captures the language's effects | Interpreter adequacy plus the monad's WP soundness |

For a total evaluator, `wp c Q E s := Q () (run c s)` gives monotonicity immediately. This is the finite example. It also defines `Eval` independently and proves `Eval c s t → run c s = t`, from which triple soundness follows.

For an interpreter, verifying `eval c` works but presents interpreter calls to spec search. A direct `WP Cmd ...` can wrap that interpretation and expose constructor rules, retaining an AST-oriented interface.

## Constructor rules should recurse at the WP layer

The sequencing rule should expose:

```text
Triple (Cmd.seq first second)
  (wp first (fun _ => wp second Q E) E) Q E
```

The assignment rule substitutes the updated state in Q. The branch rule can use:

```text
fun s => (⌜guard s = true⌝ ⇨ wp yes Q E s) ⊓
         (⌜guard s = false⌝ ⇨ wp no Q E s)
```

This exposes both guarded branches to the lattice splitter. A raw `if` precondition is logically reasonable but can leave nested WPs inside a residual ordinary proposition. See [spec design](spec-design.md).

Keep recursive subcommands as `wp subcommand ...`, not a private `wpCmd` helper whose name the tactic does not recognize. Prove a private bridge once and use it to establish the public constructor specs. Avoid a global simp rule that expands an entire recursive WP into an uncontrolled semantic expression.

## Loops: distinguish the proof principle from termination

The loop example defines:

```text
wlp (while guard body) Q s :=
  ∃ I, I s ∧
    (∀ t, I t → guard t = true → wlp body I t) ∧
    (∀ t, I t → guard t = false → Q t)
```

This is an invariant-based partial-correctness interpretation. The accompanying big-step theorem proves Q for every terminating evaluation. It does not assert a terminating evaluation exists. The checked `divergent_wlp` example proves a False exit postcondition for an always-true loop, demonstrating this limit explicitly.

The reusable loop rule takes I, a body triple preserving I under the guard, and an exit implication, and concludes a triple whose precondition is `fun s => I s`. Pointwise eta expansion keeps the actual assertion carrier `State → Prop`. The semantic invariant must record everything needed by the body and exit proof, including relationships to initial inputs. The toy countdown needs only True because the guard itself gives the final zero fact. The example proves the semantic claims directly, without prescribing a tactic-level invariant-entry workflow.

For total correctness, add a well-founded measure/variant and require its decrease on every continuing iteration, as well as termination of the body. For nondeterministic loops, reason about every possible continuing branch; the existence of one terminating path is not demonic total correctness. Choose a least/greatest fixed-point or inductive/coinductive semantic account consistent with this intent, and prove the relevant loop rule.

## Procedures and recursion

Give calls contracts and prove each from its body, with an environment lookup premise if needed. For nonrecursive or well-founded calls, ordinary induction over the environment/program can establish soundness. For recursion, use a valid induction/fixed-point principle; registering a function's own desired contract as an axiom would make the verification circular.

If recursion is encoded through a Lean function, expose one equation and pass the induction hypothesis as a local spec, e.g. `vcgen [function, ih]`. If recursion is part of an AST, the operational soundness theorem must justify the call rule itself.

## Retain the behavior you intend to constrain

A WP based only on a final result cannot distinguish two programs with the same denotation but different hidden steps. For instruction safety, costs, protocol order, or permissions at each step, retain a trace, a cumulative safety assertion, or syntax-directed step semantics. See [semantic constraints](semantic-constraints.md).
