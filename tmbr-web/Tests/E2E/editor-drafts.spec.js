const { test, expect } = require('@playwright/test');

test.beforeEach(async ({ context, baseURL }) => {
    await context.route(/\/(metadata|lookup)\?/, route => route.fulfill({ status: 404 })); // these fetch other websites
    const [name, ...value] = process.env.E2E_COOKIE.split('=');
    await context.addCookies([{ name, value: value.join('='), url: baseURL }]);
});

const stored = (page, key) => page.evaluate(key => localStorage.getItem(key), key);

const editors = [
    { name: 'post', path: '/posts/new', key: 'editor:post:new', title: '#editor-post-title', saved: /\/posts\/\d+$/,
      fill: async page => {
          await page.fill('#editor-post-body', 'The body');
          await page.selectOption('#editor-post-type', 'poem');
      } },
    { name: 'untyped item', path: '/catalogue/new', key: 'editor:catalogue:new', title: '#editor-title', saved: /\/catalogue\/item\/[\w-]+$/,
      fill: page => page.fill('#editor-category', 'recipe') },
    { name: 'song', path: '/songs/new', key: 'editor:song:new', title: '#editor-title', saved: /\/songs\/\d+$/,
      fill: page => page.fill('#editor-artist', 'Someone') },
    { name: 'music', path: '/music/new', key: 'editor:music:new', title: '#editor-title', saved: /\/songs\/\d+$/,
      fill: page => page.fill('#editor-song-artist', 'Someone') },
];

// The last two are what browsers that used the site before May 2026 can have in storage.
const markers = [null, 'editor:post:new', 'editor:song:new'];

for (const editor of editors) {
    for (const marker of markers) {
        test(`${editor.name}: the editor is empty after saving (stored marker: ${marker})`, async ({ page }) => {
            await page.goto(editor.path);
            if (marker) await page.evaluate(marker => localStorage.setItem('editor:pendingClear', marker), marker);

            for (const title of ['First', 'Second']) {
                await page.goto(editor.path);
                await expect(page.locator(editor.title)).toHaveValue('');
                await page.fill(editor.title, title);
                await editor.fill(page);
                expect(await stored(page, editor.key)).toContain(title);

                await page.click('button[type="submit"]');
                await expect(page).toHaveURL(editor.saved);
            }

            await page.goto(editor.path);
            await expect(page.locator(editor.title)).toHaveValue('');
        });
    }

    test(`${editor.name}: the saved page clears the draft without waiting for the editor to open`, async ({ page }) => {
        await page.goto(editor.path);
        await page.fill(editor.title, 'Saved');
        await editor.fill(page);
        await page.click('button[type="submit"]');
        await expect(page).toHaveURL(editor.saved);
        expect(await stored(page, editor.key)).toBeNull();
    });

    test(`${editor.name}: an unsaved draft is kept`, async ({ page }) => {
        await page.goto(editor.path);
        await page.fill(editor.title, 'Unsaved');
        await page.goto('/');
        await page.goto(editor.path);
        await expect(page.locator(editor.title)).toHaveValue('Unsaved');
    });
}

test('a marker in the old format does not stop the next one from working', async ({ page }) => {
    await page.goto('/posts/new');
    const cleared = await page.evaluate(() => {
        localStorage.setItem('editor:pendingClear', 'editor:song:new');
        const persistence = new PersistenceController();
        persistence.save('editor:post:new', { title: 'Saved' });
        persistence.markPendingClear('editor:post:new');
        return persistence.clearIfPending('editor:post:new') && persistence.load('editor:post:new') === null;
    });
    expect(cleared).toBe(true);
});

