@testset "Code linting (JET.jl)" begin
    JET.test_package(ConstraintExplorer; target_modules = (ConstraintExplorer,))
end
