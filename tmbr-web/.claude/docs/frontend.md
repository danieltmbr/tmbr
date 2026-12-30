# Frontend Development

Visual design (spacing, type, placement) → [design-system.md](design-system.md). Read it before changing CSS or templates.

## Typography

**Content = serif (default font). Functional UI = sans-serif.**

- Page text, article content, catalogue item names, note body, navigation, metadata, and the text fields these are written in → default (serif) font
- Labels, checkboxes, buttons, filter items, popups, the search field → `system-ui, -apple-system, Helvetica, sans-serif` (same family as `.system-info`)

Never apply sans-serif to reading content. Never apply serif to controls.

---

## HTML & CSS

No CSS frameworks. No older-browser polyfills. Modern CSS/HTML only.

### Semantic Elements

**Never use `<div>` when a semantic element exists:**

| Element | Use For |
|---------|---------|
| `<article>` | Self-contained content |
| `<section>` | Thematic grouping |
| `<nav>` | Navigation links |
| `<aside>` | Tangentially related content |
| `<main>` | Main content area |
| `<header>`, `<footer>` | Document/section headers and footers |
| `<form>` | User input |
| `<h1>`–`<h6>` | Headings |

### CSS Selectors

**Target tags, not classes** — e.g. `article`, `section > ul`, `nav a`.

Only add a class when the same tag genuinely needs different visual variants that context can't distinguish.

```css
/* Preferred */
article { ... }
article header { ... }
article > section { ... }

/* Only when necessary */
article.featured { ... }
```

### Layout

**Flexbox/grid for all layout.** No floats, no table-based layouts.

### Navigation

**Navigation = `<a>` links.** No JS history manipulation.

Dynamic content loading is fine only when it doesn't change the navigable URL state (e.g., pre-filling form fields from an API call).

## JavaScript

Vanilla JS only — no frameworks or build tools. Scripts live in `Public/Scripts/`.

### Controller Pattern

Split complex features into single-responsibility Controller classes. Each controller owns one concern (editor state, drag-and-drop, gallery, keyboard shortcuts, persistence).

```javascript
class EditorController {
    constructor({ form, titleInput, bodyTextArea }, { persistence }) {
        // Store DOM elements
        this.form = form;
        this.titleInput = titleInput;
        this.bodyTextArea = bodyTextArea;
        // Store injected dependencies
        this.persistence = persistence;
        // Bind event handlers in constructor
        this._onInput = this.onInput.bind(this);
        this._onSubmit = this.onSubmit.bind(this);
    }

    init() {
        this.titleInput.addEventListener('input', this._onInput);
        this.form.addEventListener('submit', this._onSubmit);
    }

    destroy() {
        this.titleInput.removeEventListener('input', this._onInput);
        this.form.removeEventListener('submit', this._onSubmit);
    }

    onInput(event) { /* ... */ }
    onSubmit(event) { /* ... */ }
}
```

### Conventions

- **Constructor signature**: DOM elements as first object, dependencies as second object
- **Lifecycle methods**: `init()` attaches listeners, `destroy()` removes them
- **Handler binding**: Bind handlers in constructor, store as `this._onEventName`
- **No static methods**: Even stateless operations should be instance methods on a controller, injected as a dependency — keeps everything testable and consistent

### Bootstrap Pattern

Initialize everything in `DOMContentLoaded`, wire controllers together:

```javascript
document.addEventListener('DOMContentLoaded', () => {
    // Get DOM elements
    const form = document.getElementById('post-form');
    const titleInput = document.getElementById('title');
    const bodyTextArea = document.getElementById('body');

    // Create dependencies
    const persistence = new PersistenceController({ /* ... */ });
    persistence.init();

    // Create and initialize main controller
    const editor = new EditorController(
        { form, titleInput, bodyTextArea },
        { persistence }
    );
    editor.init();

    // Create supporting controllers with callbacks
    const shortcuts = new ShortcutsController({
        onSave: () => editor.save(),
        onCancel: () => editor.discard()
    });
    shortcuts.init();

    // Cleanup on page unload if needed
    window.addEventListener('beforeunload', () => {
        editor.destroy();
        shortcuts.destroy();
        persistence.destroy();
    });
});
```