test.describe('editing an untyped item', () => {
    const note = (page, index) => page.locator('.note-wrapper').nth(index);

    /** Creates an item with two notes and opens its editor. */
    async function openEditor(page) {
        await page.goto('/catalogue/new');
        await page.fill('#editor-title', 'Goulash');
        await page.fill('#editor-category', 'recipe');
        await note(page, 0).locator('textarea').fill('Note one');
        await note(page, 0).locator('textarea').blur();
        await note(page, 1).locator('textarea').fill('Note two');
        await page.click('button[type="submit"]');
        await expect(page).toHaveURL(/\/catalogue\/item\/[\w-]+$/);
        const url = `${page.url()}/edit`;
        await page.goto(url);
        return url;
    }

    test('changes survive leaving the page, and are gone from storage after saving', async ({ page }) => {
        const url = await openEditor(page);
        const deleted = await note(page, 0).locator('textarea').inputValue();
        const kept = await note(page, 1).locator('textarea').inputValue();
        await page.fill('#editor-title', 'Fish soup');
        await page.fill('#editor-subtitle', 'From Szeged');
        await note(page, 0).locator('.note-toggle').click();
        await note(page, 1).locator('textarea').fill(`${kept}, edited`);
        await note(page, 1).locator('select').selectOption('hu');
        await note(page, 2).locator('textarea').fill('Note three');

        await page.locator('form#editor-form').evaluate(() => document.querySelector('main nav a, main header a').click());
        await page.waitForURL(target => !target.href.endsWith('/edit'));
        await page.goto(url);

        await expect(page.locator('#editor-title')).toHaveValue('Fish soup');
        await expect(page.locator('#editor-subtitle')).toHaveValue('From Szeged');
        await expect(note(page, 0)).toHaveClass(/deleted/);
        await expect(note(page, 1).locator('textarea')).toHaveValue(`${kept}, edited`);
        await expect(note(page, 1).locator('select')).toHaveValue('hu');
        await expect(note(page, 2).locator('textarea')).toHaveValue('Note three');

        await page.click('button[type="submit"]');
        await expect(page).toHaveURL(/\/catalogue\/item\/[\w-]+$/);
        expect(await page.evaluate(() => Object.keys(localStorage).filter(key => key.startsWith('editor:catalogue:')))).toEqual([]);

        await page.goto(url);
        await expect(page.locator('#editor-title')).toHaveValue('Fish soup');
        const bodies = await page.locator('.note-wrapper textarea').evaluateAll(all => all.map(t => t.value).filter(Boolean));
        expect(bodies.sort()).toEqual([`${kept}, edited`, 'Note three'].sort());
        expect(bodies).not.toContain(deleted);
    });

    test('a draft of an older version is dropped', async ({ page, context }) => {
        const url = await openEditor(page);
        await page.fill('#editor-title', 'Draft title');

        const other = await context.browser().newContext({ storageState: { cookies: await context.cookies(), origins: [] } });
        const otherPage = await other.newPage();
        await otherPage.goto(url);
        await otherPage.fill('#editor-title', 'Newer title');
        await otherPage.click('button[type="submit"]');
        await expect(otherPage).toHaveURL(/\/catalogue\/item\/[\w-]+$/);
        await other.close();

        await page.goto(url);
        await expect(page.locator('#editor-title')).toHaveValue('Newer title');
    });

    test('a failed save keeps the notes, without doubling new ones', async ({ page }) => {
        const url = await openEditor(page);
        await page.fill('#editor-title', ' ');
        await note(page, 0).locator('.note-toggle').click();
        await note(page, 2).locator('textarea').fill('Note three');
        await page.click('button[type="submit"]');
        await expect(page.locator('.editor-error')).toContainText('Title is required');

        await expect(note(page, 0)).toHaveClass(/deleted/);
        await page.fill('#editor-title', 'Goulash again');
        await page.click('button[type="submit"]');
        await expect(page).toHaveURL(/\/catalogue\/item\/[\w-]+$/);

        await page.goto(url);
        await expect(page.locator('#editor-title')).toHaveValue('Goulash again');
        const bodies = await page.locator('.note-wrapper textarea').evaluateAll(all => all.map(t => t.value).filter(Boolean));
        expect(bodies).toHaveLength(2);
        expect(bodies).toContain('Note three');
    });
});

test('a new post is an essay unless changed, and is found by the filter of its type', async ({ page }) => {
    await page.goto('/posts/new');
    await page.fill('#editor-post-title', 'Typed post');
    await page.fill('#editor-post-body', 'The body');
    await page.check('#editor-post-published');
    const icons = page.locator('.post-type-picker > svg');
    await expect(page.locator('#editor-post-type')).toHaveValue('essay');
    await expect(icons.first()).toBeHidden();
    await expect(icons.last()).toBeVisible();

    await page.selectOption('#editor-post-type', 'poem');
    await expect(icons.first()).toBeVisible();
    await expect(icons.last()).toBeHidden();
    await page.click('#editor-post-save');
    await expect(page).toHaveURL(/\/posts\/\d+$/);

    const post = page.locator('.post-title', { hasText: 'Typed post' });
    await page.goto('/posts');
    await expect(post).toBeVisible();
    await page.click('#filter-open');
    await page.uncheck('#filter-panel-poem');
    await page.click('main > section > header > h1');
    await expect(page).toHaveURL(/types=essay/);
    await expect(post).toHaveCount(0);

    await page.click('#filter-open');
    await expect(page.locator('#filter-panel-poem')).not.toBeChecked();
    await page.check('#filter-panel-poem');
    await page.uncheck('#filter-panel-essay');
    await page.click('main > section > header > h1');
    await expect(page).toHaveURL(/types=poem/);
    await expect(post).toBeVisible();
});

