%% SPDX-License-Identifier: MIT
-module(apowers_battery_tests).

-include_lib("eunit/include/eunit.hrl").

%% Synthetic curves exercise state selection, not cell characterization.
state_specific_curves_change_estimate_test() ->
    Profile = #{
        charging => [{3400, 0}, {3800, 30}, {4200, 90}],
        not_charging => [{3200, 0}, {3800, 60}, {4150, 100}]
    },
    ?assertEqual({ok, 30}, apowers_battery:estimate_percent(3800, charging, Profile)),
    ?assertEqual({ok, 60}, apowers_battery:estimate_percent(3800, not_charging, Profile)),
    %% A voltage plateau during charging does not establish a full battery.
    ?assertEqual({ok, 90}, apowers_battery:estimate_percent(4200, charging, Profile)).

missing_state_never_uses_another_curve_test() ->
    Profile = #{resting => [{3000, 0}, {4200, 100}]},
    lists:foreach(
        fun(State) ->
            ?assertEqual(
                {error, {battery_curve_unavailable, State}},
                apowers_battery:estimate_percent(4200, State, Profile)
            )
        end,
        [charging, not_charging, discharging, unknown]
    ),
    ?assertEqual(
        {error, {battery_curve_unavailable, not_charging}},
        apowers_battery:estimate_percent(3800, not_charging, #{
            discharging => [{3000, 0}, {4200, 100}]
        })
    ).

built_in_curve_requires_explicit_resting_state_test() ->
    ?assertEqual(
        apowers_battery:estimate_percent(3800),
        apowers_battery:estimate_percent(3800, resting, lithium_ion_4v2)
    ),
    ?assertEqual(
        {error, {battery_curve_unavailable, charging}},
        apowers_battery:estimate_percent(4200, charging, lithium_ion_4v2)
    ).

custom_curve_interpolates_and_clamps_to_supplied_range_test() ->
    Curve = [{3300, 5}, {3600, 20}, {3800, 65}, {4100, 95}],
    ?assertEqual({ok, 5}, apowers_battery:estimate_percent(0, Curve)),
    ?assertEqual({ok, 20}, apowers_battery:estimate_percent(3600, Curve)),
    ?assertEqual({ok, 42}, apowers_battery:estimate_percent(3700, Curve)),
    ?assertEqual({ok, 95}, apowers_battery:estimate_percent(4500, Curve)).

invalid_curves_are_rejected_test_() ->
    [
        ?_assertEqual(
            {error, {invalid_battery_curve, Curve}}, apowers_battery:estimate_percent(3800, Curve)
        )
     || Curve <- [
            [],
            [{3000, 0}],
            [{3000, 0}, {3000, 100}],
            [{4200, 0}, {3000, 100}],
            [{3000, 70}, {4200, 60}],
            [{3000, -1}, {4200, 100}],
            [{3000, 0}, {4200, 101}],
            [{-1, 0}, {4200, 100}],
            [{3000, 0}, {3800, 50}, bad_point],
            [{3000, 0}, {4200.0, 100}]
        ]
    ].

rate_and_voltage_interpolation_test() ->
    Profile = #{
        charging => [
            {0.1, [{3000, 0}, {3800, 40}, {4200, 80}]},
            {0.2, [{3000, 0}, {3800, 20}, {4200, 60}]}
        ]
    },
    ?assertEqual({ok, 40}, apowers_battery:estimate_percent_at_rate(3800, 0.1, true, Profile)),
    ?assertEqual({ok, 20}, apowers_battery:estimate_percent_at_rate(3800, 0.2, charging, Profile)),
    ?assertEqual({ok, 30}, apowers_battery:estimate_percent_at_rate(3800, 0.15, true, Profile)),
    ?assertEqual({ok, 23}, apowers_battery:estimate_percent_at_rate(3600, 0.15, true, Profile)),
    ?assertEqual({ok, 0}, apowers_battery:estimate_percent_at_rate(0, 0.15, true, Profile)),
    ?assertEqual({ok, 70}, apowers_battery:estimate_percent_at_rate(4500, 0.15, true, Profile)).

rate_interpolation_selects_correct_interval_test() ->
    Curve = fun(Percent) -> [{3000, 0}, {3800, Percent}, {4200, 100}] end,
    Profile = #{charging => [{0.1, Curve(40)}, {0.4, Curve(20)}, {1.0, Curve(10)}]},
    ?assertEqual({ok, 30}, apowers_battery:estimate_percent_at_rate(3800, 0.25, true, Profile)),
    ?assertEqual({ok, 15}, apowers_battery:estimate_percent_at_rate(3800, 0.7, true, Profile)),
    ?assertEqual({ok, 10}, apowers_battery:estimate_percent_at_rate(3800, 1, true, Profile)).

