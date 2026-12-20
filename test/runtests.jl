using GivEmXL
using Test, Unitful, OrderedCollections, Aqua, DataFrames

using GivEmXL: merge_params, nt_skipmissing, read_units, mergent, s2unit, nt_skipmissing, nt2unitful, mergent, 
    exper_paramsets, combine2df, out_paths

if !(isdefined(@__MODULE__, :complete_tests) && !complete_tests) 
    Aqua.Aqua.test_all(GivEmXL; ambiguities = false)
    @test isempty(Test.detect_ambiguities(GivEmXL))
end

@testset "GivEmXL" begin

p = joinpath(@__DIR__, "..", "data/testset.xlsx")
(;df_setup, df_exp) = read_xl_paramtables(p)
(nt1, nt_exp1, nt_setup) = merge_params(df_exp, df_setup, 1) # subset 1
(nt2, nt_exp2, ) = merge_params(df_exp, df_setup, 2) # subset 2

@test isequal(read_units(df_setup), (; area = u"cm^2", vol = u"mL", temp = u"°C", δvol = missing, p₁ = u"bar", 
                                p₂ = u"bar", V = u"kV", I = u"mA", I0 = u"μA", c = missing))

@test nt1.area |> ustrip == nt_setup.area
@test nt_setup.area == 13
@test nt2.area |> ustrip == nt_exp2.area
@test nt_exp2.area == 15

userargs = (;plotformat="none")
p_sets = exper_paramsets(userargs, df_exp, df_setup)
@test p_sets[1].area == 13u"cm^2"
@test p_sets[2] == (plotformat = "none", area = 15u"cm^2", vol = 20u"mL", 
    temp = 36.9u"°C", p₁ = 10.1u"bar", p₂ = 0.9u"bar", V =u"kV", I =u"mA", I0 = 18u"μA", 
    δvol = 0.01, c = "PNG", no = 2, plot_annotation = "8 bar empty", 
    comment = "8 bar, second run, empty", start = 120, stop = 200, timings = 150)

@test nt_skipmissing((;a=1.0, b=missing, c=2)) == (;a=1.0, c=2)

@test mergent([:a=>1, :b=>2], (;a="7"), [:c=>8]) == (;a="7", b=2, c=8)

@test s2unit("cm^2/s") == u"cm^2/s"
@test s2unit("\'cm^2/s‟") == u"cm^2/s"

@test nt_skipmissing((; a=1, b=2, c=missing, d=3)) == (; a=1, b=2, d=3)

@test nt2unitful((; a=2.0, b=3), (;a=u"cm/s")) == (a = 2.0u"cm/s", b = 3)

ntmerged = (;a = 1, b = 2, c = 3, d = 4, e = 6, f = 7)
@test mergent((;a=1, b=2), OrderedDict(:c => 3, :d => 4), [:e => 6, :f => 7]) == ntmerged
@test mergent([(;a=1, b=2), OrderedDict(:c => 3, :d => 4), [:e => 6, :f => 7]]) == ntmerged

@test isnothing(combine2df([((;a=1, b=2)), (;a=3, b=4)]))
df = combine2df([(;df_row=(;a=1, b=2)), (;df_row=(;a=3, b=4))])
@test df == DataFrame(a=[1,3], b=[2,4])

end

module _TestUnitContext
    using Unitful
    const mylen = Unitful.m
end

using Suppressor: @suppress_out

@testset "s2unit" begin
    using GivEmXL: s2unit, eval_unit_expr

    # missing
    @test ismissing(s2unit(missing))

    # numbers
    @test s2unit("100") === 100
    @test s2unit("3.14") === 3.14
    @test s2unit("-2.5") === -2.5

    # single unit symbols
    @test s2unit("m") == u"m"
    @test s2unit("°C") == u"°C"
    @test s2unit("μA") == u"μA"
    @test s2unit("cm") == u"cm"

    # compound expressions (*, /, ^, unary +/-, parentheses, n-ary *, scientific notation)
    @test s2unit("cm^2/s") == u"cm^2/s"
    @test s2unit("100m/s^2") == 100u"m/s^2"
    @test s2unit("m^-2") == u"m^-2"
    @test s2unit("m^-(2)") == u"m^-2"
    @test s2unit("1/s") == u"1/s"
    @test s2unit("2 * 3 * m") == 6u"m"
    @test s2unit("(m/s)^2") == u"m^2/s^2"
    @test s2unit("-5m/s") == -5u"m/s"
    @test s2unit("+5m/s") == 5u"m/s"
    @test s2unit("1e-3m") == 0.001u"m"

    # rational exponents (//)
    @test s2unit("m^(1//2)") == u"m^(1//2)"
    @test s2unit("m^(-1//2)") == u"m^(-1//2)"

    # negative and literal Int exponents (Base.literal_pow parity)
    @test s2unit("10^-3 * m") === 10^-3 * u"m"
    @test s2unit("(2m)^-1") === (2u"m")^-1
    @test s2unit("2^-1") === 2^-1
    @test s2unit("π^-2") === π^-2
    @test s2unit("m^0") === u"m^0"
    @test s2unit("m^0.5") === u"m^0.5"
    @test_throws DomainError @suppress_out s2unit("10^-(3)")
    @test_throws DomainError @suppress_out s2unit("10^-(1+2)")

    # sqrt and √
    @test s2unit("sqrt(cm^2)") == u"cm"
    @test s2unit("√(m^2)") == u"m"

    # addition and subtraction
    @test s2unit("1m + 200cm") == 3u"m"
    @test s2unit("5m - 2m") == 3u"m"

    # affine and logarithmic units
    @test s2unit("25°C") == 25u"°C"
    @test s2unit("1.0*dB") == 1.0u"dB"

    # unit tuples
    @test s2unit("m, kg, s") == (u"m", u"kg", u"s")
    @test s2unit("(m, kg, s)") == (u"m", u"kg", u"s")

    # quote stripping across styles
    @test s2unit("\"cm^2/s\"") == u"cm^2/s"
    @test s2unit("'cm^2/s'") == u"cm^2/s"
    @test s2unit("«100m/s^2»") == 100u"m/s^2"
    @test s2unit("“m/s”") == u"m/s"
    @test s2unit("\'cm^2/s‟") == u"cm^2/s"

    # custom unit_context (Module and Vector{Module})
    @test s2unit("mylen"; unit_context = _TestUnitContext) == u"m"
    @test s2unit("2mylen/s"; unit_context = [Unitful, _TestUnitContext]) == 2u"m/s"

    # parity with Unitful.uparse
    parity_cases = [
        "m",
        "cm^2/s",
        "100m/s^2",
        "10^-3 * m",
        "(2m)^-1",
        "2^-1",
        "π^-2",
        "m^-2",
        "m^0",
        "m^(1//2)",
        "√(m^2)",
        "1m + 200cm",
        "25°C",
        "1.0*dB",
        "m, kg, s",
    ]
    for str in parity_cases
        @test s2unit(str) == Unitful.uparse(str)
    end

    # error and safety checks
    @test_throws ArgumentError @suppress_out s2unit("println(1)")
    @test_throws ArgumentError @suppress_out s2unit("not_a_real_unit")
    @test_throws Exception @suppress_out s2unit("1 +")
    @test_throws Exception @suppress_out s2unit("")
    @test_throws ArgumentError eval_unit_expr(:(println(1)))
    @test_throws ArgumentError eval_unit_expr(:(a = 1))
end
