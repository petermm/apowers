%% SPDX-License-Identifier: MIT
%% @doc Optional voltage-based battery state-of-charge policies.
%%
%% Use this only when a PMIC does not provide a fuel-gauge percentage.  Voltage
%% estimates are chemistry- and load-dependent and are not a substitute for a
%% characterized fuel gauge. The legacy /1 and /2 helpers do not check operating
%% state; use /3 for state-specific curves or estimate_percent_at_rate/3,4 for
%% C-rate curve families.
-module(apowers_battery).

-export([
    estimate_percent/1, estimate_percent/2, estimate_percent/3,
    estimate_percent_at_rate/3, estimate_percent_at_rate/4
]).

-type curve() :: [{non_neg_integer(), 0..100}].
-type profile() :: lithium_ion_4v2 | curve().
-type curve_state() :: charging | not_charging | discharging | resting.
-type state() :: curve_state() | unknown.
-type state_profile() :: lithium_ion_4v2 | #{curve_state() => curve()}.
-type c_rate() :: non_neg_integer() | float().
-type rate_profile() :: illustrative_lithium_ion_4v2 | #{curve_state() => [{c_rate(), curve()}]}.
-export_type([curve/0, profile/0, state/0, state_profile/0, c_rate/0, rate_profile/0]).

%% Illustrative normalized voltage shift, NOT a measured cell parameter.
%% For a 2 Ah cell the 1C reference shift corresponds to 100 milliohms.
-define(ILLUSTRATIVE_MV_PER_C, 200).

-spec estimate_percent(integer()) -> {ok, 0..100} | {error, term()}.
estimate_percent(Millivolts) -> estimate_percent(Millivolts, lithium_ion_4v2).

-spec estimate_percent(integer(), profile()) -> {ok, 0..100} | {error, term()}.
estimate_percent(Millivolts, lithium_ion_4v2) when is_integer(Millivolts), Millivolts < 3000 ->
    {ok, 0};
estimate_percent(Millivolts, lithium_ion_4v2) when is_integer(Millivolts), Millivolts >= 4150 ->
    {ok, 100};
estimate_percent(Millivolts, lithium_ion_4v2) when is_integer(Millivolts) ->
    {ok, interpolate(Millivolts, resting_curve())};
estimate_percent(Millivolts, Curve) when is_integer(Millivolts), Millivolts >= 0, is_list(Curve) ->
    case valid_curve(Curve) of
        true -> {ok, interpolate(Millivolts, Curve)};
        false -> {error, {invalid_battery_curve, Curve}}
    end;
estimate_percent(Millivolts, Profile) ->
    {error, {invalid_battery_estimate, Millivolts, Profile}}.

%% @doc Estimate from a curve for the observed operating state.
%%
%% The built-in profile is a rough resting-cell heuristic only. A charger flag
%% being deasserted does not prove that a cell is resting or discharging. Supply
%% measured charging/not_charging curves for a board with only a charge flag.
%% Missing curves return an error instead of falling back to another state.
%% Curves use increasing millivolt breakpoints and nondecreasing percentages;
%% interpolation and endpoint clamping stay within the supplied percentage range.
-spec estimate_percent(non_neg_integer(), state(), state_profile()) ->
    {ok, 0..100} | {error, term()}.
estimate_percent(Millivolts, State, Profile) when is_integer(Millivolts), Millivolts >= 0 ->
    case valid_state(State) of
        true ->
            case state_curves(Profile) of
                {ok, Curves} ->
                    case maps:find(State, Curves) of
                        {ok, Curve} -> estimate_percent(Millivolts, Curve);
                        error -> {error, {battery_curve_unavailable, State}}
                    end;
                Error ->
                    Error
            end;
        false ->
            {error, {invalid_battery_state, State}}
    end;
estimate_percent(Millivolts, State, Profile) ->
    {error, {invalid_battery_estimate, Millivolts, State, Profile}}.

%% @doc Approximate SoC from voltage, net-current magnitude in C, and charge state.
%%
%% true/false select charging/not_charging. State atoms are also accepted.
%% The default 4.2 V Li-ion curve family is illustrative, not characterized data:
%% 0C uses the existing resting heuristic, 1C shifts its voltage points by
%% +200 mV charging or -200 mV not charging/discharging. Charging caps at 99%
%% as a display policy because a voltage and flag cannot establish full charge.
%% Estimates interpolate between these reference curves for rates from 0 to 1C.
%%
%% The rate is assumed net battery current in the observed state. With a false
%% charge flag, the default model assumes load current of the supplied magnitude;
%% the flag alone does not establish that current. Actual charging can taper.
-spec estimate_percent_at_rate(non_neg_integer(), c_rate(), boolean() | state()) ->
    {ok, 0..100} | {error, term()}.
estimate_percent_at_rate(Millivolts, CRate, State) ->
    estimate_percent_at_rate(Millivolts, CRate, State, illustrative_lithium_ion_4v2).

%% @doc Use caller-supplied state-specific C-rate curve families.
%%
%% Each state maps to [{CRate, [{Millivolts, Percent}, ...]}, ...], ordered by
%% increasing rate. Interpolation occurs first in voltage within each bounding
%% curve, then in C-rate between their percentages, rounded to an integer.
%% No rate extrapolation or fallback to a different state is performed.
-spec estimate_percent_at_rate(non_neg_integer(), c_rate(), boolean() | state(), rate_profile()) ->
    {ok, 0..100} | {error, term()}.
estimate_percent_at_rate(Millivolts, CRate, State0, Profile) when
    is_integer(Millivolts), Millivolts >= 0
