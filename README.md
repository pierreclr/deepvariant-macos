# DeepVariant, native on macOS arm64, without Homebrew or Bazel

Reproducible scripts to build and run [DeepVariant](https://github.com/google/deepvariant) 1.10.0
**natively on Apple silicon**, on a machine that only has Xcode: no Homebrew, no Docker, no Bazel, no JDK,
no conda, no `sudo`. Everything is compiled from source into a local prefix.

**This is not our port.** The native port is the work of Benjamin Demaille (IPNP-BIPN), proposed to Google in
[google/deepvariant#1085](https://github.com/google/deepvariant/pull/1085) (closed without merge): a
C++/Objective-C++ rewrite of `make_examples`, `call_variants` (Metal / MPSGraph) and `postprocess_variants`,
built with CMake, with no Python at run time. Google has announced an official macOS source build for a later
release; when it exists, use that instead.

What this repository adds:

- a build of CMake and of every library from source, so the port compiles without Homebrew
  (a fake `brew` returns the local prefix);
- a conversion of the official WGS weights without TensorFlow or Docker;
- two small fixes to the port, also available as commits in the fork
  [pierreclr/deepvariant, branch `apple-silicon-native-fixes`](https://github.com/pierreclr/deepvariant/tree/apple-silicon-native-fixes);
- validation scripts on public data, with measured numbers.

## Usage

```sh
scripts/01_cmake.sh               # CMake 3.31.6 from source
scripts/02_deps.sh                # xz, libdeflate, htslib 1.18, abseil, protobuf 34.1, re2, boost headers
scripts/03_build_deepvariant.sh   # sources + fixes + binary build/bin/deepvariant
scripts/04_modele.sh              # official WGS 1.10.0 weights -> modeles/wgs.dvw + small model .npy
scripts/05_donnees_quickstart.sh  # public quickstart data
scripts/06_quickstart.sh          # quickstart + comparison with the truth set
scripts/07_donnees_chr20.sh       # HG003 chr20 35x (official case study), 2.2 GB
scripts/08_chr20_HG003.sh         # whole chr20 + concordance with Google's published VCF + GIAB
```

Variables: `J` (build parallelism, default 6), `SHARDS` (`make_examples` threads, default 6),
`BACKEND` (default `metal`).

## Requirements

macOS 14 or later on Apple silicon, Xcode or its command line tools (clang, make, git, python3, curl),
about 10 GB of disk (6 GB of which are optional test data).

## Measured results (Apple M5, 16 GB, 6 threads)

| Step | Time | Result |
|---|---|---|
| CMake from source | 173 s | |
| Libraries from source | 101 s | static libraries in `prefix/` |
| Build of the port, tests included | 32 s | 6.9 MB arm64 binary; 13/13 unit tests |
| Official quickstart (chr20, 10 kb) | 0.45 s | SNP 44/44, INDEL 4/4, no false positive |
| HG003 chr20, 35x | 343 s, 2.05 GB peak memory | see below |

HG003 chr20 against GIAB v4.2.1 (simple comparator, not hap.py), Google's published 1.10.0 VCF vs this build:

| | Google | Native |
|---|---:|---:|
| SNP TP / FN / FP | 69,928 / 269 / 73 | 69,928 / 269 / 73 |
| INDEL TP / FN / FP | 11,231 / 82 / 42 | 11,231 / 82 / 41 |

The output is **not byte-identical** to Google's: 142 PASS sites differ (0.13 %). The cause has not been analysed.

## Low-coverage accuracy: DeepVariant alone vs. imputation (HG002, chr20, ~4.5x)

DeepVariant is built for 30x data. At very low coverage (a ~4.5x "survey" genome), calling variants one sample at a time misses most of them, and imputing from the reads against a reference panel does much better. Measured on a public benchmark so anyone can reproduce it:

- Sample: HG002 (GIAB), Ultima Genomics reads, chr20, GRCh38, down-sampled to ~4.5x.
- Truth: GIAB v4.2.1, biallelic variants in high-confidence regions (71,308 SNPs, 10,543 indels).
- Panel: 1000 Genomes 30x (HG002 is not part of it).
- "Recall" = true variants found with the right genotype; "precision" = non-reference calls that are exactly right.

| Method | SNP recall | SNP precision | Indel recall | Indel precision |
|---|---|---|---|---|
| DeepVariant alone (standard model) | 58.8 % | 90.9 % | 40.7 % | 23.0 % |
| GLIMPSE2 on reads, SNP-only panel | 96.9 % | 99.0 % | not called | not called |
| GLIMPSE2 on reads, SNP + indel panel | 96.9 % | 99.0 % | 89.5 % | 86.8 % |
| DeepVariant likelihoods fed to GLIMPSE2 (SNP panel) | 96.4 % | 98.7 % | not called | not called |

What this says, and what it does not:

- At ~4.5x, imputation from reads beats single-sample calling by a wide margin; feeding DeepVariant's likelihoods to the imputer did not help here.
- Adding indels to the panel costs nothing on SNPs and recovers about nine indels in ten.
- One sample, one chromosome, one sequencing technology: an order of magnitude, not a general benchmark.
- Imputation only finds variants that exist in the panel. Rare variants are out of reach at this depth, whatever the method.

## Fixes applied to the port (`patches/`)

1. `0001-regions-separateur-de-milliers.patch`: `--regions "chr20:10,000,000-10,010,000"` (the syntax of the
   official quickstart) was split on commas and produced no call.
2. `0002-min-fraction-multiplier-defaut-amont.patch`: restores the upstream default
   `vsc_min_fraction_multiplier = 1.0` for single-sample runs. Without it the candidate allele-fraction
   thresholds are disabled (reported by jarikirma in IPNP-BIPN/deepvariant#7).

## Known limits

- Only the germline **WGS** model has been converted and tested here.
- The binary has no pure-CPU inference engine: it needs Metal (Apple GPU).
- htslib is built without libcurl: local files only (no `gs://`, `s3://`, `https://`). CRAM input needs its
  reference to be resolvable by htslib (`REF_PATH` / `REF_CACHE`), or convert to BAM first.
- The port adds about 51,000 lines of third-party code that we compiled and ran as is, apart from the two
  fixes. We have not audited it.
- Not tested: whole genome, other models (WES, PacBio, ONT, DeepTrio, DeepSomatic, pangenome), hap.py.
- This is neither a Google product nor a medical tool.

## Notes

`JOURNAL.md` is the build log, in French: every command, duration, error and fix. Script comments are in
French too. This work was done with Claude (Anthropic) as a coding agent, under human direction.

## Licenses

DeepVariant and the port: BSD-3-Clause. Model weights are not redistributed: they are downloaded from
Google's public bucket and converted locally. The scripts in this repository: BSD-3-Clause (see `LICENSE`).
