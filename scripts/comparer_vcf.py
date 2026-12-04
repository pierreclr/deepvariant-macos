#!/usr/bin/env python3
"""Compare un VCF appele a un VCF de verite dans les regions d'un BED.

Comparaison volontairement simple (pas hap.py, absent ici) : un variant est identifie par
(chrom, pos, ref, alt) apres decoupage des sites multialleliques et rognage des bases
communes ; le genotype est compare comme ensemble non ordonne d'alleles. Seuls les appels
PASS (ou « . ») ayant au moins un allele alternatif dans le genotype sont comptes.
Suffisant pour le petit jeu du quickstart ; ne remplace pas hap.py sur un genome entier
(pas de comparaison par haplotypes des representations differentes d'un meme variant).

Usage : comparer_vcf.py <verite.vcf[.gz]> <appels.vcf[.gz]> <regions.bed> [chrom:debut-fin]
(le 4e argument restreint en plus a l'intervalle reellement appele, comme « hap.py -l »)
"""
import bisect
import gzip
import sys


def ouvrir(p):
    return gzip.open(p, "rt") if p.endswith(".gz") else open(p)


def rogner(pos, ref, alt):
    while len(ref) > 1 and len(alt) > 1 and ref[-1] == alt[-1]:
        ref, alt = ref[:-1], alt[:-1]
    while len(ref) > 1 and len(alt) > 1 and ref[0] == alt[0]:
        ref, alt, pos = ref[1:], alt[1:], pos + 1
    return pos, ref, alt


def indexer(regions):
    """{chrom: (debuts tries, fins)} pour une recherche par dichotomie (BED supposes sans chevauchement)."""
    par = {}
    for ch, d, f in sorted(regions):
        par.setdefault(ch, ([], []))
        par[ch][0].append(d)
        par[ch][1].append(f)
    return par


def dans(idx, chrom, pos0):
    if chrom not in idx:
        return False
    debuts, fins = idx[chrom]
    i = bisect.bisect_right(debuts, pos0) - 1
    return i >= 0 and pos0 < fins[i]


def lire(p, regions):
    """Renvoie {(chrom,pos,ref,alt): nombre de copies dans le genotype}."""
    out = {}
    for ligne in ouvrir(p):
        if ligne.startswith("#"):
            continue
        c = ligne.rstrip("\n").split("\t")
        chrom, pos, ref, alts, filt = c[0], int(c[1]), c[3], c[4].split(","), c[6]
        if filt not in ("PASS", "."):
            continue
        if not dans(regions, chrom, pos - 1):
            continue
        gt = c[9].split(":")[0].replace("|", "/").split("/")
        for i, alt in enumerate(alts, start=1):
            n = sum(1 for a in gt if a == str(i))
            if n == 0 or alt in ("*", "<*>", "<NON_REF>"):
                continue
            out[(chrom,) + rogner(pos, ref, alt)] = n
    return out


def main(argv):
    if len(argv) not in (4, 5):
        print(__doc__, file=sys.stderr)
        return 2
    regions = []
    for l in open(argv[3]):
        if l.strip() and not l.startswith(("#", "track", "browser")):
            ch, d, f = l.split()[:3]
            regions.append((ch, int(d), int(f)))
    if len(argv) == 5:  # intersection avec l'intervalle appele (1-base, inclus)
        ch0, plage = argv[4].replace(",", "").split(":")
        d0, f0 = (int(x) for x in plage.split("-"))
        regions = [(ch, max(d, d0 - 1), min(f, f0)) for (ch, d, f) in regions if ch == ch0 and max(d, d0 - 1) < min(f, f0)]
    idx = indexer(regions)
    verite, appels = lire(argv[1], idx), lire(argv[2], idx)
    print("type\tverite\tappels\tTP\tFN\tFP\tgenotype_different\trappel\tprecision")
    for nom, est in (("SNP", lambda k: len(k[2]) == 1 and len(k[3]) == 1),
                     ("INDEL", lambda k: not (len(k[2]) == 1 and len(k[3]) == 1))):
        v = {k: n for k, n in verite.items() if est(k)}
        a = {k: n for k, n in appels.items() if est(k)}
        communs = set(v) & set(a)
        tp = sum(1 for k in communs if v[k] == a[k])
        gtdiff = len(communs) - tp
        fn, fp = len(v) - tp, len(a) - tp
        rap = tp / len(v) if v else float("nan")
        prec = tp / len(a) if a else float("nan")
        print(f"{nom}\t{len(v)}\t{len(a)}\t{tp}\t{fn}\t{fp}\t{gtdiff}\t{rap:.4f}\t{prec:.4f}")
        ecarts = sorted(set(v) ^ set(a)) + sorted(k for k in communs if v[k] != a[k])
        for k in ecarts[:40]:
            print(f"  ecart {nom} {k} verite={v.get(k)} appel={a.get(k)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
