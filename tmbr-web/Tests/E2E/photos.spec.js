const { test, expect } = require('@playwright/test');

const sizes = { a: [1200, 800], b: [600, 900], c: [800, 800], d: [1200, 800], e: [600, 900], f: [1600, 900] };

test.beforeEach(async ({ context, baseURL }) => {
    const [name, ...value] = process.env.E2E_COOKIE.split('=');
    await context.addCookies([{ name, value: value.join('='), url: baseURL }]);
    await context.route(/\/test-photos\/\w\.svg$/, route => {
        const [width, height] = sizes[route.request().url().match(/(\w)\.svg$/)[1]];
        return route.fulfill({
            contentType: 'image/svg+xml',
            body: `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}"><rect width="100%" height="100%" fill="teal"/></svg>`,
        });
    });
});

const photos = names => [...names].map(name => `![](/test-photos/${name}.svg)`).join('\n');

/** Saves a post with this text, opens it and waits for its photos. */
async function openPost(page, body) {
    await page.goto('/posts/new');
    await page.fill('#editor-post-title', 'Photos');
    await page.fill('#editor-post-body', body);
    await page.click('#editor-post-save');
    await expect(page).toHaveURL(/\/posts\/\d+$/);
    await page.waitForFunction(() => [...document.querySelectorAll('.writing img')].every(image => image.complete && image.naturalWidth));
}

const columns = page => page.locator('.writing span[gallery]').evaluate(
    gallery => getComputedStyle(gallery).gridTemplateColumns.split(' ').length);
const pageWidth = page => page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);

test('a grid has the number of columns in the tag, and fewer on a phone', async ({ page }) => {
    await openPost(page, `^[${photos('abcd')}](gallery: 4)`);
    await expect(page.locator('.writing span[gallery] > img')).toHaveCount(4);
    expect(await columns(page)).toBe(4);
    await page.setViewportSize({ width: 390, height: 844 });
    expect(await columns(page)).toBe(2);
});

test('a row scrolls sideways between the edges of the text, and the page does not', async ({ page }) => {
    await openPost(page, `^[${photos('abcdef')}](gallery: row)`);
    for (const width of [1200, 390]) {
        await page.setViewportSize({ width, height: 844 });
        expect(await pageWidth(page)).toBe(0);
        const edges = await page.locator('.writing span[gallery]').evaluate(async row => {
            const text = row.closest('.writing').getBoundingClientRect();
            const start = row.firstElementChild.getBoundingClientRect().left - text.left;
            row.scrollLeft = row.scrollWidth;
            await new Promise(resolve => setTimeout(resolve, 300));
            const end = row.lastElementChild.getBoundingClientRect().right - text.right;
            return { start, end, scrolled: row.scrollLeft };
        });
        expect(edges.scrolled).toBeGreaterThan(0);
        expect(Math.abs(edges.start)).toBeLessThan(2);
        expect(Math.abs(edges.end)).toBeLessThan(2);
        await page.reload();
    }
});

for (const { order, delay } of [
    { order: 'first to last', delay: index => index * 150 },
    { order: 'last to first', delay: index => (3 - index) * 150 },
]) {
    for (const width of [1470, 390]) {
        test(`a row stays at its first photo while the photos load ${order}, ${width} px`, async ({ page }) => {
            const names = 'bebe'.split('').map((name, index) => `${name}.svg?${index}`);
            await page.route(/\/test-photos\/\w\.svg\?\d$/, async route => {
                const url = route.request().url();
                await new Promise(resolve => setTimeout(resolve, delay(Number(url.slice(-1)))));
                await route.fulfill({
                    contentType: 'image/svg+xml',
                    body: '<svg xmlns="http://www.w3.org/2000/svg" width="600" height="800"><rect width="100%" height="100%" fill="teal"/></svg>',
                });
            });
            await page.setViewportSize({ width, height: 844 });
            await openPost(page, `^[${names.map(name => `![](/test-photos/${name})`).join('\n')}](gallery: row)`);

            const row = page.locator('.writing span[gallery]');
            const start = () => row.evaluate(row => Math.round(
                row.firstElementChild.getBoundingClientRect().left - row.closest('.writing').getBoundingClientRect().left));
            await page.waitForTimeout(300);
            expect(await start()).toBe(0);

            await row.hover();
            await page.mouse.wheel(3000, 0);
            await expect.poll(start).toBeLessThan(-100);
            await page.waitForTimeout(500);
            await page.mouse.wheel(-3000, 0);
            await page.waitForTimeout(700);
            expect(await start()).toBe(0);
        });
    }
}

test('a grid can be a row on a phone', async ({ page }) => {
    await openPost(page, `^[${photos('abcd')}](gallery: 4, phone: row)`);
    const gallery = page.locator('.writing span[gallery]');
    await expect(gallery).toHaveCSS('display', 'grid');
    await page.setViewportSize({ width: 390, height: 844 });
    await expect(gallery).toHaveCSS('display', 'flex');
});

