class_name MineRisk
extends RefCounted
## Zagrożenie podkopem na karcie Kasztelanii (#711): gotowe budynki, które da się podkopać albo
## zaminować (Battle.minable; najwięcej umie Minier, #1090), a żaden
## oddział z Kontrminami nie usłyszy kopania pod nimi. Zasięg liczy ta sama funkcja co bitwa (Battle.mine_distance).


## Id takich budynków w kolejności siatki. `orders`: rozkazy, z którymi załoga poszłaby teraz do bitwy
## (DefensePlan.battle_orders; null to oddział bez zadania).
static func unguarded(grid: BuildGrid, orders: Array[DefensePlan.Order]) -> Array[int]:
	var posts: Array[Vector2i] = []
	for o in orders:
		if o != null and o.task == DefensePlan.Task.COUNTERMINE:
			posts.append(o.post)
	var out: Array[int] = []
	for id: int in grid.buildings:
		if grid.levels[id] >= 1 and Battle.minable(UnitTypes.Unit.POWDER_MINER, grid.kinds[id]) \
				and not _heard(grid.buildings[id], posts):
			out.append(id)
	return out


static func _heard(rect: Rect2i, posts: Array[Vector2i]) -> bool:
	for post in posts:
		if Battle.mine_distance(post, rect) <= BattleConfig.COUNTERMINE_RADIUS:
			return true
	return false
