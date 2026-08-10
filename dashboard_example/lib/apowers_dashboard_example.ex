defmodule APowersDashboardExample do
  @behaviour :httpd_api_handler

  @moduledoc """
  APowers TTGO T-Beam AXP192 telemetry and control dashboard.

  `start/0` opens the T-Beam I2C bus on SDA 21/SCL 22, applies the APowers
  T-Beam profile, enables its power
  rails, enables the PMIC measurement channels and coulomb counter, connects
  to Wi-Fi, and then logs a telemetry snapshot every five seconds.

  The dashboard is served from `/index.html`, and the latest snapshot is
  available as JSON from `GET /api/axp192`, both on port 8080. `start/1` and
  `start/2` accept a different Wi-Fi configuration. The default Wi-Fi
  configuration is compiled from `WIFI_SSID`, `WIFI_PSK`, and
  `WIFI_HOSTNAME`; see the example README.
  """

  @default_interval_ms 5_000
  @default_charge_current_ma 100
  @default_charge_target_voltage_mv 4_100
  @default_vbus_current_limit_ma 500
  @minimum_charge_until_mv 2_000
  @maximum_charge_until_mv 4_100
  @i2c_options [sda: 21, scl: 22, clock_speed_hz: 100_000]
  @wifi_config Application.compile_env(:apowers_dashboard_example, :wifi, [])
  @http_port 8080
  @snapshot_timeout_ms 2_000

  @doc """
  Power the T-Beam, connect to Wi-Fi, and serve AXP192 telemetry.

  This function owns the I2C handle and runs until its process is stopped.
  """
  def start do
    start(@wifi_config, @default_interval_ms)
  end

  @doc """
  Start with either a sampling interval or a Wi-Fi configuration.
  """
  def start(interval_ms) when is_integer(interval_ms) and interval_ms > 0 do
    start(@wifi_config, interval_ms)
  end

  def start(wifi_config) when is_list(wifi_config) do
    start(wifi_config, @default_interval_ms)
  end

  def start(argument) do
    {:error, {:invalid_start_argument, argument}}
  end

  @doc """
  Start with `wifi_config` and sample telemetry every `interval_ms`.
  """
  def start(wifi_config, interval_ms)
      when is_list(wifi_config) and is_integer(interval_ms) and interval_ms > 0 do
    with :ok <- validate_wifi_config(wifi_config) do
      start_device(wifi_config, interval_ms)
    end
  end

  def start(wifi_config, interval_ms) do
    {:error, {:invalid_start_options, wifi_config, interval_ms}}
  end

  defp start_device(wifi_config, interval_ms) do
    i2c = :i2c.open(@i2c_options)

    case :apowers.start_link(%{i2c: i2c, model: :axp192}) do
      {:ok, pmic} ->
        result = run(pmic, wifi_config, interval_ms)
        :ok = :apowers.stop(pmic)
        :i2c.close(i2c)
        result

      error ->
        :io.format(~c"[AXP192] startup failed: ~p~n", [error])
        :i2c.close(i2c)
        error
    end
  end

  @doc """
  Start the example in a new process and return its PID.
  """
  def start_async do
    start_async(@wifi_config, @default_interval_ms)
  end

  def start_async(interval_ms) when is_integer(interval_ms) and interval_ms > 0 do
    start_async(@wifi_config, interval_ms)
  end

  def start_async(wifi_config) when is_list(wifi_config) do
    start_async(wifi_config, @default_interval_ms)
  end

  def start_async(argument) do
    {:error, {:invalid_start_argument, argument}}
  end

  def start_async(wifi_config, interval_ms)
      when is_list(wifi_config) and is_integer(interval_ms) and interval_ms > 0 do
    with :ok <- validate_wifi_config(wifi_config) do
      {:ok, spawn(fn -> start(wifi_config, interval_ms) end)}
    end
  end

  def start_async(wifi_config, interval_ms) do
    {:error, {:invalid_start_options, wifi_config, interval_ms}}
  end

  @doc """
  Apply the T-Beam board profile and telemetry configuration to an AXP192
  device process.
  """
  def setup(pmic) do
    with :ok <- :apowers_tbeam.configure(pmic),
         :ok <-
           :apowers.configure_charger(pmic, %{
             enabled: false,
             current_ma: @default_charge_current_ma,
             target_mv: @default_charge_target_voltage_mv,
             termination_percent: 10,
             precharge_timeout_min: 40,
             constant_current_timeout_hours: 8
           }),
         :ok <-
           :apowers.configure_vbus(pmic, %{
             current_limit_ma: @default_vbus_current_limit_ma
           }),
         :ok <-
           :apowers.configure_adc(pmic, %{
             channels: :all,
             sample_rate_hz: 200,
             reset_coulomb: true
           }),
         :ok <- :apowers.configure_power(pmic, %{battery_detection_enabled: true}),
         :ok <- :apowers.set_coulomb_counter_state(pmic, :running) do
      :ok
    end
  end

  defp run(pmic, wifi_config, interval_ms) do
    with :ok <- setup(pmic),
         {:ok, {address, netmask, gateway}} <- connect_wifi(wifi_config),
         custom_charge = custom_charge(:idle, :undefined),
         initial_snapshot = snapshot(pmic, custom_charge),
         {:ok, _httpd} <- start_httpd(self()) do
      :io.format(~c"[AXP192] T-Beam power enabled; telemetry interval=~p ms~n", [interval_ms])

      :io.format(
        ~c"[AXP192] Wi-Fi address=~s netmask=~p gateway=~p~n",
        [format_address(address), netmask, gateway]
      )

      :io.format(
        ~c"[AXP192] Dashboard: http://~s:~p/index.html~n",
        [format_address(address), @http_port]
      )

      :io.format(
        ~c"[AXP192] JSON endpoint: http://~s:~p/api/axp192~n",
        [format_address(address), @http_port]
      )

      log_snapshot(initial_snapshot)
      next_sample_at = :erlang.monotonic_time(:millisecond) + interval_ms
      loop(pmic, interval_ms, initial_snapshot, next_sample_at, custom_charge)
    else
      error ->
        :io.format(~c"[AXP192] startup failed: ~p~n", [error])
        error
    end
  end

  @impl true
  def handle_api_request(:get, [<<"axp192">>], _http_request, telemetry_pid)
      when is_pid(telemetry_pid) do
    :io.format(~c"[AXP192] GET /api/axp192~n", [])

    case fetch_snapshot(telemetry_pid) do
      {:ok, latest_snapshot} -> {:ok, json_snapshot(latest_snapshot)}
      {:error, :timeout} -> {:error, :internal_server_error}
    end
  end

  def handle_api_request(
        :post,
        [<<"axp192">>, <<"charge-current">>, current_binary],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    case parse_charge_current(current_binary) do
      {:ok, current_ma} ->
        :io.format(~c"[AXP192] POST charge current limit=~p mA~n", [current_ma])

        case change_charge_current_limit(telemetry_pid, current_ma) do
          {:ok, latest_snapshot} -> {:ok, json_snapshot(latest_snapshot)}
          {:error, {:invalid_charge_current_limit, _}} -> {:error, :bad_request}
          {:error, :timeout} -> {:error, :internal_server_error}
          {:error, _reason} -> {:error, :internal_server_error}
        end

      error ->
        error
    end
  end

  def handle_api_request(
        :post,
        [<<"axp192">>, <<"coulomb">>, <<"reset">>],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    :io.format(~c"[AXP192] POST reset coulomb counter~n", [])

    case reset_coulomb_counter(telemetry_pid) do
      {:ok, latest_snapshot} -> {:ok, json_snapshot(latest_snapshot)}
      {:error, :timeout} -> {:error, :internal_server_error}
      {:error, _reason} -> {:error, :internal_server_error}
    end
  end

  def handle_api_request(
        :post,
        [<<"axp192">>, <<"charge-target-voltage">>, voltage_binary],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    case parse_charge_target_voltage(voltage_binary) do
      {:ok, voltage_mv} ->
        :io.format(~c"[AXP192] POST charge target voltage=~p mV~n", [voltage_mv])

        case change_charge_target_voltage(telemetry_pid, voltage_mv) do
          {:ok, latest_snapshot} -> {:ok, json_snapshot(latest_snapshot)}
          {:error, {:invalid_charge_target_voltage, _}} -> {:error, :bad_request}
          {:error, :timeout} -> {:error, :internal_server_error}
          {:error, _reason} -> {:error, :internal_server_error}
        end

      error ->
        error
    end
  end

  def handle_api_request(
        :post,
        [<<"axp192">>, <<"charge-until">>, target_binary],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    case parse_charge_until_target(target_binary) do
      {:ok, target_mv} ->
        :io.format(~c"[AXP192] POST charge until=~p mV~n", [target_mv])

        case begin_charge_until(telemetry_pid, target_mv) do
          {:ok, latest_snapshot} -> {:ok, json_snapshot(latest_snapshot)}
          {:error, :timeout} -> {:error, :internal_server_error}
          {:error, _reason} -> {:error, :internal_server_error}
        end

      error ->
        error
    end
  end

  def handle_api_request(
        :post,
        [<<"axp192">>, <<"charging">>, action],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    case parse_charging_action(action) do
      {:ok, enabled} ->
        :io.format(~c"[AXP192] POST charging enabled=~p~n", [enabled])

        case change_charging_enabled(telemetry_pid, enabled) do
          {:ok, latest_snapshot} -> {:ok, json_snapshot(latest_snapshot)}
          {:error, :timeout} -> {:error, :internal_server_error}
          {:error, _reason} -> {:error, :internal_server_error}
        end

      error ->
        error
    end
  end

  def handle_api_request(
        :post,
        [<<"axp192">>, <<"vbus-current-limit">>, limit],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    case parse_vbus_current_limit(limit) do
      {:ok, current_limit} ->
        :io.format(~c"[AXP192] POST VBUS current limit=~p~n", [current_limit])

        case change_vbus_current_limit(telemetry_pid, current_limit) do
          {:ok, latest_snapshot} -> {:ok, json_snapshot(latest_snapshot)}
          {:error, :timeout} -> {:error, :internal_server_error}
          {:error, _reason} -> {:error, :internal_server_error}
        end

      error ->
        error
    end
  end

  def handle_api_request(
        :post,
        [<<"axp192">>, <<"coulomb">>, action],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    case parse_coulomb_action(action) do
      {:ok, state} ->
        :io.format(~c"[AXP192] POST coulomb counter state=~p~n", [state])

        case change_coulomb_counter_state(telemetry_pid, state) do
          {:ok, latest_snapshot} -> {:ok, json_snapshot(latest_snapshot)}
          {:error, :timeout} -> {:error, :internal_server_error}
          {:error, _reason} -> {:error, :internal_server_error}
        end

      error ->
        error
    end
  end

  def handle_api_request(method, path, _http_request, _telemetry_pid) do
    :io.format(~c"[AXP192] unsupported HTTP request method=~p path=~p~n", [method, path])
    {:error, :not_found}
  end

  @doc """
  Read one telemetry snapshot from an initialized AXP192.

  Individual values remain wrapped in `{:ok, value}` or `{:error, reason}` so
  one failed reading does not discard the rest of the snapshot.
  """
  def snapshot(pmic) do
    snapshot(pmic, custom_charge(:idle, :undefined))
  end

  defp snapshot(pmic, custom_charge) do
    status = :apowers.status(pmic)
    outputs = :apowers.rails(pmic)
    measurements = :apowers.measurements(pmic)
    charger = :apowers.charger(pmic)
    vbus = :apowers.vbus(pmic)
    adc = :apowers.adc(pmic)
    coulomb = :apowers.coulomb_counter(pmic)

    %{
      timestamp_seconds: :erlang.system_time(:second),
      power_status: dashboard_power_status(status),
      output_status: dashboard_output_status(outputs),
      battery_voltage_mv: result_path(measurements, [:battery, :voltage_mv]),
      battery_voltage_raw: result_path(measurements, [:battery, :voltage_raw]),
      battery_voltage_high_raw: result_path(measurements, [:battery, :voltage_high_raw]),
      battery_voltage_low_raw: result_path(measurements, [:battery, :voltage_low_raw]),
      battery_current_ma:
        divide_result(result_path(measurements, [:battery, :net_current_ua]), 1_000),
      battery_charge_current_ma:
        divide_result(result_path(measurements, [:battery, :charge_current_ua]), 1_000),
      battery_discharge_current_ma:
        divide_result(result_path(measurements, [:battery, :discharge_current_ua]), 1_000),
      charge_current_limit_ma: result_path(charger, [:current_ma]),
      charge_target_voltage_mv: result_path(charger, [:target_mv]),
      charging_enabled: result_path(charger, [:enabled]),
      battery_capacity_percent: estimated_capacity(status, measurements),
      vbus_voltage_mv: result_path(measurements, [:vbus, :voltage_mv]),
      vbus_current_ma: divide_result(result_path(measurements, [:vbus, :current_ua]), 1_000),
      vbus_current_limit_ma: result_path(vbus, [:current_limit_ma]),
      acin_voltage_mv: result_path(measurements, [:acin, :voltage_mv]),
      acin_current_ma: divide_result(result_path(measurements, [:acin, :current_ua]), 1_000),
      system_voltage_mv: result_path(measurements, [:system, :voltage_mv]),
      temperature_c:
        divide_result(result_path(measurements, [:temperature, :millicelsius]), 1_000),
      coulomb_mah: divide_result(result_path(coulomb, [:net_microamp_hours]), 1_000),
      coulomb_counter_state: result_path(coulomb, [:state]),
      charge_coulomb_raw: result_path(coulomb, [:charge_raw]),
      discharge_coulomb_raw: result_path(coulomb, [:discharge_raw]),
      adc_sample_rate_hz: result_path(adc, [:sample_rate_hz]),
      custom_charge_target_mv: Map.get(custom_charge, :target_mv),
      custom_charge_state: Map.get(custom_charge, :state)
    }
  end

  defp dashboard_power_status({:ok, status}) do
    vbus = Map.get(status, :vbus)
    acin = Map.get(status, :acin)

    {:ok,
     %{
       charging: Map.get(status, :charger) == :charging,
       battery_present: Map.get(status, :battery) == :present,
       battery_discharging: Map.get(status, :battery_current_direction) == :discharging,
       over_temperature: Map.get(status, :over_temperature),
       vbus_present: vbus != :absent,
       vbus_good: vbus == :good,
       acin_present: acin != :absent,
       acin_good: acin == :good
     }}
  end

  defp dashboard_power_status(error), do: error

  defp dashboard_output_status({:ok, outputs}) do
    {:ok,
     %{
       dcdc1: Map.get(Map.get(outputs, :dcdc1), :enabled),
       dcdc2: Map.get(Map.get(outputs, :dcdc2), :enabled),
       dcdc3: Map.get(Map.get(outputs, :dcdc3), :enabled),
       ldo2: Map.get(Map.get(outputs, :ldo2), :enabled),
       ldo3: Map.get(Map.get(outputs, :ldo3), :enabled),
       exten: Map.get(Map.get(outputs, :exten), :enabled)
     }}
  end

  defp dashboard_output_status(error), do: error

  defp estimated_capacity({:ok, %{battery: :absent}}, _measurements),
    do: {:error, :no_battery}

  defp estimated_capacity({:ok, %{battery: :present}}, measurements) do
    case result_path(measurements, [:battery, :voltage_mv]) do
      {:ok, voltage_mv} -> :apowers_battery.estimate_percent(voltage_mv)
      error -> error
    end
  end

  defp estimated_capacity(error, _measurements), do: error

  defp result_path({:ok, value}, path), do: map_path(value, path)
  defp result_path(error, _path), do: error

  defp map_path(value, []), do: {:ok, value}

  defp map_path(map, [key | rest]) when is_map(map) do
    case Map.fetch(map, key) do
      {:ok, value} -> map_path(value, rest)
      :error -> {:error, {:missing_telemetry, key}}
    end
  end

  defp map_path(_value, [key | _rest]), do: {:error, {:invalid_telemetry, key}}

  defp divide_result({:ok, value}, divisor) when is_number(value),
    do: {:ok, value / divisor}

  defp divide_result(error, _divisor), do: error

  @doc """
  Log one previously-read telemetry snapshot.
  """
  def log_snapshot(snapshot) do
    power_status = value(Map.get(snapshot, :power_status))
    output_status = value(Map.get(snapshot, :output_status))

    :io.format(
      ~c"""
      [AXP192] t=~p s
        status: charging=~p battery_present=~p discharging=~p over_temperature=~p
        input power: vbus_present=~p vbus_good=~p acin_present=~p acin_good=~p
        outputs: dcdc1=~p dcdc2=~p dcdc3=~p ldo2=~p ldo3=~p exten=~p
        battery: voltage=~s mV net=~s mA charge=~s mA discharge=~s mA limit=~s mA target=~s mV charger_enabled=~p capacity=~p %
        inputs: vbus=~s mV/~s mA limit=~p mA acin=~s mV/~s mA system=~s mV
        pmic: temperature=~s C adc_rate=~p Hz
        coulomb: state=~p net=~s mAh charge_raw=~p discharge_raw=~p
        automation: charge_until=~s mV state=~p
      """,
      [
        Map.get(snapshot, :timestamp_seconds),
        status_value(power_status, :charging),
        status_value(power_status, :battery_present),
        status_value(power_status, :battery_discharging),
        status_value(power_status, :over_temperature),
        status_value(power_status, :vbus_present),
        status_value(power_status, :vbus_good),
        status_value(power_status, :acin_present),
        status_value(power_status, :acin_good),
        status_value(output_status, :dcdc1),
        status_value(output_status, :dcdc2),
        status_value(output_status, :dcdc3),
        status_value(output_status, :ldo2),
        status_value(output_status, :ldo3),
        status_value(output_status, :exten),
        compact_value(Map.get(snapshot, :battery_voltage_mv)),
        compact_value(Map.get(snapshot, :battery_current_ma)),
        compact_value(Map.get(snapshot, :battery_charge_current_ma)),
        compact_value(Map.get(snapshot, :battery_discharge_current_ma)),
        compact_value(Map.get(snapshot, :charge_current_limit_ma)),
        compact_value(Map.get(snapshot, :charge_target_voltage_mv)),
        value(Map.get(snapshot, :charging_enabled)),
        value(Map.get(snapshot, :battery_capacity_percent)),
        compact_value(Map.get(snapshot, :vbus_voltage_mv)),
        compact_value(Map.get(snapshot, :vbus_current_ma)),
        value(Map.get(snapshot, :vbus_current_limit_ma)),
        compact_value(Map.get(snapshot, :acin_voltage_mv)),
        compact_value(Map.get(snapshot, :acin_current_ma)),
        compact_value(Map.get(snapshot, :system_voltage_mv)),
        compact_value(Map.get(snapshot, :temperature_c)),
        value(Map.get(snapshot, :adc_sample_rate_hz)),
        value(Map.get(snapshot, :coulomb_counter_state)),
        compact_value(Map.get(snapshot, :coulomb_mah)),
        value(Map.get(snapshot, :charge_coulomb_raw)),
        value(Map.get(snapshot, :discharge_coulomb_raw)),
        optional_compact_value(Map.get(snapshot, :custom_charge_target_mv)),
        Map.get(snapshot, :custom_charge_state)
      ]
    )

    :ok
  end

  defp connect_wifi(wifi_config) do
    case :network.wait_for_sta(wifi_config, 30_000) do
      {:ok, {_address, _netmask, _gateway}} = result -> result
      error -> {:error, {:wifi, error}}
    end
  end

  defp validate_wifi_config(wifi_config) do
    case {Keyword.get(wifi_config, :ssid), Keyword.get(wifi_config, :psk)} do
      {ssid, psk}
      when is_binary(ssid) and byte_size(ssid) > 0 and ssid != "CHANGE_ME" and
             is_binary(psk) and byte_size(psk) > 0 and psk != "CHANGE_ME" ->
        :ok

      _missing_or_placeholder ->
        {:error, :wifi_credentials_not_configured}
    end
  end

  defp start_httpd(telemetry_pid) do
    config = [
      {[<<"api">>],
       %{
         handler: :httpd_api_handler,
         handler_config: %{
           module: __MODULE__,
           args: telemetry_pid
         }
       }},
      {[],
       %{
         handler: :httpd_file_handler,
         handler_config: %{
           app: :apowers_dashboard_example
         }
       }}
    ]

    :httpd.start(@http_port, config)
  end

  defp loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge) do
    timeout = sample_timeout(next_sample_at)

    receive do
      {:get_axp192_snapshot, from, reference} when is_pid(from) and is_reference(reference) ->
        send(from, {:axp192_snapshot, reference, latest_snapshot})
        loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)

      {:set_axp192_charge_current, from, reference, current_ma}
      when is_pid(from) and is_reference(reference) ->
        case :apowers.configure_charger(pmic, %{current_ma: current_ma}) do
          :ok ->
            new_snapshot = snapshot(pmic, custom_charge)
            send(from, {:axp192_charge_current, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, custom_charge)

          error ->
            send(from, {:axp192_charge_current, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end

      {:set_axp192_charging, from, reference, enabled}
      when is_pid(from) and is_reference(reference) and is_boolean(enabled) ->
        result = :apowers.configure_charger(pmic, %{enabled: enabled})

        case result do
          :ok ->
            new_custom_charge = custom_charge(:idle, :undefined)
            new_snapshot = snapshot(pmic, new_custom_charge)
            send(from, {:axp192_charging, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, new_custom_charge)

          error ->
            send(from, {:axp192_charging, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end

      {:start_axp192_charge_until, from, reference, target_mv}
      when is_pid(from) and is_reference(reference) ->
        case start_charge_until(pmic, target_mv) do
          {:ok, new_custom_charge} ->
            new_snapshot = snapshot(pmic, new_custom_charge)
            send(from, {:axp192_charge_until, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, new_custom_charge)

          error ->
            send(from, {:axp192_charge_until, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end

      {:set_axp192_charge_target_voltage, from, reference, voltage_mv}
      when is_pid(from) and is_reference(reference) ->
        charger_config =
          if voltage_mv == 4_360 do
            %{target_mv: voltage_mv, allow_unsafe_high_voltage: true}
          else
            %{target_mv: voltage_mv}
          end

        case :apowers.configure_charger(pmic, charger_config) do
          :ok ->
            new_custom_charge = custom_charge(:idle, :undefined)
            new_snapshot = snapshot(pmic, new_custom_charge)
            send(from, {:axp192_charge_target_voltage, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, new_custom_charge)

          error ->
            send(from, {:axp192_charge_target_voltage, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end

      {:set_axp192_vbus_current_limit, from, reference, current_limit}
      when is_pid(from) and is_reference(reference) ->
        case :apowers.configure_vbus(pmic, %{current_limit_ma: current_limit}) do
          :ok ->
            new_snapshot = snapshot(pmic, custom_charge)
            send(from, {:axp192_vbus_current_limit, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, custom_charge)

          error ->
            send(from, {:axp192_vbus_current_limit, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end

      {:set_axp192_coulomb_state, from, reference, state}
      when is_pid(from) and is_reference(reference) ->
        result = :apowers.set_coulomb_counter_state(pmic, state)

        case result do
          :ok ->
            new_snapshot = snapshot(pmic, custom_charge)
            send(from, {:axp192_coulomb_state, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, custom_charge)

          error ->
            send(from, {:axp192_coulomb_state, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end

      {:reset_axp192_coulomb, from, reference}
      when is_pid(from) and is_reference(reference) ->
        case :apowers.clear_coulomb_counter(pmic) do
          :ok ->
            new_snapshot = snapshot(pmic, custom_charge)
            send(from, {:axp192_coulomb_reset, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, custom_charge)

          error ->
            send(from, {:axp192_coulomb_reset, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end
    after
      timeout ->
        new_custom_charge = enforce_charge_until(pmic, custom_charge)
        new_snapshot = snapshot(pmic, new_custom_charge)
        log_snapshot(new_snapshot)
        new_sample_at = :erlang.monotonic_time(:millisecond) + interval_ms
        loop(pmic, interval_ms, new_snapshot, new_sample_at, new_custom_charge)
    end
  end

  defp sample_timeout(next_sample_at) do
    remaining = next_sample_at - :erlang.monotonic_time(:millisecond)

    if remaining > 0 do
      remaining
    else
      0
    end
  end

  defp custom_charge(state, target_mv) do
    %{state: state, target_mv: target_mv}
  end

  defp start_charge_until(pmic, target_mv) do
    case :apowers.configure_charger(pmic, %{target_mv: @maximum_charge_until_mv}) do
      :ok -> evaluate_charge_until(pmic, target_mv, true)
      error -> error
    end
  end

  defp enforce_charge_until(pmic, %{state: :charging, target_mv: target_mv}) do
    {:ok, new_custom_charge} = evaluate_charge_until(pmic, target_mv, false)
    new_custom_charge
  end

  defp enforce_charge_until(pmic, %{state: :control_error, target_mv: target_mv}) do
    {:ok, new_custom_charge} = evaluate_charge_until(pmic, target_mv, true)
    new_custom_charge
  end

  defp enforce_charge_until(_pmic, custom_charge), do: custom_charge

  defp evaluate_charge_until(pmic, target_mv, enable_if_below) do
    case :apowers.status(pmic) do
      {:ok, %{battery: :present}} ->
        evaluate_charge_until_voltage(pmic, target_mv, enable_if_below)

      {:ok, %{battery: :absent}} ->
        stop_charge_until(pmic, target_mv, :no_battery)

      _error ->
        stop_charge_until(pmic, target_mv, :measurement_error)
    end
  end

  defp evaluate_charge_until_voltage(pmic, target_mv, enable_if_below) do
    case :apowers.measurement(pmic, :battery_voltage) do
      {:ok, %{voltage_mv: voltage_mv}} when voltage_mv >= target_mv ->
        stop_charge_until(pmic, target_mv, :reached)

      {:ok, %{voltage_mv: _voltage_mv}} ->
        continue_charge_until(pmic, target_mv, enable_if_below)

      _error ->
        stop_charge_until(pmic, target_mv, :measurement_error)
    end
  end

  defp continue_charge_until(pmic, target_mv, true) do
    case :apowers.configure_charger(pmic, %{enabled: true}) do
      :ok -> {:ok, custom_charge(:charging, target_mv)}
      _error -> {:ok, custom_charge(:control_error, target_mv)}
    end
  end

  defp continue_charge_until(_pmic, target_mv, false) do
    {:ok, custom_charge(:charging, target_mv)}
  end

  defp stop_charge_until(pmic, target_mv, state) do
    case :apowers.configure_charger(pmic, %{enabled: false}) do
      :ok -> {:ok, custom_charge(state, target_mv)}
      _error -> {:ok, custom_charge(:control_error, target_mv)}
    end
  end

  defp fetch_snapshot(telemetry_pid) do
    reference = make_ref()
    send(telemetry_pid, {:get_axp192_snapshot, self(), reference})

    receive do
      {:axp192_snapshot, ^reference, latest_snapshot} -> {:ok, latest_snapshot}
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp change_charge_current_limit(telemetry_pid, current_ma) do
    reference = make_ref()
    send(telemetry_pid, {:set_axp192_charge_current, self(), reference, current_ma})

    receive do
      {:axp192_charge_current, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp reset_coulomb_counter(telemetry_pid) do
    reference = make_ref()
    send(telemetry_pid, {:reset_axp192_coulomb, self(), reference})

    receive do
      {:axp192_coulomb_reset, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp change_charging_enabled(telemetry_pid, enabled) do
    reference = make_ref()
    send(telemetry_pid, {:set_axp192_charging, self(), reference, enabled})

    receive do
      {:axp192_charging, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp begin_charge_until(telemetry_pid, target_mv) do
    reference = make_ref()
    send(telemetry_pid, {:start_axp192_charge_until, self(), reference, target_mv})

    receive do
      {:axp192_charge_until, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp change_charge_target_voltage(telemetry_pid, voltage_mv) do
    reference = make_ref()

    send(
      telemetry_pid,
      {:set_axp192_charge_target_voltage, self(), reference, voltage_mv}
    )

    receive do
      {:axp192_charge_target_voltage, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp change_vbus_current_limit(telemetry_pid, current_limit) do
    reference = make_ref()
    send(telemetry_pid, {:set_axp192_vbus_current_limit, self(), reference, current_limit})

    receive do
      {:axp192_vbus_current_limit, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp change_coulomb_counter_state(telemetry_pid, state) do
    reference = make_ref()
    send(telemetry_pid, {:set_axp192_coulomb_state, self(), reference, state})

    receive do
      {:axp192_coulomb_state, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp parse_charge_current(current_binary) do
    try do
      {:ok, :erlang.binary_to_integer(current_binary)}
    catch
      _kind, _reason -> {:error, :bad_request}
    end
  end

  defp parse_charging_action(<<"enable">>), do: {:ok, true}
  defp parse_charging_action(<<"disable">>), do: {:ok, false}
  defp parse_charging_action(_action), do: {:error, :bad_request}

  defp parse_charge_target_voltage(<<"4100">>), do: {:ok, 4_100}
  defp parse_charge_target_voltage(<<"4150">>), do: {:ok, 4_150}
  defp parse_charge_target_voltage(<<"4200">>), do: {:ok, 4_200}
  defp parse_charge_target_voltage(<<"4360">>), do: {:ok, 4_360}
  defp parse_charge_target_voltage(_voltage), do: {:error, :bad_request}

  defp parse_charge_until_target(target_binary) do
    try do
      target_mv = :erlang.binary_to_integer(target_binary)

      if target_mv >= @minimum_charge_until_mv and target_mv <= @maximum_charge_until_mv do
        {:ok, target_mv}
      else
        {:error, :bad_request}
      end
    catch
      _kind, _reason -> {:error, :bad_request}
    end
  end

  defp parse_vbus_current_limit(<<"100">>), do: {:ok, 100}
  defp parse_vbus_current_limit(<<"500">>), do: {:ok, 500}
  defp parse_vbus_current_limit(<<"unlimited">>), do: {:ok, :unlimited}
  defp parse_vbus_current_limit(_limit), do: {:error, :bad_request}

  defp parse_coulomb_action(<<"resume">>), do: {:ok, :running}
  defp parse_coulomb_action(<<"pause">>), do: {:ok, :suspended}
  defp parse_coulomb_action(_action), do: {:error, :bad_request}

  defp json_snapshot(snapshot), do: json_value(snapshot)

  defp json_value({:ok, result}), do: json_value(result)
  defp json_value({:error, reason}), do: %{error: json_error(reason)}

  defp json_value(value) when is_map(value) do
    :maps.fold(
      fn key, nested_value, acc -> Map.put(acc, key, json_value(nested_value)) end,
      %{},
      value
    )
  end

  defp json_value(value) when is_tuple(value), do: :io_lib.format(~c"~p", [value])
  defp json_value(:undefined), do: :null
  defp json_value(:unlimited), do: <<"unlimited">>
  defp json_value(:running), do: <<"running">>
  defp json_value(:suspended), do: <<"suspended">>
  defp json_value(:disabled), do: <<"disabled">>
  defp json_value(:idle), do: <<"idle">>
  defp json_value(:charging), do: <<"charging">>
  defp json_value(:reached), do: <<"reached">>
  defp json_value(:no_battery), do: <<"no_battery">>
  defp json_value(:measurement_error), do: <<"measurement_error">>
  defp json_value(:control_error), do: <<"control_error">>
  defp json_value(value), do: value

  defp json_error(reason)
       when is_atom(reason) or is_binary(reason) or is_integer(reason) or is_float(reason),
       do: reason

  defp json_error(reason), do: :io_lib.format(~c"~p", [reason])

  defp format_address({a, b, c, d}) do
    :io_lib.format(~c"~p.~p.~p.~p", [a, b, c, d])
  end

  defp format_address(address), do: :io_lib.format(~c"~p", [address])

  defp value({:ok, result}), do: result
  defp value({:error, reason}), do: {:error, reason}
  defp value(other), do: other

  defp compact_value(result) do
    result
    |> value()
    |> format_value()
  end

  defp optional_compact_value(:undefined), do: ~c"n/a"
  defp optional_compact_value(result), do: compact_value(result)

  defp format_value(number) when is_integer(number), do: :erlang.integer_to_list(number)
  defp format_value(number) when is_float(number) and number == 0.0, do: ~c"0"

  defp format_value(number) when is_float(number) do
    ~c"~.4g"
    |> :io_lib.format([number])
    |> :lists.flatten()
    |> trim_float_zeros()
  end

  defp format_value(other), do: :io_lib.format(~c"~p", [other])

  defp trim_float_zeros(chars) do
    {mantissa, exponent} = split_exponent(chars, [])

    trimmed_mantissa =
      if :lists.member(?., mantissa) do
        mantissa
        |> :lists.reverse()
        |> drop_fraction_zeros()
        |> drop_decimal_point()
        |> :lists.reverse()
      else
        mantissa
      end

    trimmed_mantissa ++ exponent
  end

  defp split_exponent([char | rest], acc) when char == ?e or char == ?E do
    {:lists.reverse(acc), [char | rest]}
  end

  defp split_exponent([char | rest], acc), do: split_exponent(rest, [char | acc])
  defp split_exponent([], acc), do: {:lists.reverse(acc), []}

  defp drop_fraction_zeros([?0 | rest]), do: drop_fraction_zeros(rest)
  defp drop_fraction_zeros(chars), do: chars

  defp drop_decimal_point([?. | rest]), do: rest
  defp drop_decimal_point(chars), do: chars

  defp status_value(status, key) when is_map(status), do: Map.get(status, key)
  defp status_value(status, _key), do: status
end
