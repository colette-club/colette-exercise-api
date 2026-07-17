defmodule Exercise.Communities.NotifyWaitingListMemberWorker do
  @moduledoc "Notifies a waiting list member that a seat has freed up."
  use Oban.Worker, queue: :notifications

  require Logger

  alias Exercise.Communities.WaitingListEntry
  alias Exercise.Repo

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"entry_id" => entry_id}}) do
    entry =
      Repo.get(WaitingListEntry, entry_id)
      |> Repo.preload([:user, :activity])

    if entry do
      Logger.info(
        "Waiting list notification: #{entry.user.name} is next for #{entry.activity.title} " <>
          "(activity_id: #{entry.activity.id})"
      )
    end

    :ok
  end
end
