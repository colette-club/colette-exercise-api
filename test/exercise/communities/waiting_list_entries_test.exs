defmodule Exercise.Communities.WaitingListEntriesTest do
  use Exercise.DataCase, async: true

  import Exercise.Factory

  alias Exercise.Communities
  alias Exercise.Communities.WaitingListEntries
  alias Exercise.Communities.WaitingListEntry

  describe "join_waiting_list/2" do
    test "creates a waiting list entry on a full activity" do
      user = insert(:user)
      activity = insert(:activity, max_attendees: 1)
      insert(:activity_attendance, activity: activity)

      assert {:ok, %WaitingListEntry{} = entry} =
               WaitingListEntries.join_waiting_list(user, activity)

      assert entry.user_id == user.id
      assert entry.activity_id == activity.id
      assert is_nil(entry.converted_at)
    end

    test "rejects when the activity is not full" do
      user = insert(:user)
      activity = insert(:activity, max_attendees: 5)

      assert {:error, changeset} = WaitingListEntries.join_waiting_list(user, activity)
      assert %{base: ["activity is not full"]} = errors_on(changeset)
    end

    test "rejects duplicate active entries via unique constraint" do
      user = insert(:user)
      activity = insert(:activity, max_attendees: 1)
      insert(:activity_attendance, activity: activity)

      assert {:ok, _} = WaitingListEntries.join_waiting_list(user, activity)
      assert {:error, changeset} = WaitingListEntries.join_waiting_list(user, activity)
      assert %{user_id: ["has already been taken"]} = errors_on(changeset)
    end
  end

  describe "convert_entry/2" do
    test "stamps converted_at on an active entry" do
      user = insert(:user)
      activity = insert(:activity, max_attendees: 1)
      insert(:activity_attendance, activity: activity)
      {:ok, entry} = WaitingListEntries.join_waiting_list(user, activity)

      assert {:ok, %WaitingListEntry{}} = WaitingListEntries.convert_entry(user, activity)
      assert Repo.get(WaitingListEntry, entry.id).converted_at
    end

    test "returns {:ok, nil} when there is no active entry" do
      user = insert(:user)
      activity = insert(:activity)

      assert {:ok, nil} = WaitingListEntries.convert_entry(user, activity)
    end
  end

  describe "waiting_count/1" do
    test "counts still-waiting entries" do
      activity = insert(:activity, max_attendees: 1)
      insert(:activity_attendance, activity: activity)
      insert(:waiting_list_entry, activity: activity)

      assert WaitingListEntries.waiting_count(activity) == 1
    end

    test "excludes converted entries" do
      activity = insert(:activity, max_attendees: 1)
      insert(:activity_attendance, activity: activity)
      insert(:waiting_list_entry, activity: activity, converted_at: DateTime.utc_now())

      assert WaitingListEntries.waiting_count(activity) == 0
    end
  end

  describe "list_waiting/1" do
    test "returns only still-waiting entries" do
      activity = insert(:activity, max_attendees: 1)
      insert(:activity_attendance, activity: activity)
      waiting = insert(:waiting_list_entry, activity: activity)
      insert(:waiting_list_entry, activity: activity, converted_at: DateTime.utc_now())

      entries = WaitingListEntries.list_waiting(activity)
      assert length(entries) == 1
      assert hd(entries).id == waiting.id
    end
  end

  describe "Communities.register_to_activity/2 (regression: converts waiting entry)" do
    test "registers and converts an existing waiting list entry atomically" do
      user = insert(:user)
      activity = insert(:activity, max_attendees: 1)

      # Create a registered attendee who will later unregister to free a seat.
      attendee = insert(:user)
      {:ok, _} = Communities.register_to_activity(attendee, activity)

      # User joins the waiting list (activity is full).
      {:ok, wl_entry} = WaitingListEntries.join_waiting_list(user, activity)
      assert is_nil(Repo.get(WaitingListEntry, wl_entry.id).converted_at)

      # The attendee unregisters, freeing a seat.
      {:ok, _} = Communities.unregister_from_activity(attendee, activity)

      # Now the waiting list user can register — their entry should be converted.
      {:ok, attendance} = Communities.register_to_activity(user, activity)
      assert attendance.user_id == user.id

      assert %WaitingListEntry{converted_at: %DateTime{}} =
               Repo.get(WaitingListEntry, wl_entry.id)
    end

    test "registration still works when there is no waiting entry to convert" do
      user = insert(:user)
      activity = insert(:activity, max_attendees: 5)

      assert {:ok, attendance} = Communities.register_to_activity(user, activity)
      assert attendance.user_id == user.id
    end
  end
end
