# FlashAttention Explained

### Per-Chapter Word Budget Summary

| Chapter | ID | Paragraphs | Words | Time at 175 wpm |
| --- | --- | --- | ---: | ---: |
| The faster calculation | `01-hook` | 1–2 | 90 | 31s |
| What one row costs | `02-row` | 3–5 | 188 | 64s |
| Where the data travels | `03-tiles` | 6–8 | 182 | 62s |
| Online softmax by hand | `04-merge` | 9–13 | 323 | 111s |
| Why extra work can win | `05-payoff` | 14–15 | 136 | 47s |
| What stays quadratic | `06-outro` | 16–17 | 94 | 32s |

## Chapter 01 — The faster calculation (`01-hook`, paragraphs: 1–2)

### Paragraph 1 — A surprising race *(Full-Canvas Diagram)*
- **Voiceover:** *"Which would you expect to finish first, a calculation or a version that does extra work? In one experiment from the original Flash Attention paper, the version with more arithmetic finished in just over seven milliseconds. The other took almost forty two."*
- **Visuals & Choreography:** Pair runners on a baseline in cyan. On "experiment" grow operation bars in amber. On "arithmetic" swap to timed bars.
- **Motion & cueFrame cues:** On "experiment" → click-subtle. On "arithmetic" → reframe. On "finished" → emerald emphasis.

### Paragraph 2 — The missing square *(Spacious Thesis)*
- **Voiceover:** *"Both ran on the same graphics processor. The difference was how much data they moved through memory. Flash Attention avoids storing a giant square of numbers. So how does it use every number in that grid to compute a weighted average, even after throwing most of them away?"*
- **Visuals & Choreography:** Hold the two times in cyan. On "memory" trace amber transfers in amber. On "square" shrink grid to one row.
- **Motion & cueFrame cues:** On "memory" → click-subtle. On "square" → reframe. On "average" → emerald emphasis.

> **Brand sting** — after `01-hook` · 2.0s · bass

## Chapter 02 — What one row costs (`02-row`, paragraphs: 3–5)

### Paragraph 3 — A single query *(Full-Canvas Diagram)*
- **Voiceover:** *"Imagine reading the sentence, the cat curled up because it was tired. When the model reaches the word it, which earlier words might help explain what it means? One attention head takes a vector called a query for that position and compares it with keys from the available positions. A dot product measures each match. After scaling, those scores form one row."*
- **Visuals & Choreography:** Center a query in cyan. On "keys" fan out keys in amber. On "dot" collect a score strip.
- **Motion & cueFrame cues:** On "keys" → click-subtle. On "dot" → reframe. On "scores" → emerald emphasis.

### Paragraph 4 — Mixing values *(Full-Canvas Diagram)*
- **Voiceover:** *"To turn those scores into weights, we use soft max. Take the exponential of each score, then divide each result by the sum of all those exponentials. That gives every position a share of a total that adds up to one. Each position also carries a vector called its value. The output for our query is a blend of those vectors in exactly those proportions."*
- **Visuals & Choreography:** Stretch score strip in cyan. On "exponential" raise weight bars in amber. On "share" merge value vectors.
- **Motion & cueFrame cues:** On "exponential" → click-subtle. On "share" → reframe. On "blend" → emerald emphasis.

### Paragraph 5 — The bill *(Full-Canvas Diagram)*
- **Voiceover:** *"Now let every position look at every other position. Stack the rows and you get a square. For eight thousand one hundred and ninety two tokens, that's over sixty seven million scores in a single head. At two bytes per entry, that array alone takes a hundred and twenty eight mebibytes. Storing the probabilities separately can cost just as much again."*
- **Visuals & Choreography:** Expand one row into a grid in cyan. On "square" annotate dimensions in amber. On "bytes" duplicate for weights.
- **Motion & cueFrame cues:** On "square" → click-subtle. On "bytes" → reframe. On "probabilities" → emerald emphasis.

## Chapter 03 — Where the data travels (`03-tiles`, paragraphs: 6–8)

