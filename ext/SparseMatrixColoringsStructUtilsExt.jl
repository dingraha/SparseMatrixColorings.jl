module SparseMatrixColoringsStructUtilsExt

using ADTypes: register_coloring_algorithm_type!
using SparseMatrixColorings
using SparseMatrixColorings: AbstractOrder
using StructUtils: StructUtils

function __init__()
    register_coloring_algorithm_type!(
        :GreedyColoringAlgorithm, SparseMatrixColorings.GreedyColoringAlgorithm
    )
    return nothing
end

# ── AbstractOrder type discriminator ─────────────────────────────────────────
#
# @choosetype generates StructUtils.make overloads that read the "type"
# discriminator key from the source and dispatch to the correct concrete type.
# RandomOrder and PerfectEliminationOrder are omitted: RandomOrder holds an
# AbstractRNG (not serializable to JSON) and PerfectEliminationOrder requires
# the CliqueTrees extension.

StructUtils.@choosetype SparseMatrixColorings.AbstractOrder x -> begin
    type_str = x["type"][]
    if type_str == "NaturalOrder"
        SparseMatrixColorings.NaturalOrder
    elseif type_str == "LargestFirst"
        SparseMatrixColorings.LargestFirst
    elseif type_str == "DynamicDegreeBasedOrder"
        SparseMatrixColorings.DynamicDegreeBasedOrder
    else
        throw(ArgumentError("Unknown AbstractOrder type: $type_str"))
    end
end

# ── NaturalOrder and LargestFirst — empty structs ─────────────────────────────
#
# Both are zero-field structs; all their information lives in the type name.
# We return a NamedTuple with a "type" key so the correct concrete type can be
# selected on deserialization.

StructUtils.lower(::SparseMatrixColorings.NaturalOrder) = (type = "NaturalOrder",)

function StructUtils.make(
        style::StructUtils.StructStyle,
        ::Type{SparseMatrixColorings.NaturalOrder},
        source,
    )
    return SparseMatrixColorings.NaturalOrder(), StructUtils.defaultstate(style)
end

StructUtils.lower(::SparseMatrixColorings.LargestFirst) = (type = "LargestFirst",)

function StructUtils.make(
        style::StructUtils.StructStyle,
        ::Type{SparseMatrixColorings.LargestFirst},
        source,
    )
    return SparseMatrixColorings.LargestFirst(), StructUtils.defaultstate(style)
end

# ── DynamicDegreeBasedOrder — all configuration in type parameters ─────────────
#
# The three type parameters (degtype, direction, reproduce_colpack) carry all
# the information; the struct has no fields.  We lower to a NamedTuple with a
# "type" key plus the three type-parameter values so that the full type can be
# reconstructed on deserialization.
#
# The named convenience constructors IncidenceDegree, SmallestLast, and
# DynamicLargestFirst are functions, not types, so they cannot appear in the
# AbstractOrder @choosetype map.  They round-trip correctly via
# DynamicDegreeBasedOrder because the type parameters are preserved.

function StructUtils.lower(
        ::SparseMatrixColorings.DynamicDegreeBasedOrder{degtype, direction, reproduce_colpack},
    ) where {degtype, direction, reproduce_colpack}
    return (
        type = "DynamicDegreeBasedOrder",
        degtype = String(degtype),
        direction = String(direction),
        reproduce_colpack = reproduce_colpack,
    )
end

function StructUtils.make(
        style::StructUtils.StructStyle,
        ::Type{<:SparseMatrixColorings.DynamicDegreeBasedOrder},
        source,
    )
    degtype = Symbol(source["degtype"][])
    direction = Symbol(source["direction"][])
    reproduce_colpack = source["reproduce_colpack"][]
    return SparseMatrixColorings.DynamicDegreeBasedOrder{degtype, direction, reproduce_colpack}(),
        StructUtils.defaultstate(style)
end

# ── GreedyColoringAlgorithm — decompression in type param, orders as tuple ────
#
# We lower to a NamedTuple whose `orders` field is a Vector{AbstractOrder}.
# Each element in that vector is serialized via its own lower method, which
# embeds a "type" key, enabling correct round-trips for any supported order
# type.  The top-level "type" field ensures the type key is also present when a
# GreedyColoringAlgorithm is the top-level object.
#
# On reconstruction, splatting the Vector back into a tuple recovers the
# concrete element types (Julia splat uses runtime types, not the declared
# Vector element type), so the GreedyColoringAlgorithm type parameters are
# fully recovered.

function StructUtils.lower(
        alg::SparseMatrixColorings.GreedyColoringAlgorithm{decompression},
    ) where {decompression}
    return (
        type = "GreedyColoringAlgorithm",
        decompression = String(decompression),
        orders = collect(alg.orders),
        postprocessing = alg.postprocessing,
    )
end

function StructUtils.make(
        style::StructUtils.StructStyle,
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
    ), StructUtils.defaultstate(style)
end

end # module SparseMatrixColoringsStructUtilsExt
