defmodule Exercise.Communities.NotifyWaitingListHandlerTest do
  use ExUnit.Case, async: false

  use ExEventBus.Testing, ex_event_bus: Exercise.EventBus
  use Oban.Testing, repo: Exercise.Repo

  alias Ecto.Adapters.SQL.Sandbox
  alias Exercise.Accounts.User
  alias Exercise.Communities
  alias Exercise.Communities.Activity
  alias Exercise.Communities.ActivityAttendance
  alias Exercise.Communities.WaitingListEntry
  alias Exercise.Repo

  setup do
    pid = Sandbox.start_owner!(Exercise.Repo, shared: true)
    on_exit(fn -> Sandbox.stop_owner(pid) end)

    on_exit(fn ->
      Repo.delete_all(WaitingListEntry)
      Repo.delete_all(ActivityAttendance)
      Repo.delete_all(Activity)
      Repo.delete_all(User)
    end)

    :ok
  end

  test "enqueues a NotifyWaitingListMemberWorker job per still-waiting entry when a seat is freed" do
    {user1, user2, activity, attendee_user} = seed_data()

    # Both are on the waiting list.
    {:ok, entry1} =
      %WaitingListEntry{}
      |> WaitingListEntry.changeset(%{user_id: user1.id, activity_id: activity.id})
      |> Repo.insert()

    {:ok, entry2} =
      %WaitingListEntry{}
      |> WaitingListEntry.changeset(%{user_id: user2.id, activity_id: activity.id})
      |> Repo.insert()

    # Unregister a member — fires AttendanceDeleted, which the handler reacts to.
    {:ok, _} = Communities.unregister_from_activity(attendee_user, activity)

    # Drain the event bus Oban queue so the handler runs and enqueues worker jobs.
    execute_events()

    assert_enqueued(
      worker: Exercise.Communities.NotifyWaitingListMemberWorker,
      args: %{entry_id: entry1.id}
    )

    assert_enqueued(
      worker: Exercise.Communities.NotifyWaitingListMemberWorker,
      args: %{entry_id: entry2.id}
    )
  end

  defp seed_data do
    user1 = Repo.insert!(%User{email: "wl1@example.com", name: "WL1"})
    user2 = Repo.insert!(%User{email: "wl2@example.com", name: "WL2"})
    creator = Repo.insert!(%User{email: "creator@example.com", name: "Creator"})
    attendee_user = Repo.insert!(%User{email: "attendee@example.com", name: "Attendee"})

    activity =
      Repo.insert!(%Activity{
        title: "Full Activity",
        slug: "full-activity-#{System.unique_integer([:positive])}",
        starts_at: DateTime.utc_now(),
        max_attendees: 1,
        creator_id: creator.id,
        published_at: DateTime.utc_now()
      })

    Repo.insert!(%ActivityAttendance{user_id: attendee_user.id, activity_id: activity.id})

    {user1, user2, activity, attendee_user}
  end
end
