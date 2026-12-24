# YouTube Publish Metadata

## Recommended Title *(Persisted in Step 5, finalized in Step 6)*
**<Primary Video Title>**

### Alternative A/B Title Ideas
- <Alternative angle 1 — curiosity / paradox>
- <Alternative angle 2 — concrete metric or comparison>
- <Alternative angle 3 — outcome / developer takeaway>

---

## Thumbnails *(Persisted in Step 5 — `src/Thumbnail.tsx` → `out/thumbnail*.png`, 1280×720)*
- **Primary (`Thumbnail` → `out/thumbnail.png`):** `<3–5 bold words>` paired with a high-contrast focal visual on the right.
- **Optional A/B/C variants (`EXTRA_THUMBNAILS` → `out/thumbnail-b.png`, `out/thumbnail-c.png`):**
  - **Variant B:** `<Optional contrasting hook angle — delete if using a single thumbnail>`
  - **Variant C:** `<Optional third hook angle — delete if using a single thumbnail>`
- **Safe zone:** Keep the bottom-right corner clear for YouTube's video duration badge on every variant.

---

## Description (Copy-Paste Ready)

```text
<Opening 1–2 hook sentences that reinforce the title and click promise.>

<Brief 2–3 sentence summary of what the video breaks down and why it matters.>

Chapters:
00:00 Hook
00:07 Main Point
00:17 Outro

Key Takeaways:
• <Takeaway 1>
• <Takeaway 2>
• <Takeaway 3>

References & Links:
• <Source 1 Title>: https://example.com
• <Source 2 Title>: https://example.com

#TagOne #TagTwo #TagThree
```

---

## Tags (Copy-Paste Comma-Separated — keep under 500 chars)

```text
keyword one,keyword two,keyword three
```

---

## Publishing Settings & Checklist
- **Category:** Science & Technology
- **Language:** English
- **Captions:** Upload `content/subtitles.srt` (generated via `mycli`, text-polished in Step 3/6 with timestamps preserved; in-video `CaptionsOverlay` is disabled by default)
- **Chapters:** Copy timestamps from `content/youtube-chapters.txt` into the Description above
- **Pinned Comment Idea:**
  > <Engaging question tied to the video's topic to spark discussion in the comments.>
- **End Screen:** Reserve clean visual space in the closing chapter for YouTube end-screen elements.
