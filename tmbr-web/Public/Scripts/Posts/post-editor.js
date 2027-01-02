class EditorController {
    constructor({ form, idInput, draftKeyInput, titleInput, bodyTextArea, summaryInput, publishedCheckbox, languageSelect, typeSelect, previewButton }, { persistence }) {
        this.form = form;
        this.idInput = idInput;
        this.titleInput = titleInput;
        this.bodyTextArea = bodyTextArea;
        this.summaryInput = summaryInput;
        this.publishedCheckbox = publishedCheckbox;
        this.languageSelect = languageSelect;
        this.typeSelect = typeSelect;
        this.previewButton = previewButton;
        this.postID = this.idInput ? this.idInput.value : '';
        this.storageKey = this.postID ? `editor:post:${this.postID}` : 'editor:post:new';
        if (draftKeyInput) draftKeyInput.value = this.storageKey;
        this._onAutosize = this.autosize.bind(this);
        this._onSaveDraft = this.saveDraft.bind(this);
        this._onPublishedChange = this.onPublishedChange.bind(this);
        this._onPreviewClick = this.preview.bind(this);
        this.persistence = persistence;
        this.editDraft = new EditDraftController({
            form,
            storageKey: this.storageKey,
            getState: this.getState.bind(this),
            restore: this.setState.bind(this),
        }, { persistence });
    }

    init() {
        this.loadDraft();
        this.previewButton.addEventListener('click', this._onPreviewClick);
        this.bodyTextArea.addEventListener('input', this._onAutosize);
        window.addEventListener('load', this._onAutosize);
        this.titleInput.addEventListener('input', this._onSaveDraft);
        this.bodyTextArea.addEventListener('input', this._onSaveDraft);
        this.summaryInput.addEventListener('input', this._onSaveDraft);
        this.publishedCheckbox.addEventListener('change', this._onPublishedChange);
        this.languageSelect.addEventListener('change', this._onSaveDraft);
        this.typeSelect.addEventListener('change', this._onSaveDraft);
        // Initial autosize pass
        this.autosize();
    }

    destroy() {
        this.previewButton.removeEventListener('click', this._onPreviewClick);
        this.bodyTextArea.removeEventListener('input', this._onAutosize);
        window.removeEventListener('load', this._onAutosize);
        this.titleInput.removeEventListener('input', this._onSaveDraft);
        this.bodyTextArea.removeEventListener('input', this._onSaveDraft);
        this.summaryInput.removeEventListener('input', this._onSaveDraft);
        this.publishedCheckbox.removeEventListener('change', this._onPublishedChange);
        this.languageSelect.removeEventListener('change', this._onSaveDraft);
        this.typeSelect.removeEventListener('change', this._onSaveDraft);
    }

    getStorageKey() {
        return this.storageKey;
    }

    autosize() {
        const ta = this.bodyTextArea;
        ta.style.height = 'auto';
        ta.style.height = ta.scrollHeight + 'px';
    }

    ensureNewlineWrapped(text) {
        const ta = this.bodyTextArea;
        const prefix = (ta.value && !ta.value.endsWith('\n')) ? '\n' : '';
        return prefix + text + '\n';
    }

    insertAtCaret(text) {
        const textarea = this.bodyTextArea;
        const start = (typeof textarea.selectionStart === 'number') ? textarea.selectionStart : textarea.value.length;
        const end = (typeof textarea.selectionEnd === 'number') ? textarea.selectionEnd : textarea.value.length;
        const before = textarea.value.slice(0, start);
        const after = textarea.value.slice(end);
        const insert = this.ensureNewlineWrapped(text);
        textarea.value = before + insert + after;
        const pos = before.length + text.length;
        textarea.selectionStart = textarea.selectionEnd = pos;
        textarea.dispatchEvent(new Event('input', { bubbles: true }));
        this.autosize();
    }

    replacePlaceholder(placeholder, content) {
        const textarea = this.bodyTextArea;
        const idx = textarea.value.indexOf(placeholder);
        if (idx !== -1) {
            textarea.value = textarea.value.slice(0, idx) + content + textarea.value.slice(idx + placeholder.length);
            textarea.dispatchEvent(new Event('input', { bubbles: true }));
            this.autosize();
        }
    }

    focus() {
        const textarea = this.bodyTextArea;
        if (document.activeElement !== textarea) {
            textarea.focus();
            if (typeof textarea.selectionStart !== 'number' || typeof textarea.selectionEnd !== 'number') {
                const end = textarea.value.length;
                textarea.selectionStart = textarea.selectionEnd = end;
            }
        }
    }

    preview() {
        const previewForm = document.getElementById('preview-form');
        const previewTitleInput = document.getElementById('preview-title');
        const previewBodyInput = document.getElementById('preview-body');
        if (!previewForm || !previewTitleInput || !previewBodyInput) {
            alert('Preview form is missing from the template.');
            return;
        }
        previewTitleInput.value = this.titleInput.value || '';
        previewBodyInput.value = this.bodyTextArea.value || '';
        previewForm.submit();
    }

    getState() {
        return {
            title: this.titleInput.value || '',
            body: this.bodyTextArea.value || '',
            summary: this.summaryInput.value || '',
            published: !!this.publishedCheckbox.checked,
            language: this.languageSelect.value,
            type: this.typeSelect.value,
        };
    }

    // Fills in what is still empty on a new post, and replaces everything on an existing one.
    setState(state) {
        if (!state || typeof state !== 'object') return;
        if (typeof state.title === 'string' && (this.postID || !this.titleInput.value)) {
            this.titleInput.value = state.title;
        }
        if (typeof state.body === 'string' && (this.postID || !this.bodyTextArea.value)) {
            this.bodyTextArea.value = state.body;
        }
        if (typeof state.summary === 'string' && (this.postID || !this.summaryInput.value)) {
            this.summaryInput.value = state.summary;
        }
        if (typeof state.published === 'boolean') {
            this.publishedCheckbox.checked = state.published;
        }
        if (typeof state.language === 'string') {
            this.languageSelect.value = state.language;
        }
        if (state.type) {
            this.typeSelect.value = state.type;
        }
    }

    saveDraft() {
        if (this.postID) {
            this.editDraft.save();
            return;
        }
        this.persistence.save(this.storageKey, this.getState());
    }

    loadDraft() {
        if (this.postID) {
            this.editDraft.load();
            return;
        }
        // If this key was marked for pending clear (after form submission), clear it now
        if (this.persistence.clearIfPending(this.storageKey)) {
            return;
        }
        const saved = this.persistence.load(this.storageKey);
        if (saved) this.setState(saved);
    }

    onPublishedChange(e) {
        if (this.postID && !e.target.checked) {
            const ok = confirm('Unpublish this post? It will no longer be publicly visible.');
            if (!ok) {
                e.target.checked = true;
                return;
            }
        }
        this.saveDraft();
    }
}

