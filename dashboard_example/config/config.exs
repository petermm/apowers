import Config

config :apowers_dashboard_example,
  wifi: [
    ssid: System.get_env("WIFI_SSID", "CHANGE_ME"),
    psk: System.get_env("WIFI_PSK", "CHANGE_ME"),
    dhcp_hostname: System.get_env("WIFI_HOSTNAME", "tbeam-axp192")
  ]
