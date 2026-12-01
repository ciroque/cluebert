defmodule CluebertWeb.SetupLiveTest do
  use CluebertWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Cluebert.{Boards, GameServer}

  defp create_board(name, collection \\ Cluebert.DataCase.unique_collection()) do
    {:ok, board} =
      Boards.create_board(collection, %{
        name: Cluebert.DataCase.unique_board_name(name),
        categories: [%{title: "T", clues: [%{prompt: "p", response: "r", value: 100}]}]
      })

    board
  end

  defp add_team(view, name) do
    view |> form("#team-form", team: %{name: name}) |> render_submit()
  end

  defp stop_game_on_exit(id) do
    on_exit(fn ->
      for {pid, _} <- Registry.lookup(Cluebert.GameRegistry, id) do
        DynamicSupervisor.terminate_child(Cluebert.GameSupervisor, pid)
      end
    end)
  end

  describe "the manual panel" do
    test "is on the page, closed until the Manual button opens it at Start a game", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/")

      assert has_element?(view, "#open-manual[aria-controls=manual-panel][aria-expanded=false]")
      assert has_element?(view, "aside#manual-panel.hidden")
      assert has_element?(view, "#manual-panel section#manual-start")
      assert has_element?(view, ~s(#manual-panel a[href="/boards"][target="_blank"]))
      assert has_element?(view, ~s(#open-manual[phx-click*='"section":"start"']))
    end
  end

  describe "boards" do
    test "lists boards with the first one chosen", %{conn: conn} do
      collection = Cluebert.DataCase.unique_collection()
      apple = create_board("Apple", collection)
      zebra = create_board("Zebra", collection)

      {:ok, view, _html} = live(conn, ~p"/")

      assert has_element?(view, "#board-#{apple.id}[aria-pressed=true]")
      assert has_element?(view, "#board-#{zebra.id}[aria-pressed=false]")
    end

    test "groups boards under their collection", %{conn: conn} do
      lessons = Cluebert.DataCase.unique_collection("Lessons")
      general = Cluebert.DataCase.unique_collection("General")
      plants = create_board("Plants", lessons)
      weather = create_board("Weather", lessons)
      sampler = create_board("Sampler", general)

      {:ok, view, _html} = live(conn, ~p"/")

      assert has_element?(view, "#collection-#{lessons.id} h3", lessons.name)
      assert has_element?(view, "#collection-#{lessons.id} #board-#{plants.id}")
      assert has_element?(view, "#collection-#{lessons.id} #board-#{weather.id}")
      assert has_element?(view, "#collection-#{general.id} #board-#{sampler.id}")
      refute has_element?(view, "#collection-#{general.id} #board-#{plants.id}")
    end

    test "chooses the board after the one just played, wrapping around", %{conn: conn} do
      collection = Cluebert.DataCase.unique_collection()
      [first, second] = for name <- ["Lesson 1", "Lesson 2"], do: create_board(name, collection)

      for {played, expected} <- [{first, second}, {second, first}] do
        id = "played-#{played.id}"

        start_supervised!(
          {GameServer, id: id, board: Boards.get_board!(played.id), team_names: ["Red", "Blue"]},
          id: id
        )

        {:ok, view, _html} = live(conn, ~p"/?from=#{id}")

        assert has_element?(view, "#board-#{expected.id}[aria-pressed=true]")
        assert has_element?(view, "#board-#{played.id}[aria-pressed=false]")
      end
    end

    test "choosing a board selects it", %{conn: conn} do
      apple = create_board("Apple")
      zebra = create_board("Zebra")
      {:ok, view, _html} = live(conn, ~p"/")

      view |> element("#board-#{zebra.id}") |> render_click()

      assert has_element?(view, "#board-#{zebra.id}[aria-pressed=true]")
      assert has_element?(view, "#board-#{apple.id}[aria-pressed=false]")
    end

    test "says so when there are no boards, and cannot start", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/")
      add_team(view, "Red")
      add_team(view, "Blue")

      assert has_element?(view, "#no-boards")
      assert has_element?(view, "#start-game[disabled]")
    end
  end

  describe "teams" do
    setup do
      create_board("Apple")
      :ok
    end

    test "adds trimmed names in order", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/")

      add_team(view, "  Red ")
      add_team(view, "Blue")

      assert has_element?(view, "#team-0", "Red")
      assert has_element?(view, "#team-1", "Blue")
      refute has_element?(view, "#teams-needed")
    end

    test "rejects duplicate and blank names", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/")
      add_team(view, "Red")

      add_team(view, "red")
      assert has_element?(view, "#team-form", "That name is already taken")

      add_team(view, "  ")
      assert has_element?(view, "#team-form", "Enter a team name")

      refute has_element?(view, "#team-1")
    end

    test "flags a duplicate while typing", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/")
      add_team(view, "Red")

      view |> form("#team-form", team: %{name: "RED"}) |> render_change()

      assert has_element?(view, "#team-form", "That name is already taken")
    end

    test "clear all removes every team", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/")
      refute has_element?(view, "#clear-teams")
      add_team(view, "Red")
      add_team(view, "Blue")

      view |> element("#clear-teams") |> render_click()

      refute has_element?(view, "#team-0")
      refute has_element?(view, "#clear-teams")
    end

    test "removes a team", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/")
      add_team(view, "Red")
      add_team(view, "Blue")

      view |> element("#remove-team-0") |> render_click()

      assert has_element?(view, "#team-0", "Blue")
      refute has_element?(view, "#team-1")
    end
  end

  describe "coming from a finished game" do
    setup do
      board = create_board("Apple")
      id = "finished-#{System.unique_integer([:positive])}"

      start_supervised!(
        {GameServer,
         id: id,
         board: Boards.get_board!(board.id),
         team_names: ["Red", "Blue", "Gold"],
         shuffle: &Enum.reverse/1}
      )

      %{from: id}
    end

    test "fills in its teams in the order they were entered", %{conn: conn, from: from} do
      {:ok, view, _html} = live(conn, ~p"/?from=#{from}")

      assert has_element?(view, "#team-0", "Red")
      assert has_element?(view, "#team-1", "Blue")
      assert has_element?(view, "#team-2", "Gold")
      assert has_element?(view, "#teams-carried-over")
      refute has_element?(view, "#start-game[disabled]")
    end

    test "clearing the teams also drops the note", %{conn: conn, from: from} do
      {:ok, view, _html} = live(conn, ~p"/?from=#{from}")

      view |> element("#clear-teams") |> render_click()

      refute has_element?(view, "#team-0")
      refute has_element?(view, "#teams-carried-over")
    end

    test "fills in nothing if that game is gone", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/?from=no-such-game")

      refute has_element?(view, "#team-0")
      refute has_element?(view, "#teams-carried-over")
    end
  end

  describe "starting" do
    test "is disabled until there are two teams", %{conn: conn} do
      create_board("Apple")
      {:ok, view, _html} = live(conn, ~p"/")

      assert has_element?(view, "#start-game[disabled]")
      assert has_element?(view, "#teams-needed")

      add_team(view, "Red")
      assert has_element?(view, "#start-game[disabled]")
      assert has_element?(view, "#teams-needed")

      add_team(view, "Blue")
      refute has_element?(view, "#start-game[disabled]")
      refute has_element?(view, "#teams-needed")
    end

    test "with one team, a forced start shows an error and starts nothing", %{conn: conn} do
      create_board("Apple")
      {:ok, view, _html} = live(conn, ~p"/")
      add_team(view, "Red")

      render_hook(view, "start", %{})

      assert has_element?(view, "#flash-error", "Add at least 2 teams.")
    end

    test "starts a game with the teams and goes to its host screen", %{conn: conn} do
      board = create_board("Apple")
      {:ok, view, _html} = live(conn, ~p"/")
      add_team(view, "Red")
      add_team(view, "Blue")

      assert {:error, {:live_redirect, %{to: "/games/" <> rest}}} =
               view |> element("#start-game") |> render_click()

      id = String.replace_suffix(rest, "/host", "")
      stop_game_on_exit(id)

      assert {:ok, %{board: %{id: board_id}, game: game}} = GameServer.get(id)
      assert board_id == board.id
      assert game.phase == :selecting
      assert game.teams |> Map.values() |> Enum.map(& &1.name) |> Enum.sort() == ["Blue", "Red"]
    end

    test "coming from a finished game, announces the new game to it", %{conn: conn} do
      create_board("Apple")
      :ok = GameServer.subscribe("finished-game")
      {:ok, view, _html} = live(conn, ~p"/?from=finished-game")
      add_team(view, "Red")
      add_team(view, "Blue")

      assert {:error, {:live_redirect, %{to: "/games/" <> rest}}} =
               view |> element("#start-game") |> render_click()

      new_id = String.replace_suffix(rest, "/host", "")
      stop_game_on_exit(new_id)
      assert_receive {:next_game, "finished-game", ^new_id}
    end

    test "shows an error for a board with no clues", %{conn: conn} do
      {:ok, _} =
        Boards.create_board(Cluebert.DataCase.unique_collection(), %{
          name: Cluebert.DataCase.unique_board_name("Empty")
        })

      {:ok, view, _html} = live(conn, ~p"/")
      add_team(view, "Red")
      add_team(view, "Blue")

      view |> element("#start-game") |> render_click()

      assert has_element?(view, "#flash-error", "That board has no clues yet.")
    end
  end
end
