%% SPDX-License-Identifier: MIT
%% @doc Optional voltage-based battery state-of-charge policies.
%%
%% Use this only when a PMIC does not provide a fuel-gauge percentage.  Voltage
%% estimates are chemistry- and load-dependent and are not a substitute for a
%% characterized fuel gauge.
-module(apowers_battery).

-export([estimate_percent/1, estimate_percent/2]).

-type profile() :: lithium_ion_4v2.
-export_type([profile/0]).

-spec estimate_percent(integer()) -> {ok, 0..100} | {error, term()}.
estimate_percent(Millivolts) -> estimate_percent(Millivolts, lithium_ion_4v2).

-spec estimate_percent(integer(), profile()) -> {ok, 0..100} | {error, term()}.
estimate_percent(Millivolts, lithium_ion_4v2) when is_integer(Millivolts), Millivolts < 3000 ->
    {ok, 0};
estimate_percent(Millivolts, lithium_ion_4v2) when is_integer(Millivolts), Millivolts >= 4150 ->
    {ok, 100};
estimate_percent(Millivolts, lithium_ion_4v2) when is_integer(Millivolts) ->
    {ok,
        interpolate(
            Millivolts, [3000, 3650, 3700, 3740, 3760, 3795, 3840, 3910, 3980, 4070, 4150], 0
        )};
estimate_percent(Millivolts, Profile) ->
    {error, {invalid_battery_estimate, Millivolts, Profile}}.

interpolate(Voltage, [Low, High | _Rest], Percentage) when Voltage < High ->
    Percentage + ((Voltage - Low) * 10 div (High - Low));
interpolate(Voltage, [_Low | Rest], Percentage) ->
    interpolate(Voltage, Rest, Percentage + 10).
