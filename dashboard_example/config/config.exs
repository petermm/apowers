import Config

env_int = fn name, default ->
  case System.get_env(name) do
    nil -> default
    value -> String.to_integer(value)
  end
end

env_address = fn ->
  case System.get_env("APOWERS_DASHBOARD_ADDRESS") do
    nil ->
      nil

    "0x" <> hex ->
      String.to_integer(hex, 16)

    value ->
      String.to_integer(value)
  end
end

model = String.to_atom(System.get_env("APOWERS_DASHBOARD_MODEL", "axp192"))
board = String.to_atom(System.get_env("APOWERS_DASHBOARD_BOARD", "auto"))
address = env_address.()

i2c = [
  sda: env_int.("APOWERS_DASHBOARD_SDA", 21),
  scl: env_int.("APOWERS_DASHBOARD_SCL", 22),
  clock_speed_hz: env_int.("APOWERS_DASHBOARD_I2C_CLOCK_HZ", 100_000)
]

interval_ms = env_int.("APOWERS_DASHBOARD_INTERVAL_MS", 5_000)
http_port = env_int.("APOWERS_DASHBOARD_HTTP_PORT", 8080)

supported_models = [:axp192, :axp202, :axp2101, :bq25896, :bq27220, :ip5306, :sy6970]
supported_boards = [:auto, :generic, :tbeam]

unless model in supported_models do
  raise "APOWERS_DASHBOARD_MODEL must be one of #{inspect(supported_models)}, got: #{inspect(model)}"
end

case System.get_env("APOWERS_MODELS", "all") do
  "all" ->
    :ok

  selection ->
    selected = selection |> String.split(",", trim: true) |> Enum.map(&String.trim/1)

    unless Atom.to_string(model) in selected do
      raise "APOWERS_MODELS must include #{model} for the configured dashboard model, got: #{selection}"
    end
end

unless board in supported_boards do
  raise "APOWERS_DASHBOARD_BOARD must be one of #{inspect(supported_boards)}, got: #{inspect(board)}"
end

if board == :tbeam and model != :axp192 do
  raise "the :tbeam board profile requires model :axp192, got: #{inspect(model)}"
end

unless address == nil or (is_integer(address) and address >= 0 and address <= 127) do
  raise "APOWERS_DASHBOARD_ADDRESS must be an I2C address from 0 to 127, got: #{inspect(address)}"
end

unless interval_ms > 0 do
  raise "APOWERS_DASHBOARD_INTERVAL_MS must be positive, got: #{inspect(interval_ms)}"
end

unless http_port >= 1 and http_port <= 65_535 do
  raise "APOWERS_DASHBOARD_HTTP_PORT must be from 1 to 65535, got: #{inspect(http_port)}"
end

config :apowers_dashboard_example,
  wifi: [
    ssid: System.get_env("WIFI_SSID", "CHANGE_ME"),
    psk: System.get_env("WIFI_PSK", "CHANGE_ME"),
    dhcp_hostname: System.get_env("WIFI_HOSTNAME", "apowers-dashboard")
  ],
  device: [
    model: model,
    board: board,
    address: address,
    interval_ms: interval_ms,
    http_port: http_port,
    i2c: i2c
  ]
