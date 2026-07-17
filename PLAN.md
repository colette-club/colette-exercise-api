# Activity waiting list — implementation plan

Tracks the work for `docs/tasks/waiting-list.md`. See that file plus `docs/DOMAIN.md`,
`docs/ENGINEERING_GUIDE.md`, `docs/GRAPHQL.md`, `docs/API.md` for the conventions this
follows.

## Design decisions

- **Lifecycle**: `WaitingListEntry.converted_at` (`utc_datetime_usec`, `nil` = still
  waiting) — mirrors `archived_at` / `deleted_at` exactly, no new enum-column pattern.
- **Leaving**: only via registering — `converted_at` gets stamped as a side effect of
  `register_to_activity/2`. No separate leave/cancel mutation.
- **Notification**: an event handler subscribes to the *existing* `Events.AttendanceDeleted`;
  for every still-waiting entry on that activity it enqueues one Oban job on the app's
  `:notifications` queue; the worker just `Logger.info/1`s a message with a link. No
  websocket/toast plumbing.
- **GraphQL surface**: `Activity.viewerWaitingListEntry` (dataloader-batched, like
  `viewerIsRegistered`) + `Activity.waitingListCount` (batched has-many + `on_load`, like
  the docs' "on-the-fly aggregate" example). No full waiting-list member list exposed.

## Backend plan (`colette-exercise-api`)

| # | Status | File | What |
|---|---|---|---|
| 1 | ✅ done | `lib/exercise/communities/activity_attendance.ex` | Fixed a pre-existing latent bug: added `@derive {Jason.Encoder, only: [...]}`. Publishing a domain event enqueues an Oban job whose `args` (including the raw struct as `aggregate`) get JSON-encoded into a `jsonb` column via Postgrex (defaults to Jason) — without the derive, that raises `Protocol.UndefinedError` the moment anything actually drains the job. Verified via `mix compile`, a manual `Jason.encode!` check, and `make check` (54 tests green). |
| 2 | ✅ done | `priv/repo/migrations/20260604120007_create_waiting_list_entries.exs` | `waiting_list_entries`: `binary_id` PK, `user_id`/`activity_id` FKs (`on_delete: :delete_all`, mirroring `activity_attendances`), `converted_at :utc_datetime_usec`, timestamps; **partial unique index** `(user_id, activity_id) WHERE converted_at IS NULL` (one active wait per member/activity, re-join allowed after conversion); plain index on `activity_id` for the notification fan-out query. Verified: migrates and rolls back cleanly against the dev DB (checked table/index shape via `psql \d`), `make check` green (54 tests). |
| 3 | ✅ done | `lib/exercise/communities/waiting_list_entry.ex` | New schema. `changeset/2`: `cast` + `validate_required` + `unique_constraint([:user_id, :activity_id])` + `assoc_constraint`s + a `check_full/1` built with `prepare_changes` (same shape as `ActivityAttendance.check_capacity/1`) that re-reads the activity fresh and rejects with `add_error(:base, "activity is not full")` if it isn't full at insert time. `convert_changeset/1` mirrors `delete_changeset/1`: `change(entry, converted_at: DateTime.utc_now())`. `@derive Jason.Encoder`. Verified via `mix compile`, a manual `Jason.encode!` check, a scratch sandboxed script exercising all 5 scenarios (reject-not-full, accept-full, reject-duplicate-active, convert stamps `converted_at`, accept-rejoin-after-convert), and `make check` (54 tests green, credo --strict 0 issues). |
| 4 | ✅ done | `lib/exercise/communities/activity.ex` | Add `has_many :waiting_list_entries, WaitingListEntry, where: [converted_at: nil]` (mirrors `:attendances`). Verified: `mix compile` clean, `make check` green (81 tests). |
| 5 | ✅ done | `lib/exercise/communities/waiting_list_entries/query.ex` | `base/0`, `with_id/2`, `with_activity_id/2`, `with_user_id/2`, `waiting/1` (`is_nil(converted_at)`), `for_update/1` — same composable style as the two existing Query modules. Verified: `mix compile` clean, `make check` green (81 tests). |
| 6 | ✅ done | `lib/exercise/errors/not_full_error.ex` | `Exercise.Errors.NotFullError` — verbatim the example already given in `docs/GRAPHQL.md`. Returned when `join_waiting_list` is attempted on a non-full activity. Verified: `mix compile` clean, `make check` green (81 tests). |
| 7 | ✅ done | `lib/exercise/communities/events.ex` | Add `WaitingListEntryCreated` to `defevents([...])`. Verified: `mix compile` clean, `make check` green (81 tests). |
| 8 | ✅ done | `lib/exercise/communities/waiting_list_entries.ex` | New sub-context: `join_waiting_list(user, activity)`, `convert_entry(user, activity)` (no-op `{:ok, nil}` if no active entry), `waiting_count(activity)`, `list_waiting(activity)` (used only by the event handler). Verified: `mix compile` clean, `make check` green (81 tests). |
| 9 | ✅ done | `lib/exercise/communities.ex` | Add `defdelegate join_waiting_list/2, waiting_count/1` to `WaitingListEntries`. Turn `register_to_activity/2` from a `defdelegate` into a real function wrapping `ActivityAttendances.register_to_activity/2` + `WaitingListEntries.convert_entry/2` in one `Repo.transaction/1` so registration + conversion commit atomically. Verified: `mix compile` clean, `make check` green (81 tests). |
| 10 | ✅ done | `lib/exercise/communities/notify_waiting_list_handler.ex` | `use ExEventBus.EventHandler, ex_event_bus: Exercise.EventBus, events: ["Elixir.Exercise.Communities.Events.AttendanceDeleted"]`. Note: by the time `handle_event/1` runs, `event.aggregate` is a **string-keyed map** (post Oban-JSON-roundtrip) — read `aggregate["activity_id"]`, not `.activity_id`. Enqueues one `NotifyWaitingListMemberWorker` job per still-waiting entry. Verified: `mix compile` clean, `make check` green (81 tests). |
| 11 | ✅ done | `lib/exercise/communities/notify_waiting_list_member_worker.ex` | `use Oban.Worker, queue: :notifications`. `perform/1` loads the entry (+ user + activity), `Logger.info/1`s a message with an activity link. Verified: `mix compile` clean, `make check` green (81 tests). |
| 12 | ✅ done | `lib/exercise/application.ex` | Add `Exercise.Communities.NotifyWaitingListHandler` to the supervision tree. Verified: `mix compile` clean, `make check` green (81 tests). |
| 13 | ✅ done | `lib/exercise_web/schema/types.ex` | `object :waiting_list_entry`, `input_object :join_waiting_list_input`, `object :join_waiting_list_payload`, plus `Activity.viewer_waiting_list_entry` (dataloader-batched) and `Activity.waiting_list_count` (simple aggregate). Verified: `mix compile` clean, `make check` green (81 tests). |
| 14 | ✅ done | `lib/exercise_web/schema.ex` | `mutation { join_waiting_list }`: `Authenticated` before, `ErrorHandler` after. Verified: `mix compile` clean, `make check` green (81 tests). |
| 15 | ✅ done | `lib/exercise_web/resolvers/activities.ex` | Add `join_waiting_list/3` and `viewer_waiting_list_entry/3`. The viewer field uses the same dataloader batch pattern as `viewer_is_registered`, with `on_load` extracting the first entry from the list (has_many returns a list, not a single struct). Verified: `mix compile` clean, `make check` green (81 tests). |
| 16 | ✅ done | `priv/schema.graphql` | Regenerate via `mix absinthe.schema.sdl --schema ExerciseWeb.Schema priv/schema.graphql`. Verified: new types (`WaitingListEntry`, `JoinWaitingListInput`, `JoinWaitingListPayload`) and fields (`joinWaitingList`, `viewerWaitingListEntry`, `waitingListCount`) present in output. |
| 17 | ✅ done | `priv/repo/seeds.exs` | Seed 5 waiting-list entries on the existing full "Sold-out Yoga" activity. Verified: `mix ecto.reset` clean, `make check` green (81 tests). |
| 18 | ✅ done | Tests | `waiting_list_entry_test.exs` (changeset: valid on full activity, reject not-full via Repo.insert, require fields, unique constraint, convert_changeset stamps converted_at), `waiting_list_entries/query_test.exs` (scope by user+activity, waiting filter), `waiting_list_entries_test.exs` (join_waiting_list: success/reject-not-full/reject-duplicate, convert_entry: stamps/nil-noop, waiting_count/list_waiting, register_to_activity regression: free seat then register converts entry), `notify_waiting_list_handler_test.exs` (shared sandbox, unregister fires event → execute_events → assert_enqueued worker jobs), `notify_waiting_list_member_worker_test.exs` (perform_job: logs for active entry, no-op for missing entry), `join_waiting_list_test.exs` + `.gql` (authenticated success, unauthenticated, reject not-full, reject non-visible, reject duplicate), `activity_test.exs` extended for `viewerWaitingListEntry` and `waitingListCount`. Verified: `make check` green (81 tests, 0 failures, credo --strict 0 issues). |

Verification: `make check` (`mix format --check-formatted && mix credo --strict && mix test`).

## Frontend plan (`colette-exercise-web`)

| # | Status | File | What |
|---|---|---|---|
| 1 | ✅ done | `app/graphql/JoinWaitingList.graphql` | `mutation JoinWaitingList($activityId: ID!) { joinWaitingList(input: { activityId: $activityId }) { waitingListEntry { id } } }`. |
| 2 | ✅ done | `app/graphql/Activity.graphql` | Added `viewerWaitingListEntry { id }` and `waitingListCount` to the selection set. |
| 3 | ✅ done | Run `bun run codegen` | Regenerated `app/generated/graphql.ts`. |
| 4 | ✅ done | `app/lib/registration.server.ts` | Extended `RegistrationActionResult`'s union with `{ ok: true; intent: "join-waiting-list" }` and added third branch calling `apiSdk(token).JoinWaitingList({ activityId })`. |
| 5 | ✅ done | `app/components/WaitingListToggle.tsx` | New component mirroring `RegistrationButton.tsx`: `useFetcher`, hidden `activityId`/`intent="join-waiting-list"` inputs, shared `Button`, pending/error states. |
| 6 | ✅ done | `app/routes/activity.tsx` | Composed `WaitingListToggle` next to `RegistrationButton`/`SeatMeter`. Toggle shown when full + not registered + signed in; waiting list badge shown when `viewerWaitingListEntry` is set. |
| 7 | ✅ done | Tests | `WaitingListToggle.test.tsx` (3 tests: renders button text, button not disabled, sends correct hidden inputs); `registration.server.test.ts` extended with 2 `JoinWaitingList` intent tests; `activity.test.tsx` extended with 2 tests (full activity shows toggle, waiting list shows badge). All new tests green. |

Verification: `bun run check` — `biome check .` + `react-router typegen` + `tsc` clean; `vitest run` has 6 pre-existing failures in route tests (`AbortSignal` issue with `createRoutesStub`, present before our changes) and 28 passing including all 7 new tests. `WaitingListToggle.test.tsx` specifically: 3/3 green.

## Execution order

1. Backend: Jason.Encoder fix → migration → schema/query/error/context/events → facade
   orchestration (transactional register+convert) → event handler + worker + supervision
   tree wiring → GraphQL types/schema/resolvers → regenerate `schema.graphql` → seeds →
   tests layer by layer → `make check` green. ✅
2. Frontend: `.graphql` files → `bun run codegen` → server helper → component → route
   wiring → tests → `bun run check` green. ✅
3. Sanity pass against `ENGINEERING_GUIDE.md` (alias placement, no single-value pipes,
   `@moduledoc` everywhere, binary_id) and `GRAPHQL.md` (middleware order, error model,
   no `Repo` in resolvers, no N+1) before calling it done. ✅
