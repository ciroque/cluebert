defmodule CluebertWeb.DeletedBoardsLive do
  @moduledoc """
  Recently deleted boards at `/boards/deleted` (ADR 14): each with its
  collection, when it was deleted and when it will be purged. A board can be
  restored to its collection, unless that collection now has another board
  with the same name, or deleted for good.
  """
  use CluebertWeb, :live_view

  alias Cluebert.Boards

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Recently deleted")
     |> assign(:retention_days, Boards.deleted_board_retention_days())
     |> load()}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <nav class="text-sm text-zinc-500">
        <.link navigate={~p"/boards"} class="hover:text-zinc-900">Boards</.link>
        <span aria-hidden="true">/</span>
      </nav>

      <.header>
        Recently deleted
        <:subtitle>
          Deleted boards stay here for {@retention_days} days, then are deleted for good.
          Restoring one puts it back in its collection.
        </:subtitle>
      </.header>

      <ul
        id="deleted-boards"
        phx-update="stream"
        class="divide-y divide-zinc-100 rounded-xl border border-zinc-200 bg-white px-6 shadow-sm"
      >
        <li id="no-deleted-boards" class="hidden py-6 text-center text-zinc-500 only:block">
          Nothing here. Deleted boards appear here for {@retention_days} days.
        </li>
        <li
          :for={{dom_id, board} <- @streams.deleted_boards}
          id={dom_id}
          class="flex flex-wrap items-center justify-between gap-3 py-3"
        >
          <div>
            <p class="font-medium text-zinc-900">{board.name}</p>
            <p class="text-sm text-zinc-500">
              In {board.collection.name} · Deleted {date(board.deleted_at)} · Gone for good after {date(
                DateTime.add(board.deleted_at, @retention_days, :day)
              )}
            </p>
          </div>
          <div class="flex items-center gap-2">
            <.button
              id={"restore-board-#{board.id}"}
              phx-click="restore"
              phx-value-id={board.id}
            >
              <.icon name="hero-arrow-uturn-left" class="size-4" /> Restore
            </.button>
            <button
              id={"delete-forever-#{board.id}"}
              type="button"
              phx-click="delete_forever"
              phx-value-id={board.id}
              data-confirm={"Delete \"#{board.name}\" for good? This can't be undone."}
              class="cursor-pointer rounded-lg px-3 py-2 text-sm font-semibold text-red-700 transition-colors hover:bg-red-50"
            >
              Delete for good
            </button>
          </div>
        </li>
      </ul>
    </Layouts.app>
    """
  end

  @impl true
  def handle_event("restore", %{"id" => id}, socket) do
    with_deleted_board(socket, id, fn board ->
      case Boards.restore_board(board) do
        {:ok, _} ->
          put_flash(socket, :info, "Restored \"#{board.name}\" to #{board.collection.name}.")

        {:error, _changeset} ->
          put_flash(
            socket,
            :error,
            "Couldn't restore \"#{board.name}\": #{board.collection.name} already has a " <>
              "board with that name. Rename or delete that one first."
          )
      end
    end)
  end

  def handle_event("delete_forever", %{"id" => id}, socket) do
    with_deleted_board(socket, id, fn board ->
      {:ok, _} = Boards.delete_board_forever(board)
      put_flash(socket, :info, "Deleted \"#{board.name}\" for good.")
    end)
  end

  # Runs `fun` with the deleted board, or says it's gone if someone else
  # restored or purged it first, then reloads the list.
  defp with_deleted_board(socket, id, fun) do
    socket =
      try do
        fun.(Boards.get_deleted_board!(id))
      rescue
        Ecto.NoResultsError ->
          put_flash(socket, :error, "That board is no longer in Recently deleted.")
      end

    {:noreply, load(socket)}
  end

  defp load(socket),
    do: stream(socket, :deleted_boards, Boards.list_deleted_boards(), reset: true)

  defp date(datetime), do: Calendar.strftime(datetime, "%-d %b %Y")
end
