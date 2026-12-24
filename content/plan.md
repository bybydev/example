# FlashAttention Explained

Auto mode • locked plan

Open on an apparent contradiction. Figure 2 of the original paper reports more arithmetic and a shorter runtime. Follow a single attention row to explain how tiling and online softmax eliminate full intermediate matrices in GPU main memory. Dense pairwise work still grows quadratically.

For programmers who know vectors and weighted averages. Introduce queries, keys, values and stable softmax visually. Use a calm lab-demo voice. Budget about 1,000 words or 5:43 at 175 wpm, plus pauses and the configured sting.

| Chapter | Words | Time | Purpose |
| --- | ---: | ---: | --- |
| 01-hook | 95 | 0:33 | Race two implementations on one A100 |
| 02-row | 200 | 1:09 | Build a row and price a full grid |
| 03-tiles | 190 | 1:05 | Follow memory transfers and expose the denominator problem |
| 04-merge | 300 | 1:43 | Hand trace a larger maximum and divide once |
| 05-payoff | 145 | 0:50 | Recompute during training and revisit the benchmark |
| 06-outro | 70 | 0:24 | Recap and separate Spokio Studio invitation |

Use a cyan grid with an amber active tile. Turn a row into a running ledger, then compare paired bars. For a single unmasked head, 8192² × 2 bytes = 128 MiB per dense array. Draw scalar values 2, 6, 12 with scores 0, 0, ln 2 so the final weights are ¼, ¼, ½. Use the query-outer schedule from FlashAttention-2. Skip warp scheduling, sparse variants, decoding caches and cross-generation speed claims.

## Evidence

- [FlashAttention, theorem 1 and figure 2](https://arxiv.org/pdf/2205.14135) — standard vs FlashAttention on A100, batch 64, 16 heads, width 64, sequence 1024. 66.6 vs 75.2 GFLOPs, 40.3 vs 4.4 GB read/written, 41.7 vs 7.3 ms. Historical experiment only.
- [Online normalizer calculation for softmax](https://arxiv.org/abs/1805.02867) — running maximum and denominator.
- [FlashAttention-2, algorithm 1](https://arxiv.org/pdf/2307.08691) — keep an unnormalized output until the last tile.
- [Authors’ implementation](https://github.com/Dao-AILab/flash-attention) — numerical tolerance checks.

Default voice. Restore Flash Attention → FlashAttention, soft max → softmax, G P U → GPU, A one hundred → A100, spoken measurements → digits with units.
