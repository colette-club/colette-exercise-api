defmodule Exercise.Repo.Migrations.CreateWaitingListEntries do
  use Ecto.Migration

  def change do
    create table(:waiting_list_entries, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false

      add :activity_id, references(:activities, type: :binary_id, on_delete: :delete_all),
        null: false

      add :converted_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    # Partial unique index: one *active* (still-waiting) entry per (user, activity).
    # Converted rows (converted_at set) don't count, so a member can re-join the waiting
    # list after converting, if the activity fills up again on a later occasion.
    create unique_index(:waiting_list_entries, [:user_id, :activity_id],
             where: "converted_at IS NULL"
           )

    # Used to fan out notifications to everyone still waiting on an activity when a seat
    # frees up (see Communities.NotifyWaitingListHandler).
    create index(:waiting_list_entries, [:activity_id])
  end
end
