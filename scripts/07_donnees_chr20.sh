#!/bin/bash
# Donnees PUBLIQUES de l'etude de cas officielle DeepVariant (docs/deepvariant-case-study.md) :
# HG003 (GIAB, consentement public), NovaSeq PCR-free 35x, chr20, GRCh38 ; verite GIAB v4.2.1.
# Environ 2,2 Go telecharges, 3,1 Go de reference une fois decompressee.
. "$(dirname "$0")/00_env.sh"
D="$DVROOT/donnees/chr20"; mkdir -p "$D"
B="https://storage.googleapis.com/deepvariant/case-study-testdata"
for f in HG003.novaseq.pcr-free.35x.dedup.grch38_no_alt.chr20.bam HG003.novaseq.pcr-free.35x.dedup.grch38_no_alt.chr20.bam.bai \
         GCA_000001405.15_GRCh38_no_alt_analysis_set.fna.gz \
         HG003_GRCh38_1_22_v4.2.1_benchmark.vcf.gz HG003_GRCh38_1_22_v4.2.1_benchmark.vcf.gz.tbi \
         HG003_GRCh38_1_22_v4.2.1_benchmark_noinconsistent.bed; do
  [ -s "$D/$f" ] || curl -sSL -f --retry 3 -C - -o "$D/$f" "$B/$f"
done
R="$D/GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta"
[ -s "$R" ] || { gunzip -c "$D/GCA_000001405.15_GRCh38_no_alt_analysis_set.fna.gz" > "$R.part" && mv "$R.part" "$R"; }
# Index .fai ecrit en Python (pas de samtools ici) : nom, longueur, decalage, bases/ligne, octets/ligne.
[ -s "$R.fai" ] || /usr/bin/python3 -I "$DVROOT/scripts/faidx.py" "$R"
(cd "$D" && shasum -a 256 *.bam *.gz *.bed && ls -la)
