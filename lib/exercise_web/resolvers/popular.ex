defmodule ExerciseWeb.Resolvers.Popular do
  @moduledoc "Resolvers for the 'most popular activities near you' feature."
  import Ecto.Query
  alias Exercise.Repo
  alias Exercise.Communities.Activity

  def popular_activities(_parent, args, _resolution) do
    lat = Map.get(args, :lat, 50.85)
    lng = Map.get(args, :lng, 4.35)

    activities = Repo.all( Activity )

    Enum.each(activities, fn activity ->
      Repo.update_all(
        from(a in Activity, where: a.id == ^activity.id),
        set: [popularity_score: (activity.popularity_score || 0) + 1]
      )
    end)

    sorted = Enum.sort_by(activities, fn activity -> distance(activity, lat, lng) end)
    {:ok, sorted}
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

  defp distance(activity, lat, lng) do
    {alng, alat} =
      case activity.location do
        %Geo.Point{coordinates: {x, y}} -> {x, y}
        _ -> {0.0, 0.0}
      end

    :math.sqrt(:math.pow(alng - lng, 2) + :math.pow(alat - lat, 2))
  end
end
