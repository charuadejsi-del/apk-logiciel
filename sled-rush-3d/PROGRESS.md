# Journal de production
## 2026-11-30 — Partie 1, fondations
Branche indépendante depuis main (1b521588354699f9abf4bb4cfdae4f14a9d2f36f). 13 fichiers de fondation enregistrés au commit 1eaa5a3abaf5bde52914c6800524533e81275739. Cahier des charges V2 (29 pages) analysé ; MP4 non joint. Aucun autre logiciel modifié.
## Partie 1, extension et recette
Piste de 420 m, six secteurs, surface d'eau arcade avec shader, half-pipe géométrique, obstacles, boosts et checkpoints. Géométrie et contrôleur séparés, décors originaux primitifs instanciés par lots, caméra indépendante, HUD, test automatisé et workflow Android dédiés.
Choix provisoires : Godot 4.3-stable, Compatibility, eau supportée par collider, pas de modèle hydrodynamique ni mode half-pipe avancé (partie 2), modèles primitifs. Aucun APK validé localement. Environnement local sans Godot/SDK, téléchargement du moteur impossible (DNS). CI à vérifier ; recette manuelle Android indispensable. Pas d'autorisation de passer en partie 2. Statut : en développement / recette.

## Partie 1 — correction export Android
Capture utilisateur : installation Godot, SDK, import et smoke tests affichés réussis ; étape Export signed debug APK en échec, artifact APK non publié. Journal détaillé du job non accessible via le connecteur (filtre PR), cause exacte non établie. Correction préventive : preset Android explicite, chemins SDK/XDG contrôlés, export Godot sans signature sur copie éphémère, zipalign et signature via apksigner 34.0.0 séparés ; verification signature, alignement, package et intégrité avant publication. Aucun APK non signé distribué. Nouveau résultat CI et essai Android à confirmer. Partie 2 interdite sans accord utilisateur.