->
    State = charge_state(State0),
    case {valid_c_rate(CRate), valid_state(State)} of
        {false, _} ->
            {error, {invalid_c_rate, CRate}};
        {true, false} ->
            {error, {invalid_battery_state, State0}};
        {true, true} ->
            case rate_curves(Profile) of
                {ok, Curves} ->
                    case maps:find(State, Curves) of
                        {ok, Family} -> estimate_rate(Millivolts, CRate, State, Family);
                        error -> {error, {battery_curve_unavailable, State}}
                    end;
                Error ->
                    Error
            end
    end;
estimate_percent_at_rate(Millivolts, CRate, State, Profile) ->
    {error, {invalid_battery_rate_estimate, Millivolts, CRate, State, Profile}}.

charge_state(true) -> charging;
charge_state(false) -> not_charging;
charge_state(State) -> State.

valid_c_rate(Rate) -> is_number(Rate) andalso Rate >= 0.

rate_curves(illustrative_lithium_ion_4v2) ->
    Resting = resting_curve(),
    Charging = [{Voltage, erlang:min(Percent, 99)} || {Voltage, Percent} <- Resting],
    Loaded = [{Voltage - ?ILLUSTRATIVE_MV_PER_C, Percent} || {Voltage, Percent} <- Resting],
    {ok, #{
        charging => [
            {0, Charging},
            {1, [{Voltage + ?ILLUSTRATIVE_MV_PER_C, Percent} || {Voltage, Percent} <- Charging]}
        ],
        not_charging => [{0, Resting}, {1, Loaded}],
        discharging => [{0, Resting}, {1, Loaded}],
        resting => [{0, Resting}]
    }};
rate_curves(Curves) when is_map(Curves) ->
    Valid = lists:all(
        fun({State, Family}) ->
            State =/= unknown andalso valid_state(State) andalso valid_rate_family(Family)
        end,
        maps:to_list(Curves)
    ),
    case Valid of
        true -> {ok, Curves};
        false -> {error, {invalid_battery_rate_profile, Curves}}
    end;
rate_curves(Profile) ->
    {error, {invalid_battery_rate_profile, Profile}}.

valid_rate_family([{Rate, Curve} | Rest]) ->
    valid_c_rate(Rate) andalso valid_curve(Curve) andalso valid_rate_tail(Rest, Rate);
valid_rate_family(_) ->
    false.

valid_rate_tail([], _Previous) ->
    true;
valid_rate_tail([{Rate, Curve} | Rest], Previous) ->
    valid_c_rate(Rate) andalso Rate > Previous andalso valid_curve(Curve) andalso
        valid_rate_tail(Rest, Rate);
valid_rate_tail(_, _) ->
    false.

estimate_rate(Millivolts, CRate, State, [{MinRate, _} | _] = Family) ->
    {MaxRate, _} = lists:last(Family),
    case CRate >= MinRate andalso CRate =< MaxRate of
        true -> interpolate_rate(Millivolts, CRate, Family);
        false -> {error, {unsupported_c_rate, State, CRate, {MinRate, MaxRate}}}
    end.

interpolate_rate(Millivolts, CRate, [{Rate, Curve} | _]) when CRate == Rate ->
    estimate_percent(Millivolts, Curve);
interpolate_rate(Millivolts, CRate, [{LowRate, LowCurve}, {HighRate, HighCurve} | _]) when
    CRate < HighRate
->
    {ok, LowPercent} = estimate_percent(Millivolts, LowCurve),
    {ok, HighPercent} = estimate_percent(Millivolts, HighCurve),
    Weight = (CRate - LowRate) / (HighRate - LowRate),
    {ok, round(LowPercent + Weight * (HighPercent - LowPercent))};
interpolate_rate(Millivolts, CRate, [_ | Rest]) ->
    interpolate_rate(Millivolts, CRate, Rest).

state_curves(lithium_ion_4v2) ->
    {ok, #{resting => resting_curve()}};
state_curves(Curves) when is_map(Curves) ->
    Valid = lists:all(
        fun({State, Curve}) ->
            State =/= unknown andalso valid_state(State) andalso valid_curve(Curve)
        end,
        maps:to_list(Curves)
    ),
    case Valid of
        true -> {ok, Curves};
        false -> {error, {invalid_battery_profile, Curves}}
    end;
state_curves(Profile) ->
    {error, {invalid_battery_profile, Profile}}.

valid_state(charging) -> true;
valid_state(not_charging) -> true;
valid_state(discharging) -> true;
valid_state(resting) -> true;
valid_state(unknown) -> true;
valid_state(_) -> false.

valid_curve([{Voltage, Percent}, {NextVoltage, NextPercent} | Rest]) when
    is_integer(Voltage),
    Voltage >= 0,
    is_integer(Percent),
    Percent >= 0,
    Percent =< 100,
    is_integer(NextVoltage),
    NextVoltage > Voltage,
    is_integer(NextPercent),
    NextPercent >= Percent,
    NextPercent =< 100
->
    case Rest of
        [] -> true;
        _ -> valid_curve([{NextVoltage, NextPercent} | Rest])
    end;
valid_curve(_) ->
    false.

interpolate(Voltage, [{Low, Percent} | _]) when Voltage =< Low -> Percent;
interpolate(_Voltage, [{_LastVoltage, Percent}]) ->
    Percent;
interpolate(Voltage, [{Low, LowPercent}, {High, HighPercent} | _]) when Voltage < High ->
    LowPercent + ((Voltage - Low) * (HighPercent - LowPercent) div (High - Low));
interpolate(Voltage, [_ | Rest]) ->
    interpolate(Voltage, Rest).

resting_curve() ->
    [
        {3000, 0},
        {3650, 10},
        {3700, 20},
        {3740, 30},
        {3760, 40},
        {3795, 50},
        {3840, 60},
        {3910, 70},
        {3980, 80},
        {4070, 90},
        {4150, 100}
    ].
