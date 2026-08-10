%% SPDX-License-Identifier: MIT
%% @private
%% @doc Shared validation and safe ordering for multi-rail transactions.
-module(apowers_rail).

-export([plan/2, protected_violation/2]).

plan(Config, RailCapabilities) when is_map(Config) ->
    case validate_rails(maps:to_list(Config), RailCapabilities) of
        ok ->
            Entries = maps:to_list(Config),
            Disables = [{enabled, Rail, false} || {Rail, #{enabled := false}} <- Entries],
            Modes = [{mode, Rail, Mode} || {Rail, #{mode := Mode}} <- Entries],
            Voltages = [
                {voltage_mv, Rail, Millivolts}
             || {Rail, #{voltage_mv := Millivolts}} <- Entries
            ],
            Enables = [{enabled, Rail, true} || {Rail, #{enabled := true}} <- Entries],
            {ok, Disables ++ Modes ++ Voltages ++ Enables};
        Error ->
            Error
    end;
plan(Config, _RailCapabilities) ->
    {error, {invalid_rail_configuration, Config}}.

protected_violation(Config, Protected) when is_map(Config), is_list(Protected) ->
    protected_violation_list(maps:to_list(Config), Protected);
protected_violation(Config, Protected) ->
    {error, {invalid_rail_protection_check, Config, Protected}}.

protected_violation_list([], _Protected) ->
    ok;
protected_violation_list([{Rail, RailConfig} | Rest], Protected) when is_map(RailConfig) ->
    case lists:member(Rail, Protected) andalso maps:get(enabled, RailConfig, undefined) =:= false of
        true -> {error, {protected_rail, Rail}};
        false -> protected_violation_list(Rest, Protected)
    end;
protected_violation_list([{Rail, RailConfig} | _Rest], _Protected) ->
    {error, {invalid_rail_configuration, Rail, RailConfig}}.

validate_rails([], _Capabilities) ->
    ok;
validate_rails([{Rail, Config} | Rest], Capabilities) ->
    case maps:find(Rail, Capabilities) of
        error ->
            {error, {unsupported_rail, Rail}};
        {ok, Capability} ->
            case validate_rail_config(Rail, Config, Capability) of
                ok -> validate_rails(Rest, Capabilities);
                Error -> Error
            end
    end.

validate_rail_config(Rail, Config, Capability) when is_map(Config) ->
    Allowed =
        case maps:is_key(modes, Capability) of
            true -> [enabled, voltage_mv, mode];
            false -> [enabled, voltage_mv]
        end,
    Unknown = [Key || Key <- maps:keys(Config), not lists:member(Key, Allowed)],
    case Unknown of
        [_ | _] ->
            {error, {unknown_rail_options, Rail, Unknown}};
        [] ->
            first_error([
                validate_enabled(Rail, maps:find(enabled, Config)),
                validate_mode(Rail, maps:find(mode, Config), Capability),
                validate_voltage(Rail, maps:find(voltage_mv, Config), Capability),
                validate_voltage_mode(
                    Rail,
                    maps:find(mode, Config),
                    maps:find(voltage_mv, Config),
                    Capability
                )
            ])
    end;
validate_rail_config(Rail, Config, _Capability) ->
    {error, {invalid_rail_configuration, Rail, Config}}.

validate_enabled(_Rail, error) -> ok;
validate_enabled(_Rail, {ok, Enabled}) when is_boolean(Enabled) -> ok;
validate_enabled(Rail, {ok, Enabled}) -> {error, {invalid_rail_enabled, Rail, Enabled}}.

validate_mode(_Rail, error, _Capability) ->
    ok;
validate_mode(Rail, {ok, Mode}, #{modes := Modes}) ->
    case lists:member(Mode, Modes) of
        true -> ok;
        false -> {error, {invalid_rail_mode, Rail, Mode, Modes}}
    end;
validate_mode(Rail, {ok, _Mode}, _Capability) ->
    {error, {unsupported, {rail_mode, Rail}}}.

validate_voltage(_Rail, error, _Capability) ->
    ok;
validate_voltage(Rail, {ok, Millivolts}, Capability) when is_integer(Millivolts) ->
    case maps:find(voltage_mv, Capability) of
        error ->
            {error, {unsupported, {rail_voltage, Rail}}};
        {ok, VoltageCapability} ->
            case supported_voltage(Millivolts, VoltageCapability) of
                true -> ok;
                false -> {error, {invalid_rail_voltage_mv, Rail, Millivolts, VoltageCapability}}
            end
    end;
validate_voltage(Rail, {ok, Millivolts}, _Capability) ->
    {error, {invalid_rail_voltage_mv, Rail, Millivolts}}.

validate_voltage_mode(_Rail, error, _Voltage, _Capability) ->
    ok;
validate_voltage_mode(_Rail, _Mode, error, _Capability) ->
    ok;
validate_voltage_mode(Rail, {ok, Mode}, {ok, _Millivolts}, #{voltage_modes := Modes}) ->
    case lists:member(Mode, Modes) of
        true -> ok;
        false -> {error, {rail_voltage_not_supported_in_mode, Rail, Mode}}
    end;
validate_voltage_mode(_Rail, _Mode, _Voltage, _Capability) ->
    ok.

supported_voltage(Value, #{values := Values, ranges := Ranges}) ->
    lists:member(Value, Values) orelse supported_range(Value, Ranges);
supported_voltage(Value, #{values := Values}) ->
    lists:member(Value, Values);
supported_voltage(Value, #{ranges := Ranges}) ->
    supported_range(Value, Ranges);
supported_voltage(_Value, _Capability) ->
    false.

supported_range(_Value, []) ->
    false;
supported_range(Value, [{Minimum, Maximum, Step} | Rest]) ->
    case Value >= Minimum andalso Value =< Maximum andalso (Value - Minimum) rem Step =:= 0 of
        true -> true;
        false -> supported_range(Value, Rest)
    end.

first_error([]) -> ok;
first_error([ok | Rest]) -> first_error(Rest);
first_error([Error | _Rest]) -> Error.
