%% SPDX-License-Identifier: MIT
%% @private
%% @doc Validated, retrying register access shared by APowers backends.
-module(apowers_bus).

-export([
    new/1,
    with_address/2,
    address/1,
    read_register/2,
    read_registers/3,
    write_register/3,
    update_register/4
]).

-define(DEFAULT_RETRIES, 2).
-define(DEFAULT_RETRY_DELAY_MS, 2).

new(Options) when is_map(Options) ->
    Allowed = [i2c, transport, handle, address, model, protected_rails, retries, retry_delay_ms],
    Unknown = [Key || Key <- maps:keys(Options), not lists:member(Key, Allowed)],
    Retries = maps:get(retries, Options, ?DEFAULT_RETRIES),
    Delay = maps:get(retry_delay_ms, Options, ?DEFAULT_RETRY_DELAY_MS),
    case {Unknown, valid_retry(Retries), valid_retry(Delay)} of
        {[_ | _], _, _} -> {error, {unknown_options, Unknown}};
        {[], false, _} -> {error, {invalid_retries, Retries}};
        {[], true, false} -> {error, {invalid_retry_delay_ms, Delay}};
        {[], true, true} -> make_transport(Options, Retries, Delay)
    end;
new(Options) ->
    {error, {invalid_options, Options}}.

with_address(Bus, Address) when is_integer(Address), Address >= 0, Address =< 16#7F ->
    {ok, Bus#{address => Address}};
with_address(_Bus, Address) ->
    {error, {invalid_i2c_address, Address}}.

address(Bus) -> maps:get(address, Bus).

read_register(Bus, Register) ->
    case read_registers(Bus, Register, 1) of
        {ok, <<Value:8>>} -> {ok, Value};
        Error -> Error
    end.

read_registers(Bus, Register, Count) when
    is_integer(Register),
    Register >= 0,
    Register =< 255,
    is_integer(Count),
    Count > 0,
    Register + Count =< 256
->
    retry(fun() -> transport_read(Bus, Register, Count) end, Bus);
read_registers(_Bus, Register, Count) ->
    {error, {invalid_register_read, Register, Count}}.

write_register(Bus, Register, Value) when
    is_integer(Register),
    Register >= 0,
    Register =< 255,
    is_integer(Value),
    Value >= 0,
    Value =< 255
->
    retry(fun() -> transport_write(Bus, <<Register:8, Value:8>>) end, Bus);
write_register(_Bus, Register, Value) ->
    {error, {invalid_register_write, Register, Value}}.

update_register(Bus, Register, Mask, Value) ->
    case read_register(Bus, Register) of
        {ok, Old} ->
            New = (Old band (bnot Mask band 16#FF)) bor (Value band Mask),
            case New =:= Old of
                true -> ok;
                false -> write_register(Bus, Register, New)
            end;
        Error ->
            Error
    end.

make_transport(#{transport := Transport, handle := Handle} = Options, Retries, Delay) when
    is_atom(Transport)
->
    case maps:is_key(i2c, Options) of
        false ->
            {ok, #{
                transport => Transport,
                handle => Handle,
                retries => Retries,
                retry_delay_ms => Delay
            }};
        true ->
            {error, ambiguous_transport}
    end;
make_transport(#{i2c := I2C} = Options, Retries, Delay) ->
    case maps:is_key(transport, Options) orelse maps:is_key(handle, Options) of
        false ->
            {ok, #{
                transport => apowers_i2c_transport,
                handle => I2C,
                retries => Retries,
                retry_delay_ms => Delay
            }};
        true ->
            {error, ambiguous_transport}
    end;
make_transport(#{transport := Transport}, _Retries, _Delay) when not is_atom(Transport) ->
    {error, {invalid_transport, Transport}};
make_transport(#{transport := _Transport}, _Retries, _Delay) ->
    {error, missing_transport_handle};
make_transport(#{handle := _Handle}, _Retries, _Delay) ->
    {error, missing_transport_module};
make_transport(Options, _Retries, _Delay) ->
    {error, {missing_transport, Options}}.

transport_read(Bus, Register, Count) ->
    Transport = maps:get(transport, Bus),
    Handle = maps:get(handle, Bus),
    Address = address(Bus),
    case Transport:read(Handle, Address, Register, Count) of
        {ok, Binary} when is_binary(Binary), byte_size(Binary) =:= Count -> {ok, Binary};
        {ok, Value} when is_integer(Value), Count =:= 1, Value >= 0, Value =< 255 ->
            {ok, <<Value>>};
        {ok, Values} when is_list(Values), length(Values) =:= Count ->
            try
                {ok, list_to_binary(Values)}
            catch
                _:_ -> {error, {invalid_transport_read, Values}}
            end;
        {ok, Other} ->
            {error, {invalid_transport_read, Other}};
        {error, _Reason} = Error ->
            Error;
        Other ->
            {error, {invalid_transport_result, Other}}
    end.

transport_write(Bus, Data) ->
    Transport = maps:get(transport, Bus),
    Handle = maps:get(handle, Bus),
    case Transport:write(Handle, address(Bus), Data) of
        ok -> ok;
        {error, _Reason} = Error -> Error;
        Other -> {error, {invalid_transport_result, Other}}
    end.

retry(Operation, Bus) ->
    retry(Operation, maps:get(retries, Bus), maps:get(retry_delay_ms, Bus)).

retry(Operation, Retries, Delay) ->
    case Operation() of
        {error, _Reason} when Retries > 0 ->
            maybe_sleep(Delay),
            retry(Operation, Retries - 1, Delay);
        Result ->
            Result
    end.

maybe_sleep(0) -> ok;
maybe_sleep(Delay) -> timer:sleep(Delay).

valid_retry(Value) -> is_integer(Value) andalso Value >= 0.
