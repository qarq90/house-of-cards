class_name RowSeat
extends Seat
## A seat for matches with more than four players: a tall box at the top of the
## screen, with an icon that lights up on their turn, their name, and how many cards
## they have left. From left to right is clockwise.

const BOX := Vector2(178, 230) ## everything here grows along with the box
const ROW_END := 238.0 ## the ring starts below this
const LARGEST_HEIGHT := 340.0
const SIZE := 0.8 ## of the height there is
const WIDEST_GAP := 56.0
const NAME_SIZE := 25 ## the same for everyone: ten letters fit

var _cell := Rect2()
var _larger := 1.0
var _index := -1 # until it has a place
var _count := 0


## Call this once the seat is in the tree.
func place(index: int, count: int) -> void:
	_index = index
	_count = count
	var area := ScreenLayout.area
	_larger = minf(ROW_END - area.position.y, LARGEST_HEIGHT) / BOX.y * SIZE
	var size := BOX * _larger
	var gap := minf((area.size.x - size.x * count) / (count + 1), WIDEST_GAP * _larger)
	var row := size.x * count + gap * (count - 1)
	_cell = Rect2(
		area.get_center().x - row / 2 + (size.x + gap) * index, area.position.y, size.x, size.y)
	$Icon.position = _cell.position + Vector2(BOX.x / 2, 68) * _larger
	$Icon.scale = Vector2.ONE * 0.2 * _larger
	_place_line($Name, 130, 40)
	_place_line($Count, 172, 36)
	$Count.add_theme_font_size_override("font_size", roundi(25 * _larger))
	$Name.add_theme_font_size_override("font_size", roundi(NAME_SIZE * _larger))
	queue_redraw()


func _place_line(label: Label, top: float, height: float) -> void:
	label.position = _cell.position + Vector2(8, top) * _larger
	label.size = Vector2(BOX.x - 16, height) * _larger


func show_name(display_name: String) -> void:
	$Name.text = short_name(display_name)


func show_count(total: int, in_deck: int, _most: int) -> void:
	$Count.text = "%d card%s left" % [total, "" if total == 1 else "s"]
	deck.count = in_deck


func show_place(place_number: int) -> void:
	$Count.text = Match.ordinal(place_number) + " place"


func fit_screen() -> void:
	if _index >= 0:
		place(_index, _count)


func _draw() -> void:
	draw_rect(_cell, Palette.CARD.lerp(Palette.DIM, light * 0.7))
	$Icon.self_modulate = Palette.LIGHT.darkened(0.45).lerp(house_color, light)
	if light > 0:
		draw_rect(Rect2(_cell.position, Vector2(_cell.size.x, 8)), Color(house_color, light))
	if time_left < 0:
		return
	# The clock: a band along the bottom that gets shorter.
	var urgent := time_left <= HURRY
	draw_rect(Rect2(_cell.position.x, _cell.end.y - 8, _cell.size.x * time_left / Match.TURN_TIME, 8),
		Palette.BUST if urgent else Palette.LIGHT)
	draw_string(ThemeDB.fallback_font, _cell.position + Vector2(BOX.x - 48, 42) * _larger,
		str(ceili(time_left)), HORIZONTAL_ALIGNMENT_CENTER, 44 * _larger, roundi(28 * _larger),
		Palette.LIGHT)
