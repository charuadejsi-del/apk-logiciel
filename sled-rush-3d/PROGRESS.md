# Journal de production
## 2026-11-30 — Partie 1, fondations
Branche indépendante depuis main (1b521588354699f9abf4bb4cfdae4f14a9d2f36f). 13 fichiers de fondation enregistrés au commit 1eaa5a3abaf5bde52914c6800524533e81275739. Cahier des charges V2 (29 pages) analysé ; MP4 non joint. Aucun autre logiciel modifié.
## Partie 1, extension et recette
Piste de 420 m, six secteurs, surface d'eau arcade avec shader, half-pipe géométrique, obstacles, boosts et checkpoints. Géométrie et contrôleur séparés, décors originaux primitifs instanciés par lots, caméra indépendante, HUD, test automatisé et workflow Android dédiés.
Choix provisoires : Godot 4.3-stable, Compatibility, eau supportée par collider, pas de modèle hydrodynamique ni mode half-pipe avancé (partie 2), modèles primitifs. Aucun APK validé localement. Environnement local sans Godot/SDK, téléchargement du moteur impossible (DNS). CI à vérifier ; recette manuelle Android indispensable. Pas d'autorisation de passer en partie 2. Statut : en développement / recette.

## Partie 1 — correction export Android
Capture utilisateur : installation Godot, SDK, import et smoke tests affichés réussis ; étape Export signed debug APK en échec, artifact APK non publié. Journal détaillé du job non accessible via le connecteur (filtre PR), cause exacte non établie. Correction préventive : preset Android explicite, chemins SDK/XDG contrôlés, export Godot sans signature sur copie éphémère, zipalign et signature via apksigner 34.0.0 séparés ; verification signature, alignement, package et intégrité avant publication. Aucun APK non signé distribué. Nouveau résultat CI et essai Android à confirmer. Partie 2 interdite sans accord utilisateur.

## Partie 1 — diagnostic confirmé par les logs CI
Run 46338531306, job 141584419149 : Godot 4.3 import réussi, 12 assertions de smoke tests PASS, FAILURES: 0, descente neutre 24,75 s, 6 secteurs, 3 boosts, reprise après chute. Le rendu dummy headless émet des erreurs mesh_get_surface_count lors de la libération des scènes ; non bloquantes pour les assertions, à examiner avec le renderer réel. Export refusé explicitement : Min SDK et Target SDK ne peuvent être surchargés sans Gradle. Retrait de ces deux surcharges ; le template Android officiel définit les SDK par défaut. La signature et la vérification restent obligatoires. Nouvelle exécution et APK non confirmés à ce stade. Aucune autorisation de partie 2.

## Partie 1 — second blocage export
Run 46339040370, job 141586053780 : tests réussis, les deux erreurs SDK ont disparu ; Godot retourne un message de configuration vide. Le code source officiel 4.3-stable (platform/android/export/export_plugin.cpp, has_valid_project_configuration) rend ETC2/ASTC obligatoire sans message explicite si absent. Activation de rendering/textures/vram_compression/import_etc2_astc dans project.godot. Référence https://github.com/godotengine/godot/issues/89910. Nouvelle CI à vérifier.
