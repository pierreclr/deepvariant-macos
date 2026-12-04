# Journal du portage DeepVariant sur macOS arm64

Séance du 04/12/2026. Machine : Apple M5, 10 cœurs, 16 Go, macOS 26.6 (Darwin 25.6.0), Apple clang 21.0.0,
Python 3.9.6 d'Xcode. Ni Homebrew, ni Docker, ni JDK, ni CMake, ni Bazel au départ. Toutes les durées sont
mesurées sur cette machine, compilation limitée à 6 tâches.

## 1. État des lieux de la machine

| Commande | Résultat |
|---|---|
| `java -version`, `/usr/libexec/java_home -V` | « Unable to locate a Java Runtime » |
| `which cmake ninja bazel autoconf pkg-config protoc` | absents |
| `xcrun metal --version` | « missing Metal Toolchain » (composant Xcode non installé) |

Conséquence : **la voie Bazel est fermée**. Bazel se compile depuis son archive « dist » uniquement avec un JDK
déjà présent, et le build officiel de DeepVariant 1.10.0 exige Bazel 6.5.0 (`settings.sh`) plus TensorFlow 2.16.1
compilé depuis les sources. Rien n'a été téléchargé pour cette voie. Ce qu'il faudrait : un JDK
(par exemple Temurin 21 pour macOS aarch64, https://adoptium.net/temurin/releases/, somme SHA-256 publiée à côté
de chaque archive) puis soit l'archive de sources https://github.com/bazelbuild/bazel/releases/download/6.5.0/bazel-6.5.0-dist.zip,
soit le binaire `bazel-6.5.0-darwin-arm64` de la même page (existence vérifiée par requête HEAD, rien téléchargé ;
sommes publiées : dist.zip `fc89da919415289f29e4ff18a5e01270ece9a6fe83cb60967218bac4a3bb3ed2`,
darwin-arm64 `c6b6dc17efcdf13fba484c6fe0b6c3361b888ae7b9573bc25a2dbe8c502448eb`).
D'après le mainteneur (commentaire du 23/11/2026 sur le PR #1085), le build Bazel sur macOS Apple silicon (CPU)
ne sera pris en charge sans correctif qu'à la prochaine version, annoncée pour début 2027 ; sur la 1.10.0 il
demanderait donc en plus des correctifs.

## 2. Voie retenue : le portage natif du PR google/deepvariant#1085

L'état de l'art (voir le rapport) montre un portage natif déjà écrit : PR #1085 (BenjaminDEMAILLE, IPNP-BIPN),
build CMake, inférence Metal, sans Python ni TensorFlow à l'exécution. Le fork macOS le plus étoilé
(Lambda-Biolab/deepvariant-macos-arm64-metal, 7 étoiles, archivé le 29/06/2026) renvoie lui-même vers ce PR et
exige Homebrew + Bazel 5.3.0 + Python 3.10 : inutilisable ici.

Le portage suppose Homebrew (`cmake`, `ninja`, `htslib`, `abseil`, `protobuf`, `re2`, `boost`) et Docker (pour
extraire le petit modèle). Le travail a consisté à lever ces deux dépendances.

## 3. Étapes exécutées

| Étape | Script | Durée mesurée | Résultat |
|---|---|---|---|
| CMake 3.31.6 depuis les sources | `01_cmake.sh` | bootstrap 86 s, make 80 s, install 7 s | `cmake version 3.31.6` ; somme de l'archive identique à celle publiée par Kitware |
| Dépendances | `02_deps.sh` | 101 s au total (xz 11 s, libdeflate 1 s, htslib 7 s, abseil 15 s, protobuf 62 s, re2 2 s, boost : en-têtes seulement) | bibliothèques statiques dans `prefix/` |
| Sources DeepVariant | (dans `03`) | 27 s | clone superficiel de `v1.10.0` (d6b15e2) et de la tête du PR (9dc2a16) ; le clone complet dépassait 1,2 Go et a été abandonné |
| Compilation du portage | `03_build_deepvariant.sh` | 28 s (cible `deepvariant`), 32 s (tout, tests compris) | `build/bin/deepvariant`, Mach-O arm64, 6,9 Mo, lié à Metal, MPSGraph, CoreML |
| Tests unitaires du portage | `ctest --test-dir build -j4` | 3,5 s | 13 / 13 réussis |
| Poids officiels WGS 1.10.0 | `04_modele.sh` | 1,3 s (hors téléchargement, 92 Mo) | `wgs.dvw` : 378 tenseurs, SHA-256 `57fcefea…6479`, **identique** à celle publiée dans le README du portage |
| Quickstart officiel, chr20:10,000,000-10,010,000 | `06_quickstart.sh` | 0,45 s | voir § 5 |
| HG003 chr20 entier, 35x | `08_chr20_HG003.sh` | 343 s | voir § 5 |

