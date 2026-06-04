defmodule Exercise.Repo.Migrations.AddPopularity do
  use Ecto.Migration

  def change do
    alter table(:activities) do
      add :popularity_score, :integer, null: false
    end

    execute("UPDATE activities SET popularity_score = 0")

    create index(:activities, [:popularity_score])
  end
end
