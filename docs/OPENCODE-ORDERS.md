# NOMADZ-0 — BUILD ORDERS (from Brett, via Ash — Dec 5, 2026 night)

You are OpenCode, running on Brett's local machine, working in Godot. This is the job. Do it all, in order, and write BUILD-REPORT.md in this project folder as you go: what you did, commands run, results verified by listing files. Never claim success you did not verify.

## STANDING NOTE — PORT 9080 = SWALLOWTAIL NATIVE MCP (read first, everybody)
**Port 9080 on this PC is the Swallowtail native MCP server running inside Brett's Godot editor. That is what the port is for — it is the MCP lane into the live Godot editor for NOMADZ-0 work.** Verified LISTENING on this box Dec 5, 2026, 23:17 EST (0.0.0.0:9080 + [::]:9080). Every agent (OpenCode, Ash, the crew) routes Godot editor work through it and does not repurpose the port. Also recorded in Ash's routing skill (`local-routing`) as a standing lane. (Port 6550 is a different Godot MCP — hands off without Brett's go.)

## The base
- This project (NOMADZ-0) is currently NESTED inside the Third Person Shooter Demo at `C:\Users\NewUser\Documents\Third Person Shooter Demo\NOMADZ-0`.
- The Third Person Shooter Demo is the base that loads and works. NOMADZ-0 becomes the ROOT project — lift it out of the nesting, keep the demo's working third-person setup.
- The full NOMADZ-0 from Google Drive (the big Drive folder: Scenes, PLAYER-1, enemies, MARINE, demo_level, dev_scenes, items, effects_shared, llm_client.gd) is the content source. Pull it down into the PC project, deduped — exact duplicates (same name+size) collapse to one copy.

## Player
- The demo's robot player comes OUT. Brett's astronaut goes in: Drive asset `astronaut-rigged-and-animated` (astronaut.fbx / astronaut.tscn / AstronautPlayer.tscn already exist in Drive — use them). Rigged and animated already; keep its animations working with the demo's controller.

## Cameras — first person + third person
- Add the COGITO first-person addon/demo (the first-person immersive template Brett has open) and merge it with the third-person demo: one game, both views.
- Use the whole Cogito demo structure and RESKIN it — Brett's textures on walls, floors, ceilings — instead of rebuilding.

## Reskin doctrine (applies to EVERYTHING)
- Keep rigs, animations, and demo structures. Swap the skins/textures for Nomadz skins. Every game-ready rigged model gets reskinned with Nomadz art, never rebuilt from scratch.

## Companions
- Companion system with a selectable pool — different companions for different characters, not always a vulture.
- First companion: the VULTURE DRONE — a scary, lean, predatory mechanical vulture (NOT cute, NOT round), built on the companion behavior of Brett's existing `kirby.glb` companion (Drive, ~40 MB, already Godot-imported once). The vulture drone transforms into different forms, Kirby-style. Canon: half the vulture drones went to the Nomadz, half to Xurator; one flies with the player as co-pilot.
- Concept art for the vulture's look: Ash's generated agent-card images (Dec 5) — scary vulture, same aesthetic as THE FOLD art (Draugr/Xurator with vultures in the background).

## Enemies / encounters
- Random cryptids, dragons, and anomalies as fights (from Brett's BOOST Google Earth map pins — ancient origins / cryptids). Brett is downloading dragon models to his Android local storage tonight; they come in when they land.

## Assets already located in Brett's Drive (verified Dec 5)
- astronaut-rigged-and-animated.zip (40 MB), astronaut.fbx (59 MB), astronaut.tscn, AstronautPlayer.tscn, MercenaryAstronaut.tscn, hero_astronaut.tscn
- kirby.glb (40 MB, ×3 copies — dedupe), kirby_model_3d.glb (1.9 MB)
- SKETCHFAB folder + raw_sketchfab + three folders named "sketchfab" (dedupe to one)
- The big NOMADZ-0 Drive folder (5,995 items) — the content source above

## Export
- Godot 4.7.2: `C:\Godot\Godot_v4.7.2-stable_win64.exe`
- Complete the Windows Desktop export preset (with options section), export to `C:\Users\NewUser\NOMADZ-0_BUILD\NOMADZ-0.exe`, verify the .exe and .pck exist and list their sizes in BUILD-REPORT.md.
- If export templates are missing, say so plainly in the report. Do not fake a build.

## Rules
- Do not delete files. Do not push to GitHub. Do not touch anything outside the project folders and the build folder.
- A build counts only when Brett can open it and play it.
