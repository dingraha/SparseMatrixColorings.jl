module SparseMatrixColoringsJSONExt

using SparseMatrixColorings
using JSON: JSON
using StructUtils: StructUtils

# ── JSON-specific make methods ────────────────────────────────────────────────
#
# Specialize on JSON.JSONStyle so these methods win over the generic
# StructUtils.StructStyle versions in SparseMatrixColoringsStructUtilsExt.
# JSON.skip(source) returns the end position of the JSON object, satisfying
# JSON._parse's checkendpos requirement.

function StructUtils.make(
        style::JSON.JSONStyle,
        ::Type{SparseMatrixColorings.NaturalOrder},
        source,
    )
    return SparseMatrixColorings.NaturalOrder(), JSON.skip(source)
end

function StructUtils.make(
        style::JSON.JSONStyle,
        ::Type{SparseMatrixColorings.LargestFirst},
        source,
    )
    return SparseMatrixColorings.LargestFirst(), JSON.skip(source)
end

function StructUtils.make(
        style::JSON.JSONStyle,
        ::Type{<:SparseMatrixColorings.DynamicDegreeBasedOrder},
        source,
    )
    degtype = Symbol(source["degtype"][])
    direction = Symbol(source["direction"][])
    reproduce_colpack = source["reproduce_colpack"][]
    return SparseMatrixColorings.DynamicDegreeBasedOrder{degtype, direction, reproduce_colpack}(),
        JSON.skip(source)
end

function StructUtils.make(
        style::JSON.JSONStyle,
        ::Type{<:SparseMatrixColorings.GreedyColoringAlgorithm},
        source,
    )
    decompression = Symbol(source["decompression"][])
    orders_arr = StructUtils.make(
        style, Vector{SparseMatrixColorings.AbstractOrder}, source["orders"]
    )[1]
    postprocessing = source["postprocessing"][]
    return SparseMatrixColorings.GreedyColoringAlgorithm{decompression}(
        tuple(orders_arr...); postprocessing = postprocessing
    ), JSON.skip(source)
end

end # module SparseMatrixColoringsJSONExt
