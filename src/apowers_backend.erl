%% SPDX-License-Identifier: MIT
%% @private
%% @doc Behaviour implemented by each supported power-device model.
-module(apowers_backend).

-callback model() -> apowers:model().
-callback default_address() -> 0..127.
-callback candidate_addresses() -> [0..127].
-callback capabilities() -> map().
-callback probe(Bus :: map()) -> {ok, map()} | {error, term()}.
-callback init(Bus :: map()) -> {ok, term()} | {error, term()}.
-callback handle_request(Request :: term(), Bus :: map(), State :: term()) ->
    {term(), term()}.

%% Analog monitors are configured explicitly and do not use I2C discovery.
-optional_callbacks([default_address/0, candidate_addresses/0]).
