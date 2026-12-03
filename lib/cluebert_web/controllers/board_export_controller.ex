defmodule CluebertWeb.BoardExportController do
  @moduledoc """
  Downloads boards as JSON in the import format (ADR 16): every board, one
  collection's boards, or one board. Behind the host password (ADR 13), like
  the Boards page.
  """
  use CluebertWeb, :controller

  alias Cluebert.Boards
  alias Cluebert.Boards.Export

  @doc "Every board, as a list: a backup of the board library."
  def all(conn, _params) do
    send_json(conn, Boards.list_boards_for_export(), "cluebert-boards-#{Date.utc_today()}")
  end

  @doc "One collection's boards, as a list."
  def collection(conn, %{"id" => id}) do
    collection = Boards.get_collection!(id)
    send_json(conn, Boards.list_boards_for_export(collection_id: collection.id), collection.name)
  end

  @doc "One board, as an object."
  def board(conn, %{"id" => id}) do
    case Boards.list_boards_for_export(board_id: id) do
      [board] -> send_json(conn, board, "#{board.collection.name} - #{board.name}")
      [] -> raise Ecto.NoResultsError, queryable: Cluebert.Boards.Board
    end
  end

  defp send_json(conn, boards, name) do
    send_download(conn, {:binary, Export.to_json(boards)},
      filename: filename(name),
      content_type: "application/json"
    )
  end

  # A file name anyone's file system accepts: "Primary Lessons - Plants"
  # becomes "primary-lessons-plants.json".
  defp filename(name) do
    slug =
      name
      |> String.downcase()
      |> String.replace(~r/[^\p{L}\p{N}]+/u, "-")
      |> String.trim("-")

    if(slug == "", do: "boards", else: slug) <> ".json"
  end
end
