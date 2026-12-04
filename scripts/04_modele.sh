#!/bin/bash
# Telecharge les poids officiels du modele WGS 1.10.0 (donnees, pas d'executable)
# depuis le bucket public de Google et les convertit, SANS TensorFlow, dans les
# formats lus par le binaire natif :
#   modeles/wgs.dvw                 : gros modele Inception-v3 (TensorBundle -> .dvw)
#   modeles/wgs_small_weights/*.npy : petit modele (model.keras -> 6 fichiers .npy)
# Prerequis : 02_deps.sh (protoc) ; Python 3 d'Xcode ; paquets PyPI numpy, protobuf, h5py dans un venv local.
. "$(dirname "$0")/00_env.sh"
PORT="$SRC/deepvariant-pr1085"; CONV="$PORT/tools/conversion"
M="$DVROOT/modeles"; SM="$M/savedmodel-wgs"; V="${DV_VERSION:-1.10.0}"
BASE="https://storage.googleapis.com/deepvariant/models/DeepVariant/$V"
mkdir -p "$SM/variables" "$M/wgs_small_weights"

echo "== telechargement du SavedModel WGS $V"
for f in saved_model.pb fingerprint.pb model.example_info.json variables/variables.index variables/variables.data-00000-of-00001; do
  [ -s "$SM/$f" ] || curl -sSL -f --retry 3 -o "$SM/$f" "$BASE/savedmodels/deepvariant.wgs.savedmodel/$f"
done
[ -s "$M/wgs.smallmodel.keras" ] || curl -sSL -f --retry 3 -o "$M/wgs.smallmodel.keras" "$BASE/smallmodels/deepvariant.wgs.smallmodel/model.keras"
(cd "$M" && shasum -a 256 savedmodel-wgs/saved_model.pb savedmodel-wgs/variables/variables.index savedmodel-wgs/variables/variables.data-00000-of-00001 wgs.smallmodel.keras)

echo "== venv Python (numpy, protobuf, h5py depuis PyPI)"
VENV="$DVROOT/venv"
[ -x "$VENV/bin/python" ] || /usr/bin/python3 -m venv "$VENV"
"$VENV/bin/python" -m pip install --quiet --disable-pip-version-check 'numpy<2' protobuf h5py
"$VENV/bin/python" -m pip list --disable-pip-version-check 2>/dev/null | grep -iE "^(numpy|protobuf|h5py) "

echo "== descripteurs des protos TensorFlow fournis par le portage (schemas seulement, pas de TensorFlow)"
DESC="$M/tf_protos.desc"
(cd "$CONV/Protos" && "$PRE/bin/protoc" --include_imports --descriptor_set_out="$DESC" --proto_path=. tensorflow/core/protobuf/tensor_bundle.proto)

echo "== gros modele -> .dvw"
"$VENV/bin/python" "$(dirname "$0")/poids_vers_dvw.py" "$CONV" "$DESC" "$SM" "$M/wgs.dvw"
cp "$SM/model.example_info.json" "$M/wgs.example_info.json"
echo "== petit modele -> .npy"
"$VENV/bin/python" "$(dirname "$0")/petit_modele_vers_npy.py" "$M/wgs.smallmodel.keras" "$M/wgs_small_weights"
(cd "$M" && shasum -a 256 wgs.dvw wgs_small_weights/*.npy)
