%% SPDX-License-Identifier: MIT
%% @private
%% @doc AXP2101 backend for the unified APowers API.
-module(apowers_axp2101).
-behaviour(apowers_backend).

-export([
    model/0,
    default_address/0,
    candidate_addresses/0,
    chip_id/0,
    capabilities/0,
    probe/1,
    init/1,
    handle_request/3
]).

-define(CHIP_ID_REGISTER, 16#03).
-define(CHIP_ID_VALUE, 16#4A).
-define(COMMON_CONFIG, 16#10).
-define(BATFET_CONTROL, 16#12).
-define(MINIMUM_SYSTEM_VOLTAGE, 16#14).
-define(CHARGE_CONTROL, 16#18).
-define(WATCHDOG_CONTROL, 16#19).
-define(LOW_BATTERY_THRESHOLDS, 16#1A).
-define(DCDC_VOLTAGE_FAULT_CONTROL, 16#23).
-define(INPUT_VOLTAGE_LIMIT, 16#15).
-define(INPUT_CURRENT_LIMIT, 16#16).
-define(POWER_OFF_ENABLE, 16#22).
-define(POWER_DOWN_VOLTAGE, 16#24).
-define(SLEEP_CONTROL, 16#26).
-define(POWER_KEY_CONTROL, 16#27).
-define(ADC_CONTROL, 16#30).
-define(ADC_DATA, 16#34).
-define(IRQ_ENABLE1, 16#40).
-define(IRQ_STATUS1, 16#48).
-define(PRECHARGE_CURRENT, 16#61).
-define(CHARGE_CURRENT, 16#62).
-define(TERMINATION_CURRENT, 16#63).
-define(CHARGE_TARGET, 16#64).
-define(CHARGER_THERMAL_THRESHOLD, 16#65).
-define(BATTERY_DETECTION, 16#68).
-define(CHARGING_LED_CONTROL, 16#69).
-define(BUTTON_BATTERY_VOLTAGE, 16#6A).
-define(DCDC_ENABLE, 16#80).
-define(DCDC_WORK_MODE, 16#81).
-define(DCDC_VOLTAGE1, 16#82).
-define(LDO_ENABLE1, 16#90).
-define(LDO_VOLTAGE1, 16#92).
-define(BATTERY_PERCENT, 16#A4).

model() -> axp2101.
default_address() -> 16#34.
candidate_addresses() -> [default_address()].
chip_id() -> ?CHIP_ID_VALUE.

capabilities() ->
    #{
        model => axp2101,
        rails => rail_capabilities(),
        charger => #{
            current_ma => charge_currents(),
            target_mv => [4000, 4100, 4200, 4350, 4400],
            unsafe_target_mv => [4350, 4400],
            precharge_current_ma => #{ranges => [{0, 200, 25}]},
            termination_current_ma => #{ranges => [{0, 200, 25}]},
            thermal_regulation_celsius => [60, 80, 100, 120],
            vsys_dpm_mv => #{ranges => [{4100, 4800, 100}]}
        },
        vbus => #{
            current_limit_ma => [100, 500, 900, 1000, 1500, 2000],
            voltage_limit_mv => #{ranges => [{3880, 5080, 80}]}
        },
        power_key => power_key_capabilities(),
        charging_led => #{modes => charging_led_modes()},
        batfet => #{power_off_on_battery_enabled => true},
        watchdog => watchdog_capabilities(),
        battery_thresholds => battery_threshold_capabilities(),
        backup_charger => button_battery_charger_capabilities(),
        dcdc_policy => dcdc_policy_capabilities(),
        adc => #{channels => adc_channels()},
        measurements => [battery_voltage, battery_percent, vbus, system_voltage, temperature, ts],
        interrupts => interrupt_events(),
        features => [
            adc,
            battery_detection,
            battery_percent,
            battery_thresholds,
            backup_charger,
            batfet,
            charger,
            charging_led,
            dcdc_policy,
            interrupts,
            output_protection,
            over_temperature_shutdown,
            power_key,
            reset,
            shutdown,
            sleep,
            disable_sleep,
            vbus_limits,
            wakeup,
            watchdog
        ]
    }.

probe(Bus) ->
    case apowers_bus:read_register(Bus, ?CHIP_ID_REGISTER) of
        {ok, ?CHIP_ID_VALUE} ->
            {ok, #{chip => axp2101, chip_id => ?CHIP_ID_VALUE, address => apowers_bus:address(Bus)}};
        {ok, ChipId} ->
            {error, {unexpected_chip_id, ChipId}};
        Error ->
            Error
    end.

init(_Bus) -> {ok, #{}}.

handle_request(probe, Bus, State) ->
    result(probe(Bus), State);
handle_request(status, Bus, State) ->
    result(status(Bus), State);
handle_request(rails, Bus, State) ->
    result(rails(Bus), State);
handle_request({rail, Rail}, Bus, State) ->
    case rails(Bus) of
        {ok, Rails} ->
            case maps:find(Rail, Rails) of
                {ok, Value} -> {{ok, Value}, State};
                error -> {{error, {unsupported_rail, Rail}}, State}
            end;
        Error ->
            {Error, State}
    end;
handle_request({configure_rails, Config}, Bus, State) ->
    result(configure_rails(Bus, Config), State);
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
handle_request(power_key_policy, Bus, State) ->
    result(power_key_policy(Bus), State);
handle_request({configure_power_key, Config}, Bus, State) ->
    result(configure_power_key(Bus, Config), State);
handle_request(charging_led, Bus, State) ->
    result(charging_led(Bus), State);
handle_request({configure_charging_led, Config}, Bus, State) ->
    result(configure_charging_led(Bus, Config), State);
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
handle_request(battery_thresholds, Bus, State) ->
    result(battery_thresholds(Bus), State);
handle_request({configure_battery_thresholds, Config}, Bus, State) ->
    result(configure_battery_thresholds(Bus, Config), State);
handle_request(dcdc_policy, Bus, State) ->
    result(dcdc_policy(Bus), State);
handle_request({configure_dcdc_policy, Config}, Bus, State) ->
    result(configure_dcdc_policy(Bus, Config), State);
handle_request(timer, _Bus, State) ->
    {{error, {unsupported, timer}}, State};
handle_request({configure_timer, _Config}, _Bus, State) ->
    {{error, {unsupported, timer}}, State};
handle_request(clear_timer_flag, _Bus, State) ->
    {{error, {unsupported, timer}}, State};
handle_request(backup_charger, Bus, State) ->
    result(backup_charger(Bus), State);
handle_request({configure_backup_charger, Config}, Bus, State) ->
    result(configure_backup_charger(Bus, Config), State);
handle_request(scratch_buffer, _Bus, State) ->
    {{error, {unsupported, scratch_buffer}}, State};
handle_request({read_scratch_buffer, _Offset, _Length}, _Bus, State) ->
    {{error, {unsupported, scratch_buffer}}, State};
handle_request({write_scratch_buffer, _Offset, _Data}, _Bus, State) ->
    {{error, {unsupported, scratch_buffer}}, State};
handle_request(coulomb_counter, _Bus, State) ->
    {{error, {unsupported, coulomb_counter}}, State};
handle_request({set_coulomb_counter_state, _CounterState}, _Bus, State) ->
    {{error, {unsupported, coulomb_counter}}, State};
handle_request(clear_coulomb_counter, _Bus, State) ->
    {{error, {unsupported, coulomb_counter}}, State};
handle_request(interrupt_mask, Bus, State) ->
    result(read_interrupts(Bus, enable), State);
handle_request(interrupt_status, Bus, State) ->
    result(read_interrupts(Bus, status), State);
handle_request({set_interrupts_enabled, Events, Enabled}, Bus, State) ->
    result(set_interrupts_enabled(Bus, Events, Enabled), State);
handle_request(clear_interrupts, Bus, State) ->
    result(clear_interrupts(Bus), State);
handle_request(reset, Bus, State) ->
    result(apowers_bus:update_register(Bus, ?COMMON_CONFIG, 16#02, 16#02), State);
handle_request(wakeup, Bus, State) ->
    result(apowers_bus:update_register(Bus, ?SLEEP_CONTROL, 16#02, 16#02), State);
handle_request(disable_sleep, Bus, State) ->
    result(apowers_bus:update_register(Bus, ?SLEEP_CONTROL, 16#01, 0), State);
handle_request(sleep, Bus, State) ->
    result(apowers_bus:update_register(Bus, ?SLEEP_CONTROL, 1, 1), State);
handle_request(shutdown, Bus, State) ->
    result(apowers_bus:update_register(Bus, ?COMMON_CONFIG, 1, 1), State);
handle_request(Request, _Bus, State) ->
    {{error, {unsupported_request, Request}}, State}.

status(Bus) ->
    case apowers_bus:read_registers(Bus, 0, 2) of
        {ok, <<Status1:8, Status2:8>>} ->
            BatteryPresent = bit(Status1, 16#08),
            Direction = power_direction(Status2 bsr 5),
            VbusPresent = not bit(Status2, 16#08),
            {ok, #{
                vbus => presence(VbusPresent, bit(Status1, 16#20)),
                battery => boolean_presence(BatteryPresent),
                battery_current_direction =>
                    case BatteryPresent of
                        true -> Direction;
                        false -> none
                    end,
                charger => charger_status(Status2 band 16#07, BatteryPresent),
                batfet_connection => batfet_connection(Status1),
                battery_active_mode => bit(Status1, 16#04),
                thermal_regulation => bit(Status1, 16#02),
                input_current_limited => bit(Status1, 16#01),
                power_on => bit(Status2, 16#10),
                raw => #{status1 => Status1, status2 => Status2}
            }};
        Error ->
            Error
    end.

power_direction(1) -> charging;
power_direction(2) -> discharging;
power_direction(_) -> idle.

charger_status(_Code, false) -> no_battery;
charger_status(0, true) -> trickle;
charger_status(1, true) -> precharge;
charger_status(2, true) -> constant_current;
charger_status(3, true) -> constant_voltage;
charger_status(4, true) -> complete;
charger_status(5, true) -> stopped;
charger_status(Code, true) -> {unknown, Code}.

presence(false, _Good) -> absent;
presence(true, false) -> present;
presence(true, true) -> good.
boolean_presence(true) -> present;
boolean_presence(false) -> absent.

batfet_connection(Status) ->
    case bit(Status, 16#10) of
        false -> connected;
        true -> disconnected
    end.

batfet(Bus) ->
    case apowers_bus:read_register(Bus, 16#00) of
        {ok, Status} ->
            case apowers_bus:read_register(Bus, ?BATFET_CONTROL) of
                {ok, Control} ->
                    {ok, #{
                        connection => batfet_connection(Status),
                        power_off_on_battery_enabled => bit(Control, 16#08),
                        raw => #{status => Status, control => Control}
                    }};
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

configure_batfet(Bus, Config) when is_map(Config) ->
    case unknown_keys(Config, [power_off_on_battery_enabled]) of
        [] ->
            case maps:find(power_off_on_battery_enabled, Config) of
                {ok, Enabled} when is_boolean(Enabled) ->
                    Bits =
                        case Enabled of
                            true -> 16#08;
                            false -> 0
                        end,
                    apowers_bus:update_register(
                        Bus, ?BATFET_CONTROL, 16#08, Bits
                    );
                {ok, Enabled} ->
                    {error, {
                        invalid_batfet_power_off_on_battery_enabled, Enabled
                    }};
                error ->
                    {error, {missing_batfet_option, power_off_on_battery_enabled}}
            end;
        Unknown ->
            {error, {unknown_batfet_options, Unknown}}
    end;
configure_batfet(_Bus, Config) ->
    {error, {invalid_batfet_configuration, Config}}.

watchdog(Bus) ->
    case apowers_bus:read_registers(Bus, ?CHARGE_CONTROL, 2) of
        {ok, <<Enable:8, Control:8>>} ->
            {ok, #{
                enabled => bit(Enable, 16#01),
                timeout_seconds => watchdog_timeout(Control band 16#07),
                action => watchdog_action((Control band 16#30) bsr 4),
                raw => #{enable => Enable, control => Control}
            }};
        Error ->
            Error
    end.

configure_watchdog(_Bus, Config) when is_map(Config), map_size(Config) =:= 0 ->
    {error, empty_watchdog_configuration};
configure_watchdog(Bus, Config) when is_map(Config) ->
    case validate_watchdog_config(Config) of
        {ok, Values} ->
            apowers_config:execute(watchdog, watchdog_actions(Bus, Values));
        Error ->
            Error
    end;
configure_watchdog(_Bus, Config) ->
    {error, {invalid_watchdog_configuration, Config}}.

validate_watchdog_config(Config) ->
    case unknown_keys(Config, [enabled, timeout_seconds, action]) of
        [] ->
            case
                first_error([
                    validate_boolean(Config, enabled),
                    validate_member(
                        Config,
                        timeout_seconds,
                        maps:get(timeout_seconds, watchdog_capabilities())
                    ),
                    validate_member(Config, action, maps:get(actions, watchdog_capabilities()))
                ])
            of
                ok -> {ok, Config};
                Error -> Error
            end;
        Unknown ->
            {error, {unknown_watchdog_options, Unknown}}
    end.

watchdog_actions(Bus, Values) ->
    Disable =
        case maps:find(enabled, Values) of
            {ok, false} -> [watchdog_enable_action(Bus, false)];
            _ -> []
        end,
    Settings =
        case maps:is_key(timeout_seconds, Values) orelse maps:is_key(action, Values) of
            true -> [{settings, fun() -> set_watchdog_settings(Bus, Values) end}];
            false -> []
        end,
    Enable =
        case maps:find(enabled, Values) of
            {ok, true} -> [watchdog_enable_action(Bus, true)];
            _ -> []
        end,
    Disable ++ Settings ++ Enable.

watchdog_enable_action(Bus, Enabled) ->
    {{enabled, Enabled}, fun() ->
        Bits =
            case Enabled of
                true -> 1;
                false -> 0
            end,
        apowers_bus:update_register(Bus, ?CHARGE_CONTROL, 16#01, Bits)
    end}.

set_watchdog_settings(Bus, Values) ->
    case apowers_bus:read_register(Bus, ?WATCHDOG_CONTROL) of
        {ok, Old} ->
            Timeout = maps:get(timeout_seconds, Values, watchdog_timeout(Old band 16#07)),
            Action = maps:get(action, Values, watchdog_action((Old band 16#30) bsr 4)),
            Bits = watchdog_timeout_bits(Timeout) bor (watchdog_action_bits(Action) bsl 4),
            apowers_bus:write_register(Bus, ?WATCHDOG_CONTROL, (Old band 16#C0) bor Bits);
        Error ->
            Error
    end.

feed_watchdog(Bus) ->
    case apowers_bus:read_register(Bus, ?CHARGE_CONTROL) of
        {ok, Enable} when Enable band 16#01 =/= 0 ->
            apowers_bus:update_register(Bus, ?WATCHDOG_CONTROL, 16#08, 16#08);
        {ok, _Enable} ->
            {error, watchdog_disabled};
        Error ->
            Error
    end.

watchdog_capabilities() ->
    #{
        timeout_seconds => [1, 2, 4, 8, 16, 32, 64, 128],
        actions => [
            interrupt_only,
            interrupt_and_system_reset,
            interrupt_reset_and_pull_pwrok,
            interrupt_reset_and_power_cycle_outputs
        ]
    }.

watchdog_timeout(Bits) -> 1 bsl Bits.

watchdog_timeout_bits(1) -> 0;
watchdog_timeout_bits(2) -> 1;
watchdog_timeout_bits(4) -> 2;
watchdog_timeout_bits(8) -> 3;
watchdog_timeout_bits(16) -> 4;
watchdog_timeout_bits(32) -> 5;
watchdog_timeout_bits(64) -> 6;
watchdog_timeout_bits(128) -> 7.

watchdog_action(0) -> interrupt_only;
watchdog_action(1) -> interrupt_and_system_reset;
watchdog_action(2) -> interrupt_reset_and_pull_pwrok;
watchdog_action(3) -> interrupt_reset_and_power_cycle_outputs.

watchdog_action_bits(interrupt_only) -> 0;
watchdog_action_bits(interrupt_and_system_reset) -> 1;
watchdog_action_bits(interrupt_reset_and_pull_pwrok) -> 2;
watchdog_action_bits(interrupt_reset_and_power_cycle_outputs) -> 3.

battery_thresholds(Bus) ->
    case apowers_bus:read_register(Bus, ?LOW_BATTERY_THRESHOLDS) of
        {ok, Register} ->
            {ok, #{
                warning_percent => 5 + ((Register band 16#F0) bsr 4),
                shutdown_percent => Register band 16#0F,
                raw => Register
            }};
        Error ->
            Error
    end.

configure_battery_thresholds(_Bus, Config) when is_map(Config), map_size(Config) =:= 0 ->
    {error, empty_battery_threshold_configuration};
configure_battery_thresholds(Bus, Config) when is_map(Config) ->
    case unknown_keys(Config, [warning_percent, shutdown_percent]) of
        [] ->
            case
                first_error([
                    validate_range(Config, warning_percent, 5, 20, 1),
                    validate_range(Config, shutdown_percent, 0, 15, 1)
                ])
            of
                ok -> set_battery_thresholds(Bus, Config);
                Error -> Error
            end;
        Unknown ->
            {error, {unknown_battery_threshold_options, Unknown}}
    end;
configure_battery_thresholds(_Bus, Config) ->
    {error, {invalid_battery_threshold_configuration, Config}}.

set_battery_thresholds(Bus, Config) ->
    case apowers_bus:read_register(Bus, ?LOW_BATTERY_THRESHOLDS) of
        {ok, Old} ->
            Warning = maps:get(warning_percent, Config, 5 + ((Old band 16#F0) bsr 4)),
            Shutdown = maps:get(shutdown_percent, Config, Old band 16#0F),
            case Warning > Shutdown of
                true ->
                    New = ((Warning - 5) bsl 4) bor Shutdown,
                    apowers_bus:write_register(Bus, ?LOW_BATTERY_THRESHOLDS, New);
                false ->
                    {error, {invalid_battery_threshold_order, Warning, Shutdown}}
            end;
        Error ->
            Error
    end.

battery_threshold_capabilities() ->
    #{
        warning_percent => #{ranges => [{5, 20, 1}]},
        shutdown_percent => #{ranges => [{0, 15, 1}]},
        constraint => warning_percent_greater_than_shutdown_percent
    }.

backup_charger(Bus) ->
    case apowers_bus:read_register(Bus, ?CHARGE_CONTROL) of
        {ok, Control} ->
            case apowers_bus:read_register(Bus, ?BUTTON_BATTERY_VOLTAGE) of
                {ok, Voltage} ->
                    {ok, #{
                        enabled => bit(Control, 16#04),
                        target_mv => 2600 + (Voltage band 16#07) * 100,
                        raw => #{control => Control, voltage => Voltage}
                    }};
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

configure_backup_charger(_Bus, Config) when is_map(Config), map_size(Config) =:= 0 ->
    {error, empty_backup_charger_configuration};
configure_backup_charger(Bus, Config) when is_map(Config) ->
    case unknown_keys(Config, [enabled, target_mv]) of
        [] ->
            case
                first_error([
                    validate_boolean(Config, enabled),
                    validate_range(Config, target_mv, 2600, 3300, 100)
                ])
            of
                ok -> apply_backup_charger(Bus, Config);
                Error -> Error
            end;
        Unknown ->
            {error, {unknown_backup_charger_options, Unknown}}
    end;
configure_backup_charger(_Bus, Config) ->
    {error, {invalid_backup_charger_configuration, Config}}.

apply_backup_charger(Bus, Config) ->
    case apowers_bus:read_register(Bus, ?CHARGE_CONTROL) of
        {ok, Control} ->
            case apowers_bus:read_register(Bus, ?BUTTON_BATTERY_VOLTAGE) of
                {ok, Voltage} ->
                    WasEnabled = bit(Control, 16#04),
                    FinalEnabled = maps:get(enabled, Config, WasEnabled),
                    DisabledControl = Control band bnot 16#04,
                    FinalControl = DisabledControl bor bool_bits(FinalEnabled, 16#04),
                    Target = maps:get(target_mv, Config, 2600 + (Voltage band 16#07) * 100),
                    FinalVoltage = (Voltage band 16#F8) bor ((Target - 2600) div 100),
                    Actions = backup_charger_actions(
                        Bus,
                        Control,
                        DisabledControl,
                        FinalControl,
                        Voltage,
                        FinalVoltage
                    ),
                    apowers_config:execute(backup_charger, Actions);
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

backup_charger_actions(Bus, Control, DisabledControl, FinalControl, Voltage, FinalVoltage) when
    Voltage =/= FinalVoltage
->
    changed_register_actions(Bus, [
        {charger_disabled, ?CHARGE_CONTROL, Control, DisabledControl},
        {target_voltage, ?BUTTON_BATTERY_VOLTAGE, Voltage, FinalVoltage},
        {charger_enabled_state, ?CHARGE_CONTROL, DisabledControl, FinalControl}
    ]);
backup_charger_actions(Bus, Control, _DisabledControl, FinalControl, _Voltage, _FinalVoltage) ->
    changed_register_actions(Bus, [
        {charger_enabled_state, ?CHARGE_CONTROL, Control, FinalControl}
    ]).

button_battery_charger_capabilities() ->
    #{target_mv => #{ranges => [{2600, 3300, 100}]}}.

dcdc_policy(Bus) ->
    case read_dcdc_policy_registers(Bus) of
        {ok, Common, Fault, Dcdc, WorkMode} ->
            {ok, #{
                forced_ccm_enabled => bit(Dcdc, 16#40),
                voltage_ramp_step_nanoseconds =>
                    case bit(Dcdc, 16#20) of
                        false -> 15625;
                        true -> 31250
                    end,
                output_discharge_enabled => bit(Common, 16#20),
                over_voltage_shutdown_enabled => bit(Fault, 16#20),
                under_voltage_shutdown => under_voltage_shutdown(Fault),
                under_voltage_debounce_microseconds =>
                    element((WorkMode band 16#03) + 1, {60, 120, 180, 240}),
                raw => #{common => Common, fault => Fault, dcdc => Dcdc, work_mode => WorkMode}
            }};
        Error ->
            Error
    end.

configure_dcdc_policy(_Bus, Config) when is_map(Config), map_size(Config) =:= 0 ->
    {error, empty_dcdc_policy_configuration};
configure_dcdc_policy(Bus, Config) when is_map(Config) ->
    case validate_dcdc_policy(Config) of
        ok -> apply_dcdc_policy(Bus, Config);
        Error -> Error
    end;
configure_dcdc_policy(_Bus, Config) ->
    {error, {invalid_dcdc_policy_configuration, Config}}.

validate_dcdc_policy(Config) ->
    Allowed = [
        forced_ccm_enabled,
        voltage_ramp_step_nanoseconds,
        output_discharge_enabled,
        over_voltage_shutdown_enabled,
        under_voltage_shutdown,
        under_voltage_debounce_microseconds
    ],
    case unknown_keys(Config, Allowed) of
        [] ->
            first_error([
                validate_boolean(Config, forced_ccm_enabled),
                validate_member(Config, voltage_ramp_step_nanoseconds, [15625, 31250]),
                validate_boolean(Config, output_discharge_enabled),
                validate_boolean(Config, over_voltage_shutdown_enabled),
                validate_under_voltage_shutdown(maps:find(under_voltage_shutdown, Config)),
                validate_member(
                    Config, under_voltage_debounce_microseconds, [60, 120, 180, 240]
                )
            ]);
        Unknown ->
            {error, {unknown_dcdc_policy_options, Unknown}}
    end.

validate_under_voltage_shutdown(error) ->
    ok;
validate_under_voltage_shutdown({ok, Config}) when is_map(Config) ->
    Rails = [dcdc1, dcdc2, dcdc3, dcdc4, dcdc5],
    case unknown_keys(Config, Rails) of
        [] ->
            first_error([validate_boolean(Config, Rail) || Rail <- Rails]);
        Unknown ->
            {error, {unknown_dcdc_under_voltage_rails, Unknown}}
    end;
validate_under_voltage_shutdown({ok, Config}) ->
    {error, {invalid_dcdc_under_voltage_configuration, Config}}.

apply_dcdc_policy(Bus, Config) ->
    case read_dcdc_policy_registers(Bus) of
        {ok, Common, Fault, Dcdc, WorkMode} ->
            NewCommon = boolean_register(Common, Config, output_discharge_enabled, 16#20),
            NewFault = under_voltage_fault_register(
                boolean_register(Fault, Config, over_voltage_shutdown_enabled, 16#20), Config
            ),
            NewDcdc0 = boolean_register(Dcdc, Config, forced_ccm_enabled, 16#40),
            NewDcdc =
                case maps:find(voltage_ramp_step_nanoseconds, Config) of
                    error -> NewDcdc0;
                    {ok, 15625} -> NewDcdc0 band bnot 16#20;
                    {ok, 31250} -> NewDcdc0 bor 16#20
                end,
            NewWorkMode =
                case maps:find(under_voltage_debounce_microseconds, Config) of
                    error -> WorkMode;
                    {ok, Microseconds} -> (WorkMode band 16#FC) bor ((Microseconds div 60) - 1)
                end,
            Actions = changed_register_actions(Bus, [
                {output_discharge, ?COMMON_CONFIG, Common, NewCommon},
                {voltage_fault, ?DCDC_VOLTAGE_FAULT_CONTROL, Fault, NewFault},
                {dcdc_control, ?DCDC_ENABLE, Dcdc, NewDcdc},
                {under_voltage_debounce, ?DCDC_WORK_MODE, WorkMode, NewWorkMode}
            ]),
            apowers_config:execute(dcdc_policy, Actions);
        Error ->
            Error
    end.

read_dcdc_policy_registers(Bus) ->
    case apowers_bus:read_register(Bus, ?COMMON_CONFIG) of
        {ok, Common} ->
            case apowers_bus:read_register(Bus, ?DCDC_VOLTAGE_FAULT_CONTROL) of
                {ok, Fault} ->
                    case apowers_bus:read_registers(Bus, ?DCDC_ENABLE, 2) of
                        {ok, <<Dcdc:8, WorkMode:8>>} ->
                            {ok, Common, Fault, Dcdc, WorkMode};
                        Error ->
                            Error
                    end;
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

boolean_register(Old, Config, Key, Mask) ->
    case maps:find(Key, Config) of
        error -> Old;
        {ok, Enabled} -> (Old band bnot Mask) bor bool_bits(Enabled, Mask)
    end.

under_voltage_fault_register(Fault, Config) ->
    case maps:find(under_voltage_shutdown, Config) of
        error ->
            Fault;
        {ok, Rails} ->
            lists:foldl(
                fun({Rail, Bit}, Value) -> boolean_register(Value, Rails, Rail, 1 bsl Bit) end,
                Fault,
                [{dcdc1, 0}, {dcdc2, 1}, {dcdc3, 2}, {dcdc4, 3}, {dcdc5, 4}]
            )
    end.

under_voltage_shutdown(Fault) ->
    #{
        dcdc1 => bit(Fault, 16#01),
        dcdc2 => bit(Fault, 16#02),
        dcdc3 => bit(Fault, 16#04),
        dcdc4 => bit(Fault, 16#08),
        dcdc5 => bit(Fault, 16#10)
    }.

dcdc_policy_capabilities() ->
    #{
        forced_ccm_enabled => true,
        voltage_ramp_step_nanoseconds => [15625, 31250],
        output_discharge_enabled => true,
        over_voltage_shutdown_enabled => true,
        under_voltage_shutdown_rails => [dcdc1, dcdc2, dcdc3, dcdc4, dcdc5],
        under_voltage_debounce_microseconds => [60, 120, 180, 240]
    }.

rails(Bus) ->
    case apowers_bus:read_registers(Bus, ?DCDC_ENABLE, 7) of
        {ok, <<DcEnable:8, WorkModes:8, Dc1:8, Dc2:8, Dc3:8, Dc4:8, Dc5:8>>} ->
            case apowers_bus:read_registers(Bus, ?LDO_ENABLE1, 11) of
                {ok,
                    <<LdoEnable1:8, LdoEnable2:8, Aldo1:8, Aldo2:8, Aldo3:8, Aldo4:8, Bldo1:8,
                        Bldo2:8, Cpu:8, Dldo1:8, Dldo2:8>>} ->
                    {ok, #{
                        dcdc1 => dcdc_value(DcEnable, 0, decode_dcdc1(Dc1), WorkModes, 2),
                        dcdc2 => (dcdc_value(
                            DcEnable, 1, decode_dcdc2(Dc2), WorkModes, 3
                        ))#{
                            voltage_ramp => #{enabled => bit(Dc2, 16#80)}
                        },
                        dcdc3 => (dcdc_value(
                            DcEnable, 2, decode_dcdc3(Dc3), WorkModes, 4
                        ))#{
                            voltage_ramp => #{enabled => bit(Dc3, 16#80)}
                        },
                        dcdc4 => dcdc_value(DcEnable, 3, decode_dcdc4(Dc4), WorkModes, 5),
                        dcdc5 => rail_value(DcEnable, 4, decode_dcdc5(Dc5)),
                        aldo1 => rail_value(LdoEnable1, 0, decode_ldo(Aldo1, 500, 100)),
                        aldo2 => rail_value(LdoEnable1, 1, decode_ldo(Aldo2, 500, 100)),
                        aldo3 => rail_value(LdoEnable1, 2, decode_ldo(Aldo3, 500, 100)),
                        aldo4 => rail_value(LdoEnable1, 3, decode_ldo(Aldo4, 500, 100)),
                        bldo1 => rail_value(LdoEnable1, 4, decode_ldo(Bldo1, 500, 100)),
                        bldo2 => rail_value(LdoEnable1, 5, decode_ldo(Bldo2, 500, 100)),
                        cpusldo => rail_value(LdoEnable1, 6, decode_ldo(Cpu, 500, 50)),
                        dldo1 => rail_value(LdoEnable1, 7, decode_ldo(Dldo1, 500, 100)),
                        dldo2 => rail_value(LdoEnable2, 0, decode_ldo(Dldo2, 500, 100))
                    }};
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

rail_value(EnableRegister, Bit, Millivolts) ->
    #{enabled => bit(EnableRegister, 1 bsl Bit), voltage_mv => Millivolts}.

dcdc_value(EnableRegister, Bit, Millivolts, WorkModes, WorkModeBit) ->
    (rail_value(EnableRegister, Bit, Millivolts))#{
        work_mode =>
            case bit(WorkModes, 1 bsl WorkModeBit) of
                true -> pwm;
                false -> automatic
            end
    }.

configure_rails(Bus, Config) ->
    case apowers_rail:plan(Config, rail_capabilities()) of
        {ok, Actions} -> apply_rail_actions(Bus, Actions);
        Error -> Error
    end.

apply_rail_actions(Bus, Actions) ->
    apowers_config:execute(rails, [
        {Action, fun() -> apply_rail_action(Bus, Action) end}
     || Action <- Actions
    ]).

apply_rail_action(Bus, {enabled, Rail, Enabled}) ->
    set_rail_enabled(Bus, Rail, Enabled);
apply_rail_action(Bus, {work_mode, Rail, WorkMode}) ->
    set_rail_work_mode(Bus, Rail, WorkMode);
apply_rail_action(Bus, {voltage_ramp, Rail, Config}) ->
    set_rail_voltage_ramp(Bus, Rail, Config);
apply_rail_action(Bus, {voltage_mv, Rail, Millivolts}) ->
    set_rail_voltage(Bus, Rail, Millivolts).

set_rail_work_mode(Bus, Rail, WorkMode) ->
    case dcdc_work_mode_mask(Rail) of
        {ok, Mask} ->
            Bits =
                case WorkMode of
                    automatic -> 0;
                    pwm -> Mask
                end,
            apowers_bus:update_register(Bus, ?DCDC_WORK_MODE, Mask, Bits);
        error ->
            {error, {unsupported, {rail_work_mode, Rail}}}
    end.

dcdc_work_mode_mask(dcdc1) -> {ok, 16#04};
dcdc_work_mode_mask(dcdc2) -> {ok, 16#08};
dcdc_work_mode_mask(dcdc3) -> {ok, 16#10};
dcdc_work_mode_mask(dcdc4) -> {ok, 16#20};
dcdc_work_mode_mask(_Rail) -> error.

set_rail_voltage_ramp(Bus, dcdc2, Config) ->
    set_rail_voltage_ramp_register(Bus, ?DCDC_VOLTAGE1 + 1, Config);
set_rail_voltage_ramp(Bus, dcdc3, Config) ->
    set_rail_voltage_ramp_register(Bus, ?DCDC_VOLTAGE1 + 2, Config);
set_rail_voltage_ramp(_Bus, Rail, _Config) ->
    {error, {unsupported, {voltage_ramp, Rail}}}.

set_rail_voltage_ramp_register(Bus, Register, Config) ->
    case maps:find(enabled, Config) of
        {ok, Enabled} ->
            apowers_bus:update_register(Bus, Register, 16#80, bool_bits(Enabled, 16#80));
        error ->
            ok
    end.

set_rail_enabled(Bus, Rail, Enabled) ->
    case rail_enable_spec(Rail) of
        {ok, Register, Mask} ->
            apowers_bus:update_register(Bus, Register, Mask, bool_bits(Enabled, Mask));
        error ->
            {error, {unsupported_rail, Rail}}
    end.

rail_enable_spec(dcdc1) -> enable_spec(?DCDC_ENABLE, 0);
rail_enable_spec(dcdc2) -> enable_spec(?DCDC_ENABLE, 1);
rail_enable_spec(dcdc3) -> enable_spec(?DCDC_ENABLE, 2);
rail_enable_spec(dcdc4) -> enable_spec(?DCDC_ENABLE, 3);
rail_enable_spec(dcdc5) -> enable_spec(?DCDC_ENABLE, 4);
rail_enable_spec(aldo1) -> enable_spec(?LDO_ENABLE1, 0);
rail_enable_spec(aldo2) -> enable_spec(?LDO_ENABLE1, 1);
rail_enable_spec(aldo3) -> enable_spec(?LDO_ENABLE1, 2);
rail_enable_spec(aldo4) -> enable_spec(?LDO_ENABLE1, 3);
rail_enable_spec(bldo1) -> enable_spec(?LDO_ENABLE1, 4);
rail_enable_spec(bldo2) -> enable_spec(?LDO_ENABLE1, 5);
rail_enable_spec(cpusldo) -> enable_spec(?LDO_ENABLE1, 6);
rail_enable_spec(dldo1) -> enable_spec(?LDO_ENABLE1, 7);
rail_enable_spec(dldo2) -> enable_spec(?LDO_ENABLE1 + 1, 0);
rail_enable_spec(_Rail) -> error.
enable_spec(Register, Bit) -> {ok, Register, 1 bsl Bit}.

set_rail_voltage(Bus, dcdc1, Millivolts) ->
    apowers_bus:update_register(Bus, ?DCDC_VOLTAGE1, 16#1F, (Millivolts - 1500) div 100);
set_rail_voltage(Bus, dcdc2, Millivolts) ->
    set_dcdc_multi(Bus, ?DCDC_VOLTAGE1 + 1, Millivolts, dcdc2);
set_rail_voltage(Bus, dcdc3, Millivolts) ->
    set_dcdc_multi(Bus, ?DCDC_VOLTAGE1 + 2, Millivolts, dcdc3);
set_rail_voltage(Bus, dcdc4, Millivolts) ->
    set_dcdc_multi(Bus, ?DCDC_VOLTAGE1 + 3, Millivolts, dcdc4);
set_rail_voltage(Bus, dcdc5, 1200) ->
    apowers_bus:update_register(Bus, ?DCDC_VOLTAGE1 + 4, 16#1F, 16#19);
set_rail_voltage(Bus, dcdc5, Millivolts) ->
    apowers_bus:update_register(Bus, ?DCDC_VOLTAGE1 + 4, 16#1F, (Millivolts - 1400) div 100);
set_rail_voltage(Bus, Rail, Millivolts) ->
    case ldo_voltage_spec(Rail) of
        {ok, Register, Minimum, Step} ->
            apowers_bus:update_register(Bus, Register, 16#1F, (Millivolts - Minimum) div Step);
        error ->
            {error, {unsupported, {rail_voltage, Rail}}}
    end.

set_dcdc_multi(Bus, Register, Millivolts, dcdc2) ->
    Code =
        case Millivolts =< 1200 of
            true -> (Millivolts - 500) div 10;
            false -> 71 + (Millivolts - 1220) div 20
        end,
    apowers_bus:update_register(Bus, Register, 16#7F, Code);
set_dcdc_multi(Bus, Register, Millivolts, dcdc3) ->
    Code =
        case Millivolts of
            V when V =< 1200 -> (V - 500) div 10;
            V when V =< 1540 -> 71 + (V - 1220) div 20;
            V -> 88 + (V - 1600) div 100
        end,
    apowers_bus:update_register(Bus, Register, 16#7F, Code);
set_dcdc_multi(Bus, Register, Millivolts, dcdc4) ->
    Code =
        case Millivolts =< 1200 of
            true -> (Millivolts - 500) div 10;
            false -> 71 + (Millivolts - 1220) div 20
        end,
    apowers_bus:update_register(Bus, Register, 16#7F, Code).

ldo_voltage_spec(aldo1) -> ldo_spec(0, 500, 100);
ldo_voltage_spec(aldo2) -> ldo_spec(1, 500, 100);
ldo_voltage_spec(aldo3) -> ldo_spec(2, 500, 100);
ldo_voltage_spec(aldo4) -> ldo_spec(3, 500, 100);
ldo_voltage_spec(bldo1) -> ldo_spec(4, 500, 100);
ldo_voltage_spec(bldo2) -> ldo_spec(5, 500, 100);
ldo_voltage_spec(cpusldo) -> ldo_spec(6, 500, 50);
ldo_voltage_spec(dldo1) -> ldo_spec(7, 500, 100);
ldo_voltage_spec(dldo2) -> ldo_spec(8, 500, 100);
ldo_voltage_spec(_Rail) -> error.
ldo_spec(Offset, Minimum, Step) -> {ok, ?LDO_VOLTAGE1 + Offset, Minimum, Step}.

decode_dcdc1(Register) -> 1500 + (Register band 16#1F) * 100.
decode_dcdc2(Register) -> decode_multi(Register band 16#7F, two_ranges).
decode_dcdc3(Register) -> decode_multi(Register band 16#7F, three_ranges).
decode_dcdc4(Register) -> decode_multi(Register band 16#7F, two_ranges).
decode_dcdc5(Register) ->
    case Register band 16#1F of
        16#19 -> 1200;
        Code -> 1400 + Code * 100
    end.
decode_multi(Code, _Ranges) when Code < 71 -> 500 + Code * 10;
decode_multi(Code, two_ranges) -> 1220 + (Code - 71) * 20;
decode_multi(Code, three_ranges) when Code < 88 -> 1220 + (Code - 71) * 20;
decode_multi(Code, three_ranges) -> 1600 + (Code - 88) * 100.
decode_ldo(Register, Minimum, Step) -> Minimum + (Register band 16#1F) * Step.

charger(Bus) ->
    case read_charger_registers(Bus) of
        {ok, Control, Precharge, Current, Termination, Target, Thermal, VsysDpm} ->
            {ok, #{
                enabled => bit(Control, 16#02),
                precharge_current_ma => (Precharge band 16#0F) * 25,
                current_ma => decode_charge_current(Current band 16#1F),
                termination_enabled => bit(Termination, 16#10),
                termination_current_ma => (Termination band 16#0F) * 25,
                target_mv => decode_charge_target(Target band 16#07),
                thermal_regulation_celsius => thermal_threshold(Thermal band 16#03),
                vsys_dpm_mv => 4100 + ((VsysDpm band 16#70) bsr 4) * 100,
                raw => #{
                    control => Control,
                    precharge => Precharge,
                    current => Current,
                    termination => Termination,
                    target => Target,
                    thermal => Thermal,
                    vsys_dpm => VsysDpm
                }
            }};
        Error ->
            Error
    end.

read_charger_registers(Bus) ->
    case apowers_bus:read_register(Bus, ?MINIMUM_SYSTEM_VOLTAGE) of
        {ok, VsysDpm} ->
            case apowers_bus:read_register(Bus, ?CHARGE_CONTROL) of
                {ok, Control} ->
                    case apowers_bus:read_registers(Bus, ?PRECHARGE_CURRENT, 5) of
                        {ok, <<Precharge:8, Current:8, Termination:8, Target:8, Thermal:8>>} ->
                            {ok, Control, Precharge, Current, Termination, Target, Thermal,
                                VsysDpm};
                        Error ->
                            Error
                    end;
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

configure_charger(Bus, Config) when is_map(Config) ->
    Allowed = [
        enabled,
        current_ma,
        target_mv,
        precharge_current_ma,
        termination_current_ma,
        termination_enabled,
        allow_unsafe_high_voltage,
        thermal_regulation_celsius,
        vsys_dpm_mv
    ],
    case unknown_keys(Config, Allowed) of
        [] ->
            case validate_charger(Config) of
                ok -> apply_charger(Bus, Config);
                Error -> Error
            end;
        Unknown ->
            {error, {unknown_charger_options, Unknown}}
    end;
configure_charger(_Bus, Config) ->
    {error, {invalid_charger_configuration, Config}}.

validate_charger(Config) ->
    first_error([
        validate_boolean(Config, enabled),
        validate_boolean(Config, termination_enabled),
        validate_boolean(Config, allow_unsafe_high_voltage),
        validate_member(Config, current_ma, charge_currents()),
        validate_range(Config, precharge_current_ma, 0, 200, 25),
        validate_range(Config, termination_current_ma, 0, 200, 25),
        validate_member(Config, thermal_regulation_celsius, [60, 80, 100, 120]),
        validate_range(Config, vsys_dpm_mv, 4100, 4800, 100),
        validate_charge_target(Config)
    ]).

validate_charge_target(Config) ->
    case maps:find(target_mv, Config) of
        error ->
            ok;
        {ok, Target} when Target =:= 4350; Target =:= 4400 ->
            case maps:get(allow_unsafe_high_voltage, Config, false) of
                true ->
                    ok;
                false ->
                    {error, {unsafe_charge_target_mv, Target, requires_allow_unsafe_high_voltage}}
            end;
        {ok, Target} ->
            case lists:member(Target, [4000, 4100, 4200]) of
                true -> ok;
                false -> {error, {invalid_charge_target_mv, Target, [4000, 4100, 4200, 4350, 4400]}}
            end
    end.

apply_charger(_Bus, Config) when map_size(Config) =:= 0 ->
    ok;
apply_charger(Bus, Config) ->
    case read_charger_registers(Bus) of
        {ok, Control, Precharge, Current, Termination, Target, Thermal, VsysDpm} ->
            WasEnabled = bit(Control, 16#02),
            FinalEnabled = maps:get(enabled, Config, WasEnabled),
            DisabledControl = Control band (bnot 16#02),
            FinalControl = DisabledControl bor bool_bits(FinalEnabled, 16#02),
            SettingActions = changed_register_actions(Bus, [
                {precharge_current, ?PRECHARGE_CURRENT, Precharge,
                    precharge_register(Precharge, Config)},
                {charge_current, ?CHARGE_CURRENT, Current,
                    charge_current_register(Current, Config)},
                {termination, ?TERMINATION_CURRENT, Termination,
                    termination_register(Termination, Config)},
                {target_voltage, ?CHARGE_TARGET, Target, charge_target_register(Target, Config)},
                {thermal_regulation, ?CHARGER_THERMAL_THRESHOLD, Thermal,
                    thermal_threshold_register(Thermal, Config)},
                {vsys_dpm, ?MINIMUM_SYSTEM_VOLTAGE, VsysDpm, vsys_dpm_register(VsysDpm, Config)}
            ]),
            Actions =
                case SettingActions of
                    [] ->
                        changed_register_actions(Bus, [
                            {charger_enabled_state, ?CHARGE_CONTROL, Control, FinalControl}
                        ]);
                    [_ | _] ->
                        changed_register_actions(Bus, [
                            {charger_control_disabled, ?CHARGE_CONTROL, Control, DisabledControl}
                        ]) ++
                            SettingActions ++
                            changed_register_actions(Bus, [
                                {charger_enabled_state, ?CHARGE_CONTROL, DisabledControl,
                                    FinalControl}
                            ])
                end,
            apowers_config:execute(charger, Actions);
        Error ->
            Error
    end.

precharge_register(Old, Config) ->
    case maps:find(precharge_current_ma, Config) of
        error -> Old;
        {ok, Value} -> (Old band 16#F0) bor (Value div 25)
    end.
charge_current_register(Old, Config) ->
    case maps:find(current_ma, Config) of
        error -> Old;
        {ok, Value} -> (Old band 16#E0) bor encode_charge_current(Value)
    end.
termination_register(Old, Config) ->
    Current =
        case maps:find(termination_current_ma, Config) of
            error -> Old band 16#0F;
            {ok, Value} -> Value div 25
        end,
    Enabled = maps:get(termination_enabled, Config, bit(Old, 16#10)),
    (Old band 16#E0) bor bool_bits(Enabled, 16#10) bor Current.
charge_target_register(Old, Config) ->
    case maps:find(target_mv, Config) of
        error -> Old;
        {ok, Value} -> (Old band 16#F8) bor encode_charge_target(Value)
    end.

thermal_threshold_register(Old, Config) ->
    case maps:find(thermal_regulation_celsius, Config) of
        error -> Old;
        {ok, Value} -> (Old band 16#FC) bor ((Value - 60) div 20)
    end.

vsys_dpm_register(Old, Config) ->
    case maps:find(vsys_dpm_mv, Config) of
        error -> Old;
        {ok, Value} -> (Old band 16#8F) bor (((Value - 4100) div 100) bsl 4)
    end.

thermal_threshold(0) -> 60;
thermal_threshold(1) -> 80;
thermal_threshold(2) -> 100;
thermal_threshold(3) -> 120.

changed_register_actions(_Bus, []) ->
    [];
changed_register_actions(Bus, [{_Action, _Register, Value, Value} | Rest]) ->
    changed_register_actions(Bus, Rest);
changed_register_actions(Bus, [{Action, Register, _Old, New} | Rest]) ->
    [
        {Action, fun() -> apowers_bus:write_register(Bus, Register, New) end}
        | changed_register_actions(Bus, Rest)
    ].

charge_currents() -> [0, 100, 125, 150, 175, 200, 300, 400, 500, 600, 700, 800, 900, 1000].
encode_charge_current(0) -> 0;
encode_charge_current(Value) when Value >= 100, Value =< 200 -> 4 + (Value - 100) div 25;
encode_charge_current(Value) -> 9 + (Value - 300) div 100.
decode_charge_current(0) -> 0;
decode_charge_current(Code) when Code >= 4, Code =< 8 -> 100 + (Code - 4) * 25;
decode_charge_current(Code) when Code >= 9, Code =< 16 -> 300 + (Code - 9) * 100;
decode_charge_current(Code) -> {unknown, Code}.
encode_charge_target(4000) -> 1;
encode_charge_target(4100) -> 2;
encode_charge_target(4200) -> 3;
encode_charge_target(4350) -> 4;
encode_charge_target(4400) -> 5.
decode_charge_target(0) -> 3900;
decode_charge_target(1) -> 4000;
decode_charge_target(2) -> 4100;
decode_charge_target(3) -> 4200;
decode_charge_target(4) -> 4350;
decode_charge_target(5) -> 4400;
decode_charge_target(Code) -> {unknown, Code}.

vbus(Bus) ->
    case apowers_bus:read_registers(Bus, ?INPUT_VOLTAGE_LIMIT, 2) of
        {ok, <<Voltage:8, Current:8>>} ->
            {ok, #{
                voltage_limit_mv => 3880 + (Voltage band 16#0F) * 80,
                current_limit_ma => element(
                    (Current band 16#07) + 1, {100, 500, 900, 1000, 1500, 2000, reserved, reserved}
                ),
                raw => #{voltage => Voltage, current => Current}
            }};
        Error ->
            Error
    end.

configure_vbus(Bus, Config) when is_map(Config) ->
    case unknown_keys(Config, [voltage_limit_mv, current_limit_ma]) of
        [] ->
            case
                first_error([
                    validate_range(Config, voltage_limit_mv, 3880, 5080, 80),
                    validate_member(Config, current_limit_ma, [100, 500, 900, 1000, 1500, 2000])
                ])
            of
                ok -> apply_vbus(Bus, Config);
                Error -> Error
            end;
        Unknown ->
            {error, {unknown_vbus_options, Unknown}}
    end;
configure_vbus(_Bus, Config) ->
    {error, {invalid_vbus_configuration, Config}}.

apply_vbus(Bus, Config) ->
    case maps:find(voltage_limit_mv, Config) of
        {ok, Voltage} ->
            case
                apowers_bus:update_register(
                    Bus, ?INPUT_VOLTAGE_LIMIT, 16#0F, (Voltage - 3880) div 80
                )
            of
                ok -> apply_vbus_current(Bus, Config);
                Error -> Error
            end;
        error ->
            apply_vbus_current(Bus, Config)
    end.
apply_vbus_current(Bus, Config) ->
    case maps:find(current_limit_ma, Config) of
        {ok, Current} ->
            apowers_bus:update_register(
                Bus, ?INPUT_CURRENT_LIMIT, 16#07, current_limit_code(Current)
            );
        error ->
            ok
    end.
current_limit_code(100) -> 0;
current_limit_code(500) -> 1;
current_limit_code(900) -> 2;
current_limit_code(1000) -> 3;
current_limit_code(1500) -> 4;
current_limit_code(2000) -> 5.

adc(Bus) ->
    case apowers_bus:read_register(Bus, ?ADC_CONTROL) of
        {ok, Register} ->
            {ok, #{
                channels => enabled_adc_channels(Register),
                ts_low_frequency => bit(Register, 16#80),
                raw => Register
            }};
        Error ->
            Error
    end.

configure_adc(Bus, Config) when is_map(Config) ->
    case unknown_keys(Config, [channels, ts_low_frequency]) of
        [] ->
            case validate_adc(Config) of
                ok -> apply_adc(Bus, Config);
                Error -> Error
            end;
        Unknown ->
            {error, {unknown_adc_options, Unknown}}
    end;
configure_adc(_Bus, Config) ->
    {error, {invalid_adc_configuration, Config}}.

validate_adc(Config) ->
    first_error([
        validate_boolean(Config, ts_low_frequency),
        validate_adc_channels(maps:find(channels, Config))
    ]).
validate_adc_channels(error) ->
    ok;
validate_adc_channels({ok, all}) ->
    ok;
validate_adc_channels({ok, Channels}) when is_list(Channels) ->
    case [Channel || Channel <- Channels, not lists:member(Channel, adc_channels())] of
        [] -> ok;
        [Invalid | _] -> {error, {unsupported_adc_channel, Invalid}}
    end;
validate_adc_channels({ok, Channels}) ->
    {error, {invalid_adc_channels, Channels}}.

apply_adc(Bus, Config) ->
    case apowers_bus:read_register(Bus, ?ADC_CONTROL) of
        {ok, Old} ->
            Channels =
                case maps:find(channels, Config) of
                    error -> Old band 16#3F;
                    {ok, all} -> adc_channel_bits(safe_adc_channels());
                    {ok, List} -> adc_channel_bits(List)
                end,
            LowFrequency = maps:get(ts_low_frequency, Config, bit(Old, 16#80)),
            New = (Old band 16#40) bor Channels bor bool_bits(LowFrequency, 16#80),
            case New =:= Old of
                true -> ok;
                false -> apowers_bus:write_register(Bus, ?ADC_CONTROL, New)
            end;
        Error ->
            Error
    end.

adc_channels() -> [battery_voltage, ts, vbus, system_voltage, temperature].
safe_adc_channels() -> [battery_voltage, vbus, system_voltage, temperature].
adc_channel_bits(Channels) ->
    lists:foldl(fun(Channel, Bits) -> Bits bor adc_channel_mask(Channel) end, 0, Channels).
adc_channel_mask(battery_voltage) -> 16#01;
adc_channel_mask(ts) -> 16#02;
adc_channel_mask(vbus) -> 16#04;
adc_channel_mask(system_voltage) -> 16#08;
adc_channel_mask(temperature) -> 16#10.
enabled_adc_channels(Register) ->
    [Channel || Channel <- adc_channels(), bit(Register, adc_channel_mask(Channel))].

measurements(Bus) ->
    case apowers_bus:read_registers(Bus, ?ADC_DATA, 10) of
        {ok, <<BatH:8, BatL:8, TsH:8, TsL:8, VbusH:8, VbusL:8, SysH:8, SysL:8, TempH:8, TempL:8>>} ->
            BatteryRaw = decode_h5l8(BatH, BatL),
            TsRaw = decode_h6l8(TsH, TsL),
            VbusRaw = decode_h6l8(VbusH, VbusL),
            SystemRaw = decode_h6l8(SysH, SysL),
            TemperatureRaw = decode_h6l8(TempH, TempL),
            case apowers_bus:read_register(Bus, ?BATTERY_PERCENT) of
                {ok, PercentRaw} ->
                    {ok, #{
                        battery => #{
                            voltage_mv => BatteryRaw,
                            voltage_raw => BatteryRaw,
                            percent => normalize_percent(PercentRaw),
                            percent_raw => PercentRaw
                        },
                        ts => #{raw => TsRaw, microvolts => TsRaw * 500},
                        vbus => #{voltage_mv => VbusRaw, voltage_raw => VbusRaw},
                        system => #{voltage_mv => SystemRaw, voltage_raw => SystemRaw},
                        temperature => #{
                            millicelsius => 22000 + (7274 - TemperatureRaw) * 50,
                            raw => TemperatureRaw
                        }
                    }};
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

measurement(Bus, Channel) ->
    case measurements(Bus) of
        {ok, Values} -> select_measurement(Channel, Values);
        Error -> Error
    end.
select_measurement(battery_voltage, #{battery := Battery}) ->
    {ok, #{
        voltage_mv => maps:get(voltage_mv, Battery), voltage_raw => maps:get(voltage_raw, Battery)
    }};
select_measurement(battery_percent, #{battery := Battery}) ->
    {ok, #{percent => maps:get(percent, Battery), percent_raw => maps:get(percent_raw, Battery)}};
select_measurement(vbus, #{vbus := Value}) ->
    {ok, Value};
select_measurement(system_voltage, #{system := Value}) ->
    {ok, Value};
select_measurement(temperature, #{temperature := Value}) ->
    {ok, Value};
select_measurement(ts, #{ts := Value}) ->
    {ok, Value};
select_measurement(Channel, _Values) ->
    {error, {unsupported_measurement, Channel}}.

decode_h5l8(High, Low) -> ((High band 16#1F) bsl 8) bor Low.
decode_h6l8(High, Low) -> ((High band 16#3F) bsl 8) bor Low.
normalize_percent(Value) when Value =< 100 -> Value;
normalize_percent(_Value) -> unknown.

power_config(Bus) ->
    case apowers_bus:read_register(Bus, ?POWER_DOWN_VOLTAGE) of
        {ok, PowerDown} ->
            case apowers_bus:read_register(Bus, ?BATTERY_DETECTION) of
                {ok, BatteryDetection} ->
                    case apowers_bus:read_register(Bus, ?POWER_OFF_ENABLE) of
                        {ok, PowerOff} ->
                            {ok, #{
                                power_down_voltage_mv => 2600 + (PowerDown band 16#07) * 100,
                                battery_detection_enabled => bit(BatteryDetection, 1),
                                over_temperature_shutdown_enabled => bit(PowerOff, 16#04)
                            }};
                        Error ->
                            Error
                    end;
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

configure_power(Bus, Config) when is_map(Config) ->
    case
        unknown_keys(Config, [
            power_down_voltage_mv,
            battery_detection_enabled,
            over_temperature_shutdown_enabled
        ])
    of
        [] ->
            case
                first_error([
                    validate_range(Config, power_down_voltage_mv, 2600, 3300, 100),
                    validate_boolean(Config, battery_detection_enabled),
                    validate_boolean(Config, over_temperature_shutdown_enabled)
                ])
            of
                ok -> apply_power(Bus, Config);
                Error -> Error
            end;
        Unknown ->
            {error, {unknown_power_options, Unknown}}
    end;
configure_power(_Bus, Config) ->
    {error, {invalid_power_configuration, Config}}.

apply_power(Bus, Config) ->
    Specs = [
        {power_down_voltage_mv, ?POWER_DOWN_VOLTAGE, 16#07, fun(Value) ->
            (Value - 2600) div 100
        end},
        {battery_detection_enabled, ?BATTERY_DETECTION, 1, fun(Value) -> bool_bits(Value, 1) end},
        {over_temperature_shutdown_enabled, ?POWER_OFF_ENABLE, 16#04, fun(Value) ->
            bool_bits(Value, 16#04)
        end}
    ],
    Actions = [
        {Key, fun() -> apowers_bus:update_register(Bus, Register, Mask, Convert(Value)) end}
     || {Key, Register, Mask, Convert} <- Specs,
        {ok, Value} <- [maps:find(Key, Config)]
    ],
    apowers_config:execute(power, Actions).

power_key_policy(Bus) ->
    case apowers_bus:read_register(Bus, ?POWER_KEY_CONTROL) of
        {ok, Register} ->
            {ok, #{
                power_on_press_ms => power_on_press_ms(Register),
                power_off_press_ms => power_off_press_ms(Register),
                long_press_irq_ms => long_press_irq_ms(Register),
                raw => Register
            }};
        Error ->
            Error
    end.

configure_power_key(Bus, Config) when is_map(Config) ->
    Allowed = [power_on_press_ms, power_off_press_ms, long_press_irq_ms],
    case unknown_keys(Config, Allowed) of
        [] ->
            case
                first_error([
                    validate_member(Config, power_on_press_ms, power_on_press_values()),
                    validate_member(Config, power_off_press_ms, power_off_press_values()),
                    validate_member(Config, long_press_irq_ms, long_press_irq_values())
                ])
            of
                ok ->
                    case apowers_bus:read_register(Bus, ?POWER_KEY_CONTROL) of
                        {ok, Old} ->
                            New = power_key_register(Old, Config),
                            case New =:= Old of
                                true -> ok;
                                false -> apowers_bus:write_register(Bus, ?POWER_KEY_CONTROL, New)
                            end;
                        Error ->
                            Error
                    end;
                Error ->
                    Error
            end;
        Unknown ->
            {error, {unknown_power_key_options, Unknown}}
    end;
configure_power_key(_Bus, Config) ->
    {error, {invalid_power_key_configuration, Config}}.

power_key_capabilities() ->
    #{
        power_on_press_ms => power_on_press_values(),
        power_off_press_ms => power_off_press_values(),
        long_press_irq_ms => long_press_irq_values()
    }.

power_key_register(Old, Config) ->
    PowerOn = value_index(
        maps:get(power_on_press_ms, Config, power_on_press_ms(Old)), power_on_press_values()
    ),
    PowerOff =
        value_index(
            maps:get(power_off_press_ms, Config, power_off_press_ms(Old)), power_off_press_values()
        ) bsl 2,
    LongPress =
        value_index(
            maps:get(long_press_irq_ms, Config, long_press_irq_ms(Old)), long_press_irq_values()
        ) bsl 4,
    (Old band 16#C0) bor LongPress bor PowerOff bor PowerOn.

power_on_press_ms(Register) -> element((Register band 16#03) + 1, {128, 512, 1000, 2000}).
power_off_press_ms(Register) ->
    element(((Register band 16#0C) bsr 2) + 1, {4000, 6000, 8000, 10000}).
long_press_irq_ms(Register) -> 1000 + ((Register band 16#30) bsr 4) * 500.

power_on_press_values() -> [128, 512, 1000, 2000].
power_off_press_values() -> [4000, 6000, 8000, 10000].
long_press_irq_values() -> [1000, 1500, 2000, 2500].

charging_led(Bus) ->
    case apowers_bus:read_register(Bus, ?CHARGING_LED_CONTROL) of
        {ok, Register} -> {ok, #{mode => charging_led_mode(Register), raw => Register}};
        Error -> Error
    end.

configure_charging_led(Bus, Config) when is_map(Config) ->
    case unknown_keys(Config, [mode]) of
        [] ->
            case validate_member(Config, mode, charging_led_modes()) of
                ok ->
                    case maps:find(mode, Config) of
                        error ->
                            ok;
                        {ok, Mode} ->
                            case apowers_bus:read_register(Bus, ?CHARGING_LED_CONTROL) of
                                {ok, Old} ->
                                    New = charging_led_register(Old, Mode),
                                    case New =:= Old of
                                        true ->
                                            ok;
                                        false ->
                                            apowers_bus:write_register(
                                                Bus, ?CHARGING_LED_CONTROL, New
                                            )
                                    end;
                                Error ->
                                    Error
                            end
                    end;
                Error ->
                    Error
            end;
        Unknown ->
            {error, {unknown_charging_led_options, Unknown}}
    end;
configure_charging_led(_Bus, Config) ->
    {error, {invalid_charging_led_configuration, Config}}.

charging_led_mode(Register) when (Register band 16#04) =:= 0 -> charger;
charging_led_mode(Register) ->
    element(((Register band 16#30) bsr 4) + 1, {off, blink_1hz, blink_4hz, on}).

charging_led_register(Old, charger) ->
    (Old band 16#F9) bor 16#01;
charging_led_register(Old, Mode) ->
    ModeBits = value_index(Mode, [off, blink_1hz, blink_4hz, on]) bsl 4,
    (Old band 16#C8) bor 16#05 bor ModeBits.

charging_led_modes() -> [charger, off, blink_1hz, blink_4hz, on].

value_index(Value, Values) -> value_index(Value, Values, 0).
value_index(Value, [Value | _Rest], Index) -> Index;
value_index(Value, [_Other | Rest], Index) -> value_index(Value, Rest, Index + 1).

read_interrupts(Bus, Kind) ->
    Start =
        case Kind of
            enable -> ?IRQ_ENABLE1;
            status -> ?IRQ_STATUS1
        end,
    case apowers_bus:read_registers(Bus, Start, 3) of
        {ok, Values} -> {ok, [Event || Event <- interrupt_events(), interrupt_set(Event, Values)]};
        Error -> Error
    end.

set_interrupts_enabled(Bus, all, Enabled) ->
    set_interrupts_enabled(Bus, interrupt_events(), Enabled);
set_interrupts_enabled(Bus, Events, Enabled) when is_list(Events), is_boolean(Enabled) ->
    case interrupt_masks(Events, #{}) of
        {ok, Masks} -> apply_interrupt_masks(Bus, maps:to_list(Masks), Enabled);
        Error -> Error
    end;
set_interrupts_enabled(_Bus, Events, Enabled) ->
    {error, {invalid_interrupt_configuration, Events, Enabled}}.

interrupt_masks([], Masks) ->
    {ok, Masks};
interrupt_masks([Event | Rest], Masks) ->
    case interrupt_spec(Event) of
        {ok, Index, Mask} ->
            interrupt_masks(Rest, maps:put(Index, maps:get(Index, Masks, 0) bor Mask, Masks));
        error ->
            {error, {unsupported_interrupt, Event}}
    end.

apply_interrupt_masks(_Bus, [], _Enabled) ->
    ok;
apply_interrupt_masks(Bus, [{Index, Mask} | Rest], Enabled) ->
    case apowers_bus:update_register(Bus, ?IRQ_ENABLE1 + Index, Mask, bool_bits(Enabled, Mask)) of
        ok -> apply_interrupt_masks(Bus, Rest, Enabled);
        Error -> Error
    end.

clear_interrupts(Bus) -> clear_interrupts(Bus, 0).
clear_interrupts(_Bus, 3) ->
    ok;
clear_interrupts(Bus, Index) ->
    case apowers_bus:write_register(Bus, ?IRQ_STATUS1 + Index, 16#FF) of
        ok -> clear_interrupts(Bus, Index + 1);
        Error -> Error
    end.

interrupt_set(Event, Values) ->
    {ok, Index, Mask} = interrupt_spec(Event),
    bit(binary:at(Values, Index), Mask).

interrupt_events() ->
    [
        battery_work_under_temperature,
        battery_work_over_temperature,
        battery_charge_under_temperature,
        battery_charge_over_temperature,
        state_of_charge_changed,
        gauge_watchdog_timeout,
        low_battery_warning1,
        low_battery_warning2,
        power_key_positive,
        power_key_negative,
        power_key_long,
        power_key_short,
        battery_removed,
        battery_inserted,
        vbus_removed,
        vbus_inserted,
        battery_over_voltage,
        charger_timer_expired,
        pmic_over_temperature,
        charging_started,
        charging_finished,
        batfet_over_current,
        ldo_over_current,
        watchdog_expired
    ].

interrupt_spec(battery_work_under_temperature) -> irq(0, 16#01);
interrupt_spec(battery_work_over_temperature) -> irq(0, 16#02);
interrupt_spec(battery_charge_under_temperature) -> irq(0, 16#04);
interrupt_spec(battery_charge_over_temperature) -> irq(0, 16#08);
interrupt_spec(state_of_charge_changed) -> irq(0, 16#10);
interrupt_spec(gauge_watchdog_timeout) -> irq(0, 16#20);
interrupt_spec(low_battery_warning1) -> irq(0, 16#40);
interrupt_spec(low_battery_warning2) -> irq(0, 16#80);
interrupt_spec(power_key_positive) -> irq(1, 16#01);
interrupt_spec(power_key_negative) -> irq(1, 16#02);
interrupt_spec(power_key_long) -> irq(1, 16#04);
interrupt_spec(power_key_short) -> irq(1, 16#08);
interrupt_spec(battery_removed) -> irq(1, 16#10);
interrupt_spec(battery_inserted) -> irq(1, 16#20);
interrupt_spec(vbus_removed) -> irq(1, 16#40);
interrupt_spec(vbus_inserted) -> irq(1, 16#80);
interrupt_spec(battery_over_voltage) -> irq(2, 16#01);
interrupt_spec(charger_timer_expired) -> irq(2, 16#02);
interrupt_spec(pmic_over_temperature) -> irq(2, 16#04);
interrupt_spec(charging_started) -> irq(2, 16#08);
interrupt_spec(charging_finished) -> irq(2, 16#10);
interrupt_spec(batfet_over_current) -> irq(2, 16#20);
interrupt_spec(ldo_over_current) -> irq(2, 16#40);
interrupt_spec(watchdog_expired) -> irq(2, 16#80);
interrupt_spec(_Event) -> error.
irq(Index, Mask) -> {ok, Index, Mask}.

rail_capabilities() ->
    #{
        dcdc1 => dcdc([{1500, 3400, 100}]),
        dcdc2 => (dcdc([{500, 1200, 10}, {1220, 1540, 20}]))#{
            voltage_ramp => #{enabled => true}
        },
        dcdc3 => (dcdc([
            {500, 1200, 10}, {1220, 1540, 20}, {1600, 3400, 100}
        ]))#{
            voltage_ramp => #{enabled => true}
        },
        dcdc4 => dcdc([{500, 1200, 10}, {1220, 1840, 20}]),
        dcdc5 => #{
            configurable => true, voltage_mv => #{values => [1200], ranges => [{1400, 3700, 100}]}
        },
        aldo1 => rail([{500, 3500, 100}]),
        aldo2 => rail([{500, 3500, 100}]),
        aldo3 => rail([{500, 3500, 100}]),
        aldo4 => rail([{500, 3500, 100}]),
        bldo1 => rail([{500, 3500, 100}]),
        bldo2 => rail([{500, 3500, 100}]),
        cpusldo => rail([{500, 1400, 50}]),
        dldo1 => rail([{500, 3400, 100}]),
        dldo2 => rail([{500, 3400, 100}])
    }.
rail(Ranges) -> #{configurable => true, voltage_mv => #{ranges => Ranges}}.
dcdc(Ranges) -> (rail(Ranges))#{work_modes => [automatic, pwm]}.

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
            {error,
                {invalid_value, Key, Value, #{minimum => Minimum, maximum => Maximum, step => Step}}}
    end.
unknown_keys(Config, Allowed) -> [Key || Key <- maps:keys(Config), not lists:member(Key, Allowed)].
first_error([]) -> ok;
first_error([ok | Rest]) -> first_error(Rest);
first_error([Error | _Rest]) -> Error.
bool_bits(true, Mask) -> Mask;
bool_bits(false, _Mask) -> 0.
bit(Value, Mask) -> (Value band Mask) =/= 0.
result(Reply, State) -> {Reply, State}.
