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
    NaturalOrder            = NaturalOrder,
    LargestFirst            = LargestFirst,
    DynamicDegreeBasedOrder = DynamicDegreeBasedOrder,
)

# ── _TypedRepr — helper for fieldless types ───────────────────────────────────
#
# JSON3's write path dispatches on the *runtime* type of each value, not on
# the declared field type.  This means that a fieldless struct serialized with
# Struct() always produces "{}", with no "type" key, even when the value
# appears in an abstract-typed field.  To avoid this we use CustomStruct() for
# every fieldless concrete type, lowering to _TypedRepr which carries an
# explicit "type" string.

struct _TypedRepr
    type::String
end
StructTypes.StructType(::Type{_TypedRepr}) = StructTypes.Struct()

# ── NaturalOrder and LargestFirst — empty structs ─────────────────────────────

StructTypes.StructType(::Type{NaturalOrder}) = StructTypes.CustomStruct()
StructTypes.lower(::NaturalOrder) = _TypedRepr("NaturalOrder")
StructTypes.lowertype(::Type{NaturalOrder}) = _TypedRepr
StructTypes.construct(::Type{NaturalOrder}, ::_TypedRepr) = NaturalOrder()

StructTypes.StructType(::Type{LargestFirst}) = StructTypes.CustomStruct()
StructTypes.lower(::LargestFirst) = _TypedRepr("LargestFirst")
StructTypes.lowertype(::Type{LargestFirst}) = _TypedRepr
StructTypes.construct(::Type{LargestFirst}, ::_TypedRepr) = LargestFirst()

# ── DynamicDegreeBasedOrder — all configuration in type parameters ─────────────
#
# The three type parameters (degtype, direction, reproduce_colpack) carry all
# the information; the struct has no fields.  We lower to _DynDegRepr so JSON3
# has something concrete to serialize.  The "type" field is included so that the
# "type" key is always present in the emitted JSON, enabling correct round-trips
# when an element appears in a Vector{AbstractOrder} or similar abstract context.
#
# The named convenience constructors IncidenceDegree, SmallestLast, and
# DynamicLargestFirst are functions, not types, so they cannot appear in the
# AbstractOrder subtypes map.  They round-trip correctly via
# DynamicDegreeBasedOrder because the type parameters are preserved.

struct _DynDegRepr
    type::String
    degtype::String
    direction::String
    reproduce_colpack::Bool
end
StructTypes.StructType(::Type{_DynDegRepr}) = StructTypes.Struct()

StructTypes.StructType(::Type{<:DynamicDegreeBasedOrder}) = StructTypes.CustomStruct()

function StructTypes.lower(
        ::DynamicDegreeBasedOrder{degtype, direction, reproduce_colpack},
    ) where {degtype, direction, reproduce_colpack}
    return _DynDegRepr(
        "DynamicDegreeBasedOrder", String(degtype), String(direction), reproduce_colpack
    )
end

StructTypes.lowertype(::Type{<:DynamicDegreeBasedOrder}) = _DynDegRepr

function StructTypes.construct(::Type{<:DynamicDegreeBasedOrder}, x::_DynDegRepr)
    return DynamicDegreeBasedOrder{Symbol(x.degtype), Symbol(x.direction), x.reproduce_colpack}()
end

# ── GreedyColoringAlgorithm — decompression in type param, orders as tuple ────
#
# We lower to _GreedyRepr whose `orders` field is Vector{AbstractOrder}.
# Each element in that vector is serialized via its own CustomStruct lower,
# which embeds a "type" key, enabling correct round-trips for any supported
# order type.  The top-level "type" field in _GreedyRepr ensures the type key
# is also present when a GreedyColoringAlgorithm is the top-level object.
#
# On reconstruction, splatting the Vector back into a tuple recovers the
# concrete element types (Julia splat uses runtime types, not the declared
# Vector element type), so the GreedyColoringAlgorithm type parameters are
# fully recovered.

struct _GreedyRepr
    type::String
    decompression::String
    orders::Vector{AbstractOrder}
    postprocessing::Bool
end
StructTypes.StructType(::Type{_GreedyRepr}) = StructTypes.Struct()

StructTypes.StructType(::Type{<:GreedyColoringAlgorithm}) = StructTypes.CustomStruct()

function StructTypes.lower(alg::GreedyColoringAlgorithm{decompression}) where {decompression}
    return _GreedyRepr(
        "GreedyColoringAlgorithm", String(decompression), collect(alg.orders), alg.postprocessing
    )
end

StructTypes.lowertype(::Type{<:GreedyColoringAlgorithm}) = _GreedyRepr

function StructTypes.construct(::Type{<:GreedyColoringAlgorithm}, x::_GreedyRepr)
    return GreedyColoringAlgorithm{Symbol(x.decompression)}(
        tuple(x.orders...); postprocessing = x.postprocessing
    )
end

end # module SparseMatrixColoringsStructTypesExt