## 4. Erreurs rencontrées et corrections

1. **`01_cmake.sh` interrompu (code 127)** après le bootstrap : j'avais modifié le script pendant que bash le
   lisait. Erreur de manipulation, pas du script. Le script a été rendu reprenable.
2. **Édition de liens : `_utf8_range_IsValid` puis symboles abseil manquants.** `find_package(protobuf)` prenait
   le module `FindProtobuf` de CMake, qui ignore les dépendances d'une libprotobuf statique (chez Homebrew elle
   est partagée). Correction : `-DCMAKE_FIND_PACKAGE_PREFER_CONFIG=ON`.
3. **Homebrew codé en dur** dans `cmake/deps.cmake` (`brew --prefix <paquet>`). Correction sans toucher aux
   sources : `scripts/shim/brew`, qui répond toujours par le préfixe local, passé par `-DBREW_EXECUTABLE`.
   `FetchContent` (libssw, googletest) est remplacé par des sources pré-téléchargées et vérifiées.
4. **Liaisons Python des protos** : le code généré par protoc 34.1 exige le paquet Python protobuf 7.x,
   indisponible pour Python 3.9 (pip installe 6.33.6). Correction : `poids_vers_dvw.py` charge un jeu de
   descripteurs (`protoc --descriptor_set_out`) dynamiquement, puis appelle le convertisseur du portage inchangé.
5. **Petit modèle** : le portage l'extrait de l'image Docker et affirme qu'il n'est pas sur GCS. Il y est
   (URL utilisée par le `Dockerfile` officiel : `…/1.10.0/smallmodels/deepvariant.wgs.smallmodel/model.keras`).
   `petit_modele_vers_npy.py` lit le fichier `.keras` avec h5py, sans Keras ni Docker.
6. **Quickstart : 0 candidat** au premier essai. `--regions "chr20:10,000,000-10,010,000"` était découpé sur les
   virgules (« Unknown contig: 000 »). Correctif `patches/0001`.
7. **Seuils de fraction allélique désactivés** en mono-échantillon à la tête du PR (défaut signalé publiquement
   par jarikirma, IPNP-BIPN/deepvariant#7). Vérifié ici sur le quickstart : 118 enregistrements dont 45 RefCall
   sans le correctif, 77 dont 5 RefCall avec ; les 72 PASS sont inchangés. Correctif `patches/0002` (une ligne).
8. **Répertoire temporaire** : le binaire écrit par défaut dans `/tmp/dv_run`. Les scripts imposent
   `--intermediate_results_dir` dans le dossier de travail.
9. **Metal Toolchain absent** : sans effet, les noyaux Metal sont compilés à l'exécution par le système
   (`newLibraryWithSource:`).

## 5. Validation sur données publiques

### Quickstart (NA12878, hg19, modèle WGS)

Sortie : 77 enregistrements (72 PASS, 5 RefCall). Dans le BED de vérité du quickstart, restreint à l'intervalle
appelé : SNP 44 / 44, INDEL 4 / 4, aucun faux positif, génotypes identiques. La documentation officielle annonce
les mêmes totaux de vérité (44 SNP, 4 INDEL, rappel et précision de 1,0) avec hap.py. Sur les 100 kb couverts par
le BAM : SNP 45 / 45, INDEL 4 / 4.

Ce test est très petit : 18 candidats sur 77 seulement passent par le gros modèle (Metal), les autres par le petit modèle.

### HG003, chr20 entier (GRCh38, NovaSeq PCR-free 35x)

Temps : **343 s** au total avec 6 fils (make_examples 213 s, call_variants 128 s, postprocess 1 s) ;
mémoire résidente maximale 2,05 Go ; 12 Go de fichiers intermédiaires (supprimés en fin de script).

Concordance avec le VCF publié par Google pour la 1.10.0
(`gs://deepvariant/case-study-outputs/1.10.0/wgs/wgs_HG003.deepvariant.vcf.gz`, chr20) :

| | Google 1.10.0 | Natif (ce build) |
|---|---:|---:|
| Enregistrements | 207 871 | 208 173 |
| PASS | 105 403 | 105 389 |
| RefCall | 80 380 | 80 691 |
| NoCall | 22 088 | 22 093 |
| PASS propres à ce fichier | 70 | 56 |

16 génotypes diffèrent sur les 105 333 PASS communs ; 105 317 PASS identiques (site et génotype), soit 99,865 %
de l'union. **Le VCF n'est donc pas identique à celui de Google** : 142 sites PASS divergent (0,13 %).

Vérité GIAB v4.2.1, régions de confiance de chr20, même comparateur simple pour les deux fichiers :

| | TP | FN | FP | Rappel | Précision |
|---|---:|---:|---:|---:|---:|
| SNP, natif | 69 928 | 269 | 73 | 0,9962 | 0,9990 |
| SNP, Google | 69 928 | 269 | 73 | 0,9962 | 0,9990 |
| INDEL, natif | 11 231 | 82 | 41 | 0,9928 | 0,9964 |
| INDEL, Google | 11 231 | 82 | 42 | 0,9928 | 0,9963 |

Ces chiffres recoupent exactement ceux publiés par jarikirma pour le même commit avec le même correctif.
Le comparateur n'est pas hap.py : il ne réconcilie pas deux écritures différentes d'un même variant, ce qui
peut compter à tort des FN/FP sur les indels complexes, de la même façon pour les deux fichiers.

## 6. Ce qui n'a pas été fait

- Aucun génome entier, aucun autre modèle que WGS (WES, PacBio, ONT, DeepTrio, DeepSomatic, pangénome).
- Pas de hap.py (dépendances lourdes, non compilé ici).
- Pas de build Bazel officiel (pas de JDK).
- gVCF produit sur le quickstart mais non comparé à une référence.
- Les causes des 142 divergences de PASS avec Google n'ont pas été analysées.

## 7. Essai à blanc (reproductibilité)

Les scripts 01 à 06 ont été rejoués d'un bloc dans un sous-dossier vide (`_essai/`, supprimé ensuite), sans rien
réutiliser de la première passe : archives retéléchargées, sommes vérifiées, tout recompilé.

| Script | Durée |
|---|---:|
| `01_cmake.sh` | 196 s |
| `02_deps.sh` | 148 s |
| `03_build_deepvariant.sh` (clone, correctifs, compilation) | 66 s |
| `04_modele.sh` (téléchargement, venv, conversion) | 20 s |
| `05_donnees_quickstart.sh` | 7 s |
| `06_quickstart.sh` | 1 s |
| **Total, de zéro au VCF du quickstart** | **438 s** |

Résultat : `wgs.dvw` de même somme SHA-256, corps du VCF du quickstart identique octet pour octet à celui de la
première passe, SNP 44 / 44 et INDEL 4 / 4. Le binaire lui-même n'a pas la même somme (chemins absolus de
compilation inclus) : le build n'est pas reproductible au bit près.

