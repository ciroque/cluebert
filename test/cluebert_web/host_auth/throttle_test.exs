defmodule CluebertWeb.HostAuth.ThrottleTest do
  use ExUnit.Case, async: true

  alias CluebertWeb.HostAuth.Throttle

  setup do
    name = :"throttle_test_#{System.unique_integer([:positive])}"
    start_supervised!({Throttle, name: name})
    %{name: name}
  end

  # The start of a minute, so tests can step through it.
  @minute 1_800_000_000 - rem(1_800_000_000, 60)

  defp fail(name, times, now), do: for(_ <- 1..times, do: Throttle.record_failure(name, now))

  test "allows checks until the limit is reached within a minute", %{name: name} do
    max = Throttle.max_failures()

    fail(name, max - 1, @minute)
    assert Throttle.check(name, @minute + 1) == :ok

    fail(name, 1, @minute + 1)
    assert Throttle.check(name, @minute + 15) == {:throttled, 45}
  end

  test "lets checks through again in the next minute", %{name: name} do
    fail(name, Throttle.max_failures(), @minute)

    assert Throttle.check(name, @minute + 60) == :ok
  end

  test "counts each minute on its own and forgets old ones", %{name: name} do
    max = Throttle.max_failures()

    fail(name, max - 1, @minute)
    fail(name, max - 1, @minute + 60)

    assert Throttle.check(name, @minute + 61) == :ok
    assert :ets.tab2list(name) == [{div(@minute, 60) + 1, max - 1}]
  end

  test "reset/1 forgets every failure", %{name: name} do
    fail(name, Throttle.max_failures(), @minute)
    :ok = Throttle.reset(name)

    assert Throttle.check(name, @minute) == :ok
  end
end
