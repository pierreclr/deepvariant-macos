#!/usr/bin/env python3
"""Convertit le SavedModel officiel (TensorBundle) en fichier .dvw, sans TensorFlow.

Enveloppe tools/conversion/extract_weights.py du portage (inchange). Ce script d'origine
importe des liaisons Python generees par protoc (« tensorflow.core.protobuf.tensor_bundle_pb2 »).
Or protoc 34.x genere du code qui exige le paquet Python protobuf 7.x, indisponible pour le
Python 3.9 d'Xcode. On fournit donc ce module a partir d'un jeu de descripteurs
(protoc --descriptor_set_out), charge dynamiquement : cela marche avec n'importe quelle
version du paquet protobuf.

Usage : poids_vers_dvw.py <dossier tools/conversion> <protos.desc> <dossier SavedModel> <sortie.dvw>
"""
import sys
import types
from pathlib import Path

from google.protobuf import descriptor_pb2, descriptor_pool, message_factory


def installer_module_protos(chemin_desc):
    jeu = descriptor_pb2.FileDescriptorSet.FromString(Path(chemin_desc).read_bytes())
    pool = descriptor_pool.DescriptorPool()
    for fichier in jeu.file:  # protoc --include_imports ecrit les fichiers dans l'ordre des dependances
        pool.Add(fichier)
    mod = types.ModuleType("tensorflow.core.protobuf.tensor_bundle_pb2")
    for nom in ("BundleHeaderProto", "BundleEntryProto"):
        setattr(mod, nom, message_factory.GetMessageClass(pool.FindMessageTypeByName("tensorflow." + nom)))
    for nom_paquet in ("tensorflow", "tensorflow.core", "tensorflow.core.protobuf"):
        paquet = types.ModuleType(nom_paquet)
        paquet.__path__ = []
        sys.modules[nom_paquet] = paquet
    sys.modules["tensorflow.core.protobuf.tensor_bundle_pb2"] = mod
    sys.modules["tensorflow.core.protobuf"].tensor_bundle_pb2 = mod


def main(argv):
    if len(argv) != 5:
        print(__doc__, file=sys.stderr)
        return 2
    conv, desc, savedmodel, sortie = argv[1:]
    installer_module_protos(desc)
    sys.path.insert(0, conv)
    import extract_weights  # noqa: E402  (script du portage)

    extract_weights.pack_dvw(Path(savedmodel), Path(sortie))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