class DragAndDropController {
    constructor({ editor }, { uploads }) {
        this.editor = editor;
        this.uploads = uploads;
        this.hideTimer = null;
        this._onDragEnter = this.onDragEnter.bind(this);
        this._onDragOver = this.onDragOver.bind(this);
        this._onDragLeave = this.onDragLeave.bind(this);
        this._onDrop = this.onDrop.bind(this);
    }

    init() {
        window.addEventListener('dragenter', this._onDragEnter);
        window.addEventListener('dragover', this._onDragOver);
        window.addEventListener('dragleave', this._onDragLeave);
        window.addEventListener('drop', this._onDrop, { capture: true });
    }

    destroy() {
        window.removeEventListener('dragenter', this._onDragEnter);
        window.removeEventListener('dragover', this._onDragOver);
        window.removeEventListener('dragleave', this._onDragLeave);
        window.removeEventListener('drop', this._onDrop, { capture: true });
    }

    shouldShowCue(e) {
        const dt = e.dataTransfer;
        if (!dt) { return false; }

        if (dt.items && dt.items.length) {
            for (const item of dt.items) {
                if (item.kind === 'file') {
                    if (!item.type || item.type.startsWith('image/')) {
                        return true;
                    }
                }
            }
            return false;
        }

        if (dt.files && dt.files.length) {
            const files = Array.from(dt.files);
            if (files.every(f => f.type)) {
                return files.some(f => f.type.startsWith('image/'));
            }
            return true;
        }

        return true;
    }

