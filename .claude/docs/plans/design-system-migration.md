# Plan: migrate tmbr.me to the design system

Move the web frontend to `tmbr-web/.claude/docs/design-system.md` in small, reviewable steps.

Written against commit `eab38e5`. If a file differs from what is described here, trust the file and say so.

## How to work through this

- **Do one step at a time, then stop.** Show what changed and wait for approval before starting the next step. Do not combine steps or start the next one early.
- Read `design-system.md`, `tmbr-web/CLAUDE.md` and `tmbr-web/.claude/docs/frontend.md` first.
- One commit per step, on a branch. Don't push or deploy.
- **Replace old rules, don't override them.** Several old selectors are more specific than the new ones and would silently win. Each step lists what to delete.
- Points marked **Decide** need an answer before you write code.
- Don't change anything a step doesn't mention. If you notice another problem, report it.

After every step:

1. Run `scripts/test.sh` from `tmbr-web/`.
2. Compare with the images in `.claude/docs/plans/design-system/`. They use a fallback typeface, so compare layout and spacing, not letter shapes.
3. Check window widths 1200, 696, 640, 639, 480 and 390, in light and dark mode.
4. Check the browser console for errors.

The CSS and JavaScript below marked **Tested** was run in Chromium against copies of your stylesheets and simplified list, form and article markup. It has not been run in Safari or against the real server.

---

## Step 0: Baseline

- Create a branch.
- Take screenshots at 1200 and 390 px of `/posts`, a post with comments, `/catalogue`, a song with several notes, `/quotes` in both layouts, `/quotes/random`, the post editor and the song editor. Keep them out of the commit.
- Run the tests and report the result.

## Step 1: Tokens

**Goal:** the vocabulary exists. The site looks almost the same.

In `main.css`, add after the existing `:root` blocks:

```css
@property --text {
    syntax: "<length>";
    inherits: true;
    initial-value: 17px;
}

body {
    --text: 1em;
    --text-title: calc(1.5rem + var(--text));
    --text-heading: calc(0.3rem + var(--text));
    --text-detail: calc(var(--text) * 0.8235);
    --text-control: calc(var(--text) * 0.8824);
    --gap-within: calc(0.9rem + var(--text) * 0.5294);
    --gap-between: calc(1.5rem + var(--text) * 0.8824);
    --gap-groups: calc(3rem + var(--text) * 1.7647);
    --gap-parts: calc(4.5rem + var(--text) * 2.6471);
    --margin-page: 2.4rem;
    --icon: calc(var(--text) * 1.1765);
    --hang: 0.8rem;
    --control: calc(var(--text) * 2.5882);
    --quiet: color-mix(in srgb, CanvasText 65%, Canvas);
    line-height: 1.7647;
}

@media (min-width: 640px) and (max-width: 695px) {
    body {
        --margin-page: 4.8rem;
    }
}

@media (max-width: 480px) {
    body {
        --margin-page: 2rem;
    }
}
```

- The tokens live on `body`, not `:root`, because `--text` is the body's own font size. `@property` makes it a real length that children inherit unchanged.
- `1rem` stays 10 px (`html { font-size: 62.5% }`). Don't change that.
- Delete `line-height: 180%` from the existing `body` rule. A unitless value lets each size keep its own line height.

**Check:** in the inspector, `--text` on `body` computes to `17px`.

## Step 2: Masthead and navigation

**Goal:** signature and navigation on one line, navigation in the same place on every page.

Markup: wrap them in a `<header>` as the first child of `<main>`.

```html
<header>
    <a href="/" aria-label="Home page"><!-- signature, lists only --></a>
    <nav class="site-navigation"><!-- links --></nav>
</header>
```

- With the signature: `posts.leaf`, `catalogue.leaf`, `list.leaf`, `quotes.leaf`, `quote.leaf`.
- Without it: `post.leaf`, `details.leaf`, `pending.leaf`. These keep the signature at the end of the page where they have one.
- The current link needs `aria-current="page"` on list pages and `aria-current="true"` on detail pages.

