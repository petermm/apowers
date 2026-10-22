# APowers roadmap

This roadmap tracks missing hardware support and the work needed before a
stable 1.0 release. A device feature is complete only when its capability is
reported accurately, invalid requests are rejected before the first write,
register-level tests cover it, and the public documentation describes it.

## P0 - capability and core-function parity

- [x] Make AXP202 LDO3 `ldo` and `passthrough` modes explicitly configurable.
- [x] Stop advertising the undocumented AXP2101 general-purpose ADC path as a
  supported channel.
- [x] Add the AXP192 LDOIO rail, including readback, voltage validation, and
  enable/disable control.
- [x] Add sleep control for AXP192 and AXP202.
- [x] Expose the AXP192/AXP202 TS-pin ADC result with raw and converted units.
- [x] Define and test partial-write error reporting for multi-register rail,
  charger, ADC, and power-policy updates.

## P0 - hardware validation

- [ ] Validate the full AXP192 API on a LilyGO/TTGO T-Beam, including measured
  rail voltages, charging limits, interrupts, the charge counter, and sleep.
- [ ] Add equivalent hardware-in-the-loop coverage for AXP202.
- [ ] Add equivalent hardware-in-the-loop coverage for AXP2101.
- [ ] Add hardware-in-the-loop coverage for BQ25896 charging, VBUS limits,
  telemetry, OTG, watchdog, fault reporting, reset, and ship mode.
- [ ] Add hardware-in-the-loop coverage for BQ27220 voltage, signed current,
  state of charge, and a board that pairs it with a BQ25896.
- [ ] Add hardware-in-the-loop coverage for SY6970 charging, HVDCP, AICL,
  telemetry, OTG, watchdog, fault reporting, reset, and ship mode.
- [ ] Validate C3Card analog voltage scaling and charge-flag polarity. Record
  the cell model and characterize charging/not-charging SoC curves for the
  actual charger settings, temperatures, and board loads.
- [ ] Record board, battery, power-supply, firmware, and measurement-tool
  details with every hardware result.

Sleep, reset, shutdown, BATFET, and fuel-gauge programming must not be marked
complete from an in-memory register test alone.

## P1 - common power-management controls

- [x] Add a capability-driven power-key policy API for press timing and
  long-press behavior.
- [x] Add charging-LED mode control.
- [x] Add the AXP192/AXP202 timer and timer-flag controls.
- [x] Add the AXP192/AXP202 backup-battery charger.
- [x] Add DCDC PWM/automatic work modes and supported VRC/DVM controls.
- [x] Add AXP192/AXP202 scratch data-buffer access with strict size bounds.
- [x] Add AXP192 GPIO input, output, ADC, and PWM support. GPIO ADC readings
  belong here because selecting ADC mode changes pin configuration.

## P1 - AXP2101 controls

- [x] Add BATFET state and power-off-on-battery policy control.
- [x] Add watchdog enable, feed, timeout, and action configuration.
- [x] Add reset, standby readback, wakeup, and sleep-disable operations.
- [x] Add low-battery warning and shutdown thresholds.
- [x] Add button-battery charger configuration through the unified backup
  charger API.
- [x] Add charger thermal and VSYS-DPM configuration.
- [x] Add DCDC work modes, DVM ramp, discharge, and voltage-fault policy.

## P2 - advanced AXP2101 support

- [ ] Add fast power-on and rail-sequencing controls.
- [ ] Add PWR_OK timing and output behavior.
- [ ] Add frequency-spread and compensation controls.
- [ ] Add calibrated TS/NTC temperature conversion as an optional helper.
- [ ] Design guarded fuel-gauge reset and 128-byte battery-model programming.
  These operations require explicit opt-in and hardware recovery tests.

## P2 - additional devices

- [x] Refactor backend discovery so each backend owns its probe registers and
  candidate addresses instead of assuming chip ID register `0x03`.
- [x] Add an SY6970 charger and power-path backend.
- [x] Add a BQ25896 charger and power-path backend.
- [x] Add a read-only BQ27220 fuel-gauge backend that can run beside a separate
  BQ25896 charger process.
- [ ] Add an HUSB238 USB-PD sink-controller backend.
- [ ] Keep device-family capabilities separate; do not force charger or USB-PD
  controllers into PMIC rail concepts they do not implement.

## Quality and release readiness

- [ ] Add Dialyzer to CI and define concrete public return-map types.
- [ ] Test every supported `APOWERS_MODELS` selection in CI.
- [ ] Add an AtomVM compile/package smoke test and runnable examples for each
  PMIC model.
- [ ] Add encode/decode boundary tests for every voltage and current range.
- [ ] Add fault-injection tests for every multi-register operation.
- [ ] Publish generated API documentation.
- [ ] Complete Hex metadata, source links, and package validation.
- [ ] Document the compatibility policy and requirements for a 1.0 release.

## Non-goals

- Public unrestricted raw-register reads and writes.
- Silent fallback values for unsupported hardware features.
- Automatic rail or charger changes during device startup.
- Claiming hardware support based only on register-emulation tests.
