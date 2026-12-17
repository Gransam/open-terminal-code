# Open Terminal Code

Image Docker personnalisee pour le terminal **Code** d'Open WebUI, construite automatiquement sur GitHub.

**Image a utiliser :** `ghcr.io/gransam/open-terminal-code:latest`

## Contenu

La base est l'image complete officielle `ghcr.io/open-webui/open-terminal:latest` : Python, Node.js, Chromium, outils de compilation, Git, LibreOffice, FFmpeg, etc.

Outils ajoutes et partages entre toutes les instances :

| Famille | Paquets |
| --- | --- |
| Linux / DevOps | `ripgrep` (`rg`), `fd-find` (alias `fd`), `shellcheck`, `shfmt`, `git-lfs`, `yq` (Mike Farah v4), `jq` |
| Python | `pytest`, `pytest-cov`, `pytest-asyncio`, `httpx`, `playwright`, `ruff`, `yamllint` |
| Node.js | `typescript`, `tsx`, `playwright`, `eslint`, `prettier`, `html-validate` |
| Bases de donnees | `psql` (client PostgreSQL), `redis-cli` (client Redis) |
| Documents et images | `tesseract` (OCR anglais/francais), `exiftool` |
| PowerShell | `pwsh` (PowerShell 7), `Pester`, `PSScriptAnalyzer` |
| Creation et rendu 3D | `blender` (binaire officiel, Cycles CPU, OpenImageDenoise, API `bpy`), `trimesh` (Python du terminal) |
| Graphismes | `mesa-vulkan-drivers`, `vulkan-tools`, WebGPU logiciel SwiftShader, diagnostics GPU |
| Jeux et simulations | `godot` (GDScript, headless, export Web monothread) |

Deux usages coexistent : le Chromium systeme `/usr/bin/chromium` reste disponible (notamment pour Browser), et les navigateurs Chromium officiels attendus par **Playwright Python et Node.js** sont telecharges **une fois pendant la construction de l'image** dans `/opt/playwright-browsers` (`PLAYWRIGHT_BROWSERS_PATH`). Cela inclut Chromium et son headless shell. Les conteneurs reutilisent les couches de l'image Docker : `chromium.launch(headless=True)` fonctionne normalement **sans `executable_path` ni installation supplementaire**. Si un projet installe une autre version de Playwright exigeant une revision differente, celle-ci peut toutefois necessiter une installation adaptee.

Pour tester PowerShell : `pwsh -NoProfile -Command '$PSVersionTable.PSVersion'`, `Invoke-Pester ./tests`, `Invoke-ScriptAnalyzer ./script.ps1`. PowerShell s'execute sous **Linux** : les modules propres a Windows, le Registre et les cmdlets Windows ne sont pas disponibles ici.

## Decouverte des outils

`list-tools` affiche un resume par famille des commandes et bibliotheques detectees, sans lancer Blender, Chromium ou les autres logiciels lourds. Les versions Python et npm proviennent des metadonnees installees ; la version Blender officielle est enregistree lors de son installation. Le resume n'affiche que les outils detectes, pas une promesse de fonctionnalites.

```bash
list-tools              # resume par famille et capacites configurees
list-tools godot        # capacites et exemples pour Godot
list-tools blender      # capacites et exemples pour Blender
list-tools --capabilities # registre seul, avec indications d'utilisation
list-tools --all        # commandes du PATH, paquets Python/npm globaux et Debian
list-tools --json       # resume JSON pour les agents
list-tools --all --json # inventaire detaille JSON
```

L'inventaire est local, sans acces reseau ni installation de paquets. Il reflecte le PATH et l'environnement Python courant, les paquets npm globaux et, avec `--all`, les paquets Debian installes. Les environnements virtuels ou dependances locales d'un autre projet, modules PowerShell et outils natifs d'Open WebUI ne sont pas inventories exhaustivement. La presence d'un outil ne garantit pas son bon fonctionnement : utiliser les tests ou commandes adaptes si besoin.

Le registre extensible `/etc/open-terminal/capabilities.d/*.json` est genere au build par `scripts/register-capabilities` apres les tests correspondants. Il expose initialement Blender, Godot, Playwright et PowerShell : versions detectees, chemins, ressources preinstallees, conseils d'utilisation et tests executes. Il est lu automatiquement par `list-tools` : un nouveau manifeste de schema 1 ne demande aucune modification du lecteur.

Les statuts `available` et `needs_check` correspondent a des controles locaux (fichiers, droits, chemins, versions de paquets, variables). `build-tested` indique un test reussi lors de la construction dont les prerequis sont toujours presents ; il ne signifie pas que le test a ete relance ni que les fichiers ont ete reverifies par hash. Les fonctionnalites non couvertes ne sont pas inventoriees automatiquement. Aucun moteur ni navigateur n'est lance par `list-tools`, et aucun telechargement n'est effectue.

