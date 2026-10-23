%% SPDX-License-Identifier: MIT
-module(apowers_tests).

-include_lib("eunit/include/eunit.hrl").

axp192() ->
    #{
        16#00 => 0,
        16#01 => 0,
        16#03 => 16#03,
        16#06 => 1,
        16#07 => 2,
        16#08 => 3,
        16#09 => 4,
        16#0A => 5,
        16#0B => 6,
        16#12 => 16#02,
        16#23 => 16#16,
        16#25 => 0,
        16#26 => 16#68,
        16#27 => 16#48,
        16#28 => 16#CF,
        16#30 => 16#60,
        16#31 => 16#03,
        16#32 => 16#46,
        16#33 => 16#C8,
        16#34 => 16#41,
        16#35 => 16#22,
        16#36 => 16#9A,
        16#40 => 0,
        16#41 => 0,
        16#42 => 0,
        16#43 => 0,
        16#4A => 0,
        16#62 => 16#AB,
        16#63 => 16#0C,
        16#64 => 16#12,
        16#65 => 16#03,
        16#66 => 16#45,
        16#67 => 16#06,
        16#68 => 16#78,
        16#69 => 16#09,
        16#6A => 16#AB,
        16#6B => 16#0C,
        16#82 => 16#83,
        16#83 => 16#80,
        16#84 => 16#32,
        16#85 => 0,
        16#80 => 0,
        16#8A => 16#85,
        16#90 => 16#02,
        16#91 => 16#F0,
        16#92 => 16#01,
        16#93 => 16#01,
        16#94 => 16#10,
        16#95 => 0,
        16#96 => 0,
        16#97 => 0,
        16#98 => 0,
        16#99 => 16#16,
        16#9A => 16#0B,
        16#9B => 0,
        16#9C => 16#16,
        16#9D => 16#0B,
        16#9E => 16#20,
        16#B8 => 0
    }.

axp202() ->
    #{
        16#00 => 0,
        16#01 => 0,
        16#03 => 16#41,
        16#04 => 0,
        16#05 => 1,
        16#06 => 2,
        16#07 => 3,
        16#08 => 4,
        16#09 => 5,
        16#0A => 6,
        16#0B => 7,
        16#0C => 8,
        16#0D => 9,
        16#0E => 10,
        16#0F => 11,
        16#12 => 16#4E,
        16#23 => 16#16,
        16#27 => 16#68,
        16#28 => 16#CF,
        16#29 => 16#68,
        16#30 => 16#60,
        16#31 => 16#03,
        16#32 => 16#46,
        16#33 => 16#C8,
        16#34 => 16#41,
        16#35 => 16#22,
        16#36 => 16#9A,
        16#40 => 0,
        16#41 => 0,
        16#42 => 0,
        16#43 => 0,
        16#44 => 0,
        16#62 => 16#AB,
        16#63 => 16#0C,
        16#82 => 16#83,
        16#83 => 16#80,
        16#84 => 16#32,
        16#80 => 0,
        16#8A => 16#85,
        16#90 => 16#02,
        16#91 => 16#F0,
        16#B8 => 0
    }.

axp2101() ->
    #{
        16#00 => 16#28,
        16#01 => 16#30,
        16#03 => 16#4A,
        16#10 => 0,
        16#12 => 0,
        16#14 => 16#60,
        16#15 => 6,
        16#16 => 1,
        16#18 => 16#02,
        16#19 => 16#06,
        16#1A => 16#A1,
        16#22 => 16#04,
        16#23 => 16#3F,
        16#24 => 16#04,
        16#26 => 0,
        16#27 => 16#26,
        16#30 => 16#1D,
        16#34 => 16#0E,
        16#35 => 16#D8,
        16#36 => 16#03,
        16#37 => 16#E8,
        16#38 => 16#13,
        16#39 => 16#88,
        16#3A => 16#0C,
        16#3B => 16#E4,
        16#3C => 16#1C,
        16#3D => 16#6A,
        16#40 => 0,
        16#41 => 0,
        16#42 => 0,
        16#48 => 0,
        16#49 => 0,
        16#4A => 0,
        16#61 => 2,
        16#62 => 4,
        16#63 => 16#11,
        16#64 => 2,
        16#65 => 2,
        16#68 => 1,
        16#69 => 16#01,
        16#6A => 16#03,
        16#80 => 16#05,
        16#81 => 0,
        16#82 => 18,
        16#83 => 40,
        16#84 => 105,
        16#85 => 40,
        16#86 => 10,
        16#90 => 16#03,
        16#91 => 0,
        16#92 => 28,
        16#93 => 28,
        16#94 => 0,
        16#95 => 0,
        16#96 => 0,
        16#97 => 0,
        16#98 => 0,
        16#99 => 0,
        16#9A => 0,
        16#A4 => 75
    }.

bq25896() ->
    #{
        device => bq25896,
        16#00 => 16#48,
        16#01 => 16#06,
        16#02 => 16#11,
        16#03 => 16#1A,
        16#04 => 16#20,
        16#05 => 16#13,
        16#06 => 16#5E,
        16#07 => 16#9D,
        16#08 => 16#03,
        16#09 => 16#44,
        16#0A => 16#73,
        16#0B => 16#56,
        16#0C => 0,
        16#0D => 16#12,
        16#0E => 75,
        16#0F => 80,
        16#10 => 40,
        16#11 => 16#98,
        16#12 => 20,
        16#13 => 8,
        16#14 => 16#46
    }.

%% Little-endian standard commands. Current 0x03E8 is +1000 mA charging.
%% BatteryStatus has BATTPRES and FC set.
bq27220() ->
    #{
        device => bq27220,
        16#00 => 16#00,
        16#01 => 16#00,
        16#06 => 16#B2,
        16#07 => 16#0B,
        16#08 => 16#DC,
        16#09 => 16#0E,
        16#0A => 16#08,
        16#0B => 16#02,
        16#0C => 16#E8,
        16#0D => 16#03,
        16#10 => 16#B0,
        16#11 => 16#04,
        16#12 => 16#B8,
        16#13 => 16#0B,
        16#14 => 16#1E,
        16#15 => 16#03,
        16#16 => 16#FF,
        16#17 => 16#FF,
        16#18 => 16#78,
        16#19 => 16#00,
        16#1A => 16#38,
        16#1B => 16#FF,
        16#1E => 16#18,
        16#1F => 16#FC,
        16#2A => 16#07,
        16#2B => 16#00,
        16#2C => 16#40,
        16#2D => 16#00,
        16#2E => 16#61,
        16#2F => 16#00,
        16#30 => 16#10,
        16#31 => 16#10,
        16#32 => 16#C0,
        16#33 => 16#03,
        16#3A => 16#06,
        16#3B => 16#00,
        16#3C => 16#B8,
        16#3D => 16#0B,
        16#3E => 16#01,
        16#3F => 16#00,
        16#40 => 16#20,
        16#41 => 16#02
    }.

sy6970() ->
    #{
        device => sy6970,
        16#00 => 16#48,
        16#01 => 16#26,
        16#02 => 16#1D,
        16#03 => 16#1A,
        16#04 => 16#20,
        16#05 => 16#13,
        16#06 => 16#5E,
        16#07 => 16#9D,
        16#08 => 16#03,
        16#09 => 16#44,
        16#0A => 16#77,
        16#0B => 16#96,
        16#0C => 0,
        16#0D => 16#12,
        16#0E => 75,
        16#0F => 80,
        16#10 => 40,
        16#11 => 16#98,
        16#12 => 20,
        16#13 => 8,
        16#14 => 16#4C
    }.

