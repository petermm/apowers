%% SPDX-License-Identifier: MIT
%% @private
%% @doc Injoinic IP5306_I2C charger and boost-controller backend.
%%
%% Requires the customized I2C variant. There is no documented chip identity
%% register, so this backend is explicitly selected and excluded from discovery.
%% Register definitions follow IIC_IP5306_REG_V1.4. All reads are single-byte;
%% writes preserve reserved bits. Startup never changes the power policy.
-module(apowers_ip5306).
-behaviour(apowers_backend).

-export([model/0, default_address/0, capabilities/0, probe/1, init/1, handle_request/3]).

-define(SYS_CTL0, 16#00).
-define(CHARGER_ENABLE, 16#10).
-define(BOOST_KEEP_ON, 16#02).
-define(CHARGE_STATUS, 16#70).
-define(FULL_STATUS, 16#71).
-define(LOAD_STATUS, 16#72).

model() -> ip5306.
default_address() -> 16#75.

capabilities() ->
    #{
        model => ip5306,
        device_family => charger_power_path,
        rails => #{},
        charger => #{enabled => boolean},
        power => #{boost_keep_on_enabled => boolean},
        measurements => [],
        interrupts => [],
        features => []
    }.

%% Communication alone cannot establish identity. Only explicit model selection
%% reaches this probe; do not add the backend to automatic discovery.
probe(Bus) ->
    case apowers_bus:read_register(Bus, ?SYS_CTL0) of
        {ok, Register} ->
            {ok, #{
                chip => ip5306,
                identity => unverified,
                address => apowers_bus:address(Bus),
                raw => Register
            }};
        Error ->
            Error
    end.

init(_Bus) -> {ok, #{}}.

handle_request(probe, Bus, State) ->
    {probe(Bus), State};
handle_request(status, Bus, State) ->
    {status(Bus), State};
handle_request(charger, Bus, State) ->
    {read_flag(Bus, enabled, ?CHARGER_ENABLE), State};
handle_request({configure_charger, Config}, Bus, State) ->
    {configure_charger(Bus, Config), State};
handle_request(power_config, Bus, State) ->
    {read_flag(Bus, boost_keep_on_enabled, ?BOOST_KEEP_ON), State};
handle_request({configure_power, Config}, Bus, State) ->
    {configure_power(Bus, Config), State};
handle_request(rails, _Bus, State) ->
    {{ok, #{}}, State};
handle_request({rail, Rail}, _Bus, State) ->
    {{error, {unsupported_rail, Rail}}, State};
handle_request(measurements, _Bus, State) ->
    {{ok, #{}}, State};
handle_request(Request, _Bus, State) ->
    {{error, {unsupported, feature(Request)}}, State}.

status(Bus) ->
    case read_status(Bus, [?CHARGE_STATUS, ?FULL_STATUS, ?LOAD_STATUS]) of
        {ok, [Charge, Full, Load]} ->
            {ok, #{
                charger => charge_state(bit(Charge, 16#08), bit(Full, 16#08)),
                full_charge => bit(Full, 16#08),
                output_load =>
                    case bit(Load, 16#04) of
                        true -> light;
                        false -> heavy
                    end,
                %% Status flags do not establish battery presence or net current.
                battery_current_direction => unknown,
                raw => #{charge => Charge, full => Full, load => Load}
            }};
        Error ->
            Error
    end.

read_status(_Bus, []) ->
    {ok, []};
read_status(Bus, [Register | Rest]) ->
    case apowers_bus:read_register(Bus, Register) of
        {ok, Value} ->
            case read_status(Bus, Rest) of
                {ok, Values} -> {ok, [Value | Values]};
                Error -> Error
            end;
        Error ->
            Error
    end.

%% The full flag has an unspecified reset value. Do not report full charge
%% from that flag alone when the charge indication is clear.
charge_state(false, _Full) -> not_charging;
charge_state(true, false) -> charging;
charge_state(true, true) -> full.

read_flag(Bus, Key, Mask) ->
    case apowers_bus:read_register(Bus, ?SYS_CTL0) of
        {ok, Register} -> {ok, #{Key => bit(Register, Mask), raw => Register}};
        Error -> Error
    end.

configure_charger(Bus, Config) when is_map(Config) ->
    case maps:keys(Config) -- [enabled] of
        [] -> configure_flag(Bus, Config, enabled, ?CHARGER_ENABLE);
        Unknown -> {error, {unknown_charger_options, Unknown}}
    end;
configure_charger(_Bus, Config) ->
    {error, {invalid_charger_config, Config}}.

configure_power(Bus, Config) when is_map(Config) ->
    case maps:keys(Config) -- [boost_keep_on_enabled] of
        [] -> configure_flag(Bus, Config, boost_keep_on_enabled, ?BOOST_KEEP_ON);
        Unknown -> {error, {unknown_power_options, Unknown}}
    end;
configure_power(_Bus, Config) ->
    {error, {invalid_power_config, Config}}.

configure_flag(Bus, Config, Key, Mask) ->
    case maps:find(Key, Config) of
        error -> ok;
        {ok, true} -> apowers_bus:update_register(Bus, ?SYS_CTL0, Mask, Mask);
        {ok, false} -> apowers_bus:update_register(Bus, ?SYS_CTL0, Mask, 0);
        {ok, Value} -> {error, {invalid_boolean, Key, Value}}
    end.

bit(Value, Mask) -> (Value band Mask) =/= 0.

feature({configure_rails, _}) -> rails;
feature({configure_vbus, _}) -> vbus;
feature({configure_adc, _}) -> adc;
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