**Decide:** how a page tells the navigation which link is current.
- *Option A (recommended):* a named slot per link. `page.leaf` already imports slots such as `toolbar` that some pages leave empty. Test first whether a slot also resolves inside a nested `#extend`; incident 001 says Leaf's scoping is unreliable. If it doesn't, move the navigation markup into `page.leaf`.
- *Option B:* a `section` value on each view model. More Swift, but explicit.

Try A on one page and report the result before applying it everywhere.

**Tested** CSS:

```css
main {
    padding: calc(env(safe-area-inset-top) + 60px) var(--margin-page) var(--gap-parts);
    gap: var(--gap-parts);
}

main > header {
    width: 100%;
    max-width: 600px;
    display: flex;
    flex-wrap: wrap;
    justify-content: space-between;
    align-items: flex-end;
    gap: var(--gap-between);
}

main > header a {
    color: inherit;
}

main > header svg.signature {
    display: block;
    margin: 0 0 0 -16px;
}

main > header nav.site-navigation {
    display: flex;
    margin: 0 0 3px auto;
    flex-wrap: wrap;
    gap: var(--gap-between);
    font-weight: 400;
}

nav.site-navigation a {
    color: inherit;
    text-box: trim-both cap alphabetic;
    text-decoration-thickness: 1px;
    text-underline-offset: 3px;
}

nav.site-navigation a[aria-current] {
    font-weight: 700;
}

nav.site-navigation a[aria-current="page"] {
    text-decoration: none;
}

@media (max-width: 480px) {
    main > header {
        flex-direction: column;
        align-items: flex-start;
    }
    main > header nav.site-navigation {
        margin: 0;
        column-gap: 2.4rem;
    }
}
```

Delete: the old `nav.site-navigation`, `nav.site-navigation a` and `:hover` rules (add back `nav.site-navigation a:hover { color: LinkText; }`), and `main`'s old padding, including the one in the 600 px media query.

Keep `body > main > svg` and `body > main > a > svg` for now. Sign-in, sign-out and the error page use them until step 10.

**Watch out:** in `quotes.css`, `main > a` deliberately stays visible in immersion mode while `nav.site-navigation` fades. Keep it that way: fade the navigation, never the new `<header>` as a whole.

**Check:** switch between `/posts` and a post. The navigation must not move.

## Step 3: Title line and search

**Goal:** search and filters share the title's line. Opening search shrinks the title and fades in a full-width bar, and nothing else moves.

Markup in `posts.leaf`, `catalogue.leaf`, `list.leaf` and `quotes.leaf`: wrap the `h1` and the existing `<nav>` in a `<header>`.

```html
<section>
    <header>
        <h1>…</h1>
        <nav aria-label="List controls"><!-- unchanged --></nav>
    </header>
    …
```

`quote.leaf` has no controls, so its `h1` stays as it is.

**Tested** CSS:

