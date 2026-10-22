%% SPDX-License-Identifier: MIT
%% @doc Read a BQ27220 fuel gauge, including beside a separate BQ25896 charger.
%%
%% The gauge and charger are different I2C devices. Starting the gauge does not
%% configure the charger, and the gauge's recommended charge voltage and current
%% are not written to the BQ25896.
-module(bq27220_gauge).

-export([start/1, start_with_bq25896/1, telemetry/1, paired_telemetry/2]).

start(I2C) ->
    apowers:start_link(#{
        i2c => I2C,
        model => bq27220,
        address => 16#55
    }).

%% @doc Open both devices on one bus. Each process owns one address.
start_with_bq25896(I2C) ->
    case start(I2C) of
        {ok, Gauge} ->
            case bq25896_charger:start(I2C) of
                {ok, Charger} ->
                    {ok, Gauge, Charger};
                Error ->
                    ok = apowers:stop(Gauge),
                    Error
            end;
        Error ->
            Error
    end.

telemetry(Gauge) ->
    case apowers:status(Gauge) of
        {ok, Status} ->
            case apowers:measurements(Gauge) of
                {ok, Measurements} -> {ok, #{status => Status, measurements => Measurements}};
                Error -> Error
            end;
        Error ->
            Error
    end.

%% @doc Read gauge SoC and charger state without merging their current readings.
%%
%% BQ27220 reports signed pack current. BQ25896 reports charging current only,
%% and that ADC can retain a stale value after charging stops.
paired_telemetry(Gauge, Charger) ->
    case telemetry(Gauge) of
        {ok, GaugeTelemetry} ->
            case bq25896_charger:telemetry(Charger) of
                {ok, ChargerTelemetry} ->
                    {ok, #{gauge => GaugeTelemetry, charger => ChargerTelemetry}};
                Error ->
                    Error
            end;
        Error ->
            Error
    end.