### Paragraph 6 — Round trips *(Full-Canvas Diagram)*
- **Voiceover:** *"Follow that square through a straightforward implementation. One operation computes scores and writes them out to the graphics processor's main memory. Another reads them back to calculate soft max and stores the weights. A third brings those weights back in to mix the values. Even with fast arithmetic, all that traffic can leave the computing units waiting for data."*
- **Visuals & Choreography:** Draw chip above memory in cyan. On "writes" drop scores in amber. On "reads" return weights along tracks.
- **Motion & cueFrame cues:** On "writes" → click-subtle. On "reads" → reframe. On "traffic" → emerald emphasis.

### Paragraph 7 — Small tiles *(Full-Canvas Diagram)*
- **Voiceover:** *"There's a much smaller pool of fast storage right on the chip. In the approach used by Flash Attention two, we keep a block of queries there and bring in a few keys and values at a time. That creates a little rectangular tile of scores. We want to use it immediately, discard it, and reuse the space for the next group."*
- **Visuals & Choreography:** Zoom into chip in cyan. On "block" lock query rows in amber. On "tile" sweep columns and erase.
- **Motion & cueFrame cues:** On "block" → click-subtle. On "tile" → reframe. On "discard" → emerald emphasis.

### Paragraph 8 — A tempting mistake *(Full-Canvas Diagram)*
- **Voiceover:** *"Here's the catch. Suppose the first two positions score equally. If we stop here, each gets half the weight. Now a third position arrives with a stronger match. Its exponential is double either of the others. It deserves half the entire total all by itself. How can we shrink those earlier shares when the scores that produced them are already gone?"*
- **Visuals & Choreography:** Balance two bars in cyan. On "equally" introduce a third in amber. On "third" flag excess mass in rose.
- **Motion & cueFrame cues:** On "equally" → click-subtle. On "third" → reframe. On "double" → emerald emphasis.

## Chapter 04 — Online softmax by hand (`04-merge`, paragraphs: 9–13)

### Paragraph 9 — Pick a scale *(Full-Canvas Diagram)*
- **Voiceover:** *"Start with a trick that makes soft max safe to compute. Subtract the largest score from every score before taking exponentials. That scales the top and bottom of each fraction by the same factor, so the changes cancel. Now the biggest exponential is one, and even a huge positive score won't make the exponential overflow. We'll use that same freedom to change scales halfway through a row."*
- **Visuals & Choreography:** Lay out a fraction in cyan. On "largest" shift score origin in amber. On "cancel" cancel common factors.
- **Motion & cueFrame cues:** On "largest" → click-subtle. On "cancel" → reframe. On "overflow" → emerald emphasis.

### Paragraph 10 — First tile *(Full-Canvas Diagram)*
- **Voiceover:** *"Let's do the whole calculation with ordinary numbers in place of value vectors. Give both positions a score of zero. Each exponential is one, so our total weight before division is two. The values are two and six. Multiply each by its weight and add them up. That gives us eight in the numerator. Keep those two totals and the maximum score. Everything else can go."*
- **Visuals & Choreography:** Open two columns in cyan. On "positions" fill equal masses in amber. On "values" fold into running totals.
- **Motion & cueFrame cues:** On "positions" → click-subtle. On "values" → reframe. On "numerator" → emerald emphasis.

### Paragraph 11 — Change of scale *(Full-Canvas Diagram)*
- **Voiceover:** *"Our third score is the natural logarithm of two. That's a convenient choice because its exponential is two. This is our new maximum. Measuring from this higher starting point means we need to halve every old weight. And here's the useful part. We can do that in one move by scaling both totals. The weight sum falls from two to one, and the weighted sum drops from eight to four."*
- **Visuals & Choreography:** Hold ledger in cyan. On "logarithm" lift maximum marker in amber. On "old" halve both bars.
- **Motion & cueFrame cues:** On "logarithm" → click-subtle. On "old" → reframe. On "drops" → emerald emphasis.

