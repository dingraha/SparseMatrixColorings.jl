module SparseMatrixColoringsStructTypesExt

using SparseMatrixColorings
using SparseMatrixColorings: AbstractOrder  # not exported; explicit import required
using StructTypes

# ── AbstractOrder abstract type registration ──────────────────────────────────
#
# Registers the type discriminator key so JSON3 can round-trip through any
# field declared as AbstractOrder.  RandomOrder and PerfectEliminationOrder
# are omitted: RandomOrder holds an AbstractRNG (not serializable to JSON) and
# PerfectEliminationOrder requires the CliqueTrees extension.

StructTypes.StructType(::Type{AbstractOrder}) = StructTypes.AbstractType()
StructTypes.subtypekey(::Type{AbstractOrder}) = :type
StructTypes.subtypes(::Type{AbstractOrder}) = (
    NaturalOrder          = NaturalOrder,
    LargestFirst          = LargestFirst,
    DynamicDegreeBasedOrder = DynamicDegreeBasedOrder,
)

# ── NaturalOrder and LargestFirst — empty structs ─────────────────────────────

StructTypes.StructType(::Type{NaturalOrder}) = StructTypes.Struct()
StructTypes.StructType(::Type{LargestFirst}) = StructTypes.Struct()

# ── DynamicDegreeBasedOrder — all configuration in type parameters ─────────────
#
# The three type parameters (degtype, direction, reproduce_colpack) carry all
# the information; the struct has no fields.  We lower to a plain named-tuple
# representation so JSON3 has something concrete to serialize.
#
# The named convenience constructors IncidenceDegree, SmallestLast, and
# DynamicLargestFirst are functions, not types, so they cannot appear in the
# AbstractOrder subtypes map.  They round-trip correctly via
# DynamicDegreeBasedOrder because the type parameters are preserved.

struct _DynDegRepr
    degtype::String
    direction::String
    reproduce_colpack::Bool
end
StructTypes.StructType(::Type{_DynDegRepr}) = StructTypes.Struct()

StructTypes.StructType(::Type{<:DynamicDegreeBasedOrder}) = StructTypes.CustomStruct()

function StructTypes.lower(
        ::DynamicDegreeBasedOrder{degtype, direction, reproduce_colpack},
    ) where {degtype, direction, reproduce_colpack}
    return _DynDegRepr(String(degtype), String(direction), reproduce_colpack)
end

StructTypes.lowertype(::Type{<:DynamicDegreeBasedOrder}) = _DynDegRepr

function StructTypes.construct(::Type{<:DynamicDegreeBasedOrder}, x::_DynDegRepr)
    return DynamicDegreeBasedOrder{Symbol(x.degtype), Symbol(x.direction), x.reproduce_colpack}()
end

# ── GreedyColoringAlgorithm — decompression in type param, orders as tuple ────
#
# We lower to a helper struct whose `orders` field is Vector{AbstractOrder}.
# Because the element type is abstract, JSON3 uses the AbstractOrder
# AbstractType() registration above to emit and consume "type" keys for each
# order element, giving a clean round-trip for any supported order type.
#
# On reconstruction, splatting the Vector back into a tuple recovers the
# concrete element types (Julia splat uses runtime types, not the declared
# Vector element type), so the GreedyColoringAlgorithm type parameters are
# fully recovered.

struct _GreedyRepr
    decompression::String
    orders::Vector{AbstractOrder}
    postprocessing::Bool
end
StructTypes.StructType(::Type{_GreedyRepr}) = StructTypes.Struct()

StructTypes.StructType(::Type{<:GreedyColoringAlgorithm}) = StructTypes.CustomStruct()

function StructTypes.lower(alg::GreedyColoringAlgorithm{decompression}) where {decompression}
    return _GreedyRepr(String(decompression), collect(alg.orders), alg.postprocessing)
end

StructTypes.lowertype(::Type{<:GreedyColoringAlgorithm}) = _GreedyRepr

function StructTypes.construct(::Type{<:GreedyColoringAlgorithm}, x::_GreedyRepr)
    return GreedyColoringAlgorithm{Symbol(x.decompression)}(
        tuple(x.orders...); postprocessing = x.postprocessing
    )
end

end # module SparseMatrixColoringsStructTypesExt
