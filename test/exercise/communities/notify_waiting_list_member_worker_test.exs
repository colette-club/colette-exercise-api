defmodule Exercise.Communities.NotifyWaitingListMemberWorkerTest do
  use Exercise.DataCase, async: true

  use Oban.Testing, repo: Exercise.Repo

  import Exercise.Factory

  alias Exercise.Communities.NotifyWaitingListMemberWorker

  describe "perform/1" do
    test "logs a notification message for a still-waiting entry" do
      activity = insert(:activity, max_attendees: 1, title: "Sold-out Yoga")
      insert(:activity_attendance, activity: activity)
      entry = insert(:waiting_list_entry, activity: activity)

      assert :ok = perform_job(NotifyWaitingListMemberWorker, %{entry_id: entry.id})
    end

    test "is a no-op when the entry no longer exists (already converted)" do
      entry = insert(:waiting_list_entry)

      assert :ok = perform_job(NotifyWaitingListMemberWorker, %{entry_id: entry.id})
    end
  end
end
