defmodule Cluebert.Boards.PurgerTest do
  use Cluebert.DataCase, async: true

  alias Cluebert.Boards
  alias Cluebert.Boards.{Board, Purger}

  test "is off in tests" do
    assert Purger.init([]) == :ignore
  end

  test "each run purges boards deleted before the retention period" do
    {:ok, board} = Boards.create_board(unique_collection(), %{name: "Old"})
    {:ok, _} = Boards.delete_board(board)
    days_ago = Boards.deleted_board_retention_days() + 1
    at = DateTime.add(DateTime.utc_now(:second), -days_ago, :day)
    Repo.update_all(from(b in Board, where: b.id == ^board.id), set: [deleted_at: at])

    assert {:noreply, nil} = Purger.handle_info(:purge, nil)

    assert_raise Ecto.NoResultsError, fn -> Boards.get_deleted_board!(board.id) end
  end
end
