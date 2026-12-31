# X Damage

Hero shooter arcade en 4v4, vue à la 3e personne, pour Android, à jouer à la manette ou au doigt.
Modes : Point de contrôle (Fête foraine) et Convoi (Port des Mouettes).
Moteur : Godot 4.7 (rendu Mobile, physique Jolt).

## Signal « ultime prêt »
Son `ult_ready` (`tools/design_sfx.py … ultime`) et éclat sur l'icône, une seule fois quand la jauge atteint 100 % (`hud.gd`). Test : `ult_ready_test.gd`.

## Phase 5b : team-ups au départ, voix sans souffle
- `scripts/ui/team_up_intro.gd` : pendant le compte à rebours, les team-ups de l'équipe s'affichent au centre (portraits qui se rejoignent, éclair, bouton, effet) avec une annonce vocale. Ils suivent les changements de héros. Test : `team_up_intro_test.gd` (`-- images [convoy]`).
- Portraits : `assets/portraits/`, fabriqués par `tests/render_portraits.gd` (à relancer si un modèle change).
- `tools/build_voices.py traiter` coupe chaque voix à la fin réelle de la parole, en fondu : plus de respiration en fin de réplique.

## Phase 5 : son

### Voix
- Un timbre par héros, choisis à l'écoute : **OmniVoice** (moteur de VoiceStudio) pour tous sauf Zip, **Chatterbox** pour Zip. Crédits : `assets/sfx/LICENSE-voix.txt`.
- **Licence** : les voix OmniVoice sont réservées à un usage **non commercial**. Avant de vendre le jeu, les refaire avec `tools/build_voices.py` (Chatterbox, MIT), qui garde les réglages de tous les héros.
- `tools/build_voices_omni.py` génère les prises OmniVoice, puis `build_voices.py traiter` fabrique les fichiers du jeu.
- Textes : `tools/repliques.py`. Fabrication : `tools/build_voices.py` (chaque prise est relue par reconnaissance vocale et refaite si elle est mal dite).
- `scripts/core/barks.gd` : les héros parlent en jeu (élimination, série, merci, appel au soin, combo, réapparition). Une seule voix à la fois, jamais par-dessus l'annonceuse ou un ultime.

### Espace (`scripts/core/audio_mix.gd`)
- Écho mesuré autour de la caméra : fort dans un hangar, presque nul dehors. Les toits sans collision sont vus grâce à une couche réservée au son (`MapBuilder.LAYER_ROOF`).
- Un son caché par un mur est plus sourd et plus faible (bus « Derriere »).

### Armes, pas, ambiances (`tools/design_sfx.py`)
- Armes et explosions en couches (attaque, corps, résonance), jusqu'à cinq variantes chacune.
- Pas selon la matière (pierre, bois, métal, herbe) et le poids du héros. Rollers pour Zip. Les ennemis s'entendent plus que les alliés.
- `scripts/world/ambience.gd` : foule, orgue du manège, montagnes russes ; mer, mouettes, bouée, corne de brume.

### Musique de match (`scripts/core/match_music.gd`)
Muette au calme, elle monte en trois couches : fin de manche, point qui bascule, dernières secondes du convoi, prolongation.

