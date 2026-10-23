# APowers dashboard example

This AtomVM/Elixir example starts one APowers device, joins Wi-Fi, and serves a
live dashboard. It defaults to an AXP192 on a LilyGO/TTGO T-Beam, and can be
built for the AXP202, AXP2101, BQ25896, BQ27220, IP5306_I2C, or SY6970 instead.

The page reads `apowers:capabilities/1` from the running device and renders the
controls, rails, and feature cards that device supports. Unsupported cards are
hidden instead of showing controls that fail. The same mechanism covers the
main charging and VBUS controls, the charge counter, rails, feature-lab forms,
and the power-action buttons.

The dashboard reports battery, input-power, rail, temperature, ADC, charger,
charge-counter, interrupt, GPIO, PWM, timer, and policy telemetry where the
active backend provides it. The feature lab still focuses on controls that have
matching dashboard forms; device-specific APIs without a form, such as the
AXP2101 watchdog or OTG controls, appear in the detected capability list and
remain available through the APowers API and the raw JSON endpoint.

## Supported devices

| Model | Default address | Board profile | Dashboard setup |
| --- | ---: | --- | --- |
| AXP192 | `0x34` | `:tbeam` by default, or `:generic` | T-Beam rails and protected rails; ADC at 200 Hz, charge counter running, charging disabled at 100 mA / 4.10 V, 500 mA VBUS limit, battery detection |
| AXP202 | `0x35` | `:generic` | ADC at 200 Hz, charge counter running, charging disabled at 100 mA / 4.10 V, 500 mA VBUS limit, battery detection |
| AXP2101 | `0x34` | `:generic` | All ADC channels, charging disabled at 100 mA / 4.10 V, 500 mA VBUS limit, battery detection, watchdog disabled |
| BQ25896 | `0x6B` | `:generic` | Continuous ADC, charging disabled at 64 mA / 4.096 V, watchdog disabled |
| BQ27220 | `0x55` | `:generic` | Read-only fuel gauge; no charger or rail controls |
| IP5306_I2C | `0x75` | `:generic` | Charging disabled; inherited charge limits and boost keep-on policy unchanged; charge/full/load flags and guarded keep-on control |
| SY6970 | `0x6A` | `:generic` | Continuous ADC, charging disabled at 64 mA / 4.096 V, watchdog disabled |

A `:generic` board profile does not configure rails, protected rails, or any
other board-specific power policy. Confirm the rail map and battery settings for
the exact board before enabling charging or changing power policy. The T-Beam
profile remains the default only when the selected model is the AXP192.

The AXP202, AXP2101, BQ25896, BQ27220, IP5306, and SY6970 paths are covered by the
library's register tests, but this dashboard has only been exercised on AXP192
T-Beam hardware. Verify the I2C pins, address, board power, and charging limits
on each target before relying on it. Battery percentage comes from the device
when it reports one; otherwise the page shows the library's voltage-based
resting estimate, which is not a substitute for a characterized fuel gauge.

IP5306 requires the customized I2C variant, not the standard IP5306. Its identity
is unverified; selecting the correct chip is the caller's responsibility. No
battery voltage, current, percentage, presence, or VBUS telemetry is available.
The page shows unavailable readings rather than inventing them, and hides
charge-current, voltage-target, software-cutoff, ADC, sleep, and shutdown controls.
The full-charge flag is displayed independently of the charging indication.

The example runs one APowers process. A BQ27220 fuel gauge can be monitored on
its own here; pairing it with a charger requires two APowers processes and a
custom application, as shown in `../examples/bq27220_gauge.erl` and
`../examples/bq25896_charger.erl`. The `analog` backend is not selectable here
because it needs board-specific voltage and charge-flag reader functions; use
`../examples/c3card_power.erl` for that board.

## Configuration

Device settings are compiled into the firmware from environment variables. Set
them before compiling, and clean the build after changing them.

| Variable | Default | Purpose |
| --- | --- | --- |
| `APOWERS_DASHBOARD_MODEL` | `axp192` | `axp192`, `axp202`, `axp2101`, `bq25896`, `bq27220`, `ip5306`, or `sy6970` |
| `APOWERS_DASHBOARD_BOARD` | `auto` | `auto`, `generic`, or `tbeam`; `tbeam` requires `axp192` |
| `APOWERS_DASHBOARD_ADDRESS` | backend default | I2C address in decimal or `0x` form |
| `APOWERS_DASHBOARD_SDA` | `21` | I2C SDA GPIO |
| `APOWERS_DASHBOARD_SCL` | `22` | I2C SCL GPIO |
| `APOWERS_DASHBOARD_I2C_CLOCK_HZ` | `100000` | I2C clock |
| `APOWERS_DASHBOARD_INTERVAL_MS` | `5000` | Telemetry sampling interval |
| `APOWERS_DASHBOARD_HTTP_PORT` | `8080` | Dashboard and JSON port |
| `APOWERS_MODELS` | `all` | Library backends to compile; must include the selected model |
| `WIFI_SSID` | `CHANGE_ME` | Wi-Fi network name |
| `WIFI_PSK` | `CHANGE_ME` | Wi-Fi password |
| `WIFI_HOSTNAME` | `apowers-dashboard` | DHCP hostname; optional |

