mutable struct Optimizer <: MOI.AbstractOptimizer
    explorer::Explorer
    settings::ExploreSettings

    c_max::Int
    d_max::Int

    int_vars::Set{Int}
    compare_vars::Set{Int}
end

function Optimizer(;
        concepts = Tuple{Function,Vector{Int}}[],
        domains = Vector{AbstractDomain}(),
        objective = nothing,
        settings = isempty(domains) ? ExploreSettings(10^6, 1000, :flexible, 1000) : ExploreSettings(domains),
)
    explorer = Explorer(concepts, domains, objective; settings = deepcopy(settings))
    return Optimizer(explorer, deepcopy(settings), length(concepts), length(domains), Set{Int}(), Set(eachindex(domains)))
end

MOI.get(::Optimizer, ::MOI.SolverName) = "Constraint Explorer"
MOI.get(::Optimizer, ::MOI.ObjectiveSense) = MOI.FEASIBILITY_SENSE
MOI.get(model::Optimizer, ::MOI.NumberOfVariables) = model.d_max
MOI.get(model::Optimizer, ::MOI.ListOfVariableIndices) = VI.(1:model.d_max)
Base.show(io::IO, model::Optimizer) = print(io, "ConstraintExplorer.Optimizer(", model.d_max, " variables, ", length(model.explorer.concepts), " predicates)")

function MOI.empty!(model::Optimizer)
    model.explorer = Explorer()
    model.c_max = 0
    model.d_max = 0
    empty!(model.int_vars)
    empty!(model.compare_vars)
    return nothing
end

MOI.is_empty(model::Optimizer) = model.c_max == 0 && model.d_max == 0

struct CompleteSearchLimit <: MOI.AbstractOptimizerAttribute end

function MOI.set(model::Optimizer, ::CompleteSearchLimit, n::Integer)
    settings = ExploreSettings(
        n,
        model.settings.max_samplings,
        model.settings.search,
        model.settings.solutions_limit,
    )
    model.settings = settings
    return nothing
end

function MOI.get(model::Optimizer, ::CompleteSearchLimit)
    return model.settings.complete_search_limit
end

struct MaxSamplings <: MOI.AbstractOptimizerAttribute end

function MOI.set(model::Optimizer, ::MaxSamplings, n::Integer)
    settings = ExploreSettings(
        model.settings.complete_search_limit,
        n,
        model.settings.search,
        model.settings.solutions_limit,
    )
    model.settings = settings
    return nothing
end

function MOI.get(model::Optimizer, ::MaxSamplings)
    return model.settings.max_samplings
end

struct Search <: MOI.AbstractOptimizerAttribute end

function MOI.set(model::Optimizer, ::Search, s::Symbol)
    settings = ExploreSettings(
        model.settings.complete_search_limit,
        model.settings.max_samplings,
        s,
        model.settings.solutions_limit,
    )
    model.settings = settings
    return nothing
end

function MOI.get(model::Optimizer, ::Search)
    return model.settings.search
end

struct NumberOfSolutions <: MOI.AbstractOptimizerAttribute end

function MOI.set(model::Optimizer, ::NumberOfSolutions, n::Integer)
    settings = ExploreSettings(
        model.settings.complete_search_limit,
        model.settings.max_samplings,
        model.settings.search,
        n,
    )
    model.settings = settings
    return nothing
end

function MOI.get(model::Optimizer, ::NumberOfSolutions)
    return model.settings.solutions_limit
end

MOI.supports(::Optimizer, ::Union{Search, MaxSamplings, CompleteSearchLimit, NumberOfSolutions}) = true

MOI.supports_incremental_interface(::Optimizer) = true

function MOI.copy_to(dest::Optimizer, src::MOI.ModelLike)
    return MOI.Utilities.default_copy_to(dest, src)
end

# JuMP copies variables after constructing the optimizer. Select the storage
# layout only once the domain count and the requested search mode are known.
function _prepare!(model::Optimizer; checking=false)
    e = model.explorer
    domains = [e.domains[i] for i in 1:model.d_max]
    settings = deepcopy(model.settings)
    mode = settings.search
    mode in (:flexible, :partial, :complete) || throw(ArgumentError("Unknown exploration mode"))
    count = 1
    for (i, d) in enumerate(domains)
        i in model.compare_vars || throw(ArgumentError("Variable $i has no domain"))
        if d isa ContinuousDomain && !all(isbounded, get_domain(d))
            throw(ArgumentError("Variable $i needs finite bounds"))
        end
        if d isa DiscreteDomain
            count = Int(min(widemul(count, length(d)), typemax(Int)))
        else
            mode === :complete && !checking && throw(ArgumentError("Complete search requires discrete domains"))
            mode = :partial
        end
    end
    settings.search = checking ? :complete : mode === :flexible ?
        (count <= settings.complete_search_limit ? :complete : :partial) : mode
    state = explorer_state(domains, Val(settings.search))
    model.explorer = Explorer(e.concepts, e.domains, e.objective, settings, state)
    return model.explorer
end

function MOI.optimize!(model::Optimizer)
    explorer = _prepare!(model)
    any(isempty, values(explorer.domains)) || explore!(explorer)
    return nothing
end


function MOI.get(::Optimizer, ::MOI.SolverVersion)
    return "v" * string(Base.pkgversion(ConstraintExplorer))
end

_optimizer(model::Optimizer) = model
function _optimizer(model::JuMP.GenericModel)
    backend = JuMP.backend(model)
    if backend isa MOIU.CachingOptimizer && MOIU.state(backend) == MOIU.EMPTY_OPTIMIZER
        MOIU.attach_optimizer(backend)
    end
    return JuMP.unsafe_backend(model)::Optimizer
end

"""Return the feasible configurations from the last exploration or check."""
solutions(model) = _optimizer(model).explorer.state.solutions

"""Return the infeasible configurations from the last exploration or check."""
non_solutions(model) = _optimizer(model).explorer.state.non_solutions

"""Return the pair of feasible and infeasible configurations, in variable order."""
configurations(model) = solutions(model), non_solutions(model)

"""Classify supplied configurations using the current model, replacing earlier results."""
function check!(model, configurations)
    checker = _prepare!(_optimizer(model); checking=true)
    for x in configurations
        length(x) == length(checker.domains) || throw(DimensionMismatch("Wrong configuration length"))
        if all(i -> x[i] in checker.domains[i], eachindex(x))
            _check!(checker, (Tuple(x),))
        else
            push!(checker.state.non_solutions, Tuple(x))
        end
    end
    return nothing
end