Le build verifie les capacites et la consultation ciblee en utilisateur non-root. Le contexte des modeles recommande de reutiliser les ressources installees, de verifier les types de fichiers, de borner les sorties de commandes et de travailler progressivement. Ces consignes ne sont pas une limitation technique des sorties du terminal.

## Chromium et instructions automatiques pour les modeles IA

L'image configure deux descriptions **courtes** (`OPEN_TERMINAL_INFO` et `OPEN_TERMINAL_EXECUTE_DESCRIPTION`) : elles encouragent la decouverte des commandes et bibliotheques a la demande plutot que de figer un inventaire d'outils dans le prompt. Le modele choisit librement sa methode.

La commande `capture-web` pilote le Chromium Debian deja installe, sans telecharger un autre navigateur :

```bash
capture-web https://www.google.fr screenshots/google.png --width 1280 --height 800
```

Pour creer un screenshot avec Playwright Python ou Node.js, laisser Playwright choisir son navigateur preinstalle : aucune option `executable_path` ou `executablePath` n'est requise. Browser et Playwright restent tous deux disponibles, sans hierarchie imposee.

Une capture sauvegardee sur disque est distincte d'une image transmise en entree visuelle au modele. Le modele doit recevoir les pixels dans la reponse d'un outil compatible vision pour faire une vraie analyse visuelle.


### Live Preview et tests web automatiques

Pour rendre les ports visibles sous **Browser > Ports** dans Open WebUI, l'agent doit lancer un serveur web par `run_command` **au premier plan**, sans `&`, `nohup`, `setsid` ni `disown`. Open Terminal suit le processus de la commande. L'agent peut utiliser `get_process_status` pour l'interroger et `kill_process` pour l'arreter. Un serveur detache avec `PPID=1` peut rester accessible sur localhost mais ne plus apparaitre dans la liste des ports.

L'outil additionnel `check-web` teste une page reelle avec le Chromium systeme, sans telecharger de navigateur supplementaire :

```bash
check-web http://127.0.0.1:8080 --output-dir screenshots/audit
# Tests optionnels d'interactions reelles :
check-web http://127.0.0.1:8080 --hover "tbody tr:first-child" --click-mobile ".menu-toggle"
```

Il genere `desktop.png`, `tablet.png`, `mobile.png` et `report.json`. Il teste notamment les codes HTTP, les exceptions JavaScript et le debordement horizontal (`scrollWidth > clientWidth`). Il peut capturer un etat apres survol ou clic. Exit code non nul si un probleme detecte est bloquant ; les erreurs console restent signalees dans le rapport pour permettre l'analyse (elles ne sont pas toutes fatales). Les tests sont une **aide**, pas une garantie de qualite visuelle ou fonctionnelle ; l'agent reste libre d'ecrire des tests Playwright complets adaptes au projet.

**Vision :** pour analyser les captures en pixels, employer `read_file`. `display_file` sert uniquement a les montrer a l'utilisateur.

**Philosophie :** aucun ordre de preference entre les outils Browser integres et Playwright. Browser permet d'interagir avec les onglets Open WebUI ; Playwright permet des automatisations et tests plus approfondis. Le modele explore les capacites installees et choisit librement. Le build execute `smoke-browser` **en tant que l'utilisateur non-root**, qui lance le Chromium Playwright preinstalle via Python et Node.js **sans chemin explicite et sans acces reseau**.

## Capacites graphiques et GPU optionnel

`list-tools graphics` affiche le profil logiciel valide au build et les noeuds DRM exposes, sans lancer de navigateur. Les permissions ne garantissent pas un acces effectif ni un rendu materiel.

```bash
list-tools graphics
smoke-webgpu                 # calcul WGSL, rendu hors ecran et pixels du canvas
check-gpu                    # acces DRM, enumeration Vulkan, identification WebGL
check-gpu --webgpu both      # profils logiciel et materiel, tests locaux
check-gpu --eevee            # rendu Blender optionnel
```

Le build valide WebGPU logiciel avec Chromium Playwright complet (`channel="chromium"`), SwiftShader et composition Vulkan, sans GPU physique ni serveur d'affichage. Les options exactes sont dans `smoke-webgpu` (PROFILES). Elles sont reservees aux tests locaux de confiance, jamais imposees au navigateur global. Aucun Xvfb supplementaire ni service permanent n'est installe.

Le rendu WebGL ou EEVEE peut exploiter un GPU Mesa accessible. Le rendu WebGPU materiel depend du pilote et de Chromium : l'initialisation d'un adaptateur ne suffit pas a valider le canvas. Utiliser le profil logiciel si le test materiel echoue. La disponibilite et les performances de l'acceleration materielle ne sont pas garanties par le build.

