# Social Media Launch Kit — <Video Title>

Ready-to-paste social copy paired with the Remotion-rendered social stills and vertical Shorts defined in `content/social-assets.json` (rendered automatically by `.github/workflows/render.yml` with `composition: SocialOnly` or `Full`).

> Replace `<YOUTUBE_URL>` with your published YouTube link before posting.

---

## Rendered Social Visual Assets (`content/social-assets.json`)

### Social Stills (`1920×1080` PNG)
| Composition ID | Release Asset Suffix | Best Used For |
| --- | --- | --- |
| `SocialStill01...` | `social-01-...` | X / LinkedIn launch hero image |
| `SocialStill02...` | `social-02-...` | Thread / carousel visual |

### Vertical Shorts (`1080×1920` MP4 — YouTube Shorts / TikTok / Reels)
| Composition ID | Release Asset Suffix | Length | Hook |
| --- | --- | ---: | --- |
| `Short01...` | `social-short-01-...` | ~30s | `<Hook headline>` |

---

## X / Twitter

### Single Launch Post *(attach hero PNG; put link in Reply #1)*
```text
<Opening paradox or sharp takeaway hook.>

• <Key point 1>
• <Key point 2>
• <Key point 3>

Full breakdown in the reply below 👇
```

**Reply #1:**
```text
Watch the full video here: <YOUTUBE_URL>
```

### Mini Thread *(optional 4–5 posts attaching social PNGs)*
- **1/4:** `<Hook + promise>`
- **2/4:** `<Diagram 1 insight>`
- **3/4:** `<Diagram 2 insight>`
- **4/4:** `<Summary cheat sheet + link: <YOUTUBE_URL>>`

---

## LinkedIn *(attach summary PNG or multi-slide PDF carousel)*

```text
<1–2 sentence hook tied to a real developer/builder problem.>

<3 concise bullet points or takeaways.>

Watch the full visual breakdown here: <YOUTUBE_URL>

<Engagement question for comments>

#TagOne #TagTwo #TagThree
```

---

## YouTube Shorts / Reels / TikTok Publish Metadata

> **YouTube Studio checklist for every Short:**
> - **Category:** `Science & Technology` · **Language:** `English`
> - **Related Video:** Link directly to your main long-form video in YouTube Studio.
> - **Captions:** Burned-in captions are already rendered inside each vertical MP4 via `ShortFrame.tsx`.

### Short 1 — `social-short-01-<slug>.mp4`
- **Title:** `<Punchy title under 70 chars> #Shorts`
- **Best Thumbnail Frame:** `~00:24` *(peak diagram moment)*
- **Description:**
```text
<1–2 sentence value summary.>

Watch the full visual guide on Spokio Studio:
<YOUTUBE_URL>

#Shorts #TagOne #TagTwo #TagThree
```
- **Tags (Copy-Paste Comma-Separated — under 500 chars):**
```text
keyword one,keyword two,keyword three,spokio studio,shorts
```
- **Pinned Comment:**
```text
<Short question tied to the clip + full video link: <YOUTUBE_URL>>
```

---

## Reddit / Developer Communities

**Title:** `<Value-first non-promotional title>`

```text
<Plain-text summary of the core takeaways so the post gives value on its own.>

If you prefer a visual walkthrough with animated diagrams, here's the full video: <YOUTUBE_URL>

<Genuine discussion question for the community>
```

---

## YouTube Community Tab Poll & 72-Hour Launch Rollout

### Community Poll
- **Question:** `<Engaging topic poll>`
- **Options:** `Option 1` · `Option 2` · `Option 3` · `Option 4`

### Rollout Cadence
- **T+0h:** Publish YouTube video (`main.mp4`, `thumbnail.png`, `subtitles.srt`, `content/youtube-metadata.md`) + pinned comment.
- **T+1h:** Post X launch post + LinkedIn post.
- **T+6h:** Publish YouTube Community Poll.
- **T+24h / T+48h / T+72h:** Stagger vertical Shorts (`Related Video` linked to main video) + dev community post.