```css
h1 {
    margin: 0;
    font-size: var(--text-title);
    line-height: 1.2;
    text-box: trim-both cap alphabetic;
}

main > section {
    gap: var(--gap-groups);
}

main > section > header {
    position: relative;
    display: flex;
    justify-content: space-between;
    align-items: center;
    block-size: calc(var(--text-title) * 0.71);
}

main > section > header > h1 {
    transform-origin: left bottom;
    transition: transform 0.28s cubic-bezier(0.3, 0, 0.1, 1);
}

main > section > header > nav {
    display: flex;
    align-items: center;
    margin-inline-end: calc((var(--icon) - var(--control)) / 2);
}

main > section > header > nav > :is(button, a).icon {
    position: relative;
    z-index: 1;
    display: grid;
    place-items: center;
    inline-size: var(--control);
    block-size: var(--control);
    padding: 0;
    margin: 0;
}

main > section > header > nav > .icon > svg {
    inline-size: var(--icon);
    max-block-size: calc(var(--icon) * 0.85);
}

#search-form {
    position: absolute;
    inset-inline: calc(var(--hang) * -1);
    inset-block-start: calc(50% - var(--control) / 2);
    margin: 0;
    opacity: 0;
    pointer-events: none;
    transition: opacity 0.28s cubic-bezier(0.3, 0, 0.1, 1);
}

#search-input {
    display: block;
    box-sizing: border-box;
    inline-size: 100%;
    block-size: var(--control);
    padding: 0 calc(var(--control) * var(--controls, 1) + var(--hang)) 0 var(--hang);
    border: 0;
    border-radius: 6px;
    outline: none;
    background: var(--input-background-hover);
    color: inherit;
    font: inherit;
    font-family: system-ui, -apple-system, Helvetica, sans-serif;
    line-height: normal;
    appearance: none;
}

main > section > header:has(#filter-open) {
    --controls: 2;
}

main > section > header:has(#search-input:focus, #search-input:not(:placeholder-shown)) {
    > h1 {
        transform: translateY(calc((var(--control) / 2 + var(--gap-within) + 0.36em) * -1)) scale(0.625);
    }
    #search-form {
        opacity: 1;
        pointer-events: auto;
    }
}

section.quote-page > header #search-form {
    inset-inline-end: calc(var(--control) * 2 - (var(--control) - var(--icon)) / 2);
}
```

Delete: every rule starting with `main > section > nav`, the shared `main > section > h1, main article h1` rule, and `nav button#layout-toggle` in `quotes.css`. Keep the `::-webkit-search-cancel-button` rule, but point it at `#search-input`.

Also add:

```css
@media (prefers-reduced-motion: reduce) {
    main > section > header > h1,
    #search-form { transition: none; }
}
```

**Tested** `search.js`, replacing the whole file:

```javascript
class SearchController {
    constructor({ openButton, input, holdFocus = [] }) {
        this.openButton = openButton;
        this.input = input;
        this.holdFocus = holdFocus;
        this._onOpenClick = this._handleOpenClick.bind(this);
        this._onHoldFocus = this._handleHoldFocus.bind(this);
        this._onBlur = this._handleBlur.bind(this);
        this._onSubmit = this._handleSubmit.bind(this);
    }

    init() {
        this.openButton.addEventListener('click', this._onOpenClick);
        this.input.addEventListener('blur', this._onBlur);
        this.input.form?.addEventListener('submit', this._onSubmit);
        this.holdFocus.forEach(element => element.addEventListener('mousedown', this._onHoldFocus));
    }

    destroy() {
        this.openButton.removeEventListener('click', this._onOpenClick);
        this.input.removeEventListener('blur', this._onBlur);
        this.input.form?.removeEventListener('submit', this._onSubmit);
        this.holdFocus.forEach(element => element.removeEventListener('mousedown', this._onHoldFocus));
    }

    _handleOpenClick() {
        if (document.activeElement === this.input && this._isChanged()) {
            this._navigate();
        } else {
            this.input.focus();
        }
    }

    // Keeps the caret in the field while its own controls are used, so the bar
    // stays open and blur doesn't navigate away before a filter is picked.
    _handleHoldFocus(e) {
        if (document.activeElement === this.input) e.preventDefault();
    }

    _isChanged() {
        const originalTerm = new URLSearchParams(window.location.search).get('term') ?? '';
        return this.input.value !== originalTerm;
    }

    _handleSubmit(e) {
        e.preventDefault();
        this._navigate();
    }

    _handleBlur(e) {
        // A click on a filter checkbox takes the focus with it: give it back.
        if (e.relatedTarget?.closest('[data-filter-panel]')) {
            setTimeout(() => this.input.focus(), 0);
            return;
        }
        if (this._isChanged()) this._navigate();
    }

    _navigate() {
        const params = new URLSearchParams(window.location.search);
        if (this.input.value) {
            params.set('term', this.input.value);
        } else {
            params.delete('term');
        }
        window.location.href = window.location.pathname + '?' + params.toString();
    }
}

document.addEventListener('DOMContentLoaded', () => {
    const input = document.getElementById('search-input');
    const openButton = document.getElementById('search-open');
    const panels = [...input.closest('header').querySelectorAll('[data-filter-panel]')];
    const filterButtons = panels.map(panel => document.getElementById(panel.dataset.openButtonId));
    const ctrl = new SearchController({
        openButton,
        input,
        holdFocus: [openButton, ...filterButtons, ...panels],
    });
    ctrl.init();
});
```

