# APowers dashboard example

This AtomVM/Elixir example powers an AXP192-based LilyGO/TTGO T-Beam through
APowers, joins Wi-Fi, and serves a live dashboard on port 8080.

The dashboard reports battery, input-power, rail, temperature, ADC, charger,
charge-counter, interrupt, GPIO, PWM, timer, and policy telemetry. Its detected
feature list is generated from `apowers:capabilities/1`, so the UI also shows
which parts of the unified API the active AXP192 backend implements.

The main controls cover charging current and voltage, a software “charge
until” cutoff, charger state, VBUS input current, and the charge counter. The
AXP192 feature lab demonstrates the rest of the device API:

- power-key timing, long-press behavior, charging-LED modes, and power policy;
- DCDC work modes and voltage ramp, ADC rate, the PMIC timer, and interrupts;
- rechargeable backup-cell settings, GPIO1/GPIO2 input, open-drain and ADC
  modes, PWM output, and the six-byte scratch buffer; and
- confirmed sleep and shutdown commands.

## Safety

The example starts with charging disabled, a 100 mA charge-current setting, and
a 4.10 V hardware target. Confirm the connected cell supports every voltage
and current selected in the dashboard. The 4.36 V control is only for a
high-voltage cell explicitly rated for it.

Advanced power-policy and backup-cell changes require an extra browser
confirmation. Never enable the backup charger for a primary coin cell. The
GPIO lab only writes GPIO1 and GPIO2: the remaining pins are shown read-only
because they share LDOIO, external-charge control, or reset functions. The
T-Beam profile's protected-rail policy remains enforced by APowers.

The embedded HTTP server has no authentication or TLS. Run this example only
on a trusted network, and do not expose port 8080 to the internet; every client
that can reach the control endpoints can change PMIC settings.

Changing the ADC sample rate intentionally clears the charge counter, because
the AXP192 counter conversion depends on the configured sample rate.

The “charge until” feature is a five-second software control loop, not a
hardware safety cutoff. Its hardware charger ceiling remains 4.10 V.

## Configure Wi-Fi

Wi-Fi credentials are compiled into the firmware from environment variables;
they are not stored in this repository:

```shell
export WIFI_SSID='your network'
export WIFI_PSK='your password'
export WIFI_HOSTNAME='tbeam-axp192'
```

`WIFI_HOSTNAME` is optional. Building with missing credentials succeeds, but
the example returns `{:error, :wifi_credentials_not_configured}` at startup.

## Build and flash

The example is intended for the AXP192, so select that backend before fetching
and compiling dependencies:

```shell
cd dashboard_example
export APOWERS_MODELS=axp192
mix deps.get
mix atomvm.packbeam
mix atomvm.esp32.flash --port /dev/ttyUSB0
```

The AtomVM VM itself must already be installed on the board. Adjust the flash
offset, chip, port, or baud settings in `mix.exs` or with the ExAtomVM task
options when your board layout differs.

After the board obtains an address, it logs both URLs:

- `http://DEVICE_IP:8080/index.html`
- `http://DEVICE_IP:8080/api/axp192`

The HTML loads HTMX 2.0.10 from jsDelivr, so the browser displaying the
dashboard needs internet access. The advanced controls use the same HTTP
server and return a complete, newly-read telemetry snapshot after each
successful change.

## Programmatic startup

AtomVM invokes `APowersDashboardExample.start/0`. For a custom setup or an
already-defined Wi-Fi keyword list, the module also exposes `start/1`,
`start/2`, and their asynchronous counterparts.
