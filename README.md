# APowers

APowers is a pure Erlang driver for power-management and charger ICs, designed
for AtomVM and testable on ordinary Erlang/OTP. It provides one process-owned,
capability-driven API across the AXP192, AXP202, AXP2101, BQ25896, BQ27220,
IP5306_I2C, and SY6970. Boards with an ADC battery-voltage input and an optional charging-status
GPIO use the same API through the read-only `analog` backend, including the ESL
C3Card.

One `apowers` process owns one device and serializes every register operation.
Starting a PMIC backend probes the chip without changing rails, charging,
ADC configuration, or power policy. Explicit BQ27220 attachment can use an
unverified identity; IP5306 always requires explicit selection with unverified
identity, as described below. The analog backend validates
its readers without sampling or configuring hardware.

## Project status

APowers is pre-1.0. Its register encodings and control paths have automated
tests for all seven chip backends, along with analog telemetry tests.
The AXP192 has also been exercised on a
LilyGO/TTGO T-Beam; the AXP202, AXP2101, BQ25896, BQ27220, IP5306, and SY6970 backends
still need comparable hardware-in-the-loop coverage.

Before shipping a board product, verify its rail map, charging limits, analog
measurements, interrupts, sleep, and shutdown behavior on that exact hardware.
Sleep and shutdown deserve particular care because a mistake can make a board
appear bricked until power is removed.

The prioritized implementation and validation work is tracked in
[`TODO.md`](TODO.md).

The AtomVM telemetry and control UI lives in
[`dashboard_example`](dashboard_example). It includes an Elixir entrypoint,
Wi-Fi setup, JSON API, and an HTMX dashboard served directly from the board.
The device model, board profile, I2C pins, address, sampling interval, and HTTP
port are compile-time configuration; the default remains an AXP192 on a T-Beam,
and the AXP202, AXP2101, BQ25896, BQ27220, and SY6970 are selectable. The page
renders or hides controls from `apowers:capabilities/1`, so unsupported cards
disappear instead of failing at submit time. Its feature lab exercises the
AXP19x policies, timer, interrupts, backup charger, converter modes, GPIO/PWM,
and scratch storage where those capabilities exist.

## Supported devices

| Model | Default I2C address | Highlights |
| --- | ---: | --- |
| AXP192 | `0x34` | Coulomb counter, three DCDC rails, LDOIO, T-Beam helper |
| AXP202 | `0x35` | Coulomb counter, LDO4/LDOIO, 900 mA VBUS limit |
| AXP2101 | `0x34` | Hardware battery percentage, 14 rails, sleep mode |
| BQ25896 | `0x6B` | 3 A charger, power path, ADC, OTG boost, ship mode |
| BQ27220 | `0x55` | CEDV fuel gauge: SoC, signed current, capacity |
| IP5306_I2C | `0x75` | Explicit-only attachment, charge/load status, boost keep-on policy |
| SY6970 | `0x6A` | Charger, power path, HVDCP, AICL, ADC, OTG boost |
| `analog` | — | ADC battery voltage, optional charging flag, C3Card example |

The three AXP devices expose sleep through the unified API. The BQ25896 and
SY6970 are charger and power-path controllers rather than multi-rail PMICs:
they report an empty rail map, do not implement sleep, and map `shutdown/1` to
BATFET ship mode. The BQ27220 is a read-only fuel gauge at a different address
and can run in its own process beside either charger. Verify all low-power and
recovery behavior on the exact target board.

Hardware differences are intentionally visible. Unsupported operations return
an error such as `{error, {unsupported, coulomb_counter}}`; APowers never
invents a value to make models look identical.

## Installation

### Mix or ExAtomVM

Use a path dependency while developing locally:

```elixir
defp deps do
  [
    {:apowers, path: "../apowers"}
  ]
end
```

### rebar3

Declare the application in `rebar.config`:

```erlang
{deps, [apowers]}.
```

Then place or link this repository into the application's `_checkouts`
directory. A checkout overrides the dependency source during local development:

```shell
mkdir -p _checkouts
ln -s /absolute/path/to/apowers _checkouts/apowers
rebar3 compile
```