    showCue() {
        document.body.classList.add('dragging-page');
        if (this.hideTimer) { clearTimeout(this.hideTimer); this.hideTimer = null; }
    }

    hideCueDebounced() {
        if (this.hideTimer) clearTimeout(this.hideTimer);
        this.hideTimer = setTimeout(() => {
            document.body.classList.remove('dragging-page');
        }, 60);
    }

    onDragEnter(e) {
        if (this.shouldShowCue(e)) {
            this.showCue();
        }
    }

    onDragOver(e) {
        e.preventDefault();
        if (this.shouldShowCue(e)) {
            this.showCue();
        } else {
            this.hideCueDebounced();
        }
    }

    onDragLeave() {
        this.hideCueDebounced();
    }

    async onDrop(e) {
        e.preventDefault();
        document.body.classList.remove('dragging-page');
        const dt = e.dataTransfer;
        if (!dt) return;

        const customMarkdown = dt.getData('application/x-editor-markdown') || '';
        if (customMarkdown) {
            this.editor.focus();
            this.editor.insertAtCaret(customMarkdown);
            return;
        }

        const files = Array.from(dt.files || []);
        if (!files.length) return;

        this.editor.focus();

        const imageFiles = files.filter(f => f && (!f.type || f.type.startsWith('image/')));
        if (!imageFiles.length) return;

        const entries = imageFiles.map((file) => {
            const filename = file.name;
            const placeholder = `![Uploading...](${filename})`;
            return { file, filename, placeholder };
        });

        // Several photos at once belong together: two or three side by side, more in rows of that.
        const lines = entries.map((entry) => entry.placeholder).join('\n');
        const columns = entries.length % 3 === 0 ? 3 : 2;
        this.editor.insertAtCaret(entries.length > 1 ? `^[${lines}](gallery: ${columns})` : lines);

        const uploadTasks = entries.map(async ({ file, filename, placeholder }) => {
            try {
                const markdown = await this.uploads.uploadImageFile(file);
                this.editor.replacePlaceholder(placeholder, markdown);
                return { filename, ok: true };
            } catch (err) {
                const failed = `![Failed...](${filename})`;
                this.editor.replacePlaceholder(placeholder, failed);
                console.error(`Image upload failed: ${err?.message || err}`);
                return { filename, ok: false };
            }
        });

        await Promise.allSettled(uploadTasks);
    }
}

class GalleryController {
    constructor({ gallery, gallerySection, galleryStatus, galleryOpenButton, galleryCloseButton, onInsertMarkdown }) {
        this.gallery = gallery;
        this.gallerySection = gallerySection;
        this.galleryStatus = galleryStatus;
        this.galleryOpenButton = galleryOpenButton;
        this.onInsertMarkdown = onInsertMarkdown;
        this.galleryCloseButton = galleryCloseButton;
        this._onOpenClick = this.open.bind(this);
        this._onCloseClick = this.close.bind(this);
        this._onEditorInsertEvent = this.onEditorInsertEvent.bind(this);
    }

    init() {
        this.galleryOpenButton.addEventListener('click', this._onOpenClick);
        this.galleryCloseButton.addEventListener('click', this._onCloseClick);
        window.addEventListener('editor-insert-markdown', this._onEditorInsertEvent);
    }

    destroy() {
        this.galleryOpenButton.removeEventListener('click', this._onOpenClick);
        this.galleryCloseButton.removeEventListener('click', this._onCloseClick);
        window.removeEventListener('editor-insert-markdown', this._onEditorInsertEvent);
    }
    
    async toggle() {
        if (this.gallery.classList.contains("open")) {
            this.close();
        } else {
            await this.open();
        }
    }

