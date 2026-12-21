module Exploration
import ConstraintExplorer as CE
import MathOptInterface as MOI

function prepare(n)
    model = CE.Optimizer()
    vars = MOI.add_variables(model, n)
    for v in vars
        MOI.add_constraint(model, v, CE.DiscreteSet(1:n))
    end
    MOI.add_constraint(model, MOI.VectorOfVariables(vars), CE.MOIAllDifferent(Int[], n))
    return (; model, n, candidates = [ntuple(identity, n), ntuple(_ -> 1, n)])
end

function enumerate_all(ctx)
    MOI.optimize!(ctx.model)
    return CE.configurations(ctx.model)
end

function classify(ctx)
    CE.check!(ctx.model, ctx.candidates)
    return CE.configurations(ctx.model)
end

function make_case(params)
    n = Int(params["size"])
    mode = params["operation"]
    mode in ("enumerate", "classify") || error("Unknown operation")
    operation = mode == "enumerate" ? enumerate_all : classify
    function verify(ctx, result)
        good, bad = result
        if mode == "classify"
            return good == ctx.candidates[1:1] && bad == ctx.candidates[2:2]
        end
        return length(good) == factorial(n) && length(bad) == n^n - factorial(n) &&
            all(allunique, good) && !any(allunique, bad) && allunique(good) && allunique(bad)
    end
    return (; prepare = () -> prepare(n), operation, verify)
end
end
