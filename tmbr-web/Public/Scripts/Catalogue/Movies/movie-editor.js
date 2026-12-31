document.addEventListener('DOMContentLoaded', () => {
    const form = document.getElementById('editor-form');
    if (!form) return;

    const idInput             = document.getElementById('editor-id');
    const titleInput          = document.getElementById('editor-title');
    const directorInput       = document.getElementById('editor-director');
    const genreInput          = document.getElementById('editor-genre');
    const releaseDateInput    = document.getElementById('editor-release-date');
    const releaseDateISOInput = document.getElementById('editor-release-date-iso');
    const statusEl            = document.getElementById('autofill-status');

    const resourcesSection = document.getElementById('resources-section');
    const detailsSection   = document.getElementById('details-section');
    const notesSection     = document.getElementById('notes-section');
    const gallery          = document.getElementById('gallery');
    const gallerySection   = document.getElementById('gallery-section');
    const galleryStatus    = document.getElementById('gallery-status');
    const galleryTitle     = document.getElementById('gallery-title');
    const notesGalleryOpen = document.getElementById('notes-gallery-open');
    const galleryClose     = document.getElementById('gallery-close');

    const persistence = new PersistenceController();
    const uploads     = new UploadsController();
    const metadata    = new MetadataController({ endpoint: '/movies/metadata' });

    const itemID     = idInput?.value || '';
    const storageKey = itemID ? `editor:movie:${itemID}` : 'editor:movie:new';
    const draftKeyInput = document.getElementById('editor-draft-key');
    if (draftKeyInput) draftKeyInput.value = storageKey;

    const cover = new ArtworkController({
        hiddenInput:      document.getElementById('editor-cover-id'),
        externalUrlInput: document.getElementById('editor-cover-source-url'),
        placeholder:      document.getElementById('cover-placeholder'),
        imageEl:          document.getElementById('cover-image'),
        clearButton:      document.getElementById('cover-clear'),
    }, {
        onChange:      () => saveDraft(),
        onOpenGallery: () => imagePicker.open('image'),
    });
    cover.init();

    const notes = new NotesController(
        { section: notesSection },
        { onInput: () => saveDraft(), onAccessChange: () => saveDraft() }
    );
    notes.init();

    const lookup = new LookupController({ endpoint: '/movies/lookup', excludeID: parseInt(idInput?.value) || null });

    const duplicateAlert = new DuplicateAlertController(
        { containerEl: document.getElementById('duplicate-container'), linkSelector: '#duplicate-movie-link' },
        { onNavigate: () => persistence.clear(storageKey) }
    );
    duplicateAlert.init();

    const resourceInputs = new ResourceInputsController(
        { section: resourcesSection },
        { onUrlChange: (url) => autofill.fetchAndApply(url), onInput: () => saveDraft() }
    );
    resourceInputs.init();

    function getState() {
        return {
            title:              titleInput?.value || '',
            director:           directorInput?.value || '',
            genre:              genreInput?.value || '',
            releaseDate:        releaseDateInput?.value || '',
            notes:              notes.getNotes(),
            resourceURLs:       resourceInputs.getValues(),
            coverId:          cover.getArtworkId(),
            coverThumbnailUrl: cover.getThumbnailUrl(),
            coverExternalURL: cover.getExternalURL(),
        };
    }

    // Fills in what is still empty on a new item, and replaces everything on an existing one.
    function setState(state) {
        if (!state || typeof state !== 'object') return;
        if (typeof state.title === 'string' && (itemID || !titleInput.value)) titleInput.value = state.title;
        if (typeof state.director === 'string' && (itemID || !directorInput.value)) directorInput.value = state.director;
        if (typeof state.genre === 'string' && (itemID || !genreInput.value)) genreInput.value = state.genre;
        if (typeof state.releaseDate === 'string' && (itemID || !releaseDateInput.value)) releaseDateInput.value = state.releaseDate;
        if (itemID) notes.restoreNotes(state.notes);
        else if (Array.isArray(state.notes)) notes.setNotes(state.notes, true);
        if (itemID) resourceInputs.clear();
        if (Array.isArray(state.resourceURLs)) resourceInputs.setValues(state.resourceURLs);
        if (itemID) cover.clear();
        if (cover.isEmpty()) {
            if (state.coverId) cover.setArtwork(state.coverId, state.coverThumbnailUrl);
            else if (state.coverExternalURL) cover.setExternalURL(state.coverExternalURL);
        }
    }

    const editDraft = new EditDraftController({ form, storageKey, getState, restore: setState }, { persistence });

    function saveDraft() {
        if (itemID) editDraft.save();
        else persistence.save(storageKey, getState());
    }
    function loadDraft() {
        if (itemID) {
            editDraft.load();
            return;
        }
        if (persistence.clearIfPending(storageKey)) return;
        const saved = persistence.load(storageKey);
        if (saved) setState(saved);
    }

    function applyMetadata(data) {
        if (!titleInput.value && data.title) titleInput.value = data.title;
        if (!directorInput.value && data.director) directorInput.value = data.director;
        if (!genreInput.value && data.genre) genreInput.value = data.genre;
        if (data.releaseDate) releaseDateInput.value = data.releaseDate.substring(0, 10);
        // Movies API returns 'cover', not 'artwork'
        if (data.cover && cover.isEmpty()) cover.setExternalURL(data.cover);
    }

    function fillPreview() {
        const pf = document.getElementById('preview-form');
        if (!pf) return;
        const set = (id, v) => { const el = pf.querySelector(`#${id}`); if (el) el.value = v || ''; };
        set('preview-title',        titleInput?.value || '');
        set('preview-director',     directorInput?.value || '');
        set('preview-genre',        genreInput?.value || '');
        set('preview-release-date', releaseDateInput?.value || '');
        set('preview-cover-url',  cover.getThumbnailUrl());
        set('preview-resource-urls', resourceInputs.getValues().join('\n'));
        set('preview-notes',        notes.getValues().join('\n\n'));
        pf.submit();
    }

    const autofill = {
        async fetchAndApply(url) {
            try {
                const [data, html] = await Promise.all([metadata.fetch(url), lookup.fetch(url).catch(() => null)]);
                applyMetadata(data);
                if (statusEl) { statusEl.textContent = ''; statusEl.hidden = true; }
                saveDraft();
                if (html) duplicateAlert.show(html);
            } catch (err) {
                console.error(err);
                handleAutofillError(err, url, statusEl);
            }
        }
    };

    retryPendingMetadata(autofill);
    loadDraft();

    titleInput?.addEventListener('input', saveDraft);
    directorInput?.addEventListener('input', saveDraft);
    genreInput?.addEventListener('input', saveDraft);
    releaseDateInput?.addEventListener('input', saveDraft);

    const imagePicker = new ImagePickerController(
        { gallery, gallerySection, galleryStatus, galleryTitle, notesOpenButton: notesGalleryOpen, galleryCloseButton: galleryClose },
        { onSelectImage: (id, url) => cover.setArtwork(id, url), onInsertMarkdown: (md) => notes.insertMarkdown(md), imageTitle: 'Select movie poster' }
    );
    imagePicker.init();

    new DragAndDropController({ resourcesSection, detailsSection, notesSection }, { uploads, artwork: cover, notes }).init();
    new ShortcutsController([ShortcutsController.login, ShortcutsController.preview(() => fillPreview())]).init();

    document.getElementById('editor-preview')?.addEventListener('click', () => fillPreview());

    function clearForm() {
        if (!confirm('Clear all form data?')) return;
        titleInput.value = '';
        directorInput.value = '';
        genreInput.value = '';
        releaseDateInput.value = '';
        cover.clear();
        resourceInputs.clear();
        notes.clear();
        persistence.clear(storageKey);
    }
    document.getElementById('editor-clear')?.addEventListener('click', clearForm);

    form.addEventListener('keydown', (e) => {
        if (e.key !== 'Enter' || e.target.tagName !== 'INPUT') return;
        e.preventDefault();
        const focusable = Array.from(form.querySelectorAll('input:not([type="hidden"], [type="checkbox"]), textarea')).filter(el => !el.disabled);
        const idx = focusable.indexOf(e.target);
        if (idx !== -1 && idx < focusable.length - 1) focusable[idx + 1].focus();
    });

    form.addEventListener('submit', (e) => {
        e.preventDefault();
        const date = parseReleaseDate(releaseDateInput.value.trim());
        if (date) releaseDateISOInput.value = date.toISOString();
        else releaseDateISOInput.disabled = true;
        notes.reindex();
        if (!itemID) persistence.markPendingClear(storageKey);
        form.submit();
    });
});
