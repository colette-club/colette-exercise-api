defmodule Exercise.Communities.WaitingListEntries do
  @moduledoc """
  The WaitingListEntries context: waiting list writes (join, convert) and
  counts. The web layer goes through `Exercise.Communities` — never `Repo` or a
  query module directly.
  """
  alias Exercise.Communities.Events
  alias Exercise.Communities.WaitingListEntries.Query
  alias Exercise.Communities.WaitingListEntry
  alias Exercise.Repo

  @doc "Adds a member to the waiting list for a full activity."
  def join_waiting_list(user, activity) do
    %WaitingListEntry{}
    |> WaitingListEntry.changeset(%{user_id: user.id, activity_id: activity.id})
    |> Repo.insert(success_event: Events.WaitingListEntryCreated, event_opts: [])
  end

  @doc """
  Converts a member's waiting list entry when they register (stamps `converted_at`).

  Returns `{:ok, entry}` or `{:ok, nil}` when there is no active entry to convert.
  """
  def convert_entry(%{id: user_id}, %{id: activity_id}) do
    case Query.base()
         |> Query.with_user_id(user_id)
         |> Query.with_activity_id(activity_id)
         |> Query.waiting()
         |> Repo.one() do
      nil ->
        {:ok, nil}

      entry ->
        entry
        |> WaitingListEntry.convert_changeset()
        |> Repo.update()
    end
  end

  @doc "Counts still-waiting entries for an activity."
  def waiting_count(%{id: activity_id}) do
    Query.base()
    |> Query.with_activity_id(activity_id)
    |> Query.waiting()
    |> Repo.aggregate(:count)
  end

  @doc "Lists still-waiting entries for an activity (used by the event handler)."
  def list_waiting(%{id: activity_id}) do
    Query.base()
    |> Query.with_activity_id(activity_id)
    |> Query.waiting()
    |> Repo.all()
  end
end
