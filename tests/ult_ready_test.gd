extends SceneTree
# Signal « ultime prêt » : une fois à 100 %, pas de répétition, de nouveau après l'ultime suivant.
var main; var f := 0; var ok := true; var h; var hud; var count := 0; var shots := false
func check(l: String, c: bool) -> void:
	print(("OK    " if c else "ÉCHEC ") + l); if not c: ok = false
func _initialize():
	shots = "images" in OS.get_cmdline_user_args()
	root.get_node("Game").mode = "training"; root.get_node("Game").player_hero = "zip"
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	node_added.connect(func(n): if n is AudioStreamPlayer and n.stream is AudioStreamRandomizer and n.stream.streams_count > 0 and String(n.stream.get_stream(0).resource_path).contains("ult_ready"): count += 1)
func _process(_d):
	f += 1
	if f == 20: h = main.hero; h.ult_charge = h.data.ult_cost * 0.5
	if f == 40: check("rien à 50 %", count == 0); h.ult_charge = h.data.ult_cost
	if f == 48 and shots: root.get_texture().get_image().save_png("user://ult_pret.png")
	if f == 200: check("un seul signal à 100 %% (%d)" % count, count == 1); h.press(&"ultimate")
	if f == 230: check("ultime lancé, jauge vidée", h.ult_ratio() < 0.5)
	if f == 900: h.end_buff(); h.ult_charge = h.data.ult_cost
	if f == 940:
		check("nouveau signal à la charge suivante (%d)" % count, count == 2); print("RÉSULTAT : ", "tout est bon" if ok else "des vérifications ont échoué"); quit()
	return false
