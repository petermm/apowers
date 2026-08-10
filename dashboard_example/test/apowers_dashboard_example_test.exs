defmodule APowersDashboardExampleTest do
  use ExUnit.Case, async: true

  alias APowersDashboardExample, as: Dashboard

  test "feature routes translate validated paths into APowers controls" do
    cases = [
      {["charging-led", "blink_1hz"], {:charging_led, :blink_1hz}},
      {["timer", "42"], {:timer, 42}},
      {["power-key", "512", "6000", "1500", "false"], {:power_key, 512, 6000, 1500, false}},
      {["power-policy", "3000", "true", "true"], {:power_policy, 3000, true, true}},
      {["converter", "automatic", "pwm", "automatic", "true", "800"],
       {:converter, :automatic, :pwm, :automatic, true, 800}},
      {["adc-rate", "100"], {:adc_rate, 100}},
      {["backup-charger", "false", "3100", "100"], {:backup_charger, false, 3100, 100}},
      {["interrupts", "monitor"], :monitor_interrupts},
      {["scratch", "A10B"], {:scratch_buffer, <<0xA1, 0x0B>>}},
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
      ["scratch", "00112233445566"],
      ["power-policy", "2500", "true", "true"]
    ]

    Enum.each(invalid_paths, fn path ->
      assert {:error, :bad_request} =
               Dashboard.handle_api_request(:post, api_path(path), %{}, self())
    end)
  end

  test "feature responses normalize optional values and tuple ranges for JSON" do
    telemetry =
      fake_telemetry(self(), :clear_timer, %{
        optional: nil,
        range: {0, 2_047_500},
        modes: [:input, :adc]
      })

    assert {:ok, %{optional: :null, range: [0, 2_047_500], modes: [:input, :adc]}} =
             Dashboard.handle_api_request(
               :post,
               api_path(["timer", "clear"]),
               %{},
               telemetry
             )

    assert_receive {:feature_control, :clear_timer}
  end

  defp assert_feature_control(path, expected_control) do
    telemetry = fake_telemetry(self(), expected_control, %{applied: true})

    assert {:ok, %{applied: true}} =
             Dashboard.handle_api_request(:post, api_path(path), %{}, telemetry)

    assert_receive {:feature_control, ^expected_control}
  end

  defp fake_telemetry(test_pid, expected_control, snapshot) do
    spawn(fn ->
      receive do
        {:apply_axp192_feature, from, reference, control} ->
          send(test_pid, {:feature_control, control})

          if control == expected_control do
            send(from, {:axp192_feature, reference, {:ok, snapshot}})
          else
            send(from, {:axp192_feature, reference, {:error, :unexpected_control}})
          end
      end
    end)
  end

  defp api_path(path), do: ["axp192", "features" | path]
end