### Reference Implementation

See `Public/Scripts/post-editor.js` for a complete working example.

## Leaf Templates

Templates live in `Resources/Views/` and compose from shared fragments.

### Template Organisation

- `Shared/` — Generic, reusable UI fragments with no domain knowledge: base layouts, shared components (e.g. `alert-dialog.leaf`). ViewModels for shared templates live in `Sources/Core/Web/`.
- `Catalogue/<Type>/`, `Posts/`, `Gallery/`, etc. — Domain-specific templates. Generic-looking elements that carry domain-specific content (a title, a link to a song) still belong here.
- `Icons/` — SVG icon fragments.
- `Panels/` — Side-panel fragments loaded dynamically.

**One concern per file.** Inline UI elements (dialogs, panels, modals) that could be reused belong in their own template files, not embedded in the page template that first uses them. A good rule of thumb: if removing the element and placing it in its own file would make the host template cleaner without losing context, do it.

### Base Layout

`Shared/page.leaf` is the base layout with named slots: `main`, `toolbar`, `styles`, `scripts`.

Page templates extend via:

```leaf
#extend("Shared/page")
#export("main") {
    <article>
        <h1>#(title)</h1>
        #(content)
    </article>
}
#export("styles") {
    <link rel="stylesheet" href="#asset("/Styles/article.css")">
}
#export("scripts") {
    <script src="#asset("/Scripts/article.js")"></script>
}
```

### Leaf is the sole source of truth for HTML structure

Never construct or inject HTML elements from JavaScript. If an element needs to appear or disappear conditionally:

- **Preferred:** pre-render it in Leaf, use a CSS class toggle to show/hide (e.g., `article.editing .note-edit-area`)
- **Acceptable:** fetch a rendered HTML fragment from the server and replace the element

Do not use `document.createElement`, `innerHTML` assignments, or template literals to build structural HTML in JS. JavaScript controls *behaviour* and *state*, not *structure*.

### Template<Model> Pattern

`Template<Model>` binds a Leaf template name to a ViewModel type for compile-time safety.

```swift
Page(template: .postEditor, parser: { req in /* returns ViewModel */ })
```

### Error Recovery

Two levels:

**Per-page** — for page-specific error handling:
```swift
page.recover { error, request in
    // return fallback response
}
```

**Per-route-group** — wrap a route collection:
```swift
routes.grouped(RecoverMiddleware()).register(collection: PostsWebController())
```

## Note Editing on Detail Pages

Any catalogue detail page (song, book, movie, podcast) that supports inline note editing **MUST** export `editor.css` in its `styles` block and load `persistence.js` + `note-detail.js` in its `scripts` block:

```leaf
#export("styles"):
<link rel="stylesheet" href="#asset("/Styles/Shared/editor.css")">
#endexport

#export("scripts"):
<script src="#asset("/Scripts/Shared/persistence.js")"></script>
<script src="#asset("/Scripts/Notes/note-detail.js")"></script>
<script>
document.addEventListener('DOMContentLoaded', () => {
    new ShortcutsController([ShortcutsController.login, ShortcutsController.edit]).init();
    const notesSection = document.getElementById('notes-section');
    if (notesSection) {
        const persistence = new PersistenceController();
        new NoteDetailController({ section: notesSection }, { persistence }).init();
    }
});
</script>
#endexport
```

Without `editor.css`, the `.note-controls` / `.note-access` elements are unstyled. Without `note-detail.js`, the note edit button does nothing.

The `NoteDetailController` reads `data-notes-endpoint` from the `#notes-section` element. This is populated via `#(notesEndpoint)` in `details.leaf`. Every detail-page view model must include a `notesEndpoint: String` property set to e.g. `"/books/\(id)/notes"`.

## Static Assets

- `Public/Styles/` — CSS files
- `Public/Scripts/` — JavaScript files
- `Public/Assets/` — Images and other static assets

