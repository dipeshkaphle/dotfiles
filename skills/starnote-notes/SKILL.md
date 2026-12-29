---
name: starnote-notes
description: Get what the user highlighted, wrote by hand and excerpted while reading in StarNote, with page numbers, and pull out their action items, open questions and key passages. Use when the user asks about their StarNote notes, their annotations or margin notes on a paper, what they found important in it, or what they meant to follow up on.
---

# StarNote notes

The user reads papers in StarNote (an Android/iOS app) and marks them with a highlighter and pen. Recover those marks and report what matters. Never write to the StarNote folder. `extract.py` is next to this file.

## 1. Find the document

If you don't know where the StarNote folder is, ask. It is usually in a cloud drive such as Google Drive.

```
StarNote/
  *.note                                  one-off backups, possibly old; each is complete in itself
  sync/v1/<user>/document/<id>/           current state of one document
    resource/content/<title>.pdf          the original PDF
    resource/data/                        pasted images
    inc/YYYY-MM/<time-ordered id>.zip     every edit so far, in pieces
```

Use `sync`. Fall back to a `.note` file only if the document isn't there, and say how old it is.

- **Folder on this machine:** `uv run extract.py <StarNote folder>` lists documents, newest first.
- **Through a Drive tool:** search for the PDF by title under `sync`. The folder two levels above `content` is the document. Download it with the same paths and file names, including *every* zip in `inc` (page through the results). A missing zip silently loses notes.

## 2. Extract

```bash
uv run extract.py <document folder or .note> <output folder>
```

This writes:

- `important.md`: dark highlights, excerpts and image names, by page. Start here.
- `marks.md`: the same plus every ordinary highlight and underline. It can be very long.
- `page-NNN.png`: each page with handwriting, a dark highlight or an excerpt (dashed magenta box). **Look at every one.** Handwriting exists only there, and arrows show what it refers to. Zoom in on words you can't read, and check quotes of dark highlights here, because the bold can be a word or two off.

## 3. Read the marks

| Mark | Meaning |
|---|---|
| Single highlight, or pen underline in older notes | Normal reading trail. There is a lot of it, so it is weak evidence of importance |
| Dark highlight, gone over repeatedly (**bold** in the text) | Really important |
| Handwriting | Important or confusing. The strongest signal |
| Excerpt | A passage to come back to. The reason is usually written beside it |
| Circle or bracket | Scope of the note next to it, or a key term or reference |

Sort handwriting by what it says, not by pen colour:

- **Action:** "todo", "look at this", "need to read this paper", "let me try this in X"
- **Question or confusion:** "?", "what does this mean", "I do not follow", "not clear to me"
- **Connection:** "does this relate to X's work", "might be useful for X"
- **Own explanation:** "basically…", "so this is…"
- **Reaction:** "wow", "interesting"

## 4. Report

Unless asked for something else, give:

1. **Action items**, each with what to do, the passage that prompted it, and the page. When a note points at a citation, look it up in the PDF's bibliography and name the paper. If an arrow could mean several, list them all.
2. **Open questions**, with enough context to answer them. If a later note or the paper itself settles one, say so in a line and give the page.
3. **Connections and ideas**
4. **Key passages:** the dark highlights, quoted
5. **Own explanations**, only if they add something

Leave out ordinary highlights unless asked; just say which parts have marks and which don't.

- Cite pages as printed, plus the PDF page if different: "p. 92 (PDF 107)".
- Keep the user's words apart from the paper's and from yours. Quote handwriting as written, with `[?]` after words you can't read confidently.
- Don't research the questions or start on the action items unless asked.

## If the script breaks

The format is undocumented and may change. Zips hold protobuf messages: `docData/page/*` are pages, and `shape/<page id>#*.zip` are strokes and other objects. The newest record per id wins.

- **Page fields:** 1 id, 2 modified, 6 PDF area in StarNote units (2100 wide), 7 area with added margins, 11 JSON with `pageIndex`
- **Shape fields:** 1 id, 3 modified, 4 ARGB colour, 5 width, 7 bounding box, 12 type (2 pen, 15 highlighter, 19 image, 41 excerpt), 15 erased, 24 excerpt details, 25 points (16 bytes each, big-endian, starting with float x, float y)
- `.note` files keep points in `point/` instead, and pages in `virtual/page/`.
