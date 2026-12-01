defmodule CluebertWeb.Router do
  use CluebertWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {CluebertWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  scope "/", CluebertWeb do
    pipe_through :browser

    live "/", SetupLive
    live "/boards", ManageBoardsLive
    # Before /boards/:id, which would otherwise match "import".
    live "/boards/import", ImportBoardsLive
    live "/boards/:id", BoardEditorLive
    live "/games/:id/host", HostLive
    live "/games/:id", BoardLive
    live "/manual", ManualLive
  end

  # Probes (see CluebertWeb.HealthController); no session or CSRF needed.
  scope "/", CluebertWeb do
    get "/health", HealthController, :show
  end

  # LiveDashboard is dev-only; it has no authentication.
  if Application.compile_env(:cluebert, :dev_routes) do
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: CluebertWeb.Telemetry
    end
  end
end
