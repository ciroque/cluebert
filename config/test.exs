import Config

# The host pages' shared password (ADR 13); ConnCase signs in with it.
config :cluebert, :host_auth, username: "host", password: "test-password"

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :cluebert, Cluebert.Repo,
  username: "postgres",
  password: "mysecretpassword",
  hostname: "localhost",
  database: "cluebert_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :cluebert, CluebertWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "I2apPt5NPfE2xkD9VzJ4LgaRHyXQaOsYQc2MOcnjFSmFbgvtcc0BmvFoqNgwQ3/j",
  server: false

# Tests purge deleted boards themselves (ADR 14).
config :cluebert, Cluebert.Boards.Purger, enabled: false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true
