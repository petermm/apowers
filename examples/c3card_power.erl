%% SPDX-License-Identifier: MIT
%% @doc Read C3Card battery telemetry using the same API as a PMIC.
%%
%% Board wiring and native resource ownership belong to this example. run/0
%% assumes 0.15C net battery current and uses the shared illustrative SoC curves.
-module(c3card_power).

-export([start/0, start/1, run/0, run/1, run/2, options/2]).

%% @doc AtomVM flash entrypoint: print live telemetry every two seconds.
start() -> start(0.15).

-spec start(apowers_battery:c_rate()) -> no_return().
start(CRate) ->
    io:format("C3Card live battery monitor, assumed net rate ~.2fC (illustrative SoC curves).~n", [
        CRate * 1.0
    ]),
    with_power(fun(Power) -> telemetry_loop(Power, CRate) end).

run() ->
    run(0.15).

%% @doc Sample voltage, charging flag, and approximate SoC at an assumed C-rate.
%%
%% 300 mA net current / 2000 mAh capacity = 0.15C. Supply the expected net
%% current magnitude for the observed state, not the charger's configured limit.
%% This one-shot example assumes the same magnitude when not charging; a real
%% application should select its expected load rate when the flag is deasserted.
-spec run(apowers_battery:c_rate()) -> {ok, map()} | {error, term()}.
run(CRate) ->
    io:format("Using illustrative SoC curves at ~.2fC, not a calibrated battery profile.~n", [
        CRate * 1.0
    ]),
    run(CRate, illustrative_lithium_ion_4v2).

%% @doc Override the default with measured curves at known C-rates.
-spec run(apowers_battery:c_rate(), apowers_battery:rate_profile()) ->
    {ok, map()} | {error, term()}.
run(CRate, Profile) ->
    with_power(fun(Power) -> sample(Power, CRate, Profile) end).

telemetry_loop(Power, CRate) ->
    case sample(Power, CRate, illustrative_lithium_ion_4v2) of
        {ok, _} -> ok;
        Error -> io:format("C3Card sample failed: ~p~n", [Error])
    end,
    timer:sleep(2000),
    telemetry_loop(Power, CRate).

sample(Power, CRate, Profile) ->
    case apowers:status(Power) of
        {ok, Status} ->
            case apowers:measurement(Power, battery_voltage) of
                {ok, Battery} ->
                    Soc = apowers_battery:estimate_percent_at_rate(
                        maps:get(voltage_mv, Battery), CRate, maps:get(charger, Status), Profile
                    ),
                    io:format(
                        "C3Card status: ~p~nBattery: ~p~nSoC estimate (assumes connected battery): ~p at ~.2fC~n",
                        [
                            Status, Battery, Soc, CRate * 1.0
                        ]
                    ),
                    {ok, #{
                        status => Status, battery => Battery, c_rate => CRate, soc_estimate => Soc
                    }};
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

with_power(Action) ->
    {ok, AdcUnit} = esp_adc:init(),
    try
        {ok, AdcChannel} = esp_adc:acquire(0, AdcUnit, bit_max, db_12),
        try
            ok = gpio:set_pin_mode(1, input),
            ok = gpio:set_pin_pull(1, up),
            {ok, Power} = apowers:start_link(options(AdcUnit, AdcChannel)),
            try
                Action(Power)
            after
                apowers:stop(Power)
            end
        after
            esp_adc:release_channel(AdcChannel)
        end
    after
        esp_adc:deinit(AdcUnit)
    end.

%% The divider follows esl/c3card's battery helper. The charge flag defaults to
%% active-low; verify polarity on the board revision and override if necessary.
-spec options(term(), term()) -> apowers:options().
options(AdcUnit, AdcChannel) ->
    #{
        model => analog,
        voltage_divider => {72000, 102000},
        charging_active_level => low,
        read_voltage => fun() ->
            case esp_adc:sample(AdcChannel, AdcUnit, [raw, voltage, {samples, 64}]) of
                {ok, {_Raw, Millivolts}} -> {ok, Millivolts};
                Other -> Other
            end
        end,
        read_charging => fun() ->
            case gpio:digital_read(1) of
                {error, _} = Error -> Error;
                Level -> {ok, Level}
            end
        end
    }.
