// Shared by the three screens: the live state from the grid systems, and small helpers.
export function watch(render) {
    const source = new EventSource('/api/events');
    source.onmessage = (e) => render(JSON.parse(e.data));
    source.onerror = () => setTimeout(() => location.reload(), 3000);
}

export async function post(url, body) {
    const res = await fetch(url, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body ?? {}) });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) {
        throw new Error(data.error || res.statusText);
    }
    return data;
}

export function latest(state) {
    const all = Object.values(state.cases);
    return all[all.length - 1];
}

export const time = (iso) => new Date(iso).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' });

export function esc(s) {
    return String(s ?? '').replace(/[&<>"]/g, (ch) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[ch]));
}
