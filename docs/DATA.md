# Save data

All player persistence goes through `DataService` (`src/server/Common/Systems/DataService.luau`).

## How it works

- **ProfileStore** (vendored, Apache-2.0) stores one profile per player under `Player_<UserId>` in the `PlayerData` store. It session-locks the profile, so only one server can hold it. Teleports between Menu, World and Camp hand the lock over safely.
- When a profile loads, `Migrations.migrate` upgrades old data, then `TableUtil.reconcile` adds any new default fields from `Template`.
- If the load fails, the player is kicked. They never play on a blank profile, because that could overwrite their real save.
- If the data was saved by a newer schema (during a rolling update), the player is kicked and asked to rejoin.
- Autosave, save on leave, and save on server shutdown are handled by ProfileStore.

## Rules for gameplay code

- Read with `DataService.get(player)`. Treat the result as read-only.
- Write only with `DataService.mutate(player, section, fn)`. Changed sections are sent to the owning client once per frame.
- On the client, read through `DataController.get/observe`. The client never writes.

## Adding or changing data

| Change | What to do |
|---|---|
| New field | Add it to `Data/Template.luau` and `Shared/Types.luau`. Existing players get the default automatically. If the client needs it, add it to `Template.replicated`. |
| Rename, move or reshape | Bump `CURRENT_VERSION` in `Migrations.luau`, add `steps[oldVersion]`, and add a test in `tests/run.luau`. |
| Remove | Use a migration. Never just delete a field. |

## Not stored here (planned)

Friendships and request inboxes, and private campsite records (owner, name, permissions, allowlist, access code), go in their own stores. Other servers can then write to them without fighting the player's session lock.

## Tests

`luau tests/run.luau` runs the pure-logic tests for migrations and reconcile. CI runs them on every push.
