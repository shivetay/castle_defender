class_name PathAreas
extends RefCounted
## Spójne obszary siatki dróg: czy z kratki do kratki jest droga, bez jej szukania. Droga idzie bokami kratek
## (DIAGONAL_MODE_NEVER). Kratek w bitwie tylko przybywa (padają budynki), więc obszary się łączą, a nigdy nie dzielą.

var _size := 0
## Kratka → etykieta (0: nieprzechodnia) i etykieta → numer obszaru.
var _label := PackedInt32Array()
var _area := PackedInt32Array([0])


## Obszary siatki `grid` o boku `size` kratek.
func _init(grid: AStarGrid2D, size: int) -> void:
	_size = size
	_label.resize(size * size)
	for y in size:
		for x in size:
			if not grid.is_point_solid(Vector2i(x, y)):
				_open(x, y)
	_flatten()


## Kratki prostokąta `r` stały się przechodnie.
func open(r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			_open(x, y)
	_flatten()


## Numer obszaru kratki `c`; 0 dla nieprzechodniej i poza mapą.
func area(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= _size or c.y >= _size:
		return 0
	return _area[_label[c.y * _size + c.x]]


## Czy siatka ma drogę między różnymi kratkami `from` i `to`; z nieprzechodniej i do nieprzechodniej nie ma żadnej.
func connected(from: Vector2i, to: Vector2i) -> bool:
	var a := area(from)
	return a != 0 and a == area(to)


func _open(x: int, y: int) -> void:
	var i := y * _size + x
	if _label[i] != 0:
		return
	var label := 0
	for n in 4:
		var nx := x + (1 if n == 0 else (-1 if n == 1 else 0))
		var ny := y + (1 if n == 2 else (-1 if n == 3 else 0))
		if nx < 0 or ny < 0 or nx >= _size or ny >= _size:
			continue
		var other := _root(_label[ny * _size + nx])
		if other == 0 or other == label:
			continue
		if label == 0:
			label = other
		else:
			_area[maxi(label, other)] = mini(label, other)
			label = mini(label, other)
	if label == 0:
		label = _area.size()
		_area.append(label)
	_label[i] = label


func _root(label: int) -> int:
	while _area[label] != label:
		label = _area[label]
	return label


## Każda etykieta wskazuje od razu numer obszaru: obszar ma najniższą etykietę, więc wystarczy jedno przejście w górę.
func _flatten() -> void:
	for i in _area.size():
		_area[i] = _area[_area[i]]
