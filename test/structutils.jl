using ADTypes: ADTypes
using JSON
using SparseMatrixColorings
using SparseMatrixColorings: AbstractOrder
using StructUtils
using Test

# ── Helper: round-trip through JSON ───────────────────────────────────────────

function roundtrip(x::T) where {T}
    return JSON.parse(JSON.json(x), T)
end

# ── Helper struct: round-trip through an abstract-typed field ─────────────────
# This struct lets us test that AbstractOrder fields are serialized with a
# "type" discriminator key, enabling correct round-trips via @choosetype.

struct _OrderContainer
    order::AbstractOrder
end

# ── NaturalOrder ──────────────────────────────────────────────────────────────

@testset "NaturalOrder round-trip" begin
    @test roundtrip(NaturalOrder()) isa NaturalOrder
end

# ── LargestFirst ──────────────────────────────────────────────────────────────

@testset "LargestFirst round-trip" begin
    @test roundtrip(LargestFirst()) isa LargestFirst
end

# ── DynamicDegreeBasedOrder ───────────────────────────────────────────────────
# All three type parameters (degtype, direction, reproduce_colpack) must survive
# the round-trip.  The convenience constructors IncidenceDegree, SmallestLast,
# and DynamicLargestFirst each fix a specific (degtype, direction) combination.

@testset "DynamicDegreeBasedOrder round-trip" begin
    for order in [
        IncidenceDegree(),                          # {    :back, :low2high, false}
        SmallestLast(),                             # {    :back, :high2low, false}
        DynamicLargestFirst(),                      # { :forward, :low2high, false}
        IncidenceDegree(; reproduce_colpack=true),  # {    :back, :low2high,  true}
    ]
        rt = roundtrip(order)
        @test typeof(rt) == typeof(order)
    end
end

# ── AbstractOrder type discriminator ─────────────────────────────────────────
# When an order is written via a field typed as AbstractOrder, the serialized
# JSON must include a "type" key so the correct subtype can be selected on
# reading.

@testset "AbstractOrder via abstract-typed field" begin
    for order in [
        NaturalOrder(),
        LargestFirst(),
        IncidenceDegree(),
        SmallestLast(),
        DynamicLargestFirst(),
    ]
        container = _OrderContainer(order)
        json      = JSON.json(container)
        recovered = JSON.parse(json, _OrderContainer)

        @test recovered.order isa typeof(order)

        obj = JSON.parse(json)
        @test haskey(obj["order"], "type")
        @test obj["order"]["type"] == String(nameof(typeof(order)))
    end
end

# ── GreedyColoringAlgorithm round-trip ────────────────────────────────────────

@testset "GreedyColoringAlgorithm round-trip" begin
    # Default: decompression=:direct, NaturalOrder(), postprocessing=false
    alg = GreedyColoringAlgorithm()
    rt  = roundtrip(alg)
    @test rt isa GreedyColoringAlgorithm
    @test rt.orders      == (NaturalOrder(),)
    @test rt.postprocessing == false

    # Single non-default order
    for order in [LargestFirst(), IncidenceDegree(), SmallestLast(), DynamicLargestFirst()]
        alg = GreedyColoringAlgorithm(order)
        rt  = roundtrip(alg)
        @test rt.orders[1] isa typeof(order)
    end

    # postprocessing=true is preserved
    alg = GreedyColoringAlgorithm(; postprocessing=true)
    rt  = roundtrip(alg)
    @test rt.postprocessing == true

    # Multiple orders in a tuple
    alg = GreedyColoringAlgorithm((NaturalOrder(), LargestFirst()))
    rt  = roundtrip(alg)
    @test length(rt.orders) == 2
    @test rt.orders[1] isa NaturalOrder
    @test rt.orders[2] isa LargestFirst

    # :substitution decompression type parameter is preserved
    alg = GreedyColoringAlgorithm(; decompression=:substitution)
    rt  = roundtrip(alg)
    @test rt isa GreedyColoringAlgorithm{:substitution}
end

# ── GreedyColoringAlgorithm JSON structure ────────────────────────────────────
# White-box check: verify the serialized JSON has the expected shape so that
# external tools (e.g. a Python client) can produce compatible JSON.

