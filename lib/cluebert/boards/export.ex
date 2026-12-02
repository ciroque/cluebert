defmodule Cluebert.Boards.Export do
  @moduledoc """
  Writes boards as JSON in the format `Cluebert.Boards.Import` reads
  (`docs/board-format.md`, ADR 16), so an exported file imports back as the
  same boards.

  Every field is written, including each clue's value, so nothing depends on
  the import's defaults. Keys are in the documented order, for people
  reading or editing the file.
  """
  alias Cluebert.Boards.Board

  @doc """
  The board as an ordered JSON object. The board needs its collection,
  categories and clues loaded, in position order.
  """
  @spec to_object(Board.t()) :: Jason.OrderedObject.t()
  def to_object(%Board{} = board) do
    Jason.OrderedObject.new([
      {"collection", board.collection.name},
      {"name", board.name},
      {"categories", Enum.map(board.categories, &category/1)}
    ])
  end

  @doc """
  JSON for one board, as an object, or for a list of boards, as a list.
  """
  @spec to_json(Board.t() | [Board.t()]) :: String.t()
  def to_json(%Board{} = board), do: board |> to_object() |> encode()
  def to_json(boards) when is_list(boards), do: boards |> Enum.map(&to_object/1) |> encode()

  defp category(category) do
    Jason.OrderedObject.new([
      {"title", category.title},
      {"clues", Enum.map(category.clues, &clue/1)}
    ])
  end

  defp clue(clue) do
    Jason.OrderedObject.new([
      {"prompt", clue.prompt},
      {"response", clue.response},
      {"value", clue.value}
    ])
  end

  defp encode(data), do: Jason.encode!(data, pretty: true) <> "\n"
end
