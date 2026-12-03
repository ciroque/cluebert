defmodule CluebertWeb.ManualComponents do
  @moduledoc """
  The host manual's text, shared by the `/manual` page and the manual panel
  that the New game and host screens open beside themselves.

  It describes behavior set by the ADRs and `Cluebert.Game`. When a rule or
  a screen changes, update it in the same PR.
  """
  use CluebertWeb, :html

  @sections [
    {"what-you-need", "What you need"},
    {"boards", "Get a board ready"},
    {"start", "Start a game"},
    {"screens", "Set up the two screens"},
    {"play", "Play"},
    {"end", "End the game"},
    {"next-game", "Play again"},
    {"manage-boards", "Manage boards"},
    {"good-to-know", "Good to know"}
  ]

  # Wide screens make room for the open panel by padding the page; narrower
  # ones show it over the page.
  @page_padding "xl:pr-[30rem]"

  @doc """
  Renders the Manual button, which opens the manual panel beside the page,
  and closes it when pressed again. The page needs a `manual_panel/1`.

  With `section`, such as `"play"`, opening the panel scrolls it to that
  section (`manual-play`) instead of the top.

  Opening and closing happen in the browser only (`Phoenix.LiveView.JS`),
  so they never reach the server, and the panel stays as it is while the
  page updates.
  """
  attr :id, :string, default: "open-manual"
  attr :section, :string, default: nil, doc: "the section to open at, e.g. \"play\""

  def manual_button(assigns) do
    ~H"""
    <button
      type="button"
      id={@id}
      phx-click={toggle_manual(@section)}
      aria-controls="manual-panel"
      aria-expanded="false"
      data-manual-toggle
      class="inline-flex cursor-pointer items-center gap-2 rounded-lg border border-zinc-300 bg-white px-4 py-2 text-sm font-semibold text-zinc-700 shadow-sm transition-colors hover:border-blue-300 hover:bg-blue-50 hover:text-blue-700 aria-expanded:border-blue-300 aria-expanded:bg-blue-50 aria-expanded:text-blue-700"
    >
      <.icon name="hero-book-open" class="size-4" /> Manual
    </button>
    """
  end

  @doc """
  Renders the manual in a panel on the right of the window, hidden until
  `manual_button/1` opens it. It closes only with that button or its own
  close button: the page stays usable while it is open, so the host can
  read it during a game. Links in it open in a new tab, so the page itself
  never changes.
  """
  def manual_panel(assigns) do
    assigns = assign(assigns, :page_padding, @page_padding)

    ~H"""
    <aside
      id="manual-panel"
      aria-label="Host manual"
      phx-hook=".ManualPanel"
      phx-mounted={JS.remove_class(@page_padding, to: "body")}
      class="fixed inset-y-0 right-0 z-40 hidden w-full max-w-[30rem] overflow-y-auto border-l border-zinc-200 bg-white shadow-xl print:hidden"
    >
      <div
        data-manual-header
        class="sticky top-0 z-10 flex items-center justify-between gap-4 border-b border-zinc-200 bg-white px-6 py-4"
      >
        <h2 class="text-lg font-bold tracking-tight text-zinc-900">Host manual</h2>
        <div class="flex items-center gap-1">
          <a
            href={~p"/manual"}
            target="_blank"
            id="manual-panel-new-tab"
            class="inline-flex items-center gap-1 rounded-md px-2 py-1.5 text-sm font-medium text-zinc-600 transition-colors hover:bg-zinc-100 hover:text-zinc-900"
          >
            <.icon name="hero-arrow-top-right-on-square" class="size-4" /> New tab
          </a>
          <button
            type="button"
            id="close-manual"
            phx-click={toggle_manual(nil)}
            aria-label="Close the manual"
            class="cursor-pointer rounded-md p-1.5 text-zinc-500 transition-colors hover:bg-zinc-100 hover:text-zinc-900"
          >
            <.icon name="hero-x-mark" class="size-5" />
          </button>
        </div>
      </div>
      <%!-- Sections scroll to below the sticky header when a contents link is used. --%>
      <div class="space-y-8 px-6 py-6 text-zinc-700 [&_section]:scroll-mt-20">
        <.manual_contents id="manual-panel-contents" />
        <.manual_sections link_target="_blank" />
      </div>
    </aside>
    <script :type={Phoenix.LiveView.ColocatedHook} name=".ManualPanel">
      // Scrolls the panel to a section when a Manual button opens it at one.
      // Closing sends no section, and opening without one keeps the top.
      // LiveView shows the panel a frame or two after the event, so this
      // waits until it is visible before scrolling.
      export default {
        mounted() {
          this.el.addEventListener("cluebert:manual-section", (e) => {
            const opening = document.querySelector("[data-manual-toggle]")
              ?.getAttribute("aria-expanded") === "true"
            if (!opening) return
            const scroll = (framesLeft) => {
              const section = this.el.querySelector(`#manual-${e.detail.section}`)
              const visible = this.el.getClientRects().length > 0
              if (!section) return
              if (!visible) {
                if (framesLeft > 0) requestAnimationFrame(() => scroll(framesLeft - 1))
                return
              }
              const header = this.el.querySelector("[data-manual-header]")
              this.el.scrollTop = section.offsetTop - (header?.offsetHeight ?? 0) - 16
            }
            scroll(30)
          })
        }
      }
    </script>
    """
  end

  defp toggle_manual(section) do
    %JS{}
    |> JS.toggle(
      to: "#manual-panel",
      in: {"transition-transform ease-out duration-200", "translate-x-full", "translate-x-0"},
      out: {"transition-transform ease-in duration-150", "translate-x-0", "translate-x-full"},
      time: 200
    )
    |> JS.toggle_class(@page_padding, to: "body")
    |> JS.toggle_attribute({"aria-expanded", "true", "false"}, to: "[data-manual-toggle]")
    |> go_to_section(section)
  end

  defp go_to_section(js, nil), do: js

  defp go_to_section(js, section) do
    JS.dispatch(js, "cluebert:manual-section", to: "#manual-panel", detail: %{section: section})
  end

  @doc """
  Renders the contents: a numbered list of links to each section.
  """
  attr :id, :string, required: true
  attr :class, :any, default: nil

  def manual_contents(assigns) do
    assigns = assign(assigns, :sections, @sections)

    ~H"""
    <nav id={@id} aria-label="Contents" class={@class}>
      <h2 class="text-sm font-semibold uppercase tracking-wide text-zinc-500">Contents</h2>
      <ol class="mt-3 grid gap-x-6 gap-y-1 sm:grid-cols-2">
        <li :for={{{id, title}, number} <- Enum.with_index(@sections, 1)}>
          <a href={"#manual-#{id}"} class="text-blue-700 hover:underline">{number}. {title}</a>
        </li>
      </ol>
    </nav>
    """
  end

  @doc """
  Renders every section of the manual. Each section's id is `manual-` and
  its slug, such as `manual-play`.

  Links to other pages open in place by default. Set `link_target` to
  `"_blank"` where leaving the page would be unwelcome, such as on the host
  screen during a game.
  """
  attr :link_target, :string, default: nil

  def manual_sections(assigns) do
    ~H"""
    <.section id="manual-what-you-need" title="What you need">
      <ul class="list-disc space-y-2 pl-6">
        <li>
          <strong>A computer for you, the host.</strong>
          Your screen shows the answers, so keep it where only you can see it.
        </li>
        <li>
          <strong>A shared screen</strong>
          that everyone can see: a TV, a projector, or a second monitor connected to your
          computer as an extra display.
        </li>
        <li>
          <strong>At least two teams.</strong> A team can be a group or a single player.
        </li>
        <li><strong>A board</strong> of clues to play. Cluebert comes with a sample board.</li>
      </ul>
    </.section>

    <.section id="manual-boards" title="Get a board ready">
      <p>
        A board is a set of categories, each with clues. It can have any number of
        categories, and they don't need the same number of clues. Each clue has a <em>prompt</em>
        that everyone sees, a <em>response</em>
        that only you see, and a value in points.
      </p>
      <p>
        Boards are grouped into collections, for example one per class or subject. To get
        a board:
      </p>
      <ul class="list-disc space-y-2 pl-6">
        <li>
          <strong>Import one.</strong>
          Go to
          <.page_link target={@link_target} to={~p"/boards/import"}>Boards → Import JSON</.page_link>
          and paste the board's JSON or choose <code>.json</code>
          files. The page explains the format, so boards can be written by hand or
          generated by another tool.
        </li>
        <li>
          <strong>Build one in the app.</strong>
          Go to <.page_link target={@link_target} to={~p"/boards"}>Boards</.page_link>, add a board to a
          collection, and open it to add categories and clues.
        </li>
      </ul>
      <p>
        See <a href="#manual-manage-boards" class="text-blue-700 hover:underline">Manage boards</a>
        for more.
      </p>
    </.section>

    <.section id="manual-start" title="Start a game">
      <p>Go to <.page_link target={@link_target} to={~p"/"}>New game</.page_link>.</p>
      <ol class="list-decimal space-y-2 pl-6">
        <li>
          <strong>Add the teams.</strong>
          Type each team's name and press Add. Names must be different from each other,
          ignoring capital letters. Use the × next to a name to remove it.
        </li>
        <li>
          <strong>Choose a board</strong> from the list, grouped by collection.
        </li>
        <li>
          <strong>Press Start.</strong>
          Cluebert shuffles the teams into a random play order and opens the host screen.
        </li>
      </ol>
    </.section>

    <.section id="manual-screens" title="Set up the two screens">
      <p>A game has two screens:</p>
      <ul class="list-disc space-y-2 pl-6">
        <li>
          <strong>The host screen</strong>
          is yours. It shows the board, the scores, whose turn it is, and the response to
          the open clue. <strong>Never show it to the players.</strong>
        </li>
        <li>
          <strong>The player screen</strong>
          is for everyone. It shows the board, the scores, whose turn it is, and the open
          clue in large text, but never the responses. Nothing on it can be clicked except
          the full-screen button.
        </li>
      </ul>
      <ol class="list-decimal space-y-2 pl-6">
        <li>
          On the host screen, press <strong>Open player screen</strong>. It opens in a new window.
        </li>
        <li>Drag that window onto the shared screen.</li>
        <li>
          Press the <strong>Full screen</strong>
          button in its bottom right corner. The button disappears in full screen. Press Esc to leave
          full screen.
        </li>
      </ol>
      <p>
        Leave the player screen open between games. When you start the next game from the
        host screen, the player screen switches to it by itself.
      </p>
    </.section>

    <.section id="manual-play" title="Play">
      <p>
        The scores on both screens highlight the team whose turn it is. On their turn:
      </p>
      <ol class="list-decimal space-y-2 pl-6">
        <li>
          <strong>The team chooses a clue</strong>
          by calling out a category and a value, such as “Plants for 200”.
        </li>
        <li>
          <strong>You click that clue</strong>
          on the host screen. The prompt appears large on the player screen. Read it
          aloud.
        </li>
        <li><strong>The team answers out loud.</strong></li>
        <li>
          <strong>You judge the answer</strong>
          against the response shown on your screen. You decide what counts as right.
        </li>
      </ol>
      <div class="grid gap-4 sm:grid-cols-2">
        <div class="rounded-lg border border-emerald-200 bg-emerald-50 p-4">
          <p class="font-semibold text-emerald-900">Correct</p>
          <p class="mt-1 text-sm text-emerald-900">
            The team scores the clue's value, the clue is marked done on the board, and <strong>the same team chooses again</strong>.
          </p>
        </div>
        <div class="rounded-lg border border-red-200 bg-red-50 p-4">
          <p class="font-semibold text-red-900">Incorrect</p>
          <p class="mt-1 text-sm text-red-900">
            No points are lost. The clue stays on the board for anyone to choose later,
            and <strong>the turn passes to the next team</strong>.
          </p>
        </div>
      </div>
      <p>
        There are no buzzers and no stealing: only the team whose turn it is answers.
      </p>
    </.section>

    <.section id="manual-end" title="End the game">
      <p>The game ends when every clue has been answered correctly.</p>
      <p>
        To stop early, press <strong>End game</strong>
        on the host screen and confirm. Use it when time runs out, or when the clues left
        are ones nobody can answer. Scores are final once the game ends.
      </p>
      <p>
        Both screens then show the final standings, highest score first. Teams with the
        same score share a place.
      </p>
    </.section>

    <.section id="manual-next-game" title="Play again">
      <p>
        On the host screen, press <strong>New game</strong>. The setup page opens with:
      </p>
      <ul class="list-disc space-y-2 pl-6">
        <li>the same teams filled in, ready for a rematch;</li>
        <li>the next board in the list chosen, so you don't replay the same one by accident.</li>
      </ul>
      <p>
        Change either if you like. Press <strong>Clear all</strong>
        to remove every team for a new group. The player screen switches to the new game
        when you start it.
      </p>
    </.section>

    <.section id="manual-manage-boards" title="Manage boards">
      <p>
        Under <.page_link target={@link_target} to={~p"/boards"}>Boards</.page_link> you can:
      </p>
      <ul class="list-disc space-y-2 pl-6">
        <li>
          <strong>Collections:</strong>
          create, rename and delete them. A collection can only be deleted when it has no
          boards. Deleting it also deletes, for good, any of its boards in Recently deleted.
        </li>
        <li>
          <strong>Boards:</strong>
          add, rename, move to another collection, and delete them. Board names must be
          different within a collection.
        </li>
        <li>
          <strong>Recently deleted:</strong>
          a deleted board isn't gone yet. It stays under <strong>Recently deleted</strong>
          for 90 days, where you can restore it to its collection or delete it for good.
          If the collection has a new board with the same name by then, rename or delete
          that one first.
        </li>
        <li>
          <strong>Board editor:</strong>
          select a board to open it. Add, edit, delete and reorder its categories and
          clues. Moving a category earlier or later moves its column left or right.
        </li>
        <li>
          <strong>Import JSON:</strong>
          add boards from files or pasted JSON. Tick
          <em>Replace boards that already exist in their collection</em>
          to update boards you imported before; the old versions go to Recently deleted.
          Without it, a board with the same name stops the import, and nothing in the file
          is imported.
        </li>
        <li>
          <strong>Export:</strong>
          download boards as JSON, in the same format Import reads. <strong>Export all</strong>
          saves every board in one file, which is a good backup. The download button on a
          collection or a board saves just that one, and so does <strong>Export JSON</strong>
          in the board editor. Edit the file and import it back with Replace, or import it
          into another Cluebert.
        </li>
      </ul>
      <p>
        Changes to a board don't affect a game already being played with it. The game
        keeps the board as it was when the game started.
      </p>
    </.section>

    <.section id="manual-good-to-know" title="Good to know">
      <ul class="list-disc space-y-2 pl-6">
        <li>
          <strong>This manual opens beside the game.</strong>
          Press <strong>Manual</strong>
          on the New game or host screen to open it, and press it again, or ×, to close it.
          It opens at <a href="#manual-start" class="text-blue-700 hover:underline">Start a game</a>
          on the New game screen, and at
          <a href="#manual-play" class="text-blue-700 hover:underline">Play</a>
          on the host screen.
          It stays open while you play.
        </li>
        <li>
          <strong>Refreshing is safe.</strong>
          Reloading the host or player screen, or closing and reopening it, picks the game
          up where it was.
        </li>
        <li>
          <strong>Games aren't saved.</strong>
          A game lives only while Cluebert is running. If the app is restarted or updated,
          games in progress end and their scores are lost. Boards are saved and are not
          affected.
        </li>
        <li>
          <strong>Finished games are cleared after an hour.</strong>
          After that, their screens show “No game here”. Start a new game from <.page_link
            target={@link_target}
            to={~p"/"}
          >New game</.page_link>.
        </li>
        <li>
          <strong>The host's pages need the password.</strong>
          New game, Boards and the host screen ask for the Cluebert username and password.
          Your browser remembers them until you close it. The player screen and this manual
          don't ask, so a TV can show the board without them. Everyone with the password
          shares the same boards, and can judge a game if they have its host screen's
          address, so keep that address to yourself. After many wrong passwords in a
          minute, Cluebert stops accepting the password until the minute is over;
          anyone already signed in carries on as normal.
        </li>
        <li>
          <strong>Team names are not stored.</strong>
          They are forgotten when the game is cleared, so children's names never end up
          in the database.
        </li>
      </ul>
    </.section>
    """
  end

  attr :id, :string, required: true
  attr :title, :string, required: true
  slot :inner_block, required: true

  defp section(assigns) do
    ~H"""
    <section id={@id} class="scroll-mt-6 space-y-4 break-inside-avoid-page">
      <h2 class="text-xl font-bold tracking-tight text-zinc-900">{@title}</h2>
      {render_slot(@inner_block)}
    </section>
    """
  end

  attr :to, :string, required: true
  attr :target, :string, default: nil
  slot :inner_block, required: true

  defp page_link(%{target: nil} = assigns) do
    assigns = assign(assigns, :class, link_class())

    ~H"""
    <.link navigate={@to} class={@class}>{render_slot(@inner_block)}</.link>
    """
  end

  defp page_link(assigns) do
    assigns = assign(assigns, :class, link_class())

    ~H"""
    <a href={@to} target={@target} class={@class}>{render_slot(@inner_block)}</a>
    """
  end

  defp link_class, do: "font-medium text-blue-700 hover:underline"
end
