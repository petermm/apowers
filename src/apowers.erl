%% SPDX-License-Identifier: MIT
%%
%% @doc Unified, process-based API for power devices and analog battery monitors.
%%
%% One process owns a device and serializes register transactions or analog
%% reader calls. PMICs may be selected explicitly or detected from identity
%% registers; analog monitors are configured explicitly. Startup never changes
%% a rail or charger setting, and analog startup does not invoke the readers.
-module(apowers).
-behaviour(gen_server).

-export([
    start_link/1,
    start_link/2,
    stop/1,
    model/1,
    probe/1,
    capabilities/1,
    capability/2,
    status/1,
    rails/1,
    rail/2,
    configure_rails/2,
    protected_rails/1,
    set_protected_rails/2,
    charger/1,
    configure_charger/2,
    vbus/1,
    configure_vbus/2,
    adc/1,
    configure_adc/2,
    measurements/1,
    measurement/2,
    power_config/1,
    configure_power/2,
    power_key_policy/1,
    configure_power_key/2,
    charging_led/1,
    configure_charging_led/2,
    timer/1,
    configure_timer/2,
    clear_timer_flag/1,
    backup_charger/1,
    configure_backup_charger/2,
    batfet/1,
    configure_batfet/2,
    watchdog/1,
    configure_watchdog/2,
    feed_watchdog/1,
    faults/1,
    otg/1,
    configure_otg/2,
    input_current_optimizer/1,
    configure_input_current_optimizer/2,
    run_input_current_optimizer/1,
    force_input_detection/1,
    pumpx/1,
    configure_pumpx/2,
    run_pumpx/2,
    battery_thresholds/1,
    configure_battery_thresholds/2,
    dcdc_policy/1,
    configure_dcdc_policy/2,
    gpio/2,
    configure_gpio/3,
    set_gpio_output/3,
    gpio_adc/2,
    pwm/2,
    configure_pwm/3,
    scratch_buffer/1,
    read_scratch_buffer/3,
    write_scratch_buffer/3,
    coulomb_counter/1,
    set_coulomb_counter_state/2,
    clear_coulomb_counter/1,
    interrupt_mask/1,
    interrupt_status/1,
    enable_interrupts/2,
    disable_interrupts/2,
    clear_interrupts/1,
    reset/1,
    wakeup/1,
    disable_sleep/1,
    sleep/1,
    shutdown/1
]).

-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).

-type device() :: pid() | atom().
-type model() :: axp192 | axp202 | axp2101 | bq25896 | bq27220 | ip5306 | sy6970 | analog.
-type model_option() :: auto | model().
-type rail() :: atom().
-type measurement_channel() :: atom().
-type interrupt_event() :: atom().
-type gpio_pin() :: gpio0 | gpio1 | gpio2 | gpio3 | gpio4 | gpio5.
-type gpio_output() :: low | high_impedance.
-type coulomb_state() :: running | suspended | disabled | enabled_unknown.
-type rail_configuration() :: #{
    rail() => #{enabled => boolean(), voltage_mv => integer(), mode => atom()}
}.
-type options() ::
    #{
        i2c := term(),
        model => model_option(),
        address => 0..127,
        protected_rails => [rail()],
        retries => non_neg_integer(),
        retry_delay_ms => non_neg_integer()
    }
    | #{
        transport := module(),
        handle := term(),
        model => model_option(),
        address => 0..127,
        protected_rails => [rail()],
        retries => non_neg_integer(),
        retry_delay_ms => non_neg_integer()
    }
    | #{
        model := analog,
        read_voltage := fun(() -> {ok, non_neg_integer()} | {error, term()}),
        read_charging => fun(() -> {ok, low | high | 0 | 1} | {error, term()}),
        voltage_divider => {non_neg_integer(), pos_integer()},
        charging_active_level => low | high,
        protected_rails => [rail()]
    }.

-export_type([
    device/0,
    model/0,
    model_option/0,
    rail/0,
    measurement_channel/0,
    interrupt_event/0,
    gpio_pin/0,
    gpio_output/0,
    coulomb_state/0,
    rail_configuration/0,
    options/0
]).

-spec start_link(options()) -> {ok, pid()} | {error, term()}.
start_link(Options) -> gen_server:start_link(?MODULE, Options, []).

%% @doc Start a locally registered power-device process suitable for a supervisor.
-spec start_link(atom(), options()) -> {ok, pid()} | {error, term()}.
start_link(Name, Options) when is_atom(Name) ->
    gen_server:start_link({local, Name}, ?MODULE, Options, []);
