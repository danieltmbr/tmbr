class SearchController {
    constructor({ openButton, input, panels = [], holdFocus = [] }) {
        this.openButton = openButton;
        this.input = input;
        this.panels = panels;
        this.holdFocus = holdFocus;
        this._onOpenClick = this._handleOpenClick.bind(this);
        this._onHoldFocus = this._handleHoldFocus.bind(this);
        this._onBlur = this._handleBlur.bind(this);
        this._onSubmit = this._handleSubmit.bind(this);
    }

    init() {
        this.openButton.addEventListener('click', this._onOpenClick);
        this.input.addEventListener('blur', this._onBlur);
        this.input.form?.addEventListener('submit', this._onSubmit);
        this.holdFocus.forEach(element => element.addEventListener('mousedown', this._onHoldFocus));
    }

    destroy() {
        this.openButton.removeEventListener('click', this._onOpenClick);
        this.input.removeEventListener('blur', this._onBlur);
        this.input.form?.removeEventListener('submit', this._onSubmit);
        this.holdFocus.forEach(element => element.removeEventListener('mousedown', this._onHoldFocus));
    }

    _handleOpenClick() {
        if (document.activeElement === this.input && this._isChanged()) {
            this._navigate();
        } else {
            this.input.focus();
        }
    }

    // Keeps the caret in the field while its own controls are used, so the bar
    // stays open and blur doesn't navigate away before a filter is picked.
    _handleHoldFocus(e) {
        if (document.activeElement === this.input) e.preventDefault();
    }

    _isChanged() {
        const originalTerm = new URLSearchParams(window.location.search).get('term') ?? '';
        return this.input.value !== originalTerm;
    }

    _handleSubmit(e) {
        e.preventDefault();
        this._navigate();
    }

    _handleBlur(e) {
        // A click on a filter checkbox takes the focus with it: give it back.
        if (e.relatedTarget?.closest('[data-filter-panel]')) {
            setTimeout(() => this.input.focus(), 0);
            return;
        }
        if (this._isChanged()) this._navigate();
    }

    _navigate() {
        const params = new URLSearchParams(window.location.search);
        if (this.input.value) {
            params.set('term', this.input.value);
        } else {
            params.delete('term');
        }
        this._includeChangedFilters(params);
        window.location.href = window.location.pathname + '?' + params.toString();
    }

    // Leaving the field navigates on mouse down, before the filter panel gets the click
    // that applies it. Without this, a slow click would lose the filter just picked.
    _includeChangedFilters(params) {
        this.panels.forEach(panel => {
            const checkboxes = [...panel.querySelectorAll('input[type="checkbox"]')];
            if (!checkboxes.some(checkbox => checkbox.checked !== checkbox.defaultChecked)) return;
            params.delete(panel.dataset.param);
            checkboxes
                .filter(checkbox => checkbox.checked)
                .forEach(checkbox => params.append(panel.dataset.param, checkbox.value));
        });
    }
}

document.addEventListener('DOMContentLoaded', () => {
    const input = document.getElementById('search-input');
    const openButton = document.getElementById('search-open');
    const panels = [...input.closest('header').querySelectorAll('[data-filter-panel]')];
    const filterButtons = panels.map(panel => document.getElementById(panel.dataset.openButtonId));
    const ctrl = new SearchController({
        openButton,
        input,
        panels,
        holdFocus: [openButton, ...filterButtons, ...panels],
    });
    ctrl.init();
});
