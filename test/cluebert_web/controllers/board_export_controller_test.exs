defmodule CluebertWeb.BoardExportControllerTest do
  use CluebertWeb.ConnCase, async: true

  alias Cluebert.Boards
  alias Cluebert.DataCase

  setup do
    collection = DataCase.unique_collection("Primary Lessons")
    clues = [%{prompt: "p", response: "r", value: 100}]

    {:ok, board} =
      Boards.create_board(collection, %{name: "Plants", categories: [%{title: "T", clues: clues}]})

    %{collection: collection, board: board}
  end

  defp download(conn, path) do
    conn = get(conn, path)
    [disposition] = get_resp_header(conn, "content-disposition")
    {Jason.decode!(response(conn, 200)), disposition, conn}
  end

  test "one board downloads as an object", %{conn: conn, board: board, collection: collection} do
    {json, disposition, conn} = download(conn, ~p"/export/boards/#{board.id}")

    assert %{"collection" => name, "name" => "Plants"} = json
    assert name == collection.name
    assert disposition =~ ~r/attachment; filename="primary-lessons-\d+-plants\.json"/
    assert response_content_type(conn, :json)
  end

  test "a collection downloads as a list", %{conn: conn, collection: collection} do
    {json, disposition, _conn} = download(conn, ~p"/export/collections/#{collection.id}")

    assert [%{"name" => "Plants"}] = json
    assert disposition =~ ~r/filename="primary-lessons-\d+\.json"/
  end

  test "every board downloads as a dated list", %{conn: conn, board: board} do
    {json, disposition, _conn} = download(conn, ~p"/export/boards")

    assert Enum.any?(json, &(&1["name"] == board.name))
    assert disposition =~ ~s(filename="cluebert-boards-#{Date.utc_today()}.json")
  end

  test "a deleted or unknown board is not found", %{conn: conn, board: board} do
    {:ok, _} = Boards.delete_board(board)

    assert_error_sent 404, fn -> get(conn, ~p"/export/boards/#{board.id}") end
  end

  @tag host_auth: false
  test "needs the host password", %{conn: conn, board: board, collection: collection} do
    for path <- [
          ~p"/export/boards",
          ~p"/export/boards/#{board.id}",
          ~p"/export/collections/#{collection.id}"
        ] do
      assert get(conn, path).status == 401, path
    end
  end
end
