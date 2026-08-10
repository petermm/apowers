%% SPDX-License-Identifier: MIT
%% @doc AtomVM I2C transport used by the APowers library.
-module(apowers_i2c_transport).
-behaviour(apowers_transport).

-export([read/4, write/3]).

read(I2C, Address, Register, Count) ->
    i2c:read_bytes(I2C, Address, Register, Count).

write(I2C, Address, Data) ->
    i2c:write_bytes(I2C, Address, Data).
