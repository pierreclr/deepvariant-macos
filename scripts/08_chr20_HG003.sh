#!/bin/bash
# Etude de cas officielle sur donnees publiques : HG003 35x, chr20 entier (GRCh38), modele WGS 1.10.0.
# Compare ensuite (1) au VCF de reference publie par Google pour la 1.10.0, (2) a la verite GIAB v4.2.1.
. "$(dirname "$0")/00_env.sh"
D="$DVROOT/donnees/chr20"; M="$DVROOT/modeles"; SHARDS="${SHARDS:-6}"; BACKEND="${BACKEND:-metal}"
O="$DVROOT/sorties/${SORTIE:-chr20-HG003-$BACKEND}"; rm -rf "$O"; mkdir -p "$O/tmp"
G="$D/wgs_HG003.deepvariant.1.10.0.google.vcf.gz"
[ -s "$G" ] || curl -sSL -f --retry 3 -o "$G" https://storage.googleapis.com/deepvariant/case-study-outputs/1.10.0/wgs/wgs_HG003.deepvariant.vcf.gz
t0=$(date +%s)
/usr/bin/time -l "$DVROOT/build/bin/deepvariant" run \
  --model_type=WGS \
  --ref="$D/GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta" \
  --reads="$D/HG003.novaseq.pcr-free.35x.dedup.grch38_no_alt.chr20.bam" \
  --regions="chr20" \
  --output_vcf="$O/output.vcf.gz" \
  --checkpoint="$M/wgs.dvw" \
  --small_model_path="$M/wgs_small_weights" \
  --inference_backend="$BACKEND" \
  --intermediate_results_dir="$O/tmp" \
  --num_shards="$SHARDS" ${DV_EXTRA:-} > "$O/run.log" 2>&1 || { echo "ECHEC, voir $O/run.log"; tail -30 "$O/run.log"; exit 1; }
echo "duree totale : $(( $(date +%s) - t0 )) s"; grep -E "^ +[0-9.,]+ real|maximum resident" "$O/run.log" || true
grep -E "Stage [0-9.]+:|make_examples done|call_variants done|postprocess_variants done" "$O/run.log" | sed -E 's/^I[0-9]+ ([0-9:.]+) +[0-9]+ [a-z_.]+:[0-9]+\] /\1  /'
du -sh "$O/tmp" | sed 's/^/intermediaires : /'; [ "${GARDER_TMP:-0}" = 1 ] || rm -rf "$O/tmp"
echo "== concordance avec le VCF publie par Google (1.10.0, chr20)"
/usr/bin/python3 -I "$DVROOT/scripts/concordance_vcf.py" "$G" "$O/output.vcf.gz" chr20 "$O/ecarts_vs_google.tsv" | tee "$O/concordance.tsv"
echo "== verite GIAB v4.2.1 (regions de confiance, chr20) : natif puis Google, meme comparateur simple"
for v in "$O/output.vcf.gz" "$G"; do
  /usr/bin/python3 -I "$DVROOT/scripts/comparer_vcf.py" "$D/HG003_GRCh38_1_22_v4.2.1_benchmark.vcf.gz" "$v" "$D/HG003_GRCh38_1_22_v4.2.1_benchmark_noinconsistent.bed" "chr20:1-64444167" | grep -v ecart
done | tee "$O/verite.tsv"
