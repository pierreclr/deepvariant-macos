#!/usr/bin/env python3
"""Ecrit l'index <fasta>.fai (format samtools faidx) d'un FASTA non compresse a lignes regulieres."""
import sys


def main(chemin):
    entrees, nom, longueur, debut, lb, lo, pos = [], None, 0, 0, 0, 0, 0
    with open(chemin, "rb") as f:
        for ligne in f:
            n = len(ligne)
            if ligne.startswith(b">"):
                if nom is not None:
                    entrees.append((nom, longueur, debut, lb, lo))
                nom, longueur, debut, lb, lo = ligne[1:].split()[0].decode(), 0, pos + n, 0, 0
            else:
                b = len(ligne.rstrip(b"\r\n"))
                if lb == 0:
                    lb, lo = b, n
                longueur += b
            pos += n
    if nom is not None:
        entrees.append((nom, longueur, debut, lb, lo))
    with open(chemin + ".fai", "w") as g:
        for e in entrees:
            g.write("\t".join(str(x) for x in e) + "\n")
    print(f"{len(entrees)} sequences indexees")


if __name__ == "__main__":
    main(sys.argv[1])
