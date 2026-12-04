#!/bin/bash
# Quickstart public de DeepVariant (NA12878, chr20:10,000,000-10,010,000, modele WGS 1.10.0)
# avec le binaire natif, puis comparaison au VCF de verite du quickstart dans son BED.
# Variables : BACKEND (metal par defaut), SHARDS (1 comme dans la doc), SORTIE (nom du dossier).
. "$(dirname "$0")/00_env.sh"
D="$DVROOT/donnees/quickstart"; M="$DVROOT/modeles"
BACKEND="${BACKEND:-metal}"; SHARDS="${SHARDS:-6}"   # fils de make_examples ; 6 au plus sur cette machine partagee (--num_shards=1 = detection automatique)
REGION="${REGION:-chr20:10,000,000-10,010,000}"   # la doc officielle ; le BAM couvre chr20:10,000,000-10,100,000
O="$DVROOT/sorties/${SORTIE:-quickstart-$BACKEND}"; rm -rf "$O"; mkdir -p "$O/tmp"
t0=$(date +%s)
/usr/bin/time -l "$DVROOT/build/bin/deepvariant" run \
  --model_type=WGS \
  --ref="$D/ucsc.hg19.chr20.unittest.fasta" \
  --reads="$D/NA12878_S1.chr20.10_10p1mb.bam" \
  --regions="$REGION" \
  --output_vcf="$O/output.vcf.gz" \
  --output_gvcf="$O/output.g.vcf.gz" \
  --checkpoint="$M/wgs.dvw" \
  --small_model_path="$M/wgs_small_weights" \
  --inference_backend="$BACKEND" \
  --intermediate_results_dir="$O/tmp" \
  --num_shards="$SHARDS" ${DV_EXTRA:-} > "$O/run.log" 2>&1 || { echo "ECHEC, voir $O/run.log"; tail -30 "$O/run.log"; exit 1; }
echo "duree totale : $(( $(date +%s) - t0 )) s"; grep -E "^ +[0-9.,]+ real|maximum resident" "$O/run.log" || true
grep -E "make_examples done|call_variants done|postprocess_variants done|backend=" "$O/run.log" | sed "s/^.*\] //"
echo "== comparaison a la verite du quickstart (dans le BED)"
/usr/bin/python3 -I "$DVROOT/scripts/comparer_vcf.py" "$D/test_nist.b37_chr20_100kbp_at_10mb.vcf.gz" "$O/output.vcf.gz" "$D/test_nist.b37_chr20_100kbp_at_10mb.bed" "$REGION" | tee "$O/comparaison.tsv"
