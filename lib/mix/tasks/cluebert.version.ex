defmodule Mix.Tasks.Cluebert.Version do
  @shortdoc "Sets the version in mix.exs and Chart.yaml at once"

  @moduledoc """
  Sets the app's version everywhere it is kept (ADR 12): `mix.exs`
  `version`, and `charts/cluebert/Chart.yaml` `version` and `appVersion`.

      $ mix cluebert.version          # prints the current version
      $ mix cluebert.version patch    # 0.3.0 -> 0.3.1
      $ mix cluebert.version minor    # 0.3.0 -> 0.4.0
      $ mix cluebert.version major    # 0.3.0 -> 1.0.0
      $ mix cluebert.version 0.4.0-rc.1

  `patch`, `minor` and `major` drop any prerelease suffix. The new version
  must be later than the current one, and the three places must agree
  before anything is changed. Commit the result in a version-bump PR, then
  tag the merge commit `vX.Y.Z`.
  """
  use Mix.Task

  @mix_exs "mix.exs"
  @chart_yaml "charts/cluebert/Chart.yaml"

  @mix_version ~r/^(\s*version: )"([^"]*)"/m
  @chart_version ~r/^version: *"?([^"\s]*)"?[ \t]*$/m
  @chart_app_version ~r/^appVersion: *"?([^"\s]*)"?[ \t]*$/m

  @impl Mix.Task
  def run(args) do
    {opts, args} = OptionParser.parse!(args, strict: [root: :string])
    root = Keyword.get(opts, :root, File.cwd!())

    case args do
      [] ->
        Mix.shell().info(current_version!(root))

      [arg] ->
        case set_version(root, arg) do
          {:ok, old, new} ->
            Mix.shell().info("#{old} -> #{new} in #{@mix_exs} and #{@chart_yaml}")

          {:error, message} ->
            Mix.raise(message)
        end

      _ ->
        Mix.raise("Usage: mix cluebert.version [X.Y.Z | patch | minor | major]")
    end
  end

  @doc """
  The version all three places agree on. Raises if they don't.
  """
  @spec current_version!(Path.t()) :: String.t()
  def current_version!(root) do
    case read(root) do
      {:ok, _mix, _chart, version} -> version
      {:error, message} -> Mix.raise(message)
    end
  end

  @doc """
  Sets the version under `root` to `arg`: `"patch"`, `"minor"`, `"major"`,
  or a version such as `"1.2.3"`. Returns the old and new versions, or an
  error without changing any file.
  """
  @spec set_version(Path.t(), String.t()) ::
          {:ok, String.t(), String.t()} | {:error, String.t()}
  def set_version(root, arg) do
    with {:ok, mix, chart, old} <- read(root),
         {:ok, new} <- next_version(old, arg) do
      File.write!(Path.join(root, @mix_exs), Regex.replace(@mix_version, mix, ~s(\\1"#{new}")))

      chart =
        chart
        |> then(&Regex.replace(@chart_version, &1, "version: #{new}"))
        |> then(&Regex.replace(@chart_app_version, &1, ~s(appVersion: "#{new}")))

      File.write!(Path.join(root, @chart_yaml), chart)
      {:ok, old, new}
    end
  end

  @doc """
  The version after `current` for `arg`: `"patch"`, `"minor"`, `"major"`, or
  a later version such as `"1.2.3"`.
  """
  @spec next_version(String.t(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def next_version(current, arg) do
    current = Version.parse!(current)

    new =
      case arg do
        "patch" -> {:ok, %{current | patch: current.patch + 1}}
        "minor" -> {:ok, %{current | minor: current.minor + 1, patch: 0}}
        "major" -> {:ok, %Version{major: current.major + 1, minor: 0, patch: 0}}
        _ -> parse(arg)
      end

    with {:ok, new} <- new do
      new = %{new | pre: if(arg in ~w(patch minor major), do: [], else: new.pre), build: nil}

      if Version.compare(new, current) == :gt do
        {:ok, to_string(new)}
      else
        {:error, "#{new} is not later than the current version, #{current}"}
      end
    end
  end

  defp parse(arg) do
    case Version.parse(arg) do
      {:ok, %Version{build: nil} = version} ->
        {:ok, version}

      _ ->
        {:error,
         "#{inspect(arg)} is not patch, minor, major or a version such as 1.2.3 or 1.2.3-rc.1"}
    end
  end

  # Both files' contents and the version they share, or what's wrong.
  defp read(root) do
    mix = File.read!(Path.join(root, @mix_exs))
    chart = File.read!(Path.join(root, @chart_yaml))

    found = [
      {"#{@mix_exs} version", one_match(@mix_version, mix, 2)},
      {"#{@chart_yaml} version", one_match(@chart_version, chart, 1)},
      {"#{@chart_yaml} appVersion", one_match(@chart_app_version, chart, 1)}
    ]

    case Enum.find(found, fn {_where, version} -> version == nil end) do
      {where, nil} ->
        {:error, "Couldn't find exactly one #{where}"}

      nil ->
        case found |> Enum.map(&elem(&1, 1)) |> Enum.uniq() do
          [version] ->
            {:ok, mix, chart, version}

          _ ->
            {:error,
             "The versions differ, fix them by hand first: " <>
               Enum.map_join(found, ", ", fn {where, v} -> "#{where} #{v}" end)}
        end
    end
  end

  defp one_match(regex, text, group) do
    case Regex.scan(regex, text) do
      [match] -> Enum.at(match, group)
      _ -> nil
    end
  end
end