Why the script changes: today, `blur` navigates as soon as the text differs. Clicking the filter with text typed would leave the page before a filter is picked, and with an empty field the bar would close under the pointer.

Quotes page:
- `quotes.leaf` passes `section.querySelector(':scope > nav')` as `hold` to `QuoteImmersionController`. Change it to `':scope > header'`. Otherwise it is `null`, and the controls fade out while someone is typing.
- In `quotes.css`, replace `section.quote-page > nav` with `section.quote-page > header`, everywhere it appears: transition, immersive and reduced motion.

**Check:**
- Click the magnifier: the bar opens. Click outside: it closes.
- Type, then click outside or press Enter: the search runs, and the bar is open on the results page.
- Open search, open the filter, tick a box: the bar stays. Click outside: both the term and the filter are in the URL.
- Tab moves through search and filter without getting stuck.
- On Quotes, the bar ends before the layout and shuffle buttons.
- The list never moves, in any of these.

## Step 4: Lists

**Goal:** new row layout, short dates, post numbers outside the column.

**Dates.** In `tmbr-core`, `Date+Formatting.swift`, add a `shortDate` format next to `publishDate`, for example "27 Dec 2026". Use the medium date style in the current locale, not a fixed locale or format string: the format is shared with the native app and should feel native there. Add a test in `TmbrCoreTests`. Don't change `publishDate`; other pages use it.

Use `shortDate` in:
- `PostItemViewModel` (`Page+Posts.swift`). It builds the date in two places; change both.
- `PreviewViewModel.swift`

**Markup.** `posts.leaf` stays as it is. In `previews.leaf`, make the row flat:

```html
<a href="#(preview.href)"><li>
    <span class="primary-info">#(preview.primaryInfo)</span>
    #if(preview.secondaryInfo):
    <span class="secondary-info">#(preview.secondaryInfo)<span class="stacked-date"> · <em>#(preview.created)</em></span></span>
    #endif
    <span class="published-date">#(preview.created)</span>
</li></a>
```

`note-badge` ("[in notes]") belongs at the start of the second line. Handle the case where a preview has a badge but no `secondaryInfo`.

**Tested** CSS:

```css
main > section > ul:has(> a) {
    container: entries / inline-size;
    margin: calc(var(--gap-between) / -2) 0;
    padding: 0;
    list-style: none;
}

main > section > ul > a > li {
    display: grid;
    grid-template-columns: 1fr auto;
    column-gap: var(--gap-between);
    row-gap: var(--gap-within);
    align-items: baseline;
    margin: 0;
    padding: calc(var(--gap-between) / 2) 0;
    line-height: 1.53;
}

main > section > ul > a > li > span {
    text-box: trim-both cap alphabetic;
}

main > section > ul > a > li > span > span {
    text-box: inherit;
}

main > section > ul > a > li .published-date {
    grid-column: 2;
    grid-row: 1;
}

main > section > ul > a > li .secondary-info {
    grid-column: 1;
    grid-row: 2;
    font-size: var(--text-detail);
    color: var(--quiet);
    opacity: 1;
}

main > section > ul.counted > a > li {
    position: relative;
    grid-template-columns: 1fr auto;
}

main > section > ul.counted > a > li > .post-id {
    position: absolute;
    inset-inline-end: 100%;
    margin-inline-end: 1.2rem;
    inset-block-start: calc(var(--gap-between) / 2);
    color: var(--quiet);
}

main > section > ul.counted > a > li > .post-title {
    grid-column: 1;
    grid-row: 1;
}

.published-date {
    font-size: var(--text-detail);
    color: var(--quiet);
    opacity: 1;
}

@media (max-width: 639px) {
    main > section > ul.counted > a > li {
        padding-inline-start: calc(var(--text) * 2.12);
    }
    main > section > ul.counted > a > li > .post-id {
        inset-inline: 0 auto;
        inline-size: calc(var(--text) * 1.42);
        margin: 0;
    }
}

@container entries (max-width: 440px) {
    main > section > ul > a > li, main > section > ul.counted > a > li {
        grid-template-columns: 1fr;
    }
    main > section > ul > a > li .published-date, main > section > ul.counted > a > li > .post-date {
        grid-column: 1;
        grid-row: 2;
        text-align: start;
    }
}

.stacked-date {
    display: none;
}

@container entries (max-width: 440px) {
    .stacked-date {
        display: inline;
    }
    main > section > ul > a > li:has(.stacked-date) > .published-date {
        display: none;
    }
}
```

