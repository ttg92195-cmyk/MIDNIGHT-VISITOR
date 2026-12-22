extends Node
## Sets up the Myanmar UI font once at startup.
## Noto Sans Myanmar covers all Myanmar glyphs plus basic Latin; Noto Sans is
## chained as a fallback for any rare glyph it may miss.

func _ready() -> void:
	var mm: FontFile = load("res://assets/fonts/NotoSansMyanmar-Regular.ttf")
	var latin: FontFile = load("res://assets/fonts/NotoSans-Regular.ttf")
	if mm != null and latin != null and mm.fallbacks.is_empty():
		mm.fallbacks = [latin]
