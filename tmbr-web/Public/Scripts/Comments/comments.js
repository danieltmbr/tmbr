/**
 * Progressive enhancement for the comments section. Everything works without it.
 * - asks for confirmation before deleting a comment
 * - Cmd/Ctrl+Enter submits the form a comment textarea belongs to
 */
class CommentsController {
    constructor({ section }) {
        this.section = section;
        this._onSubmit = this.onSubmit.bind(this);
        this._onKeyDown = this.onKeyDown.bind(this);
    }

    init() {
        this.section.addEventListener('submit', this._onSubmit);
        this.section.addEventListener('keydown', this._onKeyDown);
    }

    destroy() {
        this.section.removeEventListener('submit', this._onSubmit);
        this.section.removeEventListener('keydown', this._onKeyDown);
    }

    onSubmit(event) {
        const form = event.target;
        if (form.hasAttribute('data-comment-delete') && !window.confirm('Delete this comment?')) {
            event.preventDefault();
        }
    }

    onKeyDown(event) {
        if (event.key !== 'Enter' || !(event.metaKey || event.ctrlKey)) return;
        const textarea = event.target.closest('textarea');
        if (!textarea || !textarea.form) return;
        event.preventDefault();
        textarea.form.requestSubmit();
    }
}
