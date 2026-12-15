class_name VoyageScene
extends Node
## One playable voyage as a node tree: runner, view and HUD. Freeing this node
## frees the whole voyage, which is how "New voyage" cleans up.

var runner: VoyageRunner
var view: VoyageView
var hud: VoyageHud


## Builds and wires the three parts. `source` may be null (no commands).
## `look` is the player's ship cosmetics, see CosmeticLook.ship_look. Without an
## `audio` director the voyage asks for no sounds.
func setup(voyage: Voyage, source: CommandSource = null, ai: AiVoyage = null,
		look: Dictionary = {}, audio: AudioDirector = null) -> void:
	runner = VoyageRunner.new()
	runner.name = "Runner"
	add_child(runner)
	runner.setup(voyage, source)
	runner.ai = ai
	view = VoyageView.new()
	view.name = "View"
	add_child(view)
	view.player_look = look
	view.setup(runner, VoyageArt.new())
	hud = VoyageHud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.setup(runner, view)
	if audio != null:
		audio.attach(runner, view.input)
