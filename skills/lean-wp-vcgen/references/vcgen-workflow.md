# Using and debugging vcgen

Use this reference for practical invocation patterns, grind integration, local specs, and residual goals. `examples/Workflow.lean` checks the common invocations; framing has its own examples.

## Minimal setup

```lean
import Std.WP
import Std.Tactic.Do
open Std.WP Lean.Order
```

The examples suppress the nightly's repeated experimental notice with `set_option mvcgen.warning false`; this legacy-named option controls the notice for `vcgen` too. It does not change semantics or solver behavior.

## Syntax by purpose

Start with a short invocation and add only the controls needed for the proof. Bracketed rules select contracts or expose definitions; `with` supplies the grind step. Configuration uses `(field := value)` or supported +/- notation.

| Invocation | Use |
|---|---|
| `vcgen` | Generate VCs and inspect leftovers |
| `vcgen [program]` | Expose a definition's equations |
| `vcgen [my_spec]` | Prefer a named contract |
| `vcgen [program, ih]` | Unfold a recursive definition and use its induction hypothesis |
| `vcgen [*]` | Include suitable local hypotheses in the explicit collection |
| `vcgen [-bad_spec, good_spec]` | Erase an unwanted rule and select an alternative |
| `vcgen [program] with finish` | Generate and solve using grind-mode finishing |
| `vcgen [program] with try finish` | Solve what finish can and retain remaining VCs |
| `vcgen [program] <;> omega` | Apply an ordinary Lean tactic to generated goals |
| `vcgen [program] until bump _` | Stop when a program application matches |
| `vcgen (errorOnMissingSpec := false)` | Retain an unknown program's WP as an obligation |

## What goes inside the brackets

Entries are first interpreted as specs when possible. Otherwise they go through the per-call simp/unfold machinery, and eligible equalities become program-rewrite specs. A proof term such as `show ... from h` is supported; a registered theorem name is not the only possible entry.

Global `@[spec]` theorems are available without naming them. Ambient local spec hypotheses can also be discovered; explicitly naming a local theorem gives it the call-site priority. Approximate priority order on the validated nightly is:

```text
named call-site spec > star-collected spec > bracketed unfolding
  > ordinary registered/ambient specs
```

More precisely, the call-site bands are above `high`, while arbitrary larger numeric priorities can override them. Avoid assuming the first bracketed item is always selected. Use the trace to confirm which candidate landed.

The solver tries candidates until a backward rule applies, including discharging required instance arguments. It does not normally return to spec selection when a later arithmetic VC is hard. A theorem whose result contract is weak can therefore block a more useful theorem unless you select/erase rules deliberately.

Program equalities belong naturally in the bracket list. Arithmetic, data-structure, or invariant lemmas used to solve ordinary VCs usually belong in `finish [lemmas]`, `grind [lemmas]`, or a subsequent `simp`/`omega` step. The bracket list is not a request to run unrestricted global simp throughout the proof.

## The with clause is a grind-mode step

The frontend runs `vcgen` inside the symbolic/grind machinery. With a `with` clause, it applies the supplied grind step to the resulting goals while retaining the shared internalized context. Facts already introduced along a branch are available in grind's equality graph and other solver state.

```lean
vcgen [program] with finish
vcgen [program] with finish [useful_lemma]
vcgen [program] with try finish
```

`finish` attempts to close goals; `try finish` permits leftovers. Other supported grind-mode steps such as `intro` can be used where meaningful. The tactic also has a grind-mode form for `sym => ...` blocks; that form does not itself carry a nested tactic-level `with` clause.

The `with` slot takes one step. Group a sequence explicitly, for example `with ((try intro); finish)`. The inner parentheses keep `try` scoped to `intro`, so `finish` still runs if there is nothing to introduce. Inside a symbolic block use `sym => vcgen [program] <;> finish`. Both forms are checked in `Workflow.lean`.

An ordinary tactic is different:

```lean
vcgen [program]
all_goals simp_all
```

or `vcgen [program] <;> omega`. Do not write `with omega` or `with simp_all` assuming the slot accepts any Lean tactic. The parser's fallback exists to produce a helpful error; the frontend explicitly requires a grind-mode step.

Without `with`, the frontend defaults to disabling internalization for this run, since no downstream grind step will consume that state. Running `grind` afterwards reconstructs its own solver context from the returned goals. Both routes can prove the same theorem, but their performance and presentation can differ.

## until and frames

`until bump _` matches the elaborated program head/arguments, where `_` matches an argument. It leaves the WP at that call so a separate proof step or another `vcgen` invocation can continue. A nonmatching pattern does not stop generation; it is not an instruction to ignore later missing specs.

`frames` patterns attach resources to calls; named argument patterns bind values available to the frame expression. Repeated calls can consume repeated alternatives. The frame operator is chosen by the applicable registered frameproc, or defaults to meet. See [framing](framing.md) for proof obligations and automatic procedures.

## Hypothesis simplification and configuration

`simplifying_assumptions` uses the symbolic simplification machinery for introduced hypotheses. On this nightly use `vcgen ... simplifying_assumptions [lemma₁, lemma₂] with finish`, or omit the theorem list for the default simplifier. The optional identifier in the grammar is a simplifier variant name, not a config record; named variants currently raise an unsupported-variant error. The extra theorem list accepts identifiers, resolved locally before globally. This clause is separate from selecting an operation's WP contract.

Useful controls include `stepLimit`, `errorOnMissingSpec`, and `jp` for join-point handling. Only change one after identifying why generation stops or duplicates work. The frontend accepts a shared configuration type but warns about fields it does not implement; acceptance by the parser is not evidence a switch changes behavior. In particular, do not rely on `elimLets` to remove bindings in this baseline.

## Debug from the first unexplained VC

1. Run plain `vcgen` and inspect the residual target and context, or use `trace_state`. An accessible program binder should be referenced directly; otherwise use `case`/`rename_i` or fix the reusable spec with `binderNameHint`.
2. For wrong/missing specs, enable `set_option trace.Elab.Tactic.Do.vcgen true` locally. It reports program applications, selected rules, frame activity, stopping patterns, and binder renaming. Use `trace.Meta.synthInstance` only when instance resolution is the problem.
3. If Q or an invariant remains a metavariable, inspect the theorem telescope and whether a logical parameter appears only in the spec precondition. Supply the invariant/parameter explicitly or improve inference through the contract/frameproc.
4. If a fact disappears after a call, compare the concrete postcondition with the target. Generalization cannot restore omitted information. Strengthen the contract, use a precise continuation form, or prove a frame.
5. If a nested WP is stranded inside an ordinary proposition, expose it through supported lattice connectives or split the proposition and resume `vcgen`.
6. If a custom assertion's function carrier causes an error, check state peeling and reducibility. A proof-dependent Pi carrier is not supported by the validated peeling rule.
7. If `finish` fails, distinguish a false VC, missing domain lemma, missing preservation proof, and a spec-selection problem. Increasing heartbeat or unfolding everything is not a diagnosis.

Compile the final proof with no admitted goals. For semantic rejection, prove a negated WP or a contradiction separately; `fail_if_success` checks a chosen automation route, not unprovability.