start_link(Name, _Options) ->
    {error, {invalid_name, Name}}.

-spec stop(device()) -> ok.
stop(Device) -> gen_server:stop(Device).

-spec model(device()) -> {ok, model()}.
model(Device) -> call(Device, model).

-spec probe(device()) -> {ok, map()} | {error, term()}.
probe(Device) -> call(Device, probe).

-spec capabilities(device()) -> {ok, map()}.
capabilities(Device) -> call(Device, capabilities).

-spec capability(device(), atom()) -> {ok, term()} | {error, term()}.
capability(Device, Feature) -> call(Device, {capability, Feature}).

-spec status(device()) -> {ok, map()} | {error, term()}.
status(Device) -> call(Device, status).

-spec rails(device()) -> {ok, map()} | {error, term()}.
rails(Device) -> call(Device, rails).

-spec rail(device(), rail()) -> {ok, map()} | {error, term()}.
rail(Device, Rail) -> call(Device, {rail, Rail}).

%% @doc Validate and apply a multi-rail transaction.
%%
%% Rails requested off are disabled first, then modes and voltages are
%% programmed, then rails requested on are enabled.  Every value is validated
%% before the first register write.
-spec configure_rails(device(), rail_configuration()) -> ok | {error, term()}.
configure_rails(Device, Config) -> call(Device, {configure_rails, Config}).

-spec protected_rails(device()) -> {ok, [rail()]}.
protected_rails(Device) -> call(Device, protected_rails).

-spec set_protected_rails(device(), [rail()]) -> ok | {error, term()}.
set_protected_rails(Device, Rails) -> call(Device, {set_protected_rails, Rails}).

-spec charger(device()) -> {ok, map()} | {error, term()}.
charger(Device) -> call(Device, charger).

-spec configure_charger(device(), map()) -> ok | {error, term()}.
configure_charger(Device, Config) -> call(Device, {configure_charger, Config}).

-spec vbus(device()) -> {ok, map()} | {error, term()}.
vbus(Device) -> call(Device, vbus).

-spec configure_vbus(device(), map()) -> ok | {error, term()}.
configure_vbus(Device, Config) -> call(Device, {configure_vbus, Config}).

-spec adc(device()) -> {ok, map()} | {error, term()}.
adc(Device) -> call(Device, adc).

-spec configure_adc(device(), map()) -> ok | {error, term()}.
configure_adc(Device, Config) -> call(Device, {configure_adc, Config}).

-spec measurements(device()) -> {ok, map()} | {error, term()}.
measurements(Device) -> call(Device, measurements).

-spec measurement(device(), measurement_channel()) -> {ok, term()} | {error, term()}.
measurement(Device, Channel) -> call(Device, {measurement, Channel}).

-spec power_config(device()) -> {ok, map()} | {error, term()}.
power_config(Device) -> call(Device, power_config).

-spec configure_power(device(), map()) -> ok | {error, term()}.
configure_power(Device, Config) -> call(Device, {configure_power, Config}).

-spec power_key_policy(device()) -> {ok, map()} | {error, term()}.
power_key_policy(Device) -> call(Device, power_key_policy).

-spec configure_power_key(device(), map()) -> ok | {error, term()}.
configure_power_key(Device, Config) -> call(Device, {configure_power_key, Config}).

-spec charging_led(device()) -> {ok, map()} | {error, term()}.
charging_led(Device) -> call(Device, charging_led).

-spec configure_charging_led(device(), map()) -> ok | {error, term()}.
configure_charging_led(Device, Config) -> call(Device, {configure_charging_led, Config}).

-spec timer(device()) -> {ok, map()} | {error, term()}.
timer(Device) -> call(Device, timer).

-spec configure_timer(device(), map()) -> ok | {error, term()}.
configure_timer(Device, Config) -> call(Device, {configure_timer, Config}).

-spec clear_timer_flag(device()) -> ok | {error, term()}.
clear_timer_flag(Device) -> call(Device, clear_timer_flag).

-spec backup_charger(device()) -> {ok, map()} | {error, term()}.
backup_charger(Device) -> call(Device, backup_charger).

-spec configure_backup_charger(device(), map()) -> ok | {error, term()}.
configure_backup_charger(Device, Config) -> call(Device, {configure_backup_charger, Config}).

