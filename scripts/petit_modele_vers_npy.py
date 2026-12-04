#!/usr/bin/env python3
"""Convertit le petit modele officiel (model.keras, Keras 3) en 6 fichiers .npy.

Le portage natif lit <dossier>/layer_{0,1,2}_{kernel,bias}.npy (MLP 70 -> 750 -> 750 -> 3).
Son script d'origine extrait ces poids avec Keras dans l'image Docker ; ici on lit
directement model.weights.h5 dans l'archive .keras avec h5py : ni Keras, ni TensorFlow, ni Docker.

Usage : petit_modele_vers_npy.py <model.keras> <dossier_sortie>
"""
import io
import json
import sys
import zipfile
from pathlib import Path

import h5py
import numpy as np


def main(argv):
    if len(argv) != 3:
        print(__doc__, file=sys.stderr)
        return 2
    src, out = Path(argv[1]), Path(argv[2])
    out.mkdir(parents=True, exist_ok=True)
    z = zipfile.ZipFile(src)
    cfg = json.loads(z.read("config.json"))
    if cfg["class_name"] != "Sequential":
        raise SystemExit(f"modele inattendu : {cfg['class_name']} (Sequential attendu)")
    denses = [l["config"]["name"] for l in cfg["config"]["layers"] if l["class_name"] == "Dense"]
    autres = [l["class_name"] for l in cfg["config"]["layers"] if l["class_name"] not in ("Dense", "InputLayer")]
    if len(denses) != 3 or autres:
        raise SystemExit(f"architecture inattendue : denses={denses} autres={autres}")
    h = h5py.File(io.BytesIO(z.read("model.weights.h5")), "r")
    precedent = None
    for i, nom in enumerate(denses):
        noyau = np.ascontiguousarray(h[f"layers/{nom}/vars/0"][()], dtype="<f4")
        biais = np.ascontiguousarray(h[f"layers/{nom}/vars/1"][()], dtype="<f4")
        if noyau.ndim != 2 or biais.shape != (noyau.shape[1],):
            raise SystemExit(f"formes incoherentes pour {nom} : {noyau.shape} {biais.shape}")
        if precedent is not None and noyau.shape[0] != precedent:
            raise SystemExit(f"enchainement incoherent a la couche {nom}")
        precedent = noyau.shape[1]
        np.save(out / f"layer_{i}_kernel.npy", noyau)
        np.save(out / f"layer_{i}_bias.npy", biais)
        print(f"  layer_{i} ({nom}) noyau={noyau.shape} biais={biais.shape}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
