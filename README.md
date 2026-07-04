# Wheel Spin System v2 (Roblox / Luau)

Server-authoritative wheel spin with weighted RNG, DataStore persistence, and Developer Product paid spins. **The client script builds its own styled UI** — no manual GUI setup.

## Install (2 scripts, nothing else)

1. `WheelSpinServer.lua` → ServerScriptService, as a **Script**.
2. `WheelSpinClient.lua` → StarterPlayer > StarterPlayerScripts, as a **LocalScript**.
3. Delete any hand-made WheelGui in StarterGui (the script replaces it).
4. Press Play.

## What v2 fixes

- UI is fully generated and styled by the client (wheel, coloured segments, pointer, hub, buttons, cooldown timer). No positioning by hand.
- DataStore failure no longer kills the server script — it warns and runs without saving.
- Buy button with no product ID no longer errors; it's disabled with a hint instead. Set `PAID_SPIN_PRODUCT_ID` in the server script to enable.
- Client never soft-locks: 12s watchdog resets it if the server doesn't reply, and cancelled purchase prompts unlock the buttons.
- Free spin cooldown is 10 seconds in Studio (for testing) and 24 hours in a live game — automatic via `RunService:IsStudio()`.
- Join race handled: state requests wait for player data to finish loading.

## Security

- All rolls happen server-side; the client only animates to the server's result.
- Paid spins grant only through `ProcessReceipt`.
- Per-player request rate limiting.
- `UpdateAsync` writes; failed loads never overwrite saved data.