Link to stylesheets and scripts with `#asset`, never with a plain path:

```leaf
<link rel="stylesheet" href="#asset("/Styles/Shared/main.css")">
```

Browsers and Cloudflare keep these files for hours. The tag adds a version made from the file's contents, so a changed file has a new address and is loaded right after a deploy.

---

## Leaf Limitations

Evidence for replacing Leaf as the templating engine. These are known structural problems, not bugs to fix — they inform the Leaf replacement evaluation in `qa-backlog.md`.

### 1. No conditional logic on collection state

**Where it hit:** `ComposePopupViewModel.directURL`

The compose button on list pages should navigate directly when there is only one action, and open a popup panel when there are multiple. This is a pure rendering concern — the view model should just describe *what* to render, not *how*.

Leaf cannot branch on array counts (`sections.flatMap(\.items).count == 1`) or any non-trivial expression inside `#if`. The only way to make the template work was to pre-compute a `directURL: String?` sentinel on the model itself and encode the rendering intent there. This pollutes the model with presentation logic and forces every consumer to handle a state space that should never exist (both `directURL` and `sections` present simultaneously).

The clean Swift solution is an enum with associated values:
```swift
enum ComposeViewModel {
    case direct(url: String)
    case panel([ComposeSectionViewModel])
}
```
But Leaf sees serialised JSON, not Swift types — so `#if(compose.url):` and `#if(compose.sections):` are indistinguishable from checking any other optional field. The enum eliminates the bad state in Swift but the template branch remains the same.

### 2. Single-level `#extend` / no script injection from partials

**Where it hit:** Embedded child views that need their own `<script>` tags.

Leaf's inheritance model allows a template to `#export` a named block (e.g. `scripts`) which a parent layout `#import`s. This works for one level. However, if a child partial is included inside a page that *already* exports `scripts`, the partial cannot also contribute to that block.

Concretely: a reusable component (e.g. an interactive widget) that needs its own JS cannot declare `#export("scripts")` inside itself, because the enclosing page template owns that export. The partial's export is silently ignored. The workaround is to inline the script in the partial (breaking separation of concerns) or require every parent page to manually include the partial's script dependencies (breaking encapsulation).

A component-oriented system (React, Vue, SwiftUI-style) solves this naturally — each component declares its own dependencies and they are deduplicated at render time. Leaf has no equivalent.

**Practical consequence:** When adding a new reusable partial that needs JS, the parent page template must manually include the partial's scripts. This is enforced by the pattern in the Note Editing section above — it exists because Leaf cannot do it automatically.

### 3. No parameterised component partials

**Where it hit:** Language picker component reused across post editor, catalogue editor notes, and catalogue detail note editing.

A language picker (`<select>` with globe icon) is visually identical in every context, but the `name` attribute and the context variable path for the pre-selected value differ:

| Location | `name` | selected-state variable |
|---|---|---|
| `post-editor.leaf` | `"language"` | `#(language)` |
| `notes-editor.leaf` loop | `"notes[#(index)][language]"` | `#(note.language)` |
| `note-item.leaf` | none (JS-driven) | `#(note.editDetails.language)` |

Leaf has no parameterised include/component mechanism. `#extend` is for layout inheritance — the extended template does not receive arguments, only the full rendering context of the calling template. `#import`/`#export` are for named block slots between layout and child, not for passing values down into a partial. There is no `#set` to shadow a variable name before including a partial.

The only partial that can be cleanly extracted is the static option list (`Shared/language-options.leaf`, two `<option>` lines) because it carries no context-dependent `selected` attribute. Each call site still duplicates the `<label>`, `<select name="...">`, and `#if(...):selected#endif` lines.

**Workaround:** Normalise variable names on the view model so every partial use-site exposes the same key. This works where the partial is included at the top level but breaks inside `#for` loops, where the loop variable path (`note.language`) cannot be renamed to a top-level `language` key without preprocessing the collection on the server.

A component-oriented templating system would accept parameters at inclusion time and render the same template with different bindings. Leaf has no equivalent.
