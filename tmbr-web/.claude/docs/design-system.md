# Design system: tmbr.me

The rules behind how tmbr.me looks. Read this before changing any CSS or Leaf template.

The site is about the written content. Size, weight and space carry the meaning. There are no cards, no boxes around content and no decoration. If something feels unclear, fix the spacing or the type role first; adding a line, a box or a colour is the last resort.

Reference images: `.claude/docs/plans/design-system/`. They were rendered without the New York typeface, so compare layout and spacing, not letter shapes.

---

## 1. Space

Four distances. A gap says how closely two things belong together.

| Token | At normal text size | Use between |
|---|---|---|
| `--gap-within` | 18 px | Parts of one thing: title and byline, a note and its date, a list title and its second line, a label and its value |
| `--gap-between` | 30 px | Neighbours of the same kind: list rows, paragraphs, a section heading and its first item, form fields, a post, its date and its signature |
| `--gap-groups` | 60 px | A title and what it introduces, one note or comment and the next, the sections of a form |
| `--gap-parts` | 90 px | The parts of a page: masthead, header, notes, comments, footer |

Rules:

- **Never write a new gap value.** If none of the four fits, the relationship is unclear. Stop and ask.
- **Things inside a group are always closer than the groups themselves.** Two notes must never sit further apart than the header and the Notes section.
- **Gaps are measured between letters**, from the baseline of one line to the cap height of the next. Trim text blocks with `text-box: trim-both cap alphabetic` so the CSS gap equals the visible gap.
- **Containers set the space** with `gap`. Children have no margins. Negative margins are only for letting a hit area or a field background overhang without moving the text.
- Gaps grow at half the speed of the text, so large text sizes don't push everything apart.

Paddings inside a control and icon sizes are not gaps and don't use these tokens.

## 2. Type

Four sizes for content, eight roles. Weight and italics do the rest.

| Role | Size | Style | Use |
|---|---|---|---|
| Title | `--text-title`, 32 px | bold | One `h1` per page |
| Heading | `--text-heading`, 20 px | bold | Starts a new part of the page: Notes, Resources, Details |
| Byline | `--text-heading`, 20 px | regular | Finishes the title above it: "by Bëlga" |
| Quote | `--text-heading`, 20 px | italic | Someone's words, set apart |
| Body | `--text`, 17 px | regular | Posts, notes, comments, list titles, navigation, form fields |
| Detail | `--text-detail`, 14 px | `--quiet` | Facts about the thing: artist in a list, album, genre |
| Date | `--text-detail`, 14 px | `--quiet`, italic | Always a date, and nothing but a date |
| Control | `--text-control`, 15 px | system sans, 500 | Popups, checkboxes, buttons |

- The serif is New York in Safari and Source Serif 4 everywhere else. The files are in `Public/Assets/Fonts/`, and browsers with New York don't download them.
- **Content is serif, controls are sans.** The search field is a control, but uses 17 px: iOS zooms the page when a focused field is smaller than 16 px.
- **A byline is not a heading.** It has the same size as a heading but regular weight. Bold at 20 px always means "a new section starts here".
- Use `--quiet` for quiet text instead of `opacity`. Opacity also fades children, and nested values multiply.
- On hover, a list row changes colour as a whole: title and number in `LinkText`, date and details in a quieter shade of it.

### Underlines

**An underline means: this takes you somewhere.** It is how links are recognised across the site.

- Links in text, list titles and navigation are underlined.
- The navigation item of the list you are looking at is bold and *not* underlined: you are already there.
- On a post or catalogue item, the navigation item it belongs to is bold *and* underlined: it leads back to the list.
- Actions are not links. "Clear" has no underline. "Preview" has one, because it opens a page.

### Dates

- Always the full date, "Sunday, 27 December 2026": lists, comments, posts and notes.

## 3. Where things go

**The further a control is from the text, the more it affects.** A new feature goes to the place that matches its reach.

| Place | Reach | What lives there |
|---|---|---|
| Window corners | The whole site | Language filter on the left; compose, then the profile icon on the right |
| Masthead | Whose site this is and where you are | Logo, navigation |
| Title line | Only this list or page | Search, then filter, then layout controls; the gallery button on the post editor |
| Column | What you read | Everything else, on one left edge |
| End of page | Staying in touch | Notifications, social links, email |

### The column

- 600 px wide at most, with one left edge. The footer icons start on that edge too.
- A single quote on the Quotes page is the only centred content. Its source stays at the bottom of the screen, away from the quote.
- Two things may hang outside the left edge: the opening stroke of the logo and signature, and the post numbers.

| Window width | Side margin | Post numbers | Dates in lists |
|---|---|---|---|
| 696 px and up | Column is 600 px | Outside | Right |
| 640–695 px | 48 px, the column narrows | Outside | Right |
| 481–639 px | 24 px | Inside | Right |
| 480 px and below | 20 px | Inside | Second line |

Dates in lists move to the second line based on the width of the *list*, not the window.

## 4. Components

### Masthead
- The logo on the left and navigation on the right, on one line. The navigation never changes position between pages.
- Every page opens with the logo. Only posts repeat it at the end, smaller, as a signature.
- At 480 px and below, the navigation moves under the logo, left-aligned, and wraps if it needs to.
- On edit pages, the item they belong to is bold and underlined, because it leads back to the list.

