"""
    MOIInstantiation{T <: Number, V <: Vector{T}} <: MOI.AbstractVectorSet

DOCSTRING
"""
struct MOIInstantiation{T <: Number, V <: Vector{T}} <:
       MOI.AbstractVectorSet
    pair_vars::V
    dimension::Int

    function MOIInstantiation(pair_vars, dim = 0)
        return new{eltype(pair_vars), typeof(pair_vars)}(pair_vars, dim)
    end
end

function MOI.supports_constraint(::Optimizer,
        ::Type{VOV},
        ::Type{MOIInstantiation{T, V}},) where {
        T <: Number, V <: Vector{T},}
    return true
end

function MOI.add_constraint(
        optimizer::Optimizer, vars::MOI.VectorOfVariables, set::MOIInstantiation,)
    c = _predicate(:instantiation; pair_vars = set.pair_vars)
    cidx = constraint!(optimizer, c, map(x -> x.value, vars.variables))
    return CI{VOV, typeof(set)}(cidx)
end

function Base.copy(set::MOIInstantiation)
    return MOIInstantiation(copy(set.pair_vars), copy(set.dimension))
end

struct Instantiation{T <: Number, V <: Vector{T}} <: JuMP.AbstractVectorSet
    pair_vars::V

    function Instantiation(; pair_vars)
        return new{eltype(pair_vars), typeof(pair_vars)}(pair_vars)
    end
end

function JuMP.moi_set(set::Instantiation, dim::Int)
    return MOIInstantiation(set.pair_vars, dim)
end