test('a new post is saved as a draft unless Publish is ticked', async ({ page }) => {
    const publish = page.locator('#editor-post-published');
    await page.goto('/posts/new');
    await expect(publish).not.toBeChecked();
    await page.fill('#editor-post-title', 'Not ready yet');
    await page.click('#editor-post-save');
    await expect(page).toHaveURL(/\/posts\/\d+$/);
    const url = `${page.url()}/edit`;

    await page.goto('/posts');
    await expect(page.getByText('Not ready yet')).toHaveCount(0);
    await page.goto('/drafts');
    await expect(page.getByText('Not ready yet')).toBeVisible();
    await page.goto(url);
    await expect(publish).not.toBeChecked();
});

test.describe('editing a post', () => {
    async function openEditor(page) {
        await page.goto('/posts/new');
        await page.fill('#editor-post-title', 'Original');
        await page.fill('#editor-post-body', 'First line\nSecond line');
        await page.selectOption('#editor-post-type', 'essay');
        await page.click('#editor-post-save');
        await expect(page).toHaveURL(/\/posts\/\d+$/);
        const url = `${page.url()}/edit`;
        await page.goto(url);
        return url;
    }

    test('changes survive leaving the page, and are gone from storage after saving', async ({ page }) => {
        const url = await openEditor(page);
        await page.fill('#editor-post-title', 'Changed');
        await page.fill('#editor-post-body', 'Rewritten');
        await page.selectOption('#editor-post-language', 'hu');
        await page.selectOption('#editor-post-type', 'poem');
        await page.check('#editor-post-published');
        await page.goto('/');
        await page.goto(url);

        await expect(page.locator('#editor-post-title')).toHaveValue('Changed');
        await expect(page.locator('#editor-post-body')).toHaveValue('Rewritten');
        await expect(page.locator('#editor-post-language')).toHaveValue('hu');
        await expect(page.locator('#editor-post-type')).toHaveValue('poem');
        await expect(page.locator('#editor-post-published')).toBeChecked();

        await page.click('#editor-post-save');
        await expect(page).toHaveURL(/\/posts\/\d+$/);
        expect(await page.evaluate(() => Object.keys(localStorage).filter(key => /^editor:post:\d/.test(key)))).toEqual([]);
        await page.goto(url);
        await expect(page.locator('#editor-post-body')).toHaveValue('Rewritten');
    });

    test('a draft of an older version is dropped', async ({ page }) => {
        const url = await openEditor(page);
        await page.fill('#editor-post-title', 'Draft title');
        const draft = await page.evaluate(() => ({ ...localStorage }));
        await page.fill('#editor-post-title', 'Newer title');
        await page.click('#editor-post-save');
        await expect(page).toHaveURL(/\/posts\/\d+$/);
        await page.evaluate(draft => Object.entries(draft).forEach(([key, value]) => localStorage.setItem(key, value)), draft);

        await page.goto(url);
        await expect(page.locator('#editor-post-title')).toHaveValue('Newer title');
    });
});

const typedItems = [
    { type: 'song', title: '#editor-title', fields: { '#editor-artist': 'Someone', '#editor-album': 'An album', '#editor-genre': 'Folk' } },
    { type: 'album', title: '#editor-title', fields: { '#editor-artist': 'Someone', '#editor-genre': 'Folk' } },
    { type: 'playlist', title: '#editor-title', fields: { '#editor-description': 'For running' } },
    { type: 'book', title: '#editor-title', fields: { '#editor-author': 'Someone', '#editor-genre': 'Poetry' } },
    { type: 'movie', title: '#editor-title', fields: { '#editor-director': 'Someone', '#editor-genre': 'Drama' } },
    { type: 'podcast', title: '#editor-title', fields: { '#editor-show-title': 'A show', '#editor-genre': 'Talk' } },
];

