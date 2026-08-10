%% SPDX-License-Identifier: MIT
%% @private
%% @doc Shared register-level implementation for the AXP192 and AXP202.
-module(apowers_axp19x_registers).

-export([
    probe/1,
    status/1,
    outputs/1,
    output/2,
    validate_outputs/1,
    set_output_enabled/3,
    set_output_voltage/3,
    set_output_work_mode/3,
    set_dcdc2_voltage_ramp/2,
    charger/1,
    configure_charger/2,
    vbus/1,
    configure_vbus/2,
    adc/1,
    configure_adc/2,
    measurements/1,
    measurement/2,
    power_config/1,
    configure_power/2,
    power_key_policy/1,
    configure_power_key/2,
    charging_led/1,
    configure_charging_led/2,
    timer/1,
    configure_timer/2,
    clear_timer_flag/1,
    backup_charger/1,
    configure_backup_charger/2,
    read_scratch_buffer/4,
    write_scratch_buffer/4,
    initial_coulomb_state/1,
    coulomb_counter/1,
    set_coulomb_counter_state/2,
    clear_coulomb_counter/1,
    interrupt_mask/1,
    interrupt_status/1,
    set_interrupts_enabled/3,
    clear_interrupts/1,
    sleep/1,
    shutdown/1
]).

