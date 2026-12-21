
using ConstraintExplorer
import MathOptInterface as MOI

using Aqua
using ExplicitImports
using JET
using Test
using TestItemRunner

@testset "Package tests: ConstraintExplorer" begin
    include("Aqua.jl")
    include("ExplicitImports.jl")
    include("JET.jl")
    include("TestItemRunner.jl")
end

@testset "Exploration lifecycle" begin
    CE = ConstraintExplorer
    o = CE.Optimizer()
    @test MOI.get(o, MOI.SolverVersion()) == "v$(pkgversion(CE))"
    a, b = MOI.add_variables(o, 2)
    @test_throws ArgumentError MOI.optimize!(o)
    MOI.add_constraint(o, a, DiscreteSet([1, 2]))
    MOI.add_constraint(o, b, DiscreteSet([7]))
    MOI.optimize!(o)
    @test Set(solutions(o)) == Set([(1, 7), (2, 7)])
    @test isempty(non_solutions(o))
    check!(o, [(7, 1), (2, 7)])
    @test solutions(o) == [(2, 7)]
    @test non_solutions(o) == [(7, 1)]
    @test_throws DimensionMismatch check!(o, [(2,)])
    MOI.set(o, CE.Search(), :partial)
    MOI.empty!(o)
    @test MOI.is_empty(o)
    @test MOI.get(o, CE.Search()) == :partial
    x = MOI.add_variable(o)
    MOI.add_constraint(o, x, DiscreteSet([3]))
    MOI.set(o, CE.MaxSamplings(), 4)
    MOI.optimize!(o)
    @test only(solutions(o)) == [3]
end