test('a single photo is at most 480 px tall, and a quote is set apart', async ({ page }) => {
    await openPost(page, `Before\n\n> A quote\n\nAfter\n\n${photos('b')}`);
    const height = await page.locator('.writing img').evaluate(image => image.getBoundingClientRect().height);
    expect(height).toBeLessThanOrEqual(480);
    const [above, below, groups] = await page.locator('.writing > blockquote').evaluate(quote => {
        const box = quote.getBoundingClientRect();
        const probe = document.body.appendChild(document.createElement('div'));
        probe.style.height = 'var(--gap-groups)';
        const groups = probe.getBoundingClientRect().height;
        probe.remove();
        return [
            box.top - quote.previousElementSibling.getBoundingClientRect().bottom,
            quote.nextElementSibling.getBoundingClientRect().top - box.bottom,
            groups,
        ];
    });
    expect(above).toBeCloseTo(groups, 0);
    expect(below).toBeCloseTo(groups, 0);
});

test('the viewer opens the tapped photo, moves with the arrow keys and closes where the page was', async ({ page }) => {
    await openPost(page, `${'Text\n\n'.repeat(30)}^[${photos('abc')}](gallery: 3)\n\n${'Text\n\n'.repeat(30)}`);
    const photo = page.locator('.writing img').nth(1);
    await photo.scrollIntoViewIfNeeded();
    const scrolled = await page.evaluate(() => scrollY);
    expect(scrolled).toBeGreaterThan(0);

    const viewer = page.locator('#photo-viewer');
    const count = page.locator('#photo-viewer-count');
    await photo.click();
    await expect(viewer).toBeVisible();
    await expect(count).toHaveText('2 / 3');
    await expect(page.locator('#photo-viewer-strip img').nth(1)).toBeInViewport();

    await page.keyboard.press('ArrowRight');
    await expect(count).toHaveText('3 / 3');
    await expect(page.locator('#photo-viewer-strip img').nth(2)).toBeInViewport();
    await expect(page.locator('#photo-viewer-next')).toBeDisabled();

    await page.keyboard.press('Escape');
    await expect(viewer).toBeHidden();
    expect(await page.evaluate(() => scrollY)).toBe(scrolled);

    await photo.focus();
    await page.keyboard.press('Enter');
    await expect(count).toHaveText('2 / 3');
    await page.click('#photo-viewer-close');
    await expect(viewer).toBeHidden();
});

for (const { names, expected } of [
    { names: ['a'], expected: '![a](/test-photos/a.svg)' },
    { names: ['a', 'b', 'c'], expected: '^[![a](/test-photos/a.svg)\n![b](/test-photos/b.svg)\n![c](/test-photos/c.svg)](gallery: 3)' },
    { names: ['a', 'b', 'c', 'd'], expected: '^[![a](/test-photos/a.svg)\n![b](/test-photos/b.svg)\n![c](/test-photos/c.svg)\n![d](/test-photos/d.svg)](gallery: 2)' },
]) {
    test(`dropping ${names.length} photo(s) in the editor`, async ({ page }) => {
        await page.route('**/gallery', route => {
            const name = route.request().postData().match(/filename="(\w)\.png"/)[1];
            return route.fulfill({ contentType: 'text/plain', body: `![${name}](/test-photos/${name}.svg)` });
        });
        await page.goto('/posts/new');
        await page.evaluate(names => {
            const dataTransfer = new DataTransfer();
            names.forEach(name => dataTransfer.items.add(new File(['x'], `${name}.png`, { type: 'image/png' })));
            window.dispatchEvent(new DragEvent('drop', { dataTransfer, bubbles: true, cancelable: true }));
        }, names);
        await expect(page.locator('#editor-post-body')).toHaveValue(`${expected}\n`);
    });
}

test('a photo in a note opens too, also with the keyboard after the note was edited', async ({ page }) => {
    await page.goto('/songs/new');
    await page.fill('#editor-title', 'Photos');
    await page.fill('#editor-artist', 'Someone');
    await page.locator('.note-wrapper textarea').first().fill(photos('a'));
    await page.click('#editor-post-save');
    await expect(page).toHaveURL(/\/songs\/\d+$/);

    const viewer = page.locator('#photo-viewer');
    const photo = page.locator('.note-body img');
    await photo.click();
    await expect(viewer).toBeVisible();
    await expect(page.locator('#photo-viewer-count')).toBeHidden(); // it is the only photo
    await page.keyboard.press('Escape');
    await expect(viewer).toBeHidden();

    await page.click('article.note button[aria-label="Edit note"]');
    await page.fill('article.note textarea', photos('b'));
    await page.locator('article.note textarea').blur();
    await expect(photo).toHaveAttribute('src', '/test-photos/b.svg');
    await photo.focus();
    await page.keyboard.press('Enter');
    await expect(viewer).toBeVisible();
    await expect(page.locator('#photo-viewer-strip img')).toHaveAttribute('src', /b\.svg$/);
});

