defmodule Cluebert.Boards.ExportTest do
  use Cluebert.DataCase, async: true

  alias Cluebert.Boards
  alias Cluebert.Boards.{Export, Import}

  setup do
    collection = unique_collection("Lessons")

    {:ok, board} =
      Boards.create_board(collection, %{
        name: "Plants",
        categories: [
          %{
            title: "Parts",
            clues: [
              %{prompt: "Drinks water", response: "Roots", value: 100},
              %{prompt: "Makes food", response: "Leaves", value: 250}
            ]
          },
          %{title: "Empty", clues: []}
        ]
      })

    %{collection: collection, board: board}
  end

  # What a board looks like apart from its ids, to compare before and after.
  defp shape(board) do
    board = Boards.get_board!(board.id)

    for c <- board.categories do
      {c.title, for(cl <- c.clues, do: {cl.prompt, cl.response, cl.value})}
    end
  end

  test "writes every field, in the documented order", %{board: board} do
    [board] = Boards.list_boards_for_export(board_id: board.id)
    json = Export.to_json(board)

    assert json =~ ~r/"collection".*"name".*"categories"/s
    assert json =~ ~r/"prompt": "Makes food",\s*"response": "Leaves",\s*"value": 250/

    assert %{"categories" => [%{"title" => "Parts"}, %{"title" => "Empty", "clues" => []}]} =
             Jason.decode!(json)
  end

  test "an exported board imports back as the same board", %{board: board} do
    original = shape(board)
    [board] = Boards.list_boards_for_export(board_id: board.id)

    {:ok, [%{board: imported, replaced?: true}]} =
      board |> Export.to_json() |> Import.import_json(replace: true)

    assert shape(imported) == original
  end

  test "a collection exports as a list of its boards, by name", %{collection: collection} do
    {:ok, _} = Boards.create_board(collection, %{name: "Animals", categories: []})

    boards = Boards.list_boards_for_export(collection_id: collection.id)

    assert Enum.map(boards, & &1.name) == ["Animals", "Plants"]
    assert [%{"name" => "Animals"}, %{"name" => "Plants"}] = Jason.decode!(Export.to_json(boards))
  end

  test "deleted boards aren't exported", %{collection: collection, board: board} do
    {:ok, _} = Boards.delete_board(board)

    assert Boards.list_boards_for_export(collection_id: collection.id) == []
    refute Enum.any?(Boards.list_boards_for_export(), &(&1.id == board.id))
  end
end
