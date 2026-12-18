# Vice Coast — production scope

Vice Coast is an original open-world action-adventure for iPhone, inspired by the breadth of modern open-world crime games. It is not a GTA VI port and will not use Rockstar source code, map data, characters, logos, audio, or extracted assets.

## Product target
- Supported iOS device targets: iPhone 11 and iPhone 13. Both are first-class targets; neither replaces the other.
- Device validation must cover both models separately, including launch, touch controls, thermal behaviour, memory use, frame pacing and battery impact. Until those physical-device checks are completed, compatibility and performance remain unverified.
- Secondary platform target: Android ARM64 devices (minimum API 23, target API 34), using the same Godot project and shared gameplay systems.
- Engine: Godot 4, GDScript, mobile-compatible renderer.
- Language: Russian-first interface, localization-ready.
- Art direction: maximum practical mobile fidelity: detailed original/licensed meshes and PBR textures, physically plausible material response, high-quality baked and dynamic lighting, refined shadows, reflections where supported, weather, animation, and spatial audio. Use the Mobile renderer with MSAA and scalable quality presets. Visual quality must be balanced against stable frame rate, heat, memory, and battery use; unsupported desktop-only effects must not be falsely advertised.
- App identity: original Vice Coast icon at assets/app_icon.svg; no generated image assets are required.

## Feature catalogue

### World and exploration
- Large connected coastal region, downtown, residential districts, industrial port, beach, marina, highways, countryside, wetlands, small islands, bridges, interiors, rooftops, hidden routes.
- District identity, landmarks, enterable selected buildings, streaming/chunk loading, minimap and world map.
- Day/night cycle, dynamic weather, wet surfaces, fog, wind, storms, water and shoreline effects.
- Ambient wildlife, vegetation, traffic density, crowds, environmental storytelling.

### Player
- Third-person camera, responsive movement, walk/run, jump, crouch, swimming, climbing where designed, contextual interaction.
- Character customization, outfits, animation states, injuries represented non-graphically, safe save/restore.
- Touch controls with adjustable layout and sensitivity; controller and keyboard support for development.

### Vehicles
- Cars, motorcycles, boats and aircraft as staged feature groups.
- Vehicle entry/exit, camera, acceleration, braking, steering, suspension feel, collisions, damage states, repair, paint and customization.
- Traffic rules, parked vehicles, garages, dealerships, fuel/charging only if it supports gameplay.
- Vehicle handling and effects tuned for touch controls.
- First original player-car asset: `scenes/vehicles/coastal_sport_coupe.tscn`, a layered Godot 3D scene with separate paint, glass, trim, LED, alloy and interior materials. It replaces only the main player coupe's blockout body/cabin; existing wheel animation, chassis response, collision, damage, lighting, repair and customization code remains in place. Traffic, buses and unrelated garage vehicles keep their existing visuals until their own assets are ready.

### People and simulation
- Pedestrian schedules, reactions, conversations, ambient routines.
- Traffic AI, emergency services, service vehicles, crowd density settings.
- Faction relationships, reputation and consequences.
- Fictional law-enforcement alert/search gameplay and consequences.

### Missions and activities
- Main story with original characters and dialogue.
- Side missions, stranger encounters, races, delivery and exploration activities, collectibles, challenges, random world events.
- Mission markers, objectives, checkpoints, rewards, replay and save state.

### Economy and customization
- Cash and purchases, shops, clothing, safehouses, garages, dealerships, vehicle upgrades, property progression.
- Inventory, phone/menu interface, map, contacts, settings and accessibility.
- Player needs: persistent hunger and hydration, gradual gameplay-time drain, food/drink restoration, low-needs warnings and a bounded stamina-recovery modifier. No health drain or forced failure is attached to these needs.

### Secrets and Easter eggs
- Multi-step environmental clues, hidden collectibles, unusual landmarks, callbacks to this game's own characters and places, rare ambient events.
- Discoveries tracked in a journal and saved per profile.
- No copied GTA secrets, names, exact placements, or copyrighted references.

### Audio and presentation
- Original ambient soundscape, traffic, weather, footsteps, vehicle audio, radio concept using original/licensed tracks only.
- Subtitles, audio sliders, camera options, graphics presets, photo mode only if performance allows.

### Technical and release
- Save system with versioned data, settings persistence, crash-safe startup.
- Quality presets, dynamic resolution, LOD, occlusion, object pooling, texture budgets, thermal/performance profiling.
- Automated project validation and iOS export pipeline.
- iOS signing is handled through the owner's Apple signing setup; secrets and private keys must never be committed to the repository.

## Delivery order
1. Stabilize the current project, correct broken configuration, and verify CI.
2. Build a playable vertical slice: character, camera, touch controls, drivable vehicle, one compact district, one mission, one saved collectible.
3. Replace blockout geometry with licensed/original production assets and establish mobile graphics presets.
4. Add traffic, pedestrians, shops, economy, weather, and more districts.
5. Expand missions, interiors, vehicles, secrets, audio, and polish.
6. Profile on target hardware and prepare signed iOS builds.

