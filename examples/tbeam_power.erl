%% SPDX-License-Identifier: MIT
-module(tbeam_power).

-export([start/0]).

start() ->
    I2C = i2c:open([{sda, 21}, {scl, 22}, {clock_speed_hz, 100000}]),
    {ok, Pmic} = apowers:start_link(#{i2c => I2C, model => axp192}),
    ok = apowers_tbeam:configure(Pmic),
    ok = apowers:configure_charger(Pmic, #{
        enabled => true,
        current_ma => 100,
        target_mv => 4100
    }),
    ok = apowers:configure_adc(Pmic, #{
        channels => all,
        sample_rate_hz => 200,
        reset_coulomb => true
    }),
    ok = apowers:set_coulomb_counter_state(Pmic, running),
    {ok, Status} = apowers:status(Pmic),
    {ok, Measurements} = apowers:measurements(Pmic),
    {ok, #{status => Status, measurements => Measurements}}.
