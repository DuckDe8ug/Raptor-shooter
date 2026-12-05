class_name PauseScreen
extends CanvasLayer
## Pause overlay (Esc / P / gamepad Start). Aborting counts as a defeat (keeps 50% of credits).

signal resume_requested
signal abort_requested

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	var box := UiKit.menu_root(self, 0.6)
	box.add_child(UiKit.label("PAUSED", 40))
	var resume := UiKit.button("RESUME")
	resume.pressed.connect(func() -> void: resume_requested.emit())
	box.add_child(resume)
	var abort := UiKit.button("ABORT SORTIE (keep 50% credits)")
	abort.pressed.connect(func() -> void: abort_requested.emit())
	box.add_child(abort)
	resume.grab_focus.call_deferred()