Delete, or they will win over the new rules:
- `main > section > ul`, `main > section > ul > a > li`, `main > section > ul.counted > a > li`
- `main section a span.post-id` and `span.post-date`
- `main > section > ul > a > li span.secondary-info`
- the four `ul.counted` rules in the 600 px media query

Keep the underline rules for `post-title` and `primary-info`, and the hover colour.

`:has(> a)` keeps the Quotes list out of this, because its items aren't links.

**Check:** numbers are outside at 640 px and inside at 639 px. A three-digit number isn't clipped at 640. Long titles wrap without touching the date.

## Step 5: Reading a post

**Goal:** text, date and signature evenly spaced.

- In `post.leaf`, wrap the content: `<div class="prose">#unsafeHTML(content)</div>`.
- In `note-item.leaf`, add the class: `<div class="note-body prose">`. Keep `note-body`; it is used elsewhere.

**Tested** CSS:

```css
main > article {
    gap: var(--gap-groups);
}

main > article > .published-date {
    margin: 0;
    text-box: trim-both cap alphabetic;
}

.prose {
    display: flex;
    flex-direction: column;
    gap: var(--gap-between);
}

.prose > * {
    margin: 0;
}

.prose :is(p, li, h2, h3, h4) {
    text-box: trim-both cap alphabetic;
}

.prose blockquote {
    display: flex;
    flex-direction: column;
    gap: var(--gap-within);
    padding-inline-start: 3rem;
    font-size: var(--text-heading);
    line-height: 1.6;
}

.prose blockquote p {
    margin: 0;
}
```

- Delete `main article h1`, `main article h4`, `main article p`'s margin (keep `white-space: pre-wrap`), `main article blockquote`'s font size and line height, `p.published-date`'s margin, `main article > p.published-date + a` and `main article`'s bottom padding.
- Move the margins of tables, lists, images, `hr` and references inside `.prose` to the parent's `gap`.
- Blockquotes often contain one paragraph per line of a poem or lyric. That is why paragraphs inside a quote use `--gap-within`.
- `main > article:has(~ #comments)` must keep working, so comments follow the text.

**Check:** a poem, a long article with headings, a list, an image and a table, and a post with references. No two blocks touch, and line breaks in poems are unchanged (incidents 005 and 008).

## Step 6: Catalogue items

**Goal:** the header reads as one thing, and notes are grouped correctly.

- In the detail templates, group the title and byline: `<hgroup><h1>…</h1><p>by …</p></hgroup>`. This applies to song, album, book, podcast, `item.leaf` and `preview.leaf`; movie and playlist have no byline. The byline is Byline role: 20 px, regular.
- Header gaps: `--gap-within` everywhere. The details line is Detail role.
- Cover: 120 px wide, aligned with the top of the title. At 480 px and below it is 88 px and stays beside the title. Delete the `column-reverse` rules in the media query.
- `main > article` in `details.leaf`: `--gap-parts` between header, linked post, tracklist, notes and signature.
- Notes section: heading, then `--gap-between`, then notes `--gap-groups` apart. Inside a note, date to text is `--gap-within`.
- The linked post (`section.post`) uses the same row look as the blog list.
- Inline note editing (`.note-new`, `.note-edit-area`): move `.note-controls` above the textarea, right-aligned, on a line of its own. Remove the textarea's right padding that made room for it.

