%% SPDX-License-Identifier: MIT
%% @doc LilyGO/TTGO T-Beam power policy for AXP192-based revisions.
%%
%% Board policy deliberately lives outside the chip backends.  It configures
%% peripheral rails in one validated transaction and protects the ESP32/core
%% supplies from accidental disable through the normal API.
-module(apowers_tbeam).

-export([configure/1]).

-spec configure(apowers:device()) -> ok | {error, term()}.
configure(Device) ->
    case apowers:model(Device) of
        {ok, axp192} ->
            case apowers:set_protected_rails(Device, [dcdc1, dcdc3]) of
                ok ->
                    apowers:configure_rails(Device, #{
                        dcdc1 => #{enabled => true, voltage_mv => 3300},
                        dcdc2 => #{enabled => false},
                        ldo2 => #{enabled => true, voltage_mv => 3300},
                        ldo3 => #{enabled => true, voltage_mv => 3300}
                    });
                Error ->
                    Error
            end;
        {ok, Model} ->
            {error, {unsupported_board_profile, tbeam, Model}};
        Error ->
            Error
    end.
