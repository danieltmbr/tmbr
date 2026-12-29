/**
 * Comments section behaviour.
 * - Inline editing, like notes: the pencil swaps the body for a textarea, and the
 *   edit is saved when focus leaves it. Escape cancels.
 * - Asks for confirmation before deleting a comment.
 * - Cmd/Ctrl+Enter submits the new-comment form, which grows with its text.
 * - The section is a closed disclosure; it opens when the URL points into it
 *   (e.g. #comment-… after posting or editing without JS).
 */
class CommentsController {
    constructor({ section }) {
        this.section = section;
        this._onClick = this.onClick.bind(this);
        this._onSubmit = this.onSubmit.bind(this);
        this._onKeyDown = this.onKeyDown.bind(this);
        this._onFocusOut = this.onFocusOut.bind(this);
        this._onInput = this.onInput.bind(this);
        this._onHashChange = this.revealTarget.bind(this);
    }

    init() {
        this.section.querySelectorAll('#comment-form > textarea').forEach(textarea => this.autosize(textarea));
        this.revealTarget();
        window.addEventListener('hashchange', this._onHashChange);
        this.section.addEventListener('click', this._onClick);
        this.section.addEventListener('submit', this._onSubmit);
        this.section.addEventListener('keydown', this._onKeyDown);
        this.section.addEventListener('focusout', this._onFocusOut);
        this.section.addEventListener('input', this._onInput);
    }

    destroy() {
        window.removeEventListener('hashchange', this._onHashChange);
        this.section.removeEventListener('click', this._onClick);
        this.section.removeEventListener('submit', this._onSubmit);
        this.section.removeEventListener('keydown', this._onKeyDown);
        this.section.removeEventListener('focusout', this._onFocusOut);
        this.section.removeEventListener('input', this._onInput);
    }

    // ── Events ───────────────────────────────────────────────────────────────

    onClick(event) {
        const button = event.target.closest('article.comment > button');
        if (!button) return;
        this.enterEditMode(button.closest('article.comment'));
    }

    onSubmit(event) {
        const form = event.target;
        const article = form.closest('article.comment');
        if (!article) return;
        if (form.elements.body) {
            event.preventDefault();
            this.save(article);
        } else if (form.parentElement === article && !window.confirm('Delete this comment?')) {
            // The delete form sits directly in the comment; the moderation form lives in its footer.
            event.preventDefault();
        }
    }

    onKeyDown(event) {
        const textarea = event.target.closest('textarea');
        if (!textarea || !textarea.form) return;
        const article = textarea.closest('article.comment.editing');
        if (event.key === 'Escape' && article) {
            event.preventDefault();
            this.exitEditMode(article, { restore: true });
        } else if (event.key === 'Enter' && (event.metaKey || event.ctrlKey)) {
            event.preventDefault();
            textarea.form.requestSubmit();
        }
    }

    onFocusOut(event) {
        const article = event.target.closest('article.comment.editing');
        if (!article || article.contains(event.relatedTarget)) return;
        this.save(article);
    }

    onInput(event) {
        const textarea = event.target.closest('textarea');
        if (textarea) this.autosize(textarea);
    }

    // ── Disclosure ───────────────────────────────────────────────────────────

    revealTarget() {
        const id = decodeURIComponent(window.location.hash.slice(1));
        if (!id) return;
        const target = id === this.section.id ? this.section : this.section.querySelector(`[id="${CSS.escape(id)}"]`);
        if (!target) return;
        if (!this.section.open) this.section.open = true;
        target.scrollIntoView({ block: 'center' });
    }

    // ── Editing ──────────────────────────────────────────────────────────────

    enterEditMode(article) {
        if (!article || article.classList.contains('editing')) return;
        const textarea = article.querySelector('textarea');
        if (!textarea) return;
        article.dataset.originalBody = textarea.value;
        article.classList.add('editing');
        this.autosize(textarea);
        textarea.focus();
        textarea.setSelectionRange(textarea.value.length, textarea.value.length);
    }

    exitEditMode(article, { restore = false } = {}) {
        const textarea = article.querySelector('textarea');
        if (restore && textarea) textarea.value = article.dataset.originalBody ?? textarea.value;
        textarea?.removeAttribute('aria-invalid');
        article.classList.remove('editing');
        delete article.dataset.originalBody;
    }

    async save(article) {
        if (!article.classList.contains('editing') || article.dataset.saving) return;
        const form = article.querySelector('textarea').form;
        const body = form.elements.body.value.trim();
        if (body === '' || body === (article.dataset.originalBody ?? '').trim()) {
            this.exitEditMode(article, { restore: true });
            return;
        }

        article.dataset.saving = 'true';
        try {
            // The web endpoint redirects back to the page; swap in the re-rendered comment.
            const response = await fetch(form.action, {
                method: 'POST',
                headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
                body: new URLSearchParams(new FormData(form))
            });
            const item = response.ok ? this.renderedItem(await response.text(), article) : null;
            if (!item) throw new Error(`Saving the comment failed: ${response.status}`);
            article.closest('li').replaceWith(item);
        } catch {
            form.elements.body.setAttribute('aria-invalid', 'true');
            form.elements.body.focus();
        } finally {
            delete article.dataset.saving;
        }
    }

    // ── DOM helpers ──────────────────────────────────────────────────────────

    renderedItem(html, article) {
        const id = article.closest('li')?.id;
        if (!id) return null;
        const page = new DOMParser().parseFromString(html, 'text/html');
        return page.getElementById(id);
    }

    autosize(textarea) {
        textarea.style.height = 'auto';
        textarea.style.height = `${textarea.scrollHeight}px`;
    }
}