### Title line and search
- The page title on the left, icon buttons on the right. The title stays on one line at any text size.
- Search is closed by default. **It is open while the field has focus or contains text, and closed otherwise.** There is no close button.
- When it opens, the title scales down and moves up, and the grey bar fades in behind the icons. The icons and the list below must not move.
- Opening and closing animate `transform` and `opacity` only, with one shared duration of 0.28 s. Never animate `font-size`, `height` or `margin`.
- The bar covers the search and filter icons, because both narrow the list. It stops before other controls, such as layout and shuffle on Quotes.
- Using the filter must not close the bar.
- It opens on click, tap or keyboard focus, not on hover.

### Lists
- A row is an underlined title in Body, an optional second line in Detail, and a Date on the right.
- When the list is narrow, the date joins the second line: "by Coldplay · Thursday, 5 November 2026".
- The whole row, including the space around it, is clickable.

### Post
- The title, then the text 60 px below. The post ends like a letter: text, date and signature, each 30 px apart. Comments follow 90 px below.
- The signature is 72 px wide, the logo at the top 92 px.

- A quote is set apart by 60 px above and below. In a note it keeps 30 px, so it stays closer than the next note.

### Photos
- A single photo is at most 480 px tall: a landscape one fills the column, a portrait one doesn't fill the screen. 12 px corners, on the left edge like everything else.
- Several photos that belong together are a gallery, a grid or a row. No blank lines inside the brackets.
  - **Grid:** `^[![…](…) ![…](…)](gallery: 3)`. The number, 1 to 6, is how many share a line. On a phone four become two, five and six become three. Photos are cropped to one shape so the lines match: portrait 3:4, or `shape: landscape` or `shape: square`.
  - **Row:** `(gallery: row)`. One line that scrolls sideways, all 360 px tall (280 on a phone), nothing cropped. It starts where the text starts and ends where the text ends; in between, only the window cuts the photos.
  - **Something else on a phone:** `(gallery: 4, phone: 3)` or `(gallery: 4, phone: row)`.
- Photos in a gallery sit 6 px apart with 8 px corners, like table cells. No frame around them: the photos are the content.
- A tap opens the whole photo on the page's own background, with the other photos of the post beside it. The close button is where the profile icon was.

### Catalogue item
- Header: title, byline, details and links, 18 px apart, with a 120 px cover on the right (88 px on phones, still beside the title).
- Notes start 90 px below. Each note is its date, then the text 18 px below. Notes are 60 px apart.
- No signature at the end: it belongs to finished pieces of writing.

### Comments
- A comment is a note written by someone else: "Name · date" in Detail, then the text in Body. The site's author is marked: "Name, author · date".
- They follow 90 px below posts and catalogue items. Album tracks have none until they are songs of their own.
- Closed by default behind one quiet line: "1 comment". With none, the line says "Add a comment".
- The section has no bold heading, so the signature remains the end of the post.

### Text fields
- A field looks like the text it will become: same font, size and position as on the finished page.
- No border or background at rest. On hover and focus it gets `--input-background-hover`.
- That background overhangs the column by 12 px (`--hang`) on both sides, so the text itself never moves. Its corners are 12 px round (`--radius`), like buttons, covers and the search field.
- The backgrounds of two fields never touch.
- When a field is the only one on a page, like on the profile, its background always shows.
- Placeholders are grey but readable: at least 4.5:1 contrast.

### Edit pages
- They mimic the page being created. The exception is Resources, which comes right after the title because a link fills in the other fields.
- Sections are 60 px apart. Inside a section everything is 30 px apart: the heading, fields and controls.
- A note's controls (Public, language) sit above its text on the left, where the finished note has its date.
- Only one globe per page. The site-wide language filter is hidden here.

### Profile and sign-in
- The profile icon is an outline when signed out and filled when signed in.
- A quiet label sits above each value. What can't be changed is plain text, not a disabled field.
- Rare or permanent actions, like deleting the account, stay closed behind a quiet line with a chevron. They open in place, without a popup. If there is a choice to make, none is selected in advance.

### Panels and icons
- Panels are the only floating surfaces. They keep their translucent background, 14 px corners and shadow.
- Icon buttons have a 44 px hit area. The visible glyph lines up with the column edge.

## 5. Behaviour that must keep working

- **Large text.** Sizes and gaps follow the reader's text size, including iOS Dynamic Type. Test at 28 px body text on a 390 px wide screen: nothing is clipped and nothing overlaps. The title and the icons stop growing at some point, and so does the width of icon buttons (`--control-width`), so a title and four icons still fit on a phone.
- **Text sizes use the tokens.** A fixed `font-size` doesn't follow the reader's setting. Check in Safari too: New York is wider than the fallback.
- **Dark mode.** Use the existing variables and `CanvasText` / `Canvas` mixes. Never hard-code black, white or grey.
- **Reduced motion.** With `prefers-reduced-motion: reduce`, transitions are off and every state still works.
- **Keyboard.** Everything is reachable with Tab, focus is visible, and it never gets stuck.

## 6. Adding something new

1. What does it affect? That decides its place (section 3).
2. What is it? That decides its type role (section 2).
3. What does it belong to? That decides its gap (section 1).
4. Does it need a new size, gap, colour or place? Stop and discuss it first.
