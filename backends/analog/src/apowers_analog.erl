%% SPDX-License-Identifier: MIT
%% @private
%% @doc Read-only battery monitoring through ADC and optional charger-status readers.
%%
%% Readers run in the owning apowers process. The application owns and configures
%% their ADC/GPIO resources, just as it owns the I2C handle for PMIC backends.
-module(apowers_analog).
-behaviour(apowers_backend).

-export([new/1, model/0, capabilities/0, probe/1, init/1, handle_request/3]).

model() -> analog.

capabilities() ->
    #{
        model => analog,
        rails => #{},
        measurements => [battery_voltage],
        interrupts => [],
        features => []
    }.

new(Options) when is_map(Options) ->
    Allowed = [
        model, read_voltage, read_charging, voltage_divider, charging_active_level, protected_rails
    ],
    Unknown = [Key || Key <- maps:keys(Options), not lists:member(Key, Allowed)],
    Voltage = maps:get(read_voltage, Options, undefined),
    Charging = maps:get(read_charging, Options, undefined),
    Divider = maps:get(voltage_divider, Options, {0, 1}),
    Active = maps:get(charging_active_level, Options, low),
    case Unknown of
        [] -> validate_readers(Voltage, Charging, Divider, Active);
        _ -> {error, {unknown_options, Unknown}}
    end.

validate_readers(Voltage, _Charging, _Divider, _Active) when not is_function(Voltage, 0) ->
    {error, {invalid_analog_reader, read_voltage}};
validate_readers(_Voltage, Charging, _Divider, _Active) when
    Charging =/= undefined, not is_function(Charging, 0)
->
    {error, {invalid_analog_reader, read_charging}};
validate_readers(Voltage, Charging, {Top, Bottom}, Active) when
    is_integer(Top),
    Top >= 0,
    is_integer(Bottom),
    Bottom > 0,
    (Active =:= low orelse Active =:= high)
->
    {ok, #{
        read_voltage => Voltage,
        read_charging => Charging,
        voltage_divider => {Top, Bottom},
        charging_active_level => Active
    }};
validate_readers(_Voltage, _Charging, _Divider, Active) when Active =/= low, Active =/= high ->
    {error, {invalid_charging_active_level, Active}};
validate_readers(_Voltage, _Charging, Divider, _Active) ->
    {error, {invalid_voltage_divider, Divider}}.

probe(_Context) -> {ok, #{chip => analog, detection => configured}}.
init(_Context) -> {ok, #{}}.

handle_request(probe, Context, State) ->
    {probe(Context), State};
handle_request(status, Context, State) ->
    {status(Context), State};
handle_request(measurements, Context, State) ->
    Reply =
        case voltage(Context) of
            {ok, Battery} -> {ok, #{battery => Battery}};
            Error -> Error
        end,
    {Reply, State};
handle_request({measurement, battery_voltage}, Context, State) ->
    {voltage(Context), State};
handle_request(rails, _Context, State) ->
    {{ok, #{}}, State};
handle_request({rail, Rail}, _Context, State) ->
    {{error, {unsupported_rail, Rail}}, State};
handle_request(Request, _Context, State) ->
    {{error, {unsupported, feature(Request)}}, State}.

voltage(#{read_voltage := Reader, voltage_divider := {Top, Bottom}}) ->
    case read(battery_voltage, Reader) of
        {ok, Millivolts} when is_integer(Millivolts), Millivolts >= 0 ->
            {ok, #{
                voltage_mv => (Millivolts * (Top + Bottom) + Bottom div 2) div Bottom,
                adc_voltage_mv => Millivolts
            }};
        {error, _} = Error ->
            Error;
        Other ->
            invalid_reading(battery_voltage, Other)
    end.

status(#{read_charging := undefined}) ->
    {ok, #{charger => unknown, battery_current_direction => unknown}};
status(#{read_charging := Reader, charging_active_level := Active}) ->
    case read(charging, Reader) of
        {ok, Level} when Level =:= low; Level =:= high; Level =:= 0; Level =:= 1 ->
            Charging = normalize_level(Level) =:= Active,
            {ok, #{
                charger =>
                    case Charging of
                        true -> charging;
                        false -> not_charging
                    end,
                %% A charger-status output does not establish battery presence
                %% or net battery current (for example with a battery switch off).
                battery_current_direction => unknown,
                raw => #{charging_pin_level => Level}
            }};
        {error, _} = Error ->
            Error;
        Other ->
            invalid_reading(charging, Other)
    end.

normalize_level(0) -> low;
normalize_level(1) -> high;
normalize_level(Level) -> Level.

read(Channel, Reader) ->
    try Reader() of
        {ok, _} = Result -> Result;
        {error, _} = Error -> Error;
        Other -> invalid_reading(Channel, Other)
    catch
        Class:Reason -> {error, {analog_read_failed, Channel, {Class, Reason}}}
    end.

invalid_reading(Channel, Result) -> {error, {invalid_analog_reading, Channel, Result}}.

feature({configure_rails, _}) -> rails;
feature({configure_charger, _}) -> charger;
feature({configure_vbus, _}) -> vbus;
feature({configure_adc, _}) -> adc;
feature(power_config) -> power;
feature({configure_power, _}) -> power;
feature(power_key_policy) -> power_key;
feature({configure_power_key, _}) -> power_key;
feature({configure_charging_led, _}) -> charging_led;
feature({configure_timer, _}) -> timer;
feature(clear_timer_flag) -> timer;
feature({configure_backup_charger, _}) -> backup_charger;
feature({read_scratch_buffer, _, _}) -> scratch_buffer;
feature({write_scratch_buffer, _, _}) -> scratch_buffer;
feature({set_coulomb_counter_state, _}) -> coulomb_counter;
feature(clear_coulomb_counter) -> coulomb_counter;
feature(interrupt_mask) -> interrupts;
feature(interrupt_status) -> interrupts;
feature({set_interrupts_enabled, _, _}) -> interrupts;
feature(clear_interrupts) -> interrupts;
feature(Request) -> Request.
