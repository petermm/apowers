%% SPDX-License-Identifier: MIT
%% @private
%% @doc Consistent error reporting for ordered configuration operations.
-module(apowers_config).

-export([execute/2]).

-spec execute(atom(), [{term(), fun(() -> ok | {error, term()})}]) ->
    ok | {error, {configuration_incomplete, atom(), map()}}.
execute(Area, Actions) ->
    execute(Area, Actions, []).

execute(_Area, [], _Completed) ->
    ok;
execute(Area, [{Action, Operation} | Rest], Completed) ->
    case Operation() of
        ok ->
            execute(Area, Rest, [Action | Completed]);
        {error, Reason} ->
            incomplete(Area, Action, Reason, Completed);
        Other ->
            incomplete(Area, Action, {invalid_action_result, Other}, Completed)
    end.

incomplete(Area, Action, Reason, Completed) ->
    {error,
        {configuration_incomplete, Area, #{
            completed => lists:reverse(Completed),
            failed => Action,
            reason => Reason
        }}}.
