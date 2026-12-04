#!/bin/bash
# Donnees PUBLIQUES du quickstart DeepVariant (NA12878, chr20:10,000,000-10,010,000, hg19).
# Source : https://github.com/google/deepvariant/blob/r1.10/docs/deepvariant-quick-start.md
. "$(dirname "$0")/00_env.sh"
D="$DVROOT/donnees/quickstart"; mkdir -p "$D"
B="https://storage.googleapis.com/deepvariant/quickstart-testdata"
for f in NA12878_S1.chr20.10_10p1mb.bam NA12878_S1.chr20.10_10p1mb.bam.bai \
         test_nist.b37_chr20_100kbp_at_10mb.bed test_nist.b37_chr20_100kbp_at_10mb.vcf.gz test_nist.b37_chr20_100kbp_at_10mb.vcf.gz.tbi \
         ucsc.hg19.chr20.unittest.fasta ucsc.hg19.chr20.unittest.fasta.fai \
         ucsc.hg19.chr20.unittest.fasta.gz ucsc.hg19.chr20.unittest.fasta.gz.fai ucsc.hg19.chr20.unittest.fasta.gz.gzi; do
  [ -s "$D/$f" ] || curl -sSL -f --retry 3 -o "$D/$f" "$B/$f"
done
(cd "$D" && shasum -a 256 * && ls -la)
