#
# Copyright © 2022-2024 University of Strasbourg. All Rights Reserved.
# Copyright © 2023-2024 QPerfect. All Rights Reserved.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#

function _pkgversion(mod)
    if VERSION < v"1.9"
        return Pkg.TOML.parsefile(joinpath(pkgdir(mod), "Project.toml"))["version"]
    end
    return pkgversion(mod)
end

# checks if a file is a valid qasm 2 file
function _check_file_qasm2(f::AbstractString)
    open(f, "r") do io
        while true

            line = readline(io)

            # if line starts with // or if the line has only spaces
            if startswith(line, "//") || isempty(line) || all(isspace, line)
                continue
            end

            if !startswith(line, "OPENQASM 2.0;")
                throw(ArgumentError("File is not a valid QASM 2.0 file"))
            end

            # if startswith(line, "OPENQASM 2.0;")
            break
        end
    end
end

function _setmpsdims!(pars, algorithm, bonddim, entdim, mpscutoff; force=false)
    if algorithm != "auto" && algorithm != "mps"
        return pars
    end

    if isnothing(bonddim)
        pars["bondDimension"] = DEFAULT_BONDDIM
    else
        if bonddim < MIN_BONDDIM || bonddim > MAX_BONDDIM
            throw(ArgumentError(("Bond dimension should be ∈[1,4096]")))
        end
        pars["bondDimension"] = bonddim
    end

    if isnothing(entdim)
        pars["entDimension"] = DEFAULT_ENTDIM
    else
        if entdim < MIN_ENTDIM
            if !force
                throw(ArgumentError("Entangling dimension should be ∈[4,64]"))
            else
                @warn "Running simulation with entdim=$(entdim). Results may be misleading."
            end
        elseif entdim > MAX_ENTDIM
            throw(ArgumentError("Entangling dimension should be ∈[4,64]"))
        end
        pars["entDimension"] = entdim
    end

    if !isnothing(mpscutoff)
        if mpscutoff < 0
            throw(ArgumentError("mpscutoff must be non-negative"))
        end
        pars["mpsCutoff"] = mpscutoff
    end

    return pars
end

const MPS_METHODS = (:vmpoa, :vmpob, :dmpo)
const MPO_TRAVERSALS = (:sequential, :bfs, :frontierpack)

# Optional execution options shared by `submit` and `optimize`; `nothing` lets
# the remote service decide.
function _setexecopts!(
    pars;
    mpsmethod=nothing,
    mpotraversal=nothing,
    streaming=nothing,
    remove_swaps=nothing,
    canonicaldecompose=nothing,
    fuse=nothing,
    reorderqubits=nothing,
    reorderqubits_seed=nothing,
)
    if !isnothing(mpsmethod)
        Symbol(mpsmethod) in MPS_METHODS ||
            throw(ArgumentError("Unknown MPS method: $mpsmethod. Valid: $(MPS_METHODS)"))
        pars["mpsMethod"] = Symbol(mpsmethod)
    end

    if !isnothing(mpotraversal)
        Symbol(mpotraversal) in MPO_TRAVERSALS || throw(
            ArgumentError("Unknown MPO traversal method: $mpotraversal. Valid: $(MPO_TRAVERSALS)"),
        )
        pars["mpoTraversal"] = Symbol(mpotraversal)
    end

    for (key, val) in (
        "streaming" => streaming,
        "removeSwaps" => remove_swaps,
        "canonicalDecompose" => canonicaldecompose,
        "fuse" => fuse,
        "reorderQubits" => reorderqubits,
        "reorderQubitsSeed" => reorderqubits_seed,
    )
        isnothing(val) || (pars[key] = val)
    end

    return pars
end

function _gettimelimit(conn::MimiqConnection)
    limits = fetch(conn.userlimits_channel)

    if haskey(limits, "enabledMaxTimeout") && limits["enabledMaxTimeout"]
        return limits["maxTimeout"]
    end

    return DEFAULT_TIME_LIMIT
end

_gettimelimit(_) = DEFAULT_TIME_LIMIT

iscircuitsjob(basenames) = CIRCUITS_MANIFEST in basenames

isoptimizationjob(basenames) = OPTIMIZE_MANIFEST in basenames

"""
    checkvalidinputs(ex, basenames)

Validate that the execution contains exactly one manifest
(`circuits.json` OR `optimize.json`) AND always `request.json`.
Throws an error if the inputs are invalid.
"""
function checkvalidinputs(ex, basenames::AbstractVector{<:AbstractString})
    has_req = REQUEST_MANIFEST in basenames
    has_circ = iscircuitsjob(basenames)
    has_opt = isoptimizationjob(basenames)

    if !has_req
        error("Execution $ex is invalid: missing required '$REQUEST_MANIFEST'")
    elseif !has_circ && !has_opt
        error(
            "Execution $ex is invalid: expected either '$CIRCUITS_MANIFEST' or '$OPTIMIZE_MANIFEST'",
        )
    elseif has_circ && has_opt
        error(
            "Execution $ex is invalid: both '$CIRCUITS_MANIFEST' and '$OPTIMIZE_MANIFEST' present (ambiguous)",
        )
    end

    return nothing
end

function loadinputs(basenames::AbstractVector{<:AbstractString}, tmpdir::AbstractString)
    joblist = Any[]

    if iscircuitsjob(basenames)
        parameters = JSON.parsefile(joinpath(tmpdir, CIRCUITS_MANIFEST))
        for circuit_info in parameters["circuits"]
            file = circuit_info["file"]
            file_path = joinpath(tmpdir, file)

            if endswith(file, EXTENSION_PROTO)
                push!(joblist, loadproto(file_path, Circuit))
            elseif endswith(file, EXTENSION_QASM) || endswith(file, EXTENSION_STIM)
                push!(joblist, file_path)
            else
                error("Unsupported circuit file type: $file")
            end
        end
        return joblist, parameters

    elseif isoptimizationjob(basenames)
        parameters = JSON.parsefile(joinpath(tmpdir, OPTIMIZE_MANIFEST))
        for experiment_info in parameters["experiments"]
            file = experiment_info["file"]
            file_path = joinpath(tmpdir, file)

            if endswith(file, EXTENSION_PROTO)
                push!(joblist, loadproto(file_path, OptimizationExperiment))
            else
                error("Unsupported experiment file type: $file")
            end
        end
        return joblist, parameters
    end
end
