extends Node
## Profil du joueur (autoload « Profile »), sauvegardé dans user://profile.cfg :
## - niveau de compte : de l'XP à chaque partie (participation, victoire, éliminations, dégâts, soins,
##   temps sur l'objectif) et pour chaque défi réussi ;
## - niveau de maîtrise de chaque héros (1 à 10), qui débloque des tenues ;
## - trois défis du jour, tirés au sort chaque jour (les mêmes toute la journée), renouvelés à minuit ;
## - la tenue choisie pour chaque héros.
## Seules les parties 4v4 comptent (pas l'entraînement). Voir MatchTracker pour le suivi en partie.

signal changed

const PATH := "user://profile.cfg"
const MAX_HERO_LEVEL := 10
const CHALLENGE_XP := 400

## Tenues et niveau de maîtrise requis. Recoloration du héros : saturation, luminosité et contraste
## des couleurs d'origine, puis teinte ; liseré de lumière plus marqué pour les tenues métalliques.
const SKINS := {
	"classique": {name = "Classique", level = 1, sat = 1.0, bright = 1.0, contrast = 1.0, tint = Color(1, 1, 1), rim = 0.0},
	"crepuscule": {name = "Crépuscule", level = 2, sat = 0.35, bright = 0.95, contrast = 1.1, tint = Color(0.74, 0.68, 1.0), rim = 0.25},
	"bronze": {name = "Bronze", level = 5, sat = 0.0, bright = 1.15, contrast = 1.25, tint = Color(0.98, 0.64, 0.4), rim = 0.4},
	"or": {name = "Or", level = 10, sat = 0.0, bright = 1.4, contrast = 1.3, tint = Color(1.0, 0.82, 0.3), rim = 0.65},
}
const SKIN_ORDER := ["classique", "crepuscule", "bronze", "or"]

## Défis possibles : [identifiant, texte, objectif, événement, filtre]. Filtre : "" (tous les héros),
## un rôle (TANK / DPS / SUPPORT) ou l'identifiant d'un héros.
const CHALLENGES := [
	["kills15", "Élimine 15 ennemis", 15, "kills", ""],
	["headshots8", "Fais 8 tirs à la tête", 8, "headshots", ""],
	["damage6000", "Inflige 6 000 dégâts", 6000, "damage", ""],
	["heal3000", "Soigne 3 000 PV à tes alliés", 3000, "healing", ""],
	["objective120", "Passe 2 minutes sur l'objectif", 120, "objective", ""],
	["packs6", "Ramasse 6 packs de santé", 6, "packs", ""],
	["ults4", "Utilise ton ultime 4 fois", 4, "ults", ""],
	["wins2", "Gagne 2 parties", 2, "wins", ""],
	["matches3", "Termine 3 parties", 3, "matches", ""],
	["assists10", "Obtiens 10 assistances", 10, "assists", ""],
	["tank_kills8", "Élimine 8 ennemis avec un tank", 8, "kills", "TANK"],
	["dps_kills12", "Élimine 12 ennemis avec un héros de dégâts", 12, "kills", "DPS"],
	["support_heal2500", "Soigne 2 500 PV avec un soutien", 2500, "healing", "SUPPORT"],
	["mira_heads4", "Fais 4 tirs à la tête avec Mira", 4, "headshots", "mira"],
	["gong_kills6", "Élimine 6 ennemis avec Gong", 6, "kills", "gong"],
]
const HERO_IDS := ["bulle", "zip", "brikk", "bosco", "gong", "mira", "doc_fizz"]

var account_xp := 0
var hero_xp := {} ## identifiant de héros -> XP
var skins := {} ## identifiant de héros -> tenue choisie
var daily := {date = "", list = []} ## défis du jour : [{id, progress, done}]
var last_summary := {} ## résumé de la dernière partie (écran de fin)


func _ready() -> void:
	load_profile()
	refresh_daily()


# --- niveaux ----------------------------------------------------------------------------------

## XP nécessaire pour passer du niveau `level` au suivant (compte).
static func account_step(level: int) -> int:
	return 1000 + 250 * (level - 1)


## XP nécessaire pour passer du niveau `level` au suivant (maîtrise d'un héros).
static func hero_step(level: int) -> int:
	return 800 + 200 * (level - 1)


## [niveau, XP dans le niveau, XP du niveau] pour un total d'XP.
static func level_info(xp: int, hero := false) -> Array:
	var level := 1
	var left := xp
	while true:
		if hero and level >= MAX_HERO_LEVEL:
			return [level, 0, 0]
		var step := hero_step(level) if hero else account_step(level)
		if left < step:
			return [level, left, step]
		left -= step
		level += 1
	return [level, 0, 0]


func account_level() -> int:
	return level_info(account_xp)[0]


func hero_level(id: String) -> int:
	return level_info(int(hero_xp.get(id, 0)), true)[0]


# --- tenues -----------------------------------------------------------------------------------

func skin_unlocked(id: String, skin: String) -> bool:
	return hero_level(id) >= int(SKINS[skin].level)


