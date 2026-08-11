# Changelog

## Unreleased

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
