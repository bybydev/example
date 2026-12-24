# YouTube Publish Metadata

## Recommended Title

FlashAttention Explained — How to Compute Attention Without Storing the Matrix

### Alternative A/B Title Ideas

- B — How FlashAttention Did More Math and Finished Faster
- C — Where Did the Attention Matrix Go? Online Softmax by Hand

## Thumbnails

- A · thumbnail.png · Flash Attention Explained beside a highlighted grid tile and lightning bolt.
- B · thumbnail-b.png · “More math. Faster?” above the A100 runtime comparison in milliseconds.
- C · thumbnail-c.png · “Where’s the matrix?” above one bright row and disappearing grid outlines.

## Description

```text
How did FlashAttention do more arithmetic and still finish in 7.3 milliseconds instead of 41.7? In one A100 experiment, the key was how often the GPU had to move data.

Follow one attention row through a GPU, then work through online softmax with just three values. Watch what happens when the biggest score arrives last, why two running sums have to change together, and how training can save time by recomputing probabilities.

The timings come from Figure 2 of the original FlashAttention paper, with batch size 64, 16 heads, head dimension 64 and sequence length 1,024. Other workloads can see different speedups.

Chapters
00:00 The faster calculation
00:30 What one row costs
01:27 Where the data travels
02:21 Online softmax by hand
03:58 Why extra work can win
04:44 What stays quadratic

Further reading
FlashAttention — https://arxiv.org/pdf/2205.14135
Online normalizer calculation for softmax — https://arxiv.org/abs/1805.02867
FlashAttention-2 — https://arxiv.org/pdf/2307.08691
Authors’ code — https://github.com/Dao-AILab/flash-attention

#FlashAttention #Transformers #DeepLearning
```

## Tags

FlashAttention, FlashAttention 2, attention mechanism, transformers, softmax, online softmax, GPU memory, GPU programming, deep learning, machine learning, self attention, transformer architecture, GPU optimization, tiling, HBM, PyTorch, Spokio Studio

## Pinned Comment

Try changing the last value from 12 to 20 while keeping all three scores the same. What output do you get, and which running total changes? Show your calculation below.