Réglages dans Options > Son : voix, ambiance, musique en partie. Test : `audio_test.gd` (`-- port` pour l'autre carte).

## Phase 4 : nouveau rendu, effets, combos d'équipe et action de la partie

### Rendu
- **Lumière précalculée** : soleil, ombres, lumière du ciel et reflets colorés sont calculés à l'avance (`tools/bake/`), puis lus par les shaders de `shaders/`. Aucune ombre dynamique du moteur en jeu. **Relancer `tools/bake/bake.sh` après toute modification du décor.**
- **Cartes** : arêtes biseautées, sol détaillé, ciels peints, ampoules et néons qui éclairent, arène d'entraînement refaite.
- **Héros** : éclairés par le décor qui les entoure, avec une ombre au sol à leur silhouette.
- **Qualité graphique** (Options) : Performance, Équilibrée (par défaut), Ultra. La **résolution dynamique** baisse la définition 3D si le téléphone ne tient pas la cadence (`scripts/core/resolution_governor.gd`).

### Effets et sensations
- `scripts/world/fx.gd` : tous les effets de particules en un seul appel de dessin (tirs, impacts, explosions, soins, éliminations, atterrissages).
- `scripts/player/camera_rig.gd` : secousses et recul de caméra, sans jamais déplacer la visée. Réglable dans les options.
- Séries d'éliminations : DOUBLÉ, TRIPLÉ, QUADRUPLÉ, MASSACRE (moins de 5 s entre deux).

### Combos d'équipe (`scripts/core/team_ups.gd`)
Quand les deux héros sont dans la même équipe, le premier gagne une aptitude sur R3 et le second charge son ultime 1,5 fois plus vite avec le temps. Les bots s'en servent aussi.

| Combo | Reçoit l'aptitude | Avec | Effet |
|---|---|---|---|
| Boulet de canon | Gong | Bosco | bond, 45 dégâts à l'impact, 14 s |
| Soda turbo | Zip | Doc Fizz | +30 % de vitesse, munitions illimitées 4 s, 16 s |
| Armure de savon | Brikk | Bulle | +150 de bouclier, +20 % de vitesse 4 s, 15 s |
| Vigie | Bosco | Mira | ennemis visibles à travers les murs et +15 % de dégâts reçus 4 s, 22 s |
| Bain moussant | Doc Fizz | Bulle | zone : 30 PV/s et ennemis ralentis de 30 %, 4 s, 18 s |
| Livraison surprise | Bulle | Zip | colis qui rend 60 PV aux alliés, 12 s |

La dernière durée est la recharge.

### Correctifs
- Bonds de Gong : il traverse les personnages en vol, au lieu de ricocher sur le premier effleuré et de rater sa cible.
- Tactile : le bouton de saut ne recouvre plus la première aptitude quand il y a quatre icônes (déjà le cas avec Mira).
- Écrans peu larges : la barre de vie ne passe plus sous les icônes.

### Action de la partie (`scripts/core/replay.gd`)
Les 13 dernières secondes sont enregistrées en continu (30 fois par seconde). Chaque série est notée : éliminations, tirs à la tête, objectif, dégâts, soins. La meilleure est rejouée avant les résultats, avec ralenti sur la dernière élimination. N'importe quel bouton passe le rejeu, et une option le désactive.

### Tests
`combo_effects_test.gd` (effet réel de chaque combo), `combo_replay_test.gd` (combos et rejeu ; `-- images` pour des captures), `shots_tour.gd`, `shots_fx.gd`, `shots_arena.gd`.

## Phase 3o : récap de mort, progression, défis du jour et tenues

- **Récap de mort**, affiché pendant toute l'attente de la réapparition, au-dessus de la barre de vie :
  - qui t'a éliminé, ses PV restants, et le coup fatal (arme ou capacité, tir à la tête) ;
  - les dégâts reçus de chaque ennemi pendant les 10 dernières secondes, avec une barre, le détail par arme ou capacité et les tirs à la tête.
  - Chaque dégât porte maintenant sa source (`deal_damage(..., source)`). Les héros gardent un journal des coups reçus (`death_recap`).
- **Progression** (autoload `Profile`, `user://profile.cfg`). Seules les parties 4v4 comptent.
  - **Niveau du compte** : XP de participation (200), victoire (150), éliminations (×25), assistances (×10), dégâts (÷40), soins (÷30), secondes sur l'objectif (×2), et 400 par défi réussi.
  - **Maîtrise des héros** (niveaux 1 à 10) : l'XP de la partie est répartie selon le temps joué avec chaque héros.
  - **Défis du jour** : trois défis tirés d'une liste de 15, les mêmes toute la journée, renouvelés à minuit. Certains sont limités à un rôle ou à un héros.
  - Suivi en partie : `scripts/core/match_tracker.gd` (les packs de santé émettent `picked`).
- **Tenues** : Crépuscule (maîtrise 2), Bronze (5) et Or (10). Le corps est recoloré à partir de sa texture (saturation, luminosité et contraste en natif, en cache), les accessoires à partir de leurs couleurs par sommet, et le liseré de lumière est renforcé pour les tenues métalliques. Le héros du joueur, la vitrine du menu et le choix des héros portent la tenue équipée.
- **Écrans** :
  - menu principal : bouton « PROGRESSION · NIVEAU N · DÉFIS x/3 » ;
  - écran Progression : niveau, défis du jour avec leur avancement, et maîtrise des 7 héros. On peut essayer une tenue verrouillée sur la vitrine, mais elle ne s'équipe qu'une fois débloquée ;
  - écran de fin : XP qui défile, montée de niveau, défi réussi ou tenue débloquée.
- Tests : `tests/death_recap_test.gd` et `tests/progression_test.gd`, qui restaurent le profil réel. Captures : `tests/shots_progression.gd` et `tests/shots_results_xp.gd`.

## Phase 3n : nouveau menu des options

- **Six onglets** (LB / RB, ou toucher l'onglet) : Visée, Tactile, Caméra, Graphismes, Son, Jeu.
- **Lignes visuelles** : un curseur pour les valeurs numériques (on peut le faire glisser au doigt), et « ◀ choix ▶ » avec un point par valeur possible pour les listes.
- **Panneau de détail** à droite : le nom du réglage, sa valeur, une explication et la valeur par défaut. Certains réglages ont un aperçu : la courbe de visée avec la zone morte et la sensibilité, le cône du champ de vision, une silhouette avec la couleur du contour ennemi.
- **Boutons** : Reprendre (ou Retour au menu principal), Réinitialiser l'onglet (aussi avec X) et Quitter la partie (en partie seulement). La réinitialisation et la sortie demandent une confirmation (deuxième appui).
- **Nouveaux réglages** : volume général, volume des effets (bus Monde), et couleur des ennemis (rouge, magenta ou jaune) pour le daltonisme. Cette couleur s'applique en direct au contour et au liseré des ennemis.
- Le menu passe au-dessus de l'overlay de mesure.
- Tests : `tests/options_test.gd` (restaure le fichier de réglages à la fin). Captures : `tests/shots_options.gd`.

## Phase 3m : corps sans contour

- Un héros mort au sol perd son contour d'équipe, ainsi que le liseré rouge des ennemis et la lueur d'ultime. On distingue d'un coup d'œil un corps d'un ennemi vivant. Le contour revient au respawn (`HeroModel.set_dead`).
- Tests : `tests/dead_outline_test.gd`. Capture : `tests/shots_dead_outline.gd`.

## Phase 3l : tirs à la tête

- **Dégâts** : un tir qui passe par la tête multiplie les dégâts de l'arme (`headshot_mult` dans `WeaponData`).
  - Mira ×2 : 120 dégâts, 180 avec la lunette.
  - Zip ×1,5 (27 par clou).
  - Brikk ×1,5 (68 par brique).
  - Bosco ×1,5 par plomb.
  - Bulle, Doc Fizz et Gong : pas de tir à la tête (jets, bulles, poings).
- **Détection** : la tête est une sphère centrée sur l'os « Head » du squelette. Elle suit donc la posture (garde de Gong, visée de Mira, accroupi). Le rayon vient de `head_radius` dans `HeroData`, à l'échelle du modèle. Le tir compte si sa trajectoire traverse la sphère (`scripts/weapons/head_zone.gd`), pour les tirs instantanés comme pour les projectiles.
- **Retours au joueur** :
  - son propre, un « tink » métallique synthétisé par `tools/make_headshot.py`, à la place du son de touche ;
  - marqueur de réticule orange, plus grand, avec un cercle (rouge si l'ennemi est éliminé) ;
  - chiffre de dégâts orange, plus gros, précédé de « ◎ » ;
  - badge « TIR À LA TÊTE » quand l'élimination se fait à la tête.
- **Entraînement** : les mannequins ont un corps, un cou et une tête, entourée d'un cercle de cible qui s'allume en jaune quand un tir passe par la tête.
- **Bots** : à chaque nouvelle cible, la tireuse d'élite vise la tête une fois sur deux, et les autres armes qui récompensent la tête une fois sur cinq.
- Fiche du héros : la ligne de l'arme indique « Tête ×N ».
- Tests : `tests/headshot_test.gd` (`-- mira match`, `-- zip training`…). Captures : `tests/shots_headshot.gd`.

## Phase 3k : alerte PV bas

- **À l'écran** (`scripts/ui/low_health_fx.gd`, une couche du HUD sous le reste de l'interface) :
  - sous 35 % des PV, les bords de l'écran rougissent, de plus en plus fort jusqu'à 8 % ;
  - sous 25 %, ils pulsent au rythme d'un battement de cœur qui accélère ;
  - chaque coup reçu fait un court flash rouge sur les bords, quels que soient les PV ;
  - le centre de l'écran reste dégagé, et tout s'efface en douceur après un soin.
- **Au son** :
  - nouvel autoload `AudioMix` (`scripts/core/audio_mix.gd`) avec deux bus. **Monde** (tous les sons du jeu) porte un filtre passe-bas, et sa coupure descend de 20 kHz jusqu'à environ 1,4 kHz quand les PV baissent, avec un volume un peu plus bas. **Clair** (musique, annonces, battement de cœur) n'est pas filtré ;
  - battement de cœur synthétisé par `tools/make_heartbeat.py` (`assets/sfx/heartbeat_0.ogg`).
- **Option** : *Options > Alerte PV bas (écran et son)*, activée par défaut.
- Tests : `tests/low_health_test.gd`. Captures : `tests/shots_low_health.gd`.

## Phase 3j : packs de santé et nouveaux endroits

- **Packs de santé** (`scripts/world/health_pack.gd`) : on les prend en passant dessus, seulement s'il manque des PV. Petit pack : +75 PV, de retour au bout de 10 s. Grand pack : +150 PV, de retour au bout de 15 s. Une colonne de lumière (verte, ou dorée pour le grand) les signale de loin. Pendant l'attente, une croix fantôme grandit jusqu'au retour du pack.
  - **Fête foraine** (8 packs, rien sur le point) : un grand pack dans le train fantôme, et des petits dans l'allée des stands, sur la piste d'autos tamponneuses et entre le chamboule-tout et la piste.
  - **Port des Mouettes** (8 packs) : un grand pack au fond du parc à conteneurs, et des petits sur le quai de chargement, derrière la capitainerie et à l'entrée du parc.
  - À l'entraînement : un petit et un grand pack près du départ.
- **Nouveaux endroits de la Fête foraine** :
  - **Le train fantôme se traverse** : la porte côté chemin central mène à un couloir sombre (cercueil au centre, pierre tombale, fantômes), avec une sortie vers l'allée des stands côté base. C'est une route de contournement en combat rapproché, avec le grand pack à l'intérieur.
  - **Le toit du chamboule-tout** est accessible par un escalier le long du stand. C'est un poste en hauteur (3,4 m) face au point, avec des caisses comme abri.
- **Bots** : tous ne vont plus sur le point.
  - La tireuse d'élite prend souvent le toit du chamboule-tout. Les autres tiennent parfois la piste ou la sortie de l'allée, et reviennent sur le point si l'adversaire le prend sans être contesté.
  - Un bot mal en point (moins de 45 % de ses PV, ou 60 % sans ennemi en vue) va chercher le pack le plus proche à moins de 30 m.
  - Mesure sur des parties de 2 min (`tests/bot_spread_test.gd`) : 8 à 27 % du temps sur ces postes, 7 à 13 packs ramassés.
- Tests : `tests/health_pack_test.gd` et `tests/map_places_test.gd`. Ce dernier vérifie que les packs et les postes sont accessibles depuis chaque base, qu'un bot monte sur le toit, et qu'un bot blessé traverse le train fantôme pour se soigner (ajouter `-- convoy` pour le Port des Mouettes). Captures : `tests/shots_places.gd`.

## Phase 3i : Charge étincelle de Mira, troisième aptitude, rééquilibrage de Gong

- **Troisième emplacement d'aptitude** (facultatif, `ability_3` dans `HeroData`) : clic du stick droit (**R3**), touche **F** au clavier, ou icône du HUD sur écran tactile. L'icône et la ligne de la fiche n'apparaissent que si le héros en a une. Les bots s'en servent aussi.
- **Mira, Charge étincelle (R3)**, inspirée du tir électro-plasma de Black Widow :
  - 0,45 s de charge, avec une boule d'énergie au bout de la carabine. On peut bouger mais pas tirer pendant ce temps.
  - Tir tendu très rapide (70 m/s) vers le réticule, qui traverse les alliés.
  - Explosion à l'impact : 70 dégâts au centre, 35 au bord, sur 4 m. Les murs protègent.
  - Des étincelles au sol ralentissent les ennemis de 35 % pendant 3 s.
  - Recharge : 10 s.
  - Réalisée avec la brique `THROWABLE` (nouveau champ `charge_time` ; tir tendu si `throw_gravity = 0`).
- **Gong** : l'uppercut et le crochet (3e coup du combo) passent à 60 dégâts (au lieu de 70).
- Tests : `tests/mira_spark_test.gd`. Captures : `tests/shots_spark.gd`.

## Phase 3h : riposte de Gong, coups fluides, Mira plus rapide

- **Riposte (Gong)** : si la Parade a paré au moins un coup, les frappes de Gong vont 50 % plus vite pendant 2 s après la garde. Le HUD affiche « RIPOSTE ! » avec une jauge. Une garde qui ne pare rien ne donne pas de riposte, pour qu'on ne puisse pas l'enchaîner à vide. Réglages : `guard_riposte_time` et `guard_riposte_rate` dans `HeroData`.
- **Animation des coups** : avant, chaque coup redémarrait l'animation d'origine en plein mouvement (le poing revenait jusqu'à 33 cm en arrière d'une image à l'autre). Désormais, la garde, le direct, la droite et le crochet sont des extraits de l'animation sans le temps mort du début. Ils s'enchaînent par un fondu court, et leur vitesse suit la cadence de frappe, riposte comprise. Mesuré par `tests/_punch_smooth.gd` : recul maximal de 4 cm par image, aucun saut. Planche : `tests/shots_punch.gd`.
- **Mira** : un tir toutes les 0,85 s (au lieu de 0,95 s), soit environ 12 % de cadence en plus.

## Phase 3g : Gong retravaillé, intro cinématique, menu et choix des héros

### Gong
- **Combo gauche, droite, crochet** : direct du gauche (44), direct du droit (44), puis un crochet à 70 dégâts (×1,6 ; ramené à 60 en phase 3i) qui repousse la cible. Chaque coup fait un petit bond vers l'avant. Le combo repart de zéro après 0,9 s sans frapper. Le crochet est un peu plus lent à sortir, les directs un peu plus rapides.
- **Uppercut** : 70 dégâts (au lieu de 55 ; ramené à 60 en phase 3i). Il est plus facile à placer : zone de touche plus large (2,1 m) et léger guidage (35°) vers l'ennemi le plus proche du réticule, s'il est visible. Il projette la cible en l'air et l'étourdit 0,6 s.
- Tests : `tests/gong_combo_test.gd`.

### Intro cinématique
- `scenes/intro.tscn` est la scène de lancement. Elle dure 35 s : survol de la Fête foraine au crépuscule, un plan par héros (pose, ultime, voix et carte de présentation), un travelling sur le groupe, toutes les ultimes en même temps, puis le titre **X DAMAGE** calé sur le coup final de la musique.
- N'importe quelle touche ou un appui sur l'écran passe l'intro. Le réglage **Options > Intro au lancement** permet de ne plus la jouer au démarrage. Le bouton **REVOIR L'INTRO** du menu la relance.
- Tests : `tests/intro_flow_test.gd` (lancement puis passage vers le menu) et `tests/shots_intro.gd` (captures).

### Musique
- Deux morceaux originaux synthétisés par `tools/compose_music.py` (numpy et scipy, sans échantillon externe) : `assets/music/intro_theme.ogg` (thème épique, 96 BPM, cordes, cuivres, chœur, taikos) et `assets/music/menu_loop.ogg` (boucle de 8 mesures pour le menu).
- Lecture par l'autoload `Music` (`scripts/core/music.gd`) avec fondus. Le volume se règle dans **Options > Volume de la musique**.

### Menu principal et choix des héros
- Menu : un podium 3D à droite présente les héros à tour de rôle (pose et effet d'ultime), avec la musique du menu.
- Choix des héros (au menu et en partie) : liste à gauche, héros en 3D sur un podium aux couleurs du héros, et une fiche détaillée à droite. La fiche donne les PV, l'arme (dégâts, cadence, chargeur, portée) puis chaque capacité avec sa recharge et sa description : LB, RB, LT, l'ultime et le passif.
- Les descriptions viennent des fichiers `heroes/*.tres` (champ `description` des armes et des capacités).
- Tests : `tests/shots_select.gd`, `tests/shots_menu.gd` et `tests/shots_changer.gd`.

## Phase 3f : animations enrichies et effets d'ultimes

### Animations (tous les héros)
- **Nouveaux clips Quaternius :** coup croisé, mains levées, coup à la tête. `tools/trim_animations.py` reconstruit la bibliothèque avec les clips utilisés.
- **Déplacement :**
  - marche à faible vitesse (visée à la lunette, garde, ralentissements), puis course, puis sprint ;
  - réception de saut sur les jambes seulement (on vise toujours), avec un léger tassement du corps ;
  - roulade pour les dashs (Accélération et Livraison express de Zip).
- **Tir :**
  - animation de tir avec un recul proportionnel à la puissance de l'arme (forte pour le tromblon et le canon, légère pour le pistolet à clous) ;
  - Gong garde une posture de boxe permanente et enchaîne direct et crochet en alternance ; son Uppercut part avec un crochet.
- **Coups encaissés :** le buste sursaute, au plus deux fois par seconde, et le corps recule un peu selon les dégâts.
- **Inclinaison :** le corps se penche en avant au sprint et pendant les charges, et sur le côté en pas chassé.
- **Gestes d'aptitudes :**
  - lancer pour les objets, boucliers, grappin, fléchette et murs ;
  - mains levées pour les renforcements et les ultimes.
- **Fin de partie :** l'équipe gagnante danse.

### Effets d'ultimes (`scripts/player/ult_fx.gd`, champ `HeroData.ult_fx`)
- **Au lancement :** une colonne de lumière et une onde au sol, à la couleur du héros. Elles sont plus discrètes sur son propre héros pour ne pas masquer la vue.
- **Pendant l'ultime :** la silhouette du héros rayonne (liseré lumineux épais qui pulse) et des particules propres au héros l'entourent :

| Héros | Effet |
|---|---|
| Zip | traînée d'étincelles jaunes |
| Brikk | braises orange |
| Doc Fizz | bulles de soda vertes |
| Gong | flammes rouges |
| Bulle | bulles de savon irisées |
| Bosco | gerbes d'eau |
| Mira | paillettes dorées |

- **Durée :** celle du renforcement (Zip, Gong, Mira) ou de la zone (Doc Fizz, Bulle), sinon 1,2 à 1,5 s (Brikk, Bosco).
- **Visibilité :** les alliés comme les ennemis voient l'effet, pour repérer un ultime en cours.
- **Coût :** tout est créé au premier ultime puis réutilisé. Hors ultime, rien n'est dessiné et les appels de dessin ne changent pas.
- **Tests :** `tests/shots_ult_fx.gd` (les 7 héros, au lancement et en cours, plus les animations) et `tests/shots_ult_ingame.gd`.

## Phase 3e : Mira, tireuse d'élite (troisième DPS)

**Mira**, championne du stand de tir de la fête foraine, est la DPS de longue portée.

- **Arme : carabine de foire.** Tir en hitscan précis à 60 dégâts, cadence d'un tir par 0,95 s, 6 coups.
- **Lunette** (nouveaux champs `HeroData.scope_*`) :
  - en maintenant LT (bouton rond en tactile), la caméra zoome à 32°, la sensibilité baisse d'autant et Mira avance à 60 % de sa vitesse ;
  - la carabine fait +50 % de dégâts, soit 90 : trois tirs pour un DPS ;
  - un cercle de lunette assombrit le reste de l'écran, et Mira disparaît de la vue pour ne pas masquer la cible.
- **LB : Ressort de foire** (`AbilityData.Kind.SPRING`). Bond vertical d'environ 4 m, en gardant le contrôle en l'air, pour prendre de la hauteur.
- **RB : Fléchette pisteuse** (`AbilityData.Kind.MARK`).
  - Tir instantané qui inflige 20 dégâts et repère l'ennemi touché pendant 6 s.
  - Un ennemi repéré est visible à travers les murs par une silhouette rouge, et subit +15 % de dégâts de toutes les sources.
- **Ultime : Tir du champion.** Pendant 6 s, tous les ennemis sont repérés, Mira fait +25 % de dégâts et ses munitions sont illimitées (nouveau champ `AbilityData.reveal`).
- **Bots :**
  - ils visent à la lunette au-delà de 16 m et utilisent la fléchette sur une cible bien visée non repérée ;
  - ils utilisent le ressort pour fuir un ennemi trop proche.
- **Équipes :** chaque équipe tire au sort 2 DPS parmi Zip, Gong et Mira. L'écran de choix passe à 7 cartes, plus étroites.
- **Assets :**
  - base féminine Quaternius ;
  - tenue peinte (profil `mira`) : chemise blanche, gilet émeraude, foulard rouge, pantalon sombre, bottes ;
  - cheveux longs blonds, canotier à ruban rouge, cocarde, carabine à lunette avec bouchon.
- **Sons :**
  - tir de bouchon et fléchette, tirés des packs Kenney ;
  - répliques d'ultime « Personne ne m'échappe ! », et « Je vous ai dans le viseur ! » pour l'équipe adverse.
- **Interface :** les noms d'aptitudes trop longs sont réduits pour ne pas déborder sur la tuile voisine.
- **Correctif :** la zone protégée des bases repousse maintenant aussi Bosco, malgré son passif.
- **Tests :**
  - `tests/mira_test.gd` : lunette, fléchette, silhouette, ressort, ultime et bouton tactile ;
  - `tests/shots_mira.gd` : captures.

## Phase 3d : Bosco, deuxième tank

**Bosco**, maître d'équipage du Port des Mouettes, est un tank de contact. Il va chercher les ennemis et casse les regroupements.

- **Arme : tromblon à rivets.**
  - Tir en hitscan de 8 plombs à 9 dégâts, avec 3° de dispersion, soit 72 dégâts au maximum.
  - 6 coups, puis 2,2 s de rechargement.
  - Nouveau champ `WeaponData.pellets`, utilisable par n'importe quelle arme.
- **LB : Ancre-grappin** (`AbilityData.Kind.HOOK`, recharge de 8 s).
  - L'ancre part vers le réticule à 50 m/s et porte jusqu'à 16 m.
  - Le premier ennemi touché prend 35 dégâts, est tiré devant Bosco (30 m/s), puis étourdi 0,4 s à l'arrivée.
  - L'ancre s'arrête sur le décor.
  - La chaîne est visible pendant tout le trajet.
- **RB : Ciré de tempête.** Renforcement : +200 de bouclier et +25 % de vitesse pendant 3,5 s.
- **Ultime : Raz-de-marée** (`AbilityData.Kind.WAVE`).
  - Une vague de 9 m de large avance tout droit sur 26 m et se brise contre les murs.
  - Chaque ennemi touché prend 90 dégâts, est emporté vers l'avant et ralenti de 35 % pendant 2 s.
  - La vague est un nœud indépendant : elle continue même si Bosco meurt.
- **Passif : Pied marin.**
  - Bosco est insensible aux projections et aux ralentissements (`HeroData.steady`).
  - Un autre grappin ne peut donc pas le tirer.
- **Bots :**
  - grappin quand la cible est entre 4 et 15 m et bien dans le viseur ;
  - vague quand au moins deux ennemis sont devant, ou un seul quand le bot est mal en point.
- **Équipes :** chaque équipe tire au sort son tank (Brikk ou Bosco, un de chaque côté) comme son soutien. L'écran de choix passe à 6 cartes.
- **Assets :**
  - base masculine Quaternius ;
  - tenue peinte par `tools/bake_outfit.py` (profil `bosco`) : caban marine, col crème, ceinture de cuir, bottes ;
  - barbe rousse, bonnet rouge, ancre dans le dos, tromblon de cuivre.
- **Sons :**
  - tromblon, grappin et déferlante, tirés des packs Kenney (`tools/build_sfx.py` accepte maintenant une liste de noms à reconstruire) ;
  - répliques d'ultime « À l'abordage ! », et « Tous à la mer ! » pour l'équipe adverse.
- **Héros tiré par un grappin :** nouvelle fonction `Hero.pull_to()`, qui interrompt aussi ses aptitudes de déplacement.
- **Tests :**
  - `tests/bosco_test.gd` : tromblon, grappin, ciré, passif, et vague qui continue après la mort de Bosco ;
  - `tests/shots_bosco.gd` : captures.

## Phase 3c : mode Convoi sur la carte « Port des Mouettes »

Le menu principal propose maintenant deux parties 4v4 : **Point de contrôle** (Fête foraine) et **Convoi** (Port des Mouettes).

### Règles du Convoi
- **Deux manches.** À chaque manche, une équipe attaque et l'autre défend. Les rôles s'inversent à la seconde manche, et l'équipe qui attaque en premier est tirée au sort.
- **Le convoi est une petite locomotive de quai qui suit des rails.**
  - Elle part devant la base des attaquants et doit arriver devant la porte de la base adverse (89 m).
  - Elle avance quand un attaquant est à moins de 3,6 m, à 1,5 m/s seul, 1,8 m/s à deux et 2,1 m/s à trois ou plus.
  - Elle s'arrête dès qu'un défenseur est à côté.
  - Laissée seule 6 s, elle recule lentement, mais jamais en deçà d'un point de passage franchi.
- **Temps :**
  - 1:30 au départ, +45 s à chacun des deux points de passage.
  - Quand le temps est écoulé, la manche continue tant qu'un attaquant touche le convoi (prolongation).
- **Avance des défenseurs :** les portes de la base des défenseurs s'ouvrent 10 s avant celles des attaquants.
- **Vainqueur :**
  - L'équipe qui emmène le convoi le plus loin. À la seconde manche, l'attaque gagne dès qu'elle dépasse la distance de la première.
  - Si les deux équipes livrent le convoi, la plus rapide gagne.
- **Bots :**
  - Les attaquants se placent à côté ou derrière le convoi, les défenseurs juste devant pour le bloquer.
  - Les soutiens suivent leurs alliés comme d'habitude.
  - Sur une partie simulée, le convoi a été bloqué aux mêmes endroits dans les deux manches.

### Carte « Port des Mouettes »
- **Cadre :** un quai de port de commerce, la mer de chaque côté, des grues portiques, un cargo, un phare et la ville au loin.
- **Symétrie :** la carte est symétrique par rotation d'un demi-tour. Les deux équipes ont le même parcours, chacune depuis sa base, et gardent leur base d'une manche à l'autre.
- **Le long du parcours :**
  - à gauche, le parc à conteneurs : couloirs de contournement et piles de conteneurs ;
  - à droite, l'entrepôt et son quai de chargement surélevé, avec deux rampes et une vue sur le rail ;
  - au centre, les capitaineries de chaque côté du rail ;
  - des caisses, bidons et murets bas comme couverts.
- **Bases :** hangars avec trois sorties, zone protégée (soin rapide, changement de héros) et rideaux aux couleurs de l'équipe.
- **Coût d'affichage :** plus léger que la Fête foraine, avec 317 appels de dessin contre 340 dans une vue chargée.

### Interface et sons
- **Bandeau du haut :**
  - ton rôle (ATTAQUE / DÉFENSE) et le temps restant ;
  - la piste du parcours, avec les points de passage, le convoi et, à la seconde manche, la distance à battre ;
  - une consigne : « POUSSEZ LE CONVOI », « CONVOI BLOQUÉ », « ARRÊTEZ LE CONVOI ! », « PROLONGATION… ».
- **Repère du convoi :** au-dessus de la locomotive, avec sa distance. Hors champ, il se place au bord de l'écran.
- **Anneau au sol autour du convoi :**
  - couleur de l'attaque quand il avance ;
  - couleur de la défense quand elle le bloque seule ;
  - jaune clignotant quand il est disputé.
- **Annonceuse (nouvelles répliques Piper, vérifiées par reconnaissance vocale) :**
  - « Escortez le convoi ! » et « Arrêtez le convoi ! » ;
  - les points de passage franchis, par nous ou par l'ennemi ;
  - le convoi livré, le changement de camp et les prolongations.
- **Sons du convoi :** « tchouf » de vapeur pendant qu'il roule, sifflet au départ et à chaque point de passage.
- **Écrans :** le tableau des scores et l'écran de fin affichent les distances (« 62 m – livré en 1:24 »). La colonne « POINT » devient « OBJECTIF » : temps passé sur le point ou près du convoi.

### Correctifs
- Les bots pouvaient rester immobiles au pied d'une rampe. Le maillage de navigation y est un peu plus haut que le sol, et le bot pensait ne jamais atteindre le point suivant de son chemin.

### Tests
- `tests/convoy_test.gd` : partie complète entre bots.
- `tests/convoy_path_test.gd` : vérifie qu'aucun décor n'est sur le parcours, dans les deux sens, et que la navigation accède aux zones clés.
- `tests/shots_convoy.gd` et `tests/shots_menu.gd` : captures.
- `tests/perf_breakdown.gd` accepte `XD_MODE=convoy`.

## Gong : Parade (garde maintenue)

Gong peut se mettre en garde, comme Iron Fist dans Marvel Rivals.

- **Commande :** maintenir LT (clic droit sur PC). En tactile, un bouton rond « bouclier » apparaît au-dessus du rechargement. Il faut le garder appuyé, et glisser dessus fait aussi viser.
- **Durée :** 2 s au maximum. La garde s'arrête quand on relâche, au bout des 2 s, si on lance une aptitude, ou si Gong est étourdie ou projetée. Elle se recharge ensuite en 3 s. Pour la reprendre, il faut relâcher puis réappuyer.
- **Effet :**
  - 75 % des dégâts reçus sont parés.
  - Les dégâts parés deviennent du bouclier, jusqu'à 150 par garde. Ce bouclier tient encore 3 s après la garde.
- **Contreparties :** pas de coup de poing pendant la garde, et le déplacement est ralenti (55 % de la vitesse).
- **Retours :**
  - Pose de boxe (poings devant le visage) et aura dorée, plus discrète sur son propre héros.
  - Un son de choc à chaque coup paré. L'attaquant voit « PARÉ » au lieu de ses dégâts.
  - Icône « Parade » (LT) dans le HUD, avec la durée restante puis la recharge.
- **Bots :**
  - Un Gong bot qui encaisse en approchant de sa cible se met en garde jusqu'au contact.
  - Au contact et mal en point, il prend une courte garde.
  - Sur 60 s de partie : 11 gardes et 8 coups parés.
- **Paramètres :** les champs `guard*` de `HeroData` (groupe « Garde »). N'importe quel héros peut recevoir une garde.
- **Tests :** `tests/guard_test.gd` et `tests/guard_bots_test.gd`. La capture se fait avec `tests/shots_guard.gd`.

## Phase 3b : deux nouveaux héros, Gong et Bulle

- **Gong**, DPS de plongée au corps à corps, est une boxeuse de foire.
  - Nouvelles mécaniques : arme de corps à corps (`WeaponData.Kind.MELEE`, cône devant le réticule, sans munitions) et animation de coup (Punch_Jab).
  - Son ultime est un renforcement avec vol de vie. Son passif lui rend des PV à chaque élimination.
  - Les bots Gong foncent sur leur cible et ne frappent qu'à portée de bras.
- **Bulle**, soutien défensif, est un artiste des bulles.
  - Nouvelle aptitude « bouclier sur l'allié visé » (`AbilityData.Kind.SHIELD_ALLY`). Elle compte comme un soin dans les statistiques et donne de la charge d'ultime.
  - Ses bulles ralentissent l'ennemi touché, et la Bulle-rebond repousse en explosant.
  - Son ultime, le Dôme de savon, est une zone qui donne du bouclier aux alliés et ralentit les ennemis. Elle s'affiche comme une bulle au bord irisé.
- **Assets**
  - Modèles : bases Quaternius (féminine pour Gong, masculine pour Bulle).
  - Tenues : peintes par `tools/bake_outfit.py` (profils gong et bulle).
  - Accessoires : gants, ceinture, chapeau melon, nœud papillon, réservoir de savon, souffleur.
  - Sons : coups et bulles, tirés des packs Kenney.
  - Répliques d'ultimes :
    - Gong : « Sonnez la cloche ! », et « Direction le tapis ! » pour l'équipe adverse ;
    - Bulle : « Tout le monde dans la bulle ! », et « Vous ne passerez pas ! » pour l'équipe adverse.
- **Équipes**
  - Chaque équipe compte 1 tank (Brikk), 2 DPS (Zip et Gong) et 1 soutien (Doc Fizz ou Bulle, un de chaque côté, tiré au sort).
  - Le joueur prend la place d'un héros de son rôle.
- **Écran de choix** : 5 cartes.

Tests : `tests/new_heroes_test.gd`. Captures : `tests/shots_lineup.gd`, `tests/shots_select.gd`, `tests/shots_new_heroes.gd`.

## Phase 3a : statistiques, tableau des scores, écran de fin

Chaque partie suit, pour chaque héros :

- les éliminations, les morts et les assistances ;
- les dégâts infligés et les soins prodigués ;
- le temps passé sur le point.

Le code est dans `scripts/modes/match_stats.gd`.

**Tableau des scores**

- Il s'ouvre en maintenant Select à la manette ou Tab au clavier. En tactile, un bouton en haut, à droite du panneau du point, l'ouvre et le referme.
- Il affiche ton équipe en bleu, avec ta ligne surlignée, puis l'équipe adverse en rouge. Chaque équipe est triée par score.
- L'affichage de performances ne s'ouvre plus avec Select, seulement avec F3 ou depuis les options.

**Écran de fin**

Il apparaît 3 s après la fin de la dernière manche, et le jeu se met en pause. On y trouve :

- la victoire ou la défaite, avec le score des manches ;
- le meilleur joueur et sa ligne de stats ;
- tes 6 statistiques ;
- le tableau complet ;
- deux boutons, « Rejouer » et « Menu principal ».

**Calcul du meilleur joueur**

Score = éliminations × 300 + assistances × 150 + dégâts + soins × 1,1 + secondes sur le point × 25 − morts × 100.

Tests : `tests/stats_test.gd`. Captures : `tests/shots_scores.gd`.

## Correctif : FPS bloqués sous l'écran 120 Hz (Android)

**Symptôme.** Le jeu tournait autour de 85-95 FPS, puis montait d'un coup après une capture d'écran ou un retour depuis un autre écran.

**Cause.** Sur Android, Godot utilise par défaut la bibliothèque de cadencement d'images Swappy. Au moment où il crée la chaîne d'affichage, Swappy lit la fréquence de l'écran puis demande au système de la garder. Or, au lancement, HyperOS a souvent baissé l'écran (60 ou 90 Hz) : le jeu y restait bloqué. Une capture d'écran ou un retour au jeu recrée la chaîne d'affichage alors que l'écran est à 120 Hz.

**Correctif.** `display/window/frame_pacing/android/enable_frame_pacing=false`. En bonus, cela retire le mode « pipeline » de Swappy, qui peut ajouter une image de latence. L'affichage de performances indique maintenant la fréquence réelle de l'écran.

## Phase 2f : ultimes alliés / ennemis, optimisations

### Ultimes : alliés ou ennemis ?

- **À l'oreille** : un ultime allié joue la réplique habituelle. Un ennemi dit une autre phrase, plus menaçante, sur un son plus sombre :
  - Zip : « Vous ne me verrez pas venir ! » ;
  - Doc Fizz : « Vous serez mes cobayes ! » ;
  - Brikk : « Je vais tout raser ! ».
- **À l'écran** : un bandeau s'affiche à droite pendant 2,6 s.
  - Ultime ennemi : bandeau rouge qui clignote, « ULTIME ENNEMI · NOM ».
  - Ultime allié : bandeau bleu sobre, « ULTIME ALLIÉ · NOM ».

### Optimisations

Il s'agit de rattraper la baisse à 85 FPS.

- **Accessoires des héros** : casque, arme, rollers, épaulettes… étaient faits d'environ 25 petites formes par héros. Ils sont maintenant fusionnés os par os, et reçoivent aussi le contour d'équipe.
- **Liseré rouge** : la passe de rendu supplémentaire n'est plus faite que sur les ennemis.
- **Interface** : les icônes d'aptitudes, les munitions, les badges et les commandes tactiles ne sont plus redessinés qu'en cas de changement, et non plus à chaque image.
- **Ciel** : un simple dégradé remplace le ciel procédural de Godot.
- **Sol** : la fonction de hasard du shader est moins coûteuse.

| Vue chargée (8 héros à l'écran) | Avant | Après |
|---|---|---|
| Appels de dessin | 376 | 328 |
| Triangles | 152 000 | 130 000 |

Mesure : `tests/perf_breakdown.gd`.

## Phase 2e : annonceuse, répliques d'ultimes, soutien plus soigneur, munitions à gauche

### Annonceuse

Une voix annonce les événements du point, toujours du point de vue de ton équipe :

- point ouvert ;
- « Nous avons pris le point » ou « Nous avons repris le point » (s'il était à l'ennemi) ;
- « L'ennemi a pris le point » ;
- 50 % atteints, pour nous ou pour l'ennemi ;
- prolongations ;
- manche remportée ou perdue ;
- victoire ou défaite.

Les répliques passent une à la fois. Celles qui ont attendu plus de 3,5 s sont abandonnées.

### Répliques d'ultimes

Chaque héros a sa réplique d'ultime, avec écho et un son d'accompagnement :

| Héros | Réplique |
|---|---|
| Zip | « C'est parti ! » |
| Doc Fizz | « L'expérience commence ! » |
| Brikk | « Rien ne restera debout ! » (voix de robot) |

Le joueur entend sa propre réplique à pleine voix. Celles des autres héros s'entendent de loin.

Voix : voir « Phase 5 : son ».

### Bots soutiens (Doc Fizz)

Soigner passe avant tout :

- le bot vise l'allié visible qui a le plus besoin de soins, jusqu'à 38 m ;
- il ne tire sur un ennemi que si personne n'a besoin de soins, ou pour se défendre au corps à corps quand sa vie est basse ;
- il suit ses alliés à 4,5 m derrière eux.

### HUD

L'arme principale et les munitions sont maintenant en bas à gauche. En mode tactile, le joystick se place au-dessus.

Tests : `tests/bot_heal_test.gd`, `tests/announcer_test.gd`.

## Phase 2d : tactile, comptes à rebours, changement de héros, bases protégées

### Commandes tactiles

Elles s'affichent dès qu'on touche l'écran, et disparaissent dès qu'on reprend la manette. Le réglage « Commandes tactiles » permet aussi de les afficher toujours ou jamais.

- **Moitié gauche** : un joystick flottant, qui apparaît sous le pouce.
- **Moitié droite** : glisser pour viser.
- **Bouton de tir** : on peut viser en glissant sur le bouton pendant qu'on tire. Un second bouton de tir se trouve à gauche (désactivable).
- **Autres boutons** : saut, rechargement et pause.
- **Aptitudes** : on touche directement leurs icônes, en bas à droite.
- **Quand on est mort** : des flèches permettent de changer d'allié observé.
- **Réactivité** : un appui déclenche l'action immédiatement, et la visée tourne dès le glissement du doigt.
- **Réglages** : sensibilité tactile, taille des boutons et bouton de tir à gauche. Le menu d'options et le choix du héros s'utilisent aussi au doigt.

### Comptes à rebours

- **Avant chaque manche** : un compte à rebours de 10 s (6 s pour les manches suivantes), portes fermées. Un grand chiffre s'affiche, avec un bip sur les 5 dernières secondes, puis « C'EST PARTI ! ».
- **À la mort** : un grand compte à rebours de réapparition s'affiche.

### Changement de héros

On peut changer de héros pendant le compte à rebours, quand on est mort, ou dans sa base. À la manette, c'est la croix vers le haut ; au clavier, la touche H ; au doigt, le bouton « Changer de héros ».

- **Vivant** : le changement est immédiat.
- **Mort** : le nouveau héros s'applique à la réapparition.

### Bases protégées

Chaque base est une zone protégée : on y est invulnérable et on s'y soigne vite (120 PV/s).

- **Rideau lumineux** : il couvre chaque sortie, aux couleurs de l'équipe. L'équipe adverse ne peut pas le traverser, mais les tirs passent.
- **Ennemi entré quand même** : par un ultime, par exemple, il est repoussé et blessé.

### Lisibilité des ennemis

- **Contour** : son épaisseur reste constante à l'écran, il ne s'amincit donc pas au loin. Il mesure 4,5 px pour les ennemis, 2,2 px pour les alliés et 1,6 px pour son propre héros.
- **Liseré rouge** : un liseré lumineux souligne les bords du corps des ennemis, pour qu'ils ne se confondent pas avec le décor rouge et blanc.

Test : `tests/spawn_test.gd`. Captures : `tests/shots_touch.gd`.

## Phase 2c : carte « Fête foraine »

La partie 4v4 se joue désormais sur la Fête foraine, une carte symétrique : chaque équipe a la même moitié.

- **Le point** est le manège au centre : une estrade en pente douce, avec des chevaux de bois (couvert à hauteur de poitrine) et des carrosses (couvert bas). Un anneau au sol délimite la zone : gris quand il est verrouillé, blanc quand il est neutre, bleu ou rouge selon l'équipe qui le tient. Il clignote quand le point est contesté.
- **À gauche, l'allée des stands** : un couloir abrité entre deux rangées de stands, pour contourner le point.
- **À droite, les autos tamponneuses** : une piste surélevée de 1,6 m qui domine le point. On y monte par une rampe côté base, et Zip peut y grimper d'un double saut.
- **Entre chaque base et le point** : le train fantôme (il coupe la vue depuis la base), la fontaine, le stand de chamboule-tout et des caisses.
- **Bases** : une cour fermée avec trois sorties, sous une arche d'entrée.
- **Décor de fond** : grande roue qui tourne, montagnes russes, chapiteau, tour de chute libre et arbres. Le toit du manège tourne aussi. L'ambiance est celle d'une fin d'après-midi dorée.

**Performances.** La carte est construite par code à partir de formes simples (`scripts/world/map_builder.gd`). Ces formes sont fusionnées par matériau et par zone : la carte entière ajoute environ 25 appels de dessin à une partie. Les nacelles de la grande roue forment un seul MultiMesh. Les collisions sont regroupées dans un seul corps statique, et rien de ce qui tourne n'a de collision.

L'entraînement reste dans l'arène grise. Les trois armes tirent en hitscan, avec une brève traînée lumineuse.

Captures : `tests/shots_map.gd`.

## Phase 2b : Brikk, Doc Fizz et choix du héros

On choisit son héros avant chaque partie ou entraînement. Chaque équipe compte 1 tank, 2 DPS et 1 soutien.

| Héros | Rôle | PV | Arme | LB | RB | Y (ultime) | Passif |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Brikk | Tank | 600 | Canon à briques (lent, dégâts de zone) | Mur de briques (600 PV, 8 s) | Coup de bélier (projette, étourdit) | Démolition (PV remis au maximum, bond + impact 8 m) | -20 % de dégâts de face |
| Bosco | Tank | 600 | Tromblon à rivets (8 plombs × 9, courte portée) | Ancre-grappin (tire l'ennemi devant soi, étourdit) | Ciré de tempête (+200 de bouclier, +25 % de vitesse, 3,5 s) | Raz-de-marée (vague de 26 m : 90 dégâts, emporte, ralentit) | Pied marin : insensible aux projections et aux ralentissements |
| Mira | DPS | 250 | Carabine de foire (hitscan, 60 ; 90 à la lunette) | Ressort de foire (bond vertical de 4 m) | Fléchette pisteuse (repère 6 s) | Tir du champion (6 s : tous les ennemis repérés, +25 % de dégâts, munitions illimitées) | Lunette (LT maintenu) : zoom, +50 % de dégâts à la carabine ; R3 : Charge étincelle (tir chargé explosif, 70 en zone, ralentit) |
| Zip | DPS | 250 | Pistolet à clous | Accélération | Colis piégé | Livraison express (5 s : +50 % de vitesse, +40 % de dégâts, munitions illimitées) | Double saut |
| Doc Fizz | Soutien | 250 | Pistolet à soda (soigne les alliés, blesse les ennemis) | Canette pétillante (soin de zone) | Gaz collant (ralentit de 40 %) | Fontaine géante (+100 PV supplémentaires pour Doc, puis 60 PV/s pendant 6 s) | Soin en trop transformé en bouclier |
| Gong | DPS (corps à corps) | 300 | Gants à ressort (combo 44, 44 puis crochet à 60, allonge 3,3 m) | Saut du champion (bond + impact 3,2 m) | Uppercut (60 dégâts, guidé, étourdit 0,6 s) | K.-O. technique (6 s : +30 % de vitesse, +50 % de dégâts, 40 % de vol de vie) | +60 PV à chaque élimination ; LT maintenu : Parade (2 s max, 75 % des dégâts parés, transformés en bouclier) |
| Bulle | Soutien (défensif) | 250 | Souffleur à bulles (projectiles, dégâts de zone, ralentit de 20 %) | Bulle protectrice (bouclier de 120 sur l'allié visé, sinon sur soi) | Bulle-rebond (repousse et blesse) | Dôme de savon (6 s, 7 m : bouclier +50/s jusqu'à 150 pour les alliés, ennemis ralentis de 30 %) | Bulles collantes |

Nouvelles briques d'aptitudes : `barrier`, `charge`, `leap_slam` et `zone`. Les héros gèrent désormais le soin, le bouclier, le ralentissement, l'étourdissement et la projection. Les bots soignent leurs alliés, compensent la chute des projectiles lents et utilisent toutes les aptitudes (`tests/abilities_usage_test.gd`).

## Phase 2a : 4v4 contre des bots, mode Point de contrôle

Le menu principal propose une **partie 4v4** (toi et 3 bots contre 4 bots) ou l'**entraînement** avec les mannequins.

- **Point de contrôle** : le point se déverrouille 6 s après le début de la manche. Il se capture en 8 s seul, et plus vite à plusieurs, à condition qu'aucun ennemi ne soit sur la zone. L'équipe qui le tient gagne 1,25 % par seconde, et la manche se gagne à 100 %. Elle ne peut pas se terminer tant que le point est contesté (prolongation). La partie se joue en 2 manches gagnantes.
- **Combat** : pas de tir ami, et les projectiles traversent les alliés. Après une élimination, on réapparaît au bout de 8 s.
- **Contours d'équipe** : bleu pour les alliés, rouge pour les ennemis.
- **Bots** : ils pilotent leur héros comme une manette (`scripts/bots/bot_brain.gd`). Ils se déplacent avec le maillage de navigation calculé au lancement. Leur visée est « humaine » : temps de réaction, vitesse de rotation limitée et erreur variable. Ils utilisent aussi les aptitudes. Trois difficultés sont disponibles (menu principal ou options).
- **HUD du mode** : état du point et pourcentages en haut, manches gagnées, consigne, fil des éliminations, barres de vie au-dessus des têtes (ennemis seulement s'ils sont visibles), indicateur de direction des dégâts, réapparition, victoire ou défaite.

Test : `godot --headless -s res://tests/match_test.gd --fixed-fps 120` simule une partie entre bots.

## Phase 1 : prototype de combat (Zip)

Zip, DPS mobile, joue avec le kit complet défini dans `heroes/zip.tres` :

| Élément | Effet |
| --- | --- |
| Pistolet à clous | Tir instantané (hitscan), 18 dégâts, chargeur de 32, rechargement de 1,3 s |
| Accélération (LB) | Dash dans la direction du stick, recharge de 4 s |
| Colis piégé (RB) | Colis lancé qui se colle et explose après 1 s (90 dégâts au centre, rayon 4 m), recharge de 8 s |
| Passif | Double saut |
| Livraison express (Y) | Pendant 5 s : +50 % de vitesse, +40 % de dégâts, munitions illimitées (∞ dans le HUD). L'ultime se charge en infligeant des dégâts. |

| Action | Manette | Clavier/souris (PC) |
| --- | --- | --- |
| Se déplacer / viser | Stick gauche / stick droit | ZQSD / souris |
| Tirer / recharger | RT / X | Clic gauche / R |
| Aptitude 1 / aptitude 2 / ultime | LB / RB / Y | Maj / E / A |
| Sauter (double saut) | A | Espace |
| Options (pause) | Start | Échap |
| Afficher/masquer les mesures | Select | F3 |

### HUD

Le HUD s'inspire de Marvel Rivals : barre de vie segmentée en bas au centre, aptitudes en bas à droite avec l'icône de la touche manette (LB, RB, Y), ultime en cercle avec sa jauge, munitions au-dessus.

### Ajouter un héros

Il suffit de créer une fiche `heroes/<nom>.tres` (`HeroData`) avec ses stats, son arme (`WeaponData`) et ses aptitudes (`AbilityData`). Les aptitudes sont construites à partir des briques génériques de `scripts/abilities/` : dash, lancer à retardement et multi-dash.

### Tests

`godot --headless --import`, puis par exemple `godot --headless -s res://tests/kit_test.gd --fixed-fps 120`.

## Phase 0 : socle de réactivité

Arène grise, mannequins (dont deux mobiles), overlay de mesure, menu d'options et aide à la visée.

### Réactivité : choix techniques

- **La caméra est mise à jour à chaque image** (`_process`) avec la valeur brute du stick. Aucun lissage n'est appliqué, seule la zone morte et la courbe réglables le sont.
- **Les entrées ne sont pas cumulées** : `Input.use_accumulated_input = false`, et `agile_event_flushing` est activé.
- **La physique tourne à 120 Hz**, avec l'interpolation activée pour l'affichage.
- **Les actions partent à l'appui.** Un saut ou un dash pressé trop tôt est mémorisé 100 ms.
- **Le premier tir part dans l'événement d'entrée lui-même.** Le flash, le son et l'indicateur de touche s'affichent dans la même image.
- **La limite d'images par défaut est de 120 FPS.** Dans les options, on peut aussi choisir la VSync (activée, désactivée ou mailbox) et l'échelle de rendu.

### Mesurer la latence

1. Dans Options, activer **Flash test de latence**.
2. Filmer la manette et l'écran au ralenti (240 i/s) avec un autre téléphone.
3. Compter les images entre l'appui et l'apparition du carré blanc en haut à gauche. Chaque image du film vaut environ 4,2 ms.

## Build de l'APK

À chaque push sur `main`, GitHub Actions produit un APK et le publie dans la release
[derniere-version](https://github.com/sbkz34/x-damage/releases/tag/derniere-version), à télécharger directement depuis le téléphone.
En local : Godot 4.7.2, les modèles d'export et le SDK Android, puis
`godot --headless --export-debug "Android" build/x-damage.apk`.

## Assets

- **Musique, battement de cœur et son de tir à la tête** : composés et synthétisés pour le projet par `tools/compose_music.py`, `tools/make_heartbeat.py` et `tools/make_headshot.py`. Ils sont originaux et font partie du projet, sans aucun échantillon ni soundfont tiers.
- **Personnages et animations** : Quaternius, *Universal Base Characters* et *Universal Animation Library* (licence CC0, voir `assets/LICENSE-Quaternius-CC0.txt`). Les personnages et les animations partagent le même squelette, donc pas de retargeting. Seules les 21 animations utilisées sont gardées.
- **Tenue de Zip** : la texture est générée par `tools/bake_zip_texture.py`, qui repeint les zones du corps dans l'espace UV. `tools/prep_assets.py` prépare le modèle et la bibliothèque d'animations.
- **Accessoires** (pistolet, casque, rollers) : formes simples fixées aux os, dans `scripts/heroes/visuals/zip_outfit.gd`.

## Captures de contrôle

Sous un écran virtuel : `xvfb-run godot --rendering-driver opengl3 -s res://tests/shots_back.gd`. Les images sont enregistrées dans `user://`.
