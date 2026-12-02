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

  pipeline :host_auth do
    plug CluebertWeb.HostAuth
  end

  # The host's pages, behind the shared password (ADR 13). They are their
  # own live_session, so navigating here from an open page is a full page
  # load that goes through the plug.
  scope "/", CluebertWeb do
    pipe_through [:browser, :host_auth]

    live_session :host, on_mount: {CluebertWeb.HostAuth, :require_host} do
      live "/", SetupLive
      live "/boards", ManageBoardsLive
      # Before /boards/:id, which would otherwise match them.
      live "/boards/import", ImportBoardsLive
      live "/boards/deleted", DeletedBoardsLive
      live "/boards/:id", BoardEditorLive
      live "/games/:id/host", HostLive
    end

    # Board downloads (ADR 16). Under /export, so /boards/:id can't match.
    get "/export/boards", BoardExportController, :all
    get "/export/boards/:id", BoardExportController, :board
    get "/export/collections/:id", BoardExportController, :collection
  end

  # Open to anyone: the player screen, so a TV needs no password, and the
  # manual.
  scope "/", CluebertWeb do
    pipe_through :browser

    live_session :public do
      live "/games/:id", BoardLive
      live "/manual", ManualLive
    end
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