model_detection_test() ->
    lists:foreach(
        fun({Model, Address, Registers}) ->
            Table = apowers_test_transport:start(#{Address => Registers}),
            try
                {ok, Pmic} = apowers:start_link(#{
                    transport => apowers_test_transport,
                    handle => Table,
                    retry_delay_ms => 0
                }),
                try
                    ?assertEqual({ok, Model}, apowers:model(Pmic)),
                    ?assertMatch({ok, #{chip := Model, address := Address}}, apowers:probe(Pmic))
                after
                    ok = apowers:stop(Pmic)
                end
            after
                ok = apowers_test_transport:stop(Table)
            end
        end,
        [
            {axp192, 16#34, axp192()},
            {axp202, 16#35, axp202()},
            {axp2101, 16#34, axp2101()},
            {bq25896, 16#6B, bq25896()},
            {bq27220, 16#55, bq27220()},
            {sy6970, 16#6A, sy6970()}
        ]
    ).

bq25896_explicit_address_auto_detection_uses_matching_probe_test() ->
    %% REG03 is charger control on BQ25896.  Giving it an AXP192-looking value
    %% must not make address-constrained discovery select the wrong backend.
    Registers = maps:put(16#03, 16#03, bq25896()),
    Table = apowers_test_transport:start(#{16#6B => Registers}),
    try
        {ok, Pmic} = apowers:start_link(#{
            transport => apowers_test_transport,
            handle => Table,
            model => auto,
            address => 16#6B,
            retry_delay_ms => 0
        }),
        try
            ?assertEqual({ok, bq25896}, apowers:model(Pmic)),
            ?assertEqual([], writes(apowers_test_transport:operations(Table)))
        after
            ok = apowers:stop(Pmic)
        end
    after
        ok = apowers_test_transport:stop(Table)
    end.

startup_is_non_destructive_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, Table) ->
        ?assertMatch({ok, #{model := axp192, rails := #{dcdc1 := _}}}, apowers:capabilities(Pmic)),
        ?assertEqual({ok, true}, apowers:capability(Pmic, coulomb_counter)),
        ?assertEqual([], writes(apowers_test_transport:operations(Table)))
    end).

bounded_retries_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, Table) ->
        ok = apowers_test_transport:fail_next_reads(Table, 16#34, 16#03, 2),
        ?assertMatch({ok, #{chip_id := 16#03}}, apowers:probe(Pmic)),
        Reads = [
            Operation
         || Operation = {read, 16#34, 16#03, 1} <-
                apowers_test_transport:operations(Table)
        ],
        ?assertEqual(4, length(Reads))
    end).

battery_absence_is_not_discharge_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, _Table) ->
        ?assertMatch(
            {ok, #{
                battery := absent,
                battery_current_direction := none,
                charger := no_battery
            }},
            apowers:status(Pmic)
        )
    end).

rail_validation_and_protection_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, Table) ->
        ?assertMatch(
            {error, {invalid_rail_voltage_mv, dcdc2, 2300, _}},
            apowers:configure_rails(Pmic, #{
                dcdc1 => #{voltage_mv => 3300},
                dcdc2 => #{voltage_mv => 2300}
            })
        ),
        RailWrites = [
            Operation
         || Operation = {write, _, Register, _} <-
                apowers_test_transport:operations(Table),
            Register =:= 16#23 orelse Register =:= 16#26
        ],
        ?assertEqual([], RailWrites),
        ?assertEqual(ok, apowers:set_protected_rails(Pmic, [dcdc3])),
        ?assertEqual(
            {error, {protected_rail, dcdc3}},
            apowers:configure_rails(Pmic, #{dcdc3 => #{enabled => false}})
        )
    end).

axp192_charger_and_counter_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, _Table) ->
        ?assertMatch(
            {error, {unsafe_charge_target_mv, 4360, _}},
            apowers:configure_charger(Pmic, #{target_mv => 4360})
        ),
        ?assertEqual(
            ok,
            apowers:configure_charger(Pmic, #{
                enabled => true,
                current_ma => 100,
                target_mv => 4100,
                precharge_timeout_min => 40,
                constant_current_timeout_hours => 8
            })
        ),
        ?assertMatch(
            {ok, #{enabled := true, current_ma := 100, target_mv := 4100}},
            apowers:charger(Pmic)
        ),
        ?assertEqual(ok, apowers:set_coulomb_counter_state(Pmic, running)),
        ?assertMatch({ok, #{state := running}}, apowers:coulomb_counter(Pmic))
    end).

axp192_tbeam_profile_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, _Table) ->
        ?assertEqual(ok, apowers_tbeam:configure(Pmic)),
        {ok, Rails} = apowers:rails(Pmic),
        ?assertMatch(#{enabled := true, voltage_mv := 3300}, maps:get(dcdc1, Rails)),
        ?assertEqual(false, maps:get(enabled, maps:get(dcdc2, Rails))),
        ?assertEqual({ok, [dcdc1, dcdc3]}, apowers:protected_rails(Pmic))
    end).

axp192_ldoio_and_sleep_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, Table) ->
        {ok, #{rails := RailCapabilities, features := Features}} = apowers:capabilities(Pmic),
        ?assert(maps:is_key(ldoio, RailCapabilities)),
        ?assert(lists:member(sleep, Features)),
        ?assertEqual(
            ok,
            apowers:configure_rails(Pmic, #{ldoio => #{enabled => true, voltage_mv => 3000}})
        ),
        ?assertEqual(16#02, apowers_test_transport:register(Table, 16#34, 16#90) band 16#07),
        ?assertEqual(16#C0, apowers_test_transport:register(Table, 16#34, 16#91) band 16#F0),
        ?assertEqual({ok, #{enabled => true, voltage_mv => 3000}}, apowers:rail(Pmic, ldoio)),
        ?assertEqual(ok, apowers:sleep(Pmic)),
        ?assertEqual(16#08, apowers_test_transport:register(Table, 16#34, 16#31) band 16#08)
    end).

axp202_vbus_encoding_test() ->
    with_pmic(16#35, axp202(), axp202, fun(Pmic, Table) ->
        ?assertMatch(
            {ok, #{current_limit_ma := 900, voltage_limit_mv := 4400}},
            apowers:vbus(Pmic)
        ),
        ?assertEqual(
            ok,
            apowers:configure_vbus(Pmic, #{
                current_limit_ma => 100,
                voltage_limit_mv => 4700,
                voltage_limit_enabled => true
            })
        ),
        ?assertEqual(16#7A, apowers_test_transport:register(Table, 16#35, 16#30) band 16#7B),
        ?assertEqual(ok, apowers:configure_vbus(Pmic, #{current_limit_ma => unlimited})),
        ?assertEqual(16#03, apowers_test_transport:register(Table, 16#35, 16#30) band 16#03)
    end).

axp202_rails_and_interrupts_test() ->
    with_pmic(16#35, axp202(), axp202, fun(Pmic, Table) ->
        ?assertEqual(
            ok,
            apowers:configure_rails(Pmic, #{
                dcdc2 => #{enabled => true, voltage_mv => 2275},
                ldo4 => #{enabled => true, voltage_mv => 2500},
                ldoio => #{enabled => true, voltage_mv => 3000}
            })
        ),
        ?assertEqual(16#3F, apowers_test_transport:register(Table, 16#35, 16#23) band 16#3F),
        ?assertEqual(ok, apowers:enable_interrupts(Pmic, [vbus_inserted, timer_timeout])),
        ok = apowers_test_transport:put_register(Table, 16#35, 16#48, 16#08),
        ok = apowers_test_transport:put_register(Table, 16#35, 16#4C, 16#80),
        ?assertEqual({ok, [vbus_inserted, timer_timeout]}, apowers:interrupt_status(Pmic))
    end).

axp202_ldo3_modes_test() ->
    with_pmic(16#35, axp202(), axp202, fun(Pmic, Table) ->
        {ok, #{rails := #{ldo3 := Ldo3Capabilities}}} = apowers:capabilities(Pmic),
        ?assertEqual([ldo, passthrough], maps:get(modes, Ldo3Capabilities)),
        ?assertEqual(
            {error, {invalid_rail_mode, ldo3, boost, [ldo, passthrough]}},
            apowers:configure_rails(Pmic, #{ldo3 => #{mode => boost}})
        ),
        ?assertEqual(
            {error, {rail_voltage_not_supported_in_mode, ldo3, passthrough}},
            apowers:configure_rails(Pmic, #{
                ldo3 => #{mode => passthrough, voltage_mv => 3300}
            })
        ),
        ?assertEqual(
            ok,
            apowers:configure_rails(Pmic, #{ldo3 => #{enabled => true, mode => passthrough}})
        ),
        ?assertEqual(16#E8, apowers_test_transport:register(Table, 16#35, 16#29)),
        ?assertMatch(
            {ok, #{enabled := true, mode := passthrough, source := vbus}}, apowers:rail(Pmic, ldo3)
        ),
        ?assertEqual(ok, apowers:configure_rails(Pmic, #{ldo3 => #{mode => ldo}})),
        ?assertEqual(16#68, apowers_test_transport:register(Table, 16#35, 16#29)),
        ?assertMatch(
            {ok, #{enabled := true, mode := ldo, voltage_mv := 3300}}, apowers:rail(Pmic, ldo3)
        )
    end).

axp202_sleep_test() ->
    with_pmic(16#35, axp202(), axp202, fun(Pmic, Table) ->
        {ok, #{features := Features}} = apowers:capabilities(Pmic),
        ?assert(lists:member(sleep, Features)),
        ?assertEqual(ok, apowers:sleep(Pmic)),
        ?assertEqual(16#08, apowers_test_transport:register(Table, 16#35, 16#31) band 16#08)
    end).

axp19x_ts_measurement_test() ->
    lists:foreach(
        fun({Address, Registers, Model}) ->
            with_pmic(Address, Registers, Model, fun(Pmic, _Table) ->
                {ok, #{measurements := MeasurementCapabilities}} = apowers:capabilities(Pmic),
                ?assert(lists:member(ts, MeasurementCapabilities)),
                ?assertEqual(
                    {ok, #{raw => 16#ABC, microvolts => 2198400}},
                    apowers:measurement(Pmic, ts)
                ),
                ?assertMatch(
                    {ok, #{ts := #{raw := 16#ABC, microvolts := 2198400}}},
                    apowers:measurements(Pmic)
                )
            end)
        end,
        [{16#34, axp192(), axp192}, {16#35, axp202(), axp202}]
    ).

axp19x_partial_write_reporting_test() ->
    with_pmic(16#34, (axp192())#{16#90 := 0}, axp192, fun(Pmic, Table) ->
        ok = apowers_test_transport:fail_next_writes(Table, 16#34, 16#90, 3),
        assert_incomplete(
            rails,
            [{voltage_mv, ldoio, 3000}],
            {enabled, ldoio, true},
            apowers:configure_rails(Pmic, #{ldoio => #{enabled => true, voltage_mv => 3000}})
        )
    end),
    with_pmic(16#34, axp192(), axp192, fun(Pmic, Table) ->
        ok = apowers_test_transport:fail_next_writes(Table, 16#34, 16#34, 3),
        assert_incomplete(
            charger,
            [charger_control_disabled],
            charger_timing,
            apowers:configure_charger(Pmic, #{
                current_ma => 100, target_mv => 4100, precharge_timeout_min => 50
            })
        )
    end),
    with_pmic(16#34, axp192(), axp192, fun(Pmic, Table) ->
        ok = apowers_test_transport:fail_next_writes(Table, 16#34, 16#83, 3),
        assert_incomplete(
            adc,
            [adc_channels_primary],
            adc_channels_secondary,
            apowers:configure_adc(Pmic, #{channels => [battery_voltage]})
        )
    end),
    with_pmic(16#34, axp192(), axp192, fun(Pmic, Table) ->
        ok = apowers_test_transport:fail_next_writes(Table, 16#34, 16#32, 3),
        assert_incomplete(
            power,
            [power_down_voltage],
            battery_detection,
            apowers:configure_power(Pmic, #{
                power_down_voltage_mv => 3000, battery_detection_enabled => false
            })
        )
    end).

axp19x_power_key_policy_test() ->
    lists:foreach(
        fun({Address, Registers, Model}) ->
            with_pmic(Address, Registers, Model, fun(Pmic, Table) ->
                {ok, Capabilities} = apowers:capability(Pmic, power_key),
                ?assertEqual(true, maps:get(long_press_power_off_enabled, Capabilities)),
                ?assertMatch(
                    {ok, #{
                        power_on_press_ms := 1000,
                        power_off_press_ms := 8000,
                        long_press_irq_ms := 1500,
                        long_press_power_off_enabled := true
                    }},
                    apowers:power_key_policy(Pmic)
                ),
                ?assertEqual(
                    ok,
                    apowers:configure_power_key(Pmic, #{
                        power_on_press_ms => 512,
                        power_off_press_ms => 10000,
                        long_press_irq_ms => 2500,
                        long_press_power_off_enabled => false
                    })
                ),
                ?assertEqual(16#73, apowers_test_transport:register(Table, Address, 16#36)),
                WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
                ?assertMatch(
                    {error, {invalid_option, power_on_press_ms, 129, _}},
                    apowers:configure_power_key(Pmic, #{power_on_press_ms => 129})
                ),
                ?assertEqual(
                    WritesBeforeInvalid, writes(apowers_test_transport:operations(Table))
                )
            end)
        end,
        [{16#34, axp192(), axp192}, {16#35, axp202(), axp202}]
    ).

axp19x_charging_led_test() ->
    lists:foreach(
        fun({Address, Registers, Model}) ->
            with_pmic(Address, Registers, Model, fun(Pmic, Table) ->
                ?assertEqual(
                    {ok, #{modes => [charger, off, blink_1hz, blink_4hz, on]}},
                    apowers:capability(Pmic, charging_led)
                ),
                ?assertMatch({ok, #{mode := charger}}, apowers:charging_led(Pmic)),
                ?assertEqual(
                    ok, apowers:configure_charging_led(Pmic, #{mode => blink_4hz})
                ),
                ?assertEqual(16#6E, apowers_test_transport:register(Table, Address, 16#32)),
                ?assertMatch({ok, #{mode := blink_4hz}}, apowers:charging_led(Pmic)),
                ?assertEqual(ok, apowers:configure_charging_led(Pmic, #{mode => charger})),
                ?assertEqual(16#66, apowers_test_transport:register(Table, Address, 16#32))
            end)
        end,
        [{16#34, axp192(), axp192}, {16#35, axp202(), axp202}]
    ).

axp19x_timer_test() ->
    lists:foreach(
        fun({Address, Registers, Model}) ->
            with_pmic(Address, Registers, Model, fun(Pmic, Table) ->
                ?assertMatch(
                    {ok, #{enabled := true, expired := true, timeout_minutes := 5}},
                    apowers:timer(Pmic)
                ),
                ?assertEqual(ok, apowers:clear_timer_flag(Pmic)),
                ?assertEqual(5, apowers_test_transport:register(Table, Address, 16#8A)),
                ?assertEqual(ok, apowers:configure_timer(Pmic, #{timeout_minutes => 10})),
                ?assertMatch(
                    {ok, #{enabled := true, expired := false, timeout_minutes := 10}},
                    apowers:timer(Pmic)
                ),
                ?assertEqual(
                    ok, apowers:configure_timer(Pmic, #{timeout_minutes => disabled})
                ),
                ?assertMatch(
                    {ok, #{enabled := false, timeout_minutes := disabled}}, apowers:timer(Pmic)
                ),
                ?assertEqual(
                    {error, {invalid_timer_timeout_minutes, 0}},
                    apowers:configure_timer(Pmic, #{timeout_minutes => 0})
                )
            end)
        end,
        [{16#34, axp192(), axp192}, {16#35, axp202(), axp202}]
    ).

axp19x_backup_charger_test() ->
    lists:foreach(
        fun({Address, Registers, Model}) ->
            with_pmic(Address, Registers, Model, fun(Pmic, Table) ->
                ?assertMatch(
                    {ok, #{enabled := false, target_mv := 3000, current_ua := 200}},
                    apowers:backup_charger(Pmic)
                ),
                ?assertEqual(
                    ok,
                    apowers:configure_backup_charger(Pmic, #{
                        enabled => true, target_mv => 3100, current_ua => 400
                    })
                ),
                ?assertEqual(16#83, apowers_test_transport:register(Table, Address, 16#35)),
                ?assertMatch(
                    {ok, #{enabled := true, target_mv := 3100, current_ua := 400}},
                    apowers:backup_charger(Pmic)
                ),
                ?assertMatch(
                    {error, {invalid_option, target_mv, 3200, _}},
                    apowers:configure_backup_charger(Pmic, #{target_mv => 3200})
                )
            end)
        end,
        [{16#34, axp192(), axp192}, {16#35, axp202(), axp202}]
    ).

axp192_dcdc_work_mode_and_ramp_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, Table) ->
        {ok, #{rails := #{dcdc2 := Capabilities}}} = apowers:capabilities(Pmic),
        ?assertEqual([automatic, pwm], maps:get(work_modes, Capabilities)),
        ?assertMatch(
            {ok, #{
                work_mode := automatic,
                voltage_ramp := #{
                    enabled := false, microvolts_per_microsecond := 1600
                }
            }},
            apowers:rail(Pmic, dcdc2)
        ),
        ?assertEqual(
            ok,
            apowers:configure_rails(Pmic, #{
                dcdc1 => #{work_mode => pwm},
                dcdc2 => #{
                    work_mode => pwm,
                    voltage_ramp => #{
                        enabled => true, microvolts_per_microsecond => 800
                    }
                }
            })
        ),
        ?assertEqual(16#0C, apowers_test_transport:register(Table, 16#34, 16#80) band 16#0E),
        ?assertEqual(16#05, apowers_test_transport:register(Table, 16#34, 16#25) band 16#05),
        ?assertMatch(
            {ok, #{
                work_mode := pwm,
                voltage_ramp := #{enabled := true, microvolts_per_microsecond := 800}
            }},
            apowers:rail(Pmic, dcdc2)
        ),
        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertMatch(
            {error, {invalid_voltage_ramp_rate, dcdc2, 1200, [800, 1600]}},
            apowers:configure_rails(Pmic, #{
                dcdc2 => #{voltage_ramp => #{microvolts_per_microsecond => 1200}}
            })
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table)))
    end).

axp202_dcdc_work_mode_test() ->
    with_pmic(16#35, axp202(), axp202, fun(Pmic, Table) ->
        ?assertEqual(
            ok,
            apowers:configure_rails(Pmic, #{
                dcdc2 => #{work_mode => pwm}, dcdc3 => #{work_mode => pwm}
            })
        ),
        ?assertEqual(16#06, apowers_test_transport:register(Table, 16#35, 16#80) band 16#06),
        ?assertMatch({ok, #{work_mode := pwm}}, apowers:rail(Pmic, dcdc3)),
        ?assertEqual(
            {error, {unknown_rail_options, dcdc2, [voltage_ramp]}},
            apowers:configure_rails(Pmic, #{
                dcdc2 => #{voltage_ramp => #{enabled => true}}
            })
        )
    end).

axp19x_scratch_buffer_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, Table) ->
        ?assertEqual({ok, #{size_bytes => 6}}, apowers:capability(Pmic, scratch_buffer)),
        ?assertEqual({ok, <<1, 2, 3, 4, 5, 6>>}, apowers:scratch_buffer(Pmic)),
        ?assertEqual({ok, <<3, 4, 5>>}, apowers:read_scratch_buffer(Pmic, 2, 3)),
        ?assertEqual(ok, apowers:write_scratch_buffer(Pmic, 1, <<16#AA, 16#BB>>)),
        ?assertEqual({ok, <<16#AA, 16#BB>>}, apowers:read_scratch_buffer(Pmic, 1, 2)),
        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertEqual(
            {error, {invalid_scratch_buffer_range, 5, 2, 6}},
            apowers:read_scratch_buffer(Pmic, 5, 2)
        ),
        ?assertEqual(
            {error, {invalid_scratch_buffer_data, [1, 2]}},
            apowers:write_scratch_buffer(Pmic, 0, [1, 2])
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table)))
    end),
    with_pmic(16#35, axp202(), axp202, fun(Pmic, _Table) ->
        ?assertEqual(
            {ok, <<0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11>>},
            apowers:scratch_buffer(Pmic)
        ),
        ?assertEqual(ok, apowers:write_scratch_buffer(Pmic, 10, <<16#CC, 16#DD>>)),
        ?assertEqual({ok, <<16#CC, 16#DD>>}, apowers:read_scratch_buffer(Pmic, 10, 2))
    end).

axp19x_scratch_buffer_partial_write_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, Table) ->
        ok = apowers_test_transport:fail_next_writes(Table, 16#34, 16#09, 3),
        assert_incomplete(
            scratch_buffer,
            [{write_byte, 2}],
            {write_byte, 3},
            apowers:write_scratch_buffer(Pmic, 2, <<16#AA, 16#BB>>)
        ),
        ?assertEqual(16#AA, apowers_test_transport:register(Table, 16#34, 16#08)),
        ?assertEqual(4, apowers_test_transport:register(Table, 16#34, 16#09))
    end).

axp192_gpio_digital_io_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, Table) ->
        {ok, GpioCapabilities} = apowers:capability(Pmic, gpio),
        ?assertMatch(
            #{pins := #{gpio0 := #{shared_with := [ldoio]}, gpio5 := #{modes := _}}},
            GpioCapabilities
        ),
        ?assertMatch({ok, #{pins := [gpio1, gpio2]}}, apowers:capability(Pmic, pwm)),
        ?assertMatch(
            {ok, #{mode := ldo}},
            apowers:gpio(Pmic, gpio0)
        ),

        ?assertEqual(
            ok,
            apowers:configure_gpio(Pmic, gpio0, #{mode => input, pull => down})
        ),
        ?assertEqual(16#01, apowers_test_transport:register(Table, 16#34, 16#90)),
        ?assertEqual(16#01, apowers_test_transport:register(Table, 16#34, 16#97)),
        ?assertEqual(0, apowers_test_transport:register(Table, 16#34, 16#83) band 16#08),
        ?assertMatch(
            {ok, #{mode := input, pull := down, input_level := high}},
            apowers:gpio(Pmic, gpio0)
        ),

        ?assertEqual(
            ok,
            apowers:configure_gpio(Pmic, gpio0, #{mode => open_drain})
        ),
        ?assertEqual(16#01, apowers_test_transport:register(Table, 16#34, 16#94) band 1),
        ?assertMatch(
            {ok, #{mode := open_drain, output := high_impedance}},
            apowers:gpio(Pmic, gpio0)
        ),
        ?assertEqual(ok, apowers:set_gpio_output(Pmic, gpio0, low)),
        ?assertEqual(0, apowers_test_transport:register(Table, 16#34, 16#94) band 1),

        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertEqual(
            {error, {unsupported, {gpio_pull, gpio4}}},
            apowers:configure_gpio(Pmic, gpio4, #{mode => input, pull => down})
        ),
        ?assertEqual(
            {error, {gpio_not_open_drain, gpio1, input}},
            apowers:set_gpio_output(Pmic, gpio1, low)
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table)))
    end).

axp192_gpio_adc_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, Table) ->
        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertMatch(
            {error, {invalid_gpio_adc_range, gpio3, _, _}},
            apowers:configure_gpio(Pmic, gpio3, #{
                mode => adc, input_range_microvolts => {0, 3300000}
            })
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table))),

        ok = apowers_test_transport:fail_next_writes(Table, 16#34, 16#95, 3),
        assert_incomplete(
            gpio,
            [set_adc_input_range, enable_adc],
            set_mode,
            apowers:configure_gpio(Pmic, gpio3, #{
                mode => adc, input_range_microvolts => {700000, 2747500}
            })
        ),

        ?assertEqual(
            ok,
            apowers:configure_gpio(Pmic, gpio3, #{
                mode => adc, input_range_microvolts => {700000, 2747500}
            })
        ),
        ?assertEqual(16#83, apowers_test_transport:register(Table, 16#34, 16#95) band 16#83),
        ?assertEqual(16#01, apowers_test_transport:register(Table, 16#34, 16#83) band 16#01),
        ?assertEqual(16#08, apowers_test_transport:register(Table, 16#34, 16#85) band 16#08),
        ?assertEqual(
            {ok, #{
                raw => 16#ABC,
                microvolts => 2074000,
                input_range_microvolts => {700000, 2747500}
            }},
            apowers:gpio_adc(Pmic, gpio3)
        ),

        ?assertEqual(ok, apowers:configure_gpio(Pmic, gpio3, #{mode => input})),
        ?assertEqual(
            {error, {gpio_adc_not_enabled, gpio3, input}},
            apowers:gpio_adc(Pmic, gpio3)
        ),
        ?assertEqual(
            {error, {unsupported, {gpio_adc, gpio4}}}, apowers:gpio_adc(Pmic, gpio4)
        )
    end).

axp192_pwm_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, Table) ->
        ?assertEqual(
            ok,
            apowers:configure_pwm(Pmic, gpio1, #{
                clock_divider => 10, period_ticks => 100, active_ticks => 25
            })
        ),
        ?assertEqual(9, apowers_test_transport:register(Table, 16#34, 16#98)),
        ?assertEqual(100, apowers_test_transport:register(Table, 16#34, 16#99)),
        ?assertEqual(25, apowers_test_transport:register(Table, 16#34, 16#9A)),
        ?assertEqual(2, apowers_test_transport:register(Table, 16#34, 16#92) band 7),
        ?assertEqual(0, apowers_test_transport:register(Table, 16#34, 16#83) band 4),
        ?assertMatch(
            {ok, #{
                enabled := true,
                clock_divider := 10,
                period_ticks := 100,
                active_ticks := 25,
                frequency_hz := 2250,
                duty_per_mille := 250
            }},
            apowers:pwm(Pmic, gpio1)
        ),

        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertEqual(
            {error, {invalid_pwm_active_ticks, gpio1, 101, {0, 100}}},
            apowers:configure_pwm(Pmic, gpio1, #{
                clock_divider => 10, period_ticks => 100, active_ticks => 101
            })
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table))),
        ?assertEqual(
            {error, {invalid_pwm_clock_divider, gpio1, 0, {1, 256}}},
            apowers:configure_pwm(Pmic, gpio1, #{
                clock_divider => 0, period_ticks => 100, active_ticks => 25
            })
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table))),
        ?assertEqual(
            {error, {unsupported_pwm_pin, gpio0}},
            apowers:configure_pwm(Pmic, gpio0, #{
                clock_divider => 1, period_ticks => 1, active_ticks => 0
            })
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table))),

        ?assertEqual(
            ok,
            apowers:configure_pwm(Pmic, gpio2, #{
                clock_divider => 256, period_ticks => 255, active_ticks => 255
            })
        ),
        ?assertMatch(
            {ok, #{frequency_hz := 34, duty_per_mille := 1000}},
            apowers:pwm(Pmic, gpio2)
        ),

        ok = apowers_test_transport:fail_next_writes(Table, 16#34, 16#99, 3),
        assert_incomplete(
            pwm,
            [clock_divider],
            period_ticks,
            apowers:configure_pwm(Pmic, gpio1, #{
                clock_divider => 20, period_ticks => 80, active_ticks => 20
            })
        ),
        ?assertEqual(ok, apowers:configure_gpio(Pmic, gpio1, #{mode => input})),
        ?assertMatch({ok, #{enabled := false}}, apowers:pwm(Pmic, gpio1))
    end).

gpio_is_capability_gated_test() ->
    lists:foreach(
        fun({Model, Address, Registers}) ->
            with_pmic(Address, Registers, Model, fun(Pmic, _Table) ->
                ?assertEqual({error, {unsupported, gpio}}, apowers:gpio(Pmic, gpio0)),
                ?assertEqual(
                    {error, {unsupported, pwm}},
                    apowers:configure_pwm(Pmic, gpio1, #{
                        clock_divider => 1, period_ticks => 1, active_ticks => 0
                    })
                )
            end)
        end,
        [{axp202, 16#35, axp202()}, {axp2101, 16#34, axp2101()}]
    ).

axp2101_batfet_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        ?assertMatch(
            {ok, #{batfet_connection := connected}}, apowers:status(Pmic)
        ),
        ?assertEqual(
            {ok, #{
                connection => connected,
                power_off_on_battery_enabled => false,
                raw => #{status => 16#28, control => 0}
            }},
            apowers:batfet(Pmic)
        ),
        ?assertEqual(
            ok,
            apowers:configure_batfet(Pmic, #{power_off_on_battery_enabled => true})
        ),
        ?assertEqual(16#08, apowers_test_transport:register(Table, 16#34, 16#12)),
        ?assertMatch(
            {ok, #{power_off_on_battery_enabled := true}}, apowers:batfet(Pmic)
        ),

        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertEqual(
            {error, {invalid_batfet_power_off_on_battery_enabled, enabled}},
            apowers:configure_batfet(Pmic, #{power_off_on_battery_enabled => enabled})
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table))),

        ok = apowers_test_transport:put_register(Table, 16#34, 16#00, 16#38),
        ?assertMatch({ok, #{connection := disconnected}}, apowers:batfet(Pmic))
    end).

batfet_is_capability_gated_test() ->
    lists:foreach(
        fun({Model, Address, Registers}) ->
            with_pmic(Address, Registers, Model, fun(Pmic, _Table) ->
                ?assertEqual({error, {unsupported, batfet}}, apowers:batfet(Pmic)),
                ?assertEqual(
                    {error, {unsupported, batfet}},
                    apowers:configure_batfet(Pmic, #{power_off_on_battery_enabled => true})
                )
            end)
        end,
        [{axp192, 16#34, axp192()}, {axp202, 16#35, axp202()}]
    ).

axp2101_watchdog_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        ?assertEqual(
            {ok, #{
                enabled => false,
                timeout_seconds => 64,
                action => interrupt_only,
                raw => #{enable => 16#02, control => 16#06}
            }},
            apowers:watchdog(Pmic)
        ),
        ?assertEqual(
            ok,
            apowers:configure_watchdog(Pmic, #{
                enabled => true,
                timeout_seconds => 8,
                action => interrupt_and_system_reset
            })
        ),
        ?assertEqual(16#03, apowers_test_transport:register(Table, 16#34, 16#18)),
        ?assertEqual(16#13, apowers_test_transport:register(Table, 16#34, 16#19)),
        ?assertEqual(ok, apowers:feed_watchdog(Pmic)),
        ?assertEqual(16#13, apowers_test_transport:register(Table, 16#34, 16#19)),

        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertMatch(
            {error, {invalid_value, timeout_seconds, 3, _}},
            apowers:configure_watchdog(Pmic, #{timeout_seconds => 3})
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table))),

        ?assertEqual(ok, apowers:configure_watchdog(Pmic, #{enabled => false})),
        ?assertEqual({error, watchdog_disabled}, apowers:feed_watchdog(Pmic)),
        ok = apowers_test_transport:fail_next_writes(Table, 16#34, 16#18, 3),
        assert_incomplete(
            watchdog,
            [settings],
            {enabled, true},
            apowers:configure_watchdog(Pmic, #{
                enabled => true,
                timeout_seconds => 128,
                action => interrupt_reset_and_power_cycle_outputs
            })
        )
    end).

watchdog_is_capability_gated_test() ->
    lists:foreach(
        fun({Model, Address, Registers}) ->
            with_pmic(Address, Registers, Model, fun(Pmic, _Table) ->
                ?assertEqual({error, {unsupported, watchdog}}, apowers:watchdog(Pmic)),
                ?assertEqual(
                    {error, {unsupported, watchdog}},
                    apowers:configure_watchdog(Pmic, #{enabled => false})
                ),
                ?assertEqual(
                    {error, {unsupported, watchdog}}, apowers:feed_watchdog(Pmic)
                )
            end)
        end,
        [{axp192, 16#34, axp192()}, {axp202, 16#35, axp202()}]
    ).

axp2101_power_state_actions_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        ?assertEqual({ok, true}, apowers:capability(Pmic, reset)),
        ?assertEqual({ok, true}, apowers:capability(Pmic, wakeup)),
        ?assertEqual({ok, true}, apowers:capability(Pmic, disable_sleep)),

        ok = apowers_test_transport:put_register(Table, 16#34, 16#26, 16#01),
        ?assertEqual(ok, apowers:disable_sleep(Pmic)),
        ?assertEqual(0, apowers_test_transport:register(Table, 16#34, 16#26) band 1),
        ?assertEqual(ok, apowers:wakeup(Pmic)),
        ?assertEqual(16#02, apowers_test_transport:register(Table, 16#34, 16#26) band 2),

        ?assertEqual(ok, apowers:reset(Pmic)),
        ?assertEqual(0, apowers_test_transport:register(Table, 16#34, 16#10) band 2),
        ?assert(
            lists:member(
                {write, 16#34, 16#10, 16#02}, apowers_test_transport:operations(Table)
            )
        ),

        ok = apowers_test_transport:put_register(Table, 16#34, 16#01, 16#10),
        ?assertMatch(
            {ok, #{battery_current_direction := idle, power_on := true}},
            apowers:status(Pmic)
        )
    end).

axp2101_power_state_actions_are_capability_gated_test() ->
    lists:foreach(
        fun({Model, Address, Registers}) ->
            with_pmic(Address, Registers, Model, fun(Pmic, _Table) ->
                ?assertEqual({error, {unsupported, reset}}, apowers:reset(Pmic)),
                ?assertEqual({error, {unsupported, wakeup}}, apowers:wakeup(Pmic)),
                ?assertEqual(
                    {error, {unsupported, disable_sleep}}, apowers:disable_sleep(Pmic)
                )
            end)
        end,
        [{axp192, 16#34, axp192()}, {axp202, 16#35, axp202()}]
    ).

axp2101_battery_thresholds_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        ?assertEqual(
            {ok, #{warning_percent => 15, shutdown_percent => 1, raw => 16#A1}},
            apowers:battery_thresholds(Pmic)
        ),
        ?assertEqual(
            ok,
            apowers:configure_battery_thresholds(Pmic, #{warning_percent => 20})
        ),
        ?assertEqual(16#F1, apowers_test_transport:register(Table, 16#34, 16#1A)),
        ?assertEqual(
            ok,
            apowers:configure_battery_thresholds(Pmic, #{shutdown_percent => 0})
        ),
        ?assertEqual(16#F0, apowers_test_transport:register(Table, 16#34, 16#1A)),

        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertMatch(
            {error, {invalid_value, warning_percent, 21, _}},
            apowers:configure_battery_thresholds(Pmic, #{warning_percent => 21})
        ),
        ?assertMatch(
            {error, {invalid_value, shutdown_percent, 16, _}},
            apowers:configure_battery_thresholds(Pmic, #{shutdown_percent => 16})
        ),
        ?assertEqual(
            {error, {invalid_battery_threshold_order, 5, 5}},
            apowers:configure_battery_thresholds(Pmic, #{
                warning_percent => 5, shutdown_percent => 5
            })
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table)))
    end).

battery_thresholds_are_capability_gated_test() ->
    lists:foreach(
        fun({Model, Address, Registers}) ->
            with_pmic(Address, Registers, Model, fun(Pmic, _Table) ->
                ?assertEqual(
                    {error, {unsupported, battery_thresholds}},
                    apowers:battery_thresholds(Pmic)
                ),
                ?assertEqual(
                    {error, {unsupported, battery_thresholds}},
                    apowers:configure_battery_thresholds(Pmic, #{warning_percent => 10})
                )
            end)
        end,
        [{axp192, 16#34, axp192()}, {axp202, 16#35, axp202()}]
    ).

axp2101_backup_charger_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        ?assertMatch(
            {ok, #{target_mv := #{ranges := [{2600, 3300, 100}]}}},
            apowers:capability(Pmic, backup_charger)
        ),
        ?assertEqual(
            {ok, #{
                enabled => false,
                target_mv => 2900,
                raw => #{control => 16#02, voltage => 16#03}
            }},
            apowers:backup_charger(Pmic)
        ),
        ?assertEqual(
            ok,
            apowers:configure_backup_charger(Pmic, #{enabled => true, target_mv => 3100})
        ),
        ?assertEqual(16#06, apowers_test_transport:register(Table, 16#34, 16#18)),
        ?assertEqual(16#05, apowers_test_transport:register(Table, 16#34, 16#6A)),

        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertEqual(
            {error, {unknown_backup_charger_options, [current_ua]}},
            apowers:configure_backup_charger(Pmic, #{current_ua => 100})
        ),
        ?assertMatch(
            {error, {invalid_value, target_mv, 3150, _}},
            apowers:configure_backup_charger(Pmic, #{target_mv => 3150})
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table))),

        ok = apowers_test_transport:fail_next_writes(Table, 16#34, 16#6A, 3),
        assert_incomplete(
            backup_charger,
            [charger_disabled],
            target_voltage,
            apowers:configure_backup_charger(Pmic, #{target_mv => 3200})
        )
    end).

axp2101_rails_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        {ok, #{rails := Capabilities}} = apowers:capabilities(Pmic),
        ?assertEqual(14, map_size(Capabilities)),
        ?assertMatch(
            #{dcdc1 := #{work_modes := [automatic, pwm]}, dcdc2 := #{voltage_ramp := _}},
            Capabilities
        ),
        ?assertEqual(
            ok,
            apowers:configure_rails(Pmic, #{
                dcdc2 => #{
                    enabled => true,
                    voltage_mv => 1220,
                    work_mode => pwm,
                    voltage_ramp => #{enabled => true}
                },
                dcdc3 => #{enabled => true, voltage_mv => 3300},
                dcdc5 => #{enabled => true, voltage_mv => 1200},
                aldo2 => #{enabled => true, voltage_mv => 3300}
            })
        ),
        ?assertEqual(71, apowers_test_transport:register(Table, 16#34, 16#83) band 16#7F),
        ?assertEqual(16#80, apowers_test_transport:register(Table, 16#34, 16#83) band 16#80),
        ?assertEqual(16#08, apowers_test_transport:register(Table, 16#34, 16#81) band 16#08),
        ?assertEqual(105, apowers_test_transport:register(Table, 16#34, 16#84) band 16#7F),
        ?assertEqual(16#19, apowers_test_transport:register(Table, 16#34, 16#86) band 16#1F),
        ?assertMatch(
            {ok, #{work_mode := pwm, voltage_ramp := #{enabled := true}}},
            apowers:rail(Pmic, dcdc2)
        ),
        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertMatch(
            {error, {unknown_rail_options, dcdc4, [voltage_ramp]}},
            apowers:configure_rails(Pmic, #{dcdc4 => #{voltage_ramp => #{enabled => true}}})
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table)))
    end).

axp2101_dcdc_policy_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        ?assertMatch(
            {ok, #{
                forced_ccm_enabled := false,
                voltage_ramp_step_nanoseconds := 15625,
                output_discharge_enabled := false,
                over_voltage_shutdown_enabled := true,
                under_voltage_shutdown := #{
                    dcdc1 := true,
                    dcdc2 := true,
                    dcdc3 := true,
                    dcdc4 := true,
                    dcdc5 := true
                },
                under_voltage_debounce_microseconds := 60
            }},
            apowers:dcdc_policy(Pmic)
        ),
        ?assertEqual(
            ok,
            apowers:configure_dcdc_policy(Pmic, #{
                forced_ccm_enabled => true,
                voltage_ramp_step_nanoseconds => 31250,
                output_discharge_enabled => true,
                over_voltage_shutdown_enabled => false,
                under_voltage_shutdown => #{dcdc3 => false},
                under_voltage_debounce_microseconds => 240
            })
        ),
        ?assertEqual(16#20, apowers_test_transport:register(Table, 16#34, 16#10)),
        ?assertEqual(16#1B, apowers_test_transport:register(Table, 16#34, 16#23)),
        ?assertEqual(16#65, apowers_test_transport:register(Table, 16#34, 16#80)),
        ?assertEqual(16#03, apowers_test_transport:register(Table, 16#34, 16#81)),
        ?assertMatch(
            {ok, #{
                forced_ccm_enabled := true,
                voltage_ramp_step_nanoseconds := 31250,
                output_discharge_enabled := true,
                over_voltage_shutdown_enabled := false,
                under_voltage_shutdown := #{dcdc3 := false},
                under_voltage_debounce_microseconds := 240
            }},
            apowers:dcdc_policy(Pmic)
        ),

        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertEqual(
            {error, {unknown_dcdc_under_voltage_rails, [ldo2]}},
            apowers:configure_dcdc_policy(Pmic, #{
                under_voltage_shutdown => #{ldo2 => true}
            })
        ),
        ?assertMatch(
            {error, {invalid_value, voltage_ramp_step_nanoseconds, 20000, _}},
            apowers:configure_dcdc_policy(Pmic, #{voltage_ramp_step_nanoseconds => 20000})
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table))),

        ok = apowers_test_transport:fail_next_writes(Table, 16#34, 16#23, 3),
        assert_incomplete(
            dcdc_policy,
            [output_discharge],
            voltage_fault,
            apowers:configure_dcdc_policy(Pmic, #{
                output_discharge_enabled => false,
                over_voltage_shutdown_enabled => true
            })
        )
    end).

dcdc_policy_is_capability_gated_test() ->
    lists:foreach(
        fun({Model, Address, Registers}) ->
            with_pmic(Address, Registers, Model, fun(Pmic, _Table) ->
                ?assertEqual(
                    {error, {unsupported, dcdc_policy}}, apowers:dcdc_policy(Pmic)
                ),
                ?assertEqual(
                    {error, {unsupported, dcdc_policy}},
                    apowers:configure_dcdc_policy(Pmic, #{forced_ccm_enabled => true})
                )
            end)
        end,
        [{axp192, 16#34, axp192()}, {axp202, 16#35, axp202()}]
    ).

axp2101_charger_and_vbus_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        ?assertMatch(
            {error, {unsafe_charge_target_mv, 4350, _}},
            apowers:configure_charger(Pmic, #{target_mv => 4350})
        ),
        ?assertEqual(
            ok,
            apowers:configure_charger(Pmic, #{
                current_ma => 200,
                target_mv => 4200,
                precharge_current_ma => 75,
                termination_current_ma => 50,
                thermal_regulation_celsius => 80,
                vsys_dpm_mv => 4400
            })
        ),
        ?assertMatch(
            {ok, #{
                current_ma := 200,
                target_mv := 4200,
                precharge_current_ma := 75,
                termination_current_ma := 50,
                thermal_regulation_celsius := 80,
                vsys_dpm_mv := 4400
            }},
            apowers:charger(Pmic)
        ),
        ?assertEqual(16#01, apowers_test_transport:register(Table, 16#34, 16#65)),
        ?assertEqual(16#30, apowers_test_transport:register(Table, 16#34, 16#14)),
        WritesBeforeInvalidThermal = writes(apowers_test_transport:operations(Table)),
        ?assertMatch(
            {error, {invalid_value, thermal_regulation_celsius, 70, _}},
            apowers:configure_charger(Pmic, #{thermal_regulation_celsius => 70})
        ),
        ?assertMatch(
            {error, {invalid_value, vsys_dpm_mv, 4350, _}},
            apowers:configure_charger(Pmic, #{vsys_dpm_mv => 4350})
        ),
        ?assertEqual(
            WritesBeforeInvalidThermal, writes(apowers_test_transport:operations(Table))
        ),
        ?assertEqual(
            ok,
            apowers:configure_vbus(Pmic, #{
                current_limit_ma => 1500,
                voltage_limit_mv => 4360
            })
        ),
        ?assertMatch(
            {ok, #{current_limit_ma := 1500, voltage_limit_mv := 4360}},
            apowers:vbus(Pmic)
        )
    end).

axp2101_measurements_and_unsupported_counter_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, _Table) ->
        ?assertMatch(
            {ok, #{
                battery := #{voltage_mv := 3800, percent := 75},
                vbus := #{voltage_mv := 5000},
                system := #{voltage_mv := 3300},
                temperature := #{millicelsius := 22000}
            }},
            apowers:measurements(Pmic)
        ),
        ?assertEqual({error, {unsupported, coulomb_counter}}, apowers:coulomb_counter(Pmic)),
        ?assertEqual(
            {error, {unsupported_measurement, battery_current}},
            apowers:measurement(Pmic, battery_current)
        )
    end).

axp2101_adc_sleep_and_interrupt_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        {ok, #{channels := SupportedChannels}} = apowers:capability(Pmic, adc),
        ?assertNot(lists:member(general_adc, SupportedChannels)),
        ?assertEqual(
            {error, {unsupported_adc_channel, general_adc}},
            apowers:configure_adc(Pmic, #{channels => [general_adc]})
        ),
        ?assertEqual(ok, apowers:configure_adc(Pmic, #{channels => all})),
        {ok, #{channels := Channels}} = apowers:adc(Pmic),
        ?assert(lists:member(battery_voltage, Channels)),
        ?assert(lists:member(temperature, Channels)),
        ?assertNot(lists:member(ts, Channels)),
        ?assertEqual(ok, apowers:enable_interrupts(Pmic, [power_key_short, charging_finished])),
        ok = apowers_test_transport:put_register(Table, 16#34, 16#49, 16#08),
        ok = apowers_test_transport:put_register(Table, 16#34, 16#4A, 16#10),
        ?assertEqual({ok, [power_key_short, charging_finished]}, apowers:interrupt_status(Pmic)),
        ?assertEqual(ok, apowers:sleep(Pmic)),
        ?assertEqual(1, apowers_test_transport:register(Table, 16#34, 16#26) band 1)
    end).

axp2101_partial_write_reporting_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        ok = apowers_test_transport:fail_next_writes(Table, 16#34, 16#80, 3),
        assert_incomplete(
            rails,
            [{voltage_mv, dcdc2, 1200}],
            {enabled, dcdc2, true},
            apowers:configure_rails(Pmic, #{dcdc2 => #{enabled => true, voltage_mv => 1200}})
        )
    end),
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        ok = apowers_test_transport:fail_next_writes(Table, 16#34, 16#62, 3),
        assert_incomplete(
            charger,
            [charger_control_disabled],
            charge_current,
            apowers:configure_charger(Pmic, #{current_ma => 200, target_mv => 4200})
        )
    end),
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        ok = apowers_test_transport:fail_next_writes(Table, 16#34, 16#68, 3),
        assert_incomplete(
            power,
            [power_down_voltage_mv],
            battery_detection_enabled,
            apowers:configure_power(Pmic, #{
                power_down_voltage_mv => 3100, battery_detection_enabled => false
            })
        )
    end).

axp2101_power_key_policy_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        {ok, Capabilities} = apowers:capability(Pmic, power_key),
        ?assertNot(maps:is_key(long_press_power_off_enabled, Capabilities)),
        ?assertMatch(
            {ok, #{
                power_on_press_ms := 1000,
                power_off_press_ms := 6000,
                long_press_irq_ms := 2000
            }},
            apowers:power_key_policy(Pmic)
        ),
        ?assertEqual(
            ok,
            apowers:configure_power_key(Pmic, #{
                power_on_press_ms => 128,
                power_off_press_ms => 10000,
                long_press_irq_ms => 1500
            })
        ),
        ?assertEqual(16#1C, apowers_test_transport:register(Table, 16#34, 16#27)),
        ?assertEqual(
            {error, {unknown_power_key_options, [long_press_power_off_enabled]}},
            apowers:configure_power_key(Pmic, #{long_press_power_off_enabled => false})
        )
    end).

axp2101_charging_led_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, Table) ->
        ?assertMatch({ok, #{mode := charger}}, apowers:charging_led(Pmic)),
        ?assertEqual(ok, apowers:configure_charging_led(Pmic, #{mode => on})),
        ?assertEqual(16#35, apowers_test_transport:register(Table, 16#34, 16#69)),
        ?assertMatch({ok, #{mode := on}}, apowers:charging_led(Pmic)),
        ?assertEqual(ok, apowers:configure_charging_led(Pmic, #{mode => charger})),
        ?assertEqual(16#31, apowers_test_transport:register(Table, 16#34, 16#69)),
        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertMatch(
            {error, {invalid_value, mode, pulse, _}},
            apowers:configure_charging_led(Pmic, #{mode => pulse})
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table)))
    end).

axp2101_axp19x_only_controls_are_unsupported_test() ->
    with_pmic(16#34, axp2101(), axp2101, fun(Pmic, _Table) ->
        ?assertEqual({error, {unsupported, timer}}, apowers:timer(Pmic)),
        ?assertEqual(
            {error, {unsupported, timer}},
            apowers:configure_timer(Pmic, #{timeout_minutes => 10})
        ),
        ?assertEqual({error, {unsupported, timer}}, apowers:clear_timer_flag(Pmic))
    end).

bq25896_capabilities_status_and_measurements_test() ->
    with_pmic(16#6B, bq25896(), bq25896, fun(Pmic, Table) ->
        ?assertMatch(
            {ok, #{model := bq25896, device_family := charger_power_path, rails := #{}}},
            apowers:capabilities(Pmic)
        ),
        ?assertEqual({ok, bq25896}, apowers:model(Pmic)),
        ?assertMatch(
            {ok, #{chip := bq25896, part_number := 0, revision := 2}},
            apowers:probe(Pmic)
        ),
        ?assertMatch(
            {ok, #{
                vbus := good,
                input_source := adapter,
                charger := fast_charge,
                battery_current_direction := charging
            }},
            apowers:status(Pmic)
        ),
        ?assertMatch(
            {ok, #{
                battery := #{voltage_mv := 3804, charge_current_ua := 1000000},
                system := #{voltage_mv := 3904},
                vbus := #{voltage_mv := 5000, present := true},
                ts := #{millipercent := 39600}
            }},
            apowers:measurements(Pmic)
        ),
        ?assertMatch(
            {ok, #{battery := #{charge_current_valid := true, charge_state := fast_charge}}},
            apowers:measurements(Pmic)
        ),
        ?assertMatch(
            {ok, #{voltage_mv := 3804}}, apowers:measurement(Pmic, battery_voltage)
        ),
        ?assertEqual({ok, #{}}, apowers:rails(Pmic)),
        ?assertEqual(
            {error, {unsupported_rail, dcdc1}},
            apowers:configure_rails(Pmic, #{dcdc1 => #{enabled => true}})
        ),
        ?assertEqual([], writes(apowers_test_transport:operations(Table)))
    end).

bq25896_charger_vbus_and_adc_test() ->
    with_pmic(16#6B, bq25896(), bq25896, fun(Pmic, Table) ->
        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertEqual(
            {error, {unsafe_charge_target_mv, 4224, requires_allow_unsafe_high_voltage}},
            apowers:configure_charger(Pmic, #{target_mv => 4224})
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table))),
        ?assertEqual(
            ok,
            apowers:configure_charger(Pmic, #{
                enabled => true,
                current_ma => 960,
                target_mv => 4112,
                precharge_current_ma => 128,
                termination_current_ma => 64,
                termination_enabled => true,
                safety_timer_enabled => true,
                fast_charge_timeout_hours => 8,
                thermal_regulation_celsius => 80
            })
        ),
        ?assertMatch(
            {ok, #{
                enabled := true,
                current_ma := 960,
                target_mv := 4112,
                termination_current_ma := 64,
                fast_charge_timeout_hours := 8,
                thermal_regulation_celsius := 80
            }},
            apowers:charger(Pmic)
        ),
        ?assertEqual(
            ok,
            apowers:configure_vbus(Pmic, #{
                current_limit_ma => 900,
                ilim_pin_enabled => false,
                voltage_limit_mv => 4400,
                automatic_input_detection_enabled => false
            })
        ),
        ?assertMatch(
            {ok, #{
                current_limit_ma := 900,
                ilim_pin_enabled := false,
                voltage_limit_mode := absolute,
                voltage_limit_mv := 4400,
                automatic_input_detection_enabled := false
            }},
            apowers:vbus(Pmic)
        ),
        ?assertEqual(
            ok,
            apowers:configure_adc(Pmic, #{conversion_mode => continuous})
        ),
        ?assertMatch({ok, #{conversion_mode := continuous}}, apowers:adc(Pmic))
    end).

bq25896_otg_optimizer_watchdog_and_ship_mode_test() ->
    with_pmic(16#6B, bq25896(), bq25896, fun(Pmic, Table) ->
        ?assertEqual(
            {error, {conflicting_power_modes, otg, charger}},
            apowers:configure_otg(Pmic, #{enabled => true})
        ),
        ?assertEqual(ok, apowers:configure_charger(Pmic, #{enabled => false})),
        ?assertEqual(
            {error, otg_requires_vbus_absent},
            apowers:configure_otg(Pmic, #{enabled => true})
        ),
        ok = apowers_test_transport:put_register(Table, 16#6B, 16#11, 16#18),
        ?assertEqual(
            ok,
            apowers:configure_otg(Pmic, #{
                enabled => true,
                voltage_mv => 4998,
                current_limit_ma => 1400,
                frequency_hz => 500000,
                pfm_enabled => false,
                hot_temperature_threshold_millipercent => 31250,
                cold_temperature_threshold_millipercent => 80000
            })
        ),
        ?assertMatch(
            {ok, #{
                enabled := true,
                voltage_mv := 4998,
                current_limit_ma := 1400,
                frequency_hz := 500000,
                pfm_enabled := false,
                hot_temperature_threshold_millipercent := 31250,
                cold_temperature_threshold_millipercent := 80000
            }},
            apowers:otg(Pmic)
        ),
        ?assertEqual(ok, apowers:configure_watchdog(Pmic, #{timeout_seconds => 80})),
        ?assertMatch({ok, #{enabled := true, timeout_seconds := 80}}, apowers:watchdog(Pmic)),
        ?assertEqual(ok, apowers:feed_watchdog(Pmic)),
        ?assertEqual(ok, apowers:run_input_current_optimizer(Pmic)),
        ?assertEqual(ok, apowers:force_input_detection(Pmic)),
        ?assertMatch(
            {ok, #{enabled := true, optimized := true, effective_current_limit_ma := 500}},
            apowers:input_current_optimizer(Pmic)
        ),
        ?assertMatch(
            {ok, #{latched := #{charger_fault := none}, current := #{ntc_fault := normal}}},
            apowers:faults(Pmic)
        ),
        ?assertEqual(ok, apowers:shutdown(Pmic)),
        ?assertEqual(16#20, apowers_test_transport:register(Table, 16#6B, 16#09) band 16#20),
        ?assertEqual(ok, apowers:reset(Pmic)),
        ?assertEqual(0, apowers_test_transport:register(Table, 16#6B, 16#14) band 16#80)
    end).

bq25896_reserved_otg_limit_can_be_disabled_safely_test() ->
    Registers0 = maps:put(16#0A, 16#77, bq25896()),
    Registers1 = maps:put(16#03, 16#2A, Registers0),
    Registers = maps:put(16#11, 16#18, Registers1),
    with_pmic(16#6B, Registers, bq25896, fun(Pmic, _Table) ->
        ?assertMatch({ok, #{enabled := true, current_limit_ma := reserved}}, apowers:otg(Pmic)),
        ?assertEqual(ok, apowers:configure_otg(Pmic, #{enabled => false})),
        ?assertEqual(
            {error, {reserved_otg_current_limit, 7}},
            apowers:configure_otg(Pmic, #{enabled => true})
        ),
        ?assertEqual(
            ok,
            apowers:configure_otg(Pmic, #{enabled => true, current_limit_ma => 500})
        )
    end).

bq25896_power_timer_and_pumpx_controls_test() ->
    with_pmic(16#6B, bq25896(), bq25896, fun(Pmic, _Table) ->
        ?assertEqual(
            ok,
            apowers:configure_power(Pmic, #{
                minimum_system_voltage_mv => 3300,
                boost_exit_battery_voltage_mv => 2500,
                battery_load_enabled => true
            })
        ),
        ?assertMatch(
            {ok, #{
                minimum_system_voltage_mv := 3300,
                boost_exit_battery_voltage_mv := 2500,
                battery_load_enabled := true
            }},
            apowers:power_config(Pmic)
        ),
        ?assertEqual(ok, apowers:configure_batfet(Pmic, #{connection => disconnected})),
        ?assertMatch({ok, #{connection := disconnected}}, apowers:batfet(Pmic)),
        ?assertEqual(ok, apowers:configure_batfet(Pmic, #{connection => connected})),
        ?assertMatch({ok, #{connection := connected}}, apowers:batfet(Pmic)),
        ?assertEqual(
            ok,
            apowers:configure_charger(Pmic, #{safety_timer_slowdown_enabled => false})
        ),
        ?assertMatch(
            {ok, #{safety_timer_slowdown_enabled := false}},
            apowers:charger(Pmic)
        ),
        ?assertEqual({error, pumpx_disabled}, apowers:run_pumpx(Pmic, up)),
        ?assertEqual(ok, apowers:configure_pumpx(Pmic, #{enabled => true})),
        ?assertMatch({ok, #{enabled := true}}, apowers:pumpx(Pmic)),
        ?assertEqual(ok, apowers:run_pumpx(Pmic, up)),
        ?assertEqual(ok, apowers:run_pumpx(Pmic, down)),
        ?assertEqual(
            {error, {invalid_pumpx_direction, sideways}},
            apowers:run_pumpx(Pmic, sideways)
        )
    end).

bq25896_stale_charge_current_is_marked_invalid_test() ->
    Registers = maps:put(16#0B, 16#42, bq25896()),
    with_pmic(16#6B, Registers, bq25896, fun(Pmic, _Table) ->
        ?assertMatch(
            {ok, #{
                battery := #{
                    charge_current_ua := 1000000,
                    charge_current_valid := false,
                    charge_state := not_charging
                }
            }},
            apowers:measurements(Pmic)
        )
    end).

bq27220_gauge_and_bq25896_pairing_test() ->
    Table = apowers_test_transport:start(#{16#55 => bq27220(), 16#6B => bq25896()}),
    try
        {ok, Gauge} = apowers:start_link(#{
            transport => apowers_test_transport,
            handle => Table,
            model => bq27220,
            retry_delay_ms => 0
        }),
        {ok, Charger} = apowers:start_link(#{
            transport => apowers_test_transport,
            handle => Table,
            model => bq25896,
            retry_delay_ms => 0
        }),
        try
            ?assertEqual({ok, bq27220}, apowers:model(Gauge)),
            ?assertEqual({ok, bq25896}, apowers:model(Charger)),
            ?assertMatch(
                {ok, #{
                    chip := bq27220, identity := verified, device_type := 16#0220, address := 16#55
                }},
                apowers:probe(Gauge)
            ),
            ?assertMatch(
                {ok, #{
                    model := bq27220,
                    device_family := fuel_gauge,
                    rails := #{},
                    measurements := [battery_voltage, battery_current, battery_percent, temperature]
                }},
                apowers:capabilities(Gauge)
            ),
            ?assertMatch(
                {ok, #{
                    battery := present,
                    battery_current_direction := not_discharging,
                    charger := full,
                    full_charge := true,
                    full_discharge := false,
                    charge_inhibit := false,
                    sleep := false
                }},
                apowers:status(Gauge)
            ),
            ?assertMatch(
                {ok, #{
                    battery := #{
                        voltage_mv := 3804,
                        percent := 64,
                        state_of_health_percent := 97,
                        remaining_capacity_mah := 1200,
                        full_charge_capacity_mah := 3000,
                        design_capacity_mah := 3000,
                        cycle_count := 7,
                        current_raw := 1000,
                        net_current_ua := 1000000,
                        average_net_current_ua := 798000,
                        time_to_empty_minutes := unavailable,
                        time_to_full_minutes := 120,
                        recommended_charge_voltage_mv := 4112,
                        recommended_charge_current_ma := 960,
                        security := sealed
                    },
                    temperature := #{millicelsius := 26250}
                }},
                apowers:measurements(Gauge)
            ),
            ?assertMatch(
                {ok, #{percent := 64, percent_raw := 64}},
                apowers:measurement(Gauge, battery_percent)
            ),
            %% The charger's charge-current ADC is not the gauge's pack current.
            ?assertMatch(
                {ok, #{charge_current_ua := 1000000, charge_current_valid := true}},
                apowers:measurement(Charger, battery_current)
            ),
            ?assertEqual(
                {error, {unsupported_measurement, battery_percent}},
                apowers:measurement(Charger, battery_percent)
            ),
            ?assertEqual({error, {unsupported, charger}}, apowers:charger(Gauge)),
            ?assertEqual({error, {unsupported, shutdown}}, apowers:shutdown(Gauge)),
            ?assertEqual([], writes(apowers_test_transport:operations(Table)))
        after
            ok = apowers:stop(Charger),
            ok = apowers:stop(Gauge)
        end
    after
        ok = apowers_test_transport:stop(Table)
    end.

bq27220_discharge_and_absent_test() ->
    Discharging = (bq27220())#{
        16#0A => 16#09,
        16#0B => 16#10,
        16#0C => 16#0C,
        16#0D => 16#FE,
        16#14 => 16#E2,
        16#15 => 16#FC
    },
    with_pmic(16#55, Discharging, bq27220, fun(Gauge, _Table) ->
        ?assertMatch(
            {ok, #{
                battery := present,
                battery_current_direction := discharging,
                charger := discharging,
                sleep := true,
                full_discharge := false
            }},
            apowers:status(Gauge)
        ),
        ?assertMatch(
            {ok, #{
                battery := #{
                    current_raw := -500,
                    net_current_ua := -500000,
                    average_current_raw := -798,
                    average_net_current_ua := -798000
                }
            }},
            apowers:measurements(Gauge)
        )
    end),
    Absent = (bq27220())#{16#0A => 16#00, 16#0B => 16#00},
    with_pmic(16#55, Absent, bq27220, fun(Gauge, _Table) ->
        ?assertMatch(
            {ok, #{battery := absent, battery_current_direction := unknown, charger := no_battery}},
            apowers:status(Gauge)
        )
    end).

bq27220_charge_inhibit_and_recommendations_test() ->
    lists:foreach(
        fun({HighStatus, Inhibited, Charger}) ->
            Registers = (bq27220())#{
                16#0A => 16#08,
                16#0B => HighStatus,
                16#0C => 0,
                16#0D => 0,
                16#14 => 0,
                16#15 => 0,
                16#30 => 16#FF,
                16#31 => 16#FF,
                16#32 => 16#FF,
                16#33 => 16#FF
            },
            with_pmic(16#55, Registers, bq27220, fun(Gauge, _Table) ->
                ?assertMatch(
                    {ok, #{charge_inhibit := Inhibited, charger := Charger}},
                    apowers:status(Gauge)
                ),
                ?assertMatch(
                    {ok, #{
                        battery := #{
                            charge_inhibit := Inhibited,
                            net_current_ua := 0,
                            average_net_current_ua := 0,
                            recommended_charge_voltage_mv := maximum,
                            recommended_charge_current_ma := maximum
                        }
                    }},
                    apowers:measurements(Gauge)
                )
            end)
        end,
        [{16#01, true, inhibited}, {16#04, false, not_discharging}]
    ).

bq27220_explicit_attachment_and_passive_discovery_test() ->
    PreviousTrapExit = process_flag(trap_exit, true),
    #{level := PreviousLogLevel} = logger:get_primary_config(),
    ok = logger:set_primary_config(level, emergency),
    try
        lists:foreach(
            fun({Subcommand, Response}) ->
                Registers = (bq27220())#{
                    16#3E => Subcommand,
                    16#3F => 0,
                    16#40 => Response band 16#FF,
                    16#41 => Response bsr 8
                },
                with_pmic(16#55, Registers, bq27220, fun(Gauge, Table) ->
                    ?assertMatch(
                        {ok, #{
                            identity := unverified,
                            active_subcommand := Subcommand,
                            response_word := Response
                        }},
                        apowers:probe(Gauge)
                    ),
                    ?assertMatch(
                        {ok, #{battery := #{voltage_mv := 3804}}}, apowers:measurements(Gauge)
                    ),
                    ?assertMatch(
                        {error,
                            {pmic_not_found, [
                                {
                                    {bq27220, 16#55},
                                    {error, {unexpected_device_identity, Subcommand, Response}}
                                }
                            ]}},
                        apowers:start_link(#{
                            transport => apowers_test_transport,
                            handle => Table,
                            model => auto,
                            address => 16#55,
                            retry_delay_ms => 0
                        })
                    ),
                    receive
                        {'EXIT', _Pid, {pmic_not_found, _}} -> ok
                    after 0 ->
                        ok
                    end,
                    ?assertEqual([], writes(apowers_test_transport:operations(Table)))
                end)
            end,
            [{0, 0}, {2, 16#0220}, {1, 0}]
        )
    after
        ok = logger:set_primary_config(level, PreviousLogLevel),
        process_flag(trap_exit, PreviousTrapExit)
    end.

ip5306_explicit_attachment_and_passive_reads_test() ->
    with_pmic(16#75, #{16#00 => 16#BD}, ip5306, fun(Pmic, Table) ->
        ?assertEqual({ok, ip5306}, apowers:model(Pmic)),
        ?assertMatch(
            {ok, #{chip := ip5306, identity := unverified, address := 16#75}},
            apowers:probe(Pmic)
        ),
        ?assertEqual({ok, #{enabled => boolean}}, apowers:capability(Pmic, charger)),
        ?assertEqual(
            {ok, #{boost_keep_on_enabled => boolean}}, apowers:capability(Pmic, power)
        ),
        ?assertMatch({ok, #{enabled := true}}, apowers:charger(Pmic)),
        ?assertMatch({ok, #{boost_keep_on_enabled := false}}, apowers:power_config(Pmic)),
        ?assertMatch({ok, #{}}, apowers:status(Pmic)),
        Operations = apowers_test_transport:operations(Table),
        ?assert(
            lists:all(
                fun
                    ({read, 16#75, _, 1}) -> true;
                    (_) -> false
                end,
                Operations
            )
        )
    end).

ip5306_address_and_discovery_test() ->
    %% Reject other backends' identity probes too: the test transport returns
    %% zero for omitted registers, which is a valid BQ25896 part-number code.
    Table = apowers_test_transport:start(#{
        16#74 => #{16#00 => 16#BE, 16#14 => 16#FF},
        16#75 => #{16#00 => 16#BD, 16#14 => 16#FF}
    }),
    Options = #{
        model => ip5306,
        transport => apowers_test_transport,
        handle => Table,
        retry_delay_ms => 0
    },
    try
        ?assertEqual({stop, nack}, apowers:init(Options#{address => 16#76})),
        {ok, Pmic} = apowers:start_link(Options#{address => 16#74}),
        try
            ?assertMatch(
                {ok, #{identity := unverified, address := 16#74}}, apowers:probe(Pmic)
            )
        after
            apowers:stop(Pmic)
        end,
        lists:foreach(
            fun(AddressOption) ->
                ?assertMatch(
                    {stop, {pmic_not_found, _}},
                    apowers:init(maps:merge(Options#{model := auto}, AddressOption))
                )
            end,
            [#{}, #{address => 16#74}, #{address => 16#75}]
        )
    after
        apowers_test_transport:stop(Table)
    end.

ip5306_status_flags_test() ->
    with_pmic(16#75, #{}, ip5306, fun(Pmic, Table) ->
        lists:foreach(
            fun({Charge, Full, Load, Charger, IsFull, OutputLoad}) ->
                apowers_test_transport:put_register(Table, 16#75, 16#70, Charge),
                apowers_test_transport:put_register(Table, 16#75, 16#71, Full),
                apowers_test_transport:put_register(Table, 16#75, 16#72, Load),
                ?assertEqual(
                    {ok, #{
                        charger => Charger,
                        full_charge => IsFull,
                        output_load => OutputLoad,
                        battery_current_direction => unknown,
                        raw => #{charge => Charge, full => Full, load => Load}
                    }},
                    apowers:status(Pmic)
                )
            end,
            [
                {16#F7, 16#F7, 16#FB, not_charging, false, heavy},
                {0, 16#08, 16#04, not_charging, true, light},
                {16#08, 0, 0, charging, false, heavy},
                {16#FF, 16#FF, 16#FF, full, true, light}
            ]
        )
    end).

ip5306_controls_preserve_other_bits_test() ->
    with_pmic(16#75, #{16#00 => 16#ED}, ip5306, fun(Pmic, Table) ->
        ok = apowers:configure_charger(Pmic, #{enabled => true}),
        ?assertEqual(16#FD, apowers_test_transport:register(Table, 16#75, 16#00)),
        ok = apowers:configure_power(Pmic, #{boost_keep_on_enabled => true}),
        ?assertEqual(16#FF, apowers_test_transport:register(Table, 16#75, 16#00)),
        ok = apowers:configure_charger(Pmic, #{enabled => false}),
        ?assertEqual(16#EF, apowers_test_transport:register(Table, 16#75, 16#00)),
        ok = apowers:configure_power(Pmic, #{boost_keep_on_enabled => false}),
        ?assertEqual(16#ED, apowers_test_transport:register(Table, 16#75, 16#00)),
        ?assertMatch({ok, #{enabled := false}}, apowers:charger(Pmic)),
        ?assertMatch({ok, #{boost_keep_on_enabled := false}}, apowers:power_config(Pmic)),
        Before = writes(apowers_test_transport:operations(Table)),
        ok = apowers:configure_charger(Pmic, #{enabled => false}),
        ok = apowers:configure_power(Pmic, #{boost_keep_on_enabled => false}),
        ?assertEqual(Before, writes(apowers_test_transport:operations(Table)))
    end).

ip5306_invalid_controls_do_no_io_test() ->
    with_pmic(16#75, #{}, ip5306, fun(Pmic, Table) ->
        Before = apowers_test_transport:operations(Table),
        ?assertEqual(ok, apowers:configure_charger(Pmic, #{})),
        ?assertEqual(ok, apowers:configure_power(Pmic, #{})),
        ?assertEqual(
            {error, {unknown_charger_options, [current_ma]}},
            apowers:configure_charger(Pmic, #{enabled => true, current_ma => 100})
        ),
        ?assertEqual(
            {error, {unknown_power_options, [shutdown]}},
            apowers:configure_power(Pmic, #{boost_keep_on_enabled => true, shutdown => true})
        ),
        ?assertEqual(
            {error, {invalid_boolean, enabled, 1}},
            apowers:configure_charger(Pmic, #{enabled => 1})
        ),
        ?assertEqual(
            {error, {invalid_boolean, boost_keep_on_enabled, on}},
            apowers:configure_power(Pmic, #{boost_keep_on_enabled => on})
        ),
        ?assertEqual(
            {error, {invalid_charger_config, true}}, apowers:configure_charger(Pmic, true)
        ),
        ?assertEqual(
            {error, {invalid_power_config, []}}, apowers:configure_power(Pmic, [])
        ),
        ?assertEqual(Before, apowers_test_transport:operations(Table))
    end).

ip5306_transport_errors_test() ->
    with_pmic(16#75, #{16#00 => 16#BE}, ip5306, fun(Pmic, Table) ->
        lists:foreach(
            fun(Register) ->
                apowers_test_transport:fail_next_reads(Table, 16#75, Register, 3),
                ?assertEqual({error, simulated_i2c_failure}, apowers:status(Pmic))
            end,
            [16#70, 16#71, 16#72]
        ),
        apowers_test_transport:fail_next_reads(Table, 16#75, 16#00, 3),
        ?assertEqual(
            {error, simulated_i2c_failure}, apowers:configure_charger(Pmic, #{enabled => false})
        ),
        %% A failed read must never be followed by a guessed register write.
        ?assert(
            lists:all(
                fun
                    ({read, _, _, 1}) -> true;
                    (_) -> false
                end,
                apowers_test_transport:operations(Table)
            )
        ),
        apowers_test_transport:fail_next_writes(Table, 16#75, 16#00, 3),
        ?assertEqual(
            {error, simulated_i2c_failure},
            apowers:configure_power(Pmic, #{boost_keep_on_enabled => false})
        ),
        ?assertEqual(16#BE, apowers_test_transport:register(Table, 16#75, 16#00)),
        ok = apowers:configure_power(Pmic, #{boost_keep_on_enabled => false}),
        ?assertEqual(16#BC, apowers_test_transport:register(Table, 16#75, 16#00))
    end).

ip5306_unsupported_features_test() ->
    with_pmic(16#75, #{}, ip5306, fun(Pmic, Table) ->
        Before = apowers_test_transport:operations(Table),
        ?assertEqual({error, {unsupported, interrupts}}, apowers:capability(Pmic, interrupts)),
        ?assertEqual({ok, []}, apowers:capability(Pmic, measurements)),
        ?assertEqual({ok, #{}}, apowers:measurements(Pmic)),
        ?assertEqual({ok, #{}}, apowers:rails(Pmic)),
        ?assertEqual({error, {unsupported_rail, boost}}, apowers:rail(Pmic, boost)),
        ?assertEqual(
            {error, {unsupported_measurement, battery_percent}},
            apowers:measurement(Pmic, battery_percent)
        ),
        lists:foreach(
            fun({Feature, Result}) -> ?assertEqual({error, {unsupported, Feature}}, Result) end,
            [
                {adc, apowers:configure_adc(Pmic, #{enabled => true})},
                {otg, apowers:configure_otg(Pmic, #{enabled => true})},
                {interrupts, apowers:enable_interrupts(Pmic, [key_pressed])},
                {interrupts, apowers:interrupt_status(Pmic)},
                {sleep, apowers:sleep(Pmic)},
                {shutdown, apowers:shutdown(Pmic)}
            ]
        ),
        ?assertEqual(Before, apowers_test_transport:operations(Table))
    end).

bq25896_non_family_features_are_explicitly_unsupported_test() ->
    with_pmic(16#6B, bq25896(), bq25896, fun(Pmic, _Table) ->
        ?assertEqual({error, {unsupported, power_key}}, apowers:power_key_policy(Pmic)),
        ?assertEqual({error, {unsupported, coulomb_counter}}, apowers:coulomb_counter(Pmic)),
        ?assertEqual({error, {unsupported, interrupts}}, apowers:interrupt_status(Pmic)),
        ?assertEqual({error, {unsupported, sleep}}, apowers:sleep(Pmic))
    end).

axp_backends_reject_bq25896_only_controls_test() ->
    with_pmic(16#34, axp192(), axp192, fun(Pmic, _Table) ->
        ?assertEqual({error, {unsupported, faults}}, apowers:faults(Pmic)),
        ?assertEqual({error, {unsupported, otg}}, apowers:otg(Pmic)),
        ?assertEqual(
            {error, {unsupported, input_current_optimizer}},
            apowers:input_current_optimizer(Pmic)
        ),
        ?assertEqual(
            {error, {unsupported, force_input_detection}},
            apowers:force_input_detection(Pmic)
        ),
        ?assertEqual({error, {unsupported, pumpx}}, apowers:pumpx(Pmic))
    end).

bq25896_encoding_boundaries_test() ->
    with_pmic(16#6B, bq25896(), bq25896, fun(Pmic, Table) ->
        ?assertEqual(
            ok,
            apowers:configure_charger(Pmic, #{
                enabled => false,
                current_ma => 3008,
                target_mv => 4608,
                precharge_current_ma => 1024,
                termination_current_ma => 1024,
                battery_compensation_milliohms => 140,
                compensation_clamp_mv => 224,
                allow_unsafe_high_voltage => true
            })
        ),
        ?assertMatch(
            {ok, #{
                current_ma := 3008,
                target_mv := 4608,
                precharge_current_ma := 1024,
                termination_current_ma := 1024,
                battery_compensation_milliohms := 140,
                compensation_clamp_mv := 224
            }},
            apowers:charger(Pmic)
        ),
        ?assertEqual(
            ok,
            apowers:configure_vbus(Pmic, #{
                current_limit_ma => 3250,
                voltage_limit_mv => 15300,
                voltage_limit_offset_mv => 3100
            })
        ),
        ?assertMatch(
            {ok, #{
                current_limit_ma := 3250,
                voltage_limit_mv := 15300,
                voltage_limit_offset_mv := 3100
            }},
            apowers:vbus(Pmic)
        ),
        ok = apowers_test_transport:put_register(Table, 16#6B, 16#11, 16#18),
        ?assertEqual(
            ok,
            apowers:configure_otg(Pmic, #{
                voltage_mv => 5510,
                current_limit_ma => 2150
            })
        ),
        ?assertMatch(
            {ok, #{voltage_mv := 5510, current_limit_ma := 2150}}, apowers:otg(Pmic)
        )
    end).

bq25896_partial_write_reporting_test() ->
    with_pmic(16#6B, bq25896(), bq25896, fun(Pmic, Table) ->
        ok = apowers_test_transport:fail_next_writes(Table, 16#6B, 16#05, 3),
        assert_incomplete(
            charger,
            [charger_disabled, charge_current],
            precharge_termination,
            apowers:configure_charger(Pmic, #{
                current_ma => 960,
                precharge_current_ma => 128,
                termination_current_ma => 64
            })
        )
    end).

sy6970_capabilities_status_and_measurements_test() ->
    with_pmic(16#6A, sy6970(), sy6970, fun(Pmic, Table) ->
        ?assertMatch(
            {ok, #{
                model := sy6970,
                device_family := charger_power_path,
                rails := #{},
                charger := #{current_ma := #{ranges := [{0, 5056, 64}]}},
                input_current_optimizer := #{algorithm := adaptive_input_current_limit}
            }},
            apowers:capabilities(Pmic)
        ),
        ?assertEqual({ok, sy6970}, apowers:model(Pmic)),
        ?assertMatch(
            {ok, #{chip := sy6970, part_number := 1, revision := 0}},
            apowers:probe(Pmic)
        ),
        ?assertMatch(
            {ok, #{
                vbus := good,
                input_source := hvdcp,
                charger := fast_charge,
                battery_current_direction := charging,
                usb_host_current_ma := not_applicable
            }},
            apowers:status(Pmic)
        ),
        ?assertMatch(
            {ok, #{
                battery := #{
                    voltage_mv := 3804,
                    charge_current_ua := 1000000,
                    charge_current_valid := true
                },
                system := #{voltage_mv := 3904},
                vbus := #{voltage_mv := 5000, present := true},
                ts := #{millipercent := 39600}
            }},
            apowers:measurements(Pmic)
        ),
        ?assertEqual({ok, #{}}, apowers:rails(Pmic)),
        ?assertEqual([], writes(apowers_test_transport:operations(Table)))
    end).

sy6970_explicit_address_auto_detection_uses_matching_probe_test() ->
    Registers = maps:put(16#03, 16#03, sy6970()),
    Table = apowers_test_transport:start(#{16#6A => Registers}),
    try
        {ok, Pmic} = apowers:start_link(#{
            transport => apowers_test_transport,
            handle => Table,
            model => auto,
            address => 16#6A,
            retry_delay_ms => 0
        }),
        try
            ?assertEqual({ok, sy6970}, apowers:model(Pmic)),
            ?assertEqual([], writes(apowers_test_transport:operations(Table)))
        after
            ok = apowers:stop(Pmic)
        end
    after
        ok = apowers_test_transport:stop(Table)
    end.

sy6970_charger_encodings_and_safety_test() ->
    with_pmic(16#6A, sy6970(), sy6970, fun(Pmic, Table) ->
        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertEqual(
            {error, {unsafe_charge_target_mv, 4224, requires_allow_unsafe_high_voltage}},
            apowers:configure_charger(Pmic, #{target_mv => 4224})
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table))),
        ?assertEqual(
            ok,
            apowers:configure_charger(Pmic, #{
                enabled => true,
                current_ma => 5056,
                target_mv => 4112,
                precharge_current_ma => 1024,
                termination_current_ma => 64,
                termination_enabled => true,
                safety_timer_enabled => true,
                safety_timer_slowdown_enabled => false,
                fast_charge_timeout_hours => 20,
                jeita_high_temperature_voltage_drop_mv => 150,
                thermal_regulation_celsius => 80,
                battery_compensation_milliohms => 140,
                compensation_clamp_mv => 224
            })
        ),
        ?assertMatch(
            {ok, #{
                enabled := true,
                current_ma := 5056,
                target_mv := 4112,
                precharge_current_ma := 1024,
                termination_current_ma := 64,
                safety_timer_slowdown_enabled := false,
                fast_charge_timeout_hours := 20,
                jeita_high_temperature_voltage_drop_mv := 150,
                thermal_regulation_celsius := 80,
                battery_compensation_milliohms := 140,
                compensation_clamp_mv := 224
            }},
            apowers:charger(Pmic)
        ),
        ?assertEqual(
            {error, {invalid_value, current_ma, 5120, {0, 5056, 64}}},
            apowers:configure_charger(Pmic, #{current_ma => 5120})
        )
    end).

sy6970_vbus_hvdcp_aicl_adc_and_power_test() ->
    with_pmic(16#6A, sy6970(), sy6970, fun(Pmic, Table) ->
        WritesBeforeInvalid = writes(apowers_test_transport:operations(Table)),
        ?assertEqual(
            {error, {invalid_value, current_limit_ma, 925, {100, 3250, 50}}},
            apowers:configure_vbus(Pmic, #{
                current_limit_ma => 925,
                high_voltage_detection_enabled => true
            })
        ),
        ?assertEqual(WritesBeforeInvalid, writes(apowers_test_transport:operations(Table))),
        ?assertEqual(
            ok,
            apowers:configure_vbus(Pmic, #{
                current_limit_ma => 900,
                ilim_pin_enabled => false,
                voltage_limit_mv => 4400,
                automatic_input_detection_enabled => false,
                high_voltage_detection_enabled => true,
                requested_high_voltage_mv => 9000
            })
        ),
        ?assertMatch(
            {ok, #{
                input_source := hvdcp,
                current_limit_ma := 900,
                ilim_pin_enabled := false,
                voltage_limit_mode := absolute,
                voltage_limit_mv := 4400,
                automatic_input_detection_enabled := false,
                high_voltage_detection_enabled := true,
                requested_high_voltage_mv := 9000,
                adaptive_input_current_limit_enabled := true
            }},
            apowers:vbus(Pmic)
        ),
        ?assertEqual(
            ok,
            apowers:configure_input_current_optimizer(Pmic, #{enabled => false})
        ),
        ?assertEqual(
            {error, input_current_optimizer_disabled},
            apowers:run_input_current_optimizer(Pmic)
        ),
        ?assertEqual(
            ok,
            apowers:configure_input_current_optimizer(Pmic, #{enabled => true})
        ),
        ?assertEqual(ok, apowers:run_input_current_optimizer(Pmic)),
        ?assertMatch(
            {ok, #{
                algorithm := adaptive_input_current_limit,
                enabled := true,
                optimized := true,
                effective_current_limit_ma := 500
            }},
            apowers:input_current_optimizer(Pmic)
        ),
        ?assertEqual(ok, apowers:force_input_detection(Pmic)),
        ?assertEqual(ok, apowers:configure_adc(Pmic, #{conversion_mode => continuous})),
        ?assertMatch({ok, #{conversion_mode := continuous}}, apowers:adc(Pmic)),
        ?assertEqual(
            ok,
            apowers:configure_power(Pmic, #{
                minimum_system_voltage_mv => 3300,
                battery_load_enabled => true
            })
        ),
        ?assertMatch(
            {ok, #{minimum_system_voltage_mv := 3300, battery_load_enabled := true}},
            apowers:power_config(Pmic)
        ),
        ?assertEqual(
            {error, {unknown_power_options, [boost_exit_battery_voltage_mv]}},
            apowers:configure_power(Pmic, #{boost_exit_battery_voltage_mv => 2500})
        )
    end).

sy6970_otg_limits_and_guards_test() ->
    with_pmic(16#6A, sy6970(), sy6970, fun(Pmic, Table) ->
        ?assertEqual(
            {error, {conflicting_power_modes, otg, charger}},
            apowers:configure_otg(Pmic, #{enabled => true})
        ),
        ?assertEqual(ok, apowers:configure_charger(Pmic, #{enabled => false})),
        ?assertEqual(
            {error, otg_requires_vbus_absent},
            apowers:configure_otg(Pmic, #{enabled => true})
        ),
        ok = apowers_test_transport:put_register(Table, 16#6A, 16#11, 16#18),
        ?assertEqual(
            ok,
            apowers:configure_otg(Pmic, #{
                enabled => true,
                voltage_mv => 5510,
                current_limit_ma => 2450,
                frequency_hz => 500000,
                hot_temperature_threshold_millipercent => 34370,
                cold_temperature_threshold_millipercent => 80000
            })
        ),
        {ok, Otg} = apowers:otg(Pmic),
        ?assertMatch(
            #{
                enabled := true,
                voltage_mv := 5510,
                current_limit_ma := 2450,
                frequency_hz := 500000,
                hot_temperature_threshold_millipercent := 34370,
                cold_temperature_threshold_millipercent := 80000
            },
            Otg
        ),
        ?assertEqual(false, maps:is_key(pfm_enabled, Otg)),
        ?assertMatch(
            {error, {unknown_otg_options, [pfm_enabled]}},
            apowers:configure_otg(Pmic, #{pfm_enabled => true})
        )
    end).

sy6970_delegated_controls_and_ship_mode_test() ->
    with_pmic(16#6A, sy6970(), sy6970, fun(Pmic, Table) ->
        ?assertEqual(ok, apowers:configure_watchdog(Pmic, #{timeout_seconds => 160})),
        ?assertMatch({ok, #{timeout_seconds := 160}}, apowers:watchdog(Pmic)),
        ?assertEqual(ok, apowers:feed_watchdog(Pmic)),
        ?assertEqual(ok, apowers:configure_batfet(Pmic, #{connection => disconnected})),
        ?assertMatch({ok, #{connection := disconnected}}, apowers:batfet(Pmic)),
        ?assertEqual(ok, apowers:configure_batfet(Pmic, #{connection => connected})),
        ?assertEqual({error, pumpx_disabled}, apowers:run_pumpx(Pmic, up)),
        ?assertEqual(ok, apowers:configure_pumpx(Pmic, #{enabled => true})),
        ?assertEqual(ok, apowers:run_pumpx(Pmic, up)),
        ?assertEqual(ok, apowers:run_pumpx(Pmic, down)),
        ok = apowers_test_transport:put_register(Table, 16#6A, 16#0C, 16#D6),
        ?assertMatch(
            {ok, #{
                latched := #{
                    watchdog_expired := true,
                    boost_fault := true,
                    charger_fault := input,
                    ntc_fault := hot
                }
            }},
            apowers:faults(Pmic)
        ),
        ?assertEqual(ok, apowers:shutdown(Pmic)),
        ?assertEqual(16#20, apowers_test_transport:register(Table, 16#6A, 16#09) band 16#20),
        ?assertEqual(ok, apowers:reset(Pmic)),
        ?assertEqual(0, apowers_test_transport:register(Table, 16#6A, 16#14) band 16#80)
    end).

sy6970_non_family_features_are_explicitly_unsupported_test() ->
    with_pmic(16#6A, sy6970(), sy6970, fun(Pmic, _Table) ->
        ?assertEqual({error, {unsupported, power_key}}, apowers:power_key_policy(Pmic)),
        ?assertEqual({error, {unsupported, coulomb_counter}}, apowers:coulomb_counter(Pmic)),
        ?assertEqual({error, {unsupported, interrupts}}, apowers:interrupt_status(Pmic)),
        ?assertEqual({error, {unsupported, sleep}}, apowers:sleep(Pmic))
    end).

sy6970_partial_write_reporting_test() ->
    with_pmic(16#6A, sy6970(), sy6970, fun(Pmic, Table) ->
        ok = apowers_test_transport:fail_next_writes(Table, 16#6A, 16#05, 3),
        assert_incomplete(
            charger,
            [charger_disabled, charge_current],
            precharge_termination,
            apowers:configure_charger(Pmic, #{
                current_ma => 960,
                precharge_current_ma => 128,
                termination_current_ma => 64
            })
        )
    end).

unknown_chip_is_non_destructive_test() ->
    Table = apowers_test_transport:start(#{16#34 => #{16#03 => 16#99}}),
    PreviousTrapExit = process_flag(trap_exit, true),
    #{level := PreviousLogLevel} = logger:get_primary_config(),
    ok = logger:set_primary_config(level, emergency),
    try
        ?assertMatch(
            {error, {pmic_not_found, _}},
            apowers:start_link(#{
                transport => apowers_test_transport,
                handle => Table,
                retry_delay_ms => 0
            })
        ),
        receive
            {'EXIT', _Pid, {pmic_not_found, _Attempts}} -> ok
        after 0 ->
            ok
        end,
        ?assertEqual([], writes(apowers_test_transport:operations(Table)))
    after
        ok = logger:set_primary_config(level, PreviousLogLevel),
        process_flag(trap_exit, PreviousTrapExit),
        ok = apowers_test_transport:stop(Table)
    end.

battery_estimator_test() ->
    ?assertEqual({ok, 0}, apowers_battery:estimate_percent(2800)),
    ?assertEqual({ok, 100}, apowers_battery:estimate_percent(4200)),
    ?assertMatch(
        {ok, Percent} when Percent > 0 andalso Percent < 100,
        apowers_battery:estimate_percent(3800)
    ).

assert_incomplete(Area, Completed, Failed, Result) ->
    ?assertEqual(
        {error,
            {configuration_incomplete, Area, #{
                completed => Completed,
                failed => Failed,
                reason => simulated_i2c_failure
            }}},
        Result
    ).

with_pmic(Address, Registers, Model, Test) ->
    Table = apowers_test_transport:start(#{Address => Registers}),
    try
        {ok, Pmic} = apowers:start_link(#{
            transport => apowers_test_transport,
            handle => Table,
            model => Model,
            retry_delay_ms => 0
        }),
        try
            Test(Pmic, Table)
        after
            ok = apowers:stop(Pmic)
        end
    after
        ok = apowers_test_transport:stop(Table)
    end.

writes(Operations) ->
    [Operation || Operation = {write, _, _, _} <- Operations].
