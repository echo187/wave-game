extends Node
var t: TextureRect
func _ready():
	t = TextureRect.new()
	for m in ["BLEND_MODE_ADD", "BLEND_MODE_ADDITIVE", "BLEND_MODE_MIX", "BLEND_MODE_MUL", "BLEND_MODE_SUB", "BLEND_MODE_PREMULT_ALPHA"]:
		print(m, ": ", CanvasItem.get(m))
	quit()
