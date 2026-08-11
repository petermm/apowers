%% SPDX-License-Identifier: MIT
-module(apowers_test_transport).

-export([
    start/1,
    stop/1,
    read/4,
    write/3,
    register/3,
    put_register/4,
    operations/1,
    fail_next_reads/4,
    fail_next_writes/4
]).

start(Devices) ->
    Table = ets:new(?MODULE, [set, public]),
    true = ets:insert(Table, [
        {devices, Devices},
        {operations, []},
        {read_failures, #{}},
        {write_failures, #{}}
    ]),
    Table.

stop(Table) ->
    true = ets:delete(Table),
    ok.

read(Table, Address, Register, Count) ->
    record_operation(Table, {read, Address, Register, Count}),
    FailureKey = {Address, Register},
    Failures = lookup(Table, read_failures),
    case maps:get(FailureKey, Failures, 0) of
        Remaining when Remaining > 0 ->
            true = ets:insert(
                Table, {read_failures, maps:put(FailureKey, Remaining - 1, Failures)}
            ),
            {error, simulated_i2c_failure};
        _ ->
            Devices = lookup(Table, devices),
            case maps:find(Address, Devices) of
                {ok, Registers} ->
                    {ok,
                        list_to_binary([
                            maps:get(Register + Offset, Registers, 0)
                         || Offset <- lists:seq(0, Count - 1)
                        ])};
                error ->
                    {error, nack}
            end
    end.

write(Table, Address, <<Register:8, Value:8>>) ->
    FailureKey = {Address, Register},
    Failures = lookup(Table, write_failures),
    case maps:get(FailureKey, Failures, 0) of
        Remaining when Remaining > 0 ->
            true = ets:insert(
                Table, {write_failures, maps:put(FailureKey, Remaining - 1, Failures)}
            ),
            record_operation(Table, {write_error, Address, Register, Value}),
            {error, simulated_i2c_failure};
        _ ->
            Devices = lookup(Table, devices),
            case maps:find(Address, Devices) of
                {ok, Registers} ->
                    NewRegisters = apply_write(Registers, Register, Value),
                    true = ets:insert(Table, {devices, maps:put(Address, NewRegisters, Devices)}),
                    record_operation(Table, {write, Address, Register, Value}),
                    ok;
                error ->
                    {error, nack}
            end
    end.

register(Table, Address, Register) ->
    maps:get(Register, maps:get(Address, lookup(Table, devices)), undefined).

put_register(Table, Address, Register, Value) ->
    Devices = lookup(Table, devices),
    Registers = maps:get(Address, Devices),
    true = ets:insert(
        Table, {devices, maps:put(Address, maps:put(Register, Value, Registers), Devices)}
    ),
    ok.

operations(Table) ->
    lists:reverse(lookup(Table, operations)).

fail_next_reads(Table, Address, Register, Count) ->
    Failures = lookup(Table, read_failures),
    true = ets:insert(Table, {read_failures, maps:put({Address, Register}, Count, Failures)}),
    ok.

fail_next_writes(Table, Address, Register, Count) ->
    Failures = lookup(Table, write_failures),
    true = ets:insert(Table, {
        write_failures, maps:put({Address, Register}, Count, Failures)
    }),
    ok.

record_operation(Table, Operation) ->
    true = ets:insert(Table, {operations, [Operation | lookup(Table, operations)]}),
    ok.

lookup(Table, Key) ->
    [{Key, Value}] = ets:lookup(Table, Key),
    Value.

apply_write(Registers, 16#B8, Value) ->
    Cleared =
        case Value band 16#20 of
            0 ->
                Registers;
            _ ->
                lists:foldl(
                    fun(Register, Acc) -> maps:put(Register, 0, Acc) end,
                    Registers,
                    lists:seq(16#B0, 16#B7)
                )
        end,
    maps:put(16#B8, Value band 16#80, Cleared);
apply_write(Registers, 16#8A, Value) ->
    maps:put(16#8A, Value band 16#7F, Registers);
apply_write(#{16#03 := 16#4A} = Registers, 16#19, Value) ->
    maps:put(16#19, Value band 16#F7, Registers);
apply_write(#{16#03 := 16#4A} = Registers, 16#10, Value) ->
    maps:put(16#10, Value band 16#FD, Registers);
apply_write(#{device := bq25896} = Registers, 16#02, Value) ->
    maps:put(16#02, Value band 16#7D, Registers);
apply_write(#{device := bq25896} = Registers, 16#03, Value) ->
    maps:put(16#03, Value band 16#BF, Registers);
apply_write(#{device := bq25896} = Registers, 16#09, Value) ->
    maps:put(16#09, Value band 16#7C, Registers);
apply_write(#{device := bq25896} = Registers, 16#14, Value) ->
    maps:put(16#14, Value band 16#7F, Registers);
apply_write(#{device := sy6970} = Registers, 16#02, Value) ->
    maps:put(16#02, Value band 16#7D, Registers);
apply_write(#{device := sy6970} = Registers, 16#03, Value) ->
    maps:put(16#03, Value band 16#BF, Registers);
apply_write(#{device := sy6970} = Registers, 16#09, Value) ->
    maps:put(16#09, Value band 16#7C, Registers);
apply_write(#{device := sy6970} = Registers, 16#14, Value) ->
    maps:put(16#14, Value band 16#7F, Registers);
apply_write(Registers, Register, Value) ->
    ChipId = maps:get(16#03, Registers, undefined),
    WriteOneToClear =
        case ChipId of
            16#03 -> lists:member(Register, [16#44, 16#45, 16#46, 16#47, 16#4D]);
            16#41 -> Register >= 16#48 andalso Register =< 16#4C;
            16#4A -> Register >= 16#48 andalso Register =< 16#4A;
            _ -> false
        end,
    case WriteOneToClear of
        true -> maps:put(Register, maps:get(Register, Registers, 0) band bnot (Value), Registers);
        false -> maps:put(Register, Value, Registers)
    end.
