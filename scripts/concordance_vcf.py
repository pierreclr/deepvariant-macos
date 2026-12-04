#!/usr/bin/env python3
"""Concordance enregistrement par enregistrement entre deux VCF DeepVariant sur un chromosome.

Sert a comparer le VCF du binaire natif au VCF de reference publie par Google
(gs://deepvariant/case-study-outputs/1.10.0/wgs/wgs_HG003.deepvariant.vcf.gz).
Cle d'un enregistrement : (pos, ref, alt). On compte les enregistrements, les FILTER,
les sites PASS propres a chaque fichier et les genotypes differents sur les PASS communs.

Usage : concordance_vcf.py <reference.vcf.gz> <natif.vcf.gz> <chrom> [ecarts.tsv]
"""
import collections
import gzip
import sys


def lire(p, chrom):
    d = {}
    with gzip.open(p, "rt") as f:
        for l in f:
            if l[0] == "#":
                continue
            c = l.split("\t", 10)
            if c[0] != chrom:
                continue
            gt = c[9].split(":", 1)[0].replace("|", "/")
            d[(int(c[1]), c[3], c[4])] = (c[6], "/".join(sorted(gt.split("/"))))
    return d


def main(argv):
    if len(argv) not in (4, 5):
        print(__doc__, file=sys.stderr)
        return 2
    ref, nat = lire(argv[1], argv[3]), lire(argv[2], argv[3])
    for nom, d in (("reference", ref), ("natif", nat)):
        cpt = collections.Counter(v[0] for v in d.values())
        print(f"{nom}\tenregistrements={len(d)}\t" + "\t".join(f"{k}={n}" for k, n in sorted(cpt.items())))
    pr = {k for k, v in ref.items() if v[0] == "PASS"}
    pn = {k for k, v in nat.items() if v[0] == "PASS"}
    communs = pr & pn
    gtdiff = sorted(k for k in communs if ref[k][1] != nat[k][1])
    print(f"cles communes (tous FILTER)\t{len(set(ref) & set(nat))}")
    print(f"PASS communs\t{len(communs)}")
    print(f"PASS seulement dans la reference\t{len(pr - pn)}")
    print(f"PASS seulement dans le natif\t{len(pn - pr)}")
    print(f"genotype different sur PASS communs\t{len(gtdiff)}")
    print(f"PASS identiques (site + genotype)\t{len(communs) - len(gtdiff)}\tsoit {100.0 * (len(communs) - len(gtdiff)) / max(1, len(pr | pn)):.3f} % de l'union des PASS")
    if len(argv) == 5:
        with open(argv[4], "w") as g:
            g.write("pos\tref\talt\treference\tnatif\n")
            for k in sorted((pr ^ pn) | set(gtdiff)):
                g.write(f"{k[0]}\t{k[1]}\t{k[2]}\t{ref.get(k)}\t{nat.get(k)}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