@testset "GreedyColoringAlgorithm JSON structure" begin
    alg = GreedyColoringAlgorithm(LargestFirst(); postprocessing=false)
    obj = JSON.parse(JSON.json(alg))

    @test obj["decompression"]       == "direct"
    @test obj["postprocessing"]      == false
    @test length(obj["orders"])      == 1
    @test obj["orders"][1]["type"]   == "LargestFirst"

    # DynamicDegreeBasedOrder fields are encoded as strings / bool
    alg2 = GreedyColoringAlgorithm(IncidenceDegree())
    obj2 = JSON.parse(JSON.json(alg2))
    @test obj2["orders"][1]["degtype"]           == "back"
    @test obj2["orders"][1]["direction"]         == "low2high"
    @test obj2["orders"][1]["reproduce_colpack"] == false
end

# ── GreedyColoringAlgorithm from hand-written JSON ────────────────────────────
# Simulates an external tool (e.g. Python) constructing the JSON manually.

@testset "GreedyColoringAlgorithm from hand-written JSON" begin
    json = """
    {
        "type":          "GreedyColoringAlgorithm",
        "decompression": "direct",
        "orders":        [{"type": "LargestFirst"}],
        "postprocessing": false
    }
    """
    alg = JSON.parse(json, GreedyColoringAlgorithm)
    @test alg isa GreedyColoringAlgorithm
    @test alg.orders[1]     isa LargestFirst
    @test alg.postprocessing == false

    # DynamicDegreeBasedOrder from hand-written JSON
    json2 = """
    {
        "type":          "GreedyColoringAlgorithm",
        "decompression": "direct",
        "orders":        [{"type": "DynamicDegreeBasedOrder",
                           "degtype": "back",
                           "direction": "low2high",
                           "reproduce_colpack": false}],
        "postprocessing": false
    }
    """
    alg2 = JSON.parse(json2, GreedyColoringAlgorithm)
    @test alg2.orders[1] isa DynamicDegreeBasedOrder{:back, :low2high, false}
end

# ── read_ad AutoSparse with GreedyColoringAlgorithm from hand-written JSON ────

@testset "read_ad AutoSparse with GreedyColoringAlgorithm from hand-written JSON" begin
    json = """
    {
        "type": "AutoSparse",
        "dense_ad":           {"type": "AutoZygote"},
        "sparsity_detector":  {"type": "NoSparsityDetector"},
        "coloring_algorithm": {
            "type":           "GreedyColoringAlgorithm",
            "decompression":  "direct",
            "orders":         [{"type": "LargestFirst"}],
            "postprocessing": false
        }
    }
    """
    ad = ADTypes.read_ad(json)
    @test ad isa ADTypes.AutoSparse
    @test ad.dense_ad                         isa ADTypes.AutoZygote
    @test ad.sparsity_detector                isa ADTypes.NoSparsityDetector
    @test ad.coloring_algorithm               isa GreedyColoringAlgorithm
    @test ad.coloring_algorithm.orders[1]     isa LargestFirst
    @test ad.coloring_algorithm.postprocessing == false
end

@testset "write_ad AutoSparse with GreedyColoringAlgorithm" begin
    ad = ADTypes.AutoSparse(ADTypes.AutoZygote(); coloring_algorithm=GreedyColoringAlgorithm(LargestFirst()))
    obj = JSON.parse(ADTypes.write_ad(ad))
    @test obj["coloring_algorithm"]["type"]             == "GreedyColoringAlgorithm"
    @test obj["coloring_algorithm"]["decompression"]    == "direct"
    @test obj["coloring_algorithm"]["postprocessing"]   == false
    @test obj["coloring_algorithm"]["orders"][1]["type"] == "LargestFirst"
end

@testset "round-trip AutoSparse with GreedyColoringAlgorithm" begin
    for order in [NaturalOrder(), LargestFirst(), IncidenceDegree()]
        ad = ADTypes.AutoSparse(ADTypes.AutoZygote(); coloring_algorithm=GreedyColoringAlgorithm(order))
        rt = ADTypes.read_ad(ADTypes.write_ad(ad))
        @test rt.coloring_algorithm isa GreedyColoringAlgorithm
        @test rt.coloring_algorithm.orders[1] isa typeof(order)
        @test rt.coloring_algorithm.postprocessing == false
    end

    # postprocessing=true survives the round-trip
    ad = ADTypes.AutoSparse(ADTypes.AutoZygote(); coloring_algorithm=GreedyColoringAlgorithm(; postprocessing=true))
    rt = ADTypes.read_ad(ADTypes.write_ad(ad))
    @test rt.coloring_algorithm.postprocessing == true
end