-define(CHIP_ID_VALUE, 16#03).

-define(POWER_STATUS, 16#00).
-define(CHARGE_STATUS, 16#01).
-define(CHIP_ID, 16#03).
-define(POWER_OUTPUT_CONTROL, 16#12).
-define(DCDC2_VOLTAGE, 16#23).
-define(DCDC2_VOLTAGE_RAMP, 16#25).
-define(DCDC1_VOLTAGE, 16#26).
-define(DCDC3_VOLTAGE, 16#27).
-define(LDO23_VOLTAGE, 16#28).
-define(INPUT_POWER_CONTROL, 16#30).
-define(POWER_DOWN_VOLTAGE, 16#31).
-define(POWER_OFF_CONTROL, 16#32).
-define(CHARGE_CONTROL1, 16#33).
-define(CHARGE_CONTROL2, 16#34).
-define(BACKUP_CHARGER_CONTROL, 16#35).
-define(POWER_KEY_CONTROL, 16#36).
-define(IRQ_ENABLE1, 16#40).
-define(IRQ_ENABLE2, 16#41).
-define(IRQ_ENABLE3, 16#42).
-define(IRQ_ENABLE4, 16#43).
-define(IRQ_STATUS1, 16#44).
-define(IRQ_STATUS2, 16#45).
-define(IRQ_STATUS3, 16#46).
-define(IRQ_STATUS4, 16#47).
-define(IRQ_ENABLE5, 16#4A).
-define(IRQ_STATUS5, 16#4D).
-define(ACIN_VOLTAGE, 16#56).
-define(TS_VOLTAGE, 16#62).
-define(BATTERY_VOLTAGE, 16#78).
-define(ADC_ENABLE1, 16#82).
-define(ADC_ENABLE2, 16#83).
-define(ADC_RATE, 16#84).
-define(DCDC_MODE_CONTROL, 16#80).
-define(OVER_TEMPERATURE_CONTROL, 16#8F).
-define(TIMER_CONTROL, 16#8A).
-define(COULOMB_CHARGE_DATA, 16#B0).
-define(COULOMB_CONTROL, 16#B8).

-define(DCDC1_ENABLE, 16#01).
-define(DCDC3_ENABLE, 16#02).
-define(LDO2_ENABLE, 16#04).
-define(LDO3_ENABLE, 16#08).
-define(DCDC2_ENABLE, 16#10).
-define(EXTEN_ENABLE, 16#40).

-define(CHARGE_CURRENT_STEPS, {
    100,
    190,
    280,
    360,
    450,
    550,
    630,
    700,
    780,
    880,
    960,
    1000,
    1080,
    1160,
    1240,
    1320
}).

probe(Bus) ->
    case read_register(Bus, ?CHIP_ID) of
        {ok, ?CHIP_ID_VALUE} ->
            {ok, #{chip => axp192, chip_id => ?CHIP_ID_VALUE, address => maps:get(address, Bus)}};
        {ok, ChipId} ->
            {error, {unexpected_chip_id, ChipId}};
        Error ->
            Error
    end.

status(Bus) ->
    case read_registers(Bus, ?POWER_STATUS, 2) of
        {ok, <<Power:8, Charge:8>>} ->
            BatteryPresent = bit(Charge, 16#20),
            Charging = bit(Charge, 16#40),
            Direction = battery_direction(BatteryPresent, Charging, Power),
            {ok, #{
                acin => presence(bit(Power, 16#80), bit(Power, 16#40)),
                vbus => presence(bit(Power, 16#20), bit(Power, 16#10)),
                battery => boolean_presence(BatteryPresent),
                battery_current_direction => Direction,
                charger => charger_state(BatteryPresent, Charging),
                battery_active_mode => bit(Charge, 16#08),
                charge_current_below_threshold => bit(Charge, 16#04),
                over_temperature => bit(Charge, 16#80),
                raw => #{power => Power, charge => Charge}
            }};
        Error ->
            Error
    end.

battery_direction(false, _Charging, _Power) ->
    none;
battery_direction(true, true, _Power) ->
    charging;
battery_direction(true, false, Power) ->
    case bit(Power, 16#04) of
        true -> idle;
        false -> discharging
    end.

charger_state(false, _Charging) -> no_battery;
charger_state(true, true) -> charging;
charger_state(true, false) -> standby.

presence(false, _Good) -> absent;
presence(true, false) -> present;
presence(true, true) -> good.

boolean_presence(true) -> present;
boolean_presence(false) -> absent.

outputs(Bus) ->
    case read_register(Bus, ?POWER_OUTPUT_CONTROL) of
        {ok, Enabled} ->
            case read_registers(Bus, ?DCDC2_VOLTAGE, 6) of
                {ok, <<Dcdc2:8, _R24:8, Dcdc2Ramp:8, Dcdc1:8, Dcdc3:8, Ldo23:8>>} ->
                    case read_register(Bus, ?DCDC_MODE_CONTROL) of
                        {ok, WorkModes} ->
                            {ok, #{
                                dcdc1 => dcdc_output_value(
                                    Enabled,
                                    ?DCDC1_ENABLE,
                                    dc_voltage(Dcdc1, 16#7F),
                                    WorkModes,
                                    16#08
                                ),
                                dcdc2 => (dcdc_output_value(
                                    Enabled,
                                    ?DCDC2_ENABLE,
                                    dc_voltage(Dcdc2, 16#3F),
                                    WorkModes,
                                    16#04
                                ))#{
                                    voltage_ramp => voltage_ramp_value(Dcdc2Ramp)
                                },
                                dcdc3 => dcdc_output_value(
                                    Enabled,
                                    ?DCDC3_ENABLE,
                                    dc_voltage(Dcdc3, 16#7F),
                                    WorkModes,
                                    16#02
                                ),
                                ldo2 => output_value(
                                    Enabled, ?LDO2_ENABLE, ldo_voltage(Ldo23 bsr 4)
                                ),
                                ldo3 => output_value(
                                    Enabled, ?LDO3_ENABLE, ldo_voltage(Ldo23 band 16#0F)
                                ),
                                exten => #{enabled => bit(Enabled, ?EXTEN_ENABLE)}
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

output(Bus, Output) ->
    case validate_output(Output) of
        ok ->
            case outputs(Bus) of
                {ok, Outputs} -> {ok, maps:get(Output, Outputs)};
                Error -> Error
            end;
        Error ->
            Error
    end.

validate_outputs(Outputs) when is_list(Outputs) ->
    validate_outputs_list(Outputs);
validate_outputs(Outputs) ->
    {error, {invalid_outputs, Outputs}}.

validate_outputs_list([]) ->
    ok;
validate_outputs_list([Output | Rest]) ->
    case validate_output(Output) of
        ok -> validate_outputs_list(Rest);
        Error -> Error
    end.

validate_output(dcdc1) -> ok;
validate_output(dcdc2) -> ok;
validate_output(dcdc3) -> ok;
validate_output(ldo2) -> ok;
validate_output(ldo3) -> ok;
validate_output(exten) -> ok;
validate_output(Output) -> {error, {invalid_output, Output}}.

set_output_enabled(Bus, Output, Enabled) when is_boolean(Enabled) ->
    case output_enable_mask(Output) of
        {ok, Mask} ->
            update_register(Bus, ?POWER_OUTPUT_CONTROL, Mask, enabled_bits(Enabled, Mask));
        Error ->
            Error
    end;
set_output_enabled(_Bus, Output, Enabled) ->
    {error, {invalid_output_enabled, Output, Enabled}}.

set_output_voltage(Bus, dcdc1, Millivolts) ->
    set_dc_voltage(Bus, ?DCDC1_VOLTAGE, 16#7F, dcdc1, Millivolts, 3500);
set_output_voltage(Bus, dcdc2, Millivolts) ->
    set_dc_voltage(Bus, ?DCDC2_VOLTAGE, 16#3F, dcdc2, Millivolts, 2275);
set_output_voltage(Bus, dcdc3, Millivolts) ->
    set_dc_voltage(Bus, ?DCDC3_VOLTAGE, 16#7F, dcdc3, Millivolts, 3500);
set_output_voltage(Bus, ldo2, Millivolts) ->
    set_ldo_voltage(Bus, 16#F0, 4, ldo2, Millivolts);
set_output_voltage(Bus, ldo3, Millivolts) ->
    set_ldo_voltage(Bus, 16#0F, 0, ldo3, Millivolts);
set_output_voltage(_Bus, exten, _Millivolts) ->
    {error, {output_has_no_voltage_control, exten}};
set_output_voltage(_Bus, Output, Millivolts) ->
    {error, {invalid_output_voltage, Output, Millivolts}}.

set_output_work_mode(Bus, Output, Mode) ->
    case output_work_mode_mask(Output) of
        {ok, Mask} ->
            Bits =
                case Mode of
                    automatic -> 0;
                    pwm -> Mask
                end,
            update_register(Bus, ?DCDC_MODE_CONTROL, Mask, Bits);
        error ->
            {error, {unsupported, {rail_work_mode, Output}}}
    end.

set_dcdc2_voltage_ramp(Bus, Config) ->
    case read_register(Bus, ?DCDC2_VOLTAGE_RAMP) of
        {ok, Old} ->
            Enabled = enabled_bits(maps:get(enabled, Config, bit(Old, 16#04)), 16#04),
            Rate = maps:get(
                microvolts_per_microsecond,
                Config,
                maps:get(microvolts_per_microsecond, voltage_ramp_value(Old))
            ),
            RateBits =
                case Rate of
                    1600 -> 0;
                    800 -> 1
                end,
            New = (Old band 16#FA) bor Enabled bor RateBits,
            write_if_changed(Bus, ?DCDC2_VOLTAGE_RAMP, Old, New);
        Error ->
            Error
    end.

output_work_mode_mask(dcdc1) -> {ok, 16#08};
output_work_mode_mask(dcdc2) -> {ok, 16#04};
output_work_mode_mask(dcdc3) -> {ok, 16#02};
output_work_mode_mask(_Output) -> error.

set_dc_voltage(Bus, Register, Mask, _Output, Millivolts, Maximum) when
    is_integer(Millivolts),
    Millivolts >= 700,
    Millivolts =< Maximum,
    (Millivolts - 700) rem 25 =:= 0
->
    Bits = (Millivolts - 700) div 25,
    update_register(Bus, Register, Mask, Bits);
set_dc_voltage(_Bus, _Register, _Mask, Output, Millivolts, Maximum) ->
    {error,
        {invalid_output_voltage, Output, Millivolts, #{
            min_mv => 700, max_mv => Maximum, step_mv => 25
        }}}.

set_ldo_voltage(Bus, Mask, Shift, _Output, Millivolts) when
    is_integer(Millivolts),
    Millivolts >= 1800,
    Millivolts =< 3300,
    (Millivolts - 1800) rem 100 =:= 0
->
    Bits = ((Millivolts - 1800) div 100) bsl Shift,
    update_register(Bus, ?LDO23_VOLTAGE, Mask, Bits);
set_ldo_voltage(_Bus, _Mask, _Shift, Output, Millivolts) ->
    {error,
        {invalid_output_voltage, Output, Millivolts, #{
            min_mv => 1800, max_mv => 3300, step_mv => 100
        }}}.

output_enable_mask(dcdc1) -> {ok, ?DCDC1_ENABLE};
output_enable_mask(dcdc2) -> {ok, ?DCDC2_ENABLE};
output_enable_mask(dcdc3) -> {ok, ?DCDC3_ENABLE};
output_enable_mask(ldo2) -> {ok, ?LDO2_ENABLE};
output_enable_mask(ldo3) -> {ok, ?LDO3_ENABLE};
output_enable_mask(exten) -> {ok, ?EXTEN_ENABLE};
output_enable_mask(Output) -> {error, {invalid_output, Output}}.

output_value(Enabled, Mask, Voltage) ->
    #{enabled => bit(Enabled, Mask), voltage_mv => Voltage}.

dcdc_output_value(Enabled, EnableMask, Voltage, WorkModes, WorkModeMask) ->
    (output_value(Enabled, EnableMask, Voltage))#{
        work_mode => dcdc_work_mode(WorkModes, WorkModeMask)
    }.

dcdc_work_mode(Register, Mask) ->
    case bit(Register, Mask) of
        true -> pwm;
        false -> automatic
    end.

voltage_ramp_value(Register) ->
    #{
        enabled => bit(Register, 16#04),
        microvolts_per_microsecond =>
            case bit(Register, 16#01) of
                true -> 800;
                false -> 1600
            end
    }.

dc_voltage(Register, Mask) ->
    700 + (Register band Mask) * 25.

ldo_voltage(Bits) ->
    1800 + Bits * 100.

charger(Bus) ->
    case read_registers(Bus, ?CHARGE_CONTROL1, 2) of
        {ok, <<Control1:8, Control2:8>>} ->
            {ok, decode_charger(Control1, Control2)};
        Error ->
            Error
    end.

decode_charger(Control1, Control2) ->
    #{
        enabled => bit(Control1, 16#80),
        target_mv => element(((Control1 band 16#60) bsr 5) + 1, {4100, 4150, 4200, 4360}),
        termination_percent =>
            case bit(Control1, 16#10) of
                true -> 15;
                false -> 10
            end,
        current_ma => element((Control1 band 16#0F) + 1, ?CHARGE_CURRENT_STEPS),
        precharge_timeout_min => 30 + ((Control2 band 16#C0) bsr 6) * 10,
        external_current_ma => 300 + ((Control2 band 16#38) bsr 3) * 100,
        external_enabled => bit(Control2, 16#04),
        constant_current_timeout_hours => 7 + (Control2 band 16#03),
        raw => #{control1 => Control1, control2 => Control2}
    }.

configure_charger(Bus, Config) when is_map(Config) ->
    case validate_charger_config(Config) of
        ok -> configure_charger_valid(Bus, Config);
        Error -> Error
    end;
configure_charger(_Bus, Config) ->
    {error, {invalid_charger_config, Config}}.

configure_charger_valid(_Bus, Config) when map_size(Config) =:= 0 ->
    ok;
configure_charger_valid(Bus, Config) ->
    case read_registers(Bus, ?CHARGE_CONTROL1, 2) of
        {ok, <<Old1:8, Old2:8>>} ->
            New1 = charger_control1(Old1, Config),
            New2 = charger_control2(Old2, Config),
            apply_charger_registers(Bus, Old1, Old2, New1, New2);
        Error ->
            Error
    end.

apply_charger_registers(Bus, Old1, Old2, New1, New2) ->
    Disabled1 = New1 band 16#7F,
    Actions = changed_register_actions(Bus, [
        {charger_control_disabled, ?CHARGE_CONTROL1, Old1, Disabled1},
        {charger_timing, ?CHARGE_CONTROL2, Old2, New2},
        {charger_enabled_state, ?CHARGE_CONTROL1, Disabled1, New1}
    ]),
    apowers_config:execute(charger, Actions).

charger_control1(Old, Config) ->
    CurrentBits = charge_current_bits(maps:get(current_ma, Config, charge_current(Old))),
    TargetBits = charge_target_bits(maps:get(target_mv, Config, charge_target(Old))),
    TerminationBits =
        case maps:get(termination_percent, Config, termination_percent(Old)) of
            10 -> 0;
            15 -> 16#10
        end,
    EnabledBits = enabled_bits(maps:get(enabled, Config, bit(Old, 16#80)), 16#80),
    EnabledBits bor TargetBits bor TerminationBits bor CurrentBits.

charger_control2(Old, Config) ->
    Precharge =
        ((maps:get(precharge_timeout_min, Config, 30 + ((Old band 16#C0) bsr 6) * 10) - 30) div 10) bsl
            6,
    ExternalCurrent =
        ((maps:get(external_current_ma, Config, 300 + ((Old band 16#38) bsr 3) * 100) - 300) div
            100) bsl 3,
    ExternalEnabled = enabled_bits(maps:get(external_enabled, Config, bit(Old, 16#04)), 16#04),
    Timeout = maps:get(constant_current_timeout_hours, Config, 7 + (Old band 16#03)) - 7,
    Precharge bor ExternalCurrent bor ExternalEnabled bor Timeout.

validate_charger_config(Config) ->
    Allowed = [
        enabled,
        current_ma,
        target_mv,
        termination_percent,
        precharge_timeout_min,
        constant_current_timeout_hours,
        external_enabled,
        external_current_ma,
        allow_unsafe_high_voltage
    ],
    case unknown_keys(Config, Allowed) of
        [] -> validate_charger_values(Config);
        Unknown -> {error, {unknown_charger_options, Unknown}}
    end.

validate_charger_values(Config) ->
    Validators = [
        validate_optional_boolean(Config, enabled),
        validate_charge_current(maps:find(current_ma, Config)),
        validate_charge_target(maps:find(target_mv, Config), Config),
        validate_member(Config, termination_percent, [10, 15]),
        validate_member(Config, precharge_timeout_min, [30, 40, 50, 60]),
        validate_member(Config, constant_current_timeout_hours, [7, 8, 9, 10]),
        validate_optional_boolean(Config, external_enabled),
        validate_external_current(maps:find(external_current_ma, Config)),
        validate_optional_boolean(Config, allow_unsafe_high_voltage)
    ],
    first_error(Validators).

validate_charge_current(error) ->
    ok;
validate_charge_current({ok, Current}) ->
    case charge_current_index(Current, 1) of
        {ok, _} -> ok;
        error -> {error, {invalid_charge_current_ma, Current}}
    end.

validate_charge_target(error, _Config) ->
    ok;
validate_charge_target({ok, 4360}, Config) ->
    case maps:get(allow_unsafe_high_voltage, Config, false) of
        true -> ok;
        false -> {error, {unsafe_charge_target_mv, 4360, requires_allow_unsafe_high_voltage}}
    end;
validate_charge_target({ok, Target}, _Config) ->
    case lists:member(Target, [4100, 4150, 4200]) of
        true -> ok;
        false -> {error, {invalid_charge_target_mv, Target}}
    end.

validate_external_current(error) ->
    ok;
validate_external_current({ok, Current}) when
    is_integer(Current), Current >= 300, Current =< 1000, (Current - 300) rem 100 =:= 0
->
    ok;
validate_external_current({ok, Current}) ->
    {error, {invalid_external_charge_current_ma, Current}}.

charge_current(Register) ->
    element((Register band 16#0F) + 1, ?CHARGE_CURRENT_STEPS).

charge_target(Register) ->
    element(((Register band 16#60) bsr 5) + 1, {4100, 4150, 4200, 4360}).

termination_percent(Register) ->
    case bit(Register, 16#10) of
        true -> 15;
        false -> 10
    end.

charge_current_bits(Current) ->
    {ok, Index} = charge_current_index(Current, 1),
    Index - 1.

charge_current_index(_Current, Index) when Index > tuple_size(?CHARGE_CURRENT_STEPS) -> error;
charge_current_index(Current, Index) ->
    case element(Index, ?CHARGE_CURRENT_STEPS) of
        Current -> {ok, Index};
        _ -> charge_current_index(Current, Index + 1)
    end.

charge_target_bits(4100) -> 16#00;
charge_target_bits(4150) -> 16#20;
charge_target_bits(4200) -> 16#40;
charge_target_bits(4360) -> 16#60.

vbus(Bus) ->
    case read_register(Bus, ?INPUT_POWER_CONTROL) of
        {ok, Register} ->
            {ok, #{
                force_input_path => bit(Register, 16#80),
                voltage_limit_enabled => bit(Register, 16#40),
                voltage_limit_mv => 4000 + ((Register band 16#38) bsr 3) * 100,
                current_limit_ma => vbus_current_limit(Register),
                raw => Register
            }};
        Error ->
            Error
    end.

configure_vbus(Bus, Config) when is_map(Config) ->
    case validate_vbus_config(Config) of
        ok ->
            case read_register(Bus, ?INPUT_POWER_CONTROL) of
                {ok, Old} ->
                    New = vbus_register(Old, Config),
                    write_if_changed(Bus, ?INPUT_POWER_CONTROL, Old, New);
                Error ->
                    Error
            end;
        Error ->
            Error
    end;
configure_vbus(_Bus, Config) ->
    {error, {invalid_vbus_config, Config}}.

validate_vbus_config(Config) ->
    Allowed = [force_input_path, voltage_limit_enabled, voltage_limit_mv, current_limit_ma],
    case unknown_keys(Config, Allowed) of
        [] ->
            first_error([
                validate_optional_boolean(Config, force_input_path),
                validate_optional_boolean(Config, voltage_limit_enabled),
                validate_vbus_voltage(maps:find(voltage_limit_mv, Config)),
                validate_member(Config, current_limit_ma, [100, 500, unlimited])
            ]);
        Unknown ->
            {error, {unknown_vbus_options, Unknown}}
    end.

validate_vbus_voltage(error) ->
    ok;
validate_vbus_voltage({ok, Voltage}) when
    is_integer(Voltage), Voltage >= 4000, Voltage =< 4700, (Voltage - 4000) rem 100 =:= 0
->
    ok;
validate_vbus_voltage({ok, Voltage}) ->
    {error, {invalid_vbus_voltage_limit_mv, Voltage}}.

vbus_register(Old, Config) ->
    Force = enabled_bits(maps:get(force_input_path, Config, bit(Old, 16#80)), 16#80),
    VoltageEnabled = enabled_bits(maps:get(voltage_limit_enabled, Config, bit(Old, 16#40)), 16#40),
    Voltage =
        ((maps:get(voltage_limit_mv, Config, 4000 + ((Old band 16#38) bsr 3) * 100) - 4000) div 100) bsl
            3,
    Current = vbus_current_bits(maps:get(current_limit_ma, Config, vbus_current_limit(Old))),
    Reserved = Old band 16#04,
    Force bor VoltageEnabled bor Voltage bor Reserved bor Current.

vbus_current_limit(Register) when (Register band 16#02) =:= 0 -> unlimited;
vbus_current_limit(Register) when (Register band 16#01) =/= 0 -> 100;
vbus_current_limit(_Register) -> 500.

vbus_current_bits(unlimited) -> 0;
vbus_current_bits(500) -> 16#02;
vbus_current_bits(100) -> 16#03.

adc(Bus) ->
    case read_registers(Bus, ?ADC_ENABLE1, 3) of
        {ok, <<Enable1:8, Enable2:8, Rate:8>>} ->
            {ok, decode_adc_config(Enable1, Enable2, Rate)};
        Error ->
            Error
    end.

decode_adc_config(Enable1, Enable2, Rate) ->
    #{
        channels => enabled_adc_channels(Enable1, Enable2),
        sample_rate_hz => adc_sample_rate(Rate),
        ts_current_ua => 20 + ((Rate band 16#30) bsr 4) * 20,
        ts_mode =>
            case bit(Rate, 16#04) of
                true -> external_adc;
                false -> battery_temperature
            end,
        ts_current_output => element((Rate band 16#03) + 1, {off, charging, adc, always}),
        raw => #{enable1 => Enable1, enable2 => Enable2, rate => Rate}
    }.

configure_adc(Bus, Config) when is_map(Config) ->
    case validate_adc_config(Config) of
        ok -> configure_adc_valid(Bus, Config);
        Error -> Error
    end;
configure_adc(_Bus, Config) ->
    {error, {invalid_adc_config, Config}}.

configure_adc_valid(Bus, Config) ->
    case read_registers(Bus, ?ADC_ENABLE1, 3) of
        {ok, <<Old1:8, Old2:8, OldRate:8>>} ->
            NewRate = adc_rate_register(OldRate, Config),
            case adc_guard_actions(Bus, OldRate, NewRate, Config) of
                {ok, GuardActions} ->
                    apply_adc_registers(
                        Bus, Old1, Old2, OldRate, NewRate, Config, GuardActions
                    );
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

adc_guard_actions(_Bus, OldRate, NewRate, _Config) when
    (OldRate band 16#C0) =:= (NewRate band 16#C0)
->
    {ok, []};
adc_guard_actions(Bus, _OldRate, _NewRate, Config) ->
    case read_coulomb_raw(Bus) of
        {ok, 0, 0} ->
            {ok, []};
        {ok, _Charge, _Discharge} ->
            case maps:get(reset_coulomb, Config, false) of
                true -> {ok, [{reset_coulomb_counter, fun() -> clear_coulomb_counter(Bus) end}]};
                false -> {error, {coulomb_counter_not_empty, clear_or_set_reset_coulomb}}
            end;
        Error ->
            Error
    end.

apply_adc_registers(Bus, Old1, Old2, OldRate, NewRate, Config, GuardActions) ->
    {New1, New2} = adc_enable_registers(Old1, Old2, maps:find(channels, Config)),
    RegisterActions = changed_register_actions(Bus, [
        {adc_channels_primary, ?ADC_ENABLE1, Old1, New1},
        {adc_channels_secondary, ?ADC_ENABLE2, Old2, New2},
        {adc_rate, ?ADC_RATE, OldRate, NewRate}
    ]),
    apowers_config:execute(adc, GuardActions ++ RegisterActions).

validate_adc_config(Config) ->
    Allowed = [channels, sample_rate_hz, reset_coulomb, ts_current_ua, ts_mode, ts_current_output],
    case unknown_keys(Config, Allowed) of
        [] ->
            first_error([
                validate_adc_channels(maps:find(channels, Config)),
                validate_member(Config, sample_rate_hz, [25, 50, 100, 200]),
                validate_optional_boolean(Config, reset_coulomb),
                validate_member(Config, ts_current_ua, [20, 40, 60, 80]),
                validate_member(Config, ts_mode, [battery_temperature, external_adc]),
                validate_member(Config, ts_current_output, [off, charging, adc, always])
            ]);
        Unknown ->
            {error, {unknown_adc_options, Unknown}}
    end.

validate_adc_channels(error) ->
    ok;
validate_adc_channels({ok, all}) ->
    ok;
validate_adc_channels({ok, Channels}) when is_list(Channels) ->
    validate_adc_channels_list(Channels);
validate_adc_channels({ok, Channels}) ->
    {error, {invalid_adc_channels, Channels}}.

validate_adc_channels_list([]) ->
    ok;
validate_adc_channels_list([Channel | Rest]) ->
    case adc_channel_mask(Channel) of
        {ok, _Register, _Mask} -> validate_adc_channels_list(Rest);
        error -> {error, {invalid_adc_channel, Channel}}
    end.

adc_enable_registers(Old1, Old2, error) ->
    {Old1, Old2};
adc_enable_registers(_Old1, Old2, {ok, Channels}) ->
    {Bits1, Bits2} = adc_channel_bits(Channels),
    {Bits1, (Old2 band 16#7F) bor Bits2}.

adc_channel_bits(all) -> {16#FF, 16#80};
adc_channel_bits(Channels) -> adc_channel_bits(Channels, 0, 0).

adc_channel_bits([], Bits1, Bits2) ->
    {Bits1, Bits2};
adc_channel_bits([Channel | Rest], Bits1, Bits2) ->
    {ok, Register, Mask} = adc_channel_mask(Channel),
    case Register of
        1 -> adc_channel_bits(Rest, Bits1 bor Mask, Bits2);
        2 -> adc_channel_bits(Rest, Bits1, Bits2 bor Mask)
    end.

adc_channel_mask(battery_voltage) -> {ok, 1, 16#80};
adc_channel_mask(battery_current) -> {ok, 1, 16#40};
adc_channel_mask(acin_voltage) -> {ok, 1, 16#20};
adc_channel_mask(acin_current) -> {ok, 1, 16#10};
adc_channel_mask(vbus_voltage) -> {ok, 1, 16#08};
adc_channel_mask(vbus_current) -> {ok, 1, 16#04};
adc_channel_mask(system_voltage) -> {ok, 1, 16#02};
adc_channel_mask(ts) -> {ok, 1, 16#01};
adc_channel_mask(temperature) -> {ok, 2, 16#80};
adc_channel_mask(_Channel) -> error.

enabled_adc_channels(Enable1, Enable2) ->
    [
        Channel
     || {Channel, Register, Mask} <- adc_channel_specs(),
        adc_channel_enabled(Register, Mask, Enable1, Enable2)
    ].

adc_channel_enabled(1, Mask, Enable1, _Enable2) -> bit(Enable1, Mask);
adc_channel_enabled(2, Mask, _Enable1, Enable2) -> bit(Enable2, Mask).

adc_channel_specs() ->
    [
        {battery_voltage, 1, 16#80},
        {battery_current, 1, 16#40},
        {acin_voltage, 1, 16#20},
        {acin_current, 1, 16#10},
        {vbus_voltage, 1, 16#08},
        {vbus_current, 1, 16#04},
        {system_voltage, 1, 16#02},
        {ts, 1, 16#01},
        {temperature, 2, 16#80}
    ].

adc_rate_register(Old, Config) ->
    SampleRate = adc_rate_bits(maps:get(sample_rate_hz, Config, adc_sample_rate(Old))),
    TsCurrent =
        ((maps:get(ts_current_ua, Config, 20 + ((Old band 16#30) bsr 4) * 20) - 20) div 20) bsl 4,
    Reserved = Old band 16#08,
    TsMode =
        case maps:get(ts_mode, Config, ts_mode(Old)) of
            battery_temperature -> 0;
            external_adc -> 16#04
        end,
    TsOutput = ts_output_bits(maps:get(ts_current_output, Config, ts_output(Old))),
    SampleRate bor TsCurrent bor Reserved bor TsMode bor TsOutput.

adc_sample_rate(Register) -> 25 bsl ((Register band 16#C0) bsr 6).
adc_rate_bits(25) -> 16#00;
adc_rate_bits(50) -> 16#40;
adc_rate_bits(100) -> 16#80;
adc_rate_bits(200) -> 16#C0.

ts_mode(Register) ->
    case bit(Register, 16#04) of
        true -> external_adc;
        false -> battery_temperature
    end.
ts_output(Register) -> element((Register band 16#03) + 1, {off, charging, adc, always}).
ts_output_bits(off) -> 0;
ts_output_bits(charging) -> 1;
ts_output_bits(adc) -> 2;
ts_output_bits(always) -> 3.

measurements(Bus) ->
    case read_input_measurements(Bus) of
        {ok, Input} ->
            case read_battery_measurements(Bus) of
                {ok, Battery} ->
                    case read_ts_measurement(Bus) of
                        {ok, Ts} -> {ok, maps:merge(maps:merge(Input, Battery), Ts)};
                        Error -> Error
                    end;
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

read_input_measurements(Bus) ->
    case read_registers(Bus, ?ACIN_VOLTAGE, 10) of
        {ok, Values} -> {ok, decode_input_measurements(Values)};
        Error -> Error
    end.

read_battery_measurements(Bus) ->
    case read_registers(Bus, ?BATTERY_VOLTAGE, 8) of
        {ok, Values} -> {ok, decode_battery_measurements(Values)};
        Error -> Error
    end.

read_ts_measurement(Bus) ->
    case read_registers(Bus, ?TS_VOLTAGE, 2) of
        {ok, <<High:8, Low:8>>} ->
            Raw = decode_adc(High, Low, 4),
            {ok, #{ts => #{raw => Raw, microvolts => Raw * 800}}};
        Error ->
            Error
    end.

decode_input_measurements(
    <<AcinVH:8, AcinVL:8, AcinCH:8, AcinCL:8, VbusVH:8, VbusVL:8, VbusCH:8, VbusCL:8, TempH:8,
        TempL:8>>
) ->
    AcinV = decode_adc(AcinVH, AcinVL, 4),
    AcinC = decode_adc(AcinCH, AcinCL, 4),
    VbusV = decode_adc(VbusVH, VbusVL, 4),
    VbusC = decode_adc(VbusCH, VbusCL, 4),
    Temp = decode_adc(TempH, TempL, 4),
    #{
        acin => #{
            voltage_raw => AcinV,
            voltage_mv => round(AcinV * 1.7),
            current_raw => AcinC,
            current_ua => AcinC * 625
        },
        vbus => #{
            voltage_raw => VbusV,
            voltage_mv => round(VbusV * 1.7),
            current_raw => VbusC,
            current_ua => VbusC * 375
        },
        temperature => #{raw => Temp, millicelsius => Temp * 100 - 144700}
    }.

decode_battery_measurements(
    <<BatteryVH:8, BatteryVL:8, ChargeH:8, ChargeL:8, DischargeH:8, DischargeL:8, SystemH:8,
        SystemL:8>>
) ->
    BatteryV = decode_adc(BatteryVH, BatteryVL, 4),
    Charge = decode_adc(ChargeH, ChargeL, 5),
    Discharge = decode_adc(DischargeH, DischargeL, 5),
    System = decode_adc(SystemH, SystemL, 4),
    #{
        battery => #{
            voltage_raw => BatteryV,
            voltage_high_raw => BatteryVH,
            voltage_low_raw => BatteryVL,
            voltage_mv => round(BatteryV * 1.1),
            charge_current_raw => Charge,
            discharge_current_raw => Discharge,
            charge_current_ua => Charge * 500,
            discharge_current_ua => Discharge * 500,
            net_current_ua => (Charge - Discharge) * 500
        },
        system => #{voltage_raw => System, voltage_mv => round(System * 1.4)}
    }.

measurement(Bus, Channel) ->
    case measurement_group(Channel) of
        input -> read_and_select_measurement(Bus, Channel, fun read_input_measurements/1);
        battery -> read_and_select_measurement(Bus, Channel, fun read_battery_measurements/1);
        ts -> read_and_select_measurement(Bus, Channel, fun read_ts_measurement/1);
        error -> {error, {invalid_measurement, Channel}}
    end.

read_and_select_measurement(Bus, Channel, Read) ->
    case Read(Bus) of
        {ok, Values} -> measurement_value(Channel, Values);
        Error -> Error
    end.

measurement_group(acin) -> input;
measurement_group(vbus) -> input;
measurement_group(temperature) -> input;
measurement_group(battery_voltage) -> battery;
measurement_group(battery_current) -> battery;
measurement_group(system_voltage) -> battery;
measurement_group(ts) -> ts;
measurement_group(_Channel) -> error.

measurement_value(battery_voltage, #{battery := Battery}) ->
    {ok, select([voltage_raw, voltage_high_raw, voltage_low_raw, voltage_mv], Battery)};
measurement_value(battery_current, #{battery := Battery}) ->
    {ok,
        select(
            [
                charge_current_raw,
                discharge_current_raw,
                charge_current_ua,
                discharge_current_ua,
                net_current_ua
            ],
            Battery
        )};
measurement_value(acin, #{acin := Acin}) ->
    {ok, Acin};
measurement_value(vbus, #{vbus := Vbus}) ->
    {ok, Vbus};
measurement_value(system_voltage, #{system := System}) ->
    {ok, System};
measurement_value(temperature, #{temperature := Temperature}) ->
    {ok, Temperature};
measurement_value(ts, #{ts := Ts}) ->
    {ok, Ts};
measurement_value(Channel, _Values) ->
    {error, {invalid_measurement, Channel}}.

select(Keys, Map) ->
    maps:from_list([{Key, maps:get(Key, Map)} || Key <- Keys]).

power_config(Bus) ->
    case read_registers(Bus, ?POWER_DOWN_VOLTAGE, 2) of
        {ok, <<PowerDown:8, OffControl:8>>} ->
            case read_register(Bus, ?OVER_TEMPERATURE_CONTROL) of
                {ok, TemperatureControl} ->
                    {ok, #{
                        power_down_voltage_mv => 2600 + (PowerDown band 16#07) * 100,
                        battery_detection_enabled => bit(OffControl, 16#40),
                        over_temperature_shutdown_enabled => bit(TemperatureControl, 16#04),
                        raw => #{
                            power_down => PowerDown,
                            off_control => OffControl,
                            over_temperature_control => TemperatureControl
                        }
                    }};
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

configure_power(Bus, Config) when is_map(Config) ->
    case validate_power_config(Config) of
        ok -> configure_power_valid(Bus, Config);
        Error -> Error
    end;
configure_power(_Bus, Config) ->
    {error, {invalid_power_config, Config}}.

validate_power_config(Config) ->
    Allowed = [
        power_down_voltage_mv,
        battery_detection_enabled,
        over_temperature_shutdown_enabled
    ],
    case unknown_keys(Config, Allowed) of
        [] ->
            first_error([
                validate_power_down_voltage(maps:find(power_down_voltage_mv, Config)),
                validate_optional_boolean(Config, battery_detection_enabled),
                validate_optional_boolean(Config, over_temperature_shutdown_enabled)
            ]);
        Unknown ->
            {error, {unknown_power_options, Unknown}}
    end.

validate_power_down_voltage(error) ->
    ok;
validate_power_down_voltage({ok, Millivolts}) when
    is_integer(Millivolts),
    Millivolts >= 2600,
    Millivolts =< 3300,
    (Millivolts - 2600) rem 100 =:= 0
->
    ok;
validate_power_down_voltage({ok, Millivolts}) ->
    {error, {invalid_power_down_voltage_mv, Millivolts}}.

configure_power_valid(Bus, Config) ->
    case power_config(Bus) of
        {ok, #{raw := Raw}} ->
            OldPowerDown = maps:get(power_down, Raw),
            OldOffControl = maps:get(off_control, Raw),
            OldTemperature = maps:get(over_temperature_control, Raw),
            NewPowerDown = power_down_register(OldPowerDown, Config),
            NewOffControl = power_off_register(OldOffControl, Config),
            NewTemperature = temperature_control_register(OldTemperature, Config),
            Actions = changed_register_actions(Bus, [
                {power_down_voltage, ?POWER_DOWN_VOLTAGE, OldPowerDown, NewPowerDown},
                {battery_detection, ?POWER_OFF_CONTROL, OldOffControl, NewOffControl},
                {over_temperature_shutdown, ?OVER_TEMPERATURE_CONTROL, OldTemperature,
                    NewTemperature}
            ]),
            apowers_config:execute(power, Actions);
        Error ->
            Error
    end.

power_down_register(Old, Config) ->
    Millivolts = maps:get(power_down_voltage_mv, Config, 2600 + (Old band 16#07) * 100),
    (Old band 16#F8) bor ((Millivolts - 2600) div 100).

power_off_register(Old, Config) ->
    Enabled = maps:get(battery_detection_enabled, Config, bit(Old, 16#40)),
    (Old band (bnot 16#40)) bor enabled_bits(Enabled, 16#40).

temperature_control_register(Old, Config) ->
    Enabled = maps:get(over_temperature_shutdown_enabled, Config, bit(Old, 16#04)),
    (Old band (bnot 16#04)) bor enabled_bits(Enabled, 16#04).

power_key_policy(Bus) ->
    case read_register(Bus, ?POWER_KEY_CONTROL) of
        {ok, Register} ->
            {ok, #{
                power_on_press_ms => power_on_press_ms(Register),
                power_off_press_ms => power_off_press_ms(Register),
                long_press_irq_ms => long_press_irq_ms(Register),
                long_press_power_off_enabled => bit(Register, 16#08),
                raw => Register
            }};
        Error ->
            Error
    end.

configure_power_key(Bus, Config) when is_map(Config) ->
    case validate_power_key_config(Config) of
        ok ->
            case read_register(Bus, ?POWER_KEY_CONTROL) of
                {ok, Old} ->
                    write_if_changed(Bus, ?POWER_KEY_CONTROL, Old, power_key_register(Old, Config));
                Error ->
                    Error
            end;
        Error ->
            Error
    end;
configure_power_key(_Bus, Config) ->
    {error, {invalid_power_key_configuration, Config}}.

validate_power_key_config(Config) ->
    Allowed = [
        power_on_press_ms,
        power_off_press_ms,
        long_press_irq_ms,
        long_press_power_off_enabled
    ],
    case unknown_keys(Config, Allowed) of
        [] ->
            first_error([
                validate_member(Config, power_on_press_ms, power_on_press_values()),
                validate_member(Config, power_off_press_ms, power_off_press_values()),
                validate_member(Config, long_press_irq_ms, long_press_irq_values()),
                validate_optional_boolean(Config, long_press_power_off_enabled)
            ]);
        Unknown ->
            {error, {unknown_power_key_options, Unknown}}
    end.

power_key_register(Old, Config) ->
    PowerOn = power_on_press_bits(maps:get(power_on_press_ms, Config, power_on_press_ms(Old))),
    PowerOff = power_off_press_bits(maps:get(power_off_press_ms, Config, power_off_press_ms(Old))),
    LongPress = long_press_irq_bits(maps:get(long_press_irq_ms, Config, long_press_irq_ms(Old))),
    LongPressOff = enabled_bits(
        maps:get(long_press_power_off_enabled, Config, bit(Old, 16#08)), 16#08
    ),
    (Old band 16#04) bor PowerOn bor LongPress bor LongPressOff bor PowerOff.

power_on_press_values() -> [128, 512, 1000, 2000].
power_off_press_values() -> [4000, 6000, 8000, 10000].
long_press_irq_values() -> [1000, 1500, 2000, 2500].

power_on_press_ms(Register) -> element(((Register band 16#C0) bsr 6) + 1, {128, 512, 1000, 2000}).
power_off_press_ms(Register) -> element((Register band 16#03) + 1, {4000, 6000, 8000, 10000}).
long_press_irq_ms(Register) -> 1000 + ((Register band 16#30) bsr 4) * 500.

power_on_press_bits(Milliseconds) -> value_index(Milliseconds, power_on_press_values()) bsl 6.
power_off_press_bits(Milliseconds) -> value_index(Milliseconds, power_off_press_values()).
long_press_irq_bits(Milliseconds) -> value_index(Milliseconds, long_press_irq_values()) bsl 4.

charging_led(Bus) ->
    case read_register(Bus, ?POWER_OFF_CONTROL) of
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
                            case read_register(Bus, ?POWER_OFF_CONTROL) of
                                {ok, Old} ->
                                    write_if_changed(
                                        Bus,
                                        ?POWER_OFF_CONTROL,
                                        Old,
                                        charging_led_register(Old, Mode)
                                    );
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

charging_led_mode(Register) when (Register band 16#08) =:= 0 -> charger;
charging_led_mode(Register) ->
    element(((Register band 16#30) bsr 4) + 1, {off, blink_1hz, blink_4hz, on}).

charging_led_register(Old, charger) ->
    Old band (bnot 16#08);
charging_led_register(Old, Mode) ->
    ModeBits = value_index(Mode, [off, blink_1hz, blink_4hz, on]) bsl 4,
    (Old band 16#C7) bor 16#08 bor ModeBits.

charging_led_modes() -> [charger, off, blink_1hz, blink_4hz, on].

timer(Bus) ->
    case read_register(Bus, ?TIMER_CONTROL) of
        {ok, Register} ->
            Minutes = Register band 16#7F,
            {ok, #{
                enabled => Minutes =/= 0,
                expired => bit(Register, 16#80),
                timeout_minutes => timer_minutes(Minutes),
                raw => Register
            }};
        Error ->
            Error
    end.

configure_timer(Bus, Config) when is_map(Config) ->
    case unknown_keys(Config, [timeout_minutes]) of
        [] ->
            case maps:find(timeout_minutes, Config) of
                error ->
                    ok;
                {ok, Value} ->
                    case validate_timer_minutes(Value) of
                        ok -> write_register(Bus, ?TIMER_CONTROL, 16#80 bor timer_bits(Value));
                        Error -> Error
                    end
            end;
        Unknown ->
            {error, {unknown_timer_options, Unknown}}
    end;
configure_timer(_Bus, Config) ->
    {error, {invalid_timer_configuration, Config}}.

clear_timer_flag(Bus) ->
    case read_register(Bus, ?TIMER_CONTROL) of
        {ok, Register} -> write_register(Bus, ?TIMER_CONTROL, 16#80 bor (Register band 16#7F));
        Error -> Error
    end.

timer_minutes(0) -> disabled;
timer_minutes(Minutes) -> Minutes.

timer_bits(disabled) -> 0;
timer_bits(Minutes) -> Minutes.

validate_timer_minutes(disabled) -> ok;
validate_timer_minutes(Minutes) when is_integer(Minutes), Minutes >= 1, Minutes =< 127 -> ok;
validate_timer_minutes(Minutes) -> {error, {invalid_timer_timeout_minutes, Minutes}}.

backup_charger(Bus) ->
    case read_register(Bus, ?BACKUP_CHARGER_CONTROL) of
        {ok, Register} ->
            {ok, #{
                enabled => bit(Register, 16#80),
                target_mv => backup_target_mv(Register),
                current_ua => backup_current_ua(Register),
                raw => Register
            }};
        Error ->
            Error
    end.

configure_backup_charger(Bus, Config) when is_map(Config) ->
    Allowed = [enabled, target_mv, current_ua],
    case unknown_keys(Config, Allowed) of
        [] ->
            case
                first_error([
                    validate_optional_boolean(Config, enabled),
                    validate_member(Config, target_mv, backup_target_values()),
                    validate_member(Config, current_ua, backup_current_values())
                ])
            of
                ok ->
                    case read_register(Bus, ?BACKUP_CHARGER_CONTROL) of
                        {ok, Old} ->
                            write_if_changed(
                                Bus,
                                ?BACKUP_CHARGER_CONTROL,
                                Old,
                                backup_charger_register(Old, Config)
                            );
                        Error ->
                            Error
                    end;
                Error ->
                    Error
            end;
        Unknown ->
            {error, {unknown_backup_charger_options, Unknown}}
    end;
configure_backup_charger(_Bus, Config) ->
    {error, {invalid_backup_charger_configuration, Config}}.

backup_charger_register(Old, Config) ->
    Enabled = enabled_bits(maps:get(enabled, Config, bit(Old, 16#80)), 16#80),
    Target = backup_target_bits(maps:get(target_mv, Config, backup_target_mv(Old))),
    Current = backup_current_bits(maps:get(current_ua, Config, backup_current_ua(Old))),
    (Old band 16#1C) bor Enabled bor Target bor Current.

backup_target_mv(Register) -> element(((Register band 16#60) bsr 5) + 1, {3100, 3000, 3600, 2500}).
backup_current_ua(Register) -> element((Register band 16#03) + 1, {50, 100, 200, 400}).

backup_target_bits(3100) -> 0;
backup_target_bits(3000) -> 16#20;
backup_target_bits(3600) -> 16#40;
backup_target_bits(2500) -> 16#60.
backup_current_bits(Microamps) -> value_index(Microamps, backup_current_values()).

backup_target_values() -> [2500, 3000, 3100, 3600].
backup_current_values() -> [50, 100, 200, 400].

read_scratch_buffer(_Bus, _StartRegister, Size, {Offset, Length}) when
    is_integer(Offset),
    Offset >= 0,
    is_integer(Length),
    Length >= 0,
    Offset + Length =< Size,
    Length =:= 0
->
    {ok, <<>>};
read_scratch_buffer(Bus, StartRegister, Size, {Offset, Length}) when
    is_integer(Offset),
    Offset >= 0,
    is_integer(Length),
    Length > 0,
    Offset + Length =< Size
->
    read_registers(Bus, StartRegister + Offset, Length);
read_scratch_buffer(_Bus, _StartRegister, Size, {Offset, Length}) ->
    {error, {invalid_scratch_buffer_range, Offset, Length, Size}}.

write_scratch_buffer(Bus, StartRegister, Size, {Offset, Data}) when
    is_integer(Offset),
    Offset >= 0,
    is_binary(Data),
    Offset + byte_size(Data) =< Size
->
    Actions = scratch_write_actions(Bus, StartRegister + Offset, Offset, Data, []),
    apowers_config:execute(scratch_buffer, lists:reverse(Actions));
write_scratch_buffer(_Bus, _StartRegister, _Size, {_Offset, Data}) when not is_binary(Data) ->
    {error, {invalid_scratch_buffer_data, Data}};
write_scratch_buffer(_Bus, _StartRegister, Size, {Offset, Data}) ->
    Length =
        case is_binary(Data) of
            true -> byte_size(Data);
            false -> invalid
        end,
    {error, {invalid_scratch_buffer_range, Offset, Length, Size}}.

scratch_write_actions(_Bus, _Register, _Offset, <<>>, Actions) ->
    Actions;
scratch_write_actions(Bus, Register, Offset, <<Value:8, Rest/binary>>, Actions) ->
    scratch_write_actions(Bus, Register + 1, Offset + 1, Rest, [
        {{write_byte, Offset}, fun() -> write_register(Bus, Register, Value) end} | Actions
    ]).

value_index(Value, Values) -> value_index(Value, Values, 0).
value_index(Value, [Value | _Rest], Index) -> Index;
value_index(Value, [_Other | Rest], Index) -> value_index(Value, Rest, Index + 1).

initial_coulomb_state(Bus) ->
    case read_register(Bus, ?COULOMB_CONTROL) of
        {ok, Register} when (Register band 16#80) /= 0 -> {ok, enabled_unknown};
        {ok, _Register} -> {ok, disabled};
        Error -> Error
    end.

coulomb_counter(Bus) ->
    case read_coulomb_raw(Bus) of
        {ok, Charge, Discharge} ->
            case read_register(Bus, ?ADC_RATE) of
                {ok, RateRegister} ->
                    Rate = adc_sample_rate(RateRegister),
                    Net = Charge - Discharge,
                    MicroampHours = round(65536.0 * 500.0 * Net / 3600.0 / Rate),
                    {ok, #{
                        charge_raw => Charge,
                        discharge_raw => Discharge,
                        net_raw => Net,
                        sample_rate_hz => Rate,
                        net_microamp_hours => MicroampHours
                    }};
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

read_coulomb_raw(Bus) ->
    case read_registers(Bus, ?COULOMB_CHARGE_DATA, 8) of
        {ok, <<Charge:32/big-unsigned-integer, Discharge:32/big-unsigned-integer>>} ->
            {ok, Charge, Discharge};
        Error ->
            Error
    end.

set_coulomb_counter_state(Bus, running) ->
    update_register(Bus, ?COULOMB_CONTROL, 16#C0, 16#80);
set_coulomb_counter_state(Bus, suspended) ->
    update_register(Bus, ?COULOMB_CONTROL, 16#C0, 16#C0);
set_coulomb_counter_state(Bus, disabled) ->
    update_register(Bus, ?COULOMB_CONTROL, 16#80, 0);
set_coulomb_counter_state(_Bus, State) ->
    {error, {invalid_coulomb_counter_state, State}}.

clear_coulomb_counter(Bus) ->
    update_register(Bus, ?COULOMB_CONTROL, 16#20, 16#20).

interrupt_mask(Bus) ->
    read_interrupts(Bus, enable).

interrupt_status(Bus) ->
    read_interrupts(Bus, status).

read_interrupts(Bus, Kind) ->
    Registers = interrupt_registers(Kind),
    case read_register_list(Bus, Registers, []) of
        {ok, Values} -> {ok, enabled_interrupts(Kind, Values)};
        Error -> Error
    end.

set_interrupts_enabled(Bus, all, Enabled) when is_boolean(Enabled) ->
    set_interrupts_enabled(Bus, all_interrupt_events(), Enabled);
set_interrupts_enabled(Bus, Events, Enabled) when is_list(Events), is_boolean(Enabled) ->
    case interrupt_masks(Events) of
        {ok, Masks} -> apply_interrupt_masks(Bus, Masks, Enabled);
        Error -> Error
    end;
set_interrupts_enabled(_Bus, Events, Enabled) ->
    {error, {invalid_interrupt_configuration, Events, Enabled}}.

clear_interrupts(Bus) ->
    write_interrupt_statuses(Bus, [
        {?IRQ_STATUS1, 16#FE},
        {?IRQ_STATUS2, 16#FF},
        {?IRQ_STATUS3, 16#FB},
        {?IRQ_STATUS4, 16#FD},
        {?IRQ_STATUS5, 16#87}
    ]).

write_interrupt_statuses(_Bus, []) ->
    ok;
write_interrupt_statuses(Bus, [{Register, Mask} | Rest]) ->
    case write_register(Bus, Register, Mask) of
        ok -> write_interrupt_statuses(Bus, Rest);
        Error -> Error
    end.

interrupt_masks(Events) -> interrupt_masks(Events, #{}).

interrupt_masks([], Masks) ->
    {ok, Masks};
interrupt_masks([Event | Rest], Masks) ->
    case interrupt_spec(Event) of
        {ok, EnableRegister, _StatusRegister, Mask} ->
            Current = maps:get(EnableRegister, Masks, 0),
            interrupt_masks(Rest, Masks#{EnableRegister => Current bor Mask});
        error ->
            {error, {invalid_interrupt, Event}}
    end.

apply_interrupt_masks(Bus, Masks, Enabled) ->
    apply_interrupt_masks_list(Bus, maps:to_list(Masks), Enabled).

apply_interrupt_masks_list(_Bus, [], _Enabled) ->
    ok;
apply_interrupt_masks_list(Bus, [{Register, Mask} | Rest], Enabled) ->
    case update_register(Bus, Register, Mask, enabled_bits(Enabled, Mask)) of
        ok -> apply_interrupt_masks_list(Bus, Rest, Enabled);
        Error -> Error
    end.

enabled_interrupts(Kind, Values) ->
    [Event || Event <- all_interrupt_events(), interrupt_is_set(Kind, Event, Values)].

interrupt_is_set(Kind, Event, Values) ->
    {ok, EnableRegister, StatusRegister, Mask} = interrupt_spec(Event),
    Register =
        case Kind of
            enable -> EnableRegister;
            status -> StatusRegister
        end,
    bit(maps:get(Register, Values), Mask).

interrupt_registers(enable) ->
    [?IRQ_ENABLE1, ?IRQ_ENABLE2, ?IRQ_ENABLE3, ?IRQ_ENABLE4, ?IRQ_ENABLE5];
interrupt_registers(status) ->
    [?IRQ_STATUS1, ?IRQ_STATUS2, ?IRQ_STATUS3, ?IRQ_STATUS4, ?IRQ_STATUS5].

all_interrupt_events() ->
    [
        acin_over_voltage,
        acin_inserted,
        acin_removed,
        vbus_over_voltage,
        vbus_inserted,
        vbus_removed,
        vbus_below_voltage_limit,
        battery_inserted,
        battery_removed,
        battery_activation_started,
        battery_activation_finished,
        charging_started,
        charging_finished,
        battery_over_temperature,
        battery_under_temperature,
        pmic_over_temperature,
        charge_current_below_threshold,
        dcdc1_under_voltage,
        dcdc2_under_voltage,
        dcdc3_under_voltage,
        power_key_short,
        power_key_long,
        power_on,
        power_off,
        vbus_valid,
        vbus_invalid,
        vbus_session_valid,
        vbus_session_end,
        low_battery_warning,
        timer_timeout,
        gpio2_edge,
        gpio1_edge,
        gpio0_edge
    ].

interrupt_spec(acin_over_voltage) -> irq(?IRQ_ENABLE1, ?IRQ_STATUS1, 16#80);
interrupt_spec(acin_inserted) -> irq(?IRQ_ENABLE1, ?IRQ_STATUS1, 16#40);
interrupt_spec(acin_removed) -> irq(?IRQ_ENABLE1, ?IRQ_STATUS1, 16#20);
interrupt_spec(vbus_over_voltage) -> irq(?IRQ_ENABLE1, ?IRQ_STATUS1, 16#10);
interrupt_spec(vbus_inserted) -> irq(?IRQ_ENABLE1, ?IRQ_STATUS1, 16#08);
interrupt_spec(vbus_removed) -> irq(?IRQ_ENABLE1, ?IRQ_STATUS1, 16#04);
interrupt_spec(vbus_below_voltage_limit) -> irq(?IRQ_ENABLE1, ?IRQ_STATUS1, 16#02);
interrupt_spec(battery_inserted) -> irq(?IRQ_ENABLE2, ?IRQ_STATUS2, 16#80);
interrupt_spec(battery_removed) -> irq(?IRQ_ENABLE2, ?IRQ_STATUS2, 16#40);
interrupt_spec(battery_activation_started) -> irq(?IRQ_ENABLE2, ?IRQ_STATUS2, 16#20);
interrupt_spec(battery_activation_finished) -> irq(?IRQ_ENABLE2, ?IRQ_STATUS2, 16#10);
interrupt_spec(charging_started) -> irq(?IRQ_ENABLE2, ?IRQ_STATUS2, 16#08);
interrupt_spec(charging_finished) -> irq(?IRQ_ENABLE2, ?IRQ_STATUS2, 16#04);
interrupt_spec(battery_over_temperature) -> irq(?IRQ_ENABLE2, ?IRQ_STATUS2, 16#02);
interrupt_spec(battery_under_temperature) -> irq(?IRQ_ENABLE2, ?IRQ_STATUS2, 16#01);
interrupt_spec(pmic_over_temperature) -> irq(?IRQ_ENABLE3, ?IRQ_STATUS3, 16#80);
interrupt_spec(charge_current_below_threshold) -> irq(?IRQ_ENABLE3, ?IRQ_STATUS3, 16#40);
interrupt_spec(dcdc1_under_voltage) -> irq(?IRQ_ENABLE3, ?IRQ_STATUS3, 16#20);
interrupt_spec(dcdc2_under_voltage) -> irq(?IRQ_ENABLE3, ?IRQ_STATUS3, 16#10);
interrupt_spec(dcdc3_under_voltage) -> irq(?IRQ_ENABLE3, ?IRQ_STATUS3, 16#08);
interrupt_spec(power_key_short) -> irq(?IRQ_ENABLE3, ?IRQ_STATUS3, 16#02);
interrupt_spec(power_key_long) -> irq(?IRQ_ENABLE3, ?IRQ_STATUS3, 16#01);
interrupt_spec(power_on) -> irq(?IRQ_ENABLE4, ?IRQ_STATUS4, 16#80);
interrupt_spec(power_off) -> irq(?IRQ_ENABLE4, ?IRQ_STATUS4, 16#40);
interrupt_spec(vbus_valid) -> irq(?IRQ_ENABLE4, ?IRQ_STATUS4, 16#20);
interrupt_spec(vbus_invalid) -> irq(?IRQ_ENABLE4, ?IRQ_STATUS4, 16#10);
interrupt_spec(vbus_session_valid) -> irq(?IRQ_ENABLE4, ?IRQ_STATUS4, 16#08);
interrupt_spec(vbus_session_end) -> irq(?IRQ_ENABLE4, ?IRQ_STATUS4, 16#04);
interrupt_spec(low_battery_warning) -> irq(?IRQ_ENABLE4, ?IRQ_STATUS4, 16#01);
interrupt_spec(timer_timeout) -> irq(?IRQ_ENABLE5, ?IRQ_STATUS5, 16#80);
interrupt_spec(gpio2_edge) -> irq(?IRQ_ENABLE5, ?IRQ_STATUS5, 16#04);
interrupt_spec(gpio1_edge) -> irq(?IRQ_ENABLE5, ?IRQ_STATUS5, 16#02);
interrupt_spec(gpio0_edge) -> irq(?IRQ_ENABLE5, ?IRQ_STATUS5, 16#01);
interrupt_spec(_Event) -> error.

irq(EnableRegister, StatusRegister, Mask) -> {ok, EnableRegister, StatusRegister, Mask}.

read_register_list(_Bus, [], Values) ->
    {ok, maps:from_list(Values)};
read_register_list(Bus, [Register | Rest], Values) ->
    case read_register(Bus, Register) of
        {ok, Value} -> read_register_list(Bus, Rest, [{Register, Value} | Values]);
        Error -> Error
    end.

sleep(Bus) ->
    update_register(Bus, ?POWER_DOWN_VOLTAGE, 16#08, 16#08).

shutdown(Bus) ->
    update_register(Bus, ?POWER_OFF_CONTROL, 16#80, 16#80).

validate_optional_boolean(Config, Key) ->
    case maps:find(Key, Config) of
        error -> ok;
        {ok, Value} when is_boolean(Value) -> ok;
        {ok, Value} -> {error, {invalid_option, Key, Value}}
    end.

validate_member(Config, Key, Allowed) ->
    case maps:find(Key, Config) of
        error ->
            ok;
        {ok, Value} ->
            case lists:member(Value, Allowed) of
                true -> ok;
                false -> {error, {invalid_option, Key, Value, Allowed}}
            end
    end.

first_error([]) -> ok;
first_error([ok | Rest]) -> first_error(Rest);
first_error([Error | _Rest]) -> Error.

unknown_keys(Config, Allowed) ->
    [Key || Key <- maps:keys(Config), not lists:member(Key, Allowed)].

enabled_bits(true, Mask) -> Mask;
enabled_bits(false, _Mask) -> 0.

bit(Value, Mask) ->
    (Value band Mask) /= 0.

decode_adc(High, Low, LowBits) ->
    (High bsl LowBits) bor (Low band ((1 bsl LowBits) - 1)).

write_if_changed(_Bus, _Register, Value, Value) -> ok;
write_if_changed(Bus, Register, _Old, New) -> write_register(Bus, Register, New).

changed_register_actions(_Bus, []) ->
    [];
changed_register_actions(Bus, [{_Action, _Register, Value, Value} | Rest]) ->
    changed_register_actions(Bus, Rest);
changed_register_actions(Bus, [{Action, Register, _Old, New} | Rest]) ->
    [
        {Action, fun() -> write_register(Bus, Register, New) end}
        | changed_register_actions(Bus, Rest)
    ].

update_register(Bus, Register, Mask, Value) ->
    case read_register(Bus, Register) of
        {ok, Current} ->
            NewValue = (Current band (bnot Mask)) bor (Value band Mask),
            write_if_changed(Bus, Register, Current, NewValue);
        Error ->
            Error
    end.

read_register(Bus, Register) ->
    case transport_read(Bus, Register, 1) of
        {ok, <<Value:8>>} -> {ok, Value};
        {ok, [Value]} when is_integer(Value), Value >= 0, Value =< 16#FF -> {ok, Value};
        {ok, Value} when is_integer(Value), Value >= 0, Value =< 16#FF -> {ok, Value};
        {ok, Other} -> {error, {invalid_transport_data, Register, 1, Other}};
        {error, _Reason} = Error -> Error;
        Other -> {error, {unexpected_transport_reply, Other}}
    end.

read_registers(Bus, StartRegister, Count) ->
    case transport_read(Bus, StartRegister, Count) of
        {ok, Values} when is_binary(Values), byte_size(Values) =:= Count -> {ok, Values};
        {ok, Values} when is_list(Values), length(Values) =:= Count ->
            try
                {ok, list_to_binary(Values)}
            catch
                _:_ -> {error, {invalid_transport_data, StartRegister, Count, Values}}
            end;
        {ok, Other} ->
            {error, {invalid_transport_data, StartRegister, Count, Other}};
        {error, _Reason} = Error ->
            Error;
        Other ->
            {error, {unexpected_transport_reply, Other}}
    end.

write_register(Bus, Register, Value) when
    is_integer(Value), Value >= 0, Value =< 16#FF
->
    case transport_write(Bus, <<Register:8, Value:8>>) of
        ok -> ok;
        {error, _Reason} = Error -> Error;
        Other -> {error, {unexpected_transport_reply, Other}}
    end.

transport_read(Bus, Register, Count) ->
    Transport = maps:get(transport, Bus),
    Handle = maps:get(handle, Bus),
    Address = maps:get(address, Bus),
    retry(
        fun() -> Transport:read(Handle, Address, Register, Count) end,
        maps:get(retries, Bus, 0),
        maps:get(retry_delay_ms, Bus, 0)
    ).

transport_write(Bus, Data) ->
    Transport = maps:get(transport, Bus),
    Handle = maps:get(handle, Bus),
    Address = maps:get(address, Bus),
    retry(
        fun() -> Transport:write(Handle, Address, Data) end,
        maps:get(retries, Bus, 0),
        maps:get(retry_delay_ms, Bus, 0)
    ).

retry(Operation, Retries, Delay) ->
    case Operation() of
        {error, _Reason} when Retries > 0 ->
            maybe_delay(Delay),
            retry(Operation, Retries - 1, Delay);
        Result ->
            Result
    end.

maybe_delay(0) -> ok;
maybe_delay(Milliseconds) -> timer:sleep(Milliseconds).
