defmodule Exercise.Repo.Migrations.AddAgendaPinned do
  use Ecto.Migration

  def change do
    alter table(:activities) do
      add :pinned, :boolean, null: false
    end

    execute("UPDATE activities SET pinned = false")

    create index(:activities, [:pinned])
  end
end
