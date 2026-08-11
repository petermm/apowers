%% SPDX-License-Identifier: MIT
%% @doc Minimal BQ25896 setup using exact hardware-supported values.
-module(bq25896_charger).

-export([start/1, configure_safe_charge/1, telemetry/1, enter_ship_mode/1]).

start(I2C) ->
    apowers:start_link(#{
        i2c => I2C,
        model => bq25896,
        address => 16#6B
    }).

configure_safe_charge(Pmic) ->
    case apowers:configure_watchdog(Pmic, #{enabled => false}) of
        ok ->
            apowers:configure_charger(Pmic, #{
                enabled => true,
                current_ma => 960,
                target_mv => 4112,
                precharge_current_ma => 128,
                termination_current_ma => 64,
                termination_enabled => true,
                safety_timer_enabled => true,
                fast_charge_timeout_hours => 8
            });
        Error ->
            Error
    end.

telemetry(Pmic) ->
    case apowers:status(Pmic) of
        {ok, Status} ->
            case apowers:measurements(Pmic) of
                {ok, Measurements} -> {ok, #{status => Status, measurements => Measurements}};
                Error -> Error
            end;
        Error ->
            Error
    end.

%% This can remove power before the caller receives the reply.  Recovery is
%% board-specific and normally requires QON, VBUS, or a power-button action.
enter_ship_mode(Pmic) -> apowers:shutdown(Pmic).
