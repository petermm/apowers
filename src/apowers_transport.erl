%% SPDX-License-Identifier: MIT
%% @doc Transport behaviour shared by all APowers PMIC backends.
-module(apowers_transport).

-callback read(Handle :: term(), Address :: 0..127, Register :: 0..255, Count :: pos_integer()) ->
    {ok, binary() | [byte()] | byte()} | {error, term()}.
-callback write(Handle :: term(), Address :: 0..127, Data :: binary()) ->
    ok | {error, term()}.