**Watch out:** `note-detail.js` finds its elements inside the wrapper with `querySelector`, so moving the controls is safe as long as the class names stay. Its first `button` inside an `article.note` must remain the edit button. Read incident 001 first.

**Check:** signed in and signed out. Create a note, edit one, toggle Public and change its language. The language must be saved (incident 003).

## Step 7: Comments

**Goal:** a comment looks like a note written by someone else.

- `section.leaf` summary: drop the `h4`. Show "1 comment", "3 comments", or "Add a comment" when there are none, in Detail role with the chevron.
- Comment header: name and date together on the left, "Name · 29 Dec 2026", in Detail role. Then the text in Body, `--gap-within` below.
- Comments are `--gap-groups` apart. The first sits `--gap-between` below the summary.
- `#comments` loses `font-size: 0.8em`, so the text is 17 px.
- The new-comment field has no background until hover or focus. The send button appears only when the field has text: `textarea:not(:placeholder-shown) + button`.
- Use `shortDate` in `CommentSectionViewModel.swift` and `Page+PendingComments.swift`.

**Watch out:** `CommentTests.swift` checks for the exact string `<span class="published-date">`. Keep that markup. "· edited", pending and moderation states must keep working.

**Check:** no comments, one, several, your own, a pending one, signed out, and the error state, which opens the section by itself.

## Step 8: Quotes

**Goal:** the quote and its source belong together.

- The source ("From: …") sits `--gap-between` below the quote instead of at the bottom of the screen, on the focused layout, `/quotes/random` and single quotes.
- Quote text is 20 px italic, centred.
- In the list layout, replace `margin: 8em 0` with a gap. **Decide:** `--gap-parts` follows the system but is tighter than today. Show both versions.

**Check:** focus mode, scrolling between quotes, immersion fade, share button, a quote taller than the screen, and reduced motion.

## Step 9: Edit pages

**Goal:** the editors use the new spacing. The order of the fields doesn't change.

**Tested** CSS, replacing `form input.text-input`, `form section input.text-input`, `form textarea`, the hover and placeholder rules, `main > form > input.title` and `#details-section .details-inputs` in `editor.css`:

```css
main > form {
    display: flex;
    flex-direction: column;
    gap: var(--gap-parts);
}

form section {
    display: flex;
    flex-direction: column;
    gap: var(--gap-within);
}

form section h3 {
    margin: 0;
    font-size: var(--text-heading);
    text-box: trim-both cap alphabetic;
}

form section > :is(h3, header) {
    margin-bottom: calc(var(--gap-between) - var(--gap-within));
}

.details-inputs {
    display: flex;
    flex-direction: column;
    gap: var(--gap-within);
}

form :is(input.text-input, textarea) {
    display: block;
    box-sizing: border-box;
    inline-size: calc(100% + 2 * var(--hang));
    margin-inline: calc(var(--hang) * -1);
    border: 0;
    border-radius: 6px;
    outline: none;
    background: transparent;
    color: inherit;
    font: inherit;
    letter-spacing: inherit;
    resize: none;
    transition: background-color 0.28s ease;
}

form :is(input.text-input, textarea):is(:hover, :focus) {
    background: var(--input-background-hover);
}

form :is(input, textarea)::placeholder {
    color: color-mix(in srgb, CanvasText 55%, Canvas);
    opacity: 1;
}

form input.text-input {
    block-size: 2.1em;
    margin-block: calc((1cap - 2.1em) / 2);
    padding: 0 var(--hang);
}

form textarea {
    margin-block: calc((1cap - 1lh) / 2 - var(--hang));
    padding: var(--hang);
}

main > form > input.text-input.title {
    flex: none;
    margin-block-end: calc((1cap - 2.1em) / 2 + var(--gap-groups) - var(--gap-parts));
    font-size: var(--text-title);
    font-weight: 700;
}
```

