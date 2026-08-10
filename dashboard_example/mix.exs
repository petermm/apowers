defmodule APowersDashboardExample.MixProject do
  use Mix.Project

  def project do
    [
      app: :apowers_dashboard_example,
      version: "0.1.0",
      elixir: ">= 1.15.0",
      start_permanent: false,
      deps: deps(),
      atomvm: [
        start: APowersDashboardExample,
        flash_offset: 0x250000,
        chip: "auto",
        port: "auto",
        baud: "460800"
      ]
    ]
  end

  def application do
    [extra_applications: []]
  end

  defp deps do
    [
      {:apowers, path: ".."},
      {:exatomvm, github: "petermm/ExAtomVM", branch: "add-modules-to-warning", runtime: false},
      {:atomvm_lib, github: "harmon25/atomvm_lib", branch: "httpd_fix"}
    ]
  end
end