See the rebar3 documentation for
[`_checkouts`](https://www.rebar3.org/docs/configuration/dependencies/#checkout-dependencies)
and replace the local dependency with a Git or Hex source when APowers is
published.

## AtomVM quick start

```erlang
I2C = i2c:open([{sda, 21}, {scl, 22}, {clock_speed_hz, 100000}]),
{ok, Pmic} = apowers:start_link(#{i2c => I2C}),

{ok, Model} = apowers:model(Pmic),
{ok, Capabilities} = apowers:capabilities(Pmic),

ok = apowers:configure_charger(Pmic, #{
    enabled => true,
    current_ma => 100,
    target_mv => 4100
}),

{ok, Status} = apowers:status(Pmic),
{ok, Measurements} = apowers:measurements(Pmic).
```

The model may be fixed when a firmware image contains only one backend:

```erlang
{ok, Pmic} = apowers:start_link(power, #{
    i2c => I2C,
    model => axp192,
    address => 16#34,
    protected_rails => [dcdc1, dcdc3]
}).
```

The first argument registers the process as `power`. Omit it for an unregistered
process. Applications must not use the raw I2C handle for the same PMIC while
the `apowers` process is running.

## Analog battery monitors and C3Card

A voltage divider and a charger's status output can provide telemetry through
`apowers:measurement/2`, `measurements/1`, and `status/1` without an I2C PMIC:

```erlang
{ok, Power} = apowers:start_link(#{
    model => analog,
    read_voltage => fun board_adc:read_millivolts/0,
    read_charging => fun board_gpio:read_charge_flag/0,
    voltage_divider => {72000, 102000},
    charging_active_level => low
}),
{ok, #{voltage_mv := BatteryMv}} = apowers:measurement(Power, battery_voltage),
{ok, #{charger := ChargeState}} = apowers:status(Power).
```

`read_voltage` returns `{ok, Millivolts}` for the **ADC pin**, or `{error, Reason}`.
`voltage_divider` is `{TopOhms, BottomOhms}`: the resistor from the battery to
the ADC pin, then the resistor from the ADC pin to ground. APowers calculates
`BatteryMv = AdcMv * (TopOhms + BottomOhms) / BottomOhms`, rounded to the nearest
integer. The default `{0, 1}` also accepts readers that already return battery
millivolts. `measurements/1` returns `#{battery => #{voltage_mv => BatteryMv,
adc_voltage_mv => AdcMv}}`; the individual measurement returns the inner map.

The optional `read_charging` returns `{ok, low | high | 0 | 1}` or `{error, Reason}`.
The active level defaults to `low`; `high` is also supported. Status reports
`charger => charging | not_charging | unknown`. Without a charging reader, the
state is `unknown`. `raw.charging_pin_level` contains the raw GPIO level.
A charger flag does not establish battery presence or net current: it may
assert even with the battery disconnected. `charger` reports the decoded
controller indication; `battery_current_direction` remains `unknown` in both
flag states. Battery presence and VBUS presence are omitted. Readers run on
demand in the owning process; errors and
invalid readings are returned to the caller, and reader exceptions do not
terminate the monitor. Keep reader calls shorter than the API's call timeout.

The [C3Card pin map](https://github.com/esl/c3card/blob/master/README.md#hardware)
assigns GPIO0 to voltage sense and GPIO1 to the charging flag.
The board-specific [`examples/c3card_power.erl`](examples/c3card_power.erl)
uses the 72 kΩ / 102 kΩ divider from the
[upstream battery helper](https://github.com/esl/c3card/blob/master/src/c3card_battery.erl)
and averages 64 calibrated ADC samples. Include that example module in the
firmware to use its `options/2` helper; the library backend contains no C3Card
wiring or AtomVM ADC setup:

```erlang
{ok, AdcUnit} = esp_adc:init(),
{ok, AdcChannel} = esp_adc:acquire(0, AdcUnit, bit_max, db_12),
ok = gpio:set_pin_mode(1, input),
ok = gpio:set_pin_pull(1, up),
{ok, Power} = apowers:start_link(power, c3card_power:options(AdcUnit, AdcChannel)),
{ok, Battery} = apowers:measurement(Power, battery_voltage),
{ok, Status} = apowers:status(Power).
```

The helper defaults to an active-low charging flag. Upstream documents the
pin but does not specify its polarity; verify it on the board revision and
override `charging_active_level` with a map update if needed. The application
owns the ADC resources: stop `Power`, release `AdcChannel` with
`esp_adc:release_channel/1`, then release `AdcUnit` with `esp_adc:deinit/1`.
Replace the existing `c3card_battery` ADC owner when integrating this helper.
The example's `run/0` samples telemetry and cleans up the ADC resources.
Its flash entrypoint `start/0` keeps the device open and prints live samples
every two seconds. See the [C3Card flash guide](examples/c3card_power.md) for
build, flash, serial-monitor, and restore commands.

The analog backend requires explicit selection and advertises only
`battery_voltage`, with no rails or control features. Charger settings, ADC
configuration, interrupts, sleep, and shutdown return unsupported errors.
SoC estimation is an optional battery policy, described below; percentage is
not advertised as a hardware measurement. The C3Card example has been flashed
and smoke-tested on an ESP32-C3; voltage accuracy, charge-flag polarity, and
cell-specific SoC calibration still need independent validation.

### Voltage-based state of charge

`apowers_battery:estimate_percent/3` selects a curve for the observed state:

```erlang
%% Curves are measured [{Millivolts, Percent}, ...] tables for the cell,
%% charging configuration, temperature, and typical board load.
Profile = #{charging => ChargingCurve, not_charging => NotChargingCurve},
{ok, #{voltage_mv := VoltageMv}} = apowers:measurement(Power, battery_voltage),
{ok, #{charger := ChargeState}} = apowers:status(Power),
SocEstimate = apowers_battery:estimate_percent(VoltageMv, ChargeState, Profile).
```

The result is `{ok, Percent}` or `{error, {battery_curve_unavailable, State}}`
when no matching curve exists. Custom profiles can contain `charging`,
`not_charging`, `discharging`, and `resting` curves. The API never substitutes a
different state: `not_charging` does not establish that the battery is resting
or discharging, and `unknown` always yields an unavailable estimate. Curves
require at least two points with strictly increasing nonnegative millivolts
and nondecreasing integer percentages from 0 to 100. APowers linearly
interpolates between points and clamps to the supplied endpoint percentages;
the endpoints need not be 0% and 100%.

Charging raises terminal voltage and load depresses it, so the same measured
voltage can imply different SoC under different conditions. Separate measured
curves can improve an approximate indication, but voltage plus a charging flag
cannot resolve all states, especially near the constant-voltage charging
plateau. Reaching 4.2 V while charging does not establish full charge; charge
current and termination conditions also matter. See
[Richtek's explanation of voltage-based gauging](https://www.richtek.com/Design%20Support/Technical%20Document/AN024?sc_lang=en).

The built-in `lithium_ion_4v2` profile supplies a rough resting-cell curve only:

```erlang
{ok, 50} = apowers_battery:estimate_percent(3795, resting, lithium_ion_4v2),
{error, {battery_curve_unavailable, charging}} =
    apowers_battery:estimate_percent(4200, charging, lithium_ion_4v2).
```

It is a heuristic, not a characterized C3Card battery model. A resting estimate
requires a cell that has relaxed without charging or significant load;
[Analog Devices describes cell characterization and relaxation](https://www.analog.com/en/resources/design-notes/characterizing-a-lithiumion-li-cell-for-use-with-an-opencircuitvoltage-ocv-based-fuel-gauge.html).
The legacy `estimate_percent/1,2` calls remain available and ignore operating
state; `/2` also accepts an explicit curve. Use `/3` when charging state is known.

### Estimating with a C-rate and charging flag

For a simple approximate indication, call the shared C-rate helper directly:

```erlang
%% 300 mA net battery current / 2000 mAh capacity = 0.15C.
{ok, Percent} = apowers_battery:estimate_percent_at_rate(3800, 0.15, true).
```

The third argument accepts `true` / `false` for `charging` / `not_charging`,
or a state atom from the preceding API. The rate is the nonnegative magnitude
of the assumed net battery current in the observed state. With the default
model, `false` assumes a load of that magnitude; the flag itself does not
establish current or prove the battery is discharging. If charging is 0.15C
but the board load is 0.03C, pass 0.15 when charging and 0.03 when not charging.
A configured charger limit does not establish net battery current, and actual
charging current can taper near full charge.

The helper interpolates voltage within the two surrounding C-rate curves,
then interpolates their percentages in C-rate, rounding to the nearest integer.
It returns an unsupported-rate error outside the supplied range and an
unavailable-curve error for unknown or missing states.

The default `illustrative_lithium_ion_4v2` family is **uncalibrated**. It uses
the existing resting heuristic at 0C and shifts its voltage points by +200 mV
for charging or -200 mV for load at the 1C reference. This shift is an explicit
model assumption, equivalent to 100 mΩ for a 2 Ah cell; C-rate alone cannot
determine it. The family supports 0–1C. Charging percentages cap at 99% as a
display policy, not a measured threshold. These defaults are not characterized
C3Card battery data.

The C3Card example defaults to `c3card_power:run(0.15)` and includes `c_rate`
and `soc_estimate` in its output. Its single rate assumes equal net-current
magnitudes in both flag states. SoC estimates assume a connected battery:
with the battery switch off, voltage at the sense node is not a cell SoC
measurement. A live application with known battery absence should skip the
estimator rather than interpret a clamped 0% as an empty battery. A live
application can select its expected
rate from the flag before calling the helper:

```erlang
{ok, #{voltage_mv := VoltageMv}} = apowers:measurement(Power, battery_voltage),
{ok, #{charger := State}} = apowers:status(Power),
CRate = case State of charging -> 0.15; _ -> 0.03 end,
SocEstimate = apowers_battery:estimate_percent_at_rate(VoltageMv, CRate, State).
```

For measured curves, use `/4`. Each state maps to ordered
`[{CRate, [{Millivolts, Percent}, ...]}, ...]` references; different rates may
have different voltage breakpoints. A single reference supports its exact
rate only. For example, after obtaining measured tables:

```erlang
Profile = #{
    charging => [{0.1, ChargeAt01C}, {0.2, ChargeAt02C}],
    not_charging => [{0.02, LoadAt002C}, {0.05, LoadAt005C}]
},
SocEstimate = apowers_battery:estimate_percent_at_rate(VoltageMv, CRate, State, Profile).
```

`c3card_power:run(CRate, Profile)` passes a custom family through to the helper.

## Capability-driven use

`apowers:capabilities/1` describes the active model's rails, allowed voltages,
charger settings, ADC channels, measurements, interrupts, and feature atoms.
Use it instead of branching only on the model name:

```erlang
{ok, ChargerCaps} = apowers:capability(Pmic, charger),
AllowedCurrents = maps:get(current_ma, ChargerCaps),
true = lists:member(100, AllowedCurrents),
ok = apowers:configure_charger(Pmic, #{current_ma => 100}).
```

Feature-only capabilities return `{ok, true}` when present:

```erlang
case apowers:capability(Pmic, coulomb_counter) of
    {ok, true} -> read_counter(Pmic);
    {error, {unsupported, coulomb_counter}} -> unsupported
end.
```

## API overview

| Area | Read | Configure or act |
| --- | --- | --- |
| Device | `model/1`, `probe/1`, `capabilities/1`, `capability/2` | `start_link/1,2`, `stop/1` |
| Status | `status/1` | — |
| Rails | `rails/1`, `rail/2`, `protected_rails/1` | `configure_rails/2`, `set_protected_rails/2` |
| Charger | `charger/1` | `configure_charger/2` |
| VBUS input | `vbus/1` | `configure_vbus/2` |
| ADC | `adc/1`, `measurements/1`, `measurement/2` | `configure_adc/2` |
| Power policy | `power_config/1` | `configure_power/2`, `sleep/1`, `shutdown/1`, `reset/1`, `wakeup/1`, `disable_sleep/1` |
| Power key | `power_key_policy/1` | `configure_power_key/2` |
| Charging LED | `charging_led/1` | `configure_charging_led/2` |
| Timer | `timer/1` | `configure_timer/2`, `clear_timer_flag/1` |
| Backup charger | `backup_charger/1` | `configure_backup_charger/2` |
| BATFET | `batfet/1` | `configure_batfet/2` |
| Watchdog | `watchdog/1` | `configure_watchdog/2`, `feed_watchdog/1` |
| Faults | `faults/1` | — |
| USB OTG boost | `otg/1` | `configure_otg/2` |
| Input optimizer | `input_current_optimizer/1` | `configure_input_current_optimizer/2`, `run_input_current_optimizer/1`, `force_input_detection/1` |
| PumpX input pulses | `pumpx/1` | `configure_pumpx/2`, `run_pumpx/2` |
| Battery thresholds | `battery_thresholds/1` | `configure_battery_thresholds/2` |
| DCDC policy | `dcdc_policy/1` | `configure_dcdc_policy/2` |
| GPIO | `gpio/2`, `gpio_adc/2` | `configure_gpio/3`, `set_gpio_output/3` |
| PWM | `pwm/2` | `configure_pwm/3` |
| Scratch buffer | `scratch_buffer/1`, `read_scratch_buffer/3` | `write_scratch_buffer/3` |
| Charge counter | `coulomb_counter/1` | `set_coulomb_counter_state/2`, `clear_coulomb_counter/1` |
| Interrupts | `interrupt_status/1` | `enable_interrupts/2`, `disable_interrupts/2`, `clear_interrupts/1` |

All calls return `ok`, `{ok, Value}`, or `{error, Reason}`. Configuration maps
reject unknown keys and invalid values before applying them.

If a transport error interrupts an ordered multi-register update, APowers does
not guess that rollback is safe. It reports the completed and failed actions so
the caller can read the affected state and decide how to recover:

```erlang
{error, {configuration_incomplete, rails, #{
    completed := CompletedActions,
    failed := FailedAction,
    reason := TransportReason
}}} = apowers:configure_rails(Pmic, RailConfig).
```

## Rails and charging safety

```erlang
ok = apowers:configure_rails(Pmic, #{
    dcdc1 => #{voltage_mv => 3300, enabled => true},
    ldo2 => #{voltage_mv => 3300, enabled => true},
    dcdc2 => #{enabled => false}
}).
```

The whole rail map is validated before the first write. Requested disables are
applied first, followed by modes, voltages, and then requested enables.
Protected rails reject ordinary disable requests.

Rails that advertise `modes` accept a `mode` option. For example, AXP202 LDO3
can explicitly select VBUS pass-through without inventing a voltage setting:

```erlang
ok = apowers:configure_rails(Pmic, #{
    ldo3 => #{mode => passthrough, enabled => true}
}).
```

DCDC rails that advertise `work_modes` accept `work_mode => automatic | pwm`.
This covers AXP192 DCDC1-3, AXP202 DCDC2-3, and AXP2101 DCDC1-4. AXP192 DCDC2
also exposes a nested `voltage_ramp` configuration with `enabled` and an exact
`microvolts_per_microsecond` value from its capability. AXP2101 DCDC2 and
DCDC3 expose the same nested configuration with `enabled`; their shared ramp
step is selected through the global DCDC policy. AXP202 does not advertise
voltage-ramp control because XPowersLib leaves that path unimplemented for the
device.

AXP2101 exposes global converter behavior through `dcdc_policy/1` and
`configure_dcdc_policy/2`. Its capability advertises the exact allowed values
for the DVM ramp step and under-voltage debounce time. The policy also controls
forced continuous-conduction mode, global output discharge, high-voltage
shutdown, and the 85% under-voltage shutdown for each DCDC rail:

```erlang
ok = apowers:configure_dcdc_policy(Pmic, #{
    voltage_ramp_step_nanoseconds => 15625,
    output_discharge_enabled => true,
    over_voltage_shutdown_enabled => true,
    under_voltage_shutdown => #{dcdc1 => true, dcdc3 => true},
    under_voltage_debounce_microseconds => 120
}).
```

Output discharge applies to the DCDC, LDO, and switch outputs as a group.
Voltage-fault shutdown settings can power the PMIC off; validate them on the
target board before enabling them in a product. A multi-register policy update
reports `configuration_incomplete` if transport failure leaves only part of it
applied.

Charger changes are validated and applied with charging temporarily disabled.
The AXP192/AXP202 4.36 V target and AXP2101 4.35/4.40 V targets require
`allow_unsafe_high_voltage => true` in the same request. Use that escape hatch
only with a cell explicitly rated for the requested voltage.

Power-key timing is expressed in milliseconds and must be selected from the
active model's `power_key` capability. AXP192 and AXP202 additionally expose
`long_press_power_off_enabled`; AXP2101 does not advertise or accept that
option.

AXP2101 charger configuration additionally exposes
`thermal_regulation_celsius` (60, 80, 100, or 120 C) and `vsys_dpm_mv`
(4.1-4.8 V in 100 mV steps). When the thermal threshold is reached, the PMIC
reduces charging current. VSYS-DPM determines the linear charger's minimum
system-voltage regulation target. Both values are advertised by the model's
`charger` capability and are programmed with charging temporarily disabled.

The charging LED uses the common modes `charger`, `off`, `blink_1hz`,
`blink_4hz`, and `on`. In `charger` mode the PMIC controls the indicator from
its charging state; the remaining modes are manual overrides.

AXP192 and AXP202 expose a one-minute-resolution timer from 1 to 127 minutes.
Use `timeout_minutes => disabled` to stop it; the latched timeout indication is
reported separately as `expired` and cleared with `clear_timer_flag/1`.

Their backup-battery charger supports 2.5, 3.0, 3.1, and 3.6 V targets and
50, 100, 200, or 400 microamps. AXP2101 exposes its button-battery charger
through the same API, with 2.6-3.3 V targets in 100 mV steps and no configurable
current. Query the active model's `backup_charger` capability rather than
assuming fields are shared. Enable either charger only for a rechargeable
backup cell whose chemistry is rated for the configured voltage and current;
never charge a primary coin cell.

AXP192 provides 6 bytes and AXP202 provides 12 bytes of PMIC-retained scratch
storage. Offset reads and writes are bounds-checked before access. A
multi-byte write interrupted by the transport returns
`configuration_incomplete` with the byte offsets that completed.

## AXP192 GPIO and PWM

AXP192 exposes six multifunction pins. Query the `gpio` and `pwm`
capabilities before using them; AXP202 and AXP2101 currently report these APIs
as unsupported. GPIO0-2 support optional input pull-downs, GPIO0-3 support ADC,
and GPIO1-2 can produce PWM.

GPIO outputs are open-drain. APowers therefore names the two output states
`low` and `high_impedance` instead of implying that the PMIC can actively drive
the pin high:

```erlang
ok = apowers:configure_gpio(Pmic, gpio4, #{
    mode => open_drain,
    output => high_impedance
}),
ok = apowers:set_gpio_output(Pmic, gpio4, low),
{ok, #{input_level := Level, output := low}} = apowers:gpio(Pmic, gpio4).
```

GPIO ADC ranges use explicit microvolt bounds. Configuring ADC mode enables the
pin's ADC channel; selecting input, open-drain, or PWM mode disables that
channel. ADC results contain integer raw counts and microvolts:

```erlang
ok = apowers:configure_gpio(Pmic, gpio3, #{
    mode => adc,
    input_range_microvolts => {0, 2047500}
}),
{ok, #{raw := Raw, microvolts := Microvolts}} = apowers:gpio_adc(Pmic, gpio3).
```

PWM setup uses meaningful timing units instead of the datasheet's X/Y names.
The source clock is 2.25 MHz, divided by `clock_divider` and `period_ticks`;
`active_ticks` must be between zero and the selected period. `pwm/2` reports
the rounded frequency in hertz and duty in parts per thousand.

```erlang
ok = apowers:configure_pwm(Pmic, gpio1, #{
    clock_divider => 10,
    period_ticks => 100,
    active_ticks => 25
}).
```

These are shared-function pins. Configuring GPIO0 displaces the `ldoio` rail,
GPIO3 or GPIO4 displaces external-charge control, and GPIO5 displaces `N_RSTO`.
The capability map exposes those relationships under `shared_with`. PWM on
GPIO1 or GPIO2 drives its high level from VINT; follow the board and PMIC
electrical limits, including the datasheet restriction on low-value pull-downs.

## AXP2101 BATFET

`batfet/1` reports the live BAT-to-VSYS connection as `connected` or
`disconnected`. That state is controlled autonomously by the PMIC. The writable
AXP2101 option has narrower semantics: it selects whether BATFET remains enabled
after power-off when battery is the only supply.

```erlang
{ok, #{connection := Connection}} = apowers:batfet(Pmic),
ok = apowers:configure_batfet(Pmic, #{
    power_off_on_battery_enabled => true
}).
```

Changing this option can alter whether a battery-powered board truly isolates
its system rail after shutdown. Validate the intended behavior on the target
hardware before relying on it for shipping or low-power operation.

## AXP2101 watchdog

The watchdog supports timeouts from 1 to 128 seconds and four expiry actions,
from an interrupt alone through system reset and output power-cycling. Query
the `watchdog` capability for the exact accepted atoms.

```erlang
ok = apowers:configure_watchdog(Pmic, #{
    timeout_seconds => 8,
    action => interrupt_and_system_reset,
    enabled => true
}),
ok = apowers:feed_watchdog(Pmic).
```

When enabling and changing settings together, APowers writes the timeout and
action before enabling the watchdog. Disabling is performed first. Enabling the
watchdog does not implicitly change the PMIC interrupt mask; use
`enable_interrupts/2` with `watchdog_expired` when an IRQ pin signal is needed.
Reset and output-power-cycle actions can interrupt the running system, so test
the recovery path on the target board before enabling them.

AXP2101 additionally supports `reset/1`, software `wakeup/1`, and
`disable_sleep/1`. Its standby indication is exposed through
`status/1` as `battery_current_direction => idle`; it is a read-only hardware
state, not a command. `reset/1` power-cycles the PMIC system and related
registers, so a successful transport write may terminate the calling runtime
before it receives a reply. Treat reset, sleep, wake-up, and shutdown as
hardware-validated integration paths rather than ordinary configuration calls.

AXP2101 low-battery policy uses fuel-gauge percentages. The warning threshold
accepts 5-20%, and the shutdown threshold accepts 0-15%. Both fields share one
register; changing either through `configure_battery_thresholds/2` preserves
the other. APowers requires the warning threshold to remain above the shutdown
threshold.

```erlang
ok = apowers:configure_battery_thresholds(Pmic, #{
    warning_percent => 15,
    shutdown_percent => 5
}).
```

Choose enough margin between warning and shutdown for the application to save
state and stop high-current work before power is removed.

## BQ25896 charger and power path

The BQ25896 backend identifies the part from `REG14` at I2C address `0x6B`.
Startup only reads that register. It does not alter the autonomous charger
defaults, watchdog, ADC, BATFET, or input limits.

```erlang
{ok, Pmic} = apowers:start_link(#{
    i2c => I2C,
    model => bq25896,
    address => 16#6B
}).
```

The charger exposes exact hardware steps: fast-charge current is 0-3008 mA in
64 mA steps and target voltage is 3840-4608 mV in 16 mV steps. Targets above
4208 mV require `allow_unsafe_high_voltage => true`; only use that opt-in for a
cell explicitly rated for the requested voltage.

```erlang
ok = apowers:configure_charger(Pmic, #{
    enabled => true,
    current_ma => 960,
    target_mv => 4112,
    precharge_current_ma => 128,
    termination_current_ma => 64,
    safety_timer_enabled => true,
    fast_charge_timeout_hours => 8
}),
ok = apowers:configure_vbus(Pmic, #{
    current_limit_ma => 900,
    voltage_limit_mv => 4400
}),
ok = apowers:configure_adc(Pmic, #{conversion_mode => continuous}).
```

`measurements/1` reports battery, system, and VBUS voltage, charging current,
and the TS-pin percentage. The charging-current ADC retains its previous value
when charging stops, so APowers includes `charge_current_valid` and
`charge_state`; do not treat the current as live when validity is false. The
BQ25896 does not measure discharge current or battery temperature directly;
APowers does not invent either value.

The input-current optimizer can be enabled and started explicitly. Its result
includes the effective input-current limit and both DPM flags:

```erlang
ok = apowers:configure_input_current_optimizer(Pmic, #{enabled => true}),
ok = apowers:run_input_current_optimizer(Pmic),
{ok, Optimizer} = apowers:input_current_optimizer(Pmic).
```

OTG boost configuration validates voltage, current, frequency, and PFM mode.
It also exposes the boost-mode hot and cold NTC thresholds in integer
millipercent. Charging and OTG cannot be enabled together through APowers, and
OTG cannot be enabled while VBUS is present. Disable charging and unplug VBUS
first. `faults/1` deliberately reads `REG0C` twice and
returns both `latched` and `current` faults because the first datasheet-defined
read releases historical fault state. Do not use it as a side-effect-free poll.

PumpX current-pulse control is explicit: enable it with
`configure_pumpx/2`, then request one `up` or `down` pulse through
`run_pumpx/2`. Whether the attached adapter honors those pulses is external to
the charger IC.

`shutdown/1` sets `BATFET_DIS`, matching the PocketOS driver and entering ship
mode. A successful write may remove power before the caller receives its
reply. While the controller remains powered from VBUS,
`configure_batfet/2` can explicitly reconnect the battery with
`#{connection => connected}`. Board-specific QON, VBUS, or power-button wiring
determines recovery after power has actually been removed.

## BQ27220 fuel gauge

The BQ27220 is a single-cell CEDV fuel gauge, not a charger. Its fixed I2C
address is `0x55`. Boards such as the LilyGo T5 S3 pair it with a BQ25896 at
`0x6B`; start one APowers process for each device on the shared bus. Neither
process writes the other device. The gauge's recommended charge voltage and
current are readings, not commands applied to the charger.

```erlang
{ok, Gauge} = apowers:start_link(#{
    i2c => I2C,
    model => bq27220,
    address => 16#55
}),
{ok, Charger} = apowers:start_link(#{
    i2c => I2C,
    model => bq25896,
    address => 16#6B
}).
```

Startup only reads the active subcommand at `ManufacturerAccessControl()`
(`0x3E`) and the first response word at `MACData()` (`0x40`). Automatic discovery
requires subcommand `0x0001` followed by device type `0x0220` to already be
latched. This is not guaranteed after reset or another subcommand. Use explicit
`model => bq27220` on a known board: it checks communication but trusts the
caller's model selection when identity cannot be verified. `probe/1` reports
`identity => verified` for the expected response, otherwise `identity =>
unverified` with `active_subcommand` and `response_word`. An unverified result
does not establish that the responding device is a BQ27220. APowers never issues
an identification subcommand, unseals the gauge, or programs data memory.

`measurements/1` reports voltage, state of charge, state of health, capacities,
cycle count, and temperature. Both TI and APowers use positive charging and
negative discharging current. `current_raw` is signed mA; `net_current_ua`
preserves that sign in microamps, as does the average-current reading.
`65535` time-to-empty or time-to-full becomes `unavailable`; `65535` recommended
charge voltage or current becomes `maximum`, meaning the charger's maximum,
not a literal mV or mA value. `status/1` uses
`BatteryStatus()`: absent when `BATTPRES` is clear, `discharging` only when
`DSG` is set, and `not_discharging` otherwise. A clear `DSG` bit does not prove
the cell is charging.

Do not merge the BQ25896 charging-current ADC into the gauge result. That ADC
measures charge current only and can retain a stale value after charging stops.

## IP5306 charger and boost controller

This backend requires the customized **IP5306_I2C** variant; the standard IP5306
does not support I2C. Select `model => ip5306` explicitly. The 7-bit address is
`0x75` (the register document's `0xEA`/`0xEB` are the write/read address bytes).
No chip-ID register is documented, so IP5306 is excluded from automatic
discovery, including discovery with an explicit address.

```erlang
{ok, Power} = apowers:start_link(#{i2c => I2C, model => ip5306}),
{ok, #{identity := unverified}} = apowers:probe(Power),
{ok, Status} = apowers:status(Power),
ok = apowers:configure_power(Power, #{boost_keep_on_enabled => true}).
```

Startup only reads `SYS_CTL0` (`0x00`). A successful read verifies communication,
not chip identity; the caller is responsible for selecting the correct device.
Startup never enables boost, charging, or keep-on mode. Reads use individual
register transactions, and all writes preserve reserved and unrelated bits.

`status/1` reports `charger => charging | full | not_charging`, `full_charge`,
and `output_load => light | heavy`, from `0x70[3]`, `0x71[3]`, and `0x72[2]`.
The full flag has an unspecified reset value; `charger => full` requires both
the charge indication and full flag. These flags do not establish battery
presence, VBUS presence, or net battery current; current direction stays
`unknown`. Raw status bytes are retained in `raw`.

`charger/1` and `configure_charger/2` expose only the boolean `enabled` flag.
Enabling charging leaves existing current and voltage settings untouched;
verify those settings and the board's battery compatibility before enabling.
`power_config/1` and `configure_power/2` expose only the boolean
`boost_keep_on_enabled` policy. Clearing keep-on permits automatic power
management; it is **not** an immediate shutdown command and may allow a
lightly loaded board to power off. Validate recovery on the exact board.

No voltage/current ADC is available, and the undocumented `0x78` LED-level
register is not exposed as battery percentage. `measurements/1` and `rails/1`
return empty maps. Charge current/voltage settings, OTG, interrupts, sleep,
and shutdown are deliberately unsupported. The dashboard example supports
IP5306 selection, charge/full/load status, charger enable, and guarded boost
keep-on control; see its [configuration and safety notes](dashboard_example/README.md).

## SY6970 charger and power path

The SY6970 backend identifies device configuration `001` in `REG14` at I2C
address `0x6A`. Startup only reads the identity register and does not change
the autonomous charger, watchdog, ADC, BATFET, or input policy.

```erlang
{ok, Pmic} = apowers:start_link(#{
    i2c => I2C,
    model => sy6970,
    address => 16#6A
}).
```

SY6970 fast-charge current is encoded from 0-5056 mA in 64 mA steps. Charge
target voltage uses the same 3840-4608 mV range as BQ25896; APowers likewise
requires `allow_unsafe_high_voltage => true` above 4208 mV. The register range
does not prove that a board, cell, connector, or thermal design can safely
handle the selected current.

The VBUS policy exposes SY6970's HVDCP handshake and requested range:

```erlang
ok = apowers:configure_vbus(Pmic, #{
    current_limit_ma => 900,
    high_voltage_detection_enabled => true,
    requested_high_voltage_mv => 9000
}),
{ok, #{input_source := Source}} = apowers:vbus(Pmic).
```

Enabling HVDCP can request a voltage above 5 V. Only enable it when every
upstream and downstream component is rated for the requested voltage. The
unified input-current-optimizer API maps to SY6970 AICL and reports
`algorithm => adaptive_input_current_limit`.

SY6970 OTG supports all eight current-limit codes through 2450 mA and has no
writable PFM option. Its boost-temperature thresholds differ from BQ25896 and
are exposed in integer millipercent. APowers rejects OTG enable while charging
or while VBUS is present. ADC validity, fault-read side effects, PumpX, BATFET,
watchdog, reset, and ship-mode behavior follow the same API rules described in
the BQ25896 section.

## Charge counter

The AXP192 and AXP202 provide a hardware coulomb counter. APowers reports the
signed accumulated result as integer microamp-hours and retains the raw
register counts for diagnostics:

```erlang
case apowers:capability(Pmic, coulomb_counter) of
    {ok, true} ->
        ok = apowers:set_coulomb_counter_state(Pmic, running),
        {ok, Counter} = apowers:coulomb_counter(Pmic),
        NetMicroampHours = maps:get(net_microamp_hours, Counter),
        CounterState = maps:get(state, Counter),
        {NetMicroampHours, CounterState};
    {error, {unsupported, coulomb_counter}} ->
        unsupported
end.
```

`charge_raw`, `discharge_raw`, and `net_raw` are chip counts, not current or
capacity. `clear_coulomb_counter/1` irreversibly resets the accumulated counts.
The AXP2101 has a fuel-gauge percentage but does not expose this counter.

## Interrupts

Interrupts use model-independent event atoms where the hardware permits it.
Query the supported list before enabling optional events:

```erlang
{ok, SupportedEvents} = apowers:capability(Pmic, interrupts),
WantedEvents = [
    Event
    || Event <- [vbus_inserted, battery_removed],
       lists:member(Event, SupportedEvents)
],
ok = apowers:enable_interrupts(Pmic, WantedEvents),

{ok, PendingEvents} = apowers:interrupt_status(Pmic),
ok = apowers:clear_interrupts(Pmic).
```

Reading interrupt status does not acknowledge it. Clearing acknowledges all
currently latched events using the chip's write-one-to-clear registers.

## Units and returned data

Converted values are integers:

- voltage: millivolts (`*_mv`)
- TS-pin voltage: microvolts (`microvolts`)
- current: microamps (`*_ua`)
- temperature: millicelsius (`millicelsius`)
- accumulated charge: microamp-hours (`*_microamp_hours`)

Raw status, ADC, and counter values remain in returned maps for diagnostics.
Callers should treat keys not documented as converted units as diagnostic data
that may vary between models.

## Optional helpers

- `apowers_tbeam:configure/1` applies the AXP192 LilyGO/TTGO T-Beam rail policy.
- `apowers_battery:estimate_percent/3` selects a state-specific voltage-to-SoC
  curve. Legacy `/1,2` calls ignore operating state and provide a deliberately
  approximate resting-cell heuristic or interpolate a caller-supplied curve.

## Custom transports

AtomVM I2C is used with the `i2c` start option. A host or test transport can
implement `apowers_transport` and be supplied explicitly:

```erlang
{ok, Pmic} = apowers:start_link(#{
    transport => my_transport,
    handle => Handle,
    model => axp202
}).
```

Transport errors are retried twice by default with a 2 ms delay. Configure
those values with `retries` and `retry_delay_ms`.

## Model-selective builds

All backends are compiled by default. Resource-constrained firmware can select
one or more without changing the public API:

```shell
rebar3 clean
APOWERS_MODELS=axp192 rebar3 compile
APOWERS_MODELS=axp192 mix deps.compile apowers --force
```

The accepted values are `axp192`, `axp202`, `axp2101`, `bq25896`, `bq27220`,
`ip5306`, `sy6970`, and `analog`; comma-separated combinations are supported. Board-specific C3Card
setup stays in `examples/`. AXP192 and AXP202 builds
also include their shared AXP19x register implementation. SY6970 builds include
the register-compatible BQ25896 engine used for common operations. Clean before
changing the selection (with `APOWERS_MODELS` unset so previously included
backends are removed), and start a subset build with an explicit `model` rather
than `auto`.

## Development

```shell
rebar3 fmt --write
rebar3 compile
rebar3 eunit
rebar3 edoc
```

The project pins erlfmt 1.8.0; use `rebar3 fmt --check` to verify formatting
without changing files. The register tests use an in-memory transport and do
not require PMIC hardware. The CI configuration targets Erlang/OTP 27. The
current local validation baseline is Erlang/OTP 29, rebar3 3.27.0, Elixir
1.20.0, and AtomVM `v0.7.0-alpha.1-288-gc5902e6f4`.

## Provenance

Register definitions and behavior were cross-checked against
[XPowersLib](https://github.com/lewisxhe/XPowersLib), locally at revision
`v0.3.3-11-gd699758`. APowers is an independent Erlang implementation and is
not an official X-Powers or XPowersLib project.

The BQ25896 backend was cross-checked against Texas Instruments data sheet
SLUSC76C (Revision C) and the PocketOS `bq25896_driver.erl` ship-mode sequence.
The BQ27220 backend was cross-checked against technical reference manual
SLUUBD4A (revised November 2022). APowers is not affiliated with or endorsed
by Texas Instruments.

The SY6970 backend was cross-checked against the Silergy SY6970 data sheet
Revision 0.1 (2019) and XPowersLib's `PowersSY6970.hpp`. APowers is not
affiliated with or endorsed by Silergy.

The IP5306 backend was cross-checked against Injoinic's
[`IIC_IP5306_REG_V1.4` register document](https://raw.githubusercontent.com/m5stack/M5-Schematic/master/Core/IIC_IP5306_REG_V1.4.pdf),
hosted by M5Stack. APowers is not affiliated with or endorsed by Injoinic.

## License

MIT
