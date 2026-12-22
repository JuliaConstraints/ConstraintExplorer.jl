# ConstraintExplorer

[![Build Status](https://github.com/JuliaConstraints/ConstraintExplorer.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/JuliaConstraints/ConstraintExplorer.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Coverage](https://codecov.io/gh/JuliaConstraints/ConstraintExplorer.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/JuliaConstraints/ConstraintExplorer.jl)
[![Aqua](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)

ConstraintExplorer classifies assignments of a JuMP model. Use complete
enumeration for small finite domains or supply the candidates you want to check.

```julia
using JuMP
import ConstraintExplorer as CE

model = Model(CE.Optimizer)
@variable(model, 1 <= slot[1:2] <= 2, Int)
@constraint(model, slot in CE.AllDifferent())
optimize!(model)
accepted, rejected = CE.configurations(model)
@assert Set(accepted) == Set([(1, 2), (2, 1)])
@assert Set(rejected) == Set([(1, 1), (2, 2)])

CE.check!(model, [(1, 1), (2, 1)])
@assert CE.solutions(model) == [(2, 1)]
```

Configurations follow variable creation order. Each call replaces the previous
results. Complete search stores both collections, so memory use grows with
the product of the domain sizes. A partial search can miss solutions.

See the [Julia Constraints guide](https://juliaconstraints.github.io/dev/solvers/40_constraint_explorer)
for the example and API. The [PerfChecker](https://perfchecker.mirageinteractive.fr/)
workloads in `perf/scenarios.toml` measure enumeration and candidate checks separately.
