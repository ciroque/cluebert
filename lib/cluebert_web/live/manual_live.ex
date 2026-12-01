defmodule CluebertWeb.ManualLive do
  @moduledoc """
  The host manual at `/manual`: how to prepare, run and finish a game, and
  how to manage boards. Linked from the header, and laid out to print
  cleanly. The text is in `CluebertWeb.ManualComponents`, which the host
  screen's manual panel shares.
  """
  use CluebertWeb, :live_view

  import CluebertWeb.ManualComponents

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :page_title, "Host manual")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <article id="manual" class="mx-auto max-w-3xl space-y-10 text-zinc-700">
        <header class="space-y-3">
          <p class="text-sm font-medium uppercase tracking-wide text-zinc-500">Host manual</p>
          <h1 class="text-3xl font-bold tracking-tight text-zinc-900">How to run Cluebert</h1>
          <p class="text-lg">
            Cluebert is a quiz game for a group in one room. You, the host, run the game
            from your screen. Everyone else watches the board on a shared screen. Teams take
            turns choosing clues and answering out loud, and you decide whether each answer
            is right. Nobody needs a device of their own.
          </p>
        </header>

        <.manual_contents
          id="manual-contents"
          class="rounded-xl border border-zinc-200 bg-white p-6 shadow-sm print:hidden"
        />

        <.manual_sections />
      </article>
    </Layouts.app>
    """
  end
end
