# src/server: matches, teams, data

- Never trust a client value. Check type, range and rate on every remote.
- Combat and movement don't belong here: they go in `src/simulation`.
- Data store keys contain the player's UserId, never their name. Handle failed reads and writes, and never overwrite saved data after a failed load.
- Players can leave at any moment: clean up on `PlayerRemoving`.