## AI-assisted design review
- The connected AI Game Maker planning service was used to review optional NPC dialogue, adaptive difficulty, seeded procedural content, quest variation, hints and player-style statistics.
- Accepted architecture: core gameplay remains local-first and playable offline; deterministic rules and authored dialogue are the fallback. No API key is shipped in the client.
- The generated NPC sample was not copied verbatim because its sample output mixed English with Russian setting text. The generated island map was reviewed as a procedural-design reference only and was not inserted into the existing city layout.
- Open-ended generated NPC chat is not part of the current production build. Any future generated text must be server-mediated, filtered, rate-limited and optional.

## Definition of done
A feature is not marked complete merely because it appears in this catalogue. It must be implemented, tested, integrated into the running scene, and checked on the target device where practical. The current repository is an early blockout, not a finished realistic game.


## Graphics modes — required product feature
The game must expose exactly two player-selectable graphics profiles. This is the one intentional quality-of-life addition beyond the familiar open-world feature set.

### Standard
- Balanced visual preset intended for smoother everyday play.
- Moderate shadow distance, texture filtering, effects density, reflection quality, and world detail distances.
- Preserve the same world, missions, physics, and gameplay systems as Realistic mode.

### Realistic — maximum fidelity
- Unrestricted maximum-quality preset: highest available texture detail and filtering, maximum practical shadow quality and distance, highest environment and object detail distances, best supported reflections/water, weather and surface effects, highest supported anti-aliasing and post-processing.
- Do not silently downgrade this profile based on device performance. Show a clear warning that frame rate, heat, battery use, and stability may be affected; let the player choose it anyway.
- Use scalable engine settings and feature checks so unsupported effects are not falsely claimed or enabled blindly.

### Profile behavior
- A visible graphics selector in Settings with a clear Standard / Realistic choice.
- Persist the selected profile between sessions.
- Switching profiles changes rendering quality only; it must not alter save data, missions, world content, controls, or gameplay simulation.
- Both profiles must be tested separately. The Realistic profile is explicitly a maximum-fidelity mode, not a promise of stable frame rate on every device.


## Detailed implementation specification
See [GAME_SYSTEMS.md](GAME_SYSTEMS.md) for the full feature catalogue and implementation requirements, including first-launch onboarding, subsequent-launch behavior, persistent local profiles, save slots, autosave, settings persistence, world simulation, missions, economy, secrets, accessibility, and test cases. The document explicitly distinguishes implemented blockout features from planned systems.


## Current implementation snapshot — 2026-12-15

The following systems now exist in the playable project blockout and pass the repository's Godot headless import/scene-start checks:

- Third-person player, mobile joystick and camera drag controls.
- Drivable vehicle prototype, autonomous road traffic, collision wear and basic engine/impact sounds.
- Pedestrian patrol routes and contextual interaction.
- Autonomous traffic progressively yields to crossing pedestrians and approaches red traffic lights with stopping distances adjusted for wet-road grip. It also increases following distance when road grip is reduced.
- Three-step introductory mission chain and collectible discovery markers.
- Local profile, three protected save slots, settings persistence, and cached active save state.
- Wanted heat/decay, a mobile wanted indicator, dynamic police pursuit cars, looping siren, and a non-violent stop/capture outcome.
- Procedural day/night lighting, clear/cloudy/rain weather states, mobile-budget rain particles, and rain/ocean/city/wind ambience.
- Three interactive storefronts with touch purchase panels, cash deductions, and inventory persistence.
- A functional vehicle garage at the east-side service district: four original car models, persistent ownership, saved purchase costs, vehicle spawning on load, and paid repairs based on remaining durability.
- Garage interaction and showroom/repair controls are integrated into the mobile HUD; owned vehicles are restored from the active save slot.
- Eight one-time side contracts across the island, with persistent completion, rewards, delivery checkpoints, and a live HUD objective showing destination distance and payout.
- Six linked opening story missions, extending the introductory chain from downtown and the marina to the lighthouse, palm trail, southwest shore, and south overlook.
- Mobile HUD displays cash, wanted level, weather and in-game time; separate audio volume sliders.

These are first-pass systems using procedural blockout geometry and synthesized sounds. Store inventory items are recorded but most do not yet have gameplay effects. Police navigation is direct pursuit rather than production road/pathfinding AI. Weather is a lightweight prototype, not a meteorological simulation.

## Still required before calling the game finished

