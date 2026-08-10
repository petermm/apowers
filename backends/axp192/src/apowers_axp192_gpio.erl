%% SPDX-License-Identifier: MIT
%% @private
%% @doc AXP192 GPIO, GPIO ADC, and PWM register implementation.
-module(apowers_axp192_gpio).

-export([
    gpio_capabilities/0,
    pwm_capabilities/0,
    gpio/2,
    configure_gpio/3,
    set_output/3,
    adc/2,
    pwm/2,
    configure_pwm/3
]).

-define(ADC_ENABLE2, 16#83).
-define(ADC_INPUT_RANGE, 16#85).
-define(GPIO0_CONTROL, 16#90).
-define(GPIO1_CONTROL, 16#92).
-define(GPIO2_CONTROL, 16#93).
-define(GPIO012_SIGNAL, 16#94).
-define(GPIO34_CONTROL, 16#95).
-define(GPIO34_SIGNAL, 16#96).
-define(GPIO012_PULLDOWN, 16#97).
-define(PWM1, 16#98).
-define(PWM2, 16#9B).
-define(GPIO5_CONTROL, 16#9E).
-define(PWM_SOURCE_CLOCK_HZ, 2250000).

gpio_capabilities() ->
    #{
        pins => #{
            gpio0 => gpio_adc_pin(#{shared_with => [ldoio]}),
            gpio1 => gpio_adc_pin(#{alternate_functions => [pwm]}),
            gpio2 => gpio_adc_pin(#{alternate_functions => [pwm]}),
            gpio3 => maps:remove(
                pulls, gpio_adc_pin(#{shared_with => [external_charge_control]})
            ),
            gpio4 => maps:remove(
                pulls, maps:merge(gpio_pin(), #{shared_with => [external_charge_control]})
            ),
            gpio5 => maps:remove(pulls, maps:merge(gpio_pin(), #{shared_with => [n_rsto]}))
        },
        output_drive => [low, high_impedance]
    }.

pwm_capabilities() ->
    #{
        pins => [gpio1, gpio2],
        source_clock_hz => ?PWM_SOURCE_CLOCK_HZ,
        clock_divider => #{ranges => [{1, 256, 1}]},
        period_ticks => #{ranges => [{1, 255, 1}]},
        active_ticks => #{minimum => 0, maximum => period_ticks}
    }.

gpio_pin() -> #{modes => [input, open_drain], pulls => [none, down]}.

gpio_adc_pin(Extra) ->
    maps:merge(
        gpio_pin(),
        Extra#{
            modes => [input, open_drain, adc],
            adc_input_ranges_microvolts => adc_input_ranges()
        }
    ).

adc_input_ranges() -> [{0, 2047500}, {700000, 2747500}].

gpio(Bus, Pin) ->
    case pin_number(Pin) of
        {ok, Number} when Number =< 2 -> gpio012(Bus, Pin, Number);
        {ok, 3} -> gpio3(Bus);
        {ok, 4} -> gpio4(Bus);
        {ok, 5} -> gpio5(Bus);
        error -> {error, {unsupported_gpio_pin, Pin}}
    end.

gpio012(Bus, Pin, Number) ->
    ControlRegister = gpio012_control(Number),
    case
        read_values(Bus, [
            ControlRegister,
            ?GPIO012_SIGNAL,
            ?GPIO012_PULLDOWN,
            ?ADC_ENABLE2,
            ?ADC_INPUT_RANGE
        ])
    of
        {ok, [Control, Signal, Pull, AdcEnable, AdcRange]} ->
            Mode = gpio012_mode(Pin, Control band 16#07),
            Base = #{
                pin => Pin,
                mode => Mode,
                raw => #{
                    control => Control,
                    signal => Signal,
                    pulldown => Pull,
                    adc_enable => AdcEnable,
                    adc_input_range => AdcRange
                }
            },
            {ok,
                maps:merge(
                    Base, gpio012_mode_fields(Mode, Number, Signal, Pull, AdcEnable, AdcRange)
                )};
        Error ->
            Error
    end.

gpio3(Bus) ->
    case read_values(Bus, [?GPIO34_CONTROL, ?GPIO34_SIGNAL, ?ADC_ENABLE2, ?ADC_INPUT_RANGE]) of
        {ok, [Control, Signal, AdcEnable, AdcRange]} ->
            Mode = gpio34_mode(Control, 0),
            Base = #{
                pin => gpio3,
                mode => Mode,
                raw => #{
                    control => Control,
                    signal => Signal,
                    adc_enable => AdcEnable,
                    adc_input_range => AdcRange
                }
            },
            Fields =
                case Mode of
                    adc ->
                        #{
                            adc_enabled => AdcEnable band 16#01 =/= 0,
                            adc_input_range_microvolts => adc_input_range(AdcRange band 16#08)
                        };
                    _ ->
                        mode_fields(Mode, Signal band 16#10, Signal band 16#01)
                end,
            {ok, maps:merge(Base, Fields)};
        Error ->
            Error
    end.

gpio4(Bus) ->
    case read_values(Bus, [?GPIO34_CONTROL, ?GPIO34_SIGNAL]) of
        {ok, [Control, Signal]} ->
            Mode = gpio34_mode(Control, 2),
            Base = #{
                pin => gpio4,
                mode => Mode,
                raw => #{control => Control, signal => Signal}
            },
            {ok, maps:merge(Base, mode_fields(Mode, Signal band 16#20, Signal band 16#02))};
        Error ->
            Error
    end.

gpio5(Bus) ->
    case apowers_bus:read_register(Bus, ?GPIO5_CONTROL) of
        {ok, Control} ->
            Mode = gpio5_mode(Control),
            Base = #{
                pin => gpio5,
                mode => Mode,
                raw => #{control => Control}
            },
            {ok, maps:merge(Base, mode_fields(Mode, Control band 16#10, Control band 16#20))};
        Error ->
            Error
    end.

configure_gpio(Bus, Pin, Config) when is_map(Config) ->
    case validate_gpio_config(Pin, Config) of
        {ok, Mode, Values} ->
            apply_gpio_config(Bus, Pin, Mode, Values);
        Error ->
            Error
    end;
configure_gpio(_Bus, Pin, Config) ->
    {error, {invalid_gpio_configuration, Pin, Config}}.

validate_gpio_config(Pin, Config) ->
    case pin_capability(Pin) of
        {ok, Capability} ->
            case maps:find(mode, Config) of
                {ok, Mode} -> validate_gpio_mode(Pin, Mode, Config, Capability);
                error -> {error, {missing_gpio_option, Pin, mode}}
            end;
        error ->
            {error, {unsupported_gpio_pin, Pin}}
    end.

validate_gpio_mode(Pin, input, Config, Capability) ->
    validate_input_config(Pin, Config, Capability);
validate_gpio_mode(Pin, open_drain, Config, _Capability) ->
    validate_output_config(Pin, Config);
validate_gpio_mode(Pin, adc, Config, Capability) ->
    validate_adc_config(Pin, Config, Capability);
validate_gpio_mode(Pin, Mode, _Config, #{modes := Modes}) ->
    {error, {invalid_gpio_mode, Pin, Mode, Modes}}.

validate_input_config(Pin, Config, Capability) ->
    case unknown_keys(Config, [mode, pull]) of
        [] ->
            Pull = maps:get(pull, Config, none),
            case maps:find(pulls, Capability) of
                {ok, Pulls} when Pull =:= none; Pull =:= down ->
                    {ok, input, #{pull => Pull, allowed_pulls => Pulls}};
                {ok, Pulls} ->
                    {error, {invalid_gpio_pull, Pin, Pull, Pulls}};
                error ->
                    case maps:is_key(pull, Config) of
                        true -> {error, {unsupported, {gpio_pull, Pin}}};
                        false -> {ok, input, #{}}
                    end
            end;
        Unknown ->
            {error, {unknown_gpio_options, Pin, Unknown}}
    end.

validate_output_config(Pin, Config) ->
    case unknown_keys(Config, [mode, output]) of
        [] ->
            Output = maps:get(output, Config, high_impedance),
            case valid_output(Output) of
                true -> {ok, open_drain, #{output => Output}};
                false -> {error, {invalid_gpio_output, Pin, Output, [low, high_impedance]}}
            end;
        Unknown ->
            {error, {unknown_gpio_options, Pin, Unknown}}
    end.

validate_adc_config(Pin, Config, Capability) ->
    case maps:find(adc_input_ranges_microvolts, Capability) of
        {ok, Ranges} ->
            case unknown_keys(Config, [mode, input_range_microvolts]) of
                [] ->
                    Range = maps:get(input_range_microvolts, Config, hd(Ranges)),
                    case lists:member(Range, Ranges) of
                        true -> {ok, adc, #{input_range_microvolts => Range}};
                        false -> {error, {invalid_gpio_adc_range, Pin, Range, Ranges}}
                    end;
                Unknown ->
                    {error, {unknown_gpio_options, Pin, Unknown}}
            end;
        error ->
            {error, {unsupported, {gpio_adc, Pin}}}
    end.

apply_gpio_config(Bus, Pin, input, Values) ->
    Actions =
        adc_disable_action(Bus, Pin) ++
            pull_action(Bus, Pin, Values) ++
            [{set_mode, fun() -> set_mode(Bus, Pin, input) end}],
    apowers_config:execute(gpio, Actions);
apply_gpio_config(Bus, Pin, open_drain, #{output := Output}) ->
    Actions =
        [
            {set_output, fun() -> write_output(Bus, Pin, Output) end}
        ] ++
            adc_disable_action(Bus, Pin) ++
            [{set_mode, fun() -> set_mode(Bus, Pin, open_drain) end}],
    apowers_config:execute(gpio, Actions);
apply_gpio_config(Bus, Pin, adc, #{input_range_microvolts := Range}) ->
    apowers_config:execute(gpio, [
        {set_adc_input_range, fun() -> set_adc_input_range(Bus, Pin, Range) end},
        {enable_adc, fun() -> set_adc_enabled(Bus, Pin, true) end},
        {set_mode, fun() -> set_mode(Bus, Pin, adc) end}
    ]).

set_output(Bus, Pin, Output) ->
    case valid_output(Output) of
        false ->
            {error, {invalid_gpio_output, Pin, Output, [low, high_impedance]}};
        true ->
            case gpio(Bus, Pin) of
                {ok, #{mode := open_drain}} -> write_output(Bus, Pin, Output);
                {ok, #{mode := Mode}} -> {error, {gpio_not_open_drain, Pin, Mode}};
                Error -> Error
            end
    end.

adc(Bus, Pin) ->
    case adc_result_register(Pin) of
        {ok, Register} ->
            case gpio(Bus, Pin) of
                {ok, #{mode := adc, adc_enabled := true} = Gpio} ->
                    case apowers_bus:read_registers(Bus, Register, 2) of
                        {ok, <<High:8, Low:8>>} ->
                            Raw = (High bsl 4) bor (Low band 16#0F),
                            {Minimum, _Maximum} = maps:get(
                                adc_input_range_microvolts, Gpio
                            ),
                            {ok, #{
                                raw => Raw,
                                microvolts => Minimum + Raw * 500,
                                input_range_microvolts => maps:get(
                                    adc_input_range_microvolts, Gpio
                                )
                            }};
                        Error ->
                            Error
                    end;
                {ok, #{mode := Mode}} ->
                    {error, {gpio_adc_not_enabled, Pin, Mode}};
                Error ->
                    Error
            end;
        error ->
            {error, {unsupported, {gpio_adc, Pin}}}
    end.

pwm(Bus, Pin) ->
    case pwm_register(Pin) of
        {ok, Register} ->
            case apowers_bus:read_registers(Bus, Register, 3) of
                {ok, <<DividerBits:8, Period:8, Active:8>>} ->
                    case gpio(Bus, Pin) of
                        {ok, #{mode := Mode}} ->
                            Divider = DividerBits + 1,
                            {ok, #{
                                enabled => Mode =:= pwm,
                                clock_divider => Divider,
                                period_ticks => Period,
                                active_ticks => Active,
                                frequency_hz => pwm_frequency(Divider, Period),
                                duty_per_mille => pwm_duty(Active, Period),
                                raw => #{divider => DividerBits, period => Period, active => Active}
                            }};
                        Error ->
                            Error
                    end;
                Error ->
                    Error
            end;
        error ->
            {error, {unsupported_pwm_pin, Pin}}
    end.

configure_pwm(Bus, Pin, Config) when is_map(Config) ->
    case validate_pwm_config(Pin, Config) of
        {ok, Divider, Period, Active, Register} ->
            apowers_config:execute(pwm, [
                {clock_divider, fun() ->
                    apowers_bus:write_register(Bus, Register, Divider - 1)
                end},
                {period_ticks, fun() ->
                    apowers_bus:write_register(Bus, Register + 1, Period)
                end},
                {active_ticks, fun() ->
                    apowers_bus:write_register(Bus, Register + 2, Active)
                end},
                {disable_adc, fun() -> set_adc_enabled(Bus, Pin, false) end},
                {set_mode, fun() -> set_mode(Bus, Pin, pwm) end}
            ]);
        Error ->
            Error
    end;
configure_pwm(_Bus, Pin, Config) ->
    {error, {invalid_pwm_configuration, Pin, Config}}.

validate_pwm_config(Pin, Config) ->
    case pwm_register(Pin) of
        {ok, Register} ->
            case unknown_keys(Config, [clock_divider, period_ticks, active_ticks]) of
                [] -> validate_pwm_values(Pin, Config, Register);
                Unknown -> {error, {unknown_pwm_options, Pin, Unknown}}
            end;
        error ->
            {error, {unsupported_pwm_pin, Pin}}
    end.

validate_pwm_values(Pin, Config, Register) ->
    Required = [clock_divider, period_ticks, active_ticks],
    Missing = [Key || Key <- Required, not maps:is_key(Key, Config)],
    case Missing of
        [] ->
            Divider = maps:get(clock_divider, Config),
            Period = maps:get(period_ticks, Config),
            Active = maps:get(active_ticks, Config),
            validate_pwm_numbers(Pin, Divider, Period, Active, Register);
        _ ->
            {error, {missing_pwm_options, Pin, Missing}}
    end.

validate_pwm_numbers(Pin, Divider, _Period, _Active, _Register) when
    not is_integer(Divider); Divider < 1; Divider > 256
->
    {error, {invalid_pwm_clock_divider, Pin, Divider, {1, 256}}};
validate_pwm_numbers(Pin, _Divider, Period, _Active, _Register) when
    not is_integer(Period); Period < 1; Period > 255
->
    {error, {invalid_pwm_period_ticks, Pin, Period, {1, 255}}};
validate_pwm_numbers(Pin, _Divider, Period, Active, _Register) when
    not is_integer(Active); Active < 0; Active > Period
->
    {error, {invalid_pwm_active_ticks, Pin, Active, {0, Period}}};
validate_pwm_numbers(_Pin, Divider, Period, Active, Register) ->
    {ok, Divider, Period, Active, Register}.

pin_capability(Pin) -> maps:find(Pin, maps:get(pins, gpio_capabilities())).

pin_number(gpio0) -> {ok, 0};
pin_number(gpio1) -> {ok, 1};
pin_number(gpio2) -> {ok, 2};
pin_number(gpio3) -> {ok, 3};
pin_number(gpio4) -> {ok, 4};
pin_number(gpio5) -> {ok, 5};
pin_number(_Pin) -> error.

gpio012_control(0) -> ?GPIO0_CONTROL;
gpio012_control(1) -> ?GPIO1_CONTROL;
gpio012_control(2) -> ?GPIO2_CONTROL.

gpio012_mode(_Pin, 0) -> open_drain;
gpio012_mode(_Pin, 1) -> input;
gpio012_mode(gpio0, 2) -> ldo;
gpio012_mode(_Pin, 2) -> pwm;
gpio012_mode(_Pin, 3) -> reserved;
gpio012_mode(_Pin, 4) -> adc;
gpio012_mode(_Pin, 5) -> low;
gpio012_mode(_Pin, _Value) -> floating.

gpio34_mode(Control, Shift) ->
    case Control band 16#80 of
        0 ->
            external_charge_control;
        _ ->
            case (Control bsr Shift) band 16#03 of
                0 -> external_charge_control;
                1 -> open_drain;
                2 -> input;
                3 when Shift =:= 0 -> adc;
                3 -> undefined
            end
    end.

gpio5_mode(Control) ->
    case Control band 16#80 of
        0 -> n_rsto;
        _ when Control band 16#40 =/= 0 -> input;
        _ -> open_drain
    end.

gpio012_mode_fields(input, Number, Signal, Pull, _AdcEnable, _AdcRange) ->
    #{
        input_level => level(Signal band (1 bsl (Number + 4))),
        pull => pull(Pull band (1 bsl Number))
    };
gpio012_mode_fields(open_drain, Number, Signal, _Pull, _AdcEnable, _AdcRange) ->
    #{output => output(Signal band (1 bsl Number))};
gpio012_mode_fields(adc, Number, _Signal, _Pull, AdcEnable, AdcRange) ->
    #{
        adc_enabled => AdcEnable band adc_enable_mask(Number) =/= 0,
        adc_input_range_microvolts => adc_input_range(AdcRange band (1 bsl Number))
    };
gpio012_mode_fields(_Mode, _Number, _Signal, _Pull, _AdcEnable, _AdcRange) ->
    #{}.

mode_fields(input, Input, _Output) -> #{input_level => level(Input)};
mode_fields(open_drain, _Input, Output) -> #{output => output(Output)};
mode_fields(_Mode, _Input, _Output) -> #{}.

set_mode(Bus, Pin, Mode) ->
    case {Pin, Mode} of
        {gpio0, input} -> update_mode(Bus, ?GPIO0_CONTROL, 16#07, 1);
        {gpio0, open_drain} -> update_mode(Bus, ?GPIO0_CONTROL, 16#07, 0);
        {gpio0, adc} -> update_mode(Bus, ?GPIO0_CONTROL, 16#07, 4);
        {gpio1, input} -> update_mode(Bus, ?GPIO1_CONTROL, 16#07, 1);
        {gpio1, open_drain} -> update_mode(Bus, ?GPIO1_CONTROL, 16#07, 0);
        {gpio1, adc} -> update_mode(Bus, ?GPIO1_CONTROL, 16#07, 4);
        {gpio1, pwm} -> update_mode(Bus, ?GPIO1_CONTROL, 16#07, 2);
        {gpio2, input} -> update_mode(Bus, ?GPIO2_CONTROL, 16#07, 1);
        {gpio2, open_drain} -> update_mode(Bus, ?GPIO2_CONTROL, 16#07, 0);
        {gpio2, adc} -> update_mode(Bus, ?GPIO2_CONTROL, 16#07, 4);
        {gpio2, pwm} -> update_mode(Bus, ?GPIO2_CONTROL, 16#07, 2);
        {gpio3, input} -> update_mode(Bus, ?GPIO34_CONTROL, 16#83, 16#82);
        {gpio3, open_drain} -> update_mode(Bus, ?GPIO34_CONTROL, 16#83, 16#81);
        {gpio3, adc} -> update_mode(Bus, ?GPIO34_CONTROL, 16#83, 16#83);
        {gpio4, input} -> update_mode(Bus, ?GPIO34_CONTROL, 16#8C, 16#88);
        {gpio4, open_drain} -> update_mode(Bus, ?GPIO34_CONTROL, 16#8C, 16#84);
        {gpio5, input} -> update_mode(Bus, ?GPIO5_CONTROL, 16#C0, 16#C0);
        {gpio5, open_drain} -> update_mode(Bus, ?GPIO5_CONTROL, 16#C0, 16#80)
    end.

update_mode(Bus, Register, Mask, Value) ->
    apowers_bus:update_register(Bus, Register, Mask, Value).

pull_action(Bus, Pin, #{pull := Pull}) ->
    [{set_pull, fun() -> set_pull(Bus, Pin, Pull) end}];
pull_action(_Bus, _Pin, _Values) ->
    [].

set_pull(Bus, Pin, Pull) ->
    {ok, Number} = pin_number(Pin),
    Mask = 1 bsl Number,
    Value =
        case Pull of
            none -> 0;
            down -> Mask
        end,
    apowers_bus:update_register(Bus, ?GPIO012_PULLDOWN, Mask, Value).

adc_disable_action(Bus, Pin) ->
    case adc_enable_bit(Pin) of
        {ok, _Bit} -> [{disable_adc, fun() -> set_adc_enabled(Bus, Pin, false) end}];
        error -> []
    end.

set_adc_enabled(Bus, Pin, Enabled) ->
    {ok, Bit} = adc_enable_bit(Pin),
    Mask = 1 bsl Bit,
    Value =
        case Enabled of
            true -> Mask;
            false -> 0
        end,
    apowers_bus:update_register(Bus, ?ADC_ENABLE2, Mask, Value).

adc_enable_bit(gpio0) -> {ok, 3};
adc_enable_bit(gpio1) -> {ok, 2};
adc_enable_bit(gpio2) -> {ok, 1};
adc_enable_bit(gpio3) -> {ok, 0};
adc_enable_bit(_Pin) -> error.

adc_enable_mask(Number) -> 1 bsl (3 - Number).

set_adc_input_range(Bus, Pin, Range) ->
    {ok, Number} = pin_number(Pin),
    Mask = 1 bsl Number,
    Value =
        case Range of
            {0, 2047500} -> 0;
            {700000, 2747500} -> Mask
        end,
    apowers_bus:update_register(Bus, ?ADC_INPUT_RANGE, Mask, Value).

write_output(Bus, Pin, Output) ->
    {Register, Mask} = output_register_and_mask(Pin),
    Value =
        case Output of
            low -> 0;
            high_impedance -> Mask
        end,
    apowers_bus:update_register(Bus, Register, Mask, Value).

output_register_and_mask(gpio0) -> {?GPIO012_SIGNAL, 16#01};
output_register_and_mask(gpio1) -> {?GPIO012_SIGNAL, 16#02};
output_register_and_mask(gpio2) -> {?GPIO012_SIGNAL, 16#04};
output_register_and_mask(gpio3) -> {?GPIO34_SIGNAL, 16#01};
output_register_and_mask(gpio4) -> {?GPIO34_SIGNAL, 16#02};
output_register_and_mask(gpio5) -> {?GPIO5_CONTROL, 16#20}.

valid_output(low) -> true;
valid_output(high_impedance) -> true;
valid_output(_Output) -> false.

adc_result_register(gpio0) -> {ok, 16#64};
adc_result_register(gpio1) -> {ok, 16#66};
adc_result_register(gpio2) -> {ok, 16#68};
adc_result_register(gpio3) -> {ok, 16#6A};
adc_result_register(_Pin) -> error.

pwm_register(gpio1) -> {ok, ?PWM1};
pwm_register(gpio2) -> {ok, ?PWM2};
pwm_register(_Pin) -> error.

pwm_frequency(_Divider, 0) -> undefined;
pwm_frequency(Divider, Period) -> round_div(?PWM_SOURCE_CLOCK_HZ, Divider * Period).

pwm_duty(_Active, 0) -> undefined;
pwm_duty(Active, Period) -> round_div(Active * 1000, Period).

round_div(Numerator, Denominator) -> (Numerator + Denominator div 2) div Denominator.

adc_input_range(0) -> {0, 2047500};
adc_input_range(_Bit) -> {700000, 2747500}.

level(0) -> low;
level(_Bit) -> high.

output(0) -> low;
output(_Bit) -> high_impedance.

pull(0) -> none;
pull(_Bit) -> down.

unknown_keys(Config, Allowed) -> lists:sort(maps:keys(Config) -- Allowed).

read_values(Bus, Registers) -> read_values(Bus, Registers, []).

read_values(_Bus, [], Values) ->
    {ok, lists:reverse(Values)};
read_values(Bus, [Register | Rest], Values) ->
    case apowers_bus:read_register(Bus, Register) of
        {ok, Value} -> read_values(Bus, Rest, [Value | Values]);
        Error -> Error
    end.
