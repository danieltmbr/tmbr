document.addEventListener('DOMContentLoaded', () => {
    const form = document.getElementById('editor-form');
    if (!form) return;

    const idInput             = document.getElementById('editor-id');
    const titleInput          = document.getElementById('editor-title');
    const artistInput         = document.getElementById('editor-artist');
    const genreInput          = document.getElementById('editor-genre');
    const releaseDateInput    = document.getElementById('editor-release-date');
    const releaseDateISOInput = document.getElementById('editor-release-date-iso');
    const tracklistJsonInput   = document.getElementById('editor-tracklist-json');
    const tracklistSection     = document.getElementById('editor-tracklist-section');
    const tracklistEl          = document.getElementById('editor-tracklist');
    const statusEl             = document.getElementById('autofill-status');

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
    const metadata    = new MetadataController({ endpoint: '/albums/metadata' });

    const itemID     = idInput?.value || '';
    const storageKey = itemID ? `editor:album:${itemID}` : 'editor:album:new';
    const draftKeyInput = document.getElementById('editor-draft-key');
    if (draftKeyInput) draftKeyInput.value = storageKey;

    const artwork = new ArtworkController({
        hiddenInput:      document.getElementById('editor-artwork-id'),
        externalUrlInput: document.getElementById('editor-artwork-source-url'),
        placeholder:      document.getElementById('artwork-placeholder'),
        imageEl:          document.getElementById('artwork-image'),
        clearButton:      document.getElementById('artwork-clear'),
    }, {
        onChange:      () => saveDraft(),
        onOpenGallery: () => imagePicker.open('image'),
    });
    artwork.init();
    if (tracklistSection && tracklistEl && tracklistEl.children.length > 0) {
        tracklistSection.hidden = false;
        if (tracklistJsonInput && !tracklistJsonInput.value) {
            const tracks = Array.from(tracklistEl.children).map(li => ({
                name: li.dataset.trackName || '',
                ...(li.dataset.trackUrl ? { url: li.dataset.trackUrl } : {}),
            }));
            tracklistJsonInput.value = JSON.stringify(tracks);
        }
    }

    const notes = new NotesController(
        { section: notesSection },
        { onInput: () => saveDraft(), onAccessChange: () => saveDraft() }
    );
    notes.init();

    const lookup = new LookupController({ endpoint: '/albums/lookup', excludeID: parseInt(idInput?.value) || null });

    const duplicateAlert = new DuplicateAlertController(
        { containerEl: document.getElementById('duplicate-container'), linkSelector: '#duplicate-album-link' },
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
            artist:             artistInput?.value || '',
            genre:              genreInput?.value || '',
            releaseDate:        releaseDateInput?.value || '',
            notes:              notes.getNotes(),
            resourceURLs:       resourceInputs.getValues(),
            artworkId:          artwork.getArtworkId(),
            artworkThumbnailUrl: artwork.getThumbnailUrl(),
            artworkExternalURL: artwork.getExternalURL(),
            tracklistJson:      tracklistJsonInput?.value || '',
        };
    }

    // Fills in what is still empty on a new item, and replaces everything on an existing one.
    function setState(state) {
        if (!state || typeof state !== 'object') return;
        // Pre-set the hidden input immediately so any saveDraft() triggered
        // by artwork/notes restorations below captures the correct tracklist value.
        if (state.tracklistJson && tracklistJsonInput) tracklistJsonInput.value = state.tracklistJson;
        if (typeof state.title === 'string' && (itemID || !titleInput.value)) titleInput.value = state.title;
        if (typeof state.artist === 'string' && (itemID || !artistInput.value)) artistInput.value = state.artist;
        if (typeof state.genre === 'string' && (itemID || !genreInput.value)) genreInput.value = state.genre;
        if (typeof state.releaseDate === 'string' && (itemID || !releaseDateInput.value)) releaseDateInput.value = state.releaseDate;
        if (itemID) notes.restoreNotes(state.notes);
        else if (Array.isArray(state.notes)) notes.setNotes(state.notes, true);
        if (itemID) resourceInputs.clear();
        if (Array.isArray(state.resourceURLs)) resourceInputs.setValues(state.resourceURLs);
        if (itemID) artwork.clear();
        if (artwork.isEmpty()) {
            if (state.artworkId) artwork.setArtwork(state.artworkId, state.artworkThumbnailUrl);
            else if (state.artworkExternalURL) artwork.setExternalURL(state.artworkExternalURL);
        }
        if (state.tracklistJson && tracklistEl) {
            try {
                const tracks = JSON.parse(state.tracklistJson);
                if (Array.isArray(tracks) && tracks.length > 0) {
                    tracklistEl.replaceChildren();
                    tracks.forEach(track => {
                        const li = document.createElement('li');
                        li.dataset.trackName = track.name || '';
                        if (track.url) li.dataset.trackUrl = track.url;
                        const span = document.createElement('span');
                        span.textContent = track.name || '';
                        li.appendChild(span);
                        tracklistEl.appendChild(li);
                    });
                    if (tracklistSection) tracklistSection.hidden = false;
                } else {
                    tracklistEl.replaceChildren();
                    if (tracklistSection) tracklistSection.hidden = true;
                }
            } catch {}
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
        if (!artistInput.value && data.artist) artistInput.value = data.artist;
        if (!genreInput.value && data.genre) genreInput.value = data.genre;
        if (data.releaseDate) releaseDateInput.value = data.releaseDate.substring(0, 10);
        if (data.artwork && artwork.isEmpty()) artwork.setExternalURL(data.artwork);
        if (Array.isArray(data.tracks) && data.tracks.length > 0) {
            if (tracklistJsonInput) tracklistJsonInput.value = JSON.stringify(data.tracks);
            if (tracklistEl) {
                tracklistEl.replaceChildren();
                data.tracks.forEach(track => {
                    const li = document.createElement('li');
                    li.dataset.trackName = track.name;
                    if (track.url) li.dataset.trackUrl = track.url;
                    const span = document.createElement('span');
                    span.textContent = track.name;
                    li.appendChild(span);
                    tracklistEl.appendChild(li);
                });
                if (tracklistSection) tracklistSection.hidden = false;
            }
        }
    }

    function fillPreview() {
        const pf = document.getElementById('preview-form');
        if (!pf) return;
        const set = (id, v) => { const el = pf.querySelector(`#${id}`); if (el) el.value = v || ''; };
        set('preview-title',        titleInput?.value || '');
        set('preview-artist',       artistInput?.value || '');
        set('preview-genre',        genreInput?.value || '');
        set('preview-release-date', releaseDateInput?.value || '');
        set('preview-artwork-url',  artwork.getThumbnailUrl());
        set('preview-resource-urls', resourceInputs.getValues().join('\n'));
        set('preview-notes',         notes.getValues().join('\n\n'));
        set('preview-tracklist-json', tracklistJsonInput?.value || '');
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
    artistInput?.addEventListener('input', saveDraft);
    genreInput?.addEventListener('input', saveDraft);
    releaseDateInput?.addEventListener('input', saveDraft);

    const imagePicker = new ImagePickerController(
        { gallery, gallerySection, galleryStatus, galleryTitle, notesOpenButton: notesGalleryOpen, galleryCloseButton: galleryClose },
        { onSelectImage: (id, url) => artwork.setArtwork(id, url), onInsertMarkdown: (md) => notes.insertMarkdown(md), imageTitle: 'Select album artwork' }
    );
    imagePicker.init();

    new DragAndDropController({ resourcesSection, detailsSection, notesSection }, { uploads, artwork, notes }).init();
    new ShortcutsController([ShortcutsController.login, ShortcutsController.preview(() => fillPreview())]).init();

    document.getElementById('editor-preview')?.addEventListener('click', () => fillPreview());

    function clearForm() {
        if (!confirm('Clear all form data?')) return;
        titleInput.value = '';
        artistInput.value = '';
        genreInput.value = '';
        releaseDateInput.value = '';
        artwork.clear();
        if (tracklistEl) tracklistEl.replaceChildren();
        if (tracklistJsonInput) tracklistJsonInput.value = '';
        if (tracklistSection) tracklistSection.hidden = true;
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
