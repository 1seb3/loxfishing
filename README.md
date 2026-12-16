# LoxFishing

A cozy social fishing game for Roblox. Design authority: `MASTER_GAME_SPECIFICATION.md` (kept in the project files).

## Places

One universe, three places, each with its own Rojo project:

| Place | Project file | Purpose |
|---|---|---|
| Menu (start place) | `menu.project.json` | Entrance: menu, profile, friends, server browser, routing |
| World | `world.project.json` | Full map: public servers and private campsites |
| Camp | `camp.project.json` | Owner-only personal camp (downscaled map) |

## Layout

- `src/shared` → ReplicatedStorage.Shared: types, catalog data, config, bootstrap
- `src/server/Common/Systems` → server systems used by every place
- `src/client/Common/Controllers` → client controllers used by every place
- `src/places/<place>/{server,client}` → place-specific entry points and systems

## Development

1. `rokit install`
2. `rojo serve world.project.json` (or menu/camp)
3. Connect with the Rojo plugin in Studio.

Checks: `stylua --check src` and `selene src` (also run in CI).
