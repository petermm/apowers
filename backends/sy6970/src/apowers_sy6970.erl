%% SPDX-License-Identifier: MIT
%% @private
%% @doc Silergy SY6970 charger and power-path backend.
%%
%% The SY6970 shares much of its register layout with the BQ25896.  Requests
%% whose documented encodings are identical delegate to that tested register
%% engine; this module owns every model-specific encoding and safety rule.
%% Silergy data sheet Revision 0.1 repeats bit 1 for PUMPX_DN; the otherwise
%% unassigned bit 0 is used here, matching the register-family layout.
-module(apowers_sy6970).
-behaviour(apowers_backend).

-export([
    model/0,
    default_address/0,
    candidate_addresses/0,
    capabilities/0,
    probe/1,
    init/1,
    handle_request/3
]).

-define(INPUT_VOLTAGE_OFFSET, 16#01).
-define(CONVERTER_CONTROL, 16#02).
-define(POWER_CONTROL, 16#03).
-define(CHARGE_CURRENT, 16#04).
-define(PRECHARGE_TERMINATION, 16#05).
-define(CHARGE_VOLTAGE, 16#06).
-define(CHARGE_TIMER, 16#07).
-define(THERMAL_COMPENSATION, 16#08).
-define(BATFET_CONTROL, 16#09).
-define(BOOST_CONTROL, 16#0A).
-define(SYSTEM_STATUS, 16#0B).
-define(VBUS_ADC, 16#11).
-define(PART_INFORMATION, 16#14).

model() -> sy6970.
default_address() -> 16#6A.
candidate_addresses() -> [default_address()].

capabilities() ->
    #{
        model => sy6970,
        device_family => charger_power_path,
        rails => #{},
        charger => charger_capabilities(),
        vbus => vbus_capabilities(),
        adc => #{
            conversion_modes => [one_shot, continuous],
            continuous_rate_hz => 1,
            channels => measurement_channels()
        },
        power => #{
            minimum_system_voltage_mv => #{ranges => [{3000, 3700, 100}]},
            battery_load_enabled => boolean
        },
        batfet => #{
            connection => [connected, disconnected],
            full_system_reset_enabled => boolean,
            shutdown_delay_seconds => [0, 10]
        },
        watchdog => #{timeout_seconds => [40, 80, 160], action => reset_charger_registers},
        faults => #{latched_and_current => true},
        otg => #{
            voltage_mv => #{ranges => [{4550, 5510, 64}]},
            current_limit_ma => otg_current_limits(),
            frequency_hz => [500000, 1500000],
            hot_temperature_threshold_millipercent => [37750, 34370, 31250],
            cold_temperature_threshold_millipercent => [77000, 80000]
        },
        input_current_optimizer => #{
            algorithm => adaptive_input_current_limit,
            effective_current_limit_ma => true
        },
        pumpx => #{directions => [up, down]},
        measurements => measurement_channels(),
        features => [
            adc,
            batfet,
            charger,
            faults,
            force_input_detection,
            input_current_optimizer,
            otg,
            pumpx,
            reset,
            shutdown,
            vbus_limits,
            watchdog
        ]
    }.

charger_capabilities() ->
    #{
        current_ma => #{ranges => [{0, 5056, 64}]},
        target_mv => #{ranges => [{3840, 4608, 16}]},
        safe_target_mv => #{ranges => [{3840, 4208, 16}]},
        unsafe_target_mv => #{ranges => [{4224, 4608, 16}]},
        precharge_current_ma => #{ranges => [{64, 1024, 64}]},
        termination_current_ma => #{ranges => [{64, 1024, 64}]},
        precharge_threshold_mv => [2800, 3000],
        recharge_offset_mv => [100, 200],
        fast_charge_timeout_hours => [5, 8, 12, 20],
        jeita_low_temperature_current_percent => [20, 50],
        jeita_high_temperature_voltage_drop_mv => [0, 150],
        thermal_regulation_celsius => [60, 80, 100, 120],
        battery_compensation_milliohms => #{ranges => [{0, 140, 20}]},
        compensation_clamp_mv => #{ranges => [{0, 224, 32}]}
    }.

vbus_capabilities() ->
    #{
        current_limit_ma => #{ranges => [{100, 3250, 50}]},
        voltage_limit_mv => #{ranges => [{3900, 15300, 100}]},
        voltage_limit_offset_mv => #{ranges => [{0, 3100, 100}]},
        voltage_limit_modes => [relative, absolute],
        high_voltage_detection => #{requested_voltage_mv => [9000, 12000]}
    }.

measurement_channels() -> [battery_voltage, battery_current, system_voltage, ts, vbus].

probe(Bus) ->
    case read_register(Bus, ?PART_INFORMATION) of
        {ok, Register} ->
            PartNumber = (Register band 16#38) bsr 3,
            case PartNumber of
                1 ->
                    {ok, #{
                        chip => sy6970,
                        part_number => PartNumber,
                        revision => Register band 16#03,
                        temperature_profile =>
                            case bit(Register, 16#04) of
                                true -> jeita;
                                false -> hot_cold
                            end,
                        address => apowers_bus:address(Bus),
                        raw => Register
                    }};
                _ ->
                    {error, {unexpected_part_number, PartNumber, Register}}
            end;
        Error ->
            Error
    end.

init(_Bus) -> {ok, #{}}.

handle_request(probe, Bus, State) ->
    {probe(Bus), State};
handle_request(status, Bus, State) ->
    {status(Bus), State};
handle_request(charger, Bus, State) ->
    {charger(Bus), State};
handle_request({configure_charger, Config}, Bus, State) ->
    {configure_charger(Bus, Config), State};
handle_request(vbus, Bus, State) ->
    augment_vbus(apowers_bq25896:handle_request(vbus, Bus, State));
handle_request({configure_vbus, Config}, Bus, State) ->
    {configure_vbus(Bus, Config, State), State};
handle_request(power_config, Bus, State) ->
    {power_config(Bus), State};
handle_request({configure_power, Config}, Bus, State) ->
    {configure_power(Bus, Config), State};
handle_request(otg, Bus, State) ->
    {otg(Bus), State};
handle_request({configure_otg, Config}, Bus, State) ->
    {configure_otg(Bus, Config), State};
handle_request(input_current_optimizer, Bus, State) ->
    augment_optimizer(apowers_bq25896:handle_request(input_current_optimizer, Bus, State));
handle_request(Request, Bus, State) ->
    apowers_bq25896:handle_request(Request, Bus, State).

status(Bus) ->
    case
        read_register_map(Bus, [
            {system, ?SYSTEM_STATUS},
            {vbus, ?VBUS_ADC},
            {dpm, 16#13},
            {battery, 16#0E}
        ])
    of
        {ok, #{system := System, vbus := Vbus, dpm := Dpm, battery := Battery}} ->
            Charger = charger_state((System band 16#18) bsr 3),
            InputSource = input_source((System band 16#E0) bsr 5),
            {ok, #{
                vbus => presence(bit(Vbus, 16#80), bit(System, 16#04)),
                input_source => InputSource,
                charger => Charger,
                battery_current_direction =>
                    case Charger of
                        precharge -> charging;
                        fast_charge -> charging;
                        _ -> idle
                    end,
                usb_host_current_ma =>
                    case InputSource of
                        usb_host_sdp ->
                            case bit(System, 16#02) of
                                true -> 500;
                                false -> 100
                            end;
                        _ ->
                            not_applicable
                    end,
                system_voltage_regulation => bit(System, 16#01),
                thermal_regulation => bit(Battery, 16#80),
                input_voltage_limited => bit(Dpm, 16#80),
                input_current_limited => bit(Dpm, 16#40),
                raw => #{system => System, vbus => Vbus, dpm => Dpm, battery => Battery}
            }};
        Error ->
            Error
    end.

augment_vbus({{ok, Map}, State}) ->
    Raw = maps:get(raw, Map),
    Converter = maps:get(converter, Raw),
    System = maps:get(system, Raw),
    {
        {ok, Map#{
            input_source => input_source((System band 16#E0) bsr 5),
            adaptive_input_current_limit_enabled =>
                maps:get(input_current_optimizer_enabled, Map),
            high_voltage_detection_enabled => bit(Converter, 16#08),
            requested_high_voltage_mv =>
                case bit(Converter, 16#04) of
                    true -> 12000;
                    false -> 9000
                end
        }},
        State
    };
augment_vbus(Result) ->
    Result.

augment_optimizer({{ok, Map}, State}) ->
    {{ok, Map#{algorithm => adaptive_input_current_limit}}, State};
augment_optimizer(Result) ->
    Result.

configure_vbus(Bus, Config, State) when is_map(Config) ->
    Allowed = [
        high_impedance,
        ilim_pin_enabled,
        current_limit_ma,
        voltage_limit_mode,
        voltage_limit_mv,
        voltage_limit_offset_mv,
        automatic_input_detection_enabled,
        high_voltage_detection_enabled,
        requested_high_voltage_mv
    ],
    case unknown_keys(Config, Allowed) of
        [] ->
            case
                first_error([
                    validate_boolean(Config, high_voltage_detection_enabled),
                    validate_member(Config, requested_high_voltage_mv, [9000, 12000])
                ])
            of
                ok -> configure_vbus_valid(Bus, Config, State);
                Error -> Error
            end;
        Unknown ->
            {error, {unknown_vbus_options, Unknown}}
    end;
configure_vbus(_Bus, Config, _State) ->
    {error, {invalid_vbus_config, Config}}.

configure_vbus_valid(Bus, Config, State) ->
    ExtendedKeys = [high_voltage_detection_enabled, requested_high_voltage_mv],
    Common = maps:from_list([
        {Key, Value}
     || {Key, Value} <- maps:to_list(Config), not lists:member(Key, ExtendedKeys)
    ]),
    HasExtended = has_any_key(Config, ExtendedKeys),
    case map_size(Common) of
        0 ->
            case HasExtended of
                true -> configure_high_voltage(Bus, Config);
                false -> ok
            end;
        _ ->
            case delegated_reply({configure_vbus, Common}, Bus, State) of
                ok when HasExtended ->
                    apowers_config:execute(vbus, [
                        {input_policy, fun() -> ok end},
                        {high_voltage_detection, fun() -> configure_high_voltage(Bus, Config) end}
                    ]);
                Result ->
                    Result
            end
    end.

configure_high_voltage(Bus, Config) ->
    case read_register(Bus, ?CONVERTER_CONTROL) of
        {ok, Old} ->
            Enabled = maps:get(high_voltage_detection_enabled, Config, bit(Old, 16#08)),
            Voltage = maps:get(
                requested_high_voltage_mv,
                Config,
                case bit(Old, 16#04) of
                    true -> 12000;
                    false -> 9000
                end
            ),
            New0 = set_bit(Old, 16#08, Enabled),
            New = set_bit(New0, 16#04, Voltage =:= 12000),
            write_if_changed(Bus, ?CONVERTER_CONTROL, Old, New);
        Error ->
            Error
    end.

delegated_reply(Request, Bus, State) ->
    {Reply, _NewState} = apowers_bq25896:handle_request(Request, Bus, State),
    Reply.

charger(Bus) ->
    case read_registers(Bus, ?POWER_CONTROL, 7) of
        {ok, <<Power:8, Current:8, PreTerm:8, Voltage:8, Timer:8, Thermal:8, Batfet:8>>} ->
            CurrentMa = charge_current_ma(Current),
            {ok, #{
                enabled => bit(Power, 16#10) andalso CurrentMa > 0,
                current_ma => CurrentMa,
                target_mv => charge_target_mv(Voltage),
                precharge_current_ma => 64 + ((PreTerm band 16#F0) bsr 4) * 64,
                termination_current_ma => 64 + (PreTerm band 16#0F) * 64,
                termination_enabled => bit(Timer, 16#80),
                stat_pin_enabled => not bit(Timer, 16#40),
                precharge_threshold_mv =>
                    case bit(Voltage, 16#02) of
                        true -> 3000;
                        false -> 2800
                    end,
                recharge_offset_mv =>
                    case bit(Voltage, 16#01) of
                        true -> 200;
                        false -> 100
                    end,
                safety_timer_enabled => bit(Timer, 16#08),
                safety_timer_slowdown_enabled => bit(Batfet, 16#40),
                fast_charge_timeout_hours =>
                    element(((Timer band 16#06) bsr 1) + 1, {5, 8, 12, 20}),
                jeita_low_temperature_current_percent =>
                    case bit(Timer, 16#01) of
                        true -> 20;
                        false -> 50
                    end,
                jeita_high_temperature_voltage_drop_mv =>
                    case bit(Batfet, 16#10) of
                        true -> 0;
                        false -> 150
                    end,
                thermal_regulation_celsius =>
                    element((Thermal band 16#03) + 1, {60, 80, 100, 120}),
                battery_compensation_milliohms => ((Thermal band 16#E0) bsr 5) * 20,
                compensation_clamp_mv => ((Thermal band 16#1C) bsr 2) * 32,
                raw => #{
                    power => Power,
                    current => Current,
                    precharge_termination => PreTerm,
                    voltage => Voltage,
                    timer => Timer,
                    thermal => Thermal,
                    batfet => Batfet
                }
            }};
        Error ->
            Error
    end.

configure_charger(Bus, Config) when is_map(Config) ->
    case validate_charger_config(Config) of
        ok -> configure_charger_valid(Bus, Config);
        Error -> Error
    end;
configure_charger(_Bus, Config) ->
    {error, {invalid_charger_config, Config}}.

validate_charger_config(Config) ->
    Allowed = [
        enabled,
        current_ma,
        target_mv,
        precharge_current_ma,
        termination_current_ma,
        termination_enabled,
        stat_pin_enabled,
        precharge_threshold_mv,
        recharge_offset_mv,
        safety_timer_enabled,
        safety_timer_slowdown_enabled,
        fast_charge_timeout_hours,
        jeita_low_temperature_current_percent,
        jeita_high_temperature_voltage_drop_mv,
        thermal_regulation_celsius,
        battery_compensation_milliohms,
        compensation_clamp_mv,
        allow_unsafe_high_voltage
    ],
    case unknown_keys(Config, Allowed) of
        [] ->
            first_error([
                validate_boolean(Config, enabled),
                validate_range(Config, current_ma, 0, 5056, 64),
                validate_charge_target(Config),
                validate_range(Config, precharge_current_ma, 64, 1024, 64),
                validate_range(Config, termination_current_ma, 64, 1024, 64),
                validate_boolean(Config, termination_enabled),
                validate_boolean(Config, stat_pin_enabled),
                validate_member(Config, precharge_threshold_mv, [2800, 3000]),
                validate_member(Config, recharge_offset_mv, [100, 200]),
                validate_boolean(Config, safety_timer_enabled),
                validate_boolean(Config, safety_timer_slowdown_enabled),
                validate_member(Config, fast_charge_timeout_hours, [5, 8, 12, 20]),
                validate_member(Config, jeita_low_temperature_current_percent, [20, 50]),
                validate_member(Config, jeita_high_temperature_voltage_drop_mv, [0, 150]),
                validate_member(Config, thermal_regulation_celsius, [60, 80, 100, 120]),
                validate_range(Config, battery_compensation_milliohms, 0, 140, 20),
                validate_range(Config, compensation_clamp_mv, 0, 224, 32),
                validate_boolean(Config, allow_unsafe_high_voltage),
                validate_charger_enable_current(Config)
            ]);
        Unknown ->
            {error, {unknown_charger_options, Unknown}}
    end.

validate_charge_target(Config) ->
    case maps:find(target_mv, Config) of
        error ->
            ok;
        {ok, Target} when
            is_integer(Target),
            Target >= 3840,
            Target =< 4608,
            (Target - 3840) rem 16 =:= 0
        ->
            case Target =< 4208 orelse maps:get(allow_unsafe_high_voltage, Config, false) of
                true ->
                    ok;
                false ->
                    {error, {unsafe_charge_target_mv, Target, requires_allow_unsafe_high_voltage}}
            end;
        {ok, Target} ->
            {error, {invalid_charge_target_mv, Target}}
    end.

validate_charger_enable_current(#{enabled := true, current_ma := 0}) ->
    {error, {conflicting_charger_options, enabled, current_ma}};
validate_charger_enable_current(_Config) ->
    ok.

configure_charger_valid(_Bus, Config) when map_size(Config) =:= 0 -> ok;
configure_charger_valid(Bus, Config) ->
    case read_registers(Bus, ?POWER_CONTROL, 7) of
        {ok, <<Old3:8, Old4:8, Old5:8, Old6:8, Old7:8, Old8:8, Old9:8>>} ->
            CurrentMa = maps:get(current_ma, Config, charge_current_ma(Old4)),
            Enabled0 = maps:get(enabled, Config, bit(Old3, 16#10)),
            Enabled = Enabled0 andalso CurrentMa > 0,
            case Enabled andalso bit(Old3, 16#20) of
                true ->
                    {error, {conflicting_power_modes, charger, otg}};
                false ->
                    New3 = set_bit(Old3, 16#10, Enabled),
                    New4 = (Old4 band 16#80) bor (CurrentMa div 64),
                    New5 = charger_preterm_register(Old5, Config),
                    New6 = charger_voltage_register(Old6, Config),
                    New7 = charger_timer_register(Old7, Config),
                    New8 = charger_thermal_register(Old8, Config),
                    New9 = charger_batfet_register(Old9, Config),
                    Disabled3 = Old3 band bnot 16#10,
                    apowers_config:execute(
                        charger,
                        changed_register_actions(Bus, [
                            {charger_disabled, ?POWER_CONTROL, Old3, Disabled3},
                            {charge_current, ?CHARGE_CURRENT, Old4, New4},
                            {precharge_termination, ?PRECHARGE_TERMINATION, Old5, New5},
                            {charge_voltage, ?CHARGE_VOLTAGE, Old6, New6},
                            {charge_timer, ?CHARGE_TIMER, Old7, New7},
                            {thermal_compensation, ?THERMAL_COMPENSATION, Old8, New8},
                            {jeita_voltage, ?BATFET_CONTROL, Old9, New9},
                            {charger_enabled_state, ?POWER_CONTROL, Disabled3, New3}
                        ])
                    )
            end;
        Error ->
            Error
    end.

charger_preterm_register(Old, Config) ->
    Precharge = maps:get(precharge_current_ma, Config, 64 + ((Old band 16#F0) bsr 4) * 64),
    Termination = maps:get(termination_current_ma, Config, 64 + (Old band 16#0F) * 64),
    (((Precharge - 64) div 64) bsl 4) bor ((Termination - 64) div 64).

charger_voltage_register(Old, Config) ->
    Target = maps:get(target_mv, Config, charge_target_mv(Old)),
    Precharge = maps:get(
        precharge_threshold_mv,
        Config,
        case bit(Old, 16#02) of
            true -> 3000;
            false -> 2800
        end
    ),
    Recharge = maps:get(
        recharge_offset_mv,
        Config,
        case bit(Old, 16#01) of
            true -> 200;
            false -> 100
        end
    ),
    (((Target - 3840) div 16) bsl 2) bor
        case Precharge of
            3000 -> 16#02;
            2800 -> 0
        end bor
        case Recharge of
            200 -> 16#01;
            100 -> 0
        end.

charger_timer_register(Old, Config) ->
    Termination = set_bit(Old, 16#80, maps:get(termination_enabled, Config, bit(Old, 16#80))),
    Stat = set_bit(Termination, 16#40, not maps:get(stat_pin_enabled, Config, not bit(Old, 16#40))),
    Safety = set_bit(Stat, 16#08, maps:get(safety_timer_enabled, Config, bit(Old, 16#08))),
    Timeout = maps:get(
        fast_charge_timeout_hours,
        Config,
        element(((Old band 16#06) bsr 1) + 1, {5, 8, 12, 20})
    ),
    LowPercent = maps:get(
        jeita_low_temperature_current_percent,
        Config,
        case bit(Old, 16#01) of
            true -> 20;
            false -> 50
        end
    ),
    (Safety band bnot 16#07) bor (member_index(Timeout, [5, 8, 12, 20]) bsl 1) bor
        case LowPercent of
            20 -> 1;
            50 -> 0
        end.

charger_thermal_register(Old, Config) ->
    Compensation = maps:get(battery_compensation_milliohms, Config, ((Old band 16#E0) bsr 5) * 20),
    Clamp = maps:get(compensation_clamp_mv, Config, ((Old band 16#1C) bsr 2) * 32),
    Temperature = maps:get(
        thermal_regulation_celsius,
        Config,
        element((Old band 16#03) + 1, {60, 80, 100, 120})
    ),
    (Compensation div 20 bsl 5) bor (Clamp div 32 bsl 2) bor
        member_index(Temperature, [60, 80, 100, 120]).

charger_batfet_register(Old, Config) ->
    Drop = maps:get(
        jeita_high_temperature_voltage_drop_mv,
        Config,
        case bit(Old, 16#10) of
            true -> 0;
            false -> 150
        end
    ),
    Jeita = set_bit(Old, 16#10, Drop =:= 0),
    set_bit(
        Jeita,
        16#40,
        maps:get(safety_timer_slowdown_enabled, Config, bit(Old, 16#40))
    ).

charge_current_ma(Register) -> erlang:min(Register band 16#7F, 79) * 64.
charge_target_mv(Register) -> 3840 + erlang:min((Register band 16#FC) bsr 2, 48) * 16.

power_config(Bus) ->
    case read_register(Bus, ?POWER_CONTROL) of
        {ok, Register} ->
            {ok, #{
                minimum_system_voltage_mv => 3000 + ((Register band 16#0E) bsr 1) * 100,
                battery_load_enabled => bit(Register, 16#80),
                raw => Register
            }};
        Error ->
            Error
    end.

configure_power(Bus, Config) when is_map(Config) ->
    case unknown_keys(Config, [minimum_system_voltage_mv, battery_load_enabled]) of
        [] ->
            case
                first_error([
                    validate_range(Config, minimum_system_voltage_mv, 3000, 3700, 100),
                    validate_boolean(Config, battery_load_enabled)
                ])
            of
                ok -> configure_power_valid(Bus, Config);
                Error -> Error
            end;
        Unknown ->
            {error, {unknown_power_options, Unknown}}
    end;
configure_power(_Bus, Config) ->
    {error, {invalid_power_config, Config}}.

configure_power_valid(_Bus, Config) when map_size(Config) =:= 0 -> ok;
configure_power_valid(Bus, Config) ->
    case read_register(Bus, ?POWER_CONTROL) of
        {ok, Old} ->
            Minimum = maps:get(
                minimum_system_voltage_mv,
                Config,
                3000 + ((Old band 16#0E) bsr 1) * 100
            ),
            New0 = (Old band bnot 16#0E) bor ((Minimum - 3000) div 100 bsl 1),
            New = set_bit(
                New0,
                16#80,
                maps:get(battery_load_enabled, Config, bit(Old, 16#80))
            ),
            write_if_changed(Bus, ?POWER_CONTROL, Old, New);
        Error ->
            Error
    end.

otg(Bus) ->
    case
        read_register_map(Bus, [
            {converter, ?CONVERTER_CONTROL},
            {power, ?POWER_CONTROL},
            {boost, ?BOOST_CONTROL},
            {thresholds, ?INPUT_VOLTAGE_OFFSET}
        ])
    of
        {ok, #{converter := Converter, power := Power, boost := Boost, thresholds := Thresholds}} ->
            {ok, #{
                enabled => bit(Power, 16#20),
                voltage_mv => 4550 + ((Boost band 16#F0) bsr 4) * 64,
                current_limit_ma => element(
                    (Boost band 16#07) + 1, list_to_tuple(otg_current_limits())
                ),
                frequency_hz =>
                    case bit(Converter, 16#20) of
                        true -> 500000;
                        false -> 1500000
                    end,
                hot_temperature_threshold_millipercent =>
                    hot_threshold((Thresholds band 16#C0) bsr 6),
                cold_temperature_threshold_millipercent =>
                    case bit(Thresholds, 16#20) of
                        true -> 80000;
                        false -> 77000
                    end,
                raw => #{
                    converter => Converter,
                    power => Power,
                    boost => Boost,
                    thresholds => Thresholds
                }
            }};
        Error ->
            Error
    end.

configure_otg(Bus, Config) when is_map(Config) ->
    case validate_otg_config(Config) of
        ok -> configure_otg_valid(Bus, Config);
        Error -> Error
    end;
configure_otg(_Bus, Config) ->
    {error, {invalid_otg_configuration, Config}}.

validate_otg_config(Config) ->
    Allowed = [
        enabled,
        voltage_mv,
        current_limit_ma,
        frequency_hz,
        hot_temperature_threshold_millipercent,
        cold_temperature_threshold_millipercent
    ],
    case unknown_keys(Config, Allowed) of
        [] ->
            first_error([
                validate_boolean(Config, enabled),
                validate_range(Config, voltage_mv, 4550, 5510, 64),
                validate_member(Config, current_limit_ma, otg_current_limits()),
                validate_member(Config, frequency_hz, [500000, 1500000]),
                validate_member(
                    Config,
                    hot_temperature_threshold_millipercent,
                    [37750, 34370, 31250]
                ),
                validate_member(Config, cold_temperature_threshold_millipercent, [77000, 80000])
            ]);
        Unknown ->
            {error, {unknown_otg_options, Unknown}}
    end.

configure_otg_valid(_Bus, Config) when map_size(Config) =:= 0 -> ok;
configure_otg_valid(Bus, Config) ->
    case
        read_register_map(Bus, [
            {converter, ?CONVERTER_CONTROL},
            {power, ?POWER_CONTROL},
            {boost, ?BOOST_CONTROL},
            {thresholds, ?INPUT_VOLTAGE_OFFSET},
            {vbus, ?VBUS_ADC}
        ])
    of
        {ok, #{converter := Old2, power := Old3, boost := OldA, thresholds := Old1, vbus := Vbus}} ->
            Enabled = maps:get(enabled, Config, bit(Old3, 16#20)),
            Conflict =
                case {Enabled, bit(Old3, 16#10), bit(Vbus, 16#80)} of
                    {true, true, _} -> charger;
                    {true, false, true} -> vbus_present;
                    _ -> none
                end,
            case Conflict of
                charger ->
                    {error, {conflicting_power_modes, otg, charger}};
                vbus_present ->
                    {error, otg_requires_vbus_absent};
                none ->
                    Frequency = maps:get(
                        frequency_hz,
                        Config,
                        case bit(Old2, 16#20) of
                            true -> 500000;
                            false -> 1500000
                        end
                    ),
                    New2 = set_bit(Old2, 16#20, Frequency =:= 500000),
                    Voltage = maps:get(voltage_mv, Config, 4550 + ((OldA band 16#F0) bsr 4) * 64),
                    Current = maps:get(
                        current_limit_ma,
                        Config,
                        element((OldA band 16#07) + 1, list_to_tuple(otg_current_limits()))
                    ),
                    NewA =
                        ((Voltage - 4550) div 64 bsl 4) bor
                            member_index(Current, otg_current_limits()),
                    Hot = maps:get(
                        hot_temperature_threshold_millipercent,
                        Config,
                        hot_threshold((Old1 band 16#C0) bsr 6)
                    ),
                    Cold = maps:get(
                        cold_temperature_threshold_millipercent,
                        Config,
                        case bit(Old1, 16#20) of
                            true -> 80000;
                            false -> 77000
                        end
                    ),
                    New1a = (Old1 band 16#3F) bor (hot_threshold_code(Hot) bsl 6),
                    New1 = set_bit(New1a, 16#20, Cold =:= 80000),
                    Disabled3 = Old3 band bnot 16#20,
                    New3 = set_bit(Disabled3, 16#20, Enabled),
                    apowers_config:execute(
                        otg,
                        changed_register_actions(Bus, [
                            {otg_disabled, ?POWER_CONTROL, Old3, Disabled3},
                            {boost_frequency, ?CONVERTER_CONTROL, Old2, New2},
                            {boost_temperature_thresholds, ?INPUT_VOLTAGE_OFFSET, Old1, New1},
                            {boost_limits, ?BOOST_CONTROL, OldA, NewA},
                            {otg_enabled_state, ?POWER_CONTROL, Disabled3, New3}
                        ])
                    )
            end;
        Error ->
            Error
    end.

otg_current_limits() -> [500, 750, 1200, 1400, 1650, 1875, 2150, 2450].

hot_threshold(0) -> 37750;
hot_threshold(1) -> 34370;
hot_threshold(_Code) -> 31250.

hot_threshold_code(37750) -> 0;
hot_threshold_code(34370) -> 1;
hot_threshold_code(31250) -> 2.

input_source(0) -> none;
input_source(1) -> usb_host_sdp;
input_source(2) -> usb_cdp;
input_source(3) -> usb_dcp;
input_source(4) -> hvdcp;
input_source(5) -> unknown_adapter;
input_source(6) -> non_standard_adapter;
input_source(7) -> otg.

charger_state(0) -> not_charging;
charger_state(1) -> precharge;
charger_state(2) -> fast_charge;
charger_state(3) -> complete.

presence(false, _Good) -> absent;
presence(true, false) -> present;
presence(true, true) -> good.

has_any_key(Config, Keys) ->
    lists:any(fun(Key) -> maps:is_key(Key, Config) end, Keys).

validate_boolean(Config, Key) ->
    case maps:find(Key, Config) of
        error -> ok;
        {ok, Value} when is_boolean(Value) -> ok;
        {ok, Value} -> {error, {invalid_boolean, Key, Value}}
    end.

validate_member(Config, Key, Values) ->
    case maps:find(Key, Config) of
        error ->
            ok;
        {ok, Value} ->
            case lists:member(Value, Values) of
                true -> ok;
                false -> {error, {invalid_value, Key, Value, Values}}
            end
    end.

validate_range(Config, Key, Minimum, Maximum, Step) ->
    case maps:find(Key, Config) of
        error ->
            ok;
        {ok, Value} when
            is_integer(Value),
            Value >= Minimum,
            Value =< Maximum,
            (Value - Minimum) rem Step =:= 0
        ->
            ok;
        {ok, Value} ->
            {error, {invalid_value, Key, Value, {Minimum, Maximum, Step}}}
    end.

unknown_keys(Config, Allowed) ->
    lists:sort([Key || Key <- maps:keys(Config), not lists:member(Key, Allowed)]).

first_error([]) -> ok;
first_error([ok | Rest]) -> first_error(Rest);
first_error([Error | _Rest]) -> Error.

member_index(Value, Values) -> member_index(Value, Values, 0).
member_index(Value, [Value | _Rest], Index) -> Index;
member_index(Value, [_Other | Rest], Index) -> member_index(Value, Rest, Index + 1).

read_register_map(Bus, Registers) -> read_register_map(Bus, Registers, #{}).
read_register_map(_Bus, [], Values) ->
    {ok, Values};
read_register_map(Bus, [{Key, Register} | Rest], Values) ->
    case read_register(Bus, Register) of
        {ok, Value} -> read_register_map(Bus, Rest, maps:put(Key, Value, Values));
        Error -> Error
    end.

set_bit(Value, Mask, true) -> Value bor Mask;
set_bit(Value, Mask, false) -> Value band bnot Mask.

bit(Value, Mask) -> (Value band Mask) /= 0.

changed_register_actions(_Bus, []) ->
    [];
changed_register_actions(Bus, [{_Action, _Register, Value, Value} | Rest]) ->
    changed_register_actions(Bus, Rest);
changed_register_actions(Bus, [{Action, Register, _Old, New} | Rest]) ->
    [
        {Action, fun() -> apowers_bus:write_register(Bus, Register, New) end}
        | changed_register_actions(Bus, Rest)
    ].

write_if_changed(_Bus, _Register, Value, Value) -> ok;
write_if_changed(Bus, Register, _Old, New) -> apowers_bus:write_register(Bus, Register, New).

read_register(Bus, Register) -> apowers_bus:read_register(Bus, Register).
read_registers(Bus, Register, Count) -> apowers_bus:read_registers(Bus, Register, Count).
