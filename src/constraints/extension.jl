const ExtensionRows{T} = Union{Vector{Vector{T}}, NTuple{2, Vector{Vector{T}}}}

struct MOIExtension{
    T <: Number, V <: ExtensionRows{T},} <:
       MOI.AbstractVectorSet
    pair_vars::V
    dimension::Int

    function MOIExtension(pair_vars, dim = 0)
        ET = eltype(eltype(pair_vars isa Tuple ? first(pair_vars) : pair_vars))
        return new{ET, typeof(pair_vars)}(pair_vars, dim)
    end
end

function MOI.supports_constraint(::Optimizer,
        ::Type{VOV},
        ::Type{MOIExtension{T, V}},) where {
        T <: Number, V <: ExtensionRows{T},}
    return true
end

function MOI.add_constraint(
        optimizer::Optimizer, vars::MOI.VectorOfVariables, set::MOIExtension,)
    c = _predicate(:extension; pair_vars = set.pair_vars)
    cidx = constraint!(optimizer, c, map(x -> x.value, vars.variables))
    return CI{VOV, typeof(set)}(cidx)
end

function Base.copy(set::MOIExtension)
    return MOIExtension(deepcopy(set.pair_vars), copy(set.dimension))
end

struct Extension{T <: Number, V <: ExtensionRows{T}} <:
       JuMP.AbstractVectorSet
    pair_vars::V

    function Extension(pair_vars)
        ET = eltype(eltype(pair_vars isa Tuple ? first(pair_vars) : pair_vars))
        return new{ET, typeof(pair_vars)}(pair_vars)
    end
end

# A pair of rows denotes one supported row and one conflicting row.
Extension(rows::Tuple{Vector{T}, Vector{T}}) where {T <: Number} =
    Extension(([rows[1]], [rows[2]]))

Extension(; pair_vars) = Extension(pair_vars)

function JuMP.moi_set(set::Extension, dim::Int)
    return MOIExtension(set.pair_vars, dim)
end

"""
    MOISupports{T <: Number, V <: Vector{Vector{T}}} <: MOI.AbstractVectorSet

DOCSTRING
"""
struct MOISupports{T <: Number, V <: Vector{Vector{T}}} <: MOI.AbstractVectorSet
    pair_vars::V
    dimension::Int

    function MOISupports(pair_vars, dim = 0)
        ET = eltype(eltype(pair_vars))
        return new{ET, typeof(pair_vars)}(pair_vars, dim)
    end
end

function MOI.supports_constraint(::Optimizer,
        ::Type{VOV},
        ::Type{MOISupports{T, V}},) where {
        T <: Number, V <: Vector{Vector{T}},}
    return true
end

function MOI.add_constraint(
        optimizer::Optimizer, vars::MOI.VectorOfVariables, set::MOISupports,)
    c = _predicate(:supports; pair_vars = set.pair_vars)
    cidx = constraint!(optimizer, c, map(x -> x.value, vars.variables))
    return CI{VOV, typeof(set)}(cidx)
end

function Base.copy(set::MOISupports)
    return MOISupports(deepcopy(set.pair_vars), copy(set.dimension))
end

struct Supports{T <: Number, V <: Vector{Vector{T}}} <: JuMP.AbstractVectorSet
    pair_vars::V

    function Supports(; pair_vars)
        ET = eltype(eltype(pair_vars))
        return new{ET, typeof(pair_vars)}(pair_vars)
    end
end

function JuMP.moi_set(set::Supports, dim::Int)
    return MOISupports(set.pair_vars, dim)
end

struct MOIConflicts{T <: Number, V <: Vector{Vector{T}}} <:
       MOI.AbstractVectorSet
    pair_vars::V
    dimension::Int

    function MOIConflicts(pair_vars, dim = 0)
        ET = eltype(eltype(pair_vars))
        return new{ET, typeof(pair_vars)}(pair_vars, dim)
    end
end

function MOI.supports_constraint(::Optimizer,
        ::Type{VOV},
        ::Type{MOIConflicts{T, V}},) where {
        T <: Number, V <: Vector{Vector{T}},}
    return true
end

function MOI.add_constraint(
        optimizer::Optimizer, vars::MOI.VectorOfVariables, set::MOIConflicts,)
    c = _predicate(:conflicts; pair_vars = set.pair_vars)
    cidx = constraint!(optimizer, c, map(x -> x.value, vars.variables))
    return CI{VOV, typeof(set)}(cidx)
end

function Base.copy(set::MOIConflicts)
    return MOIConflicts(deepcopy(set.pair_vars), copy(set.dimension))
end

struct Conflicts{T <: Number, V <: Vector{Vector{T}}} <: JuMP.AbstractVectorSet
    pair_vars::V

    function Conflicts(; pair_vars)
        ET = eltype(eltype(pair_vars))
        return new{ET, typeof(pair_vars)}(pair_vars)
    end
end

function JuMP.moi_set(set::Conflicts, dim::Int)
    return MOIConflicts(set.pair_vars, dim)
end
