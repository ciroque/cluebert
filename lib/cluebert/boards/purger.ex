defmodule Cluebert.Boards.Purger do
  @moduledoc """
  Purges boards deleted more than `Cluebert.Boards.deleted_board_retention_days/0`
  days ago (ADR 14): a minute after starting, then every six hours.

  It is off in tests (`config :cluebert, Cluebert.Boards.Purger, enabled:
  false`), which call `Cluebert.Boards.purge_deleted_boards/1` directly.
  """
  use GenServer

  require Logger

  @first_run :timer.minutes(1)
  @interval :timer.hours(6)

  @doc false
  def start_link(opts), do: GenServer.start_link(__MODULE__, opts, name: __MODULE__)

  @impl true
  def init(_opts) do
    if Application.get_env(:cluebert, __MODULE__, [])[:enabled] == false do
      :ignore
    else
      Process.send_after(self(), :purge, @first_run)
      {:ok, nil}
    end
  end

  @impl true
  def handle_info(:purge, state) do
    case Cluebert.Boards.purge_deleted_boards() do
      0 -> :ok
      count -> Logger.info("Purged #{count} deleted board(s)")
    end

    Process.send_after(self(), :purge, @interval)
    {:noreply, state}
  end
end
