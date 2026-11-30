# SLED RUSH 3D — WORLD TOUR
Partie 1 exclusivement. Godot 4.3-stable, GDScript, Compatibility (choix provisoire). Prototype original 3D, parcours Venise de 420 m : six secteurs, modèles primitifs, rampe/boost, obstacles, canal arcade sur surface de collision, glace incurvée et checkpoints. Ne pas confondre avec le rendu ou la physique finale.
## Jouer
Importer project.godot (dans ce dossier) avec Godot 4.3-stable puis F5. Flèches ou A/D ; R ou bouton Recommencer ; glisser à un doigt sur écran tactile. Sur PC la souris peut simuler un toucher. Le niveau se termine automatiquement à l'arrivée.
## Tester
`godot --headless --path . --editor --import --quit`
`godot --headless --path . --fixed-fps 60 --script res://tests/smoke.gd`
La recette manuelle reste obligatoire : tester commandes, sorties, sauts, eau, glace, caméra et redémarrage ; mesurer les FPS sur appareil réel.
## APK
Le workflow dédié Sled Rush Android est limité à la branche sled-rush-3d. Dans GitHub Actions, choisir cette exécution puis télécharger l'artifact sled-rush-android-debug (ZIP contenant l'APK) si elle est verte. APK de test uniquement, clé debug générée au build. Aucun déploiement ni release automatique.
Localement, installer Godot 4.3-stable et ses templates, OpenJDK 17, Android SDK (platform-tools, build-tools 34.0.0, platforms android-34), configurer Editor Settings > Export > Android. Créer build/ puis `godot --headless --path . --export-debug Android build/sled-rush-3d-debug.apk`.
Aucun asset tiers ; géométrie et shader originaux provisoires. La vidéo MP4 n'est pas disponible dans la conversation actuelle, captures PDF uniquement. Les tests sur appareil et la validation utilisateur ne sont pas encore acquis.

### Diagnostic export Android
La CI exporte d'abord un APK non signé intermédiaire, puis aligne et signe avec les outils Android 34.0.0 et valide signature, alignement et identifiant. Seul le fichier signé final est publié. Les logs export et signature sont conservés même en cas d'échec. Clé debug temporaire par exécution : désinstaller une ancienne version si Android signale un conflit de signature (efface les données de test).

L'export Android standard utilise les valeurs SDK du template officiel Godot 4.3. Ne pas définir gradle_build/min_sdk ni gradle_build/target_sdk tant que gradle_build/use_gradle_build=false. Les valeurs effectives sont vérifiées par aapt lors de l'export.
