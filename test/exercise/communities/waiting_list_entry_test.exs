defmodule Exercise.Communities.WaitingListEntryTest do
  use Exercise.DataCase, async: true

  import Exercise.Factory

  alias Exercise.Communities.WaitingListEntry

  describe "changeset/2" do
    test "valid with user_id and activity_id on a full activity" do
      user = insert(:user)
      activity = insert(:activity, max_attendees: 1)
      insert(:activity_attendance, activity: activity)

      changeset =
        WaitingListEntry.changeset(%WaitingListEntry{}, %{
          user_id: user.id,
          activity_id: activity.id
        })

      assert changeset.valid?
    end

    test "rejects when the activity is not full (via Repo.insert)" do
      user = insert(:user)
      activity = insert(:activity, max_attendees: 5)

      result =
        %WaitingListEntry{}
        |> WaitingListEntry.changeset(%{user_id: user.id, activity_id: activity.id})
        |> Repo.insert()

      assert {:error, changeset} = result
      assert %{base: ["activity is not full"]} = errors_on(changeset)
    end

    test "requires user_id and activity_id" do
      changeset = WaitingListEntry.changeset(%WaitingListEntry{}, %{})
      refute changeset.valid?

      assert %{user_id: ["can't be blank"], activity_id: ["can't be blank"]} =
               errors_on(changeset)
    end

    test "enforces unique constraint on active entries" do
      user = insert(:user)
      activity = insert(:activity, max_attendees: 1)
      insert(:activity_attendance, activity: activity)

      assert {:ok, _} =
               %WaitingListEntry{}
               |> WaitingListEntry.changeset(%{user_id: user.id, activity_id: activity.id})
               |> Repo.insert()

      result =
        %WaitingListEntry{}
        |> WaitingListEntry.changeset(%{user_id: user.id, activity_id: activity.id})
        |> Repo.insert()

      assert {:error, changeset} = result
      assert %{user_id: ["has already been taken"]} = errors_on(changeset)
    end
  end

  describe "convert_changeset/1" do
    test "stamps converted_at" do
      entry = insert(:waiting_list_entry)
      changeset = WaitingListEntry.convert_changeset(entry)

      assert %DateTime{} = get_change(changeset, :converted_at)
    end
  end
end
