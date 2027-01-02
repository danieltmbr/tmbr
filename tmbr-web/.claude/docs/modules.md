# Module System

The app uses a modular architecture defined in `Sources/Core/Module/`.

## Core Protocols

- **Configuration** protocol: Setup phase for dependencies, migrations, middleware
- **Module** protocol: Extends Configuration with `boot()` for route registration
- **ModuleRegistry**: Orchestrates multiple modules

## Registration

Modules are registered in `Sources/App/entrypoint.swift`:

```swift
ModuleRegistry(
    configurations: [.logging, .database, .commands, .renderer],
    modules: [.rss, .sitemap, .manifest, .authentication, .notifications,
              .gallery, .previews, .notes, .posts, .catalogue, .debug]
)
```

## Module Structure

Each module in `Sources/App/Modules/` follows this pattern:

- `ModuleName.swift` — Module definition implementing `configure()` and `boot()`
- `Models/` — Fluent database models and migrations
- `Commands/` — Business logic commands (Create, Edit, Delete, Fetch, List)
- `Routes/API/` — REST API controllers and `Responses/` DTOs
- `Routes/Web/` — Web controllers and Pages
- `Permissions/` — Permission scopes for the module
- `Payloads/` — Endpoint-specific request DTOs (API payloads, query parameters, etc.)

Response DTOs (e.g., `PostResponse`, `ImageResponse`) belong in `Routes/API/Responses/`, not in `Payloads/`. They are REST-specific objects — the API equivalent of Web Page view models.

## Web vs API Controllers

**Web controllers return HTML. API controllers return JSON. Never mix.**

- `Routes/Web/` — All handlers return `View`, `Response` (with Leaf-rendered body), or a redirect. Never return `Content`/JSON. **Exception:** metadata autofill endpoints (e.g. `GET /songs/metadata`) return JSON because they purely pre-fill form fields client-side and have no HTML representation — they are thin pass-throughs to the command layer.
- `Routes/API/` — All handlers return `Content`-conforming types (JSON). Never render Leaf templates.

When a feature needs both (e.g., a duplicate-detection lookup), implement it twice: once in the API controller returning JSON for programmatic consumers, and once in the Web controller returning a rendered Leaf fragment for the browser.

### Dynamic HTML Fragments

Web controllers can serve Leaf fragments (partial HTML, no base layout) for endpoints that the browser fetches via `fetch()` and injects into the page. This is the standard pattern for dynamic panel loading (see gallery `?embedded=true`, song duplicate dialog). Fragment endpoints:

- Live in the Web controller alongside full-page endpoints
- Return `Response` (not throwing for expected "not found" states, to avoid `RecoverMiddleware` converting them to error pages)
- Render a standalone template — not one that `#extend("Shared/page")`

## Adding a New Module

1. Create module folder with standard structure (see above)
2. Add computed property on `Commands` in `Commands+ModuleName.swift`
3. Add computed property on `PermissionScopes` in `PermissionScopes+ModuleName.swift`
4. Register module in `entrypoint.swift`

Without the computed property extensions, dot-syntax won't resolve.

## Catalogue Nested Module

Unlike other top-level modules, Catalogue (`Sources/App/Modules/Catalogue/`) contains its own inner `ModuleRegistry` with sub-modules: Books, Movies, Songs, Podcasts, and a shared Catalogue controller.

New catalogue item types are added as sub-modules inside Catalogue, not as top-level modules. See `database.md` for adding new catalogue item types.

## Libraries

- **Core** (`Sources/Core/`) — Shared utilities: Module system, Page pattern, Form handling, Markdown, Validation
- **AuthKit** (`Sources/AuthKit/`) — Authentication with Apple Sign-In, User model, Permission system

## Command Pattern

Business logic is decoupled from HTTP handlers via composable, single-responsibility commands.

### Access Pattern

```swift
request.commands.posts.create(input)
```

### Critical Rule

**Always use `request.commandDB`**, never `application.db`. This is a `@TaskLocal` database instance that enables transaction support.

### Transactions

When multiple commands need to run atomically:

```swift
request.commands.transaction { commands in
    let song = try await commands.songs.create(songInput)
    let notes = try await commands.notes.batchCreate(notesInput)
    return SongResponse(song: song, notes: notes)
}
```

