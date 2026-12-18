-- Your keybinds. dms setup never overwrites this file.
-- Loaded after binds.lua: binding a stock key here replaces it, hl.unbind("SUPER + X") frees it.
-- Saving in the DMS keybind editor rewrites this file and keeps only hl.bind/hl.unbind lines.

hl.unbind("SUPER + SHIFT + B")
hl.bind("SUPER + SHIFT + B", hl.dsp.exec_cmd("dms ipc call bar toggle index 0"), { description = "Bar: Toggle (Primary)" })
hl.unbind("SUPER + Left")
hl.bind("SUPER + Left", hl.dsp.focus({ workspace = "r-1" }), { description = "focus workspace r-1" })
hl.unbind("SUPER + S")
hl.bind("SUPER + S", hl.dsp.workspace.toggle_special("magic"), { description = "Toggle Special Workspace" })
hl.unbind("SUPER + SHIFT + S")
hl.bind("SUPER + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }), { description = "Move to Workspace special:magic" })
hl.unbind("SUPER + Right")
hl.bind("SUPER + Right", hl.dsp.focus({ workspace = "r+1" }), { description = "focus workspace r+1" })
hl.unbind("SUPER + B")
hl.bind("SUPER + B", hl.dsp.exec_cmd("firefox"))
hl.unbind("SUPER + F")
hl.bind("SUPER + F", hl.dsp.exec_cmd("nautilus"))
hl.unbind("SUPER + I")
hl.unbind("SUPER + U")