- Production-quality original/licensed 3D assets, character/vehicle animations, detailed interiors and much larger streamed world.
- Full story, dialogue, side activities, functional inventory item use, vehicle repair/garage/dealership progression, more vehicles and boats.
- Better navigation/traffic/pedestrian behavior, police search logic, and extensive mission variety.
- Complete audio set, original music/radio, water and surface rendering, reflections and environmental effects.
- Device profiling, touch usability checks, thermal/memory optimization, separate iPhone 11 and iPhone 13 testing, and signed iOS export.
- Regression tests for gameplay behavior; current CI confirms project import and headless scene startup, not full interactive play or device performance.

- Vehicle fuel now drains during driving; empty tanks prevent forward acceleration. Fuel level is stored with each owned car and restored from the save.
- The garage offers paid full-tank refueling and repairs; service costs are calculated from the missing fuel or vehicle condition and saved with the vehicle.
- While driving, the mobile HUD displays live speed, fuel percentage and vehicle condition; new save slots initialize the owned-car and side-activity data collections.
- The island map has been expanded with Coastline Airport, a pine-tree preserve and a container harbor, with three additional linked story missions and three new discoveries.

## Android platform target — 2026-12-15

- Android export preset is stored in `export_presets.cfg` and targets ARM64 APK output.
- The application display name is `GTA VI` as requested; the existing custom icon remains unchanged.
- Android package ID is distinct and identifies the build as an unofficial fan project.
- Android uses the same Godot Compatibility renderer and shared GDScript systems; platform-specific work focuses on export, touch layouts, lifecycle, memory, thermal behaviour and device validation.
- Android hardware Back / Escape opens the in-game pause menu. The pause overlay remains responsive while the game is paused, supports resume, explicit save, and return to the main menu.
- Application pause continues to trigger world-state saving.
- Android export is configured but a signed APK and real-device validation are still pending.


## Player vehicle indicators — 2026-12-16

- Added manual left/right turn-indicator controls to the mobile driving HUD. The selected side remains active independently of steering input, and tapping the selected side again switches it off.
- Manual selection takes priority over steering-based indicator hints; neutral steering no longer clears a manually selected indicator. Exiting the vehicle clears the manual selection.
- Automated smoke assertions cover left/right selection, priority over steering, toggle-off behaviour, and rejection of invalid modes.
- The indicator controls are available only while driving a player vehicle; traffic vehicles retain their autonomous signal behaviour.


## Hazard warning lights — 2026-12-16

- Added a dedicated hazard-light toggle to the mobile driving HUD.
- Hazard mode flashes both indicator sides together and remains active while the vehicle is parked; switching it off restores normal indicator control.
- Selecting an individual left/right turn signal exits hazard mode. Traffic-controlled vehicles reject manual hazard toggles.
- Open-world smoke assertions cover hazard activation, both lamp states, deactivation, interaction with turn signals, and mobile HUD control presence/visibility.


## Player crouch controls — 2026-12-17

- Added a mobile crouch toggle and a keyboard crouch action bound to C.
- Crouching blends the character pose, lowers the camera and collision capsule, and reduces movement speed; activating crouch cancels sprint.
- Automated world smoke checks verify the keyboard binding and crouch/stand transitions. Physical-device touch usability and collision behaviour still require iPhone 11 and iPhone 13 testing.


## Sprint stamina recovery — 2026-12-18

- Sprinting drains stamina at the configured rate; recovery begins only after a 1.15-second cooldown once sprinting stops.
- Reaching exhaustion locks sprint until the player releases the sprint input, preventing an always-held mobile toggle or keyboard key from repeatedly restarting sprint as stamina refills.
- Walking and crouching remain available during recovery; sprint is also rejected while stationary or crouched.
- The on-screen player status distinguishes the recovery cooldown from full sprint exhaustion; automated world smoke checks cover both HUD states alongside drain rate, recovery delay, post-delay regeneration, exhaustion lockout and release-to-rearm behaviour.


## Visual sprint stamina meter — 2026-12-18

- Added a compact on-foot HUD progress bar that tracks the player's live stamina value independently of the text status.
- The bar changes from cool blue to amber and then red as stamina drops, making low reserve immediately visible on mobile screens.
- Automated world smoke checks verify the bar exists, mirrors the stamina value, and switches to its low-stamina warning state.


## NPC dialogue polish and vehicle reference research — 2026-12-18

- AI Humanizer was used to review Russian resident dialogue. Its first rewrite shifted between formal and informal address, so only suitable phrasing ideas were retained and edited to preserve the game's informal second-person voice and the exact meaning of the city job board.
- Resident greetings now use more natural, concise Russian for everyday conversation and clearer weather/time observations.
- GTALAB catalogue research checked confirmed GTA VI sports-car entries with different in-game speed ratings. Vice Coast uses this only as a high-level design reminder: vehicles within one class should have distinct handling and performance identities; no Rockstar names, models, ratings or assets are copied into the game.
- Automated smoke assertions were updated to verify the revised storm, rain, fog, night and daytime dialogue.