-spec batfet(device()) -> {ok, map()} | {error, term()}.
batfet(Device) -> call(Device, batfet).

-spec configure_batfet(device(), map()) -> ok | {error, term()}.
configure_batfet(Device, Config) -> call(Device, {configure_batfet, Config}).

-spec watchdog(device()) -> {ok, map()} | {error, term()}.
watchdog(Device) -> call(Device, watchdog).

-spec configure_watchdog(device(), map()) -> ok | {error, term()}.
configure_watchdog(Device, Config) -> call(Device, {configure_watchdog, Config}).

-spec feed_watchdog(device()) -> ok | {error, term()}.
feed_watchdog(Device) -> call(Device, feed_watchdog).

-spec faults(device()) -> {ok, map()} | {error, term()}.
faults(Device) -> call(Device, faults).

-spec otg(device()) -> {ok, map()} | {error, term()}.
otg(Device) -> call(Device, otg).

-spec configure_otg(device(), map()) -> ok | {error, term()}.
configure_otg(Device, Config) -> call(Device, {configure_otg, Config}).

-spec input_current_optimizer(device()) -> {ok, map()} | {error, term()}.
input_current_optimizer(Device) -> call(Device, input_current_optimizer).

-spec configure_input_current_optimizer(device(), map()) -> ok | {error, term()}.
configure_input_current_optimizer(Device, Config) ->
    call(Device, {configure_input_current_optimizer, Config}).

-spec run_input_current_optimizer(device()) -> ok | {error, term()}.
run_input_current_optimizer(Device) -> call(Device, run_input_current_optimizer).

-spec force_input_detection(device()) -> ok | {error, term()}.
force_input_detection(Device) -> call(Device, force_input_detection).

-spec pumpx(device()) -> {ok, map()} | {error, term()}.
pumpx(Device) -> call(Device, pumpx).

-spec configure_pumpx(device(), map()) -> ok | {error, term()}.
configure_pumpx(Device, Config) -> call(Device, {configure_pumpx, Config}).

-spec run_pumpx(device(), up | down) -> ok | {error, term()}.
run_pumpx(Device, Direction) -> call(Device, {run_pumpx, Direction}).

-spec battery_thresholds(device()) -> {ok, map()} | {error, term()}.
battery_thresholds(Device) -> call(Device, battery_thresholds).

-spec configure_battery_thresholds(device(), map()) -> ok | {error, term()}.
configure_battery_thresholds(Device, Config) ->
    call(Device, {configure_battery_thresholds, Config}).

-spec dcdc_policy(device()) -> {ok, map()} | {error, term()}.
dcdc_policy(Device) -> call(Device, dcdc_policy).

-spec configure_dcdc_policy(device(), map()) -> ok | {error, term()}.
configure_dcdc_policy(Device, Config) -> call(Device, {configure_dcdc_policy, Config}).

-spec gpio(device(), gpio_pin()) -> {ok, map()} | {error, term()}.
gpio(Device, Pin) -> call(Device, {gpio, Pin}).

-spec configure_gpio(device(), gpio_pin(), map()) -> ok | {error, term()}.
configure_gpio(Device, Pin, Config) -> call(Device, {configure_gpio, Pin, Config}).

-spec set_gpio_output(device(), gpio_pin(), gpio_output()) -> ok | {error, term()}.
set_gpio_output(Device, Pin, Output) -> call(Device, {set_gpio_output, Pin, Output}).

-spec gpio_adc(device(), gpio_pin()) -> {ok, map()} | {error, term()}.
gpio_adc(Device, Pin) -> call(Device, {gpio_adc, Pin}).

-spec pwm(device(), gpio_pin()) -> {ok, map()} | {error, term()}.
pwm(Device, Pin) -> call(Device, {pwm, Pin}).

-spec configure_pwm(device(), gpio_pin(), map()) -> ok | {error, term()}.
configure_pwm(Device, Pin, Config) -> call(Device, {configure_pwm, Pin, Config}).

-spec scratch_buffer(device()) -> {ok, binary()} | {error, term()}.
scratch_buffer(Device) -> call(Device, scratch_buffer).

-spec read_scratch_buffer(device(), non_neg_integer(), non_neg_integer()) ->
    {ok, binary()} | {error, term()}.
read_scratch_buffer(Device, Offset, Length) ->
    call(Device, {read_scratch_buffer, Offset, Length}).