func skin_for(id: String) -> String:
	var s: String = skins.get(id, "classique")
	return s if SKINS.has(s) and skin_unlocked(id, s) else "classique"


func set_skin(id: String, skin: String) -> void:
	if not skin_unlocked(id, skin):
		return
	skins[id] = skin
	save_profile()
	changed.emit()


# --- défis du jour ----------------------------------------------------------------------------

static func today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]


## Tire les trois défis du jour (toujours les mêmes pour une date donnée).
func refresh_daily() -> void:
	var date := today()
	if daily.get("date", "") == date and daily.get("list", []).size() == 3:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("x-damage-" + date)
	var pool := range(CHALLENGES.size())
	var list := []
	while list.size() < 3:
		var i: int = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		list.append({id = CHALLENGES[i][0], progress = 0, done = false})
	daily = {date = date, list = list}
	save_profile()


func challenge_def(id: String) -> Array:
	for c in CHALLENGES:
		if c[0] == id:
			return c
	return []


## Secondes avant le renouvellement des défis (minuit, heure du téléphone).
static func seconds_to_reset() -> int:
	var t := Time.get_time_dict_from_system()
	return 86400 - (t.hour * 3600 + t.minute * 60 + t.second)


# --- fin de partie ----------------------------------------------------------------------------

## Compte une partie terminée. `counters` : par héros joué, {kills, assists, damage, healing,
## objective, headshots, packs, ults, time}. Retourne (et garde dans last_summary) le résumé pour
## l'écran de fin : XP gagnée (détaillée), niveaux avant / après, défis réussis, tenues débloquées.
func finish_match(counters: Dictionary, won: bool) -> Dictionary:
	refresh_daily()
	var level_before := account_level()
	var totals := {kills = 0, assists = 0, damage = 0, healing = 0, objective = 0.0, headshots = 0, packs = 0, ults = 0, time = 0.0}
	for id in counters:
		for k in totals:
			totals[k] += counters[id].get(k, 0)
	var parts := [
		["Partie terminée", 200],
		["Victoire", 150 if won else 0],
		["Éliminations", totals.kills * 25],
		["Assistances", totals.assists * 10],
		["Dégâts", int(totals.damage / 40)],
		["Soins", int(totals.healing / 30)],
		["Objectif", int(totals.objective * 2.0)],
	]
	# Défis du jour
	var completed := []
	for c in daily.list:
		if c.done:
			continue
		var def := challenge_def(c.id)
		var add := 0
		for id in counters:
			if _matches_filter(id, def[4]):
				add += int(counters[id].get(def[3], 0))
		if def[3] == "wins":
			add = 1 if won else 0
		elif def[3] == "matches":
			add = 1
		c.progress = mini(int(def[2]), int(c.progress) + add)
		if c.progress >= int(def[2]):
			c.done = true
			completed.append(def[1])
	if not completed.is_empty():
		parts.append(["Défis du jour (%d)" % completed.size(), CHALLENGE_XP * completed.size()])
	var gained := 0
	for p in parts:
		gained += int(p[1])
	account_xp += gained
	# Maîtrise : XP de la partie répartie entre les héros joués (selon le temps passé avec chacun)
	var heroes_summary := []
	var unlocked := []
	for id in counters:
		var share: float = counters[id].get("time", 0.0) / maxf(totals.time, 0.001) if totals.time > 0.0 else 1.0 / counters.size()
		var before := hero_level(id)
		var hxp := roundi(gained * share)
		hero_xp[id] = int(hero_xp.get(id, 0)) + hxp
		var after := hero_level(id)
		for s in SKIN_ORDER:
			var need := int(SKINS[s].level)
			if need > before and need <= after:
				unlocked.append([id, s])
		heroes_summary.append({id = id, xp = hxp, before = before, after = after})
	save_profile()
	last_summary = {
		parts = parts.filter(func(p: Array) -> bool: return p[1] > 0),
		gained = gained,
		level_before = level_before,
		level_after = account_level(),
		heroes = heroes_summary,
		completed = completed,
		unlocked = unlocked,
	}
	changed.emit()
	return last_summary


static func _matches_filter(id: String, filter: String) -> bool:
	if filter == "":
		return true
	if filter in ["TANK", "DPS", "SUPPORT"]:
		var data: Resource = load("res://heroes/%s.tres" % id)
		return data != null and HeroData.Role.keys()[data.role] == filter
	return id == filter


# --- sauvegarde -------------------------------------------------------------------------------

func load_profile() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	account_xp = cfg.get_value("profil", "account_xp", 0)
	hero_xp = cfg.get_value("profil", "hero_xp", {})
	skins = cfg.get_value("profil", "skins", {})
	daily = cfg.get_value("profil", "daily", {date = "", list = []})


func save_profile() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("profil", "account_xp", account_xp)
	cfg.set_value("profil", "hero_xp", hero_xp)
	cfg.set_value("profil", "skins", skins)
	cfg.set_value("profil", "daily", daily)
	cfg.save(PATH)
