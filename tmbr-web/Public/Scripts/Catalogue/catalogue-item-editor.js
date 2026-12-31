document.addEventListener('DOMContentLoaded', () => {
    const form = document.getElementById('editor-form');
    if (!form) return;

    const isNew = form.action.endsWith('/new');

    const urlInput         = document.getElementById('editor-url');
    const titleInput       = document.getElementById('editor-title');
    const subtitleInput    = document.getElementById('editor-subtitle');
    const categoryInput    = document.getElementById('editor-category');
    const statusEl         = document.getElementById('autofill-status');
    const resourcesSection = document.getElementById('resources-section');
    const detailsSection   = document.getElementById('details-section');
    const notesSection     = document.getElementById('notes-section');

    const artwork = new ArtworkController(
        {
            hiddenInput:      document.getElementById('editor-artwork-id'),
            externalUrlInput: document.getElementById('editor-artwork-source-url'),
            placeholder:      document.getElementById('artwork-placeholder'),
            imageEl:          document.getElementById('artwork-image'),
            clearButton:      document.getElementById('artwork-clear'),
        },
        { onChange: () => saveDraft(), onOpenGallery: null }
    );
    artwork.init();

    let notesController = null;
    if (notesSection) {
        notesController = new NotesController(
            { section: notesSection },
            { onInput: () => saveDraft(), onAccessChange: () => saveDraft() }
        );
        notesController.init();
    }

    new DragAndDropController(
        { resourcesSection, detailsSection, notesSection },
        { uploads: new UploadsController(), artwork, notes: notesController }
    ).init();

    form.addEventListener('keydown', (e) => {
        if (e.key !== 'Enter' || e.target.tagName !== 'INPUT') return;
        e.preventDefault();
        const focusable = Array.from(form.querySelectorAll('input:not([type="hidden"], [type="checkbox"]), textarea')).filter(el => !el.disabled);
        const idx = focusable.indexOf(e.target);
        if (idx !== -1 && idx < focusable.length - 1) focusable[idx + 1].focus();
    });

    // ─── Draft persistence ────────────────────────────────────────────────────

    const persistence = new PersistenceController();
    const storageKey  = isNew ? 'editor:catalogue:new' : `editor:catalogue:${form.action.split('/').pop()}`;
    const draftKeyInput = document.getElementById('editor-draft-key');
    if (draftKeyInput) draftKeyInput.value = storageKey;

    // An edit's draft remembers what it started from, so it's only restored over the same version.
    let original = null;
    let isRestoring = false;

    function getState() {
        return {
            url:        urlInput?.value || '',
            title:      titleInput?.value || '',
            subtitle:   subtitleInput?.value || '',
            category:   categoryInput?.value || '',
            notes:      notesController?.getNotes() || [],
            artworkURL: artwork.getExternalURL() || '',
            artworkID:  artwork.getArtworkId(),
            artworkThumbnailURL: artwork.getArtworkId() ? artwork.getThumbnailUrl() : null,
        };
    }

    function isSame(a, b) { return JSON.stringify(a) === JSON.stringify(b); }

    function saveEdit() {
        const state = getState();
        if (isSame(state, original)) persistence.clear(storageKey);
        else persistence.save(storageKey, { original, state });
    }

    function restoreEdit() {
        const draft = persistence.load(storageKey);
        original = getState();
        if (!draft?.state) return;
        // After a failed save the page shows what was submitted, not the stored item.
        if (form.querySelector('.editor-error')) original = draft.original;
        if (!isSame(draft.original, original)) {
            persistence.clear(storageKey);
            return;
        }
        const { state } = draft;
        isRestoring = true;
        urlInput.value      = state.url;
        titleInput.value    = state.title;
        subtitleInput.value = state.subtitle;
        categoryInput.value = state.category;
        notesController?.restoreNotes(state.notes);
        if (state.artworkID) artwork.setArtwork(state.artworkID, state.artworkThumbnailURL);
        else if (state.artworkURL !== (artwork.getExternalURL() || '')) artwork.setExternalURL(state.artworkURL);
        isRestoring = false;
    }

    function setState(state) {
        if (!state || typeof state !== 'object') return;
        if (state.url      && !urlInput?.value)      urlInput.value      = state.url;
        if (state.title    && !titleInput?.value)     titleInput.value    = state.title;
        if (state.subtitle && !subtitleInput?.value)  subtitleInput.value = state.subtitle;
        if (state.category && !categoryInput?.value)  categoryInput.value = state.category;
        if (Array.isArray(state.notes)) notesController?.setNotes(state.notes, true);
        if (state.artworkID && artwork.isEmpty()) artwork.setArtwork(state.artworkID, state.artworkThumbnailURL);
        if (state.artworkURL && artwork.isEmpty()) artwork.setExternalURL(state.artworkURL);
    }

    function saveDraft() {
        if (isRestoring) return;
        if (isNew) persistence.save(storageKey, getState());
        else saveEdit();
    }

    function loadDraft() {
        if (persistence.clearIfPending(storageKey)) return;
        const saved = persistence.load(storageKey);
        if (saved) setState(saved);
    }

    [urlInput, titleInput, subtitleInput, categoryInput].forEach(input => input?.addEventListener('input', saveDraft));

    if (!isNew) {
        restoreEdit();
        return;
    }

    // ─── Create-only: URL autofill & preview ──────────────────────────────────

    const metadata = new MetadataController({ endpoint: '/catalogue/new/metadata' });

    const autofill = {
        async fetchAndApply(url) {
            if (!url) return;
            try {
                const data = await metadata.fetch(url);
                if (data.title    && !titleInput?.value.trim())    titleInput.value    = data.title;
                if (data.subtitle && !subtitleInput?.value.trim()) subtitleInput.value = data.subtitle;
                if (data.artworkURL && artwork.isEmpty()) artwork.setExternalURL(data.artworkURL);
                if (statusEl) { statusEl.textContent = ''; statusEl.hidden = true; }
                saveDraft();
            } catch (err) {
                handleAutofillError(err, url, statusEl);
            }
        }
    };

    function fillPreview() {
        const pf = document.getElementById('preview-form');
        if (!pf) return;
        const set = (id, v) => { const el = pf.querySelector(`#${id}`); if (el) el.value = v || ''; };
        set('preview-title',       titleInput?.value || '');
        set('preview-subtitle',    subtitleInput?.value || '');
        set('preview-artwork-url', artwork.getExternalURL() || '');
        set('preview-url',         urlInput?.value || '');
        set('preview-notes',       notesController?.getValues().join('\n\n') || '');
        pf.submit();
    }

    document.getElementById('editor-preview')?.addEventListener('click', fillPreview);

    function checkCategoryHint() {
        const reserved = new Set(['song', 'songs', 'album', 'albums', 'book', 'books', 'movie', 'movies', 'podcast', 'podcasts', 'playlist', 'playlists', 'music']);
        const hint = document.getElementById('category-hint');
        if (!hint || !categoryInput) return;
        const val = categoryInput.value.trim().toLowerCase();
        if (val && reserved.has(val)) {
            hint.textContent = `You already have a ${categoryInput.value.trim()} section — use that for dedicated media.`;
            hint.hidden = false;
        } else {
            hint.textContent = '';
            hint.hidden = true;
        }
    }

    retryPendingMetadata(autofill);
    loadDraft();

    urlInput?.addEventListener('change', () => autofill.fetchAndApply(urlInput.value.trim()));
    urlInput?.addEventListener('blur',   () => autofill.fetchAndApply(urlInput.value.trim()));
    categoryInput?.addEventListener('change', checkCategoryHint);
    categoryInput?.addEventListener('blur',   checkCategoryHint);

    form.addEventListener('submit', () => {
        persistence.markPendingClear(storageKey);
    });
});