-spec write_scratch_buffer(device(), non_neg_integer(), binary()) -> ok | {error, term()}.
write_scratch_buffer(Device, Offset, Data) ->
    call(Device, {write_scratch_buffer, Offset, Data}).

-spec coulomb_counter(device()) -> {ok, map()} | {error, term()}.
coulomb_counter(Device) -> call(Device, coulomb_counter).

-spec set_coulomb_counter_state(device(), coulomb_state()) -> ok | {error, term()}.
set_coulomb_counter_state(Device, CounterState) ->
    call(Device, {set_coulomb_counter_state, CounterState}).

-spec clear_coulomb_counter(device()) -> ok | {error, term()}.
clear_coulomb_counter(Device) -> call(Device, clear_coulomb_counter).

-spec interrupt_mask(device()) -> {ok, [interrupt_event()]} | {error, term()}.
interrupt_mask(Device) -> call(Device, interrupt_mask).

-spec interrupt_status(device()) -> {ok, [interrupt_event()]} | {error, term()}.
interrupt_status(Device) -> call(Device, interrupt_status).

-spec enable_interrupts(device(), [interrupt_event()] | all) -> ok | {error, term()}.
enable_interrupts(Device, Events) -> call(Device, {set_interrupts_enabled, Events, true}).

-spec disable_interrupts(device(), [interrupt_event()] | all) -> ok | {error, term()}.
disable_interrupts(Device, Events) -> call(Device, {set_interrupts_enabled, Events, false}).

-spec clear_interrupts(device()) -> ok | {error, term()}.
clear_interrupts(Device) -> call(Device, clear_interrupts).

-spec reset(device()) -> ok | {error, term()}.
reset(Device) -> call(Device, reset).

-spec wakeup(device()) -> ok | {error, term()}.
wakeup(Device) -> call(Device, wakeup).

-spec disable_sleep(device()) -> ok | {error, term()}.
disable_sleep(Device) -> call(Device, disable_sleep).

-spec sleep(device()) -> ok | {error, term()}.
sleep(Device) -> call(Device, sleep).

-spec shutdown(device()) -> ok | {error, term()}.
shutdown(Device) -> call(Device, shutdown).

call(Device, Request) -> gen_server:call(Device, Request).

init(#{model := analog} = Options) ->
    case apowers_analog:new(Options) of
        {ok, Context} ->
            {ok, Probe} = apowers_analog:probe(Context),
            initialize_backend(Options, apowers_analog, Context, Probe);
        Error ->
            {stop, unwrap_error(Error)}
    end;
init(Options) ->
    case apowers_bus:new(Options) of
        {ok, BaseBus} -> initialize(Options, BaseBus);
        Error -> {stop, unwrap_error(Error)}
    end.

initialize(Options, BaseBus) ->
    RequestedModel = maps:get(model, Options, auto),
    case select_backend(RequestedModel, maps:find(address, Options), BaseBus) of
        {ok, Backend, Bus, Probe} ->
            initialize_backend(Options, Backend, Bus, Probe);
        Error ->
            {stop, unwrap_error(Error)}
    end.

initialize_backend(Options, Backend, Bus, Probe) ->
    Capabilities = Backend:capabilities(),
    Protected = maps:get(protected_rails, Options, []),
    case validate_protected_rails(Protected, Capabilities) of
        ok ->
            case Backend:init(Bus) of
                {ok, BackendState} ->
                    {ok, #{
                        backend => Backend,
                        backend_state => BackendState,
                        bus => Bus,
                        capabilities => Capabilities,
                        probe => Probe,
                        protected_rails => Protected
                    }};
                Error ->
                    {stop, unwrap_error(Error)}
            end;
        Error ->
            {stop, unwrap_error(Error)}
    end.

handle_call(model, _From, State) ->
    reply({ok, maps:get(model, maps:get(capabilities, State))}, State);
handle_call(probe, _From, State) ->
    dispatch(probe, State);
handle_call(capabilities, _From, State) ->
    reply({ok, maps:get(capabilities, State)}, State);
handle_call({capability, Feature}, _From, State) ->
    Capabilities = maps:get(capabilities, State),
    case maps:find(Feature, Capabilities) of
        {ok, Value} ->
            reply({ok, Value}, State);
        error ->
            case lists:member(Feature, maps:get(features, Capabilities, [])) of
                true -> reply({ok, true}, State);
                false -> reply({error, {unsupported, Feature}}, State)
            end
    end;
