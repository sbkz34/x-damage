extends RefCounted
## Équipes : 0 = bleus (équipe du joueur), 1 = rouges. Les mannequins n'ont pas d'équipe (-1) :
## ils sont ennemis de tout le monde.

const BLUE := Color(0.22, 0.56, 1.0)
const RED := Color(1.0, 0.22, 0.27)
const SELF_OUTLINE := Color(0.05, 0.04, 0.08)


static func team_of(node: Object) -> int:
	if node == null:
		return -1
	var t = node.get("team")
	return t if t is int else -1


static func are_enemies(a: Object, b: Object) -> bool:
	if a == b:
		return false
	var ta := team_of(a)
	var tb := team_of(b)
	return ta == -1 or tb == -1 or ta != tb


## Couleur d'une équipe vue par le joueur : ses alliés en bleu, ses ennemis en rouge.
static func color_for(team: int, viewer_team: int) -> Color:
	return BLUE if team == viewer_team else RED
