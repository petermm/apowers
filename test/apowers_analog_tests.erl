%% SPDX-License-Identifier: MIT
-module(apowers_analog_tests).

-include_lib("eunit/include/eunit.hrl").

analog_telemetry_uses_pmic_api_test() ->
    Options = #{
        model => analog,
        voltage_divider => {72000, 102000},
        read_voltage => fun() -> {ok, 2200} end,
        read_charging => fun() -> {ok, low} end
    },
    with_monitor(Options, fun(Device) ->
        ?assertEqual({ok, analog}, apowers:model(Device)),
        ?assertEqual({ok, #{chip => analog, detection => configured}}, apowers:probe(Device)),
        ?assertEqual({ok, [battery_voltage]}, apowers:capability(Device, measurements)),
        ?assertEqual({ok, #{}}, apowers:rails(Device)),
        ?assertEqual(
            {ok, #{voltage_mv => 3753, adc_voltage_mv => 2200}},
            apowers:measurement(Device, battery_voltage)
        ),
        ?assertEqual(
            {ok, #{battery => #{voltage_mv => 3753, adc_voltage_mv => 2200}}},
            apowers:measurements(Device)
        ),
        ?assertEqual(
            {ok, #{
                charger => charging,
                battery_current_direction => unknown,
                raw => #{charging_pin_level => low}
            }},
            apowers:status(Device)
        )
    end).

readers_run_only_on_request_in_owner_process_test() ->
    Parent = self(),
    Reader = fun() ->
        Parent ! {read_voltage, self()},
        {ok, 3800}
    end,
    with_monitor(#{model => analog, read_voltage => Reader}, fun(Device) ->
        {ok, _} = apowers:probe(Device),
        {ok, _} = apowers:capabilities(Device),
        {ok, _} = apowers:status(Device),
        receive
            {read_voltage, _} -> ?assert(false)
        after 0 -> ok
        end,
        ?assertMatch({ok, #{voltage_mv := 3800}}, apowers:measurement(Device, battery_voltage)),
        receive
            {read_voltage, Owner} -> ?assertEqual(Device, Owner)
        after 1000 -> ?assert(false)
        end
    end).

charging_pin_levels_and_unknown_direction_test_() ->
    [
        ?_test(
            with_monitor(
                #{
                    model => analog,
                    read_voltage => fun() -> {ok, 0} end,
                    read_charging => fun() -> {ok, Level} end,
                    charging_active_level => Active
                },
                fun(Device) ->
                    {ok, Status} = apowers:status(Device),
                    ?assertEqual(Expected, maps:get(charger, Status)),
                    ?assertEqual(Direction, maps:get(battery_current_direction, Status)),
                    ?assertNot(maps:is_key(battery, Status)),
                    ?assertNot(maps:is_key(vbus, Status)),
                    ?assertMatch(
                        {ok, #{voltage_mv := 0}}, apowers:measurement(Device, battery_voltage)
                    )
                end
            )
        )
     || {Level, Active, Expected, Direction} <- [
            {low, low, charging, unknown},
            {0, low, charging, unknown},
            {high, low, not_charging, unknown},
            {1, low, not_charging, unknown},
            {high, high, charging, unknown},
            {1, high, charging, unknown},
            {low, high, not_charging, unknown},
            {0, high, not_charging, unknown}
        ]
    ].

voltage_only_does_not_invent_status_test() ->
    with_monitor(#{model => analog, read_voltage => fun() -> {ok, 3800} end}, fun(Device) ->
        ?assertEqual(
            {ok, #{charger => unknown, battery_current_direction => unknown}},
            apowers:status(Device)
        ),
        ?assertEqual({error, {unsupported, charger}}, apowers:capability(Device, charger)),
        ?assertEqual(
            {error, {unsupported_measurement, battery_percent}},
            apowers:measurement(Device, battery_percent)
        ),
        ?assertEqual(
            {error, {unsupported_measurement, battery_current}},
            apowers:measurement(Device, battery_current)
        ),
        ?assertEqual({error, {unsupported_rail, ldo1}}, apowers:rail(Device, ldo1)),
        lists:foreach(
            fun({Expected, Call}) -> ?assertEqual({error, {unsupported, Expected}}, Call()) end,
            [
                {rails, fun() -> apowers:configure_rails(Device, #{ldo1 => #{enabled => true}}) end},
                {charger, fun() -> apowers:charger(Device) end},
                {charger, fun() -> apowers:configure_charger(Device, #{enabled => true}) end},
                {adc, fun() -> apowers:adc(Device) end},
                {adc, fun() -> apowers:configure_adc(Device, #{}) end},
                {vbus, fun() -> apowers:vbus(Device) end},
                {power, fun() -> apowers:configure_power(Device, #{}) end},
                {coulomb_counter, fun() -> apowers:coulomb_counter(Device) end},
                {interrupts, fun() -> apowers:interrupt_status(Device) end},
                {interrupts, fun() -> apowers:enable_interrupts(Device, all) end},
                {interrupts, fun() -> apowers:disable_interrupts(Device, all) end},
                {sleep, fun() -> apowers:sleep(Device) end},
                {shutdown, fun() -> apowers:shutdown(Device) end}
            ]
        )
    end).

reader_errors_do_not_kill_monitor_test() ->
    Table = ets:new(analog_readings, [public, set]),
    ets:insert(Table, [{voltage, {ok, 3800}}, {charging, {ok, low}}]),
    VoltageReader = fun() ->
        [{voltage, Reading}] = ets:lookup(Table, voltage),
        case Reading of
            crash -> erlang:error(adc_unavailable);
            _ -> Reading
        end
    end,
    try
        with_monitor(
            #{
                model => analog,
                read_voltage => VoltageReader,
                read_charging => fun() ->
                    [{charging, Value}] = ets:lookup(Table, charging),
                    Value
                end
            },
            fun(Device) ->
                lists:foreach(
                    fun({Reading, Expected}) ->
                        ets:insert(Table, {voltage, Reading}),
                        ?assertEqual(Expected, apowers:measurement(Device, battery_voltage))
                    end,
                    [
                        {{error, timeout}, {error, timeout}},
                        {{ok, -1}, {error, {invalid_analog_reading, battery_voltage, {ok, -1}}}},
                        {
                            {ok, undefined},
                            {error, {invalid_analog_reading, battery_voltage, {ok, undefined}}}
                        },
                        {bad_result,
                            {error, {invalid_analog_reading, battery_voltage, bad_result}}},
                        {crash,
                            {error,
                                {analog_read_failed, battery_voltage, {error, adc_unavailable}}}}
                    ]
                ),
                ets:insert(Table, {charging, {ok, error}}),
                ?assertEqual(
                    {error, {invalid_analog_reading, charging, {ok, error}}}, apowers:status(Device)
                ),
                ets:insert(Table, {charging, {error, gpio_unavailable}}),
                ?assertEqual({error, gpio_unavailable}, apowers:status(Device)),
                ets:insert(Table, [{voltage, {ok, 3800}}, {charging, {ok, high}}]),
                ?assertMatch(
                    {ok, #{battery := #{voltage_mv := 3800}}}, apowers:measurements(Device)
                ),
                ?assertMatch({ok, #{charger := not_charging}}, apowers:status(Device))
            end
        )
    after
        ets:delete(Table)
    end.

invalid_options_fail_before_reading_test_() ->
    Base = #{model => analog, read_voltage => fun() -> erlang:error(unexpected_read) end},
    [
        ?_assertEqual({stop, Expected}, apowers:init(Options))
     || {Options, Expected} <- [
            {#{model => analog}, {invalid_analog_reader, read_voltage}},
            {Base#{read_voltage := fun(_) -> ok end}, {invalid_analog_reader, read_voltage}},
            {Base#{read_charging => false}, {invalid_analog_reader, read_charging}},
            {Base#{voltage_divider => {1, 0}}, {invalid_voltage_divider, {1, 0}}},
            {Base#{voltage_divider => {-1, 1}}, {invalid_voltage_divider, {-1, 1}}},
            {Base#{voltage_divider => {1.0, 2}}, {invalid_voltage_divider, {1.0, 2}}},
            {Base#{charging_active_level => 0}, {invalid_charging_active_level, 0}},
            {Base#{i2c => bus}, {unknown_options, [i2c]}},
            {Base#{protected_rails => [dcdc1]}, {unsupported_rail, dcdc1}}
        ]
    ].

with_monitor(Options, Test) ->
    {ok, Device} = apowers:start_link(Options),
    try
        Test(Device)
    after
        apowers:stop(Device)
    end.