for (const width of [1200, 390]) {
    test(`uploaded photos keep their place until they load, ${width} px`, async ({ page }) => {
        await page.setViewportSize({ width, height: 1200 });
        await page.goto('/posts/new');
        // A portrait photo on its own, then a portrait and a landscape one in a row.
        const drop = sizes => page.evaluate(async sizes => {
            const dataTransfer = new DataTransfer();
            for (const [index, [width, height]] of sizes.entries()) {
                const canvas = Object.assign(document.createElement('canvas'), { width, height });
                const blob = await new Promise(resolve => canvas.toBlob(resolve, 'image/png'));
                dataTransfer.items.add(new File([blob], `${index}.png`, { type: 'image/png' }));
            }
            window.dispatchEvent(new DragEvent('drop', { dataTransfer, bubbles: true, cancelable: true }));
        }, sizes);
        const body = page.locator('#editor-post-body');
        await drop([[900, 1200]]);
        await expect(body).toHaveValue(/^!\[\]\(.*\/gallery\/data\/.*\)\n$/);
        const single = await body.inputValue();
        await body.fill('');
        await drop([[900, 1200], [1200, 900]]);
        await expect(body).toHaveValue(/^\^\[!\[\]\(.*data.*\)\n!\[\]\(.*data.*\)\]\(gallery: 2\)\n$/);
        const row = (await body.inputValue()).replace('gallery: 2', 'gallery: row');
        await body.fill(`${single}\nBetween\n\n${row}\nEnd`);
        await page.fill('#editor-post-title', 'Uploaded');

        let load;
        const loading = new Promise(resolve => load = resolve);
        await page.route('**/gallery/data/*', async route => {
            await loading;
            const response = await route.fetch({ url: new URL(new URL(route.request().url()).pathname, page.url()).href });
            await route.fulfill({ response });
        });
        await page.click('#editor-post-save', { noWaitAfter: true });
        await expect(page.locator('.writing img')).toHaveCount(3);
        const layout = () => page.locator('.writing :is(p, img)').evaluateAll(all => all.map(element => {
            const { x, y, width, height } = element.getBoundingClientRect();
            return [x, y, width, height].map(Math.round);
        }));
        await page.evaluate(() => document.fonts.ready.then(() => {}));
        const before = await layout();
        expect(before[1].slice(2)).toEqual(width === 1200 ? [360, 480] : [350, 467]);

        load();
        await page.locator('.writing img').last().scrollIntoViewIfNeeded();
        await page.waitForFunction(() => [...document.querySelectorAll('.writing img')].every(image => image.naturalWidth));
        await page.evaluate(() => { scrollTo(0, 0); document.querySelector('.writing span[gallery]').scrollLeft = 0; });
        expect(await layout()).toEqual(before);
    });
}

test('a large photo has a smaller version on the page, and the viewer loads the original', async ({ page }) => {
    await page.goto('/posts/new');
    await page.evaluate(async () => {
        const canvas = Object.assign(document.createElement('canvas'), { width: 2400, height: 1800 });
        canvas.getContext('2d').fillRect(0, 0, 2400, 1800);
        const blob = await new Promise(resolve => canvas.toBlob(resolve, 'image/jpeg'));
        const dataTransfer = new DataTransfer();
        dataTransfer.items.add(new File([blob], 'a.jpg', { type: 'image/jpeg' }));
        window.dispatchEvent(new DragEvent('drop', { dataTransfer, bubbles: true, cancelable: true }));
    });
    await expect(page.locator('#editor-post-body')).toHaveValue(/gallery\/data/);
    await page.fill('#editor-post-title', 'Large');

    let load;
    const loading = new Promise(resolve => load = resolve);
    await page.route('**/gallery/data/*', async route => {
        const url = new URL(new URL(route.request().url()).pathname, page.url()).href;
        if (!url.includes('/page-')) await loading;
        await route.fulfill({ response: await route.fetch({ url }) });
    });
    await page.click('#editor-post-save');
    const photo = page.locator('.writing img');
    const loadedWidth = image => image.evaluate(image => image.naturalWidth);
    await expect.poll(() => loadedWidth(photo)).toBe(1200);

    await photo.click();
    const large = page.locator('#photo-viewer-strip img');
    await expect.poll(() => loadedWidth(large)).toBe(1200);
    const before = await large.boundingBox();
    load();
    await expect.poll(() => loadedWidth(large)).toBe(2400);
    expect(await large.boundingBox()).toEqual(before);
});
