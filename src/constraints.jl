# MOI stores variable indices as Int64 even on 32-bit Julia.
constraint!(model::Optimizer, f, vars) = push!(model.explorer, (f, convert(Vector{Int}, vars)))

# Resolve once when attaching a set. Capture concrete keyword types for repeated checks.
function _predicate(name::Symbol; parameters...)
    f = concept(USUAL_CONSTRAINTS[name])
    options = (; parameters...)
    return (x; kwargs...) -> f(x; kwargs..., options...)
end

struct MOIIntention{F <: Function} <: MOI.AbstractVectorSet
    f::F
    dimension::Int

    MOIIntention(f, dim = 0) = new{typeof(f)}(f, dim)
end

function MOI.supports_constraint(
        ::Optimizer, ::Type{VOV}, ::Type{MOIIntention{F}},) where {F <: Function}
    return true
end

function MOI.add_constraint(optimizer::Optimizer, vars::MOI.VectorOfVariables,
        set::MOIIntention{F},) where {F <: Function}
    cidx = constraint!(optimizer, set.f, map(x -> x.value, vars.variables))
    return CI{VOV, MOIIntention{F}}(cidx)
end

Base.copy(set::MOIIntention) = MOIIntention(deepcopy(set.f), copy(set.dimension))

struct Intention{F <: Function} <: JuMP.AbstractVectorSet
    f::F
end

JuMP.moi_set(set::Intention, dim::Int) = MOIIntention(set.f, dim)

@testitem "Constraint parameters and extension tables" begin
    import ConstraintExplorer as CE
    function accepts(set, x)
        model = CE.Optimizer()
        vars = CE.VOV(CE.VI.(eachindex(x)))
        moi_set = CE.JuMP.moi_set(set, length(x))
        idx = CE.MOI.add_constraint(model, vars, copy(moi_set))
        f, indices = model.explorer.concepts[idx.value]
        @test indices isa Vector{Int}
        @test indices == eachindex(x)
        return f(x)
    end

    @test accepts(NValues(val = 1, vals = [2]), [1, 2])
    @test !accepts(NValues(val = 2, vals = [2]), [1, 2])
    @test accepts(Sum(val = 4, pair_vars = [2, 1]), [1, 2])
    @test accepts(Count(op = >, val = 0, vals = [1]), [1, 2])
    @test accepts(Cumulative(val = 1), [1, 2])
    @test !accepts(NoOverlap(), [1, 1])
    @test accepts(Conflicts(pair_vars = Vector{Int}[]), [1, 2])
    @test !accepts(Supports(pair_vars = Vector{Int}[]), [1, 2])
    @test !accepts(Extension(pair_vars = ([1, 2], [2, 1])), [2, 1])
    @test accepts(Extension(pair_vars = ([[1, 2]], [[2, 1]])), [1, 2])
end
