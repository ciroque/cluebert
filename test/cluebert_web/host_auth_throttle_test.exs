defmodule CluebertWeb.HostAuthThrottleTest do
  # Uses the app's one throttle, so these tests run on their own.
  use CluebertWeb.ConnCase, async: false

  alias CluebertWeb.HostAuth.Throttle

  setup do
    Throttle.reset()
    on_exit(&Throttle.reset/0)
  end

  @moduletag host_auth: false

  defp wrong_passwords(conn, times) do
    for _ <- 1..times do
      assert conn |> put_host_auth("wrong") |> get(~p"/") |> Map.fetch!(:status) == 401
    end
  end

  test "after too many wrong passwords, refuses every password for a while", %{conn: conn} do
    wrong_passwords(conn, Throttle.max_failures())

    conn = conn |> put_host_auth() |> get(~p"/")

    assert response(conn, 429) =~ "Too many wrong passwords"
    assert [seconds] = get_resp_header(conn, "retry-after")
    assert String.to_integer(seconds) in 1..60
  end

  test "a browser asked for the password for the first time isn't counted", %{conn: conn} do
    for _ <- 1..(Throttle.max_failures() + 1), do: assert(get(conn, ~p"/").status == 401)

    assert conn |> put_host_auth() |> get(~p"/") |> html_response(200)
  end

  test "a browser already signed in carries on while sign-ins are paused", %{conn: conn} do
    signed_in = conn |> put_host_auth() |> get(~p"/")
    wrong_passwords(conn, Throttle.max_failures())

    conn =
      signed_in
      |> recycle()
      |> delete_req_header("authorization")
      |> get(~p"/boards")

    assert html_response(conn, 200)
  end
end
