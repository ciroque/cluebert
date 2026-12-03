defmodule Cluebert.ReleaseTest do
  # Seeds write to the shared "General" collection; keep other tests out of it.
  use Cluebert.DataCase, async: false

  import ExUnit.CaptureIO

  alias Cluebert.{Boards, GameServer, Release}

  test "seed/0 imports the boards in priv/boards" do
    output = capture_io(fn -> assert :ok = Release.seed() end)

    assert output =~ ~s(Seeded "Sampler" in "General")
    assert Enum.any?(Boards.list_boards(), &(&1.name == "Sampler"))
  end

  test "games_in_progress/0 counts games until they end" do
    # Games from other tests may still be running; count relative to them.
    before = Release.games_in_progress()
    categories = [%{title: "A", clues: [%{prompt: "a", response: "r", value: 100}]}]
    {:ok, board} = Boards.create_board(unique_collection(), %{name: "B", categories: categories})

    {:ok, id} = GameServer.start_game(board.id, ["Red", "Blue"])
    assert Release.games_in_progress() == before + 1

    {:ok, _} = GameServer.end_game(id)
    assert Release.games_in_progress() == before
  end
end