default_rate_curves_respond_to_state_and_current_test() ->
    {ok, Rest} = apowers_battery:estimate_percent(3795),
    ?assertEqual({ok, Rest}, apowers_battery:estimate_percent_at_rate(3795, 0, false)),
    {ok, ChargeLow} = apowers_battery:estimate_percent_at_rate(3795, 0.15, true),
    {ok, ChargeHigh} = apowers_battery:estimate_percent_at_rate(3795, 0.5, charging),
    {ok, LoadLow} = apowers_battery:estimate_percent_at_rate(3795, 0.15, false),
    {ok, LoadHigh} = apowers_battery:estimate_percent_at_rate(3795, 0.5, not_charging),
    ?assert(ChargeHigh < ChargeLow),
    ?assert(ChargeLow < Rest),
    ?assert(Rest < LoadLow),
    ?assert(LoadLow < LoadHigh),
    ?assertEqual({ok, 99}, apowers_battery:estimate_percent_at_rate(4500, 0.15, true)),
    ?assertEqual({ok, LoadLow}, apowers_battery:estimate_percent_at_rate(3795, 0.15, discharging)),
    ?assertEqual(
        {error, {battery_curve_unavailable, unknown}},
        apowers_battery:estimate_percent_at_rate(3795, 0.15, unknown)
    ).

rate_estimation_rejects_extrapolation_and_missing_states_test() ->
    Profile = #{charging => [{0.1, [{3000, 0}, {4200, 100}]}]},
    ?assertMatch({ok, _}, apowers_battery:estimate_percent_at_rate(3800, 0.1, true, Profile)),
    ?assertEqual(
        {error, {unsupported_c_rate, charging, 0.15, {0.1, 0.1}}},
        apowers_battery:estimate_percent_at_rate(3800, 0.15, true, Profile)
    ),
    ?assertEqual(
        {error, {unsupported_c_rate, charging, 1.1, {0, 1}}},
        apowers_battery:estimate_percent_at_rate(3800, 1.1, true)
    ),
    ?assertEqual(
        {error, {battery_curve_unavailable, not_charging}},
        apowers_battery:estimate_percent_at_rate(3800, 0.1, false, Profile)
    ).

invalid_rate_families_are_rejected_test_() ->
    Curve = [{3000, 0}, {4200, 100}],
    [
        ?_assertEqual(
            {error, {invalid_battery_rate_profile, #{charging => Family}}},
            apowers_battery:estimate_percent_at_rate(3800, 0.15, true, #{charging => Family})
        )
     || Family <- [
            [],
            [{-0.1, Curve}],
            [{bad_rate, Curve}],
            [{0.1, []}],
            [{0.2, Curve}, {0.1, Curve}],
            [{0, Curve}, {0.0, Curve}],
            [{0, Curve}, {1, [{4200, 100}]}],
            [{0, Curve} | bad_tail]
        ]
    ].

invalid_rate_arguments_are_rejected_test() ->
    ?assertEqual(
        {error, {invalid_c_rate, -0.15}},
        apowers_battery:estimate_percent_at_rate(3800, -0.15, true)
    ),
    ?assertEqual(
        {error, {invalid_c_rate, unknown}},
        apowers_battery:estimate_percent_at_rate(3800, unknown, true)
    ),
    ?assertEqual(
        {error, {invalid_battery_state, low}},
        apowers_battery:estimate_percent_at_rate(3800, 0.15, low)
    ),
    ?assertMatch(
        {error, {invalid_battery_rate_estimate, -1, _, _, _}},
        apowers_battery:estimate_percent_at_rate(-1, 0.15, true)
    ),
    ?assertMatch(
        {error, {invalid_battery_rate_profile, _}},
        apowers_battery:estimate_percent_at_rate(3800, 0.15, true, #{
            unknown => [{0, [{3000, 0}, {4200, 100}]}]
        })
    ).

invalid_state_profiles_and_readings_test() ->
    ?assertEqual(
        {error, {invalid_battery_state, false}},
        apowers_battery:estimate_percent(3800, false, lithium_ion_4v2)
    ),
    Profile = #{resting => [{3000, 0}, {4200, 100}], charging => [{4200, 100}]},
    ?assertEqual(
        {error, {invalid_battery_profile, Profile}},
        apowers_battery:estimate_percent(3800, resting, Profile)
    ),
    ?assertMatch(
        {error, {invalid_battery_profile, _}},
        apowers_battery:estimate_percent(3800, resting, #{charged => [{3000, 0}, {4200, 100}]})
    ),
    ?assertMatch(
        {error, {invalid_battery_estimate, -1, resting, lithium_ion_4v2}},
        apowers_battery:estimate_percent(-1, resting, lithium_ion_4v2)
    ).