Invalid model, board, address, interval, or port values fail the build with a
configuration error. Wi-Fi credentials are compiled into the firmware and are
not stored in this repository. Building with missing credentials succeeds, but
the example returns `{:error, :wifi_credentials_not_configured}` at startup.

## Build and flash

Select the backend that matches the configured model, then build and flash:

```shell
cd dashboard_example
export APOWERS_MODELS=axp192
mix deps.get
mix atomvm.packbeam
mix atomvm.esp32.flash --port /dev/ttyUSB0
```

For example, an AXP2101 board on SDA 22 / SCL 23 uses:

```shell
export APOWERS_MODELS=axp2101
export APOWERS_DASHBOARD_MODEL=axp2101
export APOWERS_DASHBOARD_BOARD=generic
export APOWERS_DASHBOARD_SDA=22
export APOWERS_DASHBOARD_SCL=23
mix deps.get
mix atomvm.packbeam
```

Common model selections:

```shell
APOWERS_MODELS=axp202 APOWERS_DASHBOARD_MODEL=axp202
APOWERS_MODELS=bq25896 APOWERS_DASHBOARD_MODEL=bq25896
APOWERS_MODELS=bq27220 APOWERS_DASHBOARD_MODEL=bq27220
APOWERS_MODELS=ip5306 APOWERS_DASHBOARD_MODEL=ip5306
APOWERS_MODELS=sy6970 APOWERS_DASHBOARD_MODEL=sy6970
```

The AtomVM VM itself must already be installed on the board. Adjust the flash
offset, chip, port, or baud settings in `mix.exs` or with the ExAtomVM task
options when your board layout differs.

After the board obtains an address, it logs both URLs:

- `http://DEVICE_IP:8080/index.html`
- `http://DEVICE_IP:8080/api/telemetry`

The HTML loads HTMX 2.0.10 from jsDelivr, so the browser displaying the
dashboard needs internet access. Every control endpoint returns a complete,
newly-read telemetry snapshot after a successful change.

## Tests

Run the complete dashboard suite on the host with Erlang/OTP 27 or newer
(the tests use OTP's JSON decoder to validate the actual HTTP response):

```shell
APOWERS_MODELS=all mix test
```

Backend-specific tests are skipped when their backends are not compiled, so
single-model builds can also run the suite. JSON responses are checked for
each compiled dashboard model.

## Safety

The example starts with charging disabled and applies model-appropriate safe
defaults (100 mA / 4.10 V on the AXP devices). Confirm the connected cell
supports every voltage and current selected in the dashboard. Charge-current,
charge-target, and VBUS options are generated from the active device's
capabilities; targets the backend reports as unsafe require an extra browser
confirmation and are only for a cell explicitly rated for them.

IP5306 exposes only charger enable, not charge-current or voltage settings.
Verify the inherited hardware settings and battery compatibility before enabling
charging. Clearing boost keep-on permits automatic power management and may
power off a lightly loaded board; it is not an immediate shutdown command.
Changing keep-on requires confirmation. Verify recovery on the exact board.

Advanced power-policy and backup-cell changes require an extra browser
confirmation. Never enable the backup charger for a primary coin cell. The GPIO
lab only writes GPIO1 and GPIO2: the remaining pins are shown read-only because
they share LDOIO, external-charge control, or reset functions. Protected-rail
policy, where configured, remains enforced by APowers.

The embedded HTTP server has no authentication or TLS. Run this example only on
a trusted network, and do not expose its port to the internet; every client that
can reach the control endpoints can change device settings.

Changing the ADC sample rate intentionally clears the AXP19x charge counter,
because the counter conversion depends on the configured sample rate.

The “charge until” feature is a software control loop, not a hardware safety
cutoff. It enables and disables charging as the measured battery voltage crosses
the target, and it lowers the hardware target to the highest supported value at
or below 4.10 V when the device supports target changes.

## Programmatic startup

AtomVM invokes `APowersDashboardExample.start/0`. For a custom setup or an
already-defined Wi-Fi keyword list, the module also exposes `start/1`,
`start/2`, and their asynchronous counterparts.