## 8. Question annexe : modèle DeepVariant pour Ultima Genomics (UG100)

Lu dans le dépôt public `Ultimagen/healthomics-workflows` (commit 3905fc1 du 29/11/2026, cloné dans
`src/ultima-healthomics-workflows`) et vérifié par requêtes :

- Le workflow `efficient_dv` se décrit comme « a re-write of DeepVariant which is adapted for Ultima Genomics
  data » (`workflows/efficient_dv/efficient_dv.md`). Ce n'est pas le DeepVariant de Google.
- `make_examples` est un exécutable `tool` livré dans l'image `ultimagenomics/make_examples:3.6.1`, avec ses
  propres options (`--cgp-min-count-hmer-indels`, `--add-ins-size-channel`, `--optimal-coverages`…). Aucun dépôt
  de sources correspondant dans l'organisation GitHub Ultimagen.
- `call_variants` est l'image `ultimagenomics/ncv:5.0.0` : moteur TensorRT sur GPU NVIDIA (`--fp16`,
  `--serialized-engine`, `nvidia-smi`).
- Poids : `s3://ultimagen-workflow-resources-us-east-1/deepvariant/model/germline/wgs/v2.0/ultimagen-germline-wgs-solaris2-hg38-regnet-v2.0.gpu-ens.onnx`
  est lisible publiquement en HTTPS (HTTP 200, 41 309 139 octets, SHA-256 `ae380419…23fe`) ; le miroir
  `gs://concordanz/…` répond 403 en anonyme.
- Fichier ONNX inspecté (`modeles/ultima/`) : exporté par PyTorch 2.11.0, entrée `x` de forme
  **(B, 100, 221, 9)** plus une entrée `ensemble_k`, sortie `prob` (B, 3). Le modèle WGS de Google attend
  (100, 221, **7**) et une architecture Inception-v3.
- Aucun fichier de licence dans le dépôt, aucune licence trouvée pour les poids.

Conclusion : les poids existent et sont téléchargeables, mais ils exigent le `make_examples` d'Ultima (9 canaux,
non publié en sources) et une autre architecture. Le portage du DeepVariant standard ne suffit pas pour des
lectures UG100.
