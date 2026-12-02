defmodule CluebertWeb.HostAuthTest do
  use CluebertWeb.ConnCase, async: true

  alias CluebertWeb.HostAuth

  @host_pages [
    "/",
    "/boards",
    "/boards/import",
    "/boards/deleted",
    "/boards/1",
    "/games/abc/host"
  ]

  describe "the host's pages" do
    @describetag host_auth: false

    test "ask for the password", %{conn: conn} do
      for path <- @host_pages do
        conn = get(conn, path)

        assert conn.status == 401, "#{path} did not ask for the password"
        assert get_resp_header(conn, "www-authenticate") == [~s(Basic realm="Cluebert host")]
      end
    end

    test "refuse a wrong password", %{conn: conn} do
      conn = conn |> put_host_auth("wrong") |> get(~p"/")

      assert conn.status == 401
    end

    test "open with the right password", %{conn: conn} do
      conn = conn |> put_host_auth() |> get(~p"/")

      assert html_response(conn, 200) =~ "New game"
    end
  end

  describe "open pages" do
    @describetag host_auth: false

    test "need no password", %{conn: conn} do
      assert html_response(get(conn, ~p"/manual"), 200) =~ "How to run Cluebert"
      assert html_response(get(conn, ~p"/games/abc"), 200) =~ "No game here"
      assert response(get(conn, ~p"/health"), 200) == "ok"
    end
  end

  describe "the router" do
    # LiveView navigates within a live_session over the websocket, but
    # between live_sessions with a full page load, which goes through the
    # plug. So no open page can reach a host page without the password.
    test "keeps the host's pages and the open pages in separate live_sessions" do
      for path <- @host_pages do
        assert live_session(path) == :host, path
      end

      for path <- ["/games/abc", "/manual"] do
        assert live_session(path) == :public, path
      end
    end
  end

  describe "on_mount" do
    test "lets a session authorized with the current credentials through", %{conn: conn} do
      session = conn |> get(~p"/") |> get_session()

      assert {:cont, _socket} = HostAuth.on_mount(:require_host, %{}, session, socket())
    end

    test "sends any other session to / for the password" do
      for session <- [%{}, %{"host_auth" => "an old fingerprint"}] do
        assert {:halt, socket} = HostAuth.on_mount(:require_host, %{}, session, socket())
        assert {:redirect, %{to: "/"}} = socket.redirected
      end
    end
  end

  defp live_session(path) do
    %{phoenix_live_view: {_view, _action, _opts, %{name: name}}} =
      Phoenix.Router.route_info(CluebertWeb.Router, "GET", path, "localhost")

    name
  end

  defp socket, do: %Phoenix.LiveView.Socket{endpoint: CluebertWeb.Endpoint}
end
