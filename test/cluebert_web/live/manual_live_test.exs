defmodule CluebertWeb.ManualLiveTest do
  use CluebertWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @sections ~w(what-you-need boards start screens play end next-game manage-boards good-to-know)

  test "shows every section, each linked from the contents", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/manual")

    assert has_element?(view, "#manual")
    assert page_title(view) =~ "Host manual"

    for id <- @sections do
      assert has_element?(view, "section#manual-#{id} h2")
      assert has_element?(view, ~s(#manual-contents a[href="#manual-#{id}"]))
    end
  end

  test "links to the pages it describes", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/manual")

    for path <- ["/", "/boards", "/boards/import"] do
      assert has_element?(view, ~s(#manual a[href="#{path}"]))
    end
  end

  test "the header links to the manual from every page", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert {:error, {:live_redirect, %{to: "/manual"}}} =
             view |> element("#nav-manual") |> render_click()

    {:ok, view, _html} = live(conn, ~p"/boards")
    assert has_element?(view, ~s(#nav-manual[href="/manual"]))
  end
end
