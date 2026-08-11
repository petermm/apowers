%% SPDX-License-Identifier: MIT
%% @private
%% @doc AXP202 backend for the unified APowers API.
-module(apowers_axp202).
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

-define(OUTPUT_CONTROL, 16#12).
-define(DCDC2_VOLTAGE, 16#23).
-define(DCDC3_VOLTAGE, 16#27).
-define(LDO24_VOLTAGE, 16#28).
-define(LDO3_VOLTAGE, 16#29).
-define(GPIO0_CONTROL, 16#90).
-define(GPIO0_VOLTAGE, 16#91).
-define(INPUT_POWER_CONTROL, 16#30).
-define(DCDC_MODE_CONTROL, 16#80).
-define(IRQ_ENABLE1, 16#40).
-define(IRQ_STATUS1, 16#48).
-define(MODULE_ID, 16#41).
-define(SCRATCH_BUFFER_START, 16#04).
-define(SCRATCH_BUFFER_SIZE, 12).

model() -> axp202.
default_address() -> 16#35.
candidate_addresses() -> [default_address()].
chip_id() -> 16#41.

capabilities() ->
    #{
        model => axp202,
        rails => rail_capabilities(),
        charger => #{
            current_ma => [
                100, 190, 280, 360, 450, 550, 630, 700, 780, 880, 960, 1000, 1080, 1160, 1240, 1320
            ],
            target_mv => [4100, 4150, 4200, 4360],
            unsafe_target_mv => [4360],
            termination_percent => [10, 15],
            precharge_timeout_min => [30, 40, 50, 60],
            constant_current_timeout_hours => [7, 8, 9, 10],
            external_current_ma => #{ranges => [{300, 1000, 100}]}
        },
        vbus => #{
            current_limit_ma => [100, 500, 900, unlimited],
            voltage_limit_mv => #{ranges => [{4000, 4700, 100}]}
        },
        power_key => power_key_capabilities(),
        charging_led => #{modes => charging_led_modes()},
        timer => timer_capabilities(),
        backup_charger => backup_charger_capabilities(),
        scratch_buffer => #{size_bytes => ?SCRATCH_BUFFER_SIZE},
        adc => #{sample_rate_hz => [25, 50, 100, 200], channels => adc_channels()},
        measurements => [
            acin, vbus, battery_voltage, battery_current, system_voltage, ts, temperature
        ],
        interrupts => interrupt_events(),
        features => [
            adc,
            battery_detection,
            charger,
            charging_led,
            backup_charger,
            coulomb_counter,
            dcdc_work_modes,
            interrupts,
            ldo3_vbus_passthrough,
            output_protection,
            over_temperature_shutdown,
            power_key,
            scratch_buffer,
            shutdown,
            sleep,
            timer,
            vbus_limits
        ]
    }.

probe(Bus) ->
    case apowers_bus:read_register(Bus, 16#03) of
        {ok, ?MODULE_ID} ->
            {ok, #{chip => axp202, chip_id => ?MODULE_ID, address => apowers_bus:address(Bus)}};
        {ok, ChipId} ->
            {error, {unexpected_chip_id, ChipId}};
        Error ->
            Error
    end.

init(Bus) ->
    case apowers_axp19x_registers:initial_coulomb_state(Bus) of
        {ok, CounterState} -> {ok, #{coulomb_state => CounterState}};
        Error -> Error
    end.

handle_request(probe, Bus, State) ->
    result(probe(Bus), State);
handle_request(status, Bus, State) ->
    result(apowers_axp19x_registers:status(Bus), State);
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
    result(apowers_axp19x_registers:charger(Bus), State);
handle_request({configure_charger, Config}, Bus, State) ->
    result(apowers_axp19x_registers:configure_charger(Bus, Config), State);
handle_request(vbus, Bus, State) ->
    result(vbus(Bus), State);
handle_request({configure_vbus, Config}, Bus, State) ->
    result(configure_vbus(Bus, Config), State);
handle_request(adc, Bus, State) ->
    result(apowers_axp19x_registers:adc(Bus), State);
handle_request({configure_adc, Config}, Bus, State) ->
    result(apowers_axp19x_registers:configure_adc(Bus, Config), State);
handle_request(measurements, Bus, State) ->
    result(apowers_axp19x_registers:measurements(Bus), State);
handle_request({measurement, Channel}, Bus, State) ->
    result(apowers_axp19x_registers:measurement(Bus, Channel), State);
handle_request(power_config, Bus, State) ->
    result(apowers_axp19x_registers:power_config(Bus), State);
handle_request({configure_power, Config}, Bus, State) ->
    result(apowers_axp19x_registers:configure_power(Bus, Config), State);
handle_request(power_key_policy, Bus, State) ->
    result(apowers_axp19x_registers:power_key_policy(Bus), State);
handle_request({configure_power_key, Config}, Bus, State) ->
    result(apowers_axp19x_registers:configure_power_key(Bus, Config), State);
handle_request(charging_led, Bus, State) ->
    result(apowers_axp19x_registers:charging_led(Bus), State);
handle_request({configure_charging_led, Config}, Bus, State) ->
    result(apowers_axp19x_registers:configure_charging_led(Bus, Config), State);
handle_request(timer, Bus, State) ->
    result(apowers_axp19x_registers:timer(Bus), State);
handle_request({configure_timer, Config}, Bus, State) ->
    result(apowers_axp19x_registers:configure_timer(Bus, Config), State);
handle_request(clear_timer_flag, Bus, State) ->
    result(apowers_axp19x_registers:clear_timer_flag(Bus), State);
handle_request(backup_charger, Bus, State) ->
    result(apowers_axp19x_registers:backup_charger(Bus), State);
handle_request({configure_backup_charger, Config}, Bus, State) ->
    result(apowers_axp19x_registers:configure_backup_charger(Bus, Config), State);
handle_request(scratch_buffer, Bus, State) ->
    result(
        apowers_axp19x_registers:read_scratch_buffer(
            Bus, ?SCRATCH_BUFFER_START, ?SCRATCH_BUFFER_SIZE, {0, ?SCRATCH_BUFFER_SIZE}
        ),
        State
    );
handle_request({read_scratch_buffer, Offset, Length}, Bus, State) ->
    result(
        apowers_axp19x_registers:read_scratch_buffer(
            Bus, ?SCRATCH_BUFFER_START, ?SCRATCH_BUFFER_SIZE, {Offset, Length}
        ),
        State
    );
handle_request({write_scratch_buffer, Offset, Data}, Bus, State) ->
    result(
        apowers_axp19x_registers:write_scratch_buffer(
            Bus, ?SCRATCH_BUFFER_START, ?SCRATCH_BUFFER_SIZE, {Offset, Data}
        ),
        State
    );
handle_request(coulomb_counter, Bus, State) ->
    case apowers_axp19x_registers:coulomb_counter(Bus) of
        {ok, Counter} -> {{ok, Counter#{state => maps:get(coulomb_state, State)}}, State};
        Error -> {Error, State}
    end;
handle_request({set_coulomb_counter_state, CounterState}, Bus, State) ->
    case apowers_axp19x_registers:set_coulomb_counter_state(Bus, CounterState) of
        ok -> {ok, State#{coulomb_state := CounterState}};
        Error -> {Error, State}
    end;
handle_request(clear_coulomb_counter, Bus, State) ->
    result(apowers_axp19x_registers:clear_coulomb_counter(Bus), State);
handle_request(interrupt_mask, Bus, State) ->
    result(read_interrupts(Bus, enable), State);
handle_request(interrupt_status, Bus, State) ->
    result(read_interrupts(Bus, status), State);
handle_request({set_interrupts_enabled, Events, Enabled}, Bus, State) ->
    result(set_interrupts_enabled(Bus, Events, Enabled), State);
handle_request(clear_interrupts, Bus, State) ->
    result(clear_interrupts(Bus), State);
handle_request(shutdown, Bus, State) ->
    result(apowers_axp19x_registers:shutdown(Bus), State);
handle_request(sleep, Bus, State) ->
    result(apowers_axp19x_registers:sleep(Bus), State);
handle_request(Request, _Bus, State) ->
    {{error, {unsupported_request, Request}}, State}.

rails(Bus) ->
    case apowers_bus:read_register(Bus, ?OUTPUT_CONTROL) of
        {ok, Enabled} ->
            case read_rail_registers(Bus) of
                {ok, Dcdc2, Dcdc3, Ldo24, Ldo3, Gpio0Control, Gpio0Voltage, WorkModes} ->
                    {ok, #{
                        dcdc2 => dcdc_value(
                            Enabled, 16#10, 700 + (Dcdc2 band 16#3F) * 25, WorkModes, 16#04
                        ),
                        dcdc3 => dcdc_value(
                            Enabled, 16#02, 700 + (Dcdc3 band 16#7F) * 25, WorkModes, 16#02
                        ),
                        ldo2 => rail_value(Enabled, 16#04, 1800 + ((Ldo24 bsr 4) band 16#0F) * 100),
                        ldo3 => ldo3_value(Enabled, Ldo3),
                        ldo4 => rail_value(Enabled, 16#08, ldo4_voltage(Ldo24 band 16#0F)),
                        ldoio => #{
                            enabled => (Gpio0Control band 16#07) =:= 16#02,
                            voltage_mv => 1800 + ((Gpio0Voltage bsr 4) band 16#0F) * 100
                        }
                    }};
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

read_rail_registers(Bus) ->
    case apowers_bus:read_register(Bus, ?DCDC2_VOLTAGE) of
        {ok, Dcdc2} ->
            case apowers_bus:read_registers(Bus, ?DCDC3_VOLTAGE, 3) of
                {ok, <<Dcdc3:8, Ldo24:8, Ldo3:8>>} ->
                    case apowers_bus:read_registers(Bus, ?GPIO0_CONTROL, 2) of
                        {ok, <<Gpio0Control:8, Gpio0Voltage:8>>} ->
                            case apowers_bus:read_register(Bus, ?DCDC_MODE_CONTROL) of
                                {ok, WorkModes} ->
                                    {ok, Dcdc2, Dcdc3, Ldo24, Ldo3, Gpio0Control, Gpio0Voltage,
                                        WorkModes};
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

rail_value(Enabled, Mask, Voltage) ->
    #{enabled => (Enabled band Mask) =/= 0, voltage_mv => Voltage}.

dcdc_value(Enabled, EnableMask, Voltage, WorkModes, WorkModeMask) ->
    (rail_value(Enabled, EnableMask, Voltage))#{
        work_mode =>
            case (WorkModes band WorkModeMask) =/= 0 of
                true -> pwm;
                false -> automatic
            end
    }.

ldo3_value(Enabled, Register) when (Register band 16#80) =/= 0 ->
    #{enabled => (Enabled band 16#40) =/= 0, source => vbus, mode => passthrough};
ldo3_value(Enabled, Register) ->
    #{
        enabled => (Enabled band 16#40) =/= 0,
        voltage_mv => 700 + (Register band 16#7F) * 25,
        mode => ldo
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
apply_rail_action(Bus, {mode, Rail, Mode}) ->
    set_rail_mode(Bus, Rail, Mode);
apply_rail_action(Bus, {work_mode, Rail, Mode}) ->
    set_rail_work_mode(Bus, Rail, Mode);
apply_rail_action(Bus, {voltage_mv, Rail, Millivolts}) ->
    set_rail_voltage(Bus, Rail, Millivolts).

set_rail_enabled(Bus, ldoio, true) ->
    apowers_bus:update_register(Bus, ?GPIO0_CONTROL, 16#07, 16#02);
set_rail_enabled(Bus, ldoio, false) ->
    apowers_bus:update_register(Bus, ?GPIO0_CONTROL, 16#07, 0);
set_rail_enabled(Bus, Rail, Enabled) ->
    case rail_enable_mask(Rail) of
        {ok, Mask} ->
            apowers_bus:update_register(Bus, ?OUTPUT_CONTROL, Mask, bool_bits(Enabled, Mask));
        error ->
            {error, {unsupported_rail, Rail}}
    end.

set_rail_voltage(Bus, dcdc2, Millivolts) ->
    apowers_bus:update_register(Bus, ?DCDC2_VOLTAGE, 16#3F, (Millivolts - 700) div 25);
set_rail_voltage(Bus, dcdc3, Millivolts) ->
    apowers_bus:update_register(Bus, ?DCDC3_VOLTAGE, 16#7F, (Millivolts - 700) div 25);
set_rail_voltage(Bus, ldo2, Millivolts) ->
    apowers_bus:update_register(Bus, ?LDO24_VOLTAGE, 16#F0, ((Millivolts - 1800) div 100) bsl 4);
set_rail_voltage(Bus, ldo3, Millivolts) ->
    %% An explicit voltage request selects regulated-LDO mode rather than silently
    %% leaving the output in VBUS pass-through mode.
    apowers_bus:update_register(Bus, ?LDO3_VOLTAGE, 16#FF, (Millivolts - 700) div 25);
set_rail_voltage(Bus, ldo4, Millivolts) ->
    apowers_bus:update_register(Bus, ?LDO24_VOLTAGE, 16#0F, ldo4_index(Millivolts));
set_rail_voltage(Bus, ldoio, Millivolts) ->
    apowers_bus:update_register(Bus, ?GPIO0_VOLTAGE, 16#F0, ((Millivolts - 1800) div 100) bsl 4);
set_rail_voltage(_Bus, Rail, _Millivolts) ->
    {error, {unsupported, {rail_voltage, Rail}}}.

rail_enable_mask(dcdc2) -> {ok, 16#10};
rail_enable_mask(dcdc3) -> {ok, 16#02};
rail_enable_mask(ldo2) -> {ok, 16#04};
rail_enable_mask(ldo3) -> {ok, 16#40};
rail_enable_mask(ldo4) -> {ok, 16#08};
rail_enable_mask(_Rail) -> error.

set_rail_mode(Bus, ldo3, ldo) ->
    apowers_bus:update_register(Bus, ?LDO3_VOLTAGE, 16#80, 0);
set_rail_mode(Bus, ldo3, passthrough) ->
    apowers_bus:update_register(Bus, ?LDO3_VOLTAGE, 16#80, 16#80);
set_rail_mode(_Bus, Rail, Mode) ->
    {error, {unsupported, {rail_mode, Rail, Mode}}}.

set_rail_work_mode(Bus, Rail, Mode) ->
    case rail_work_mode_mask(Rail) of
        {ok, Mask} ->
            Bits =
                case Mode of
                    automatic -> 0;
                    pwm -> Mask
                end,
            apowers_bus:update_register(Bus, ?DCDC_MODE_CONTROL, Mask, Bits);
        error ->
            {error, {unsupported, {rail_work_mode, Rail}}}
    end.

rail_work_mode_mask(dcdc2) -> {ok, 16#04};
rail_work_mode_mask(dcdc3) -> {ok, 16#02};
rail_work_mode_mask(_Rail) -> error.

rail_capabilities() ->
    #{
        dcdc2 => dcdc([{700, 2275, 25}]),
        dcdc3 => dcdc([{700, 3500, 25}]),
        ldo2 => rail([{1800, 3300, 100}]),
        ldo3 => (rail([{700, 3500, 25}]))#{
            modes => [ldo, passthrough],
            voltage_modes => [ldo]
        },
        ldo4 => #{configurable => true, voltage_mv => #{values => ldo4_values()}},
        ldoio => rail([{1800, 3300, 100}])
    }.

rail(Ranges) -> #{configurable => true, voltage_mv => #{ranges => Ranges}}.
dcdc(Ranges) -> (rail(Ranges))#{work_modes => [automatic, pwm]}.

power_key_capabilities() ->
    #{
        power_on_press_ms => [128, 512, 1000, 2000],
        power_off_press_ms => [4000, 6000, 8000, 10000],
        long_press_irq_ms => [1000, 1500, 2000, 2500],
        long_press_power_off_enabled => true
    }.

charging_led_modes() -> [charger, off, blink_1hz, blink_4hz, on].

timer_capabilities() -> #{timeout_minutes => #{ranges => [{1, 127, 1}]}}.
backup_charger_capabilities() ->
    #{target_mv => [2500, 3000, 3100, 3600], current_ua => [50, 100, 200, 400]}.

ldo4_values() ->
    [
        1250,
        1300,
        1400,
        1500,
        1600,
        1700,
        1800,
        1900,
        2000,
        2500,
        2700,
        2800,
        3000,
        3100,
        3200,
        3300
    ].
ldo4_index(Value) -> ldo4_index(Value, ldo4_values(), 0).
ldo4_index(Value, [Value | _Rest], Index) -> Index;
ldo4_index(Value, [_Other | Rest], Index) -> ldo4_index(Value, Rest, Index + 1).
ldo4_voltage(Index) ->
    element(
        Index + 1,
        {1250, 1300, 1400, 1500, 1600, 1700, 1800, 1900, 2000, 2500, 2700, 2800, 3000, 3100, 3200,
            3300}
    ).

vbus(Bus) ->
    case apowers_bus:read_register(Bus, ?INPUT_POWER_CONTROL) of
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
            case apowers_bus:read_register(Bus, ?INPUT_POWER_CONTROL) of
                {ok, Old} ->
                    New = vbus_register(Old, Config),
                    case New =:= Old of
                        true -> ok;
                        false -> apowers_bus:write_register(Bus, ?INPUT_POWER_CONTROL, New)
                    end;
                Error ->
                    Error
            end;
        Error ->
            Error
    end;
configure_vbus(_Bus, Config) ->
    {error, {invalid_vbus_configuration, Config}}.

validate_vbus_config(Config) ->
    Allowed = [force_input_path, voltage_limit_enabled, voltage_limit_mv, current_limit_ma],
    case [Key || Key <- maps:keys(Config), not lists:member(Key, Allowed)] of
        [] ->
            first_error([
                validate_boolean(Config, force_input_path),
                validate_boolean(Config, voltage_limit_enabled),
                validate_vbus_voltage(maps:find(voltage_limit_mv, Config)),
                validate_member(Config, current_limit_ma, [100, 500, 900, unlimited])
            ]);
        Unknown ->
            {error, {unknown_vbus_options, Unknown}}
    end.

validate_boolean(Config, Key) ->
    case maps:find(Key, Config) of
        error -> ok;
        {ok, Value} when is_boolean(Value) -> ok;
        {ok, Value} -> {error, {invalid_boolean, Key, Value}}
    end.

validate_vbus_voltage(error) ->
    ok;
validate_vbus_voltage({ok, Voltage}) when
    is_integer(Voltage), Voltage >= 4000, Voltage =< 4700, (Voltage - 4000) rem 100 =:= 0
->
    ok;
validate_vbus_voltage({ok, Voltage}) ->
    {error, {invalid_vbus_voltage_limit_mv, Voltage}}.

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

first_error([]) -> ok;
first_error([ok | Rest]) -> first_error(Rest);
first_error([Error | _Rest]) -> Error.

vbus_register(Old, Config) ->
    Force = bool_bits(maps:get(force_input_path, Config, bit(Old, 16#80)), 16#80),
    VoltageEnabled = bool_bits(maps:get(voltage_limit_enabled, Config, bit(Old, 16#40)), 16#40),
    Voltage =
        ((maps:get(voltage_limit_mv, Config, 4000 + ((Old band 16#38) bsr 3) * 100) - 4000) div 100) bsl
            3,
    Current = vbus_current_bits(maps:get(current_limit_ma, Config, vbus_current_limit(Old))),
    Force bor VoltageEnabled bor Voltage bor Current.

vbus_current_limit(Register) -> element((Register band 16#03) + 1, {900, 500, 100, unlimited}).
vbus_current_bits(900) -> 0;
vbus_current_bits(500) -> 1;
vbus_current_bits(100) -> 2;
vbus_current_bits(unlimited) -> 3.

read_interrupts(Bus, Kind) ->
    Start =
        case Kind of
            enable -> ?IRQ_ENABLE1;
            status -> ?IRQ_STATUS1
        end,
    case apowers_bus:read_registers(Bus, Start, 5) of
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
    Value =
        case Enabled of
            true -> Mask;
            false -> 0
        end,
    case apowers_bus:update_register(Bus, ?IRQ_ENABLE1 + Index, Mask, Value) of
        ok -> apply_interrupt_masks(Bus, Rest, Enabled);
        Error -> Error
    end.

clear_interrupts(Bus) -> clear_interrupts(Bus, 0).
clear_interrupts(_Bus, 5) ->
    ok;
clear_interrupts(Bus, Index) ->
    case apowers_bus:write_register(Bus, ?IRQ_STATUS1 + Index, 16#FF) of
        ok -> clear_interrupts(Bus, Index + 1);
        Error -> Error
    end.

interrupt_set(Event, Values) ->
    {ok, Index, Mask} = interrupt_spec(Event),
    (binary:at(Values, Index) band Mask) =/= 0.

interrupt_events() ->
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

interrupt_spec(acin_over_voltage) -> irq(0, 16#80);
interrupt_spec(acin_inserted) -> irq(0, 16#40);
interrupt_spec(acin_removed) -> irq(0, 16#20);
interrupt_spec(vbus_over_voltage) -> irq(0, 16#10);
interrupt_spec(vbus_inserted) -> irq(0, 16#08);
interrupt_spec(vbus_removed) -> irq(0, 16#04);
interrupt_spec(vbus_below_voltage_limit) -> irq(0, 16#02);
interrupt_spec(battery_inserted) -> irq(1, 16#80);
interrupt_spec(battery_removed) -> irq(1, 16#40);
interrupt_spec(battery_activation_started) -> irq(1, 16#20);
interrupt_spec(battery_activation_finished) -> irq(1, 16#10);
interrupt_spec(charging_started) -> irq(1, 16#08);
interrupt_spec(charging_finished) -> irq(1, 16#04);
interrupt_spec(battery_over_temperature) -> irq(1, 16#02);
interrupt_spec(battery_under_temperature) -> irq(1, 16#01);
interrupt_spec(pmic_over_temperature) -> irq(2, 16#80);
interrupt_spec(charge_current_below_threshold) -> irq(2, 16#40);
interrupt_spec(dcdc2_under_voltage) -> irq(2, 16#10);
interrupt_spec(dcdc3_under_voltage) -> irq(2, 16#08);
interrupt_spec(power_key_short) -> irq(2, 16#02);
interrupt_spec(power_key_long) -> irq(2, 16#01);
interrupt_spec(power_on) -> irq(3, 16#80);
interrupt_spec(power_off) -> irq(3, 16#40);
interrupt_spec(vbus_valid) -> irq(3, 16#20);
interrupt_spec(vbus_invalid) -> irq(3, 16#10);
interrupt_spec(vbus_session_valid) -> irq(3, 16#08);
interrupt_spec(vbus_session_end) -> irq(3, 16#04);
interrupt_spec(low_battery_warning) -> irq(3, 16#01);
interrupt_spec(timer_timeout) -> irq(4, 16#80);
interrupt_spec(gpio2_edge) -> irq(4, 16#04);
interrupt_spec(gpio1_edge) -> irq(4, 16#02);
interrupt_spec(gpio0_edge) -> irq(4, 16#01);
interrupt_spec(_Event) -> error.

irq(Index, Mask) -> {ok, Index, Mask}.
bool_bits(true, Mask) -> Mask;
bool_bits(false, _Mask) -> 0.
bit(Value, Mask) -> (Value band Mask) =/= 0.
adc_channels() ->
    [
        battery_voltage,
        battery_current,
        acin_voltage,
        acin_current,
        vbus_voltage,
        vbus_current,
        system_voltage,
        ts,
        temperature
    ].
result(Reply, State) -> {Reply, State}.
