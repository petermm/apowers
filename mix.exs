defmodule APowers.MixProject do
  use Mix.Project

  @version "0.1.0"
  @model_paths %{
    "analog" => ["backends/analog/src"],
    "axp192" => ["backends/axp19x/src", "backends/axp192/src"],
    "axp202" => ["backends/axp19x/src", "backends/axp202/src"],
    "axp2101" => ["backends/axp2101/src"],
    "bq25896" => ["backends/bq25896/src"],
    "bq27220" => ["backends/bq27220/src"],
    "ip5306" => ["backends/ip5306/src"],
    "sy6970" => ["backends/bq25896/src", "backends/sy6970/src"]
  }

  def project do
    [
      app: :apowers,
      version: @version,
      description: "Unified Erlang driver for power-management and charger ICs",
      elixir: ">= 1.15.0",
      erlc_paths: erlc_paths(),
      package: package(),
      deps: []
    ]
  end

  def application do
    [extra_applications: []]
  end

  defp erlc_paths do
    selected_models = selected_models()

    ["src" | Enum.flat_map(selected_models, &Map.fetch!(@model_paths, &1))]
    |> Enum.uniq()
  end

  defp selected_models do
    case System.get_env("APOWERS_MODELS", "all") do
      "all" ->
        Map.keys(@model_paths)

      value ->
        models = value |> String.split(",", trim: true) |> Enum.map(&String.trim/1)
        unknown = models -- Map.keys(@model_paths)

        if unknown == [] do
          models
        else
          raise "unknown APOWERS_MODELS: #{Enum.join(unknown, ", ")}"
        end
    end
  end

  defp package do
    [
      licenses: ["MIT"],
      files: [
        "src",
        "backends",
        "dashboard_example",
        "examples",
        "CHANGELOG.md",
        "LICENSE",
        "README.md",
        "mix.exs",
        "rebar.config",
        "rebar.config.script"
      ]
    ]
  end
end
