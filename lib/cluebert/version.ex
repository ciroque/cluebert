defmodule Cluebert.Version do
  @moduledoc """
  The running app's version, from `mix.exs` by way of the OTP application
  spec. Releases keep it equal to the chart's `appVersion` (ADR 12).
  """

  @doc """
  The version, such as `"0.3.0"`. Every page shows it in a
  `<meta name="cluebert-version">` tag.
  """
  @spec version() :: String.t()
  def version, do: :cluebert |> Application.spec(:vsn) |> to_string()
end
