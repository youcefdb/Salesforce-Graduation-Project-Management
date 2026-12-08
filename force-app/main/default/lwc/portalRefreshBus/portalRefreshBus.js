export const REFRESH_DOMAIN = {
    SUBJECTS: 'subjects',
    PROPOSALS: 'proposals',
    PROJECTS: 'projects',
    NOTIFICATIONS: 'notifications',
    PROFILE: 'profile'
};

const listenersByDomain = new Map();

/**
 * Subscribe a callback to one or more refresh domains.
 * Returns an unsubscribe function to call in disconnectedCallback.
 */
export function subscribeRefresh(domains, callback) {
    if (!Array.isArray(domains) || typeof callback !== 'function') {
        return () => {};
    }

    domains.forEach((domain) => {
        if (!listenersByDomain.has(domain)) {
            listenersByDomain.set(domain, new Set());
        }
        listenersByDomain.get(domain).add(callback);
    });

    return () => {
        domains.forEach((domain) => {
            const set = listenersByDomain.get(domain);
            if (set) {
                set.delete(callback);
                if (set.size === 0) {
                    listenersByDomain.delete(domain);
                }
            }
        });
    };
}

/**
 * Notify mounted subscribers for the given domains.
 * Deduplicates callbacks subscribed to multiple matching domains in one call.
 */
export function publishRefresh(domains) {
    if (!Array.isArray(domains) || domains.length === 0) {
        return;
    }

    const invoked = new Set();
    domains.forEach((domain) => {
        const set = listenersByDomain.get(domain);
        if (!set) {
            return;
        }
        set.forEach((cb) => {
            if (!invoked.has(cb)) {
                invoked.add(cb);
                try {
                    cb();
                } catch {
                    // Isolate subscriber errors so other listeners still refresh
                }
            }
        });
    });
}
