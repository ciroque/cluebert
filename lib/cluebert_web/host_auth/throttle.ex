defmodule CluebertWeb.HostAuth.Throttle do
  @moduledoc """
  Limits wrong passwords for the host's pages (ADR 15): after
  `max_failures/0` wrong passwords within a minute, from anyone, no password
  is checked until the minute ends.

  The limit is shared by every client because the app can't tell clients
  apart: the cluster's load balancer hides their addresses, so every
  request arrives from the same one. Browsers already signed in are not
  affected (`CluebertWeb.HostAuth`).

  Counts live in an ETS table owned by this process. The app runs as one pod
  (ADR 11), so one table sees every attempt.
  """
  use GenServer

  @window_seconds 60
  @max_failures 10

  @doc false
  def start_link(opts) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, name, name: name)
  end

  @doc "How many wrong passwords a minute are allowed before sign-ins pause."
  @spec max_failures() :: pos_integer()
  def max_failures, do: @max_failures

  @doc """
  `:ok` if a password may be checked now, or `{:throttled, seconds}` with
  how long until it may.
  """
  @spec check(atom(), integer()) :: :ok | {:throttled, pos_integer()}
  def check(name \\ __MODULE__, now \\ now()) do
    window = window(now)

    case :ets.lookup(name, window) do
      [{^window, failures}] when failures >= @max_failures ->
        {:throttled, (window + 1) * @window_seconds - now}

      _ ->
        :ok
    end
  end

  @doc "Records a wrong password, and forgets earlier minutes."
  @spec record_failure(atom(), integer()) :: :ok
  def record_failure(name \\ __MODULE__, now \\ now()) do
    window = window(now)
    :ets.update_counter(name, window, 1, {window, 0})
    :ets.select_delete(name, [{{:"$1", :_}, [{:<, :"$1", window}], [true]}])
    :ok
  end

  @doc "Forgets every recorded failure."
  @spec reset(atom()) :: :ok
  def reset(name \\ __MODULE__) do
    :ets.delete_all_objects(name)
    :ok
  end

  @impl GenServer
  def init(name) do
    {:ok, :ets.new(name, [:named_table, :public, write_concurrency: true])}
  end

  defp window(now), do: div(now, @window_seconds)
  defp now, do: System.system_time(:second)
end