### Paragraph 12 — Finish the row *(Full-Canvas Diagram)*
- **Voiceover:** *"The new position sits right at the maximum, so its shifted exponential is one. Give it a value of twelve. Add one to the weight sum, bringing it to two. The weighted sum gains twelve and reaches sixteen. Now that we've seen the entire row, divide once. Sixteen over two gives us an output of eight."*
- **Visuals & Choreography:** Show new unit mass in cyan. On "give" add value contribution in amber. On "gains" resolve quotient.
- **Motion & cueFrame cues:** On "give" → click-subtle. On "gains" → reframe. On "divide" → emerald emphasis.

### Paragraph 13 — Cross check *(Full-Canvas Diagram)*
- **Voiceover:** *"Check that against the full row. The original exponentials were one, one, and two. So the first two values each get a quarter of the weight, and the last gets half. That's half a unit from the first, another one and a half from the second, and six from the last. Eight again. With a real vector, the same weights apply to every component."*
- **Visuals & Choreography:** Rebuild three shares in cyan. On "quarter" stack two quarters in amber. On "unit" align with output.
- **Motion & cueFrame cues:** On "quarter" → click-subtle. On "unit" → reframe. On "vector" → emerald emphasis.

## Chapter 05 — Why extra work can win (`05-payoff`, paragraphs: 14–15)

### Paragraph 14 — Training *(Full-Canvas Diagram)*
- **Voiceover:** *"During training, the model needs those attention probabilities again to work out gradients. Flash Attention saves a small amount of information per row, including a normalization statistic. On the backward pass it can use that statistic and the original inputs to rebuild probabilities one tile at a time. That's where extra arithmetic comes in. Repeating a calculation can be cheaper than fetching its stored result."*
- **Visuals & Choreography:** Separate output from tiles in cyan. On "backward" reverse path in amber. On "rebuild" recreate tile in place.
- **Motion & cueFrame cues:** On "backward" → click-subtle. On "rebuild" → reframe. On "cheaper" → emerald emphasis.

### Paragraph 15 — Memory traffic *(Full-Canvas Diagram)*
- **Voiceover:** *"Remember the race at the start? In that particular benchmark on an A one hundred, the standard implementation read and wrote just over forty gigabytes in main memory. Flash Attention moved about four and a half. The time fell from roughly forty two milliseconds to seven. Those numbers measure traffic and runtime for one workload. Your speedup depends on the hardware, the shapes of your inputs, and what you're comparing against."*
- **Visuals & Choreography:** Return to the race in cyan. On "gigabytes" grow traffic bars in amber. On "fell" align with times.
- **Motion & cueFrame cues:** On "gigabytes" → click-subtle. On "fell" → reframe. On "workload" → emerald emphasis.

## Chapter 06 — What stays quadratic (`06-outro`, paragraphs: 16–17)

### Paragraph 16 — Recap *(Spacious Thesis)*
- **Voiceover:** *"Double the sequence length and dense attention still has four times as many pairs to consider. That work stays quadratic. What disappears is the need to store the full square. Keep a maximum and two running sums, adjust them together as the scale changes, and you get the same mathematical answer, down to the usual rounding differences."*
- **Visuals & Choreography:** Reassemble grid in cyan. On "quadratic" double both axes in amber. On "rounding" collapse into ledger.
- **Motion & cueFrame cues:** On "quadratic" → click-subtle. On "rounding" → reframe.

### Paragraph 17 — Invitation *(Spacious Thesis)*
- **Voiceover:** *"If this walkthrough helped, give it a like and subscribe to Spokio Studio. Leave a comment with another calculation you want to see worked out by hand. Thanks for watching, and see you in the next one."*
- **Visuals & Choreography:** Open OutroScene in cyan. On "like" light engagement icons in amber. On "subscribe" hold signoff.
- **Motion & cueFrame cues:** On "like" → click-subtle. On "subscribe" → reframe. On "comment" → emerald emphasis.
