
include("src/FermionMIPT.jl")

using BenchmarkTools
using Plots
using QuantumClifford
using CSV
using DataFrames
using LinearAlgebra
using Statistics
using LsqFit
using Base.Threads
using .FermionMIPT
using Random


include("scripts/data_analysis.jl")
include("scripts/plots.jl")
include("scripts/data.jl")

using Dates
using Base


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

# wrap around smaller functions for task distribution, benchmarking etc.

function run_nqubits(
    pool::FermionMIPT.AbstractGatePool,
    nqubits_array::AbstractVector{<:Integer},
    mrate::Float64,
    p::Plots.Plot
)
    pool_type = string(nameof(typeof(pool)))

    mkpath(plot_dir)
    mkpath(csv_dir)

    for N in nqubits_array
        # N is the number of qubits in each half.
        nqubits = 2 * N

        # Simulation parameters.
        ntraj = 10000
        max_steps = 10 * nqubits
        seed = 1234

        # Run simulation.
        result = FermionMIPT.ensemble_average(
            pool,
            nqubits;
            ntraj=ntraj,
            max_steps=max_steps,
            seed=seed,
            window=10,
            measurement_rate=mrate
        )

        # Output paths.
        plot_path = joinpath(
            plot_dir,
            "entropy_growth_in_$(pool_type)_with_$(nqubits)_qubits_at_$(mrate)_measurement_rate.png"
        )

        csv_path = joinpath(
            csv_dir,
            "entropy_growth_in_$(pool_type)_with_$(nqubits)_qubits_at_$(mrate)_measurement_rate.csv"
        )

        # Plot and save.
        make_plot(result; p=p)
        save_data_csv(result, csv_path)
    end

    return p
end


function run_mrate(
    pool::FermionMIPT.AbstractGatePool,
    mrate_array::AbstractVector{<:AbstractFloat},
    nqubits_array::AbstractVector{<:Integer};
    pl=nothing
)
    pool_type = string(nameof(typeof(pool)))

    alphavals = zeros(Float64, length(mrate_array))

    for (idx, mrate) in enumerate(mrate_array)

        # Create entropy-growth plot.
        p = Plots.plot(
            xlabel="Circuit depth (timesteps)",
            ylabel="Half-chain von Neumann entropy (bits)",
            title="Entanglement growth at $(mrate) measurement rate"
        )

        # Run simulations for all system sizes.
        run_nqubits(pool, nqubits_array, Float64(mrate), p)

        # Save consolidated entropy-growth plot.
        savepath = joinpath(
            consolidated_plot_dir,
            "entropy_scaling_in_$(pool_type)_at_$(mrate)_measurement_rate.png"
        )

        save_plot(p, savepath)

        # Entropy-scaling analysis.
        data = process_measurement_rate(pool_type, mrate)
        fit = fit_entropy(data)

        alphavals[idx] = fit.alpha

        # Update the measurement-rate scaling plot.
        plot_entropy_scaling(
            data,
            mrate,
            fit,
            pool_type;
            pl=pl
        )
    end

    return alphavals
end

# wrap around function to benchmark
function complete_run(
    pool_array::AbstractVector{<:FermionMIPT.AbstractGatePool},
    mrate_array::AbstractVector{<:AbstractFloat},
    nqubits_array::AbstractVector{<:Integer}
)
    @assert all(nqubits_array .> 0) (
        "nqubits_array must contain only positive integers, got: $nqubits_array"
    )

    @assert all(x -> 0.0 <= x <= 1.0, mrate_array) (
        "All measurement rates must be in [0, 1]"
    )

    mkpath(joinpath(@__DIR__, "results"))

    for pool in pool_array

        pool_type = string(nameof(typeof(pool)))

        # Plot for entropy scaling against measurement rate.
        scaling_plot = Plots.plot(
            xlabel="Number of Qubits",
            ylabel="Entanglement growth",
            title="Entanglement scaling in $(pool_type) circuit",
            marker=:circle,
            linewidth=2,
            legend=:topleft
        )

        # Sweep measurement rates.
        alphavals = run_mrate(
            pool,
            mrate_array,
            nqubits_array;
            pl=scaling_plot
        )

        # Save entropy-scaling plot.
        savepath = joinpath(
            @__DIR__,
            "results",
            "entropy_scaling_in_$(pool_type).png"
        )

        save_plot(scaling_plot, savepath)

        # Plot the fitted power-law coefficient against measurement rate.
        p = Plots.plot(
            mrate_array,
            alphavals;
            marker=:circle,
            linewidth=2,
            xlabel="Measurement rate",
            ylabel="Power law coefficient",
            title="Entanglement dynamics in $(pool_type) circuit"
        )

        dest = joinpath(
            @__DIR__,
            "results",
            "entanglement_dynamics_in_$(pool_type)_circuit.png"
        )

        save_plot(p, dest)
    end

    return nothing