The transaction sets `CommandContext.database` (a `@TaskLocal`) to the transaction DB. Since all commands read from `request.commandDB`, they transparently participate in the transaction. Outside a transaction, `commandDB` falls back to `application.db`. Nested transaction calls detect an existing transaction and reuse it.

### Command Input Types

Commands define their own `Input` types, not API payloads. The same command is reused by both API and Web controllers. The caller maps its endpoint-specific payload into the command's input type.

### Generic Commands

`Sources/App/Commands/` has generic fetch, edit and delete commands. Use them when a command only finds the model, checks the permission and does the one thing:

```swift
delete: CommandFactory<PostID, Void> = .delete(\.posts, permission: \.delete)

PlainCommand.fetch(
    database: request.commandDB,
    readPermission: request.permissions.posts.access,
    writePermission: request.permissions.posts.edit,
    load: \.$attachment, \.$quotes
)
```

Write a dedicated command when there is more to it: the permission filters a query (`fetchNote`, `fetchQuote`), needs a relation loaded first (`fetchPreview`), or other data has to go too (`deleteImage`).

### Gallery: Image Addresses

Use `image.path`, `image.thumbnailPath` and `image.pagePath` (the smaller version for pages, if there is one) in view models and responses. They are relative to the origin of the site, so never build image addresses from the request's host. The Markdown of posts and notes has the path too.

Whatever is read outside the site adds the address: the native app resolves paths against its `apiBaseURL`, and the RSS feeds use `MarkdownFormatter.feed(siteURL:)`. Older posts have images with the full address, which still work.

An editor submits the ID of an image that is already in the gallery. `artwork-source-url` is only for addresses on other sites, which are downloaded on save.

### Gallery: Resolving External Artwork

When an editor receives an external image URL (e.g. from metadata autofill), always
look it up before fetching — `sourceURL` is recorded on every image for deduplication:

```swift
private func resolveArtwork(url: String, on req: Request) async throws -> ImageID? {
    if let existing = try await req.commands.gallery.lookup(url) {
        return try existing.requireID()
    }
    let image = try await req.commands.gallery.addFromURL(AddImageFromURLInput(url: url, alt: "..."))
    return try image.requireID()
}
```

This pattern must be replicated in every catalogue editor that supports external artwork.

### Gallery: Photos in Text

Pages render posts and notes with `request.markdownFormatter(for: texts)`, not `MarkdownFormatter.html`. It looks up all their photos in one query, shows their page version, and keeps their place so the text doesn't move when they load.

`ImageDescriptionMiddleware` saves the description a photo gets in a post or note (`![A description](/gallery/data/…)`) in the gallery too, if the photo belongs to the writer and has no description there yet. It never replaces one.

### Adding Commands to a Module

1. Define command structs with `Input` types
2. Create `CommandFactory` statics for each command
3. Add computed property on `Commands` in `Commands+ModuleName.swift`

## Requests In and Out

- **Writes come from this site.** `SameOriginMiddleware` rejects a signed-in `POST`, `PUT`, `PATCH` or `DELETE` that another site made. It covers every route, so new ones need nothing. Forms still carry their `_csrf` token.
- **Addresses people enter are loaded with `request.publicWebClient`**, never `request.client`. It only reaches the public internet.
- **Search terms and addresses are values.** Use `query.filter(\.$title, contains: term)` or `\(bind:)`, never `.sql(unsafeRaw:)` with input.

## Permission Pattern

Permissions follow the same composable pattern as commands.

### Access Pattern

```swift
request.permissions.posts.create
```

### Permission Types

- **`Permission<Input>`** — Returns `User?`. For public endpoints with auth-aware behavior (e.g., listing posts returns only published for anonymous, includes drafts for author).
- **`AuthPermission<Input>`** — Returns `User` (non-optional). For private endpoints. Throws `.unauthorized` if no user, `.forbidden` if wrong role.

### Injection and Grant

Inject permissions into commands via `CommandFactory`:

```swift
CreatePostCommand(
    database: request.commandDB,
    permission: request.permissions.posts.create
)
```

Inside the command, `grant()` enforces authorization and provides the user:

```swift
let user = try await permission.grant()
let post = Post(authorID: user.userID, ...)
```

### Adding Permissions to a Module

1. Create scope struct in `PermissionScopes+ModuleName.swift`
2. Add computed property on `PermissionScopes` returning the scope
3. Define static permissions in `Permission+ModuleName.swift`
