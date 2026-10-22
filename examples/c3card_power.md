# C3Card live battery monitor

`c3card_power:start/0` is the AtomVM flash entrypoint. It keeps the ADC and
APowers process open and prints battery voltage, GPIO1 charging status, and
an illustrative SoC estimate every two seconds. The default assumed net rate
is 0.15C. Change `start/0` or call `start(CRate)` to choose another rate.
`run/0,1,2` remain available for a single sample with resource cleanup.

The board setup uses GPIO0 with 12 dB ADC attenuation, a 72 kΩ / 102 kΩ divider,
and GPIO1 as an input with a pull-up. The charge flag defaults to active-low.
Current is assumed, not measured. The C-rate should describe net charging
current when charging and net load current otherwise; these may differ.
SoC estimates assume the battery is connected. The status pin indicates the
charger controller's state, not measured battery current or battery presence.

## Build

Use an Erlang/OTP 26 compiler for compatibility with the tested AtomVM firmware.
Have `erlc`, [packbeam](https://github.com/atomvm/atomvm_packbeam), `esptool`, and
Python with `pyserial` installed. Run these commands from the repository root:

```sh
mkdir -p _build/c3card/ebin
erlc -Werror +debug_info -o _build/c3card/ebin src/apowers_backend.erl src/apowers_transport.erl
erlc -Werror +debug_info -pa _build/c3card/ebin -o _build/c3card/ebin src/*.erl backends/analog/src/*.erl examples/c3card_power.erl
packbeam create --start c3card_power _build/c3card/c3card_power.avm _build/c3card/ebin/*.beam
```

The application uses the libraries in the board's existing `boot.avm`; it does
not bundle or replace the VM.

## Flash and monitor

The tested board's partition table places `main.avm` at `0x250000`, with size
`0x100000`. Use the application offset from the actual board's partition table
if it differs. Close any other serial connection before accessing the port.

```sh
test -e _build/c3card/main-before.bin || esptool --port /dev/cu.usbmodem1101 --baud 460800 --after no-reset read-flash 0x250000 0x100000 _build/c3card/main-before.bin
esptool --port /dev/cu.usbmodem1101 --baud 460800 write-flash 0x250000 _build/c3card/c3card_power.avm
python3 -m serial.tools.miniterm --dtr 0 --rts 0 /dev/cu.usbmodem1101 115200
```

Substitute the board's serial port on other systems. Exit the serial monitor
with **Ctrl+]**. The monitor does not control charging or change charger limits.

To restore the backed-up application:

```sh
esptool --port /dev/cu.usbmodem1101 --baud 460800 write-flash 0x250000 _build/c3card/main-before.bin
```

Keep the original backup when reflashing the example: do not overwrite it with
a later backup of the example itself.

## Hardware smoke test — 2026-10-22

- ESP32-C3, revision v0.4, embedded 4 MB flash.
- Existing runtime: AtomVM `0.7.0-beta.1+git.18b3587`, ESP-IDF `v5.5.5`.
- Application built with Erlang/OTP 26.0.2 and packbeam 0.8.2.
- Existing application partition backed up before writing; flash hash verified.
- Repeated samples reported ADC pin voltage around 2388–2389 mV, scaled battery
  voltage around 4074–4075 mV, GPIO1 high / `not_charging`, and an illustrative
  92% SoC estimate at the assumed 0.15C rate.

This verifies startup and the live ADC/GPIO/API path. No independent multimeter
comparison, charge-state transition, measured net current, or cell-capacity
characterization was performed. The actual cell model was not established.
The SoC output remains an illustrative indication, not a calibrated fuel gauge.

### User-reported battery-switch-off observation

With the physical battery switch set off, repeated samples reported about
1619–1622 mV at the ADC (2762–2767 mV after divider scaling), while
`charging_pin_level` alternated between low and high. This demonstrates that
neither a nonzero sense voltage nor an asserted charger flag proves battery
presence. The switch wiring and the cause of this residual voltage were not
established from a schematic or independent measurements.

The analog backend therefore keeps `battery_current_direction` unknown even
when the charger indication is active. The example labels SoC as assuming a
connected battery. With known battery absence, do not interpret the curve's
clamped 0% as a cell-capacity measurement; the estimator should not be used.