for (const { type, title, fields } of typedItems) {
    test(`editing a ${type}: changes survive leaving the page, and are gone from storage after saving`, async ({ page }) => {
        const note = index => page.locator('.note-wrapper').nth(index).locator('textarea');
        const link = page.locator('input.resource-url').first();
        const saved = new RegExp(`/${type}s/\\d+$`);

        await page.goto(`/${type}s/new`);
        await page.fill(title, 'Original');
        for (const [field, value] of Object.entries(fields)) await page.fill(field, value);
        await note(0).fill('A note');
        await page.click('#editor-post-save');
        await expect(page).toHaveURL(saved);
        const url = `${page.url()}/edit`;

        await page.goto(url);
        await page.fill(title, 'Changed');
        for (const [field, value] of Object.entries(fields)) await page.fill(field, `${value}, changed`);
        await link.fill('https://example.com/changed');
        await note(0).fill('A note, changed');
        await note(1).fill('Another note');
        await page.goto('/');
        await page.goto(url);

        const expectChanges = async () => {
            await expect(page.locator(title)).toHaveValue('Changed');
            for (const [field, value] of Object.entries(fields)) await expect(page.locator(field)).toHaveValue(`${value}, changed`);
            await expect(link).toHaveValue('https://example.com/changed');
            const notes = await page.locator('.note-wrapper textarea').evaluateAll(all => all.map(t => t.value).filter(Boolean));
            expect(notes.sort()).toEqual(['A note, changed', 'Another note']);
        };
        await expectChanges();

        await page.click('#editor-post-save');
        await expect(page).toHaveURL(saved);
        expect(await page.evaluate(() => Object.keys(localStorage).filter(key => /^editor:\w+:\d/.test(key)))).toEqual([]);
        await page.goto(url);
        await expectChanges();
    });
}

test('editing a song: new artwork survives leaving the page', async ({ page }) => {
    await page.goto('/songs/new');
    await page.fill('#editor-title', 'Original');
    await page.fill('#editor-artist', 'Someone');
    await page.click('#editor-post-save');
    await expect(page).toHaveURL(/\/songs\/\d+$/);
    const url = `${page.url()}/edit`;

    const artwork = 'https://example.com/artwork.png';
    await page.route(/\/songs\/metadata\?/, route => route.fulfill({ json: { artwork } }));
    await page.goto(url);
    await page.locator('input.resource-url').first().fill('https://example.com/song');
    await page.locator('input.resource-url').first().blur();
    await expect(page.locator('#editor-artwork-source-url')).toHaveValue(artwork);
    await page.goto('/');
    await page.goto(url);
    await expect(page.locator('#editor-artwork-source-url')).toHaveValue(artwork);
});

test.describe('images', () => {
    const png = { name: 'photo.png', mimeType: 'image/png', buffer: Buffer.from(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==', 'base64'
    ) };

    const drop = (page, selector) => page.evaluate(({ selector, base64 }) => {
        const bytes = Uint8Array.from(atob(base64), character => character.charCodeAt(0));
        const dataTransfer = new DataTransfer();
        dataTransfer.items.add(new File([bytes], 'photo.png', { type: 'image/png' }));
        document.querySelector(selector).dispatchEvent(new DragEvent('drop', { bubbles: true, cancelable: true, dataTransfer }));
    }, { selector, base64: png.buffer.toString('base64') });

    test('an image picked from the gallery has its full address in the text', async ({ page, baseURL }) => {
        const upload = await page.request.post('/gallery', { headers: { Origin: baseURL }, multipart: { image: png, alt: 'A photo' } });
        expect(upload.status()).toBe(200);
        await page.goto('/posts/new');
        await page.click('#gallery-open');
        await page.locator('.gallery-item').first().click();
        await expect(page.locator('#editor-post-body')).toHaveValue(new RegExp(`!\\[.*\\]\\(${baseURL}/gallery/data/[^)]+\\)`));
    });

    test('an untyped item keeps its image when it is saved again, and can lose it', async ({ page }) => {
        const image = page.locator('#artwork-image');
        const imageID = page.locator('#editor-artwork-id');
        await page.goto('/catalogue/new');
        await page.fill('#editor-title', 'Goulash');
        await page.fill('#editor-category', 'recipe');
        await drop(page, '#artwork-placeholder');
        await expect(imageID).toHaveValue(/\d+/);
        const id = await imageID.inputValue();
        await page.click('button[type="submit"]');
        await expect(page).toHaveURL(/\/catalogue\/item\/[\w-]+$/);
        const url = `${page.url()}/edit`;

        await page.goto(url);
        await expect(imageID).toHaveValue(id);
        await page.fill('#editor-title', 'Fish soup');
        await page.click('button[type="submit"]');
        await expect(page).toHaveURL(/\/catalogue\/item\/[\w-]+$/);
        await page.goto(url);
        await expect(imageID).toHaveValue(id);
        await expect(image).toHaveAttribute('src', /^\/gallery\/data\//);

        // Removing the image survives leaving the page.
        await page.locator('#artwork-clear').dispatchEvent('click');
        await page.goto('/');
        await page.goto(url);
        await expect(imageID).toHaveValue('');
        await expect(page.locator('#artwork-placeholder')).toHaveClass(/empty/);
        await page.click('button[type="submit"]');
        await expect(page).toHaveURL(/\/catalogue\/item\/[\w-]+$/);
        await page.goto(url);
        await expect(imageID).toHaveValue('');
    });
});
