
include("src/FermionMIPT.jl")


using Plots
using QuantumClifford
using CSV
using DataFrames
using LinearAlgebra
using Statistics
using LsqFit
using .FermionMIPT
using Random


include("scripts/data_analysis.jl")
include("scripts/plots.jl")
include("scripts/data.jl")

using Dates
using Base
# include("scripts/plots.jl")
# include("scripts/data.jl")
# include("scripts/")


# load or create
clifford_paritygates = FermionMIPT.create_or_load_two_qubit_parity_preserving_clifford_cache()
number_conserving_clifford_gates = FermionMIPT.create_or_load_two_qubit_number_conserving_clifford_cache()
clifford_matchgates = FermionMIPT.create_or_load_two_qubit_matchgate_clifford_cache()
ncons_clifford_matchgates = FermionMIPT.create_or_load_two_qubit_ncons_matchgate_clifford_cache()

# gate pools
parity_clifford_pool = FermionMIPT.ParityCliffordPool(clifford_paritygates)
number_conserving_pool = FermionMIPT.NumberConservingCliffordPool(number_conserving_clifford_gates)
matchgate_clifford_pool = FermionMIPT.MatchgateCliffordPool(clifford_matchgates)
ncons_matchgate_clifford_pool = FermionMIPT.NconsMatchgateCliffordPool(ncons_clifford_matchgates)


# for pool in [parity_clifford_pool, matchgate_clifford_pool, number_conserving_pool, ncons_matchgate_clifford_pool]
    # @show typeof(pool)
    # @show typeof(pool) <: FermionMIPT.AbstractGatePool
    # @show methods(FermionMIPT.ensemble_average)
# end

plot_dir = joinpath(
    @__DIR__,
    "results",
    "plots"
)

consolidated_plot_dir = joinpath(
    @__DIR__,
    "results",
    "consolidated_plots"
)

csv_dir = joinpath(
    @__DIR__,
    "results",
    "simulations"
)

for pool in [parity_clifford_pool, matchgate_clifford_pool]
    
    alphavals = []
    measurement_rates = 0.0:0.01:0.20

    # pool_type = string(pool)

    for mrate in measurement_rates               # varying rates of measurement

        p = Plots.plot(
            xlabel="Circuit depth (timesteps)",
            ylabel="Half-chain von Neumann entropy (bits)",
            title="Entanglement growth at $(mrate) measurement_rate"
        )

        for N in 3:5:58                     # N qubits in each half

            # simulation parameters
            nqubits = 2 * N
            ntraj = 10000
            max_steps = 10 * nqubits
            seed = 1234 # reproduces the same result for convenience

            # simulation call
            result = FermionMIPT.ensemble_average(
                pool,
                nqubits;
                ntraj=ntraj,
                max_steps=max_steps,
                seed=seed,
                window=10,
                measurement_rate=mrate
            )

            # store results for further processing
            global pool_type = string(result.pool_type) # need to put this before inner loop and avoid making a global scope

            plot_path = joinpath(
                plot_dir,
                "entropy_growth_in_$(pool_type)_with_$(nqubits)_qubits_at_$(mrate)_measurement_rate.png"
            )

            csv_path = joinpath(
                csv_dir,
                "entropy_growth_in_$(pool_type)_with_$(nqubits)_qubits_at_$(mrate)_measurement_rate.csv"
            )

            # if a plot is passed then modifies in place, hence avoid saving all
            # plots. But if no plot is passed, then make a new plot and save that
            # by passing the `plot_path` parameter
            # make_plot(result; savepath=plot_path)
            make_plot(result; p=p)
            save_data_csv(result, csv_path)

            # println("Saturation detected: ", result.saturated)
            # println("Depth reached: ", result.metadata.completed_steps)
        end

        display(p)
        savepath = joinpath(
            consolidated_plot_dir,
            "entropy_scaling_in_$(pool_type)_at_$(mrate)_measurement_rate.png" # shall throw error if pool_type is not global
        )
        save_plot(p, savepath)

        # entropy scaling data analysis
        data = process_measurement_rate(pool_type, mrate)
        fit = fit_entropy(data)
        push!(alphavals, fit.alpha)

        plot_entropy_scaling(data, mrate, fit, pool_type)
    end 

    p=plot(measurement_rates, alphavals;
        marker=:circle,
        linewidth=2,
        xlabel="Measurement rate",
        ylabel="Power law coefficient",
        title="Entanglement scaling in $(pool_type) Circuit"
    )
    dest = joinpath(
        @__DIR__, "results", "entanglement_dynamics_in_$(pool_type)_circuit.png"
    )
    save_plot(p, dest)

end