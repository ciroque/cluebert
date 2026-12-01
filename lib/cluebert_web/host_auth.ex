defmodule CluebertWeb.HostAuth do
  @moduledoc """
  One shared username and password for the host's pages (ADR 13): New game,
  Boards and the host screen. The player screen, the manual and `/health`
  stay open.

  As a plug, it asks for the credentials with HTTP basic auth and, once they
  match, records in the session that this browser has them. As an
  `on_mount` hook, it lets a LiveView mount only for such a session. The
  hook matters because LiveView navigates within a `live_session` over the
  websocket, without the HTTP requests the plug sees.

  The session holds a fingerprint of the credentials, not a flag, so
  changing the password locks out browsers that knew the old one.

  Credentials come from `config :cluebert, :host_auth, username: ...,
  password: ...`, set from `HOST_AUTH_USERNAME` and `HOST_AUTH_PASSWORD` in
  production (`config/runtime.exs`).
  """
  @behaviour Plug

  import Plug.Conn

  @session_key "host_auth"
  @realm "Cluebert host"

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(conn, _opts) do
    with {username, password} <- Plug.BasicAuth.parse_basic_auth(conn),
         true <- valid?(username, password) do
      put_session(conn, @session_key, fingerprint())
    else
      _ ->
        conn
        |> Plug.BasicAuth.request_basic_auth(realm: @realm)
        |> halt()
    end
  end

  @doc """
  `on_mount` hook for the host's `live_session`: continues only when the
  session was authorized by this plug with the current credentials, and
  otherwise sends the browser to `/` with a full page load, where the plug
  asks for them.
  """
  def on_mount(:require_host, _params, session, socket) do
    if Plug.Crypto.secure_compare(Map.get(session, @session_key, ""), fingerprint()) do
      {:cont, socket}
    else
      {:halt, Phoenix.LiveView.redirect(socket, to: "/")}
    end
  end

  defp valid?(username, password) do
    expected = credentials()

    # Both compared every time, so the response time says nothing about
    # which one was wrong.
    user_ok = Plug.Crypto.secure_compare(username, expected[:username])
    password_ok = Plug.Crypto.secure_compare(password, expected[:password])
    user_ok and password_ok
  end

  defp fingerprint do
    creds = credentials()
    secret = CluebertWeb.Endpoint.config(:secret_key_base)

    :hmac
    |> :crypto.mac(:sha256, secret, [creds[:username], 0, creds[:password]])
    |> Base.url_encode64(padding: false)
  end

  defp credentials, do: Application.fetch_env!(:cluebert, :host_auth)
end
