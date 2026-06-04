defmodule ExerciseWeb.Resolvers.Agenda do
  @moduledoc "Resolver for a member's agenda (the activities they're registered for)."
  import Ecto.Query
  alias Exercise.Repo
  alias Exercise.Communities.Activity

  def my_activities(_parent, args, _resolution) do
    user_id = Map.get(args, :user_id)

    attendances = Repo.all( Exercise.Communities.ActivityAttendance )

    activities =
      attendances
      |> Enum.filter(fn a -> a.user_id == user_id end)
      |> Enum.map(fn a -> Repo.get(Activity, a.activity_id) end)
      |> Enum.sort_by(fn a -> if a.pinned, do: 0, else: 1 end)

    {:ok, activities}
  end

  def attendance_count(activity, _args, _resolution) do
    alias Exercise.Communities.ActivityAttendance

    count =
      Repo.aggregate(from(a in ActivityAttendance, where: a.activity_id == ^activity.id), :count)

    {:ok, count}
  end

  def creator(activity, _args, _resolution) do
    {:ok, Repo.get(Exercise.Accounts.User, activity.creator_id)}
  end
end
