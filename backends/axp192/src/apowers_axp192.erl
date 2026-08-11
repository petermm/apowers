%% SPDX-License-Identifier: MIT
%% @private
%% @doc AXP192 backend for the unified APowers API.
-module(apowers_axp192).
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

-define(GPIO0_CONTROL, 16#90).
-define(GPIO0_VOLTAGE, 16#91).
-define(SCRATCH_BUFFER_START, 16#06).
-define(SCRATCH_BUFFER_SIZE, 6).

model() -> axp192.
default_address() -> 16#34.
candidate_addresses() -> [default_address()].
chip_id() -> 16#03.

capabilities() ->
    #{
        model => axp192,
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
            current_limit_ma => [100, 500, unlimited],
            voltage_limit_mv => #{ranges => [{4000, 4700, 100}]}
        },
        power_key => power_key_capabilities(),
        charging_led => #{modes => charging_led_modes()},
        timer => timer_capabilities(),
        backup_charger => backup_charger_capabilities(),
        gpio => apowers_axp192_gpio:gpio_capabilities(),
        pwm => apowers_axp192_gpio:pwm_capabilities(),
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
            dcdc_voltage_ramp,
            dcdc_work_modes,
            gpio,
            gpio_adc,
            interrupts,
            output_protection,
            over_temperature_shutdown,
            power_key,
            scratch_buffer,
            pwm,
            shutdown,
            sleep,
            timer,
            vbus_limits
        ]
    }.

probe(Bus) -> apowers_axp19x_registers:probe(Bus).

init(Bus) ->
    case apowers_axp19x_registers:initial_coulomb_state(Bus) of
        {ok, CounterState} -> {ok, #{coulomb_state => CounterState}};
        Error -> Error
    end.

handle_request(probe, Bus, State) ->
    result(apowers_axp19x_registers:probe(Bus), State);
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
    result(apowers_axp19x_registers:vbus(Bus), State);
handle_request({configure_vbus, Config}, Bus, State) ->
    result(apowers_axp19x_registers:configure_vbus(Bus, Config), State);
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
handle_request({gpio, Pin}, Bus, State) ->
    result(apowers_axp192_gpio:gpio(Bus, Pin), State);
handle_request({configure_gpio, Pin, Config}, Bus, State) ->
    result(apowers_axp192_gpio:configure_gpio(Bus, Pin, Config), State);
handle_request({set_gpio_output, Pin, Output}, Bus, State) ->
    result(apowers_axp192_gpio:set_output(Bus, Pin, Output), State);
handle_request({gpio_adc, Pin}, Bus, State) ->
    result(apowers_axp192_gpio:adc(Bus, Pin), State);
handle_request({pwm, Pin}, Bus, State) ->
    result(apowers_axp192_gpio:pwm(Bus, Pin), State);
handle_request({configure_pwm, Pin, Config}, Bus, State) ->
    result(apowers_axp192_gpio:configure_pwm(Bus, Pin, Config), State);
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
    result(apowers_axp19x_registers:interrupt_mask(Bus), State);
handle_request(interrupt_status, Bus, State) ->
    result(apowers_axp19x_registers:interrupt_status(Bus), State);
handle_request({set_interrupts_enabled, Events, Enabled}, Bus, State) ->
    result(apowers_axp19x_registers:set_interrupts_enabled(Bus, Events, Enabled), State);
handle_request(clear_interrupts, Bus, State) ->
    result(apowers_axp19x_registers:clear_interrupts(Bus), State);
handle_request(shutdown, Bus, State) ->
    result(apowers_axp19x_registers:shutdown(Bus), State);
handle_request(sleep, Bus, State) ->
    result(apowers_axp19x_registers:sleep(Bus), State);
handle_request(Request, _Bus, State) ->
    {{error, {unsupported_request, Request}}, State}.

rails(Bus) ->
    case apowers_axp19x_registers:outputs(Bus) of
        {ok, Outputs} ->
            case apowers_bus:read_registers(Bus, ?GPIO0_CONTROL, 2) of
                {ok, <<Control:8, Voltage:8>>} ->
                    {ok, Outputs#{ldoio => ldoio_value(Control, Voltage)}};
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

ldoio_value(Control, Voltage) ->
    #{
        enabled => (Control band 16#07) =:= 16#02,
        voltage_mv => 1800 + ((Voltage bsr 4) band 16#0F) * 100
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

apply_rail_action(Bus, {enabled, ldoio, true}) ->
    apowers_bus:update_register(Bus, ?GPIO0_CONTROL, 16#07, 16#02);
apply_rail_action(Bus, {enabled, ldoio, false}) ->
    apowers_bus:update_register(Bus, ?GPIO0_CONTROL, 16#07, 0);
apply_rail_action(Bus, {enabled, Rail, Enabled}) ->
    apowers_axp19x_registers:set_output_enabled(Bus, Rail, Enabled);
apply_rail_action(Bus, {work_mode, Rail, Mode}) ->
    apowers_axp19x_registers:set_output_work_mode(Bus, Rail, Mode);
apply_rail_action(Bus, {voltage_ramp, dcdc2, Config}) ->
    apowers_axp19x_registers:set_dcdc2_voltage_ramp(Bus, Config);
apply_rail_action(Bus, {voltage_mv, ldoio, Millivolts}) ->
    Bits = ((Millivolts - 1800) div 100) bsl 4,
    apowers_bus:update_register(Bus, ?GPIO0_VOLTAGE, 16#F0, Bits);
apply_rail_action(Bus, {voltage_mv, Rail, Millivolts}) ->
    apowers_axp19x_registers:set_output_voltage(Bus, Rail, Millivolts).

rail_capabilities() ->
    #{
        dcdc1 => dcdc([{700, 3500, 25}]),
        dcdc2 => (dcdc([{700, 2275, 25}]))#{
            voltage_ramp => #{
                enabled => true, microvolts_per_microsecond => [800, 1600]
            }
        },
        dcdc3 => dcdc([{700, 3500, 25}]),
        ldo2 => rail([{1800, 3300, 100}]),
        ldo3 => rail([{1800, 3300, 100}]),
        ldoio => rail([{1800, 3300, 100}]),
        exten => #{configurable => true}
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

result(Reply, State) -> {Reply, State}.