Pour exposer un GPU DRM dans Docker, l'administrateur doit autoriser le peripherique via `--device` et le groupe approprie via `--group-add`. Exemple de diagnostic depuis un hote Docker ayant un render node accessible :

```bash
docker run --rm --device /dev/dri/renderD128 \
  --group-add "$(stat -c '%g' /dev/dri/renderD128)" \
  --entrypoint check-gpu ghcr.io/gransam/open-terminal-code:latest
```

Le passage du GPU aux instances dynamiques depend de l'orchestrateur ; cette image ne modifie pas son isolation ni ses permissions. Ne pas utiliser de conteneur privilegie pour contourner cette restriction.

## Creation et rendu 3D headless

Blender est installe depuis les archives Linux x64 officielles de la Blender Foundation, avec Cycles, OpenImageDenoise et son propre Python (`bpy`, NumPy). Le paquet Blender Debian n'est plus utilise. Aucun GPU, serveur MCP ou bureau graphique supplementaire n'est necessaire pour le rendu CPU. `trimesh` permet d'inspecter les maillages et fichiers 3D depuis le Python habituel du terminal, sans lancer Blender.

Lors de chaque reconstruction, `scripts/install-blender` recherche la derniere version stable disponible sur [download.blender.org/release/](https://download.blender.org/release/), toutes branches confondues (y compris les nouvelles versions majeures). Les Alpha, Beta et RC sont exclus. L'archive est verifiee avec le SHA-256 officiel avant extraction dans `/opt/blender`, puis supprimee. La commande `blender` est disponible dans le PATH. Il n'y a pas de telechargement au demarrage des conversations.

Pour figer exceptionnellement une version ou revenir a une version compatible, utiliser l'argument Docker `--build-arg BLENDER_VERSION=x.y.z` (par defaut : `latest`). Une nouvelle version majeure peut modifier les API et les formats de fichiers : le test du build protege les fonctions essentielles, pas tous les projets Blender existants. Un build en echec ne publie pas une nouvelle image.

Pour executer un script Blender dans le workspace :

```bash
blender --background --factory-startup --threads 2 --python-exit-code 1 --python scene.py
```

Le script `scene.py` utilise `import bpy` (dans Blender, pas dans le Python systeme). Pour les rendus, choisir `scene.render.engine = "CYCLES"`, `scene.cycles.device = "CPU"`, activer le denoising (`scene.cycles.use_denoising = True`, `scene.cycles.denoiser = "OPENIMAGEDENOISE"`, `scene.cycles.denoising_use_gpu = False`), et conserver un nombre de threads raisonnable (`scene.render.threads_mode = "FIXED"`, `scene.render.threads = 2`).

Sur le LXC Coolify de 3 vCPU et 8 Go de RAM partages, commencer par des apercus de 512 x 512 pixels, 16 a 32 echantillons avec denoising, puis augmenter seulement si necessaire. Eviter plusieurs rendus simultanes et les animations lourdes. Ces reglages sont indicatifs, pas des limites imposees par l'image ; les limites globales CPU/RAM doivent etre gerees par l'orchestrateur si necessaire.

Les fichiers PNG peuvent etre analyses avec `read_file` (modele compatible vision) et presentes avec `display_file`. Blender peut aussi exporter en GLB pour une visualisation web ou generer des sequences d'images a assembler avec FFmpeg, deja disponible.

Le test `smoke-blender` est execute au build en utilisateur non-root, sans DISPLAY ni WAYLAND_DISPLAY. Il realise un petit rendu Cycles CPU avec OpenImageDenoise active sur CPU, exporte le cube de la scene d'usine en GLB, puis verifie le PNG et charge le maillage avec Trimesh. Il utilise un repertoire temporaire nettoye automatiquement et impose un timeout au processus Blender. Il est aussi executable manuellement :

```bash
smoke-blender
```

## Godot : jeux et simulations headless

La version de production est verrouillee dans [config/godot-production.json](config/godot-production.json) : version exacte du moteur et empreintes SHA-256 des deux archives officielles. Les builds hebdomadaires ne changent jamais cette version. Seuls les templates Web monothread (debug/release) sont conserves ; pas de .NET ni de SDK supplementaire. Le mode autonome de Godot conserve les templates dans `/opt/godot/editor_data/export_templates`, meme si le home du terminal est monte comme volume.

Pour creer un jeu, utiliser GDScript, le moteur Compatibility et un preset Web avec `variant/thread_support=false`. Blender fournit les modeles GLB ; Three.js reste disponible via installation locale a la demande. Les shaders proceduraux Blender doivent parfois etre convertis en textures compatibles glTF.

```bash
godot --version
godot --headless --path . --editor --import
mkdir -p build/web
godot --headless --path . --export-release "Web" build/web/index.html
python -m http.server 8080 --bind 0.0.0.0 --directory build/web
```

Le preset "Web" doit exister dans le projet. Lancer le serveur HTTP au premier plan pour Live Preview. Le rendu du jeu est execute dans le navigateur qui l'ouvre ; les tests Chromium sur le serveur consomment en revanche ses ressources.

`smoke-godot` genere un mini-projet temporaire : creation d'un GLB avec Blender, import dans Godot, simulation de gravite/collision, export Web et verification Chromium/Playwright du demarrage et du clavier. Le POC est detruit apres le test. Le build bloque si ces tests echouent. Un test local Chromium ne garantit pas les restrictions de l'iframe/proxy Open WebUI : verifier aussi dans Live Preview.

### Production et POC

| Tag GHCR | Usage |
| --- | --- |
| `:latest` | Production : Godot fige, mise a jour hebdomadaire du reste |
| `:godot-common` | Socle technique commun sans Godot, ne pas utiliser comme terminal normal |
| `:godot-test` | Candidat, construit uniquement a la demande |

Dans Actions > **Test Godot Version** > Run workflow, saisir un tag exact (ex. `4.8-stable` ou un futur `4.9-rc1`). Le candidat reutilise le socle publie `:godot-common` et les empreintes des assets officiels GitHub. Il ne publie jamais `:latest`. Dans Open WebUI, un modele de terminal experimental distinct peut utiliser `ghcr.io/gransam/open-terminal-code:godot-test`.

Promotion **manuelle uniquement** : tester une copie des jeux existants avec le candidat, puis modifier la version et les deux empreintes dans `config/godot-production.json` sur main. Le build normal republie `:latest` uniquement si les tests reussissent. Un POC reussi ne prouve pas l'absence de regressions dans tous les jeux. Conserver les sources de chaque projet et noter la version du moteur utilisee.

## Mises a jour automatiques

Le workflow [Build Open Terminal Code](.github/workflows/build.yml) :

- se declenche automatiquement a chaque modification du Dockerfile, des scripts `scripts/**`, du verrou Godot ou du workflow sur `main` ;
- se declenche chaque **dimanche a 04:00 UTC** pour prendre la derniere image officielle et reconstruire les outils ;
- peut etre lance manuellement dans **Actions > Build Open Terminal Code > Run workflow** ;
- publie le resultat dans GitHub Container Registry (GHCR) sous le tag `:latest` ;
- construit seulement `linux/amd64`, la plateforme du serveur Coolify actuel.

La construction tourne sur un runner GitHub : **aucune compilation sur le disque du LXC Coolify**.

Le premier build peut prendre du temps ; l'image de base pese plusieurs gigaoctets. Une etape libere de l'espace disque du runner GitHub. Si GitHub signale tout de meme un manque d'espace, il faudra ajuster le runner.

## Premiere mise en route

1. Dans **GitHub > Actions**, verifier que **Build Open Terminal Code** passe au vert. Si les Actions sont desactivees, les activer pour ce depot.
2. Dans le profil GitHub **Gransam > Packages**, ouvrir le package `open-terminal-code`. S'il est prive, aller dans ses **Package settings > Change visibility > Public** pour permettre au Docker de Coolify de le telecharger sans authentification.
3. Dans **Open WebUI**, modifier le terminal modele **Code** : **Image** = `ghcr.io/gransam/open-terminal-code:latest` ; conserver **Separate instances = Chat**.
4. Retirer, si elles avaient ete ajoutees dans le modele Code, les variables `OPEN_TERMINAL_PACKAGES`, `OPEN_TERMINAL_PIP_PACKAGES` et `OPEN_TERMINAL_NPM_PACKAGES` faisant doublon avec les paquets de cette image.
5. Tester sur une **nouvelle conversation**. Les instances existantes ne changent pas d'image automatiquement : les rafraichir via Open WebUI / l'orchestrateur si necessaire, en conservant le stockage persistant.

La configuration de Terminals Orchestrator peut laisser `TERMINALS_IMAGE_PULL_POLICY` non defini : dans ce cas, les images portant le tag `:latest` sont verifiees au demarrage. Le mode `Always` est egalement possible.

## Ajouter un outil

Modifier le `Dockerfile` (APT, Python ou npm), puis enregistrer les changements sur la branche `main`. GitHub Actions reconstruit et publie automatiquement la nouvelle image.

**Attention :** une nouvelle image ne change pas les conteneurs deja en cours d'execution. Une reconstruction peut aussi faire coexister momentanement plusieurs versions de l'image sur le serveur Docker.

Documentation officielle : [Open Terminal](https://github.com/open-webui/open-terminal) · [Images personnalisees pour Terminals](https://docs.openwebui.com/features/open-terminal/terminals/orchestration/custom-images/).
