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

## Partie 1 — APK de recette disponible
Run 46339222462, job 141586635365 : conclusion success, toutes les étapes réussies. Build du commit d0431138e4ac5753145453db03f622e6f968e075. 12 assertions PASS, FAILURES: 0, descente 24,75 s. Export APK, signature v1/v2/v3, zipalign et aapt vérifiés. Package com.sledrush.worldtour, version 0.1.0, min SDK 21, target 34, ARM64 et ARMv7. SHA256 APK 307362d01f60e6a56e158728197e8fdbe4174f62484529147a25a056120297ca. Artifact ZIP 47 652 330 octets : https://github.com/charuadejsi-del/apk-logiciel/actions/runs/46339222462/artifacts/15341034215 (expiration 2027-02-28). Logs : https://github.com/charuadejsi-del/apk-logiciel/actions/runs/46339222462/artifacts/15341835010. Erreurs non bloquantes restantes dans les logs : absence d'icône personnalisée et messages du renderer dummy à la destruction des scènes. Pas de validation sur appareil physique, pas de mesure FPS et vidéo MP4 toujours manquante. Statut : APK de test disponible, en attente de recette utilisateur, partie 2 non autorisée. Commit documentaire sans relancer le build.

## Partie 1 — retour utilisateur sur vidéo 1000001037.mp4
Validation refusée : trop basique, pas amusant, pas de son, qualité native insuffisante selon utilisateur. Analyse visuelle de la capture (environ 25 s) : façades répétitives, HUD encombrant, eau très claire, obstacles répétitifs, arrivée sans mise en scène. Corrections : audio original synthétisé, pièces optionnelles sur trajectoires latérales, HUD et résultat, matériaux, détails de façades, arches, caméra et silhouette, icône. Version 0.1.1. Physique de base conservée ; modèles encore procéduraux. CI et test appareil à confirmer. Pas de passage en partie 2.

## Partie 1 — V0.2.0, retour vidéo 1000001042.mp4
Utilisateur refuse la validation : vitesse faible, éjection du personnage attendue au choc, manque de sensations. Autorisation de poursuivre uniquement la partie 1. Vitesse de départ 15 m/s, croisière 25 m/s, turbo 42 m/s ; parcours étendu longitudinalement à 630 m. Corps rigides distincts et membres articulés par joints, reprise 1,25 s après choc ; particules, lignes de vitesse, caméra, score/combo, bonus saut et passages proches de gondoles, audio rythmé et impact/atterrissage. Obstacles de canal animés latéralement. Tests supplémentaires de vitesse et d'éjection. Pas de raccourci distinct ni nouvelle modélisation commerciale dans ce lot ; à traiter selon recette. CI et appareil à confirmer.

### Recette CI V0.2.0
Run 46341628146, job 141594401860, success. 16 assertions PASS, FAILURES: 0. Descente neutre 21,6 s ; turbo >= 40 m/s ; éjection déclenchée directement dans le test puis reprise vérifiée. APK signé, version 0.2.0, artifact 15342735323, SHA256 4860ad8160d584e3394c232378952324ead8e1a92c1125c421c9d6f761650dc6. 78 messages non bloquants du renderer dummy lors de la libération des meshes. Rendu, audio, ressenti et collisions réelles sur téléphone à valider ; aucune validation de partie 1 ni autorisation partie 2.

## Partie 1 — V0.2.1 : correction visuelle
Retour utilisateur : vitesse V0.2.0 à conserver, personnage trop simple, bâtiments semblant flotter, environnement trop prototypique. Autorisation explicite de corriger la partie 1 uniquement. Nouveau personnage hivernal original avec vêtements, casque, lunettes, sac, bouée détaillée et poignées ; six groupes anatomiques pour préserver l'éjection. Sols latéraux continus, fondations calculées selon la pente sous chaque façade, variations de hauteur, encadrements, volets, balcons, corniches et éclairage de jour. Caméra légèrement rapprochée ; paramètres de vitesse et contrôleur physique conservés. Les matériaux et modèles restent procéduraux, non validés visuellement sur appareil. Tests de régression ajoutés ; nouvelle CI et APK à confirmer. La signature debug étant générée par chaque build, une désinstallation de la version précédente peut être nécessaire. Partie 2 non autorisée.

## Venise 01 — V0.3.0
Référence Git V0.2.1 à 89c7ac0. Le cahier des charges V2 et la capture Android ont été examinés avant modification. La géométrie jouable de 630 m, le moteur Godot 4.3, le renderer Compatibility, les vitesses 15/25/42 m/s, le pilotage et le rig d’éjection sont la base de cette version.
- A : pont avec parapets, pavage, marches visuelles et canal traversant.
- B : place élargie, seuils, devantures, auvents, fontaine, mobilier et trajets de pièces.
- C : arches maçonnées avec intrados, lanternes et lumière localisée avant le tremplin.
- D : quais continus, gondoles animées, ponts, eau avec ondulations et sillage, support visuel du boost flottant.
- E : ruelles avec façades variables, seuils à gradins, lanternes et arbres givrés.
- F : matériau de glace dépendant de la position latérale, éclats de bord et portail d’arrivée.
- Commun : trottoirs en bandes alignées, maillage de collision basé sur les mêmes bandes, fondations ancrées par échantillonnage de l’emprise, regroupement par tronçon, caméra avec volume d’anti-occlusion, HUD compact et profils 30/60 FPS.
- Ressources originales : gondole GLB, géométrie architecturale procédurale, shaders, effets et sons synthétisés. Aucune ressource tierce ou issue de la vidéo dans ce lot.
- Recette locale Godot 4.3 : 32 assertions, zéro échec, descente neutre de 21,6 s, trois boosts et aucune reprise. Mesures graphiques en rendu logiciel et captures de comparaison. Recette de confort, mix audio au haut-parleur, performances et stabilité Android à confirmer sur appareil. Les variantes de trajectoire fonctionnent dans le tracé continu. Les bifurcations distinctes ne font pas partie de cette version.

