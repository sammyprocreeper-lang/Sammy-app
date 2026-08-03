# Handoff — Homework Survival Nightmare

Context dump for picking this project back up (likely in a **local** Claude Code
session with Studio access). Written 2026-08-03.

---

## The game

Solo horror. You must finish a homework objective before **6AM in-game**. Set in a
nightmare/dream space. FNAF-style survival: check closets, watch doors, use lights
to hold off threats that spawn in the dark. Reaching 6AM without finishing = death
(implying real-life sleep death). **Finishing the homework is the only way out.**

## Dev plan (agreed, in order)

1. **Gray-box the mechanics** — untextured room: door check, closet check, light
   switch, threat spawn, 6AM timer, death condition. ← **we are here**
2. **Playtest until the tension loop feels right.** Do not skip this one.
3. Build the fully textured map.
4. Polish: lighting, sound, animation — last.

---

## Current state

**One mechanic is written. None of it has ever been run.** Treat every number
below as a first guess, not a tuned value.

| File | What it is |
|---|---|
| `NoobAI.lua` | The whole noob/door mechanic, single script |
| `NoobAI.rbxmx` | Same script as a drag-in Studio model, `RunContext` preset to `Client` |

Branch: `claude/homework-survival-nightmare-8hndej` → **PR #1**.

### Install into Studio
Right-click the `noob` model → **Insert from File** → `NoobAI.rbxmx` → Play.
The script self-locates the `noob` model, so placement is forgiving.

---

## The noob mechanic (as specced by the owner)

**Invisible phase**
- 30s countdown. **Looking at the noob restarts it to 30.**
- Ignore it for a full 30s → it becomes **visible**.
- Countdown **pauses** while the door is shut.

**Visible phase**
- **Looking at it drains health** (20 hp/sec).
- **15s visible with the door open → death**, plays `rbxassetid://139162107746216`.

**The door** (`E` to toggle)
- Swings **47° right** around the part named `HINGE`.
- Held shut **10s** while noob is visible → **noob disappears**, round resets.
- Held shut past **12s** → **the door starts hurting you** (8 hp/sec).

**The intended tension:** the removal window (10s) sits just under the door-damage
threshold (12s), so camping behind the door is punished. Door removal only triggers
when the noob is actually visible — so hiding early just hurts you for nothing.
*This is the loop to validate in step 2. If it isn't tense, tune these four numbers
before building anything else.*

All tunables live in the `CONFIG` block at the top of the script.

---

## Traps already hit (don't re-lose this time)

1. **A `LocalScript` inside a Workspace model never runs.** This silently killed the
   first version. LocalScripts only execute in PlayerGui / PlayerScripts / Backpack /
   Character. A script living inside `noob` must be a regular `Script` with
   **`RunContext = Client`**. The `.rbxmx` has this baked in.
2. **Don't capture the noob's current transparency as its "visible" value.** The model
   sits invisible in Studio, so caching it at startup makes it invisible forever.
   The script hardcodes visible = `0`.
3. **`CLOSE_ANGLE = -47`** — flip to `47` if the door swings the wrong way. Untested.
4. **The `HINGE` part must stand upright.** The door rotates around the hinge's own
   up-axis; a hinge lying sideways makes the door flop instead of swing.

## Known limitations

- **Runs entirely client-side.** Correct for getting playable *now* (the client owns
  the camera and its own character's health). Damage/death must move server-side
  before multiplayer or any anti-exploit concern. That's a step-4 problem.
- **Debug HUD is ON** (`DEBUG = true`, top-left overlay: stare timer, death timer,
  door state). Turn it off before any real playtest — it leaks state and kills tension.
- **Looking is a dot-product cone check** (`STARE_DOT = 0.94`), not a raycast. No
  line-of-sight test, so walls don't block "looking." Lower the value for a looser
  cone. If wall-seeing becomes a problem, add a raycast.

---

## Not built yet

The noob is one threat. **None of the core loop exists:**

- The **homework objective** itself — the win condition. Nothing is built. Needs a
  concrete definition first (e.g. "N interactable stations completed"), decided
  *before* more spawn logic, because it's expensive to retrofit.
- **6AM timer** and the reach-6AM death.
- **Closet checks**, **light switches / dark-area spawn logic**.
- Any **map** (still gray-box stage).

## Camera decision (agreed, not yet implemented)

**Full-body first-person**, DOORS-style — not a viewmodel rig. Camera `CameraType`
= `Scriptable`, CFrame synced to the character head each frame. Character mesh stays
visible so the player sees their own body and animations, including looking down.
Animations authored on the real R15/R6 rig in the Animation Editor.

Three things to build in from the first line of camera code — all painful to retrofit:

1. **Hide the head locally.** Syncing the camera to the head puts the near-plane
   inside the skull. Set `LocalTransparencyModifier = 1` on the Head **on the local
   client only** — body stays visible. (This is what DOORS does.)
2. **Damp the head bob.** The biggest risk in the whole rig. A camera rigidly
   following an animated head transfers idle-sway and walk-bob into the player's
   view and makes a meaningful share of players motion-sick — brutal in horror.
   Lerp toward the head, or drive the camera from a stable neck/root point plus look
   direction rather than the raw animated bone.
3. **Use `BindToRenderStep` at `Enum.RenderPriority.Camera.Value`**, not a bare
   `RenderStepped` connection, or you get a one-frame jitter between body and camera.

Also decide: **torso follows camera yaw**, so looking around turns the body (matters
for shadow direction and for door/closet checks reading correctly).

---

## Recommended setup for the next session

The owner wants changes to land in Studio without manual copy-paste. That needs a
**local** Claude Code session (this one ran in a remote container with no machine
access) plus **Rojo**:

```bash
# 1. Claude Code, locally
npm install -g @anthropic-ai/claude-code    # or use the Windows/Mac desktop app
claude                                       # run inside the project folder

# 2. Rojo — syncs .lua files on disk into an open Studio place, live
#    Install the Rojo CLI + the Rojo Studio plugin, then:
rojo serve                                   # then hit Connect in the Studio plugin
```

With both running, editing `NoobAI.lua` updates the script inside Studio
automatically. Note: a Rojo-managed script that needs `RunContext = Client` requires
a sibling `.meta.json` declaring it — the `.rbxmx` handles this today, but a Rojo
migration must carry it over or the script goes dead again (trap #1).

**Still impossible either way:** clicking inside Studio — pressing Play, dragging
models, editing the properties panel. Studio's GUI can't be driven externally. The
human does those; the assistant does the scripts.

---

## Immediate next step

Run `NoobAI.rbxmx` in Studio and report what breaks. Nothing here is validated, and
first-run bugs are the cheapest to fix. Once the loop runs — even badly — tune the
four timing numbers before writing any new systems.
