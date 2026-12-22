using ConstraintExplorer, Documenter

makedocs(;
    root = @__DIR__,
    modules = [ConstraintExplorer],
    sitename = "ConstraintExplorer.jl",
    remotes = nothing,
    checkdocs = :exports,
    format = Documenter.HTML(prettyurls = false, edit_link = nothing, repolink = nothing),
    pages = ["Exploring assignments" => "index.md", "API" => "reference.md"],
)
