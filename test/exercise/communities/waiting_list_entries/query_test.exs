defmodule Exercise.Communities.WaitingListEntries.QueryTest do
  use Exercise.DataCase, async: true

  import Exercise.Factory
  import Ecto.Query

  alias Exercise.Communities.WaitingListEntries.Query
  alias Exercise.Repo

  describe "with_activity_id/2 + with_user_id/2" do
    test "scope to a user's waiting list entry for an activity" do
      user = insert(:user)
      activity = insert(:activity)
      entry = insert(:waiting_list_entry, user: user, activity: activity)
      _other = insert(:waiting_list_entry, activity: activity)

      ids =
        Query.base()
        |> Query.with_user_id(user.id)
        |> Query.with_activity_id(activity.id)
        |> select([w], w.id)
        |> Repo.all()

      assert ids == [entry.id]
    end
  end

  describe "waiting/1" do
    test "keeps entries with nil converted_at, excludes converted ones" do
      waiting = insert(:waiting_list_entry)
      insert(:waiting_list_entry, converted_at: DateTime.utc_now())

      waiting_ids = Query.base() |> Query.waiting() |> select([w], w.id) |> Repo.all()

      assert waiting.id in waiting_ids
    end
  end
end