end



pool_array = [parity_clifford_pool, matchgate_clifford_pool, number_conserving_pool, ncons_matchgate_clifford_pool]
# pool_array = [matchgate_clifford_pool]
mrate_array = 0.0:0.01:0.20
nqubits_array = 3:5:58


complete_run(pool_array, mrate_array, nqubits_array)



# @benchmark FermionMIPT.ensemble_average(
#     pool_array[1],
#     2 * nqubits_array[1];
#     ntraj=10,
#     max_steps=10 * 2 * nqubits_array[1],
#     seed=1234,
#     window=10,
#     measurement_rate=mrate_array[1]
# )
# @benchmark run_nqubits(nqubits_array, Plots.Plot())
# @benchmark run_mrate(mrate_array, nqubits_array; pl=Plots.Plot())
# @benchmark complete_run(pool_array, mrate_array, nqubits_array)

# for pool in [parity_clifford_pool]
    
#     alphavals = []
#     measurement_rates = 0.0:0.1:0.20

#     pool_type = string(pool)

#     for mrate in measurement_rates               # varying rates of measurement

#         p = Plots.plot(
#             xlabel="Circuit depth (timesteps)",
#             ylabel="Half-chain von Neumann entropy (bits)",
#             title="Entanglement growth at $(mrate) measurement_rate"
#         )
        
#         # increase for actual data accusition
#         for N in 3:5:8                     # N qubits in each half

#             # simulation parameters
#             nqubits = 2 * N
#             ntraj = 100
#             max_steps = 10 * nqubits
#             seed = 1234 # reproduces the same result for convenience

#             # simulation call
#             result = FermionMIPT.ensemble_average(
#                 pool,
#                 nqubits;
#                 ntraj=ntraj,
#                 max_steps=max_steps,
#                 seed=seed,
#                 window=10,
#                 measurement_rate=mrate
#             )

#             # store results for further processing
#             global pool_type = string(result.pool_type) # need to put this before inner loop and avoid making a global scope

#             plot_path = joinpath(
#                 plot_dir,
#                 "entropy_growth_in_$(pool_type)_with_$(nqubits)_qubits_at_$(mrate)_measurement_rate.png"
#             )

#             csv_path = joinpath(
#                 csv_dir,
#                 "entropy_growth_in_$(pool_type)_with_$(nqubits)_qubits_at_$(mrate)_measurement_rate.csv"
#             )

#             # if a plot is passed then modifies in place, hence avoid saving all
#             # plots. But if no plot is passed, then make a new plot and save that
#             # by passing the `plot_path` parameter
#             # make_plot(result; savepath=plot_path)
#             make_plot(result; p=p)
#             save_data_csv(result, csv_path)

#             # println("Saturation detected: ", result.saturated)
#             # println("Depth reached: ", result.metadata.completed_steps)
#         end

#         display(p)
#         savepath = joinpath(
#             consolidated_plot_dir,
#             "entropy_scaling_in_$(pool_type)_at_$(mrate)_measurement_rate.png" # shall throw error if pool_type is not global
#         )
#         save_plot(p, savepath)

#         # entropy scaling data analysis
#         data = process_measurement_rate(pool_type, mrate)
#         fit = fit_entropy(data)
#         push!(alphavals, fit.alpha)

#         plot_entropy_scaling(data, mrate, fit, pool_type)
#     end 

#     p=plot(measurement_rates, alphavals;
#         marker=:circle,
#         linewidth=2,
#         xlabel="Measurement rate",
#         ylabel="Power law coefficient",
#         title="Entanglement scaling in $(pool_type) Circuit"
#     )
#     dest = joinpath(
#         @__DIR__, "results", "entanglement_dynamics_in_$(pool_type)_circuit.png"
#     )
#     save_plot(p, dest)

# end