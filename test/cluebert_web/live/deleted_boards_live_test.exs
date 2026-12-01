defmodule CluebertWeb.DeletedBoardsLiveTest do
  use CluebertWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Cluebert.Boards

  setup do
    collection = Cluebert.DataCase.unique_collection()

    {:ok, board} =
      Boards.create_board(collection, %{
        name: "Lesson 1",
        categories: [%{title: "T", clues: [%{prompt: "p", response: "r", value: 100}]}]
      })

    {:ok, deleted} = Boards.delete_board(board)
    %{collection: collection, board: deleted}
  end

  test "lists deleted boards with their collection", %{conn: conn, board: board, collection: c} do
    {:ok, view, _html} = live(conn, ~p"/boards/deleted")

    assert has_element?(view, "#deleted_boards-#{board.id}", "Lesson 1")
    assert has_element?(view, "#deleted_boards-#{board.id}", c.name)
    assert has_element?(view, "#deleted_boards-#{board.id}", "Gone for good after")
  end

  test "restores a board to its collection", %{conn: conn, board: board} do
    {:ok, view, _html} = live(conn, ~p"/boards/deleted")

    view |> element("#restore-board-#{board.id}") |> render_click()

    refute has_element?(view, "#deleted_boards-#{board.id}")
    assert render(view) =~ "Restored"
    assert Boards.get_board!(board.id).name == "Lesson 1"
  end

  test "says why it can't restore when the name is taken again", %{
    conn: conn,
    board: board,
    collection: collection
  } do
    {:ok, _} = Boards.create_board(collection, %{name: "Lesson 1"})
    {:ok, view, _html} = live(conn, ~p"/boards/deleted")

    view |> element("#restore-board-#{board.id}") |> render_click()

    assert has_element?(view, "#deleted_boards-#{board.id}")
    assert render(view) =~ "already has a board with that name"
  end

  test "deletes a board for good", %{conn: conn, board: board} do
    {:ok, view, _html} = live(conn, ~p"/boards/deleted")

    assert has_element?(view, "#delete-forever-#{board.id}[data-confirm]")
    view |> element("#delete-forever-#{board.id}") |> render_click()

    refute has_element?(view, "#deleted_boards-#{board.id}")
    assert_raise Ecto.NoResultsError, fn -> Boards.get_deleted_board!(board.id) end
  end

  test "copes with a board someone else already restored", %{conn: conn, board: board} do
    {:ok, view, _html} = live(conn, ~p"/boards/deleted")
    {:ok, _} = Boards.restore_board(board)

    view |> element("#restore-board-#{board.id}") |> render_click()

    assert render(view) =~ "no longer in Recently deleted"
    refute has_element?(view, "#deleted_boards-#{board.id}")
  end

  test "shows an empty state", %{conn: conn, board: board} do
    {:ok, _} = Boards.delete_board_forever(board)
    {:ok, view, _html} = live(conn, ~p"/boards/deleted")

    assert has_element?(view, "#no-deleted-boards")
  end
end
