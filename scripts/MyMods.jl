module MyMods


using QuantumClifford
using CSV
using DataFrames
using LinearAlgebra
using Statistics
using LsqFit
using Plots


include("plots.jl")
include("data.jl")
include("data_analysis.jl")


export make_plot
export save_plot

export save_data_csv

export load_simulation_data
export steady_state_average
export process_measurement_rate
export linear_fit
export fit_entropy
export plot_entropy_scaling

end