handle_call(protected_rails, _From, State) ->
    reply({ok, maps:get(protected_rails, State)}, State);
handle_call({set_protected_rails, Rails}, _From, State) ->
    case validate_protected_rails(Rails, maps:get(capabilities, State)) of
        ok -> reply(ok, State#{protected_rails := Rails});
        Error -> reply(Error, State)
    end;
handle_call({configure_rails, Config} = Request, _From, State) ->
    case apowers_rail:protected_violation(Config, maps:get(protected_rails, State)) of
        ok -> dispatch(Request, State);
        Error -> reply(Error, State)
    end;
handle_call({measurement, Channel} = Request, _From, State) ->
    case lists:member(Channel, maps:get(measurements, maps:get(capabilities, State), [])) of
        true -> dispatch(Request, State);
        false -> reply({error, {unsupported_measurement, Channel}}, State)
    end;
handle_call(batfet = Request, _From, State) ->
    dispatch_if_capable(batfet, Request, State);
handle_call({configure_batfet, _Config} = Request, _From, State) ->
    dispatch_if_capable(batfet, Request, State);
handle_call(watchdog = Request, _From, State) ->
    dispatch_if_capable(watchdog, Request, State);
handle_call({configure_watchdog, _Config} = Request, _From, State) ->
    dispatch_if_capable(watchdog, Request, State);
handle_call(feed_watchdog = Request, _From, State) ->
    dispatch_if_capable(watchdog, Request, State);
handle_call(faults = Request, _From, State) ->
    dispatch_if_capable(faults, Request, State);
handle_call(otg = Request, _From, State) ->
    dispatch_if_capable(otg, Request, State);
handle_call({configure_otg, _Config} = Request, _From, State) ->
    dispatch_if_capable(otg, Request, State);
handle_call(input_current_optimizer = Request, _From, State) ->
    dispatch_if_capable(input_current_optimizer, Request, State);
handle_call({configure_input_current_optimizer, _Config} = Request, _From, State) ->
    dispatch_if_capable(input_current_optimizer, Request, State);
handle_call(run_input_current_optimizer = Request, _From, State) ->
    dispatch_if_capable(input_current_optimizer, Request, State);
handle_call(force_input_detection = Request, _From, State) ->
    dispatch_if_feature(force_input_detection, Request, State);
handle_call(pumpx = Request, _From, State) ->
    dispatch_if_capable(pumpx, Request, State);
handle_call({configure_pumpx, _Config} = Request, _From, State) ->
    dispatch_if_capable(pumpx, Request, State);
handle_call({run_pumpx, _Direction} = Request, _From, State) ->
    dispatch_if_capable(pumpx, Request, State);
handle_call(battery_thresholds = Request, _From, State) ->
    dispatch_if_capable(battery_thresholds, Request, State);
handle_call({configure_battery_thresholds, _Config} = Request, _From, State) ->
    dispatch_if_capable(battery_thresholds, Request, State);
handle_call(dcdc_policy = Request, _From, State) ->
    dispatch_if_capable(dcdc_policy, Request, State);
handle_call({configure_dcdc_policy, _Config} = Request, _From, State) ->
    dispatch_if_capable(dcdc_policy, Request, State);
handle_call(reset = Request, _From, State) ->
    dispatch_if_feature(reset, Request, State);
handle_call(wakeup = Request, _From, State) ->
    dispatch_if_feature(wakeup, Request, State);
handle_call(disable_sleep = Request, _From, State) ->
    dispatch_if_feature(disable_sleep, Request, State);
handle_call({gpio, _Pin} = Request, _From, State) ->
    dispatch_if_capable(gpio, Request, State);
handle_call({configure_gpio, _Pin, _Config} = Request, _From, State) ->
    dispatch_if_capable(gpio, Request, State);
handle_call({set_gpio_output, _Pin, _Output} = Request, _From, State) ->
    dispatch_if_capable(gpio, Request, State);
handle_call({gpio_adc, _Pin} = Request, _From, State) ->
    dispatch_if_capable(gpio, Request, State);
handle_call({pwm, _Pin} = Request, _From, State) ->
    dispatch_if_capable(pwm, Request, State);
handle_call({configure_pwm, _Pin, _Config} = Request, _From, State) ->
    dispatch_if_capable(pwm, Request, State);
handle_call(Request, _From, State) ->
    dispatch(Request, State).

handle_cast(_Request, State) -> {noreply, State}.
handle_info(_Info, State) -> {noreply, State}.
terminate(_Reason, _State) -> ok.

dispatch(Request, State) ->
    Backend = maps:get(backend, State),
    Bus = maps:get(bus, State),
    BackendState = maps:get(backend_state, State),
    {Reply, NewBackendState} = Backend:handle_request(Request, Bus, BackendState),
    reply(Reply, State#{backend_state := NewBackendState}).

reply(Result, State) -> {reply, Result, State}.

dispatch_if_capable(Feature, Request, State) ->
    case maps:is_key(Feature, maps:get(capabilities, State)) of
        true -> dispatch(Request, State);
        false -> reply({error, {unsupported, Feature}}, State)
    end.

dispatch_if_feature(Feature, Request, State) ->
    Features = maps:get(features, maps:get(capabilities, State), []),
    case lists:member(Feature, Features) of
        true -> dispatch(Request, State);
        false -> reply({error, {unsupported, Feature}}, State)
    end.

select_backend(auto, AddressOption, BaseBus) ->
    Candidates =
        case AddressOption of
            {ok, Address} ->
                address_candidates(Address);
            error ->
                [
                    {Backend, Address}
                 || Backend <- backends(), Address <- Backend:candidate_addresses()
                ]
        end,
    auto_probe(Candidates, BaseBus, []);
select_backend(Model, AddressOption, BaseBus) ->
    case backend(Model) of
        {ok, Backend} ->
            Address =
                case AddressOption of
                    {ok, Explicit} -> Explicit;
                    error -> Backend:default_address()
                end,
            case Model of
                bq27220 -> probe_backend(Backend, Address, BaseBus, attach);
                _ -> probe_backend(Backend, Address, BaseBus)
            end;
        Error ->
            Error
    end.

address_candidates(Address) ->
    Matching = [
        {Backend, Address}
     || Backend <- backends(), lists:member(Address, Backend:candidate_addresses())
    ],
    case Matching of
        [] -> [{Backend, Address} || Backend <- backends()];
        _ -> Matching
    end.

auto_probe([], _BaseBus, Attempts) ->
    {error, {pmic_not_found, lists:reverse(Attempts)}};
auto_probe([{Backend, Address} | Rest], BaseBus, Attempts) ->
    case probe_backend(Backend, Address, BaseBus) of
        {ok, Backend, Bus, Probe} ->
            {ok, Backend, Bus, Probe};
        Error ->
            auto_probe(Rest, BaseBus, [{{Backend:model(), Address}, Error} | Attempts])
    end.

probe_backend(Backend, Address, BaseBus) ->
    probe_backend(Backend, Address, BaseBus, probe).

probe_backend(Backend, Address, BaseBus, ProbeFunction) ->
    case apowers_bus:with_address(BaseBus, Address) of
        {ok, Bus} ->
            case Backend:ProbeFunction(Bus) of
                {ok, Probe} -> {ok, Backend, Bus, Probe};
                Error -> Error
            end;
        Error ->
            Error
    end.

backend(axp192) -> {ok, apowers_axp192};
backend(axp202) -> {ok, apowers_axp202};
backend(axp2101) -> {ok, apowers_axp2101};
backend(bq25896) -> {ok, apowers_bq25896};
backend(bq27220) -> {ok, apowers_bq27220};
backend(ip5306) -> {ok, apowers_ip5306};
backend(sy6970) -> {ok, apowers_sy6970};
backend(Model) -> {error, {unsupported_model, Model}}.

%% IP5306 has no documented chip identity and must be selected explicitly.
backends() ->
    [
        apowers_axp192,
        apowers_axp202,
        apowers_axp2101,
        apowers_bq25896,
        apowers_bq27220,
        apowers_sy6970
    ].

validate_protected_rails(Rails, #{rails := RailCapabilities}) when is_list(Rails) ->
    validate_protected_rails_list(Rails, RailCapabilities);
validate_protected_rails(Rails, _Capabilities) ->
    {error, {invalid_protected_rails, Rails}}.

validate_protected_rails_list([], _Capabilities) ->
    ok;
validate_protected_rails_list([Rail | Rest], Capabilities) ->
    case maps:is_key(Rail, Capabilities) of
        true -> validate_protected_rails_list(Rest, Capabilities);
        false -> {error, {unsupported_rail, Rail}}
    end.

unwrap_error({error, Reason}) -> Reason;
unwrap_error(Reason) -> Reason.
