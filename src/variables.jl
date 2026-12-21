import ConstraintDomains: ContinuousDomain, SetDomain, get_domain

function variable!(model::Optimizer)
    model.d_max += 1
    v = model.d_max
    model.explorer.domains[v] = domain()
    return v
end

struct DiscreteSet{T <: Number} <: MOI.AbstractScalarSet
    values::Vector{T}
end
DiscreteSet(values) = DiscreteSet(collect(values))
DiscreteSet(v::T, values::T...) where {T <: Number} = DiscreteSet(T[v, values...])
Base.copy(set::DiscreteSet) = DiscreteSet(copy(set.values))

MOI.add_variable(model::Optimizer) = VI(variable!(model))
MOI.add_variables(model::Optimizer, n::Int) = [MOI.add_variable(model) for _ in 1:n]

# Keep half-lines unbounded until the opposite bound arrives. In particular,
# neither floatmin nor a machine-sized integer range represents a lower bound.
function _bounds(lo, hi)
    lo == -Inf && hi == Inf && return domain(Interval{Float64}(nothing, nothing))
    (lo > hi || lo == Inf || hi == -Inf) && return domain(1:0)
    return domain(Interval(lo == -Inf ? nothing : lo, hi == Inf ? nothing : hi))
end

_interval(d::ContinuousDomain) = only(get_domain(d))
_interval(d::RangeDomain) = Interval(extrema(get_domain(d))...)

function _restrict(d, incoming)
    isempty(d) && return d
    isempty(incoming) && return incoming
    if incoming isa SetDomain
        return domain(filter(x -> x in d, get_domain(incoming)))
    elseif d isa SetDomain
        return domain(filter(x -> x in incoming, get_domain(d)))
    end
    # ConstraintDomains requires matching interval element types.
    T = promote_type(eltype(d), eltype(incoming))
    a, b = _interval(d), _interval(incoming)
    return intersect_domains(domain(Interval{T}(first(a), last(a))),
        domain(Interval{T}(first(b), last(b))))
end

function _integers(d)
    isempty(d) && return domain(1:0)
    d isa RangeDomain && return d
    d isa SetDomain && return domain(Int[x for x in get_domain(d) if isinteger(x)])
    i = _interval(d)
    lo, hi = first(i), last(i)
    (isnothing(lo) || isnothing(hi)) && return d
    return domain(ceil(Int, lo):floor(Int, hi))
end

function update_domain!(model::Optimizer, vidx, d)
    # A previous empty intersection is infeasible, not an uninitialized variable.
    if vidx in model.compare_vars
        d = _restrict(model.explorer.domains[vidx], d)
    end
    model.explorer.domains[vidx] = vidx in model.int_vars ? _integers(d) : d
    push!(model.compare_vars, vidx)
    return nothing
end

_variable_domain(s::MOI.LessThan) = _bounds(-Inf, s.upper)
_variable_domain(s::MOI.GreaterThan) = _bounds(s.lower, Inf)
_variable_domain(s::MOI.Interval) = _bounds(s.lower, s.upper)
_variable_domain(s::MOI.EqualTo) = domain([s.value])
_variable_domain(s::DiscreteSet) = domain(s.values)

const VariableSet = Union{MOI.LessThan{<:Real}, MOI.GreaterThan{<:Real},
    MOI.Interval{<:Real}, MOI.EqualTo{<:Real}, DiscreteSet}

MOI.supports_constraint(::Optimizer, ::Type{VI}, ::Type{<:VariableSet}) = true
MOI.supports_constraint(::Optimizer, ::Type{VI}, ::Type{MOI.Integer}) = true

function MOI.add_constraint(model::Optimizer, v::VI, set::S) where {S <: VariableSet}
    update_domain!(model, v.value, _variable_domain(set))
    return CI{VI, S}(v.value)
end

function MOI.add_constraint(model::Optimizer, v::VI, ::MOI.Integer)
    if v.value in model.compare_vars
        domains = model.explorer.domains
        domains[v.value] = _integers(domains[v.value])
    end
    push!(model.int_vars, v.value)
    return CI{VI, MOI.Integer}(v.value)
end

@testitem "Variable domains respect bound order and integrality" begin
    using ConstraintDomains
    import MathOptInterface as MOI

    function constrained(sets...)
        optimizer = ConstraintExplorer.Optimizer()
        x = MOI.add_variable(optimizer)
        for set in sets
            @test MOI.supports_constraint(optimizer, typeof(x), typeof(set))
            ci = MOI.add_constraint(optimizer, x, set)
            @test ci == MOI.ConstraintIndex{typeof(x),typeof(set)}(x.value)
        end
        return optimizer.explorer.domains[x.value]
    end

    lo, hi, integer = MOI.GreaterThan(-4.8), MOI.LessThan(-1.2), MOI.Integer()
    for order in ((lo, hi, integer), (hi, lo, integer), (integer, lo, hi),
            (integer, hi, lo), (hi, integer, lo), (lo, integer, hi))
        d = constrained(order...)
        @test d isa RangeDomain
        @test get_domain(d) == -4:-2
    end
    @test -1e100 in constrained(hi)
    @test get_domain(constrained(MOI.LessThan(Inf), lo, hi, integer)) == -4:-2
    @test -2.5 in constrained(lo, hi)
    @test get_domain(constrained(MOI.GreaterThan(-4), hi, integer)) == -4:-2
    interval = MOI.Interval(-4.8, -1.2)
    @test get_domain(constrained(interval, integer)) == -4:-2
    @test get_domain(constrained(integer, interval)) == -4:-2
    @test isempty(constrained(MOI.Interval(3, 1), integer))
    @test isempty(constrained(lo, MOI.LessThan(-5), integer, MOI.EqualTo(-6)))
    @test isempty(constrained(MOI.EqualTo(1.5), integer))
    @test get_domain(constrained(integer, MOI.EqualTo(-2.0))) == Set([-2])
    points = DiscreteSet(-3.0, -2.5, 1.0)
    @test get_domain(constrained(points, integer, hi)) == Set([-3])
    @test get_domain(constrained(hi, points, integer)) == Set([-3])
    @test isempty(constrained(points, MOI.EqualTo(-4.0)))
end

@testitem "JuMP enumerates the negative integers inside fractional bounds" begin
    using JuMP
    model = Model(ConstraintExplorer.Optimizer)
    @variable(model, -4.8 <= x <= -1.2, Int)
    optimize!(model)
    accepted, rejected = configurations(model)
    @test sort(accepted) == [(-4,), (-3,), (-2,)]
    @test isempty(rejected)
end
