# 14. Deleted boards can be restored for 90 days

Date: 2026-12-01

## Status

Accepted. Amends ADR 9 (deleting boards). Implemented in `Cluebert.Boards`,
`Cluebert.Boards.Purger` and `/boards/deleted`.

## Context

Deleting a board removed it, with its categories and clues, at once. A
confirmation dialog was the only safeguard. Importing with *Replace* did the
same to the board it replaced.

ADR 10 counted on boards being re-imported from their JSON files. That only
works for boards that have one: a board written or edited in the app exists
only in the database.

With a shared password (ADR 13), several hosts share one board library, and
any of them can delete any board. A board deleted by mistake, by someone
else, or replaced by an import, should be recoverable without a database
backup.

## Decision

**Deleting a board marks it deleted instead of removing it.** `boards` has a
`deleted_at` column, set when the board is deleted.

- Every query for boards ignores deleted ones: the Boards page, New game,
  the editor, starting a game and import's check for an existing board.
- Board names are unique within a collection among boards that aren't
  deleted: a partial unique index, `WHERE deleted_at IS NULL`. A deleted
  board doesn't block a new board with its name.
- **Recently deleted** (`/boards/deleted`, linked from Boards with a count)
  lists deleted boards with their collection, when they were deleted and
  when they will be purged. Each can be **restored** to its collection, or
  **deleted for good** after a confirmation. Restoring fails, with a
  message, if the collection now has a board with the same name.
- Importing with *Replace* deletes the old board this way too, so its
  previous version can be restored.
- **Purging.** Boards deleted more than 90 days ago are deleted for good,
  with their categories and clues, by `Cluebert.Boards.Purger`. It runs a
  minute after the app starts and then every six hours. The app has one pod
  (ADR 11), so it runs in one place, and running twice would be harmless.
- Deleting a collection is still allowed only when it has no boards. Its
  boards in Recently deleted are deleted for good with it, since there would
  be no collection to restore them to.

Categories and clues are still deleted at once. They are edited inside a
board, a mistake there is small, and restoring them one by one would need
far more UI.

## Consequences

- A deleted or replaced board can be restored for 90 days, by anyone with
  the password.
- A deleted board still takes space until it is purged. Boards are small.
- Every new query for boards must start from the boards that aren't deleted.
  `Cluebert.Boards` does this in one place (`live_boards/0`), and code
  outside it should go through it.
- Games are unaffected: a game copies its board when it starts (ADR 5), and
  a deleted board can't be chosen for a new game.
- There is still no history of edits. Changing a clue's text, or deleting a
  category or clue, can't be undone.
