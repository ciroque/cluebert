defmodule Mix.Tasks.Cluebert.VersionTest do
  # Mix.shell/1 is global, so these tests run on their own.
  use ExUnit.Case, async: false

  alias Mix.Tasks.Cluebert.Version, as: VersionTask

  @chart """
  apiVersion: v2
  name: cluebert
  type: application
  version: 0.3.0
  appVersion: "0.3.0"
  """

  setup %{tmp_dir: root} do
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(Mix.Shell.IO) end)

    File.mkdir_p!(Path.join(root, "charts/cluebert"))
    File.write!(Path.join(root, "charts/cluebert/Chart.yaml"), @chart)

    File.write!(Path.join(root, "mix.exs"), """
    defmodule Cluebert.MixProject do
      def project do
        [
          app: :cluebert,
          version: "0.3.0",
          deps: [{:jason, version: "1.0"}]
        ]
      end
    end
    """)

    %{root: root}
  end

  defp versions(root) do
    mix = File.read!(Path.join(root, "mix.exs"))
    chart = File.read!(Path.join(root, "charts/cluebert/Chart.yaml"))

    {Regex.run(~r/^\s+version: "(.*)",$/m, mix, capture: :all_but_first),
     Regex.run(~r/^version: (.*)$/m, chart, capture: :all_but_first),
     Regex.run(~r/^appVersion: (.*)$/m, chart, capture: :all_but_first)}
  end

  @moduletag :tmp_dir

  test "sets all three places at once", %{root: root} do
    VersionTask.run(["--root", root, "minor"])

    assert versions(root) == {["0.4.0"], ["0.4.0"], [~s("0.4.0")]}

    assert_received {:mix_shell, :info,
                     ["0.3.0 -> 0.4.0 in mix.exs and charts/cluebert/Chart.yaml"]}

    # Nothing else in either file changes.
    assert File.read!(Path.join(root, "mix.exs")) =~ ~s({:jason, version: "1.0"})
    assert File.read!(Path.join(root, "charts/cluebert/Chart.yaml")) =~ "name: cluebert\n"
  end

  test "prints the current version with no argument", %{root: root} do
    VersionTask.run(["--root", root])

    assert_received {:mix_shell, :info, ["0.3.0"]}
  end

  test "computes the next version" do
    assert VersionTask.next_version("0.3.0", "patch") == {:ok, "0.3.1"}
    assert VersionTask.next_version("0.3.4", "minor") == {:ok, "0.4.0"}
    assert VersionTask.next_version("0.3.4", "major") == {:ok, "1.0.0"}
    assert VersionTask.next_version("0.4.0-rc.1", "patch") == {:ok, "0.4.1"}
    assert VersionTask.next_version("0.3.0", "0.4.0-rc.1") == {:ok, "0.4.0-rc.1"}
    assert VersionTask.next_version("0.4.0-rc.1", "0.4.0") == {:ok, "0.4.0"}
  end

  test "refuses a version that isn't later, or isn't a version" do
    assert {:error, _} = VersionTask.next_version("0.3.0", "0.3.0")
    assert {:error, _} = VersionTask.next_version("0.3.0", "0.2.9")
    assert {:error, _} = VersionTask.next_version("0.3.0", "v0.4.0")
    assert {:error, _} = VersionTask.next_version("0.3.0", "0.4.0+build.1")
    assert {:error, _} = VersionTask.next_version("0.3.0", "bigger")
  end

  test "changes nothing when the three places disagree", %{root: root} do
    chart_path = Path.join(root, "charts/cluebert/Chart.yaml")

    File.write!(
      chart_path,
      String.replace(@chart, ~s(appVersion: "0.3.0"), ~s(appVersion: "0.2.0"))
    )

    assert_raise Mix.Error, ~r/versions differ/, fn ->
      VersionTask.run(["--root", root, "patch"])
    end

    assert versions(root) == {["0.3.0"], ["0.3.0"], [~s("0.2.0")]}
  end

  test "reads this repository's own version" do
    assert VersionTask.current_version!(File.cwd!()) == Mix.Project.config()[:version]
  end
end
