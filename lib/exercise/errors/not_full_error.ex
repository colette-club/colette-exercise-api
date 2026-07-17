defmodule Exercise.Errors.NotFullError do
  @moduledoc "Returned when joining the waiting list of an activity that isn't full."

  use Exercise.ExErrors

  defexerror([:activity_id, message: "activity is not full"],
    required_fields: [:activity_id]
  )
end