    async open() {
        this.gallery.classList.add("open");
        this.galleryStatus.innerHTML = 'Loading...';
        try {
            const content = this.gallerySection.innerHTML;
            const res = await fetch('/gallery?embedded=true', { headers: { 'Accept': 'text/html' }});
            if (!res.ok) {
                this.galleryStatus.innerHTML = 'Failed to load gallery.';
                console.error(`Gallery fetch failed: ${res.status} ${res.statusText}`);
                return;
            }
            const html = await res.text();
            if (content != html) {
                this.gallerySection.innerHTML = html;
                this.attachListenersToGallery();
            }
            this.galleryStatus.innerHTML = '';
        } catch (err) {
            this.galleryStatus.innerHTML = 'Failed to load gallery.';
            console.error(`Image upload failed: ${err?.message || err}`);
        }
    }

    close() {
        this.gallery.classList.remove("open");
    }

    onEditorInsertEvent(e) {
        const md = e.detail && e.detail.markdown ? e.detail.markdown : '';
        if (!md) return;
        if (typeof this.onInsertMarkdown === 'function') {
            this.onInsertMarkdown(md);
        }
    }

    attachListenersToGallery() {
        const galleryItems = this.gallerySection.querySelectorAll('.gallery-item');

        galleryItems.forEach((btn) => {
            const alt = btn.dataset.alt || '';
            const url = btn.dataset.url;
            if (!url) return;
            
            const markdown = `![${alt}](${url})`;
            
            btn.addEventListener('click', () => {
                let insert = new CustomEvent('editor-insert-markdown', { detail: { markdown } });
                window.dispatchEvent(insert);
            });
            
            btn.addEventListener('dragstart', (e) => {
                e.dataTransfer.setData('text/uri-list', new URL(url, location.href).href);
                e.dataTransfer.setData('text/plain', url);
                e.dataTransfer.setData('text/html', `<img src="${url}" alt="${alt}">`);
                e.dataTransfer.setData('application/x-editor-markdown', markdown);
                e.dataTransfer.effectAllowed = 'copy';
            });
        });
    }
}



document.addEventListener('DOMContentLoaded', () => {
    const form = document.getElementById('post-form');
    const idInput = document.getElementById('editor-post-id');
    const draftKeyInput = document.getElementById('editor-draft-key');
    const titleInput = document.getElementById('editor-post-title');
    const bodyTextArea = document.getElementById('editor-post-body');
    const summaryInput = document.getElementById('editor-post-summary');
    const publishedCheckbox = document.getElementById('editor-post-published');
    const languageSelect = document.getElementById('editor-post-language');
    const typeSelect = document.getElementById('editor-post-type');
    const previewButton = document.getElementById('editor-post-preview');
    
    const gallery = document.getElementById('gallery');
    const gallerySection = document.getElementById('gallery-section');
    const galleryStatus = document.getElementById('gallery-status');
    const galleryOpenButton = document.getElementById('gallery-open');
    const galleryCloseButton = document.getElementById('gallery-close');

    const persistence = new PersistenceController();
    const uploads = new UploadsController();

    const editor = new EditorController({
        form,
        idInput,
        draftKeyInput,
        titleInput,
        bodyTextArea,
        summaryInput,
        publishedCheckbox,
        languageSelect,
        typeSelect,
        previewButton,
    }, { persistence });
    editor.init();

    const dnd = new DragAndDropController({ editor }, { uploads });
    dnd.init();

    const galleryController = new GalleryController({
        gallery,
        gallerySection,
        galleryStatus,
        galleryOpenButton,
        galleryCloseButton,
        onInsertMarkdown: (md) => editor.insertAtCaret(md),
    });
    galleryController.init();

    const shortcuts = new ShortcutsController([
        ShortcutsController.preview(() => editor.preview()),
        ShortcutsController.gallery(() => galleryController.toggle())
    ]);
    shortcuts.init();

    form.addEventListener('submit', () => {
        if (!editor.postID) persistence.markPendingClear(editor.getStorageKey());
    });
});

