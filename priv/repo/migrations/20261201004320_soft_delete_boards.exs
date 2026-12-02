defmodule Cluebert.Repo.Migrations.SoftDeleteBoards do
  use Ecto.Migration

  # Deleted boards are kept for a while so they can be restored (ADR 14).
  # Names stay unique within a collection among boards that aren't deleted,
  # so a deleted board doesn't block a new one with its name. The index
  # keeps its name, which Board's unique_constraint refers to.
  def change do
    alter table(:boards) do
      add :deleted_at, :utc_datetime
    end

    drop unique_index(:boards, [:collection_id, :name])

    create unique_index(:boards, [:collection_id, :name],
             name: :boards_collection_id_name_index,
             where: "deleted_at IS NULL"
           )

    # For listing deleted boards and purging old ones.
    create index(:boards, [:deleted_at], where: "deleted_at IS NOT NULL")
  end
end
