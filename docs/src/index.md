# Exploring assignments

Two people choose different shifts. Ana can work shift 1 or 2. Ben can
work shift 2 or 3. Which assignments can the team use?

## Check candidates first

Each configuration follows variable creation order. Here the first value
belongs to Ana and the second to Ben.

```@example shifts
using JuMP
import ConstraintExplorer as CE
model = Model(CE.Optimizer)
@variable(model, 1 <= ana <= 2, Int)
@variable(model, 2 <= ben <= 3, Int)
@constraint(model, [ana, ben] in CE.AllDifferent())
CE.check!(model, [(1, 2), (2, 2), (3, 1)])
accepted, rejected = CE.configurations(model)
@assert accepted == [(1, 2)]
@assert Set(rejected) == Set([(2, 2), (3, 1)])
saved = copy(accepted)
CE.configurations(model)
```

The pair `(2, 2)` assigns both people the same shift. The pair `(3, 1)`
uses distinct shifts but violates both domains. A pair with a missing
value raises `DimensionMismatch`.

## Enumerate the domain product

```@example shifts
set_optimizer_attribute(model, CE.Search(), :complete)
optimize!(model)
@assert Set(CE.solutions(model)) == Set([(1, 2), (1, 3), (2, 3)])
@assert CE.non_solutions(model) == [(2, 2)]
@assert saved == [(1, 2)]
sort(CE.solutions(model))
```

The complete search visits four pairs. It never generates `(3, 1)`
because it only visits values in the domains.

## Choose a search mode

| Mode | When to use it |
|---|---|
| `:complete` | Every assignment matters and the finite discrete domain product fits in memory. |
| `:partial` | Sampling a bounded space is sufficient. Set the sampling budget with `CE.MaxSamplings()`. |
| `:flexible` | Let the optimizer choose using the domain types and the complete search limit. |

Finding no solution in a partial search leaves feasibility open. Use
`check!` when you already have a list of candidates.

## Result ownership and cost

Each call replaces the current classification. The accessors expose the
stored collections. Copy a collection before modifying it. Use a deep
copy if you also need independent copies of mutable entries. Give each
concurrent search its own model.

Complete search stores accepted and rejected configurations. With ten
variables and four choices each, that means 1,048,576 configurations.
Classify small batches to limit memory, processing each result before
the next call. The [PerfChecker](https://perfchecker.mirageinteractive.fr/)
scenarios in `perf/scenarios.toml` measure both modes separately.

## Keep results across calls

Both `check!` and `optimize!` create fresh result storage automatically.
A reference to a previous collection keeps it alive. Release those references
when processing batches to keep memory bounded.

Complete searches and `check!` store tuples in vectors, preserving duplicates.
Partial searches store vectors in sets, so repeated samples appear only once
and their order is unspecified. Never edit a vector inside a set because its
contents determine its hash. Copy the vector first.

```@example samples
using JuMP
import ConstraintExplorer as CE
single = Model(CE.Optimizer)
@variable(single, 2 <= x <= 2, Int)
set_optimizer_attribute(single, CE.Search(), :partial)
set_optimizer_attribute(single, CE.MaxSamplings(), 4)
optimize!(single)
samples = CE.solutions(single)
@assert samples == Set([[2]])
editable = copy(only(samples))
editable[1] = 3
CE.check!(single, [(2,), (2,)])
@assert CE.solutions(single) == [(2,), (2,)]
@assert [2] in samples
CE.solutions(single)
```

In partial mode, `CE.NumberOfSolutions()` limits the accepted and rejected
collections separately. `CE.MaxSamplings()` limits the number of draws.
