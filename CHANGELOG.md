# Changelog

## Unreleased

- Support IP5306 in the dashboard example, with charging disabled at setup,
  charge/full/load telemetry, and a guarded boost keep-on control. Hide
  unsupported charge settings and software cutoff controls.

- Add an explicit-only IP5306_I2C backend at `0x75`, with unverified identity,
  read-only startup, charging/full/load status, charger enable, and boost
  keep-on policy. Leave undocumented percentage, ADC, sleep, and shutdown
  unsupported; support `ip5306` in both model-selective build systems.

- Make the AtomVM dashboard example configurable for the AXP202, AXP2101,
  BQ25896, BQ27220, and SY6970 as well as the default AXP192 T-Beam. Select the
  model, board profile, I2C pins, address, sampling interval, and HTTP port at
  compile time, serve a model-neutral `/api/telemetry` endpoint, and render or
  hide controls, rails, and feature cards from the active capabilities.

- Add a read-only BQ27220 fuel-gauge backend at I2C `0x55`. It reports CEDV
  state of charge, signed pack current, capacity, and temperature, and can run
  beside a separate BQ25896 charger process without writing that charger.

- Add a read-only analog battery backend with the unified measurement and status
  APIs, voltage-divider scaling, optional configurable-polarity charging flags,
  and an AtomVM C3Card example containing board-specific setup and configurable
  illustrative SoC estimates from the shared C-rate helper.
- Add validated custom voltage-to-SoC curves and state-specific estimation in
  `apowers_battery:estimate_percent/3`. Missing charging, discharging, or
  not-charging curves return an unavailable estimate instead of using the
  resting-cell heuristic.
- Add `apowers_battery:estimate_percent_at_rate/3,4` for voltage, C-rate, and
  charging state. Interpolate state-specific curve families, with an explicitly
  illustrative default and support for measured custom families. Configure the
  C3Card example with a C-rate such as `c3card_power:run(0.15)`.
- Add a flashable C3Card entrypoint with live serial telemetry every two seconds
  and record an ESP32-C3 hardware smoke test and flash/restore instructions.
- Keep analog battery-current direction unknown even with an asserted charge
  flag, since it cannot establish battery presence or net current. Document the
  C3Card battery-switch-off observation and the estimator's presence assumption.

- Add an SY6970 charger and power-path backend with charger and VBUS policy,
  HVDCP negotiation, AICL, ADC telemetry, OTG, PumpX, BATFET, watchdog, fault,
  reset, and ship-mode controls.

- Add a BQ25896 charger and power-path backend with charger and VBUS policy,
  ADC telemetry, battery-load, BATFET and watchdog controls, OTG boost,
  input-current optimization, PumpX pulses, fault reporting, register reset,
  and ship-mode shutdown.
- Make automatic backend discovery use each backend's own probe register and
  candidate I2C address, allowing non-X-Powers devices at `0x6B`.

- Add explicit AXP202 LDO3 regulated and VBUS pass-through modes.
- Stop advertising the undocumented AXP2101 general-purpose ADC path as a
  supported channel.
- Add AXP192 LDOIO readback, voltage, and enable controls.
- Add sleep control for AXP192 and AXP202.
- Expose the AXP192/AXP202 TS-pin ADC result in raw counts and microvolts.
- Standardize partial-write errors for rail, charger, ADC, and power-policy
  configuration.
- Add a capability-driven power-key timing and long-press policy API.
- Add unified charging-LED automatic and manual modes.
- Add AXP192/AXP202 timer control, timeout acknowledgement, and backup-battery
  charger configuration.
- Add AXP192/AXP202 DCDC automatic/PWM work modes and AXP192 DCDC2 voltage-ramp
  control.
- Add bounds-checked AXP192/AXP202 scratch-buffer reads and writes with partial
  failure reporting.
- Add capability-driven AXP192 GPIO input, open-drain output, ADC, and PWM
  controls with explicit shared-pin ownership and partial-failure reporting.
- Add AXP2101 BATFET connection-state readback and its power-off-on-battery
  policy control, correcting the previous inverted status interpretation.
- Add AXP2101 watchdog readback, ordered timeout/action configuration, explicit
  enable/disable, and feed support.
- Add AXP2101 reset, wake-up, sleep-disable, and explicit standby-state
  documentation.
- Add AXP2101 low-battery warning and shutdown percentage thresholds.
- Extend the unified backup-charger API to the AXP2101 button-battery charger.
- Add AXP2101 charger thermal-regulation and VSYS-DPM configuration.
- Add AXP2101 DCDC work modes, DVM ramp enable and step selection, global output
  discharge, and over/under-voltage shutdown policy.
- Add an AtomVM/Elixir AXP192 T-Beam dashboard example with Wi-Fi, JSON
  telemetry, charger automation, and a capability-driven feature lab covering
  power policy, converters, ADC, interrupts, GPIO/PWM, timer, backup charger,
  scratch storage, and guarded power actions.

## 0.1.0

- Initial standalone library.
- Unified process API for AXP192, AXP202, and AXP2101.
- Runtime model detection and capability discovery.
- Safe multi-rail, charger, VBUS, ADC, interrupt, and power configuration.
- Coulomb counter support on AXP192 and AXP202.
- Fuel-gauge telemetry and sleep support on AXP2101.
- Optional T-Beam board profile and voltage-based battery estimate.
