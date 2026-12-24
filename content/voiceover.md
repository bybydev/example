Which would you expect to finish first, a calculation or a version that does extra work? In one experiment from the original Flash Attention paper, the version with more arithmetic finished in just over seven milliseconds. The other took almost forty two.

Both ran on the same graphics processor. The difference was how much data they moved through memory. Flash Attention avoids storing a giant square of numbers. So how does it use every number in that grid to compute a weighted average, even after throwing most of them away?

Imagine reading the sentence, the cat curled up because it was tired. When the model reaches the word it, which earlier words might help explain what it means? One attention head takes a vector called a query for that position and compares it with keys from the available positions. A dot product measures each match. After scaling, those scores form one row.

To turn those scores into weights, we use soft max. Take the exponential of each score, then divide each result by the sum of all those exponentials. That gives every position a share of a total that adds up to one. Each position also carries a vector called its value. The output for our query is a blend of those vectors in exactly those proportions.

Now let every position look at every other position. Stack the rows and you get a square. For eight thousand one hundred and ninety two tokens, that's over sixty seven million scores in a single head. At two bytes per entry, that array alone takes a hundred and twenty eight mebibytes. Storing the probabilities separately can cost just as much again.

Follow that square through a straightforward implementation. One operation computes scores and writes them out to the graphics processor's main memory. Another reads them back to calculate soft max and stores the weights. A third brings those weights back in to mix the values. Even with fast arithmetic, all that traffic can leave the computing units waiting for data.

There's a much smaller pool of fast storage right on the chip. In the approach used by Flash Attention two, we keep a block of queries there and bring in a few keys and values at a time. That creates a little rectangular tile of scores. We want to use it immediately, discard it, and reuse the space for the next group.

Here's the catch. Suppose the first two positions score equally. If we stop here, each gets half the weight. Now a third position arrives with a stronger match. Its exponential is double either of the others. It deserves half the entire total all by itself. How can we shrink those earlier shares when the scores that produced them are already gone?

Start with a trick that makes soft max safe to compute. Subtract the largest score from every score before taking exponentials. That scales the top and bottom of each fraction by the same factor, so the changes cancel. Now the biggest exponential is one, and even a huge positive score won't make the exponential overflow. We'll use that same freedom to change scales halfway through a row.

Let's do the whole calculation with ordinary numbers in place of value vectors. Give both positions a score of zero. Each exponential is one, so our total weight before division is two. The values are two and six. Multiply each by its weight and add them up. That gives us eight in the numerator. Keep those two totals and the maximum score. Everything else can go.

Our third score is the natural logarithm of two. That's a convenient choice because its exponential is two. This is our new maximum. Measuring from this higher starting point means we need to halve every old weight. And here's the useful part. We can do that in one move by scaling both totals. The weight sum falls from two to one, and the weighted sum drops from eight to four.

The new position sits right at the maximum, so its shifted exponential is one. Give it a value of twelve. Add one to the weight sum, bringing it to two. The weighted sum gains twelve and reaches sixteen. Now that we've seen the entire row, divide once. Sixteen over two gives us an output of eight.

Check that against the full row. The original exponentials were one, one, and two. So the first two values each get a quarter of the weight, and the last gets half. That's half a unit from the first, another one and a half from the second, and six from the last. Eight again. With a real vector, the same weights apply to every component.

During training, the model needs those attention probabilities again to work out gradients. Flash Attention saves a small amount of information per row, including a normalization statistic. On the backward pass it can use that statistic and the original inputs to rebuild probabilities one tile at a time. That's where extra arithmetic comes in. Repeating a calculation can be cheaper than fetching its stored result.

Remember the race at the start? In that particular benchmark on an A one hundred, the standard implementation read and wrote just over forty gigabytes in main memory. Flash Attention moved about four and a half. The time fell from roughly forty two milliseconds to seven. Those numbers measure traffic and runtime for one workload. Your speedup depends on the hardware, the shapes of your inputs, and what you're comparing against.

Double the sequence length and dense attention still has four times as many pairs to consider. That work stays quadratic. What disappears is the need to store the full square. Keep a maximum and two running sums, adjust them together as the scale changes, and you get the same mathematical answer, down to the usual rounding differences.

If this walkthrough helped, give it a like and subscribe to Spokio Studio. Leave a comment with another calculation you want to see worked out by hand. Thanks for watching, and see you in the next one.
