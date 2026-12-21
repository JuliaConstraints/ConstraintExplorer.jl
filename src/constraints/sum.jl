struct MOISum{F <: Function, T1 <: Number, T2 <: Number, V <: Vector{T1}} <:
       MOI.AbstractVectorSet
    op::F
    pair_vars::V
    val::T2
    dimension::Int

    function MOISum(op, pair_vars, val, dimension)
        return new{typeof(op), eltype(pair_vars), typeof(val), typeof(pair_vars)}(
            op, pair_vars, val, dimension,)
    end
end

function MOI.supports_constraint(::Optimizer,
        ::Type{VOV},
        ::Type{MOISum{F, T1, T2, V}},) where {F, T1, T2, V}
    return true
end

function MOI.add_constraint(
        optimizer::Optimizer, vars::MOI.VectorOfVariables, set::MOISum,)
    c = if isempty(set.pair_vars)
        _predicate(:sum; op = set.op, val = set.val)
    else
        _predicate(:sum; op = set.op, val = set.val, pair_vars = set.pair_vars)
    end
    cidx = constraint!(optimizer, c, map(x -> x.value, vars.variables))
    return CI{VOV, typeof(set)}(cidx)
end

function Base.copy(set::MOISum)
    return MOISum(set.op, copy(set.pair_vars), copy(set.val), copy(set.dimension))
end

struct Sum{F <: Function, T1 <: Number, T2 <: Number, V <: Vector{T1}} <:
       JuMP.AbstractVectorSet
    op::F
    pair_vars::V
    val::T2

    function Sum(op, pair_vars, val)
        return new{typeof(op), eltype(pair_vars), typeof(val), typeof(pair_vars)}(
            op, pair_vars, val,)
    end
end

function Sum(; op = ==, pair_vars = Vector{Number}(), val)
    return Sum(op, pair_vars, val)
end

function JuMP.moi_set(set::Sum, dim::Int)
    return MOISum(set.op, set.pair_vars, set.val, dim)
end
