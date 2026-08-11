%% SPDX-License-Identifier: MIT
%% @private
%% @doc Behaviour implemented by each supported power-device model.
-module(apowers_backend).

-callback model() -> axp192 | axp202 | axp2101 | bq25896 | sy6970.
-callback default_address() -> 0..127.
-callback candidate_addresses() -> [0..127].
-callback capabilities() -> map().
-callback probe(Bus :: map()) -> {ok, map()} | {error, term()}.
-callback init(Bus :: map()) -> {ok, term()} | {error, term()}.
-callback handle_request(Request :: term(), Bus :: map(), State :: term()) ->
    {term(), term()}.
