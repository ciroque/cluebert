# 16. Boards can be exported as JSON

Date: 2026-12-02

## Status

Accepted. Adds to ADR 9, whose build plan had no export. Implemented in
`Cluebert.Boards.Export` and `CluebertWeb.BoardExportController`.

## Context

ADR 9 brings boards in as JSON files and lets hosts edit them in the app.
Since then, boards are increasingly written and edited in the app, and a
board edited there exists only in the database:

- Its JSON file, if it had one, is out of date, and re-importing it would
  undo the edits.
- Soft deletes (ADR 14) recover a deleted board, but not a lost or broken
  database.
- There is no way to copy a board to another Cluebert, such as a
  development copy, or to hand it to someone to edit in a text editor.

## Decision

**Boards can be downloaded in the format they're imported in**
(`docs/board-format.md`), behind the host password (ADR 13):

- `/export/boards`: every board, as a list, named
  `cluebert-boards-YYYY-MM-DD.json`. **Export all** on the Boards page.
- `/export/collections/:id`: one collection's boards, as a list. A download
  button on each collection with boards.
- `/export/boards/:id`: one board, as an object. A download button on each
  board, and **Export JSON** in the board editor.

The routes are under `/export`, not `/boards/...`, so they can't collide
with `/boards/:id`.

Every field is written, including each clue's value, in the documented key
order, so a file imports back as the same boards (tested) and reads well.
Deleted boards are not exported. Ids aren't written: importing never
relies on them.

## Consequences

- "Export all" is a backup of the board library that anyone with the
  password can take, and restore with Import JSON and *Replace*.
- An exported board can be edited in a text editor and imported back, with
  *Replace*, or into another Cluebert.
- The board format is now written by Cluebert as well as read, so changing
  it means changing the export too. The round-trip test catches the export
  and import disagreeing.
- This is not a database backup: it has no games (which aren't stored, ADR
  4), no Recently deleted boards, and no history. Backing up the database
  remains the cluster's job.
