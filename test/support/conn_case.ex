defmodule CluebertWeb.ConnCase do
  @moduledoc """
  This module defines the test case to be used by
  tests that require setting up a connection.

  Such tests rely on `Phoenix.ConnTest` and also
  import other functionality to make it easier
  to build common data structures and query the data layer.

  Finally, if the test case interacts with the database,
  we enable the SQL sandbox, so changes done to the database
  are reverted at the end of every test. If you are using
  PostgreSQL, you can even run database tests asynchronously
  by setting `use CluebertWeb.ConnCase, async: true`, although
  this option is not recommended for other databases.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      # The default endpoint for testing
      @endpoint CluebertWeb.Endpoint

      use CluebertWeb, :verified_routes

      # Import conveniences for testing with connections
      import Plug.Conn
      import Phoenix.ConnTest
      import CluebertWeb.ConnCase
    end
  end

  # Sets up the sandbox and a `conn` signed in as the host (ADR 13), since
  # most tests are about the host's pages. Tag a test `host_auth: false` for
  # a `conn` without credentials.
  setup tags do
    Cluebert.DataCase.setup_sandbox(tags)
    conn = Phoenix.ConnTest.build_conn()

    if tags[:host_auth] == false do
      {:ok, conn: conn}
    else
      {:ok, conn: put_host_auth(conn)}
    end
  end

  @doc """
  Adds the host's basic-auth credentials from the test config to `conn`.
  Pass a `password` to send a wrong one.
  """
  def put_host_auth(conn, password \\ nil) do
    creds = Application.fetch_env!(:cluebert, :host_auth)

    Plug.Conn.put_req_header(
      conn,
      "authorization",
      Plug.BasicAuth.encode_basic_auth(creds[:username], password || creds[:password])
    )
  end
end