### Recette et livraison V0.3.0
- Sources du build : [6fe8a30](https://github.com/charuadejsi-del/apk-logiciel/commit/6fe8a30eba9936f8a83178615e81eaca31955834).
- [GitHub Actions 46346165817](https://github.com/charuadejsi-del/apk-logiciel/actions/runs/46346165817) : import Godot 4.3, 32 assertions, export Android, alignement, signature et publication réussis. Le renderer dummy émet toujours des messages de destruction de meshes dans les tests headless.
- [Artefact Android](https://github.com/charuadejsi-del/apk-logiciel/actions/runs/46346165817/artifacts/15344690439). APK de 48 284 579 octets, version 0.3.0 (code 5), min SDK 21, cible 34, ARM64 et ARMv7. Le SHA-256 extrait est `cffbbfb33f61f972974b956217eb165a25406f598fa7c1871f2a018c825eb612`. Archive, signature v1/v2/v3 et alignement revérifiés après téléchargement.
- Aux six points de capture, les compteurs Godot 4.3 Compatibility à 405 × 720 indiquent 114–147 appels de dessin et 47 020–84 912 primitives visibles (448–1 192 appels en V0.2.1). Mesure en rendu logiciel Linux. Le HUD occupe 93 unités sur 1 200 de hauteur en 20:9. Les FPS, l’audio au haut-parleur et l’affichage en présence d’une encoche sont à mesurer sur téléphone.

## Venise 01 — V0.4.0
- Parcours allongé de 630 à 990 m. Les six secteurs sont conservés et élargis selon les besoins de pilotage. Le marché et le quartier historique ont de véritables voies latérales séparées par un terre-plein. Le canal ajoute un radeau optionnel, six gondoles mobiles et des lignes de pièces. La finale combine virages relevés et deux sauts.
- Les vitesses de lancement, de croisière sur piste et de turbo restent respectivement à 15, 25 et 42 m/s. Le réglage de l'eau reste à 26 m/s. La descente neutre enregistrée dure 34,8 s, avec quatre déclenchements principaux et aucune reprise. Les deux turbos optionnels et les trois routes latérales sont testés.
- Écran d'accueil 3D avec introduction animée de 2,25 s et bouton de saut, bouton pour lancer le niveau et compte à rebours de trois secondes. Menus en français et en arabe selon la langue de l'appareil, boutons son et 30/60 FPS. L'icône Android (classique et adaptative) et le démarrage Godot utilisent l'identité Sled Rush.
- Les couleurs, les pictogrammes de l'icône et les placements du parcours sont originaux. Les tests de format, de toucher et de performances sur téléphone physique restent à compléter.
- [GitHub Actions 46348352620](https://github.com/charuadejsi-del/apk-logiciel/actions/runs/46348352620) : 45 assertions réussies et APK signé. Les icônes Android, l'image d'ouverture et la scène de démarrage ont été vérifiées dans l'APK téléchargé. SHA-256 : `105cffa0c481b201d9012604785d62c7bd7f3b72f7724804dc47f1bd9e9d2779`.

## Venise 01 — V0.5.0
- 1 242 m et 44,5 s sur la descente de test sans reprise. Vitesses de départ, croisière et turbo : 15, 25 et 42 m/s. Le canal reste à 26 m/s.
- Deux plans 3D pour l'ouverture, la gondole au niveau de l'eau puis la descente du personnage, avec « Powered by Fares » et un bouton Passer.
- Port avec quai latéral, embarcations, régate facultative, radeau mobile, anneau d'or et turbo de réception. Passage latéral couvert au marché, marches dans le quartier et saut au-dessus d'une véritable coupure dans la piste avant l'arrivée.
- Sept chronos intermédiaires, record local pour les parties sans reprise, fantôme facultatif, trois médailles, quatre défis en rotation et deux couleurs de bouée à débloquer.
- Pièces regroupées en MultiMesh et animées dans le shader, interfaces actualisées à 10 Hz, bateaux éloignés au repos, collisions segmentées. Le profil 30 FPS limite le champ de rendu et coupe les ombres dynamiques.
- Comparaison logicielle Linux/llvmpipe sur les 12 premières secondes à 405 × 720 : au profil 30 FPS, P95 de 81,8 ms en V0.4.0 et 36,2 ms en V0.5.0. Au profil 60 FPS, P95 de 103,4 ms et 89,3 ms. Le téléphone et le blocage signalé par le joueur restent à vérifier en conditions réelles.
