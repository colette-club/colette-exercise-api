defmodule Exercise.Communities do
  @moduledoc """
  The Communities context.

  It delegates to sub-contexts for clarity.
  """
  alias Exercise.Communities.Activities
  alias Exercise.Communities.ActivityAttendances
  alias Exercise.Communities.WaitingListEntries
  alias Exercise.Repo

  ## Activities

  defdelegate list_visible(), to: Activities
  defdelegate get_visible(id), to: Activities
  defdelegate get_visible_by_slug(slug), to: Activities

  ## ActivityAttendances

  defdelegate attendance_count(activity), to: ActivityAttendances
  defdelegate unregister_from_activity(user, activity), to: ActivityAttendances

  ## WaitingListEntries

  defdelegate join_waiting_list(user, activity), to: WaitingListEntries
  defdelegate waiting_count(activity), to: WaitingListEntries

  @doc """
  Registers a member to an activity and, if they had an active waiting list entry,
  converts it atomically in one transaction.
  """
  def register_to_activity(user, activity) do
    Repo.transaction(fn ->
      case ActivityAttendances.register_to_activity(user, activity) do
        {:ok, attendance} ->
          {:ok, _converted} = WaitingListEntries.convert_entry(user, activity)
          attendance

        {:error, changeset} ->
          Repo.rollback(changeset)
      end
    end)
  end
end
