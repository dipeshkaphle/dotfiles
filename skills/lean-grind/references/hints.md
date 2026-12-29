# Hint design

- [Supplying facts](#supplying-facts)
- [Pattern selectors](#pattern-selectors)
- [Custom patterns and constraints](#custom-patterns-and-constraints)
- [Functions and normalization](#functions-and-normalization)
- [Library integration](#library-integration)
- [IndexMap lessons](#indexmap-lessons)

## Supplying facts

| Form | Effect |
| --- | --- |
| `have h := lemma args` or `grind [lemma args]` | Supply an instance. Any remaining universal quantifiers still require instantiation. |
| `grind [lemma]` | Infer a pattern for a named theorem parameter; existing registrations remain separate. |
| `grind [= lemma]`, `grind [→ lemma]` | Select patterns explicitly for this call. |
| `grind [-lemma]` | Remove a registered E-matching theorem; a function name removes its equation group. Normalization rules remain. |
| `attribute [local grind =] lemma` | Register within the current scope. |
| `local grind_pattern lemma => ...` | Register a custom local trigger. |
| `@[grind ...]` / `grind_pattern ...` | Make a registration available to downstream proofs. |

Prefer a particular API fact over exposing a large implementation. If a theorem is too general to match well, prove a wrapper with the needed parameters and conclusion.

## Pattern selectors

E-matching uses applications in the E-graph, modulo known equalities. Selectors choose **triggers**, not rewrite directions. These are all nine ordinary selectors in the audited version:

| Selector | Selection order |
| --- | --- |
| `=` | Normalized left side of the equality conclusion. |
| `=_` | Right side. |
| `_=_` | Independent selections from each side; either can trigger, unlike a multipattern. |
| `→` | Propositional hypotheses, left to right. |
| `←` | Conclusion. |
| `.` | Conclusion, then hypotheses left to right. |
| `⇒` | Hypotheses left to right, then conclusion. |
| `⇐` | Conclusion, then hypotheses right to left. |
| `←=` | Corresponding disequality for an `Eq` conclusion. |

ASCII alternatives: `->`, `<-`, `=>`, `<=`, `<-=`. The selector `·` also means `.`.

The first three selectors accept `Eq`, `Iff`, and `HEq`; a forbidden outer head can cause selection of admissible subpatterns. Selection stops once it covers the needed parameters; types and instance synthesis can supply some. Consequently, a forward rule may select an earlier bound instead of the intended domain predicate.

Bare `@[grind]` tries alternative selectors, not always `.`. Bare attributes and tactic parameters use different trial orders. `grind [lemma]` does not mean reuse its registered custom patterns.

### Inspect and control selection

| Control | Use |
| --- | --- |
| `@[grind? =]` or another selector | Display selected patterns. Bare theorem inference may instead suggest annotations. Numbered variables denote theorem arguments. |
| `@[grind!]`, `@[grind!?]` | Minimal selection, or minimal selection plus diagnostics. Smaller patterns may match more broadly; measure their effect. |
| `grind [! ← lemma]` | Minimal selection for a parameter. `!` is rejected as redundant for equality-side selectors and definitions. |
| `gen` modifier | Generalize dependent conclusion arguments using equality/HEq hypotheses, retaining the matched term and equality proof to avoid unwanted casts. Forms: `= gen`, `=_ gen`, `_=_ gen`, `← gen`, `. gen`, bare `gen`. Separate from numeric generation budgets/filters. |
| `attribute [grind symbol high] f` | Influence automatic selection using `high`, `low`, or a number; `0` excludes the head. Higher priorities are tried first, subject to parameter coverage. Set before registration. |
| `grind [symbol high f, → lemma]` | Set priority for subsequently processed parameters in this call. Prefer a custom pattern for a single theorem. |

Natural-number offset patterns such as `f (n + 1)` receive normalization and arithmetic matching; this does not extend to arbitrary arithmetic equivalence of triggers.

### Missing triggers

For `gf : ∀ x, g (f x) = x`, `=` normally requires `g (f x)`. Facts containing only `f b` and `f c` need not trigger it. Supply the instances:

```lean
have hb := gf b
have hc := gf c
grind
```

Or register `grind_pattern gf => f x` for repeated use. See [complete examples](examples.lean).

## Custom patterns and constraints

Comma-separated terms form one **multipattern**: all must match with compatible arguments. Separate commands register alternatives.

```lean
grind_pattern monoFn_mono => monoFn x, monoFn y where
  guard x ≤ y
  x =/= y
```

For `monoFn_mono (x y : Nat) : x ≤ y → monoFn x ≤ monoFn y`, both applications must match; the bound must be known before activation, and definitionally identical arguments are excluded. Matching premise terms alone does not establish their truth.

All 13 constraint forms are below; multiple constraints are conjunctive.

| Constraint | Meaning |
| --- | --- |
| `guard p` | Wait until normalized `p` is known true before activating the instance as a fact. |
| `check p` | Also make `p` a case-split candidate; search may refute the negative branch. |
| `x =/= term` | Reject a definitional match, including patterns with holes such as `some _`. Not a mathematical disequality premise. |
| `x =?= term` | Require a definitional match; propositional equalities do not replace this check. |
| `size x < n` | Bound syntax traversal, skipping implicit/proof application arguments and lambda/let type annotations. See boundaries below. |
| `depth x < n` | Bound cached approximate expression depth. |
| `gen < n` | Require maximum matched-term generation below `n`; the new instance gets that generation plus one. |
| `max_insts < n` | Compare the theorem's recorded whole-proof instance count plus one with `n`; distinct from per-branch `instances`. |
| `is_ground x` | No expression free variables or metavariables; fixed local constants fail. |
| `is_value x` | Recognized literals, constructor values with value fields, lambdas, and negations/divisions of values. Syntactic classification, not arbitrary evaluation. |
| `is_strict_value x` | Value classification excluding lambdas recursively. |
| `not_value x` | Negation of `is_value`; locals usually qualify, lambdas do not. |
| `not_strict_value x` | Negation of `is_strict_value`; lambdas can qualify. |

Lambdas may capture locals and still be values. Thus value-ness does not imply `is_ground`, which is stricter than E-matching's use of “ground.”

**Audited boundaries:** `size x < 1` accepts a one-node local variable; `< 0` rejects it (a node-visit budget despite the notation). A local has depth `0`. `gen < 1` accepts input-generation-0 matches and produces generation-1 instances. `max_insts < 1` blocks the first instance; `< 2` permits one. Check [maintenance tests](validation.lean) when changing versions.

Guards are not cost-free prefilters: matching, proof construction, internalization, and storage may precede activation; delayed work can consume instance resources. `check` adds a split candidate rather than immediately invoking a complete prover. Avoid broad pairwise/transitivity rules; constrain rules according to intended applications, not unexplained limits.

### Scope and libraries

- `local grind_pattern ...` limits scope; `scoped grind_pattern ...` can be activated with `open scoped Namespace`.
- `grind_pattern [attributeName] lemma => ...` registers into an existing named extension; `grind [attributeName]` activates it. Define custom extensions with `register_grind_attr attributeName` in an imported setup module.
- Preserve a suggested `grind only [usr lemma]`: `usr` selects custom patterns from the default grind extension. It is unsupported in ordinary `grind [usr lemma]`.

Standard-library designs: `Array.countP_le_size` pairs count and size terms; `List.Perm.map` pairs permutation with an existing map application, with alternatives for either side; `List.map_subset` excludes certain mapped shapes to limit growth.

## Functions and normalization

### Defining equations

```lean
@[grind] def fibSpec : Nat → Nat → Nat → Nat
  | 0, a, _ => a
  | n + 1, a, b => fibSpec n b (a + b)

example (n a b r : Nat) (h : fibSpec n b (a + b) = r) :
    fibSpec (n + 1) a b = r := by
  grind
```

Lean generates the equations; the attribute registers normalized left-side triggers. This supplies unfolding steps, not monotonicity, specifications, or induction proofs. Equation names/shapes depend on the compiler; a conditional may remain inside one equation.

| Form | Effect |
| --- | --- |
| `@[grind] def f ...`, `@[grind =] def f ...` | Register generated equations. |
| `attribute [local grind] f` | Same, locally. |
| `grind [f]` | Add equations for this call. |
| `@[grind?] def f ...` | Register and display equation triggers. |
| `grind only [f]` or `[= f.eq_2]` | Select the group or an actual individual equation; let `grind?` suggest this after success. |

Bare `grind only` does not retain a function's global E-matching annotation. Whole-function registration does not support right-side selectors such as `=_`.

Use annotations for small wrappers, recursive specification steps, and `Prop`-valued predicates. A predicate's defining equality exposes its logical body for propagation/instantiation. `@[simp]` is an independent registration. [Examples](examples.lean) include `digitSum`, `fibSpec`, and quantified `SameCounts`.

**Growth:** recursive equations can create further calls and conditionals; terminating functions can still cause expensive symbolic search. Nonrecursive helper chains can also branch, including from irrelevant hypotheses. Restrict scope, supply one equation, or prove an API lemma when expansion is excessive. See [profiling](troubleshooting.md#performance-and-limits).

### Preprocessing and visibility

- Defining-equation registration is demand-driven E-matching; `[grind unfold]` unfolds during preprocessing. Reducible definitions can unfold automatically. Changing a recursive `def` to `abbrev` can erase useful function-headed patterns.
- Under the audited module system, `@[grind]` may work locally while hidden equations remain unavailable to importers. Use `@[expose, grind] public def ...` when body exposure is intended; otherwise export specification lemmas. `public` alone need not export all equations.
- `zeta` reduces let expressions; `zetaDelta` expands local let definitions. Both default to enabled. Preserving a large binding may reduce duplication but hide needed equations.
- `[grind norm]` changes preprocessing; the full `simp` database is not used. Overlapping normalization can erase trigger terms or simplify an instantiated equation to `True` before congruence closure gets a needed connection. Inspect `trace.grind.simp` and equivalence classes.

## Library integration

These mechanisms are distinct from pattern selectors:

| Registration | Role |
| --- | --- |
| `[grind norm]`, `norm ↓`, `norm ↑`, optionally `←` | Normalization before/after subexpressions, optionally reversed. |
| `[grind unfold]` | Preprocessing unfolding. |
| `[grind cases]`, `[grind cases eager]` | Inductive-predicate case analysis; eager splitting happens during preprocessing and may multiply work. |
| `[grind intro]` | Register predicate constructors as instantiation rules. |
| `[grind inj]` | Theorem concluding `Function.Injective f`, with a suitable constant in `f`. |
| `[grind ext]` | Extensionality, typically activated by disequality. |
| `[grind funCC]` | Track relevant partial applications for function-valued congruence closure. |
| `[grind hom]` | Translate using unconditional equations/equivalences outside the E-graph. |
| `[grind hom_pred]` | Eagerly supply associated facts at matching heads. |
| Algebraic/order/AC typeclasses | Expose lawful operations to solvers through `Lean.Grind` interfaces and relevant `Std.Associative`/`Std.Commutative` instances. |

`ext`, `norm`, `unfold`, `hom`, and `hom_pred` are attribute registrations, not direct tactic parameters; `cases`, `intro`, `inj`, `funCC`, and `symbol` support parameters. Ordinary `simp`/`ext` registrations are separate databases.

## IndexMap lessons

Optional example: [Using grind for Ordered Maps, Lean 4.34.0-rc2](https://lean-lang.org/doc/tutorials/4.34.0-rc2/grind-index-map/). Apply these ideas without revisiting the page:

- Keep representation lemmas private/local; export annotated API theorems.
- Bridge optional and proof-carrying lookup forms when invariants use different syntax.
- Trigger bounds on the lookup needing them, rather than an entire inequality or broad membership premise.
- Supply lawful instances needed by collection APIs.
- Use `:= by grind` for suitable proof fields/auto-parameters; a local `get_elem_tactic_extensible` macro can discharge indexing bounds.
- Read models with equivalence classes to identify missing invariant consequences.

The [portable example](examples.lean) demonstrates proof fields and indexing. The tutorial's `+locals` registers current-file equations.
