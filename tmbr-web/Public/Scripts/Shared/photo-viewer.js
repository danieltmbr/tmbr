/**
 * PhotoViewer
 *
 * Opens the photos of an article over the whole page. All of its photos are in one row that
 * scrolls sideways and snaps, so swiping works without any touch handling. Arrow keys and the
 * buttons scroll the same row. Escape, the close button and a tap next to the photo close it.
 *
 * Without JavaScript the photos are still on the page, they just don't open.
 */
class PhotoViewer {

    constructor({ root, dialog }) {
        this.root = root;
        this.dialog = dialog;
        this.strip = dialog.querySelector('#photo-viewer-strip');
        this.slideTemplate = dialog.querySelector('#photo-viewer-slide');
        this.count = dialog.querySelector('#photo-viewer-count');
        this.previousButton = dialog.querySelector('#photo-viewer-previous');
        this.nextButton = dialog.querySelector('#photo-viewer-next');
        this.closeButton = dialog.querySelector('#photo-viewer-close');
        this.index = 0;
        this.length = 0;
        this._onRootClick = this.onRootClick.bind(this);
        this._onRootKeydown = this.onRootKeydown.bind(this);
        this._onKeydown = this.onKeydown.bind(this);
        this._onStripClick = this.onStripClick.bind(this);
        this._onScroll = this.onScroll.bind(this);
        this._onResize = this.onResize.bind(this);
        this._onPrevious = () => this.show(this.index - 1);
        this._onNext = () => this.show(this.index + 1);
        this._onClose = () => this.dialog.close();
        // Saving a note replaces its content, and the new photos have to be reachable too.
        this.contentObserver = new MutationObserver(() => this.makePhotosButtons());
    }

    init() {
        this.makePhotosButtons();
        this.contentObserver.observe(this.root, { childList: true, subtree: true });
        this.root.addEventListener('click', this._onRootClick);
        this.root.addEventListener('keydown', this._onRootKeydown);
        this.dialog.addEventListener('keydown', this._onKeydown);
        this.strip.addEventListener('click', this._onStripClick);
        this.strip.addEventListener('scroll', this._onScroll, { passive: true });
        this.previousButton.addEventListener('click', this._onPrevious);
        this.nextButton.addEventListener('click', this._onNext);
        this.closeButton.addEventListener('click', this._onClose);
        window.addEventListener('resize', this._onResize);
    }

    destroy() {
        this.contentObserver.disconnect();
        this.root.removeEventListener('click', this._onRootClick);
        this.root.removeEventListener('keydown', this._onRootKeydown);
        this.dialog.removeEventListener('keydown', this._onKeydown);
        this.strip.removeEventListener('click', this._onStripClick);
        this.strip.removeEventListener('scroll', this._onScroll);
        this.previousButton.removeEventListener('click', this._onPrevious);
        this.nextButton.removeEventListener('click', this._onNext);
        this.closeButton.removeEventListener('click', this._onClose);
        window.removeEventListener('resize', this._onResize);
    }

    makePhotosButtons() {
        this.photos().forEach((photo) => {
            photo.tabIndex = 0;
            photo.setAttribute('role', 'button');
            photo.setAttribute('aria-haspopup', 'dialog');
            if (!photo.alt) photo.setAttribute('aria-label', 'Open photo');
        });
    }

    // Looked up each time, because editing a note replaces its content.
    photos() {
        return Array.from(this.root.querySelectorAll('.writing img')).filter((photo) => !photo.closest('a'));
    }

    onRootClick(e) {
        const index = this.photos().indexOf(e.target);
        if (index !== -1) this.open(index);
    }

    onRootKeydown(e) {
        if (e.key !== 'Enter' && e.key !== ' ') return;
        const index = this.photos().indexOf(e.target);
        if (index === -1) return;
        e.preventDefault();
        this.open(index);
    }

    open(index) {
        const photos = this.photos();
        this.length = photos.length;
        this.strip.replaceChildren(...photos.map((photo) => {
            const slide = this.slideTemplate.content.cloneNode(true).firstElementChild;
            const image = slide.querySelector('img');
            image.src = photo.currentSrc || photo.src;
            image.alt = photo.alt;
            if (photo.dataset.original) {
                image.dataset.original = photo.dataset.original;
                image.style.setProperty('--ratio', photo.style.getPropertyValue('--ratio'));
            }
            return slide;
        }));
        this.dialog.toggleAttribute('data-single', photos.length === 1);
        this.dialog.showModal();
        this.closeButton.focus();
        this.show(index, 'instant');
    }

    show(index, behavior = 'auto') {
        if (index < 0 || index >= this.length) return;
        this.strip.scrollTo({ left: index * this.strip.clientWidth, behavior });
        this.update(index);
    }

    update(index) {
        this.index = index;
        this.count.textContent = `${index + 1} / ${this.length}`;
        this.previousButton.disabled = index === 0;
        this.nextButton.disabled = index === this.length - 1;
        this.loadOriginal(this.strip.children[index].querySelector('img'));
    }

    // The page has a smaller version. It stays until the original is ready, and if that can't be loaded.
    async loadOriginal(image) {
        const { original } = image.dataset;
        if (!original) return;
        delete image.dataset.original;
        const loader = new Image();
        loader.src = original;
        try {
            await loader.decode();
            image.src = original;
        } catch {
            image.dataset.original = original;
        }
    }

    onScroll() {
        // Wait for the row to settle, or a smooth scroll past several photos counts each of them.
        clearTimeout(this._settle);
        this._settle = setTimeout(() => {
            if (!this.dialog.open) return;
            this.update(Math.round(this.strip.scrollLeft / this.strip.clientWidth));
        }, 80);
    }

    onResize() {
        if (this.dialog.open) this.show(this.index, 'instant');
    }

    onKeydown(e) {
        const step = { ArrowLeft: -1, ArrowRight: 1 }[e.key];
        if (!step) return;
        e.preventDefault();
        this.show(this.index + step);
    }

    onStripClick(e) {
        if (e.target.tagName !== 'IMG') this.dialog.close();
    }
}
