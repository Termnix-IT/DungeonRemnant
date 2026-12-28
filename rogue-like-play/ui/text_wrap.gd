class_name TextWrap
extends RefCounted

# Japanese has no spaces, so autowrap breaks wherever the width runs out and
# can strand one or two characters ("増加す／る"). For text that needs two
# lines, this picks a break near the middle after a particle or punctuation
# and inserts it explicitly. Longer text is left to the Label's autowrap.
# Text without Japanese (the English) breaks only at a space, which the
# break replaces, so no word is cut.
const BREAK_AFTER := "、。，．・がをにはでともへのや）」』" # not translated
const NO_LINE_START := "、。，．・ゃゅょっゎぁぃぅぇぉャュョッヮァィゥェォー）」』！？" # not translated
const SOURCE := &"text_wrap_source"


static func set_text(label: Label, text: String) -> void:
	# Bound callables are not reliably equal, so the meta marks the hookup.
	if not label.has_meta(SOURCE):
		label.resized.connect(_rebalance.bind(label))
	label.set_meta(SOURCE, text)
	_rebalance(label)


static func _rebalance(label: Label) -> void:
	var source: String = label.get_meta(SOURCE, label.text)
	var font := label.get_theme_font(&"font")
	var font_size := label.get_theme_font_size(&"font_size")
	# Measure against the text area the Label really wraps in, or autowrap
	# re-breaks the chosen line a character early.
	var style := label.get_theme_stylebox(&"normal")
	var width := label.size.x - style.get_margin(SIDE_LEFT) - style.get_margin(SIDE_RIGHT) - 2.0
	var text := balanced(source, font, font_size, width)
	if label.text != text:
		label.text = text


static func balanced(text: String, font: Font, font_size: int, width: float) -> String:
	if width <= 0.0 or text.contains("\n"):
		return text
	var total := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if total <= width:
		return text
	var spaced := not has_japanese(text)
	var best := -1
	var best_score := INF
	for index in range(1, text.length()):
		var head := font.get_string_size(text.substr(0, index), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if head > width:
			break
		if total - head > width or NO_LINE_START.contains(text[index]):
			continue
		if spaced and text[index - 1] != " ":
			continue
		# Prefer natural break points; otherwise the split nearest the middle.
		var score := absf(head - total / 2.0) + (0.0 if BREAK_AFTER.contains(text[index - 1]) else width * 0.3)
		if score < best_score:
			best_score = score
			best = index
	if best < 0:
		return text
	return (text.substr(0, best - 1) if spaced else text.substr(0, best)) + "\n" + text.substr(best)


# Whether the text holds Japanese (any letter from the CJK punctuation on).
# The lines a text of any length fills in a width, each as full as it can
# be: Japanese breaks where a phrase begins (after a mark, or where hiragana
# gives way to another letter), so no word is cut; other scripts at their
# spaces. Where the last line would be left with a word or two, all of them
# are drawn in a little, to share the text out.
static func filled(text: String, font: Font, font_size: int, width: float) -> PackedStringArray:
	var full := _filled(text, font, font_size, width)
	if full.size() < 2:
		return full
	var room := width
	while room > width * 0.7:
		var lines := _filled(text, font, font_size, room)
		if lines.size() > full.size():
			break
		if font.get_string_size(lines[-1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x >= width * 0.3:
			return lines
		room -= font_size
	return full


static func _filled(text: String, font: Font, font_size: int, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var spaced := not has_japanese(text)
	var from := 0
	while from < text.length():
		var end := from + 1
		var good := 0
		var least := 0
		while end <= text.length():
			if font.get_string_size(text.substr(from, end - from), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
				break
			if end == text.length() or (text[end] == " " if spaced else _phrase_begins(text, end)):
				good = end
			elif not spaced and not NO_LINE_START.contains(text[end]):
				least = end
			end += 1
		if good <= from:
			good = maxi(from + 1, least if least > 0 else end - 1)
		lines.append(text.substr(from, good - from))
		from = good + (1 if spaced else 0)
	return lines


static func _phrase_begins(text: String, at: int) -> bool:
	if NO_LINE_START.contains(text[at]):
		return false
	return "、。）」』！？".contains(text[at - 1]) or (_hiragana(text[at - 1]) and text[at - 1] != "っ" and not _hiragana(text[at])) # not translated


static func _hiragana(letter: String) -> bool:
	return letter.unicode_at(0) >= 0x3041 and letter.unicode_at(0) <= 0x309F


static func has_japanese(text: String) -> bool:
	for letter in text:
		if letter.unicode_at(0) >= 0x3000:
			return true
	return false
