%% SPDX-License-Identifier: MIT
%% @private
%% @doc Texas Instruments BQ25896 charger and power-path backend.
-module(apowers_bq25896).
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

-define(INPUT_CONTROL, 16#00).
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
-define(FAULT_STATUS, 16#0C).
-define(INPUT_VOLTAGE_LIMIT, 16#0D).
-define(BATTERY_ADC, 16#0E).
-define(SYSTEM_ADC, 16#0F).
-define(TS_ADC, 16#10).
-define(VBUS_ADC, 16#11).
-define(CHARGE_CURRENT_ADC, 16#12).
-define(DPM_STATUS, 16#13).
-define(PART_INFORMATION, 16#14).

model() -> bq25896.
default_address() -> 16#6B.
candidate_addresses() -> [default_address()].

capabilities() ->
    #{
        model => bq25896,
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
            boost_exit_battery_voltage_mv => [2500, 2900],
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
            pfm_enabled => boolean,
            hot_temperature_threshold_millipercent => [34750, 37750, 31250, disabled],
            cold_temperature_threshold_millipercent => [77000, 80000]
        },
        input_current_optimizer => #{effective_current_limit_ma => true},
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
        current_ma => #{ranges => [{0, 3008, 64}]},
        target_mv => #{ranges => [{3840, 4608, 16}]},
        safe_target_mv => #{ranges => [{3840, 4208, 16}]},
        unsafe_target_mv => #{ranges => [{4224, 4608, 16}]},
        precharge_current_ma => #{ranges => [{64, 1024, 64}]},
        termination_current_ma => #{ranges => [{64, 1024, 64}]},
        precharge_threshold_mv => [2800, 3000],
        recharge_offset_mv => [100, 200],
        fast_charge_timeout_hours => [5, 8, 12, 20],
        jeita_low_temperature_current_percent => [20, 50],
        jeita_high_temperature_voltage_drop_mv => [0, 200],
        thermal_regulation_celsius => [60, 80, 100, 120],
        battery_compensation_milliohms => #{ranges => [{0, 140, 20}]},
        compensation_clamp_mv => #{ranges => [{0, 224, 32}]}
    }.

vbus_capabilities() ->
    #{
        current_limit_ma => #{ranges => [{100, 3250, 50}]},
        voltage_limit_mv => #{ranges => [{3900, 15300, 100}]},
        voltage_limit_offset_mv => #{ranges => [{0, 3100, 100}]},
        voltage_limit_modes => [relative, absolute]
    }.

measurement_channels() -> [battery_voltage, battery_current, system_voltage, ts, vbus].

probe(Bus) ->
    case read_register(Bus, ?PART_INFORMATION) of
        {ok, Register} ->
            PartNumber = (Register band 16#38) bsr 3,
            case PartNumber of
                0 ->
                    {ok, #{
                        chip => bq25896,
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
    result(probe(Bus), State);
handle_request(status, Bus, State) ->
    result(status(Bus), State);
handle_request(rails, _Bus, State) ->
    {{ok, #{}}, State};
handle_request({rail, Rail}, _Bus, State) ->
    {{error, {unsupported_rail, Rail}}, State};
handle_request({configure_rails, Config}, _Bus, State) ->
    result(configure_rails(Config), State);
handle_request(charger, Bus, State) ->
    result(charger(Bus), State);
handle_request({configure_charger, Config}, Bus, State) ->
    result(configure_charger(Bus, Config), State);
handle_request(vbus, Bus, State) ->
    result(vbus(Bus), State);
handle_request({configure_vbus, Config}, Bus, State) ->
    result(configure_vbus(Bus, Config), State);
handle_request(adc, Bus, State) ->
    result(adc(Bus), State);
handle_request({configure_adc, Config}, Bus, State) ->
    result(configure_adc(Bus, Config), State);
handle_request(measurements, Bus, State) ->
    result(measurements(Bus), State);
handle_request({measurement, Channel}, Bus, State) ->
    result(measurement(Bus, Channel), State);
handle_request(power_config, Bus, State) ->
    result(power_config(Bus), State);
handle_request({configure_power, Config}, Bus, State) ->
    result(configure_power(Bus, Config), State);
handle_request(batfet, Bus, State) ->
    result(batfet(Bus), State);
handle_request({configure_batfet, Config}, Bus, State) ->
    result(configure_batfet(Bus, Config), State);
handle_request(watchdog, Bus, State) ->
    result(watchdog(Bus), State);
handle_request({configure_watchdog, Config}, Bus, State) ->
    result(configure_watchdog(Bus, Config), State);
handle_request(feed_watchdog, Bus, State) ->
    result(feed_watchdog(Bus), State);
handle_request(faults, Bus, State) ->
    result(faults(Bus), State);
handle_request(otg, Bus, State) ->
    result(otg(Bus), State);
handle_request({configure_otg, Config}, Bus, State) ->
    result(configure_otg(Bus, Config), State);
handle_request(input_current_optimizer, Bus, State) ->
    result(input_current_optimizer(Bus), State);
handle_request({configure_input_current_optimizer, Config}, Bus, State) ->
    result(configure_input_current_optimizer(Bus, Config), State);
handle_request(run_input_current_optimizer, Bus, State) ->
    result(run_input_current_optimizer(Bus), State);
handle_request(force_input_detection, Bus, State) ->
    result(force_input_detection(Bus), State);
handle_request(pumpx, Bus, State) ->
    result(pumpx(Bus), State);
handle_request({configure_pumpx, Config}, Bus, State) ->
    result(configure_pumpx(Bus, Config), State);
handle_request({run_pumpx, Direction}, Bus, State) ->
    result(run_pumpx(Bus, Direction), State);
handle_request(reset, Bus, State) ->
    result(apowers_bus:update_register(Bus, ?PART_INFORMATION, 16#80, 16#80), State);
handle_request(shutdown, Bus, State) ->
    result(apowers_bus:update_register(Bus, ?BATFET_CONTROL, 16#20, 16#20), State);
handle_request(power_key_policy, _Bus, State) ->
    unsupported(power_key, State);
handle_request({configure_power_key, _Config}, _Bus, State) ->
    unsupported(power_key, State);
handle_request(charging_led, _Bus, State) ->
    unsupported(charging_led, State);
handle_request({configure_charging_led, _Config}, _Bus, State) ->
    unsupported(charging_led, State);
handle_request(timer, _Bus, State) ->
    unsupported(timer, State);
handle_request({configure_timer, _Config}, _Bus, State) ->
    unsupported(timer, State);
handle_request(clear_timer_flag, _Bus, State) ->
    unsupported(timer, State);
handle_request(backup_charger, _Bus, State) ->
    unsupported(backup_charger, State);
handle_request({configure_backup_charger, _Config}, _Bus, State) ->
    unsupported(backup_charger, State);
handle_request(battery_thresholds, _Bus, State) ->
    unsupported(battery_thresholds, State);
handle_request({configure_battery_thresholds, _Config}, _Bus, State) ->
    unsupported(battery_thresholds, State);
handle_request(dcdc_policy, _Bus, State) ->
    unsupported(dcdc_policy, State);
handle_request({configure_dcdc_policy, _Config}, _Bus, State) ->
    unsupported(dcdc_policy, State);
handle_request({gpio, _Pin}, _Bus, State) ->
    unsupported(gpio, State);
handle_request({configure_gpio, _Pin, _Config}, _Bus, State) ->
    unsupported(gpio, State);
handle_request({set_gpio_output, _Pin, _Output}, _Bus, State) ->
    unsupported(gpio, State);
handle_request({gpio_adc, _Pin}, _Bus, State) ->
    unsupported(gpio, State);
handle_request({pwm, _Pin}, _Bus, State) ->
    unsupported(pwm, State);
handle_request({configure_pwm, _Pin, _Config}, _Bus, State) ->
    unsupported(pwm, State);
handle_request(scratch_buffer, _Bus, State) ->
    unsupported(scratch_buffer, State);
handle_request({read_scratch_buffer, _Offset, _Length}, _Bus, State) ->
    unsupported(scratch_buffer, State);
handle_request({write_scratch_buffer, _Offset, _Data}, _Bus, State) ->
    unsupported(scratch_buffer, State);
handle_request(coulomb_counter, _Bus, State) ->
    unsupported(coulomb_counter, State);
handle_request({set_coulomb_counter_state, _CounterState}, _Bus, State) ->
    unsupported(coulomb_counter, State);
handle_request(clear_coulomb_counter, _Bus, State) ->
    unsupported(coulomb_counter, State);
handle_request(interrupt_mask, _Bus, State) ->
    unsupported(interrupts, State);
handle_request(interrupt_status, _Bus, State) ->
    unsupported(interrupts, State);
handle_request({set_interrupts_enabled, _Events, _Enabled}, _Bus, State) ->
    unsupported(interrupts, State);
handle_request(clear_interrupts, _Bus, State) ->
    unsupported(interrupts, State);
handle_request(wakeup, _Bus, State) ->
    unsupported(wakeup, State);
handle_request(disable_sleep, _Bus, State) ->
    unsupported(disable_sleep, State);
handle_request(sleep, _Bus, State) ->
    unsupported(sleep, State);
handle_request(Request, _Bus, State) ->
    {{error, {unsupported_request, Request}}, State}.

configure_rails(Config) when is_map(Config) ->
    case apowers_rail:plan(Config, #{}) of
        {ok, []} -> ok;
        Error -> Error
    end;
configure_rails(Config) ->
    {error, {invalid_rail_configuration, Config}}.

status(Bus) ->
    case read_register(Bus, ?SYSTEM_STATUS) of
        {ok, System} ->
            case read_register(Bus, ?VBUS_ADC) of
                {ok, Vbus} ->
                    case read_register(Bus, ?DPM_STATUS) of
                        {ok, Dpm} ->
                            case read_register(Bus, ?BATTERY_ADC) of
                                {ok, Battery} ->
                                    {ok, decode_status(System, Vbus, Dpm, Battery)};
                                Error ->
                                    Error
                            end;
                        Error ->
                            Error
                    end;
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

decode_status(System, Vbus, Dpm, Battery) ->
    Charger = charger_state((System band 16#18) bsr 3),
    #{
        vbus => presence(bit(Vbus, 16#80), bit(System, 16#04)),
        input_source => input_source((System band 16#E0) bsr 5),
        charger => Charger,
        battery_current_direction =>
            case Charger of
                precharge -> charging;
                fast_charge -> charging;
                _ -> idle
            end,
        system_voltage_regulation => bit(System, 16#01),
        thermal_regulation => bit(Battery, 16#80),
        input_voltage_limited => bit(Dpm, 16#80),
        input_current_limited => bit(Dpm, 16#40),
        raw => #{system => System, vbus => Vbus, dpm => Dpm, battery => Battery}
    }.

charger(Bus) ->
    case read_registers(Bus, ?POWER_CONTROL, 7) of
        {ok, <<Power:8, Current:8, PreTerm:8, Voltage:8, Timer:8, Thermal:8, Batfet:8>>} ->
            CurrentMa = charge_current_ma(Current),
            {ok, #{
                enabled => bit(Power, 16#10) andalso CurrentMa > 0,
                current_ma => CurrentMa,
                target_mv => 3840 + ((Voltage band 16#FC) bsr 2) * 16,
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
                fast_charge_timeout_hours => element(
                    ((Timer band 16#06) bsr 1) + 1, {5, 8, 12, 20}
                ),
                jeita_low_temperature_current_percent =>
                    case bit(Timer, 16#01) of
                        true -> 20;
                        false -> 50
                    end,
                jeita_high_temperature_voltage_drop_mv =>
                    case bit(Batfet, 16#10) of
                        true -> 0;
                        false -> 200
                    end,
                thermal_regulation_celsius => element((Thermal band 16#03) + 1, {60, 80, 100, 120}),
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
                validate_range(Config, current_ma, 0, 3008, 64),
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
                validate_member(Config, jeita_high_temperature_voltage_drop_mv, [0, 200]),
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
                    Actions = changed_register_actions(Bus, [
                        {charger_disabled, ?POWER_CONTROL, Old3, Disabled3},
                        {charge_current, ?CHARGE_CURRENT, Old4, New4},
                        {precharge_termination, ?PRECHARGE_TERMINATION, Old5, New5},
                        {charge_voltage, ?CHARGE_VOLTAGE, Old6, New6},
                        {charge_timer, ?CHARGE_TIMER, Old7, New7},
                        {thermal_compensation, ?THERMAL_COMPENSATION, Old8, New8},
                        {jeita_voltage, ?BATFET_CONTROL, Old9, New9},
                        {charger_enabled_state, ?POWER_CONTROL, Disabled3, New3}
                    ]),
                    apowers_config:execute(charger, Actions)
            end;
        Error ->
            Error
    end.

charger_preterm_register(Old, Config) ->
    Precharge = maps:get(precharge_current_ma, Config, 64 + ((Old band 16#F0) bsr 4) * 64),
    Termination = maps:get(termination_current_ma, Config, 64 + (Old band 16#0F) * 64),
    (((Precharge - 64) div 64) bsl 4) bor ((Termination - 64) div 64).

charger_voltage_register(Old, Config) ->
    Target = maps:get(target_mv, Config, 3840 + ((Old band 16#FC) bsr 2) * 16),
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
        fast_charge_timeout_hours, Config, element(((Old band 16#06) bsr 1) + 1, {5, 8, 12, 20})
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
        thermal_regulation_celsius, Config, element((Old band 16#03) + 1, {60, 80, 100, 120})
    ),
    (Compensation div 20 bsl 5) bor (Clamp div 32 bsl 2) bor
        member_index(Temperature, [60, 80, 100, 120]).

charger_batfet_register(Old, Config) ->
    Drop = maps:get(
        jeita_high_temperature_voltage_drop_mv,
        Config,
        case bit(Old, 16#10) of
            true -> 0;
            false -> 200
        end
    ),
    Jeita = set_bit(Old, 16#10, Drop =:= 0),
    set_bit(
        Jeita,
        16#40,
        maps:get(safety_timer_slowdown_enabled, Config, bit(Old, 16#40))
    ).

charge_current_ma(Register) -> erlang:min(Register band 16#7F, 47) * 64.

vbus(Bus) ->
    case read_vbus_registers(Bus) of
        {ok, #{
            input := Input,
            offset := Offset,
            converter := Converter,
            limit := Limit,
            system := System,
            vbus := Vbus,
            dpm := Dpm
        }} ->
            {ok, #{
                high_impedance => bit(Input, 16#80),
                ilim_pin_enabled => bit(Input, 16#40),
                current_limit_ma => 100 + (Input band 16#3F) * 50,
                voltage_limit_mode =>
                    case bit(Limit, 16#80) of
                        true -> absolute;
                        false -> relative
                    end,
                voltage_limit_mv => 2600 + (Limit band 16#7F) * 100,
                voltage_limit_offset_mv => (Offset band 16#1F) * 100,
                automatic_input_detection_enabled => bit(Converter, 16#01),
                input_current_optimizer_enabled => bit(Converter, 16#10),
                input_source => input_source((System band 16#E0) bsr 5),
                presence => presence(bit(Vbus, 16#80), bit(System, 16#04)),
                effective_current_limit_ma => 100 + (Dpm band 16#3F) * 50,
                input_voltage_limited => bit(Dpm, 16#80),
                input_current_limited => bit(Dpm, 16#40),
                raw => #{
                    input => Input,
                    offset => Offset,
                    converter => Converter,
                    limit => Limit,
                    system => System,
                    vbus => Vbus,
                    dpm => Dpm
                }
            }};
        Error ->
            Error
    end.

read_vbus_registers(Bus) ->
    read_register_map(Bus, [
        {input, ?INPUT_CONTROL},
        {offset, ?INPUT_VOLTAGE_OFFSET},
        {converter, ?CONVERTER_CONTROL},
        {limit, ?INPUT_VOLTAGE_LIMIT},
        {system, ?SYSTEM_STATUS},
        {vbus, ?VBUS_ADC},
        {dpm, ?DPM_STATUS}
    ]).

configure_vbus(Bus, Config) when is_map(Config) ->
    case validate_vbus_config(Config) of
        ok -> configure_vbus_valid(Bus, Config);
        Error -> Error
    end;
configure_vbus(_Bus, Config) ->
    {error, {invalid_vbus_config, Config}}.

validate_vbus_config(Config) ->
    Allowed = [
        high_impedance,
        ilim_pin_enabled,
        current_limit_ma,
        voltage_limit_mode,
        voltage_limit_mv,
        voltage_limit_offset_mv,
        automatic_input_detection_enabled
    ],
    case unknown_keys(Config, Allowed) of
        [] ->
            first_error([
                validate_boolean(Config, high_impedance),
                validate_boolean(Config, ilim_pin_enabled),
                validate_range(Config, current_limit_ma, 100, 3250, 50),
                validate_member(Config, voltage_limit_mode, [relative, absolute]),
                validate_range(Config, voltage_limit_mv, 3900, 15300, 100),
                validate_range(Config, voltage_limit_offset_mv, 0, 3100, 100),
                validate_boolean(Config, automatic_input_detection_enabled),
                validate_vbus_mode(Config)
            ]);
        Unknown ->
            {error, {unknown_vbus_options, Unknown}}
    end.

validate_vbus_mode(#{voltage_limit_mode := relative, voltage_limit_mv := _}) ->
    {error, {conflicting_vbus_options, voltage_limit_mode, voltage_limit_mv}};
validate_vbus_mode(_Config) ->
    ok.

configure_vbus_valid(_Bus, Config) when map_size(Config) =:= 0 -> ok;
configure_vbus_valid(Bus, Config) ->
    case
        read_register_map(Bus, [
            {input, ?INPUT_CONTROL},
            {offset, ?INPUT_VOLTAGE_OFFSET},
            {converter, ?CONVERTER_CONTROL},
            {limit, ?INPUT_VOLTAGE_LIMIT}
        ])
    of
        {ok, #{input := Old0, offset := Old1, converter := Old2, limit := OldD}} ->
            New0a = set_bit(Old0, 16#80, maps:get(high_impedance, Config, bit(Old0, 16#80))),
            New0b = set_bit(New0a, 16#40, maps:get(ilim_pin_enabled, Config, bit(Old0, 16#40))),
            Current = maps:get(current_limit_ma, Config, 100 + (Old0 band 16#3F) * 50),
            New0 = (New0b band 16#C0) bor ((Current - 100) div 50),
            Offset = maps:get(voltage_limit_offset_mv, Config, (Old1 band 16#1F) * 100),
            New1 = (Old1 band 16#E0) bor (Offset div 100),
            New2 = set_bit(
                Old2,
                16#01,
                maps:get(automatic_input_detection_enabled, Config, bit(Old2, 16#01))
            ),
            Mode =
                case maps:is_key(voltage_limit_mv, Config) of
                    true ->
                        absolute;
                    false ->
                        maps:get(
                            voltage_limit_mode,
                            Config,
                            case bit(OldD, 16#80) of
                                true -> absolute;
                                false -> relative
                            end
                        )
                end,
            Voltage = maps:get(voltage_limit_mv, Config, 2600 + (OldD band 16#7F) * 100),
            NewD0 = (OldD band 16#80) bor ((Voltage - 2600) div 100),
            NewD = set_bit(NewD0, 16#80, Mode =:= absolute),
            apowers_config:execute(
                vbus,
                changed_register_actions(Bus, [
                    {input_current, ?INPUT_CONTROL, Old0, New0},
                    {voltage_offset, ?INPUT_VOLTAGE_OFFSET, Old1, New1},
                    {input_detection, ?CONVERTER_CONTROL, Old2, New2},
                    {voltage_limit, ?INPUT_VOLTAGE_LIMIT, OldD, NewD}
                ])
            );
        Error ->
            Error
    end.

adc(Bus) ->
    case read_register(Bus, ?CONVERTER_CONTROL) of
        {ok, Register} ->
            {ok, #{
                conversion_mode =>
                    case bit(Register, 16#40) of
                        true -> continuous;
                        false -> one_shot
                    end,
                conversion_active => bit(Register, 16#80),
                continuous_rate_hz => 1,
                raw => Register
            }};
        Error ->
            Error
    end.

configure_adc(Bus, Config) when is_map(Config) ->
    Allowed = [conversion_mode, start_conversion],
    case unknown_keys(Config, Allowed) of
        [] ->
            case
                first_error([
                    validate_member(Config, conversion_mode, [one_shot, continuous]),
                    validate_boolean(Config, start_conversion),
                    validate_adc_start(Config)
                ])
            of
                ok -> configure_adc_valid(Bus, Config);
                Error -> Error
            end;
        Unknown ->
            {error, {unknown_adc_options, Unknown}}
    end;
configure_adc(_Bus, Config) ->
    {error, {invalid_adc_config, Config}}.

validate_adc_start(#{conversion_mode := continuous, start_conversion := true}) ->
    {error, {conflicting_adc_options, conversion_mode, start_conversion}};
validate_adc_start(_Config) ->
    ok.

configure_adc_valid(_Bus, Config) when map_size(Config) =:= 0 -> ok;
configure_adc_valid(Bus, Config) ->
    case read_register(Bus, ?CONVERTER_CONTROL) of
        {ok, Old} ->
            Mode = maps:get(
                conversion_mode,
                Config,
                case bit(Old, 16#40) of
                    true -> continuous;
                    false -> one_shot
                end
            ),
            case Mode =:= continuous andalso maps:get(start_conversion, Config, false) of
                true ->
                    {error, {conflicting_adc_options, conversion_mode, start_conversion}};
                false ->
                    New0 = set_bit(Old band bnot 16#80, 16#40, Mode =:= continuous),
                    New = set_bit(New0, 16#80, maps:get(start_conversion, Config, false)),
                    write_if_changed(Bus, ?CONVERTER_CONTROL, Old, New)
            end;
        Error ->
            Error
    end.

measurements(Bus) ->
    case read_register(Bus, ?SYSTEM_STATUS) of
        {ok, Status} ->
            case read_registers(Bus, ?BATTERY_ADC, 5) of
                {ok, <<Battery:8, System:8, Ts:8, Vbus:8, Current:8>>} ->
                    {ok, decode_measurements(Status, Battery, System, Ts, Vbus, Current)};
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

decode_measurements(Status, Battery, System, Ts, Vbus, Current) ->
    BatteryRaw = Battery band 16#7F,
    SystemRaw = System band 16#7F,
    TsRaw = Ts band 16#7F,
    VbusRaw = Vbus band 16#7F,
    CurrentRaw = Current band 16#7F,
    ChargeState = charger_state((Status band 16#18) bsr 3),
    #{
        battery => #{
            voltage_raw => BatteryRaw,
            voltage_mv => 2304 + BatteryRaw * 20,
            charge_current_raw => CurrentRaw,
            charge_current_ua => CurrentRaw * 50000,
            charge_current_valid => ChargeState =:= precharge orelse ChargeState =:= fast_charge,
            charge_state => ChargeState,
            thermal_regulation => bit(Battery, 16#80)
        },
        system => #{voltage_raw => SystemRaw, voltage_mv => 2304 + SystemRaw * 20},
        ts => #{
            raw => TsRaw,
            millipercent => 21000 + TsRaw * 465,
            percent => (21000 + TsRaw * 465) / 1000
        },
        vbus => #{
            voltage_raw => VbusRaw,
            voltage_mv => 2600 + VbusRaw * 100,
            present => bit(Vbus, 16#80),
            voltage_valid => bit(Vbus, 16#80)
        }
    }.

measurement(Bus, Channel) ->
    case measurements(Bus) of
        {ok, Values} -> measurement_value(Channel, Values);
        Error -> Error
    end.

measurement_value(battery_voltage, #{battery := Battery}) ->
    {ok, select([voltage_raw, voltage_mv, thermal_regulation], Battery)};
measurement_value(battery_current, #{battery := Battery}) ->
    {ok,
        select(
            [charge_current_raw, charge_current_ua, charge_current_valid, charge_state], Battery
        )};
measurement_value(system_voltage, #{system := System}) ->
    {ok, System};
measurement_value(ts, #{ts := Ts}) ->
    {ok, Ts};
measurement_value(vbus, #{vbus := Vbus}) ->
    {ok, Vbus};
measurement_value(Channel, _Values) ->
    {error, {invalid_measurement, Channel}}.

power_config(Bus) ->
    case read_register(Bus, ?POWER_CONTROL) of
        {ok, Register} ->
            {ok, #{
                minimum_system_voltage_mv => 3000 + ((Register band 16#0E) bsr 1) * 100,
                battery_load_enabled => bit(Register, 16#80),
                boost_exit_battery_voltage_mv =>
                    case bit(Register, 16#01) of
                        true -> 2500;
                        false -> 2900
                    end,
                raw => Register
            }};
        Error ->
            Error
    end.

configure_power(Bus, Config) when is_map(Config) ->
    case
        unknown_keys(Config, [
            minimum_system_voltage_mv,
            boost_exit_battery_voltage_mv,
            battery_load_enabled
        ])
    of
        [] ->
            case
                first_error([
                    validate_range(Config, minimum_system_voltage_mv, 3000, 3700, 100),
                    validate_member(Config, boost_exit_battery_voltage_mv, [2500, 2900]),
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
                minimum_system_voltage_mv, Config, 3000 + ((Old band 16#0E) bsr 1) * 100
            ),
            Exit = maps:get(
                boost_exit_battery_voltage_mv,
                Config,
                case bit(Old, 16#01) of
                    true -> 2500;
                    false -> 2900
                end
            ),
            New0 = (Old band bnot 16#0E) bor ((Minimum - 3000) div 100 bsl 1),
            New1 = set_bit(New0, 16#01, Exit =:= 2500),
            New = set_bit(
                New1,
                16#80,
                maps:get(battery_load_enabled, Config, bit(Old, 16#80))
            ),
            write_if_changed(Bus, ?POWER_CONTROL, Old, New);
        Error ->
            Error
    end.

batfet(Bus) ->
    case read_register(Bus, ?BATFET_CONTROL) of
        {ok, Register} ->
            {ok, #{
                connection =>
                    case bit(Register, 16#20) of
                        true -> disconnected;
                        false -> connected
                    end,
                full_system_reset_enabled => bit(Register, 16#04),
                shutdown_delay_seconds =>
                    case bit(Register, 16#08) of
                        true -> 10;
                        false -> 0
                    end,
                raw => Register
            }};
        Error ->
            Error
    end.

configure_batfet(Bus, Config) when is_map(Config) ->
    case unknown_keys(Config, [connection, full_system_reset_enabled, shutdown_delay_seconds]) of
        [] ->
            case
                first_error([
                    validate_member(Config, connection, [connected, disconnected]),
                    validate_boolean(Config, full_system_reset_enabled),
                    validate_member(Config, shutdown_delay_seconds, [0, 10])
                ])
            of
                ok -> configure_batfet_valid(Bus, Config);
                Error -> Error
            end;
        Unknown ->
            {error, {unknown_batfet_options, Unknown}}
    end;
configure_batfet(_Bus, Config) ->
    {error, {invalid_batfet_configuration, Config}}.

configure_batfet_valid(_Bus, Config) when map_size(Config) =:= 0 -> ok;
configure_batfet_valid(Bus, Config) ->
    case read_register(Bus, ?BATFET_CONTROL) of
        {ok, Old} ->
            New0 = set_bit(
                Old,
                16#04,
                maps:get(full_system_reset_enabled, Config, bit(Old, 16#04))
            ),
            Delay = maps:get(
                shutdown_delay_seconds,
                Config,
                case bit(Old, 16#08) of
                    true -> 10;
                    false -> 0
                end
            ),
            New1 = set_bit(New0, 16#08, Delay =:= 10),
            Connection = maps:get(
                connection,
                Config,
                case bit(Old, 16#20) of
                    true -> disconnected;
                    false -> connected
                end
            ),
            New = set_bit(New1, 16#20, Connection =:= disconnected),
            write_if_changed(Bus, ?BATFET_CONTROL, Old, New);
        Error ->
            Error
    end.

watchdog(Bus) ->
    case read_register(Bus, ?CHARGE_TIMER) of
        {ok, Register} ->
            Code = (Register band 16#30) bsr 4,
            {ok, #{
                enabled => Code /= 0,
                timeout_seconds => watchdog_timeout(Code),
                action => reset_charger_registers,
                raw => Register
            }};
        Error ->
            Error
    end.

configure_watchdog(Bus, Config) when is_map(Config) ->
    case unknown_keys(Config, [enabled, timeout_seconds]) of
        [] ->
            case
                first_error([
                    validate_boolean(Config, enabled),
                    validate_member(Config, timeout_seconds, [40, 80, 160])
                ])
            of
                ok -> configure_watchdog_valid(Bus, Config);
                Error -> Error
            end;
        Unknown ->
            {error, {unknown_watchdog_options, Unknown}}
    end;
configure_watchdog(_Bus, Config) ->
    {error, {invalid_watchdog_configuration, Config}}.

configure_watchdog_valid(_Bus, Config) when map_size(Config) =:= 0 -> ok;
configure_watchdog_valid(Bus, Config) ->
    case read_register(Bus, ?CHARGE_TIMER) of
        {ok, Old} ->
            CurrentCode = (Old band 16#30) bsr 4,
            Enabled = maps:get(
                enabled, Config, maps:is_key(timeout_seconds, Config) orelse CurrentCode /= 0
            ),
            Timeout = maps:get(timeout_seconds, Config, watchdog_timeout_default(CurrentCode)),
            Code =
                case Enabled of
                    true -> member_index(Timeout, [40, 80, 160]) + 1;
                    false -> 0
                end,
            New = (Old band bnot 16#30) bor (Code bsl 4),
            write_if_changed(Bus, ?CHARGE_TIMER, Old, New);
        Error ->
            Error
    end.

watchdog_timeout(0) -> disabled;
watchdog_timeout(Code) -> element(Code, {40, 80, 160}).
watchdog_timeout_default(0) -> 40;
watchdog_timeout_default(Code) -> watchdog_timeout(Code).

feed_watchdog(Bus) -> apowers_bus:update_register(Bus, ?POWER_CONTROL, 16#40, 16#40).

faults(Bus) ->
    case read_register(Bus, ?FAULT_STATUS) of
        {ok, Latched} ->
            case read_register(Bus, ?FAULT_STATUS) of
                {ok, Current} ->
                    {ok, #{
                        latched => decode_faults(Latched),
                        current => decode_faults(Current),
                        raw => #{latched => Latched, current => Current}
                    }};
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

decode_faults(Register) ->
    #{
        watchdog_expired => bit(Register, 16#80),
        boost_fault => bit(Register, 16#40),
        charger_fault => charger_fault((Register band 16#30) bsr 4),
        battery_overvoltage => bit(Register, 16#08),
        ntc_fault => ntc_fault(Register band 16#07)
    }.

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
                current_limit_ma => decode_otg_current(Boost band 16#07),
                frequency_hz =>
                    case bit(Converter, 16#20) of
                        true -> 500000;
                        false -> 1500000
                    end,
                pfm_enabled => not bit(Boost, 16#08),
                hot_temperature_threshold_millipercent =>
                    element(((Thresholds band 16#C0) bsr 6) + 1, {34750, 37750, 31250, disabled}),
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
    case
        unknown_keys(Config, [
            enabled,
            voltage_mv,
            current_limit_ma,
            frequency_hz,
            pfm_enabled,
            hot_temperature_threshold_millipercent,
            cold_temperature_threshold_millipercent
        ])
    of
        [] ->
            first_error([
                validate_boolean(Config, enabled),
                validate_range(Config, voltage_mv, 4550, 5510, 64),
                validate_member(Config, current_limit_ma, otg_current_limits()),
                validate_member(Config, frequency_hz, [500000, 1500000]),
                validate_boolean(Config, pfm_enabled),
                validate_member(
                    Config,
                    hot_temperature_threshold_millipercent,
                    [34750, 37750, 31250, disabled]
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
                    CurrentCode = otg_current_code(Config, OldA),
                    case Enabled andalso CurrentCode =:= reserved of
                        true ->
                            {error, {reserved_otg_current_limit, OldA band 16#07}};
                        false ->
                            PFM = maps:get(pfm_enabled, Config, not bit(OldA, 16#08)),
                            NewA =
                                ((Voltage - 4550) div 64 bsl 4) bor
                                    case PFM of
                                        true -> 0;
                                        false -> 16#08
                                    end bor
                                    otg_current_bits(CurrentCode, OldA),
                            Hot = maps:get(
                                hot_temperature_threshold_millipercent,
                                Config,
                                element(
                                    ((Old1 band 16#C0) bsr 6) + 1,
                                    {34750, 37750, 31250, disabled}
                                )
                            ),
                            Cold = maps:get(
                                cold_temperature_threshold_millipercent,
                                Config,
                                case bit(Old1, 16#20) of
                                    true -> 80000;
                                    false -> 77000
                                end
                            ),
                            New1a =
                                (Old1 band 16#3F) bor
                                    (member_index(Hot, [34750, 37750, 31250, disabled]) bsl 6),
                            New1 = set_bit(New1a, 16#20, Cold =:= 80000),
                            Disabled3 = Old3 band bnot 16#20,
                            New3 = set_bit(Disabled3, 16#20, Enabled),
                            apowers_config:execute(
                                otg,
                                changed_register_actions(Bus, [
                                    {otg_disabled, ?POWER_CONTROL, Old3, Disabled3},
                                    {boost_frequency, ?CONVERTER_CONTROL, Old2, New2},
                                    {boost_temperature_thresholds, ?INPUT_VOLTAGE_OFFSET, Old1,
                                        New1},
                                    {boost_limits, ?BOOST_CONTROL, OldA, NewA},
                                    {otg_enabled_state, ?POWER_CONTROL, Disabled3, New3}
                                ])
                            )
                    end
            end;
        Error ->
            Error
    end.

otg_current_limits() -> [500, 750, 1200, 1400, 1650, 1875, 2150].
decode_otg_current(7) -> reserved;
decode_otg_current(Code) -> element(Code + 1, list_to_tuple(otg_current_limits())).

otg_current_code(Config, Old) ->
    case maps:find(current_limit_ma, Config) of
        {ok, Current} ->
            member_index(Current, otg_current_limits());
        error ->
            case Old band 16#07 of
                7 -> reserved;
                Code -> Code
            end
    end.

otg_current_bits(reserved, Old) -> Old band 16#07;
otg_current_bits(Code, _Old) -> Code.

input_current_optimizer(Bus) ->
    case
        read_register_map(Bus, [
            {converter, ?CONVERTER_CONTROL},
            {dpm, ?DPM_STATUS},
            {part, ?PART_INFORMATION}
        ])
    of
        {ok, #{converter := Converter, dpm := Dpm, part := Part}} ->
            {ok, #{
                enabled => bit(Converter, 16#10),
                optimized => bit(Part, 16#40),
                effective_current_limit_ma => 100 + (Dpm band 16#3F) * 50,
                input_voltage_limited => bit(Dpm, 16#80),
                input_current_limited => bit(Dpm, 16#40),
                raw => #{converter => Converter, dpm => Dpm, part => Part}
            }};
        Error ->
            Error
    end.

configure_input_current_optimizer(Bus, Config) when is_map(Config) ->
    case unknown_keys(Config, [enabled]) of
        [] ->
            case maps:find(enabled, Config) of
                {ok, Enabled} when is_boolean(Enabled) ->
                    apowers_bus:update_register(
                        Bus,
                        ?CONVERTER_CONTROL,
                        16#10,
                        case Enabled of
                            true -> 16#10;
                            false -> 0
                        end
                    );
                {ok, Enabled} ->
                    {error, {invalid_boolean, enabled, Enabled}};
                error ->
                    {error, {missing_input_current_optimizer_option, enabled}}
            end;
        Unknown ->
            {error, {unknown_input_current_optimizer_options, Unknown}}
    end;
configure_input_current_optimizer(_Bus, Config) ->
    {error, {invalid_input_current_optimizer_configuration, Config}}.

run_input_current_optimizer(Bus) ->
    case read_register(Bus, ?CONVERTER_CONTROL) of
        {ok, Register} ->
            case bit(Register, 16#10) of
                true -> apowers_bus:update_register(Bus, ?BATFET_CONTROL, 16#80, 16#80);
                false -> {error, input_current_optimizer_disabled}
            end;
        Error ->
            Error
    end.

force_input_detection(Bus) ->
    apowers_bus:update_register(Bus, ?CONVERTER_CONTROL, 16#02, 16#02).

pumpx(Bus) ->
    case read_register_map(Bus, [{current, ?CHARGE_CURRENT}, {control, ?BATFET_CONTROL}]) of
        {ok, #{current := Current, control := Control}} ->
            {ok, #{
                enabled => bit(Current, 16#80),
                voltage_up_active => bit(Control, 16#02),
                voltage_down_active => bit(Control, 16#01),
                raw => #{current => Current, control => Control}
            }};
        Error ->
            Error
    end.

configure_pumpx(Bus, Config) when is_map(Config) ->
    case unknown_keys(Config, [enabled]) of
        [] ->
            case maps:find(enabled, Config) of
                {ok, Enabled} when is_boolean(Enabled) ->
                    apowers_bus:update_register(
                        Bus,
                        ?CHARGE_CURRENT,
                        16#80,
                        case Enabled of
                            true -> 16#80;
                            false -> 0
                        end
                    );
                {ok, Enabled} ->
                    {error, {invalid_boolean, enabled, Enabled}};
                error ->
                    {error, {missing_pumpx_option, enabled}}
            end;
        Unknown ->
            {error, {unknown_pumpx_options, Unknown}}
    end;
configure_pumpx(_Bus, Config) ->
    {error, {invalid_pumpx_configuration, Config}}.

run_pumpx(Bus, Direction) when Direction =:= up; Direction =:= down ->
    case read_register(Bus, ?CHARGE_CURRENT) of
        {ok, Register} ->
            case bit(Register, 16#80) of
                true ->
                    Mask =
                        case Direction of
                            up -> 16#02;
                            down -> 16#01
                        end,
                    apowers_bus:update_register(Bus, ?BATFET_CONTROL, Mask, Mask);
                false ->
                    {error, pumpx_disabled}
            end;
        Error ->
            Error
    end;
run_pumpx(_Bus, Direction) ->
    {error, {invalid_pumpx_direction, Direction}}.

input_source(0) -> none;
input_source(1) -> usb_host_sdp;
input_source(2) -> adapter;
input_source(7) -> otg;
input_source(Code) -> {unknown, Code}.

charger_state(0) -> not_charging;
charger_state(1) -> precharge;
charger_state(2) -> fast_charge;
charger_state(3) -> complete.

charger_fault(0) -> none;
charger_fault(1) -> input;
charger_fault(2) -> thermal_shutdown;
charger_fault(3) -> safety_timer_expired.

ntc_fault(0) -> normal;
ntc_fault(1) -> boost_cold;
ntc_fault(2) -> warm;
ntc_fault(3) -> cool;
ntc_fault(4) -> boost_hot;
ntc_fault(5) -> cold;
ntc_fault(6) -> hot;
ntc_fault(Code) -> {unknown, Code}.

presence(false, _Good) -> absent;
presence(true, false) -> present;
presence(true, true) -> good.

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

select(Keys, Map) -> maps:from_list([{Key, maps:get(Key, Map)} || Key <- Keys]).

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

unsupported(Feature, State) -> {{error, {unsupported, Feature}}, State}.
result(Reply, State) -> {Reply, State}.
