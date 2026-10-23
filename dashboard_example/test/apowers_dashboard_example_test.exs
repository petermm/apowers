defmodule APowersDashboardExampleTest do
  use ExUnit.Case, async: true

  alias APowersDashboardExample, as: Dashboard
  alias APowersDashboardExampleTest.FakeDevice

  test "feature routes translate validated paths into APowers controls" do
    cases = [
      {["charging-led", "blink_1hz"], {:charging_led, :blink_1hz}},
      {["timer", "42"], {:timer, 42}},
      {["power-key", "512", "6000", "1500", "false"], {:power_key, 512, 6000, 1500, false}},
      {["power-key", "512", "6000", "1500"], {:power_key, 512, 6000, 1500}},
      {["power-policy", "3000", "true", "true"], {:power_policy, 3000, true, true}},
      {["boost-keep-on", "true"], {:boost_keep_on, true}},
      {["boost-keep-on", "false"], {:boost_keep_on, false}},
      {["converter", "automatic", "pwm", "automatic", "true", "800"],
       {:converter, :automatic, :pwm, :automatic, true, 800}},
      {["converter", "automatic", "pwm", "automatic"],
       {:converter, :automatic, :pwm, :automatic}},
      {["converter", "pwm", "automatic"], {:converter, :pwm, :automatic}},
      {["adc-rate", "100"], {:adc_rate, 100}},
      {["backup-charger", "false", "3100", "100"], {:backup_charger, false, 3100, 100}},
      {["backup-charger", "true", "3000"], {:backup_charger, true, 3000}},
      {["interrupts", "monitor"], :monitor_interrupts},
      {["scratch", "A10B"], {:scratch_buffer, <<0xA1, 0x0B>>}},
      {["scratch", "00112233445566778899AABB"],
       {:scratch_buffer,
        <<0x00, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77, 0x88, 0x99, 0xAA, 0xBB>>}},
      {["gpio", "gpio1", "adc", "high"],
       {:gpio, :gpio1, %{mode: :adc, input_range_microvolts: {700_000, 2_747_500}}}},
      {["pwm", "gpio2", "10", "100", "25"], {:pwm, :gpio2, 10, 100, 25}},
      {["power-action", "sleep"], :sleep}
    ]

    Enum.each(cases, fn {path, expected_control} ->
      assert_feature_control(path, expected_control)
    end)
  end

  test "feature routes reject unsafe pins and out-of-range values" do
    invalid_paths = [
      ["timer", "0"],
      ["adc-rate", "400"],
      ["gpio", "gpio0", "input", "none"],
      ["pwm", "gpio1", "10", "25", "26"],
      ["scratch", "A"],
      ["scratch", "00112233445566778899AABBCC"],
      ["converter", "pwm", "invalid"],
      ["power-key", "512", "6000", "3000"],
      ["power-policy", "2500", "true", "true"],
      ["boost-keep-on", "1"],
      ["backup-charger", "false", "3700", "100"]
    ]

    Enum.each(invalid_paths, fn path ->
      assert {:error, :bad_request} =
               Dashboard.handle_api_request(:post, api_path(path), %{}, self())
    end)
  end

  test "telemetry route returns the latest snapshot as JSON" do
    telemetry =
      spawn(fn ->
        receive do
          {:get_telemetry_snapshot, from, reference} ->
            send(
              from,
              {:telemetry_snapshot, reference,
               %{
                 model: :axp192,
                 capabilities: %{model: :axp192, features: [:charger]},
                 optional: nil
               }}
            )
        end
      end)

    assert %{
             "model" => "axp192",
             "capabilities" => %{"features" => ["charger"]},
             "optional" => :null
           } = request_json(:get, ["telemetry"], telemetry)
  end

  test "feature responses normalize optional values and tuple ranges for JSON" do
    telemetry =
      fake_telemetry(self(), :clear_timer, %{
        optional: nil,
        range: {0, 2_047_500},
        modes: [:input, :adc]
      })

    assert %{"optional" => :null, "range" => [0, 2_047_500], "modes" => ["input", "adc"]} =
             request_json(:post, api_path(["timer", "clear"]), telemetry)

    assert_receive {:feature_control, :clear_timer}
  end

  test "HTTP JSON preserves arrays and escapes strings for every compiled model" do
    for backend <- [
          :apowers_axp192,
          :apowers_axp202,
          :apowers_axp2101,
          :apowers_bq25896,
          :apowers_bq27220,
          :apowers_ip5306,
          :apowers_sy6970
        ],
        Code.ensure_loaded?(backend) do
      capabilities = backend.capabilities()

      telemetry =
        fake_telemetry(self(), :clear_timer, %{
          "key\"\\\n" => "value\"\\\n\r\t\b\f\u0000 café",
          capabilities: capabilities,
          bytes: [0, 20, 50, 200, 255],
          empty: [],
          error: {:error, {:invalid_value, "quoted\"value"}},
          numeric: [12, -7, 1.25]
        })

      result = request_json(:post, api_path(["timer", "clear"]), telemetry)
      assert result["capabilities"]["model"] == Atom.to_string(capabilities.model)
      assert result["bytes"] == [0, 20, 50, 200, 255]
      assert result["empty"] == []
      assert result["key\"\\\n"] == "value\"\\\n\r\t\b\f\u0000 café"
      assert is_binary(result["error"]["error"])
      assert result["numeric"] == [12, -7, 1.25]
      assert_receive {:feature_control, :clear_timer}
    end
  end

  test "unsupported controls become bad requests instead of server errors" do
    telemetry = fake_telemetry_result(self(), {:error, {:unsupported, :timer}})

    assert {:error, :bad_request} =
             Dashboard.handle_api_request(
               :post,
               api_path(["timer", "10"]),
               %{},
               telemetry
             )
  end

  test "scratch writes beyond the active device buffer become bad requests" do
    telemetry = fake_telemetry_result(self(), {:error, {:invalid_scratch_buffer_range, 0, 7, 6}})

    assert {:error, :bad_request} =
             Dashboard.handle_api_request(
               :post,
               api_path(["scratch", "00112233445566"]),
               %{},
               telemetry
             )
  end

  test "snapshot normalizes a charger without AXP-specific status fields" do
    capabilities = %{
      model: :bq25896,
      rails: %{},
      measurements: [:battery_voltage, :battery_current, :system_voltage, :ts, :vbus],
      features: [:adc, :charger, :vbus_limits]
    }

    device =
      fake_device(%{
        model: {:ok, :bq25896},
        capabilities: {:ok, capabilities},
        status:
          {:ok,
           %{
             vbus: :good,
             charger: :fast_charge,
             battery_current_direction: :charging,
             input_current_limited: false
           }},
        rails: {:ok, %{}},
        measurements:
          {:ok,
           %{
             battery: %{voltage_mv: 4_000, charge_current_ua: 500_000},
             system: %{voltage_mv: 3_800},
             vbus: %{voltage_mv: 5_000}
           }},
        charger: {:ok, %{enabled: true, current_ma: 960, target_mv: 4_112}},
        vbus: {:ok, %{current_limit_ma: 900}},
        adc: {:ok, %{conversion_mode: :continuous}}
      })

    snapshot = Dashboard.snapshot(device)

    assert snapshot.power_status ==
             {:ok,
              %{
                charging: true,
                battery_present: nil,
                battery_discharging: false,
                over_temperature: nil,
                vbus_present: true,
                vbus_good: true,
                acin_present: nil,
                acin_good: nil
              }}

    assert snapshot.output_status == {:ok, %{}}
    assert snapshot.rails == {:ok, %{}}
    assert snapshot.charge_current_limit_ma == {:ok, 960}
    assert snapshot.charge_target_voltage_mv == {:ok, 4_112}
    assert snapshot.battery_voltage_mv == {:ok, 4_000}
    assert snapshot.vbus_current_limit_ma == {:ok, 900}
    assert snapshot.battery_capacity_percent == :apowers_battery.estimate_percent(4_000)
  end

  test "snapshot prefers a fuel gauge percentage over a voltage estimate" do
    capabilities = %{
      model: :bq27220,
      rails: %{},
      measurements: [:battery_voltage, :battery_current, :battery_percent, :temperature],
      features: []
    }

    device =
      fake_device(%{
        model: {:ok, :bq27220},
        capabilities: {:ok, capabilities},
        status: {:ok, %{battery: :present, battery_current_direction: :discharging}},
        rails: {:ok, %{}},
        measurements:
          {:ok,
           %{
             battery: %{voltage_mv: 3_700, net_current_ua: -120_000, percent: 73},
             temperature: %{millicelsius: 21_500}
           }}
      })

    snapshot = Dashboard.snapshot(device)

    assert snapshot.battery_capacity_percent == {:ok, 73}
    assert snapshot.battery_current_ma == {:ok, -120.0}
    assert snapshot.temperature_c == {:ok, 21.5}

    assert snapshot.power_status ==
             {:ok,
              %{
                charging: nil,
                battery_present: true,
                battery_discharging: true,
                over_temperature: nil,
                vbus_present: nil,
                vbus_good: nil,
                acin_present: nil,
                acin_good: nil
              }}

    :sys.replace_state(device, &Map.put(&1, :status, {:ok, %{battery: :absent}}))
    assert Dashboard.snapshot(device).battery_capacity_percent == {:error, :no_battery}
  end

  test "snapshot suppresses explicitly invalid charger measurements only" do
    device = fake_device(%{})

    for {current_valid, vbus_valid, expected_current, expected_vbus} <- [
          {false, true, {:error, :invalid_measurement}, {:ok, 4_900}},
          {true, false, {:ok, 350.0}, {:error, :invalid_measurement}},
          {true, true, {:ok, 350.0}, {:ok, 4_900}},
          {nil, nil, {:ok, 350.0}, {:ok, 4_900}}
        ] do
      battery = %{charge_current_ua: 350_000}
      vbus = %{voltage_mv: 4_900}

      battery =
        if current_valid == nil,
          do: battery,
          else: Map.put(battery, :charge_current_valid, current_valid)

      vbus = if vbus_valid == nil, do: vbus, else: Map.put(vbus, :voltage_valid, vbus_valid)

      :sys.replace_state(device, fn replies ->
        Map.put(replies, :measurements, {:ok, %{battery: battery, vbus: vbus}})
      end)

      snapshot = Dashboard.snapshot(device)
      assert snapshot.battery_charge_current_ma == expected_current
      assert snapshot.vbus_voltage_mv == expected_vbus
    end
  end

  test "snapshot recognizes AXP2101 charging phases and stopped state" do
    device = fake_device(%{status: {:ok, %{}}})

    for {phase, expected} <- [
          trickle: true,
          precharge: true,
          constant_current: true,
          constant_voltage: true,
          complete: false,
          stopped: false,
          no_battery: false,
          unknown: nil
        ] do
      :sys.replace_state(device, &Map.put(&1, :status, {:ok, %{charger: phase}}))
      assert {:ok, %{charging: ^expected}} = Dashboard.snapshot(device).power_status
    end
  end

  @tag skip: not Code.ensure_loaded?(:apowers_ip5306)
  test "IP5306 setup disables charging without changing power policy and retains status" do
    for initial <- [0xFF, 0xFD] do
      table = :apowers_test_transport.start(%{0x75 => %{0x00 => initial}})

      {:ok, device} =
        :apowers.start_link(%{
          transport: :apowers_test_transport,
          handle: table,
          model: :ip5306,
          retries: 0
        })

      try do
        assert :ok = Dashboard.setup(device)
        assert :apowers_test_transport.register(table, 0x75, 0x00) == initial - 0x10

        for {charge, full, load, phase, charging} <- [
              {0, 0x08, 0x04, :not_charging, false},
              {0x08, 0, 0, :charging, true},
              {0x08, 0x08, 0x04, :full, false}
            ] do
          :apowers_test_transport.put_register(table, 0x75, 0x70, charge)
          :apowers_test_transport.put_register(table, 0x75, 0x71, full)
          :apowers_test_transport.put_register(table, 0x75, 0x72, load)
          snapshot = Dashboard.snapshot(device)

          assert snapshot.model == {:ok, :ip5306}
          assert snapshot.charging_enabled == {:ok, false}
          assert {:ok, %{boost_keep_on_enabled: keep_on}} = snapshot.power_config
          assert keep_on == (initial == 0xFF)

          assert {:ok, %{charger: ^phase, full_charge: is_full, output_load: output_load}} =
                   snapshot.device_status

          assert is_full == (full == 0x08)
          assert output_load == if(load == 0x04, do: :light, else: :heavy)

          assert {:ok,
                  %{
                    charging: ^charging,
                    battery_present: nil,
                    battery_discharging: nil,
                    vbus_present: nil
                  }} = snapshot.power_status

          assert {:error, _} = snapshot.battery_voltage_mv
          assert {:error, _} = snapshot.battery_capacity_percent
          assert snapshot.rails == {:ok, %{}}
        end
      after
        :apowers.stop(device)
        :apowers_test_transport.stop(table)
      end
    end
  end

  @tag skip: not (Code.ensure_loaded?(:apowers_bq25896) and Code.ensure_loaded?(:apowers_sy6970))
  test "setup replaces inherited BQ and SY charger limits before enabling" do
    for {model, address, chip_id} <- [{:bq25896, 0x6B, 0}, {:sy6970, 0x6A, 8}] do
      table =
        :apowers_test_transport.start(%{
          address => %{0x14 => chip_id, 0x04 => 47, 0x06 => 192, device: model}
        })

      {:ok, device} =
        :apowers.start_link(%{
          transport: :apowers_test_transport,
          handle: table,
          model: model,
          retry_delay_ms: 0
        })

      try do
        assert :ok = Dashboard.setup(device)

        assert {:ok, %{enabled: false, current_ma: 64, target_mv: 4096}} =
                 :apowers.charger(device)

        assert :ok = :apowers.configure_charger(device, %{enabled: true})
        assert {:ok, %{enabled: true, current_ma: 64, target_mv: 4096}} = :apowers.charger(device)
      after
        :apowers.stop(device)
        :apowers_test_transport.stop(table)
      end
    end
  end

  @tag skip: not Code.ensure_loaded?(:apowers_axp192)
  test "setup disables inherited charging even when ADC configuration fails" do
    table = :apowers_test_transport.start(%{0x34 => %{0x03 => 0x03, 0x33 => 0x80}})

    {:ok, device} =
      :apowers.start_link(%{
        transport: :apowers_test_transport,
        handle: table,
        model: :axp192,
        retries: 0
      })

    try do
      assert {:ok, %{enabled: true}} = :apowers.charger(device)
      :ok = :apowers_test_transport.fail_next_reads(table, 0x34, 0x82, 1)
      assert {:error, _reason} = Dashboard.setup(device)

      assert {:ok, %{enabled: false, current_ma: 100, target_mv: 4_100}} =
               :apowers.charger(device)
    after
      :apowers.stop(device)
      :apowers_test_transport.stop(table)
    end
  end

  defp assert_feature_control(path, expected_control) do
    telemetry = fake_telemetry(self(), expected_control, %{applied: true})

    assert %{"applied" => true} = request_json(:post, api_path(path), telemetry)

    assert_receive {:feature_control, ^expected_control}
  end

  defp request_json(method, path, telemetry) do
    {:ok, handler} =
      :httpd_api_handler.init_handler(path, %{module: Dashboard, args: telemetry})

    assert {:close, %{~c"Content-Type" => ~c"application/json"}, body} =
             :httpd_api_handler.handle_http_req(%{method: method}, handler)

    body |> IO.iodata_to_binary() |> :json.decode()
  end

  defp fake_telemetry(test_pid, expected_control, snapshot) do
    spawn(fn -> receive_feature_request(test_pid, expected_control, snapshot) end)
  end

  defp receive_feature_request(test_pid, expected_control, snapshot) do
    receive do
      {:apply_feature, from, reference, control} ->
        send(test_pid, {:feature_control, control})

        if control == expected_control do
          send(from, {:feature_result, reference, {:ok, snapshot}})
        else
          send(from, {:feature_result, reference, {:error, :unexpected_control}})
        end
    end
  end

  defp fake_telemetry_result(test_pid, result) do
    spawn(fn ->
      receive do
        {:apply_feature, from, reference, _control} ->
          send(from, {:feature_result, reference, result})
          send(test_pid, :answered)
      end
    end)
  end

  defp fake_device(replies) do
    start_supervised!({FakeDevice, replies})
  end

  defp api_path(path), do: ["telemetry", "features" | path]

  defmodule FakeDevice do
    use GenServer

    def start_link(replies), do: GenServer.start_link(__MODULE__, replies)

    @impl true
    def init(replies), do: {:ok, replies}

    @impl true
    def handle_call(request, _from, replies) do
      {:reply, Map.get(replies, request, {:error, {:unsupported, request}}), replies}
    end
  end
end
