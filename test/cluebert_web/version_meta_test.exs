defmodule CluebertWeb.VersionMetaTest do
  use CluebertWeb.ConnCase, async: true

  test "every page names the app's version in a meta tag", %{conn: conn} do
    version = Mix.Project.config()[:version]

    for path <- [~p"/", ~p"/manual", ~p"/games/abc"] do
      meta =
        conn
        |> get(path)
        |> html_response(200)
        |> LazyHTML.from_document()
        |> LazyHTML.query(~s(head meta[name="cluebert-version"]))

      assert LazyHTML.attribute(meta, "content") == [version], path
    end
  end
end
