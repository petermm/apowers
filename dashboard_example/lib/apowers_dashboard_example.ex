defmodule APowersDashboardExample do
  @behaviour :httpd_api_handler

  @moduledoc """
  Capability-driven APowers telemetry and control dashboard.

  `start/0` opens the configured I2C bus, starts the configured PMIC or
  charger backend, applies the board profile, enables the device measurement
  channels, connects to Wi-Fi, and then logs a telemetry snapshot every
  configured interval.

  The model, board profile, I2C pins, device address, sampling interval, and
  HTTP port come from the `:apowers_dashboard_example` device configuration;
  see the example README. The default remains an AXP192 on the LilyGO/TTGO
  T-Beam.

  The dashboard is served from `/index.html`, and the latest snapshot is
  available as JSON from `GET /api/telemetry`, both on the configured HTTP
  port (8080 by default). `start/1` and `start/2` accept a different Wi-Fi
  configuration. The default Wi-Fi configuration is compiled from
  `WIFI_SSID`, `WIFI_PSK`, and `WIFI_HOSTNAME`.
  """

  @device_config Application.compile_env(:apowers_dashboard_example, :device, [])
  @wifi_config Application.compile_env(:apowers_dashboard_example, :wifi, [])
  @model Keyword.get(@device_config, :model, :axp192)
  @board Keyword.get(@device_config, :board, :auto)
  @device_address Keyword.get(@device_config, :address)
  @i2c_options Keyword.get(@device_config, :i2c, sda: 21, scl: 22, clock_speed_hz: 100_000)
  @default_interval_ms Keyword.get(@device_config, :interval_ms, 5_000)
  @http_port Keyword.get(@device_config, :http_port, 8080)
  @default_charge_current_ma 100
  @default_charge_target_voltage_mv 4_100
  @default_vbus_current_limit_ma 500
  @minimum_charge_until_mv 2_000
  @maximum_charge_until_mv 4_100
  @snapshot_timeout_ms 5_000
  @dashboard_interrupts [
    :battery_inserted,
    :battery_removed,
    :charging_started,
    :charging_finished,
    :power_key_short,
    :power_key_long,
    :low_battery_warning,
    :timer_timeout
  ]

  @doc """
  Start the configured device, connect to Wi-Fi, and serve its telemetry.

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

    options =
      if @device_address == nil do
        %{i2c: i2c, model: @model}
      else
        %{i2c: i2c, model: @model, address: @device_address}
      end

    case :apowers.start_link(options) do
      {:ok, pmic} ->
        result = run(pmic, wifi_config, interval_ms)
        :ok = :apowers.stop(pmic)
        :i2c.close(i2c)
        result

      error ->
        :io.format(~c"[~s] startup failed: ~p~n", [model_label(@model), error])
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
  Apply the configured board profile and dashboard telemetry setup to a
  started device.
  """
  def setup(pmic) do
    with {:ok, model} <- :apowers.model(pmic) do
      setup(pmic, model, board_for(model))
    end
  end

  defp setup(pmic, model, board) do
    with :ok <- apply_board_profile(pmic, board),
         :ok <- configure_charger_defaults(pmic, model),
         :ok <- configure_measurements(pmic, model),
         :ok <- configure_power_defaults(pmic, model),
         :ok <- configure_watchdog_defaults(pmic, model),
         :ok <- configure_vbus_default(pmic, model) do
      :ok
    end
  end

  defp apply_board_profile(pmic, :tbeam), do: :apowers_tbeam.configure(pmic)
  defp apply_board_profile(_pmic, :generic), do: :ok

  defp configure_measurements(pmic, model) when model in [:axp192, :axp202] do
    with :ok <-
           :apowers.configure_adc(pmic, %{
             channels: :all,
             sample_rate_hz: 200,
             reset_coulomb: true
           }) do
      :apowers.set_coulomb_counter_state(pmic, :running)
    end
  end

  defp configure_measurements(pmic, :axp2101) do
    :apowers.configure_adc(pmic, %{channels: :all})
  end

  defp configure_measurements(pmic, model) when model in [:bq25896, :sy6970] do
    :apowers.configure_adc(pmic, %{conversion_mode: :continuous})
  end

  defp configure_measurements(_pmic, model) when model in [:bq27220, :ip5306], do: :ok

  defp configure_charger_defaults(pmic, model) when model in [:axp192, :axp202] do
    :apowers.configure_charger(pmic, %{
      enabled: false,
      current_ma: @default_charge_current_ma,
      target_mv: @default_charge_target_voltage_mv,
      termination_percent: 10,
      precharge_timeout_min: 40,
      constant_current_timeout_hours: 8
    })
  end

  defp configure_charger_defaults(pmic, :axp2101) do
    :apowers.configure_charger(pmic, %{
      enabled: false,
      current_ma: @default_charge_current_ma,
      target_mv: @default_charge_target_voltage_mv
    })
  end

  defp configure_charger_defaults(pmic, model) when model in [:bq25896, :sy6970] do
    :apowers.configure_charger(pmic, %{enabled: false, current_ma: 64, target_mv: 4_096})
  end

  defp configure_charger_defaults(pmic, :ip5306) do
    :apowers.configure_charger(pmic, %{enabled: false})
  end

  defp configure_charger_defaults(_pmic, :bq27220), do: :ok

  defp configure_power_defaults(pmic, model) when model in [:axp192, :axp202, :axp2101] do
    :apowers.configure_power(pmic, %{battery_detection_enabled: true})
  end

  defp configure_power_defaults(_pmic, _model), do: :ok

  defp configure_watchdog_defaults(pmic, model)
       when model in [:axp2101, :bq25896, :sy6970] do
    :apowers.configure_watchdog(pmic, %{enabled: false})
  end

  defp configure_watchdog_defaults(_pmic, _model), do: :ok

  defp configure_vbus_default(pmic, model) when model in [:axp192, :axp202, :axp2101] do
    :apowers.configure_vbus(pmic, %{current_limit_ma: @default_vbus_current_limit_ma})
  end

  defp configure_vbus_default(_pmic, _model), do: :ok

  defp run(pmic, wifi_config, interval_ms) do
    with {:ok, model} <- :apowers.model(pmic),
         :ok <- setup(pmic, model, board_for(model)),
         {:ok, {address, netmask, gateway}} <- connect_wifi(wifi_config),
         custom_charge = custom_charge(:idle, :undefined),
         initial_snapshot = snapshot(pmic, custom_charge),
         {:ok, _httpd} <- start_httpd(self(), @http_port) do
      model_name = model_label(model)

      :io.format(~c"[~s] device configured; telemetry interval=~p ms~n", [
        model_name,
        interval_ms
      ])

      :io.format(
        ~c"[~s] Wi-Fi address=~s netmask=~p gateway=~p~n",
        [model_name, format_address(address), netmask, gateway]
      )

      :io.format(
        ~c"[~s] Dashboard: http://~s:~p/index.html~n",
        [model_name, format_address(address), @http_port]
      )

      :io.format(
        ~c"[~s] JSON endpoint: http://~s:~p/api/telemetry~n",
        [model_name, format_address(address), @http_port]
      )

      log_snapshot(initial_snapshot)
      next_sample_at = :erlang.monotonic_time(:millisecond) + interval_ms
      loop(pmic, interval_ms, initial_snapshot, next_sample_at, custom_charge)
    else
      error ->
        :io.format(~c"[~s] startup failed: ~p~n", [model_label(@model), error])
        error
    end
  end

  defp board_for(model) do
    case @board do
      :auto when model == :axp192 -> :tbeam
      :auto -> :generic
      board -> board
    end
  end

  @impl true
  def handle_api_request(:get, [<<"telemetry">>], _http_request, telemetry_pid)
      when is_pid(telemetry_pid) do
    :io.format(~c"GET /api/telemetry~n", [])

    case fetch_snapshot(telemetry_pid) do
      {:ok, latest_snapshot} -> json_snapshot(latest_snapshot)
      {:error, :timeout} -> {:error, :internal_server_error}
    end
  end

  def handle_api_request(
        :post,
        [<<"telemetry">>, <<"charge-current">>, current_binary],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    case parse_charge_current(current_binary) do
      {:ok, current_ma} ->
        :io.format(~c"POST charge current limit=~p mA~n", [current_ma])

        telemetry_pid
        |> change_charge_current_limit(current_ma)
        |> control_response()

      error ->
        error
    end
  end

  def handle_api_request(
        :post,
        [<<"telemetry">>, <<"coulomb">>, <<"reset">>],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    :io.format(~c"POST reset coulomb counter~n", [])
    telemetry_pid |> reset_coulomb_counter() |> control_response()
  end

  def handle_api_request(
        :post,
        [<<"telemetry">>, <<"charge-target-voltage">>, voltage_binary],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    case parse_charge_target_voltage(voltage_binary) do
      {:ok, voltage_mv} ->
        :io.format(~c"POST charge target voltage=~p mV~n", [voltage_mv])
        telemetry_pid |> change_charge_target_voltage(voltage_mv) |> control_response()

      error ->
        error
    end
  end

  def handle_api_request(
        :post,
        [<<"telemetry">>, <<"charge-until">>, target_binary],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    case parse_charge_until_target(target_binary) do
      {:ok, target_mv} ->
        :io.format(~c"POST charge until=~p mV~n", [target_mv])
        telemetry_pid |> begin_charge_until(target_mv) |> control_response()

      error ->
        error
    end
  end

  def handle_api_request(
        :post,
        [<<"telemetry">>, <<"charging">>, action],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    case parse_charging_action(action) do
      {:ok, enabled} ->
        :io.format(~c"POST charging enabled=~p~n", [enabled])
        telemetry_pid |> change_charging_enabled(enabled) |> control_response()

      error ->
        error
    end
  end

  def handle_api_request(
        :post,
        [<<"telemetry">>, <<"vbus-current-limit">>, limit],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    case parse_vbus_current_limit(limit) do
      {:ok, current_limit} ->
        :io.format(~c"POST VBUS current limit=~p~n", [current_limit])
        telemetry_pid |> change_vbus_current_limit(current_limit) |> control_response()

      error ->
        error
    end
  end

  def handle_api_request(
        :post,
        [<<"telemetry">>, <<"coulomb">>, action],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    case parse_coulomb_action(action) do
      {:ok, state} ->
        :io.format(~c"POST coulomb counter state=~p~n", [state])
        telemetry_pid |> change_coulomb_counter_state(state) |> control_response()

      error ->
        error
    end
  end

  def handle_api_request(
        :post,
        [<<"telemetry">>, <<"features">> | control_path],
        _http_request,
        telemetry_pid
      )
      when is_pid(telemetry_pid) do
    case parse_feature_control(control_path) do
      {:ok, control} ->
        :io.format(~c"POST feature control=~p~n", [control])
        telemetry_pid |> apply_feature_control_request(control) |> control_response()

      error ->
        error
    end
  end

  def handle_api_request(method, path, _http_request, _telemetry_pid) do
    :io.format(~c"unsupported HTTP request method=~p path=~p~n", [method, path])
    {:error, :not_found}
  end

  defp control_response({:ok, latest_snapshot}), do: json_snapshot(latest_snapshot)
  defp control_response({:error, :timeout}), do: {:error, :internal_server_error}
  defp control_response({:error, {:unsupported, _feature}}), do: {:error, :bad_request}

  defp control_response({:error, {:invalid_charge_current_limit, _value}}),
    do: {:error, :bad_request}

  defp control_response({:error, {:invalid_charge_target_voltage, _value}}),
    do: {:error, :bad_request}

  defp control_response({:error, {:invalid_charge_current_ma, _value}}),
    do: {:error, :bad_request}

  defp control_response({:error, {:invalid_charge_target_mv, _value}}),
    do: {:error, :bad_request}

  defp control_response({:error, {:invalid_charge_target_mv, _value, _allowed}}),
    do: {:error, :bad_request}

  defp control_response({:error, {:unsafe_charge_target_mv, _value, _reason}}),
    do: {:error, :bad_request}

  defp control_response({:error, {:invalid_value, _key, _value, _allowed}}),
    do: {:error, :bad_request}

  defp control_response({:error, {:invalid_scratch_buffer_range, _offset, _length, _size}}),
    do: {:error, :bad_request}

  defp control_response({:error, _reason}), do: {:error, :internal_server_error}

  @doc """
  Read one telemetry snapshot from an initialized device.

  Individual values remain wrapped in `{:ok, value}` or `{:error, reason}` so
  one failed reading does not discard the rest of the snapshot.
  """
  def snapshot(pmic) do
    snapshot(pmic, custom_charge(:idle, :undefined))
  end

  defp snapshot(pmic, custom_charge) do
    status = :apowers.status(pmic)
    rails = :apowers.rails(pmic)
    measurements = :apowers.measurements(pmic)
    charger = :apowers.charger(pmic)
    vbus = :apowers.vbus(pmic)
    adc = :apowers.adc(pmic)
    coulomb = :apowers.coulomb_counter(pmic)
    capabilities = capabilities(pmic)

    %{
      timestamp_seconds: :erlang.system_time(:second),
      model: :apowers.model(pmic),
      device_status: status,
      power_status: dashboard_power_status(status),
      output_status: dashboard_output_status(rails),
      rails: rails,
      battery_voltage_mv: result_path(measurements, [:battery, :voltage_mv]),
      battery_voltage_raw: result_path(measurements, [:battery, :voltage_raw]),
      battery_voltage_high_raw: result_path(measurements, [:battery, :voltage_high_raw]),
      battery_voltage_low_raw: result_path(measurements, [:battery, :voltage_low_raw]),
      battery_current_ma:
        divide_result(result_path(measurements, [:battery, :net_current_ua]), 1_000),
      battery_charge_current_ma:
        divide_result(
          valid_measurement(measurements, [:battery, :charge_current_ua], :charge_current_valid),
          1_000
        ),
      battery_discharge_current_ma:
        divide_result(result_path(measurements, [:battery, :discharge_current_ua]), 1_000),
      charge_current_limit_ma: result_path(charger, [:current_ma]),
      charge_target_voltage_mv: result_path(charger, [:target_mv]),
      charging_enabled: result_path(charger, [:enabled]),
      battery_capacity_percent: estimated_capacity(status, measurements, capabilities),
      vbus_voltage_mv: valid_measurement(measurements, [:vbus, :voltage_mv], :voltage_valid),
      vbus_current_ma: divide_result(result_path(measurements, [:vbus, :current_ua]), 1_000),
      vbus_current_limit_ma: result_path(vbus, [:current_limit_ma]),
      acin_voltage_mv: result_path(measurements, [:acin, :voltage_mv]),
      acin_current_ma: divide_result(result_path(measurements, [:acin, :current_ua]), 1_000),
      system_voltage_mv: result_path(measurements, [:system, :voltage_mv]),
      temperature_c:
        divide_result(result_path(measurements, [:temperature, :millicelsius]), 1_000),
      ts_microvolts: result_path(measurements, [:ts, :microvolts]),
      coulomb_mah: divide_result(result_path(coulomb, [:net_microamp_hours]), 1_000),
      coulomb_counter_state: result_path(coulomb, [:state]),
      charge_coulomb_raw: result_path(coulomb, [:charge_raw]),
      discharge_coulomb_raw: result_path(coulomb, [:discharge_raw]),
      adc_sample_rate_hz: result_path(adc, [:sample_rate_hz]),
      custom_charge_target_mv: Map.get(custom_charge, :target_mv),
      custom_charge_state: Map.get(custom_charge, :state),
      capabilities: capabilities,
      protected_rails: :apowers.protected_rails(pmic),
      power_config: :apowers.power_config(pmic),
      power_key_policy: :apowers.power_key_policy(pmic),
      charging_led: :apowers.charging_led(pmic),
      timer: :apowers.timer(pmic),
      backup_charger: :apowers.backup_charger(pmic),
      interrupt_mask: :apowers.interrupt_mask(pmic),
      interrupt_status: :apowers.interrupt_status(pmic),
      scratch_buffer_hex: map_result(:apowers.scratch_buffer(pmic), &hex_binary/1),
      gpio_status: gpio_snapshot(pmic),
      pwm_status: pwm_snapshot(pmic)
    }
  end

  defp capabilities(pmic) do
    case :apowers.capabilities(pmic) do
      {:ok, capabilities} -> capabilities
      _error -> %{}
    end
  end

  defp gpio_snapshot(pmic) do
    %{
      gpio0: gpio_pin_snapshot(pmic, :gpio0),
      gpio1: gpio_pin_snapshot(pmic, :gpio1),
      gpio2: gpio_pin_snapshot(pmic, :gpio2),
      gpio3: gpio_pin_snapshot(pmic, :gpio3),
      gpio4: gpio_pin_snapshot(pmic, :gpio4),
      gpio5: gpio_pin_snapshot(pmic, :gpio5)
    }
  end

  defp gpio_pin_snapshot(pmic, pin) do
    case :apowers.gpio(pmic, pin) do
      {:ok, %{mode: :adc} = gpio} ->
        case :apowers.gpio_adc(pmic, pin) do
          {:ok, adc} -> {:ok, Map.put(gpio, :adc, adc)}
          _error -> {:ok, gpio}
        end

      result ->
        result
    end
  end

  defp pwm_snapshot(pmic) do
    %{gpio1: :apowers.pwm(pmic, :gpio1), gpio2: :apowers.pwm(pmic, :gpio2)}
  end

  defp map_result({:ok, value}, transform), do: {:ok, transform.(value)}
  defp map_result(error, _transform), do: error

  defp dashboard_power_status({:ok, status}) do
    vbus = Map.get(status, :vbus)
    acin = Map.get(status, :acin)

    {:ok,
     %{
       charging: charging_flag(status),
       battery_present: battery_presence(status),
       battery_discharging: discharging_flag(status),
       over_temperature: Map.get(status, :over_temperature),
       vbus_present: presence_flag(vbus),
       vbus_good: good_flag(vbus),
       acin_present: presence_flag(acin),
       acin_good: good_flag(acin)
     }}
  end

  defp dashboard_power_status(error), do: error

  defp charging_flag(%{charger: charger})
       when charger in [
              :charging,
              :trickle,
              :precharge,
              :fast_charge,
              :constant_current,
              :constant_voltage
            ],
       do: true

  defp charging_flag(%{charger: charger})
       when charger in [:not_charging, :full, :complete, :standby, :stopped, :no_battery],
       do: false

  defp charging_flag(_status), do: nil

  defp battery_presence(%{battery: :present}), do: true
  defp battery_presence(%{battery: :absent}), do: false
  defp battery_presence(_status), do: nil

  defp discharging_flag(%{battery_current_direction: :unknown}), do: nil

  defp discharging_flag(%{battery_current_direction: direction}),
    do: direction == :discharging

  defp discharging_flag(_status), do: nil

  defp presence_flag(:absent), do: false
  defp presence_flag(value) when value in [:present, :good], do: true
  defp presence_flag(_value), do: nil

  defp good_flag(:good), do: true
  defp good_flag(value) when value in [:present, :absent], do: false
  defp good_flag(_value), do: nil

  defp dashboard_output_status({:ok, rails}) do
    {:ok, :maps.map(fn _rail, state -> Map.get(state, :enabled) end, rails)}
  end

  defp dashboard_output_status(error), do: error

  defp estimated_capacity({:ok, %{battery: :absent}}, _measurements, _capabilities),
    do: {:error, :no_battery}

  defp estimated_capacity(_status, measurements, capabilities) do
    if :lists.member(:battery_percent, Map.get(capabilities, :measurements, [])) do
      result_path(measurements, [:battery, :percent])
    else
      voltage_capacity(measurements)
    end
  end

  defp voltage_capacity(measurements) do
    case result_path(measurements, [:battery, :voltage_mv]) do
      {:ok, voltage_mv} when is_integer(voltage_mv) ->
        :apowers_battery.estimate_percent(voltage_mv)

      error ->
        error
    end
  end

  defp result_path({:ok, value}, path), do: map_path(value, path)
  defp result_path(error, _path), do: error

  defp valid_measurement(measurements, [group, _field] = path, validity) do
    case result_path(measurements, [group, validity]) do
      {:ok, false} -> {:error, :invalid_measurement}
      _other -> result_path(measurements, path)
    end
  end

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
      [~s] t=~p s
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
        model_label(Map.get(snapshot, :model)),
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

  defp start_httpd(telemetry_pid, port) do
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

    :httpd.start(port, config)
  end

  defp loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge) do
    timeout = sample_timeout(next_sample_at)

    receive do
      {:get_telemetry_snapshot, from, reference} when is_pid(from) and is_reference(reference) ->
        send(from, {:telemetry_snapshot, reference, latest_snapshot})
        loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)

      {:set_charge_current, from, reference, current_ma}
      when is_pid(from) and is_reference(reference) ->
        case :apowers.configure_charger(pmic, %{current_ma: current_ma}) do
          :ok ->
            new_snapshot = snapshot(pmic, custom_charge)
            send(from, {:charge_current_result, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, custom_charge)

          error ->
            send(from, {:charge_current_result, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end

      {:set_charging, from, reference, enabled}
      when is_pid(from) and is_reference(reference) and is_boolean(enabled) ->
        result = :apowers.configure_charger(pmic, %{enabled: enabled})

        case result do
          :ok ->
            new_custom_charge = custom_charge(:idle, :undefined)
            new_snapshot = snapshot(pmic, new_custom_charge)
            send(from, {:charging_result, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, new_custom_charge)

          error ->
            send(from, {:charging_result, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end

      {:start_charge_until, from, reference, target_mv}
      when is_pid(from) and is_reference(reference) ->
        case start_charge_until(pmic, target_mv) do
          {:ok, new_custom_charge} ->
            new_snapshot = snapshot(pmic, new_custom_charge)
            send(from, {:charge_until_result, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, new_custom_charge)

          error ->
            send(from, {:charge_until_result, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end

      {:set_charge_target_voltage, from, reference, voltage_mv}
      when is_pid(from) and is_reference(reference) ->
        case :apowers.configure_charger(pmic, charge_target_config(pmic, voltage_mv)) do
          :ok ->
            new_custom_charge = custom_charge(:idle, :undefined)
            new_snapshot = snapshot(pmic, new_custom_charge)
            send(from, {:charge_target_voltage_result, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, new_custom_charge)

          error ->
            send(from, {:charge_target_voltage_result, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end

      {:set_vbus_current_limit, from, reference, current_limit}
      when is_pid(from) and is_reference(reference) ->
        case :apowers.configure_vbus(pmic, %{current_limit_ma: current_limit}) do
          :ok ->
            new_snapshot = snapshot(pmic, custom_charge)
            send(from, {:vbus_current_limit_result, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, custom_charge)

          error ->
            send(from, {:vbus_current_limit_result, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end

      {:set_coulomb_state, from, reference, state}
      when is_pid(from) and is_reference(reference) ->
        result = :apowers.set_coulomb_counter_state(pmic, state)

        case result do
          :ok ->
            new_snapshot = snapshot(pmic, custom_charge)
            send(from, {:coulomb_state_result, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, custom_charge)

          error ->
            send(from, {:coulomb_state_result, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end

      {:reset_coulomb, from, reference}
      when is_pid(from) and is_reference(reference) ->
        case :apowers.clear_coulomb_counter(pmic) do
          :ok ->
            new_snapshot = snapshot(pmic, custom_charge)
            send(from, {:coulomb_reset_result, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, custom_charge)

          error ->
            send(from, {:coulomb_reset_result, reference, error})
            loop(pmic, interval_ms, latest_snapshot, next_sample_at, custom_charge)
        end

      {:apply_feature, from, reference, control}
      when is_pid(from) and is_reference(reference) ->
        case apply_feature_control(pmic, control) do
          :ok when control == :sleep or control == :shutdown ->
            final_snapshot = Map.put(latest_snapshot, :power_action, control)
            send(from, {:feature_result, reference, {:ok, final_snapshot}})
            loop(pmic, interval_ms, final_snapshot, next_sample_at, custom_charge)

          :ok ->
            new_snapshot = snapshot(pmic, custom_charge)
            send(from, {:feature_result, reference, {:ok, new_snapshot}})
            loop(pmic, interval_ms, new_snapshot, next_sample_at, custom_charge)

          error ->
            send(from, {:feature_result, reference, error})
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

  defp charge_target_config(pmic, voltage_mv) do
    if unsafe_charge_target?(pmic, voltage_mv) do
      %{target_mv: voltage_mv, allow_unsafe_high_voltage: true}
    else
      %{target_mv: voltage_mv}
    end
  end

  defp unsafe_charge_target?(pmic, voltage_mv) do
    case :apowers.capability(pmic, :charger) do
      {:ok, charger} -> capability_member?(Map.get(charger, :unsafe_target_mv), voltage_mv)
      _error -> false
    end
  end

  defp capability_member?(values, value) when is_list(values),
    do: :lists.member(value, values)

  defp capability_member?(%{ranges: ranges}, value), do: ranges_include?(ranges, value)

  defp capability_member?(_capability, _value), do: false

  defp ranges_include?([], _value), do: false

  defp ranges_include?([{minimum, maximum, step} | rest], value) do
    (value >= minimum and value <= maximum and rem(value - minimum, step) == 0) or
      ranges_include?(rest, value)
  end

  defp apply_feature_control(pmic, {:charging_led, mode}) do
    :apowers.configure_charging_led(pmic, %{mode: mode})
  end

  defp apply_feature_control(pmic, {:timer, timeout_minutes}) do
    :apowers.configure_timer(pmic, %{timeout_minutes: timeout_minutes})
  end

  defp apply_feature_control(pmic, :clear_timer) do
    :apowers.clear_timer_flag(pmic)
  end

  defp apply_feature_control(
         pmic,
         {:power_key, power_on_ms, power_off_ms, irq_ms, long_press_power_off_enabled}
       ) do
    :apowers.configure_power_key(pmic, %{
      power_on_press_ms: power_on_ms,
      power_off_press_ms: power_off_ms,
      long_press_irq_ms: irq_ms,
      long_press_power_off_enabled: long_press_power_off_enabled
    })
  end

  defp apply_feature_control(pmic, {:power_key, power_on_ms, power_off_ms, irq_ms}) do
    :apowers.configure_power_key(pmic, %{
      power_on_press_ms: power_on_ms,
      power_off_press_ms: power_off_ms,
      long_press_irq_ms: irq_ms
    })
  end

  defp apply_feature_control(pmic, {:boost_keep_on, enabled}) do
    :apowers.configure_power(pmic, %{boost_keep_on_enabled: enabled})
  end

  defp apply_feature_control(
         pmic,
         {:power_policy, power_down_mv, battery_detection_enabled,
          over_temperature_shutdown_enabled}
       ) do
    :apowers.configure_power(pmic, %{
      power_down_voltage_mv: power_down_mv,
      battery_detection_enabled: battery_detection_enabled,
      over_temperature_shutdown_enabled: over_temperature_shutdown_enabled
    })
  end

  defp apply_feature_control(
         pmic,
         {:converter, dcdc1_mode, dcdc2_mode, dcdc3_mode, ramp_enabled, ramp_rate}
       ) do
    :apowers.configure_rails(pmic, %{
      dcdc1: %{work_mode: dcdc1_mode},
      dcdc2: %{
        work_mode: dcdc2_mode,
        voltage_ramp: %{
          enabled: ramp_enabled,
          microvolts_per_microsecond: ramp_rate
        }
      },
      dcdc3: %{work_mode: dcdc3_mode}
    })
  end

  defp apply_feature_control(pmic, {:converter, dcdc1_mode, dcdc2_mode, dcdc3_mode}) do
    :apowers.configure_rails(pmic, %{
      dcdc1: %{work_mode: dcdc1_mode},
      dcdc2: %{work_mode: dcdc2_mode},
      dcdc3: %{work_mode: dcdc3_mode}
    })
  end

  defp apply_feature_control(pmic, {:converter, dcdc2_mode, dcdc3_mode}) do
    :apowers.configure_rails(pmic, %{
      dcdc2: %{work_mode: dcdc2_mode},
      dcdc3: %{work_mode: dcdc3_mode}
    })
  end

  defp apply_feature_control(pmic, {:adc_rate, sample_rate_hz}) do
    :apowers.configure_adc(pmic, %{sample_rate_hz: sample_rate_hz, reset_coulomb: true})
  end

  defp apply_feature_control(pmic, {:backup_charger, enabled, target_mv, current_ua}) do
    :apowers.configure_backup_charger(pmic, %{
      enabled: enabled,
      target_mv: target_mv,
      current_ua: current_ua
    })
  end

  defp apply_feature_control(pmic, {:backup_charger, enabled, target_mv}) do
    :apowers.configure_backup_charger(pmic, %{
      enabled: enabled,
      target_mv: target_mv
    })
  end

  defp apply_feature_control(pmic, :monitor_interrupts) do
    :apowers.enable_interrupts(pmic, dashboard_interrupts(pmic))
  end

  defp apply_feature_control(pmic, :disable_interrupts) do
    :apowers.disable_interrupts(pmic, :all)
  end

  defp apply_feature_control(pmic, :clear_interrupts) do
    :apowers.clear_interrupts(pmic)
  end

  defp apply_feature_control(pmic, {:scratch_buffer, data}) do
    :apowers.write_scratch_buffer(pmic, 0, data)
  end

  defp apply_feature_control(pmic, {:gpio, pin, config}) do
    :apowers.configure_gpio(pmic, pin, config)
  end

  defp apply_feature_control(pmic, {:pwm, pin, divider, period, active}) do
    :apowers.configure_pwm(pmic, pin, %{
      clock_divider: divider,
      period_ticks: period,
      active_ticks: active
    })
  end

  defp apply_feature_control(pmic, :sleep) do
    :apowers.sleep(pmic)
  end

  defp apply_feature_control(pmic, :shutdown) do
    :apowers.shutdown(pmic)
  end

  defp dashboard_interrupts(pmic) do
    case :apowers.capability(pmic, :interrupts) do
      {:ok, events} ->
        :lists.filter(fn event -> :lists.member(event, events) end, @dashboard_interrupts)

      _error ->
        []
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
    case charge_until_hardware_target(pmic) do
      nil ->
        evaluate_charge_until(pmic, target_mv, true)

      hardware_target ->
        case :apowers.configure_charger(pmic, %{target_mv: hardware_target}) do
          :ok -> evaluate_charge_until(pmic, target_mv, true)
          error -> error
        end
    end
  end

  defp charge_until_hardware_target(pmic) do
    case :apowers.capability(pmic, :charger) do
      {:ok, charger} ->
        largest_target_at_most(Map.get(charger, :target_mv), @maximum_charge_until_mv)

      _error ->
        nil
    end
  end

  defp largest_target_at_most(values, ceiling) when is_list(values) do
    largest_target(values, ceiling, nil)
  end

  defp largest_target_at_most(%{ranges: ranges}, ceiling) do
    largest_range_target(ranges, ceiling, nil)
  end

  defp largest_target_at_most(_capability, _ceiling), do: nil

  defp largest_target([], _ceiling, best), do: best

  defp largest_target([value | rest], ceiling, best) do
    next =
      if value <= ceiling and (best == nil or value > best) do
        value
      else
        best
      end

    largest_target(rest, ceiling, next)
  end

  defp largest_range_target([], _ceiling, best), do: best

  defp largest_range_target([{minimum, maximum, step} | rest], ceiling, best) do
    candidate = minimum + div(min(ceiling, maximum) - minimum, step) * step

    next =
      if candidate >= minimum and (best == nil or candidate > best) do
        candidate
      else
        best
      end

    largest_range_target(rest, ceiling, next)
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
      {:ok, %{battery: :absent}} ->
        stop_charge_until(pmic, target_mv, :no_battery)

      {:ok, _status} ->
        evaluate_charge_until_voltage(pmic, target_mv, enable_if_below)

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
    send(telemetry_pid, {:get_telemetry_snapshot, self(), reference})

    receive do
      {:telemetry_snapshot, ^reference, latest_snapshot} -> {:ok, latest_snapshot}
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp change_charge_current_limit(telemetry_pid, current_ma) do
    reference = make_ref()
    send(telemetry_pid, {:set_charge_current, self(), reference, current_ma})

    receive do
      {:charge_current_result, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp reset_coulomb_counter(telemetry_pid) do
    reference = make_ref()
    send(telemetry_pid, {:reset_coulomb, self(), reference})

    receive do
      {:coulomb_reset_result, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp change_charging_enabled(telemetry_pid, enabled) do
    reference = make_ref()
    send(telemetry_pid, {:set_charging, self(), reference, enabled})

    receive do
      {:charging_result, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp begin_charge_until(telemetry_pid, target_mv) do
    reference = make_ref()
    send(telemetry_pid, {:start_charge_until, self(), reference, target_mv})

    receive do
      {:charge_until_result, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp change_charge_target_voltage(telemetry_pid, voltage_mv) do
    reference = make_ref()

    send(
      telemetry_pid,
      {:set_charge_target_voltage, self(), reference, voltage_mv}
    )

    receive do
      {:charge_target_voltage_result, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp change_vbus_current_limit(telemetry_pid, current_limit) do
    reference = make_ref()
    send(telemetry_pid, {:set_vbus_current_limit, self(), reference, current_limit})

    receive do
      {:vbus_current_limit_result, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp change_coulomb_counter_state(telemetry_pid, state) do
    reference = make_ref()
    send(telemetry_pid, {:set_coulomb_state, self(), reference, state})

    receive do
      {:coulomb_state_result, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp apply_feature_control_request(telemetry_pid, control) do
    reference = make_ref()
    send(telemetry_pid, {:apply_feature, self(), reference, control})

    receive do
      {:feature_result, ^reference, result} -> result
    after
      @snapshot_timeout_ms -> {:error, :timeout}
    end
  end

  defp parse_feature_control([<<"charging-led">>, mode]) do
    case parse_charging_led_mode(mode) do
      {:ok, value} -> {:ok, {:charging_led, value}}
      error -> error
    end
  end

  defp parse_feature_control([<<"timer">>, <<"clear">>]), do: {:ok, :clear_timer}

  defp parse_feature_control([<<"timer">>, timeout]) do
    case parse_timer_timeout(timeout) do
      {:ok, value} -> {:ok, {:timer, value}}
      error -> error
    end
  end

  defp parse_feature_control([
         <<"power-key">>,
         power_on,
         power_off,
         irq,
         long_press_power_off
       ]) do
    with {:ok, power_on_ms} <- parse_integer_member(power_on, [128, 512, 1000, 2000]),
         {:ok, power_off_ms} <- parse_integer_member(power_off, [4000, 6000, 8000, 10000]),
         {:ok, irq_ms} <- parse_integer_member(irq, [1000, 1500, 2000, 2500]),
         {:ok, long_press_enabled} <- parse_boolean(long_press_power_off) do
      {:ok, {:power_key, power_on_ms, power_off_ms, irq_ms, long_press_enabled}}
    end
  end

  defp parse_feature_control([<<"power-key">>, power_on, power_off, irq]) do
    with {:ok, power_on_ms} <- parse_integer_member(power_on, [128, 512, 1000, 2000]),
         {:ok, power_off_ms} <- parse_integer_member(power_off, [4000, 6000, 8000, 10000]),
         {:ok, irq_ms} <- parse_integer_member(irq, [1000, 1500, 2000, 2500]) do
      {:ok, {:power_key, power_on_ms, power_off_ms, irq_ms}}
    end
  end

  defp parse_feature_control([<<"boost-keep-on">>, enabled]) do
    with {:ok, value} <- parse_boolean(enabled) do
      {:ok, {:boost_keep_on, value}}
    end
  end

  defp parse_feature_control([
         <<"power-policy">>,
         power_down,
         battery_detection,
         over_temperature_shutdown
       ]) do
    with {:ok, power_down_mv} <- parse_integer_range(power_down, 2600, 3300, 100),
         {:ok, battery_detection_enabled} <- parse_boolean(battery_detection),
         {:ok, over_temperature_shutdown_enabled} <-
           parse_boolean(over_temperature_shutdown) do
      {:ok,
       {:power_policy, power_down_mv, battery_detection_enabled,
        over_temperature_shutdown_enabled}}
    end
  end

  defp parse_feature_control([
         <<"converter">>,
         dcdc1,
         dcdc2,
         dcdc3,
         ramp_enabled,
         ramp_rate
       ]) do
    with {:ok, dcdc1_mode} <- parse_work_mode(dcdc1),
         {:ok, dcdc2_mode} <- parse_work_mode(dcdc2),
         {:ok, dcdc3_mode} <- parse_work_mode(dcdc3),
         {:ok, enabled} <- parse_boolean(ramp_enabled),
         {:ok, rate} <- parse_integer_member(ramp_rate, [800, 1600]) do
      {:ok, {:converter, dcdc1_mode, dcdc2_mode, dcdc3_mode, enabled, rate}}
    end
  end

  defp parse_feature_control([<<"converter">>, dcdc1, dcdc2, dcdc3]) do
    with {:ok, dcdc1_mode} <- parse_work_mode(dcdc1),
         {:ok, dcdc2_mode} <- parse_work_mode(dcdc2),
         {:ok, dcdc3_mode} <- parse_work_mode(dcdc3) do
      {:ok, {:converter, dcdc1_mode, dcdc2_mode, dcdc3_mode}}
    end
  end

  defp parse_feature_control([<<"converter">>, dcdc2, dcdc3]) do
    with {:ok, dcdc2_mode} <- parse_work_mode(dcdc2),
         {:ok, dcdc3_mode} <- parse_work_mode(dcdc3) do
      {:ok, {:converter, dcdc2_mode, dcdc3_mode}}
    end
  end

  defp parse_feature_control([<<"adc-rate">>, rate]) do
    case parse_integer_member(rate, [25, 50, 100, 200]) do
      {:ok, value} -> {:ok, {:adc_rate, value}}
      error -> error
    end
  end

  defp parse_feature_control([<<"backup-charger">>, enabled, target, current]) do
    with {:ok, enabled_value} <- parse_boolean(enabled),
         {:ok, target_mv} <- parse_integer_range(target, 2500, 3600, 100),
         {:ok, current_ua} <- parse_integer_member(current, [50, 100, 200, 400]) do
      {:ok, {:backup_charger, enabled_value, target_mv, current_ua}}
    end
  end

  defp parse_feature_control([<<"backup-charger">>, enabled, target]) do
    with {:ok, enabled_value} <- parse_boolean(enabled),
         {:ok, target_mv} <- parse_integer_range(target, 2500, 3600, 100) do
      {:ok, {:backup_charger, enabled_value, target_mv}}
    end
  end

  defp parse_feature_control([<<"interrupts">>, <<"monitor">>]),
    do: {:ok, :monitor_interrupts}

  defp parse_feature_control([<<"interrupts">>, <<"disable">>]),
    do: {:ok, :disable_interrupts}

  defp parse_feature_control([<<"interrupts">>, <<"clear">>]),
    do: {:ok, :clear_interrupts}

  defp parse_feature_control([<<"scratch">>, hex]) do
    case parse_hex_binary(hex) do
      {:ok, data} -> {:ok, {:scratch_buffer, data}}
      error -> error
    end
  end

  defp parse_feature_control([<<"gpio">>, pin, <<"input">>, pull]) do
    with {:ok, pin_value} <- parse_safe_gpio_pin(pin),
         {:ok, pull_value} <- parse_gpio_pull(pull) do
      {:ok, {:gpio, pin_value, %{mode: :input, pull: pull_value}}}
    end
  end

  defp parse_feature_control([<<"gpio">>, pin, <<"open-drain">>, output]) do
    with {:ok, pin_value} <- parse_safe_gpio_pin(pin),
         {:ok, output_value} <- parse_gpio_output(output) do
      {:ok, {:gpio, pin_value, %{mode: :open_drain, output: output_value}}}
    end
  end

  defp parse_feature_control([<<"gpio">>, pin, <<"adc">>, range]) do
    with {:ok, pin_value} <- parse_safe_gpio_pin(pin),
         {:ok, input_range} <- parse_gpio_adc_range(range) do
      {:ok, {:gpio, pin_value, %{mode: :adc, input_range_microvolts: input_range}}}
    end
  end

  defp parse_feature_control([<<"pwm">>, pin, divider, period, active]) do
    with {:ok, pin_value} <- parse_safe_gpio_pin(pin),
         {:ok, divider_value} <- parse_integer_range(divider, 1, 256, 1),
         {:ok, period_value} <- parse_integer_range(period, 1, 255, 1),
         {:ok, active_value} <- parse_integer_range(active, 0, period_value, 1) do
      {:ok, {:pwm, pin_value, divider_value, period_value, active_value}}
    end
  end

  defp parse_feature_control([<<"power-action">>, <<"sleep">>]), do: {:ok, :sleep}
  defp parse_feature_control([<<"power-action">>, <<"shutdown">>]), do: {:ok, :shutdown}
  defp parse_feature_control(_control_path), do: {:error, :bad_request}

  defp parse_charging_led_mode(<<"charger">>), do: {:ok, :charger}
  defp parse_charging_led_mode(<<"off">>), do: {:ok, :off}
  defp parse_charging_led_mode(<<"blink_1hz">>), do: {:ok, :blink_1hz}
  defp parse_charging_led_mode(<<"blink_4hz">>), do: {:ok, :blink_4hz}
  defp parse_charging_led_mode(<<"on">>), do: {:ok, :on}
  defp parse_charging_led_mode(_mode), do: {:error, :bad_request}

  defp parse_timer_timeout(<<"disabled">>), do: {:ok, :disabled}
  defp parse_timer_timeout(timeout), do: parse_integer_range(timeout, 1, 127, 1)

  defp parse_work_mode(<<"automatic">>), do: {:ok, :automatic}
  defp parse_work_mode(<<"pwm">>), do: {:ok, :pwm}
  defp parse_work_mode(_mode), do: {:error, :bad_request}

  defp parse_boolean(<<"true">>), do: {:ok, true}
  defp parse_boolean(<<"false">>), do: {:ok, false}
  defp parse_boolean(_value), do: {:error, :bad_request}

  defp parse_safe_gpio_pin(<<"gpio1">>), do: {:ok, :gpio1}
  defp parse_safe_gpio_pin(<<"gpio2">>), do: {:ok, :gpio2}
  defp parse_safe_gpio_pin(_pin), do: {:error, :bad_request}

  defp parse_gpio_pull(<<"none">>), do: {:ok, :none}
  defp parse_gpio_pull(<<"down">>), do: {:ok, :down}
  defp parse_gpio_pull(_pull), do: {:error, :bad_request}

  defp parse_gpio_output(<<"low">>), do: {:ok, :low}
  defp parse_gpio_output(<<"high_impedance">>), do: {:ok, :high_impedance}
  defp parse_gpio_output(_output), do: {:error, :bad_request}

  defp parse_gpio_adc_range(<<"low">>), do: {:ok, {0, 2_047_500}}
  defp parse_gpio_adc_range(<<"high">>), do: {:ok, {700_000, 2_747_500}}
  defp parse_gpio_adc_range(_range), do: {:error, :bad_request}

  defp parse_integer_member(binary, allowed) do
    case parse_integer(binary) do
      {:ok, value} ->
        if :lists.member(value, allowed), do: {:ok, value}, else: {:error, :bad_request}

      error ->
        error
    end
  end

  defp parse_integer_range(binary, minimum, maximum, step) do
    case parse_integer(binary) do
      {:ok, value}
      when value >= minimum and value <= maximum and rem(value - minimum, step) == 0 ->
        {:ok, value}

      _error ->
        {:error, :bad_request}
    end
  end

  defp parse_integer(binary) do
    try do
      {:ok, :erlang.binary_to_integer(binary)}
    catch
      _kind, _reason -> {:error, :bad_request}
    end
  end

  defp parse_hex_binary(binary)
       when is_binary(binary) and byte_size(binary) > 0 and byte_size(binary) <= 24 and
              rem(byte_size(binary), 2) == 0 do
    parse_hex_binary(binary, [])
  end

  defp parse_hex_binary(_binary), do: {:error, :bad_request}

  defp parse_hex_binary(<<>>, bytes),
    do: {:ok, bytes |> :lists.reverse() |> :erlang.list_to_binary()}

  defp parse_hex_binary(<<high, low, rest::binary>>, bytes) do
    case {hex_nibble(high), hex_nibble(low)} do
      {{:ok, high_value}, {:ok, low_value}} ->
        parse_hex_binary(rest, [high_value * 16 + low_value | bytes])

      _error ->
        {:error, :bad_request}
    end
  end

  defp hex_nibble(character) when character >= ?0 and character <= ?9,
    do: {:ok, character - ?0}

  defp hex_nibble(character) when character >= ?A and character <= ?F,
    do: {:ok, character - ?A + 10}

  defp hex_nibble(character) when character >= ?a and character <= ?f,
    do: {:ok, character - ?a + 10}

  defp hex_nibble(_character), do: :error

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

  defp parse_charge_target_voltage(voltage_binary) do
    case parse_integer(voltage_binary) do
      {:ok, voltage_mv} when voltage_mv >= 3_000 and voltage_mv <= 5_000 -> {:ok, voltage_mv}
      _error -> {:error, :bad_request}
    end
  end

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

  defp parse_vbus_current_limit(<<"unlimited">>), do: {:ok, :unlimited}

  defp parse_vbus_current_limit(limit) do
    case parse_integer(limit) do
      {:ok, value} when value >= 0 and value <= 5_000 -> {:ok, value}
      _error -> {:error, :bad_request}
    end
  end

  defp parse_coulomb_action(<<"resume">>), do: {:ok, :running}
  defp parse_coulomb_action(<<"pause">>), do: {:ok, :suspended}
  defp parse_coulomb_action(_action), do: {:error, :bad_request}

  defp hex_binary(binary) when is_binary(binary) do
    binary
    |> hex_bytes()
    |> :erlang.iolist_to_binary()
  end

  defp hex_bytes(<<byte, rest::binary>>) do
    [hex_digit(div(byte, 16)), hex_digit(rem(byte, 16)) | hex_bytes(rest)]
  end

  defp hex_bytes(<<>>), do: []

  defp hex_digit(value) when value < 10, do: ?0 + value
  defp hex_digit(value), do: ?A + value - 10

  # Bypass atomvm_lib's encoder: it treats byte lists (including []) as
  # unescaped strings. Telemetry lists are always arrays; strings are binaries.
  defp json_snapshot(snapshot) do
    {:close, %{~c"Content-Type" => ~c"application/json"}, json_encode(json_value(snapshot))}
  end

  defp json_encode(:null), do: "null"
  defp json_encode(true), do: "true"
  defp json_encode(false), do: "false"
  defp json_encode(value) when is_integer(value), do: :erlang.integer_to_binary(value)

  defp json_encode(value) when is_float(value),
    do: :erlang.float_to_binary(value, [{:decimals, 32}, :compact])

  defp json_encode(value) when is_atom(value),
    do: json_encode(:erlang.atom_to_binary(value, :utf8))

  defp json_encode(value) when is_binary(value), do: [?", json_escape(value), ?"]

  defp json_encode(value) when is_list(value) do
    [?[, json_sequence(:lists.map(&json_encode/1, value)), ?]]
  end

  defp json_encode(value) when is_map(value) do
    entries =
      :maps.fold(
        fn key, item, acc -> [[json_encode(key), ?:, json_encode(item)] | acc] end,
        [],
        value
      )

    [?{, json_sequence(entries), ?}]
  end

  defp json_sequence([]), do: []
  defp json_sequence([item]), do: item
  defp json_sequence([item | rest]), do: [item, ?,, json_sequence(rest)]

  defp json_escape(<<>>), do: []
  defp json_escape(<<?", rest::binary>>), do: ["\\\"" | json_escape(rest)]
  defp json_escape(<<?\\, rest::binary>>), do: ["\\\\" | json_escape(rest)]

  defp json_escape(<<byte, rest::binary>>) when byte < 32,
    do: ["\\u00", hex_digit(div(byte, 16)), hex_digit(rem(byte, 16)) | json_escape(rest)]

  defp json_escape(<<byte, rest::binary>>), do: [byte | json_escape(rest)]

  defp json_value({:ok, result}), do: json_value(result)
  defp json_value({:error, reason}), do: %{error: json_error(reason)}

  defp json_value(value) when is_map(value) do
    :maps.fold(
      fn key, nested_value, acc -> Map.put(acc, key, json_value(nested_value)) end,
      %{},
      value
    )
  end

  defp json_value(value) when is_tuple(value),
    do: value |> :erlang.tuple_to_list() |> json_value()

  defp json_value(nil), do: :null

  defp json_value(value) when is_list(value),
    do: :lists.map(fn nested_value -> json_value(nested_value) end, value)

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

  defp json_error(reason), do: :erlang.iolist_to_binary(:io_lib.format(~c"~p", [reason]))

  defp format_address({a, b, c, d}) do
    :io_lib.format(~c"~p.~p.~p.~p", [a, b, c, d])
  end

  defp format_address(address), do: :io_lib.format(~c"~p", [address])

  defp model_label({:ok, model}), do: model_label(model)
  defp model_label(:axp192), do: ~c"AXP192"
  defp model_label(:axp202), do: ~c"AXP202"
  defp model_label(:axp2101), do: ~c"AXP2101"
  defp model_label(:bq25896), do: ~c"BQ25896"
  defp model_label(:bq27220), do: ~c"BQ27220"
  defp model_label(:ip5306), do: ~c"IP5306"
  defp model_label(:sy6970), do: ~c"SY6970"
  defp model_label(_model), do: ~c"APOWERS"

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
