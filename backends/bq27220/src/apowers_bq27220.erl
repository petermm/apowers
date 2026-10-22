%% SPDX-License-Identifier: MIT
%% @private
%% @doc Texas Instruments BQ27220 single-cell CEDV fuel-gauge backend.
%%
%% Standard commands are little-endian words. Startup reads the active MAC
%% response and does not write a subcommand, configuration, unseal keys, or
%% data memory. Explicit attachment trusts the caller's model selection when
%% DEVICE_NUMBER is not the active response; discovery requires that response.
%% ChargingVoltage() and ChargingCurrent() are recommendations for a separate
%% charger; this backend never applies them.
-module(apowers_bq27220).
-behaviour(apowers_backend).

-export([
    model/0,
    default_address/0,
    candidate_addresses/0,
    capabilities/0,
    probe/1,
    attach/1,
    init/1,
    handle_request/3
]).

-define(TEMPERATURE, 16#06).
-define(VOLTAGE, 16#08).
-define(BATTERY_STATUS, 16#0A).
-define(CURRENT, 16#0C).
-define(REMAINING_CAPACITY, 16#10).
-define(FULL_CHARGE_CAPACITY, 16#12).
-define(AVERAGE_CURRENT, 16#14).
-define(TIME_TO_EMPTY, 16#16).
-define(TIME_TO_FULL, 16#18).
-define(STANDBY_CURRENT, 16#1A).
-define(MAX_LOAD_CURRENT, 16#1E).
-define(CYCLE_COUNT, 16#2A).
-define(STATE_OF_CHARGE, 16#2C).
-define(STATE_OF_HEALTH, 16#2E).
-define(CHARGING_VOLTAGE, 16#30).
-define(CHARGING_CURRENT, 16#32).
-define(OPERATION_STATUS, 16#3A).
-define(DESIGN_CAPACITY, 16#3C).
-define(MANUFACTURER_ACCESS_CONTROL, 16#3E).
-define(EXPECTED_DEVICE_TYPE, 16#0220).
-define(TIME_UNAVAILABLE, 16#FFFF).
-define(CHARGE_INHIBIT, 16#0100).

model() -> bq27220.
default_address() -> 16#55.
candidate_addresses() -> [default_address()].

capabilities() ->
    #{
        model => bq27220,
        device_family => fuel_gauge,
        rails => #{},
        measurements => measurement_channels(),
        features => []
    }.

measurement_channels() ->
    [battery_voltage, battery_current, battery_percent, temperature].

%% DEVICE_NUMBER is readable from MACData while that response remains latched.
%% Writing the subcommand during discovery would mutate another device when
%% auto-probe tries every candidate address, so identity stays read-only.
probe(Bus) ->
    case attach(Bus) of
        {ok, #{identity := verified} = Identity} ->
            {ok, Identity};
        {ok, #{active_subcommand := Subcommand, response_word := Response}} ->
            {error, {unexpected_device_identity, Subcommand, Response}};
        Error ->
            Error
    end.

%% A readable response confirms communication, not identity. Only an explicit
%% model selection may attach when a DEVICE_NUMBER response is not latched.
attach(Bus) ->
    case read_registers(Bus, ?MANUFACTURER_ACCESS_CONTROL, 4) of
        {ok, <<16#0001:16/little, ?EXPECTED_DEVICE_TYPE:16/little>>} ->
            {ok, #{
                chip => bq27220,
                identity => verified,
                device_type => ?EXPECTED_DEVICE_TYPE,
                address => apowers_bus:address(Bus)
            }};
        {ok, <<Subcommand:16/little, Response:16/little>>} ->
            {ok, #{
                chip => bq27220,
                identity => unverified,
                active_subcommand => Subcommand,
                response_word => Response,
                address => apowers_bus:address(Bus)
            }};
        Error ->
            Error
    end.

init(_Bus) -> {ok, #{}}.

handle_request(probe, Bus, State) ->
    result(attach(Bus), State);
handle_request(status, Bus, State) ->
    result(status(Bus), State);
handle_request(rails, _Bus, State) ->
    {{ok, #{}}, State};
handle_request({rail, Rail}, _Bus, State) ->
    {{error, {unsupported_rail, Rail}}, State};
handle_request({configure_rails, _Config}, _Bus, State) ->
    unsupported(rails, State);
handle_request(measurements, Bus, State) ->
    result(measurements(Bus), State);
handle_request({measurement, Channel}, Bus, State) ->
    result(measurement(Bus, Channel), State);
handle_request(Request, _Bus, State) ->
    unsupported(feature(Request), State).

status(Bus) ->
    case read_word(Bus, ?BATTERY_STATUS) of
        {ok, Flags} ->
            Present = bit(Flags, 16#0008),
            {ok, #{
                battery => boolean_presence(Present),
                battery_current_direction => current_direction(Present, Flags),
                charger => gauge_charge_indication(Present, Flags),
                full_charge => bit(Flags, 16#0200),
                full_discharge => bit(Flags, 16#8000),
                charge_inhibit => bit(Flags, ?CHARGE_INHIBIT),
                sleep => bit(Flags, 16#1000),
                raw => Flags
            }};
        Error ->
            Error
    end.

%% DSG is low-byte bit 0. SLEEP is high-byte bit 4 and must not be confused
%% with FD, which is high-byte bit 7.
current_direction(false, _Flags) ->
    unknown;
current_direction(true, Flags) ->
    case bit(Flags, 16#0001) of
        true -> discharging;
        false -> not_discharging
    end.

gauge_charge_indication(false, _Flags) ->
    no_battery;
gauge_charge_indication(true, Flags) ->
    case {bit(Flags, 16#0200), bit(Flags, ?CHARGE_INHIBIT), bit(Flags, 16#0001)} of
        {true, _, _} -> full;
        {_, true, _} -> inhibited;
        {_, _, true} -> discharging;
        {_, _, false} -> not_discharging
    end.

boolean_presence(true) -> present;
boolean_presence(false) -> absent.

measurements(Bus) ->
    case read_commands(Bus, measurement_commands()) of
        {ok, Values} -> {ok, decode_measurements(Values)};
        Error -> Error
    end.

measurement_commands() ->
    [
        {temperature, ?TEMPERATURE},
        {voltage, ?VOLTAGE},
        {status, ?BATTERY_STATUS},
        {current, ?CURRENT},
        {remaining_capacity, ?REMAINING_CAPACITY},
        {full_charge_capacity, ?FULL_CHARGE_CAPACITY},
        {average_current, ?AVERAGE_CURRENT},
        {time_to_empty, ?TIME_TO_EMPTY},
        {time_to_full, ?TIME_TO_FULL},
        {standby_current, ?STANDBY_CURRENT},
        {max_load_current, ?MAX_LOAD_CURRENT},
        {cycle_count, ?CYCLE_COUNT},
        {state_of_charge, ?STATE_OF_CHARGE},
        {state_of_health, ?STATE_OF_HEALTH},
        {charging_voltage, ?CHARGING_VOLTAGE},
        {charging_current, ?CHARGING_CURRENT},
        {operation_status, ?OPERATION_STATUS},
        {design_capacity, ?DESIGN_CAPACITY}
    ].

decode_measurements(Values) ->
    Status = maps:get(status, Values),
    Present = bit(Status, 16#0008),
    Current = signed16(maps:get(current, Values)),
    Average = signed16(maps:get(average_current, Values)),
    Percent = maps:get(state_of_charge, Values),
    #{
        battery => #{
            voltage_mv => maps:get(voltage, Values),
            voltage_raw => maps:get(voltage, Values),
            percent => normalize_percent(Percent),
            percent_raw => Percent,
            state_of_health_percent => normalize_percent(maps:get(state_of_health, Values)),
            state_of_health_raw => maps:get(state_of_health, Values),
            remaining_capacity_mah => maps:get(remaining_capacity, Values),
            full_charge_capacity_mah => maps:get(full_charge_capacity, Values),
            design_capacity_mah => maps:get(design_capacity, Values),
            cycle_count => maps:get(cycle_count, Values),
            current_raw => Current,
            %% TI and APowers both use positive charge current.
            net_current_ua => Current * 1000,
            average_current_raw => Average,
            average_net_current_ua => Average * 1000,
            standby_current_raw => signed16(maps:get(standby_current, Values)),
            max_load_current_raw => signed16(maps:get(max_load_current, Values)),
            time_to_empty_minutes => optional_time(maps:get(time_to_empty, Values)),
            time_to_full_minutes => optional_time(maps:get(time_to_full, Values)),
            recommended_charge_voltage_mv => charge_recommendation(
                maps:get(charging_voltage, Values)
            ),
            recommended_charge_current_ma => charge_recommendation(
                maps:get(charging_current, Values)
            ),
            battery_present => Present,
            battery_current_direction => current_direction(Present, Status),
            full_charge => bit(Status, 16#0200),
            full_discharge => bit(Status, 16#8000),
            charge_inhibit => bit(Status, ?CHARGE_INHIBIT),
            status_raw => Status,
            operation_status_raw => maps:get(operation_status, Values),
            security => security(maps:get(operation_status, Values))
        },
        temperature => #{
            raw => maps:get(temperature, Values),
            millicelsius => temperature_millicelsius(maps:get(temperature, Values))
        }
    }.

measurement(Bus, Channel) ->
    case measurements(Bus) of
        {ok, Values} -> measurement_value(Channel, Values);
        Error -> Error
    end.

measurement_value(battery_voltage, #{battery := Battery}) ->
    {ok, select([voltage_raw, voltage_mv], Battery)};
measurement_value(battery_current, #{battery := Battery}) ->
    {ok,
        select(
            [
                current_raw,
                net_current_ua,
                average_current_raw,
                average_net_current_ua,
                battery_current_direction
            ],
            Battery
        )};
measurement_value(battery_percent, #{battery := Battery}) ->
    {ok, select([percent, percent_raw, state_of_health_percent, state_of_health_raw], Battery)};
measurement_value(temperature, #{temperature := Temperature}) ->
    {ok, Temperature};
measurement_value(Channel, _Values) ->
    {error, {invalid_measurement, Channel}}.

read_commands(_Bus, []) ->
    {ok, #{}};
read_commands(Bus, [{Key, Register} | Rest]) ->
    case read_word(Bus, Register) of
        {ok, Value} ->
            case read_commands(Bus, Rest) of
                {ok, Values} -> {ok, maps:put(Key, Value, Values)};
                Error -> Error
            end;
        Error ->
            Error
    end.

read_word(Bus, Register) ->
    case read_registers(Bus, Register, 2) of
        {ok, <<Value:16/little>>} -> {ok, Value};
        Error -> Error
    end.

read_registers(Bus, Register, Count) -> apowers_bus:read_registers(Bus, Register, Count).

signed16(Value) when Value >= 16#8000 -> Value - 16#10000;
signed16(Value) -> Value.

optional_time(?TIME_UNAVAILABLE) -> unavailable;
optional_time(Minutes) -> Minutes.

charge_recommendation(16#FFFF) -> maximum;
charge_recommendation(Value) -> Value.

normalize_percent(Value) when Value =< 100 -> Value;
normalize_percent(_Value) -> unknown.

temperature_millicelsius(Decikelvin) ->
    Decikelvin * 100 - 273150.

security(OperationStatus) ->
    case (OperationStatus band 16#0006) bsr 1 of
        3 -> sealed;
        2 -> unsealed;
        1 -> full_access;
        0 -> unknown
    end.

bit(Value, Mask) -> (Value band Mask) =/= 0.

select(Keys, Map) -> maps:from_list([{Key, maps:get(Key, Map)} || Key <- Keys]).

feature({configure_charger, _}) -> charger;
feature({configure_vbus, _}) -> vbus;
feature({configure_adc, _}) -> adc;
feature(power_config) -> power;
feature({configure_power, _}) -> power;
feature(power_key_policy) -> power_key;
feature({configure_power_key, _}) -> power_key;
feature(charging_led) -> charging_led;
feature({configure_charging_led, _}) -> charging_led;
feature(timer) -> timer;
feature({configure_timer, _}) -> timer;
feature(clear_timer_flag) -> timer;
feature(backup_charger) -> backup_charger;
feature({configure_backup_charger, _}) -> backup_charger;
feature(batfet) -> batfet;
feature({configure_batfet, _}) -> batfet;
feature(watchdog) -> watchdog;
feature({configure_watchdog, _}) -> watchdog;
feature(feed_watchdog) -> watchdog;
feature(faults) -> faults;
feature(otg) -> otg;
feature({configure_otg, _}) -> otg;
feature(input_current_optimizer) -> input_current_optimizer;
feature({configure_input_current_optimizer, _}) -> input_current_optimizer;
feature(run_input_current_optimizer) -> input_current_optimizer;
feature(force_input_detection) -> force_input_detection;
feature(pumpx) -> pumpx;
feature({configure_pumpx, _}) -> pumpx;
feature({run_pumpx, _}) -> pumpx;
feature(battery_thresholds) -> battery_thresholds;
feature({configure_battery_thresholds, _}) -> battery_thresholds;
feature(dcdc_policy) -> dcdc_policy;
feature({configure_dcdc_policy, _}) -> dcdc_policy;
feature({gpio, _}) -> gpio;
feature({configure_gpio, _, _}) -> gpio;
feature({set_gpio_output, _, _}) -> gpio;
feature({gpio_adc, _}) -> gpio;
feature({pwm, _}) -> pwm;
feature({configure_pwm, _, _}) -> pwm;
feature(scratch_buffer) -> scratch_buffer;
feature({read_scratch_buffer, _, _}) -> scratch_buffer;
feature({write_scratch_buffer, _, _}) -> scratch_buffer;
feature(coulomb_counter) -> coulomb_counter;
feature({set_coulomb_counter_state, _}) -> coulomb_counter;
feature(clear_coulomb_counter) -> coulomb_counter;
feature(interrupt_mask) -> interrupts;
feature(interrupt_status) -> interrupts;
feature({enable_interrupts, _}) -> interrupts;
feature({disable_interrupts, _}) -> interrupts;
feature(clear_interrupts) -> interrupts;
feature(reset) -> reset;
feature(wakeup) -> wakeup;
feature(disable_sleep) -> disable_sleep;
feature(sleep) -> sleep;
feature(shutdown) -> shutdown;
feature(Request) -> Request.

unsupported(Feature, State) -> {{error, {unsupported, Feature}}, State}.
result(Reply, State) -> {Reply, State}.
