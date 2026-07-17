defmodule Exercise.Communities.WaitingListEntries.Query do
  @moduledoc """
  Composable Ecto queries for waiting list entries. Scopes take a queryable as their
  first argument and return a queryable, so they pipe together.
  """
  import Ecto.Query

  alias Exercise.Communities.WaitingListEntry

  @doc "The base queryable for waiting list entries."
  def base, do: WaitingListEntry

  @doc "Scope: entries for a given activity."
  def with_activity_id(queryable, activity_id) do
    where(queryable, [w], w.activity_id == ^activity_id)
  end

  @doc "Scope: entries for a given user."
  def with_user_id(queryable, user_id) do
    where(queryable, [w], w.user_id == ^user_id)
  end

  @doc "Scope: only still-waiting entries (converted_at is nil)."
  def waiting(queryable) do
    where(queryable, [w], is_nil(w.converted_at))
  end

  @doc "Locks the matched rows `FOR UPDATE` — serialises concurrent checks."
  def for_update(queryable) do
    lock(queryable, "FOR UPDATE")
  end
end
