class PersistenceController {
    constructor({ pendingKeyName = 'editor:pendingClear' } = {}) {
        this.pendingKeyName = pendingKeyName;
    }

    load(key) {
        try {
            const raw = localStorage.getItem(key);
            return raw ? JSON.parse(raw) : null;
        } catch (_) {
            return null;
        }
    }

    save(key, state) {
        try {
            localStorage.setItem(key, JSON.stringify(state));
        } catch (err) {
            console.error(`Couldn't save draft. ${err?.message || err}`);
        }
    }

    clear(key) {
        try {
            localStorage.removeItem(key);
        } catch (_) {
            // ignore
        }
    }

    // Browsers can still hold a value in an older format: before May 2026 this was a plain string,
    // not a JSON list. An unreadable value counts as empty, so the next mark replaces it.
    pendingKeys() {
        try {
            const pending = JSON.parse(localStorage.getItem(this.pendingKeyName));
            return Array.isArray(pending) ? pending : [];
        } catch (_) {
            return [];
        }
    }

    clearIfPending(key) {
        try {
            const pending = this.pendingKeys();
            if (!pending.includes(key)) return false;
            localStorage.removeItem(key);
            const updated = pending.filter(k => k !== key);
            if (updated.length === 0) {
                localStorage.removeItem(this.pendingKeyName);
            } else {
                localStorage.setItem(this.pendingKeyName, JSON.stringify(updated));
            }
            return true;
        } catch (_) {
            return false;
        }
    }

    markPendingClear(key) {
        try {
            const pending = this.pendingKeys();
            if (!pending.includes(key)) pending.push(key);
            localStorage.setItem(this.pendingKeyName, JSON.stringify(pending));
        } catch (_) {
            // ignore
        }
    }
}

// Keeps the unsaved changes to something that already exists. The draft remembers what the changes
// started from, so it's only restored over the same version, and is dropped once that was edited.
class EditDraftController {
    constructor({ form, storageKey, getState, restore }, { persistence }) {
        this.form = form;
        this.storageKey = storageKey;
        this.getState = getState;
        this.restore = restore;
        this.persistence = persistence;
        this.original = null;
        this.isRestoring = false;
    }

    load() {
        const draft = this.persistence.load(this.storageKey);
        this.original = this.getState();
        if (!draft?.original || !draft.state) return;
        // After a failed save the page shows what was submitted, not what is stored.
        if (this.form.querySelector('.editor-error')) this.original = draft.original;
        if (!this.isSame(draft.original, this.original)) {
            this.persistence.clear(this.storageKey);
            return;
        }
        this.isRestoring = true;
        this.restore(draft.state);
        this.isRestoring = false;
    }

    save() {
        if (this.isRestoring) return;
        const state = this.getState();
        if (this.isSame(state, this.original)) this.persistence.clear(this.storageKey);
        else this.persistence.save(this.storageKey, { original: this.original, state });
    }

    isSame(a, b) {
        return JSON.stringify(a) === JSON.stringify(b);
    }
}
