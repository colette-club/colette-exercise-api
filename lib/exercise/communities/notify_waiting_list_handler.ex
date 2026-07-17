defmodule Exercise.Communities.NotifyWaitingListHandler do
  @moduledoc """
  Subscribes to `AttendanceDeleted` — when a seat is freed, enqueues one
  `NotifyWaitingListMemberWorker` job per still-waiting entry on that activity.

  Important: by the time `handle_event/1` runs, `event.aggregate` has been
  JSON-encoded into an Oban `jsonb` column and back — it's a string-keyed map,
  not the original struct.
  """
  use ExEventBus.EventHandler,
    ex_event_bus: Exercise.EventBus,
    events: ["Elixir.Exercise.Communities.Events.AttendanceDeleted"]

  alias Exercise.Communities.NotifyWaitingListMemberWorker
  alias Exercise.Communities.WaitingListEntries

  @impl true
  def handle_event(%{aggregate: aggregate}) do
    activity_id = aggregate["activity_id"]

    entries = WaitingListEntries.list_waiting(%{id: activity_id})

    for entry <- entries do
      %{entry_id: entry.id}
      |> NotifyWaitingListMemberWorker.new()
      |> Oban.insert!()
    end

    :ok
  end
end