- **Title height:** without a masthead, the title would sit higher than on the finished page. Add space above the form so it lines up. Compare with a real post in a second tab.
- **Resources:** the heading and position stay. The first field's placeholder becomes "Paste a link to fill in the rest", and later ones "Add another link". Change both `resources-editor.leaf` and `createInput()` in `catalogue-editor.js`. That script adds inputs directly to the section, so don't wrap the inputs in an extra element.
- **Details:** the cover aligns with the first field, 120 px (88 px on phones), beside the fields on phones too.
- **Notes:** move `.note-controls` above the textarea, right-aligned, on its own line, in both the loop and the `<template>` in `notes-editor.leaf`. Remove the white chip backgrounds and `padding-right: 152px`. In the mockup this line also shows the note's date; add it only if the view model already has it.
- **Gallery button in the post editor:** move `#gallery-open` onto the title's line, right-aligned, and drop `position: fixed`. If you wrap it in an element with the title, update every `main > form > input.title` selector. Keep its `id` and `type="button"`.
- **One globe:** hide the site-wide filter with `body:has(.editor-actions) #language-open { display: none; }`.
- **Actions:** remove the underline from `#editor-clear`. Make the Save button a flat colour with at least 4.5:1 contrast against white; `#1f6fe5` works.
- Textareas still have to grow with their content.

**Check:** a new post, an existing post, every catalogue type including the Music type picker, pasting a link to autofill, drag and drop of images, draft restore, "Clear", and deleting and restoring a note.

## Step 10: Footer and remaining pages

- Footer icons start on the column's left edge, aligned by their visible glyph, `--gap-parts` below the content. The notification panel opens from the bell without leaving the screen.
- Bring sign-in, sign-out, error, notifications, pending comments, gallery and image pages onto the tokens. Then delete `body > main > svg` and `body > main > a > svg` if nothing uses them.

**Check:** the panel at 390 px, and the footer's fade-in.

## Step 11: Text size and typeface

**Dynamic Type.** Safari on iOS only follows the system text size when a page opts in. Add directly after the existing `body` rule (the one with `font-size: 1.7rem`) and before the token block:

```css
@supports (font: -apple-system-body) {
    @media (hover: none) and (pointer: coarse) {
        body {
            font: -apple-system-body;
            font-family: ui-serif, "Times New Roman", serif;
        }
    }
}
```

- Keep `font-size: 1.7rem` as the default for every other device. The order matters: this block has to come later to win on iOS, and the `line-height` in the token block has to come after it, because `font` resets it.
- It is limited to touch devices because Mac Safari's system body size is smaller and would shrink the site.
- Replace remaining fixed `font-size` values with the tokens, or they won't follow.

**Check on a real iPhone:** Settings › Accessibility › Display & Text Size › Larger Text, at the default and at a large size. Compare with `catalogue-large-text-phone.png`. At the default size, nothing should change.

**Decide: typeface.** Only Safari supports `ui-serif`, so visitors in Chrome, Edge and Firefox get Times. Options:
- Self-host a web font as the fallback, for example Source Serif 4, which is open source. It costs one or two font files, only for browsers that need them.
- Leave it as it is.

## Step 12: Clean-up

- List every remaining `margin`, `padding`, `gap` and `font-size` in `main.css`, `editor.css` and `quotes.css` that doesn't use a token. For each, either replace it or say why it stays.
- Remove rules that no longer match anything.
- In `tmbr-web/CLAUDE.md`, under "Before Starting", add: `Visual design (spacing, type, placement) → .claude/docs/design-system.md`. Add the same link at the top of `frontend.md`.
- Compare every page with the baseline from step 0 and list each visible difference that isn't in this plan.
- Move this plan and its images out of `plans/`, or delete them, once everything is merged.
