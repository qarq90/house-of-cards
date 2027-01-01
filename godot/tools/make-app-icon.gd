extends SceneTree
## Creates the icons of the Android and iPhone apps: a card with the four house corners and
## the Gryffindor crest. godot --headless --script res://tools/make-app-icon.gd

const FOLDER := "res://assets/icons/app/"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	# Android cuts a circle or square out of the middle 288 of 432 pixels.
	var background := _background(432, 150 + 72)
	var crest := _crest(170)
	var foreground := Image.create_empty(432, 432, false, Image.FORMAT_RGBA8)
	foreground.blit_rect(crest, Rect2i(0, 0, 170, 170), Vector2i(131, 131))
	background.save_png(FOLDER + "background.png")
	foreground.save_png(FOLDER + "foreground.png")
	var icon := _background(192, 74)
	crest = _crest(104)
	icon.blend_rect(crest, Rect2i(0, 0, 104, 104), Vector2i(44, 44))
	icon.save_png(FOLDER + "icon.png")
	# iPhones round the corners themselves, and refuse a transparent icon.
	var large := _background(1024, 395)
	crest = _crest(555)
	large.blend_rect(crest, Rect2i(0, 0, 555, 555), Vector2i(235, 235))
	large.convert(Image.FORMAT_RGB8)
	large.save_png(FOLDER + "ios.png")
	quit()


func _crest(size: int) -> Image:
	var image := Image.load_from_file("res://assets/icons/gryffindor.png")
	image.convert(Image.FORMAT_RGBA8)
	image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return image


## Colours the pixels within this distance of each corner, along the edges.
func _background(size: int, length: int) -> Image:
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var right := x >= size / 2
			var bottom := y >= size / 2
			var from_corner := (size - 1 - x if right else x) + (size - 1 - y if bottom else y)
			var house := HouseCorners.HOUSES[int(right) + 2 * int(bottom)]
			image.set_pixel(x, y,
				Palette.HOUSES[house] if from_corner < length else Palette.CARD)
	return image
