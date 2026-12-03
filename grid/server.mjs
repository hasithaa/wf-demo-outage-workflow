// Copyright (c) 2026, Choreo Labs LLC. (https://choreolabs.com).
//
// Choreo Labs licenses this file to you under the Apache License,
// Version 2.0 (the "License"); you may not use this file except
// in compliance with the License.
// You may obtain a copy of the License at
//
//   http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing,
// software distributed under the License is distributed on an
// "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
// KIND, either express or implied.  See the License for the
// specific language governing permissions and limitations
// under the License.


// The utility's systems for the outage demo, simulated: outage management (OMS), switching (SCADA), customer
// messages (CRM) and crew dispatch (WFM). The integration's activities call these; three screens watch them:
// /customer (Elena's phone), /crew (the field crew's tablet) and / (the control-room wall).
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const PORT = Number(process.env.PORT || 8090);
const INTEGRATION_URL = process.env.INTEGRATION_URL || 'http://integration:9090';
const ICP_URL = process.env.ICP_PUBLIC_URL || 'https://localhost:9446';
const PUBLIC = path.join(path.dirname(fileURLToPath(import.meta.url)), 'public');

const CUSTOMER = { customerId: 'CUS-1042', customerName: 'Elena', address: '18 Mill Road, Riverside' };
const FEEDERS = ['Feeder 10', 'Feeder 11', 'Feeder 12', 'Feeder 13', 'Feeder 14'];

let state = fresh();
let caseNo = 5520;
const clients = new Set();

function fresh() {
    return {
        feeders: Object.fromEntries(FEEDERS.map((f) => [f, 'live'])),
        cases: {},
        icpUrl: ICP_URL,
    };
}

function publish() {
    const data = `data: ${JSON.stringify(state)}\n\n`;
    for (const res of clients) {
        res.write(data);
    }
}

function step(c, system, label, detail) {
    c.steps.push({ at: new Date().toISOString(), system, label, detail });
    console.log(`[${c.caseId}] ${system} ${label}${detail ? `: ${detail}` : ''}`);
    publish();
}

function caseOf(body) {
    const c = state.cases[body.caseId];
    if (!c) {
        throw Object.assign(new Error(`unknown case ${body.caseId}`), { status: 404 });
    }
    return c;
}

// The systems the integration's activities call.
const systems = {
    'POST /oms/assess': (body) => {
        const c = caseOf(body);
        Object.assign(c, { feederId: 'Feeder 12', faultLocation: 'Pole 12-47, Mill Road', customersAffected: 214 });
        state.feeders['Feeder 12'] = 'fault';
        step(c, 'OMS', 'Fault located', `${c.faultLocation}, ${c.customersAffected} customers`);
        return { feederId: c.feederId, faultLocation: c.faultLocation, customersAffected: c.customersAffected };
    },
    'POST /scada/switching-plan': (body) => {
        const c = caseOf(body);
        c.plan = { planId: 'SW-2201', steps: 'Open breaker 12A; close tie switch 12-14 to back-feed 180 customers' };
        state.feeders['Feeder 12'] = 'isolated';
        step(c, 'SCADA', 'Switching planned', c.plan.steps);
        return c.plan;
    },
    'POST /crm/notify': (body) => {
        const c = caseOf(body);
        c.messages.push({ at: new Date().toISOString(), text: String(body.message ?? '') });
        step(c, 'CRM', 'Customer updated', body.message);
        return { delivered: true };
    },
    'POST /wfm/dispatch': (body) => {
        const c = caseOf(body);
        c.crew = { crewId: 'Crew 7', eta: '35 min', status: 'dispatched', location: body.faultLocation };
        step(c, 'WFM', 'Crew dispatched', `Crew 7 to ${body.faultLocation}, ETA 35 min`);
        return { crewId: c.crew.crewId, eta: c.crew.eta };
    },
    'POST /scada/restore': (body) => {
        const c = caseOf(body);
        state.feeders[body.feederId || 'Feeder 12'] = 'live';
        c.restored = true;
        step(c, 'SCADA', 'Line re-energised', `${body.feederId}: ${body.action}`);
        return { status: 'energised' };
    },
};

// What the screens do.
const actions = {
    // Elena's smart meter goes dark: open a case and start the agent.
    'POST /api/outages': async () => {
        const caseId = `O-${++caseNo}`;
        const c = { caseId, ...CUSTOMER, workflowId: '', steps: [], messages: [], crew: null, restored: false, reportedAt: new Date().toISOString() };
        state.cases[caseId] = c;
        state.feeders['Feeder 12'] = 'fault';
        step(c, 'Meter', 'Power out', `${CUSTOMER.address}`);
        const res = await fetch(`${INTEGRATION_URL}/outages`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ caseId, customerId: c.customerId, customerName: c.customerName, address: c.address }),
        });
        const text = await res.text();
        if (!res.ok) {
            step(c, 'Integration', 'Start failed', text.slice(0, 200));
            throw Object.assign(new Error(text), { status: 502 });
        }
        // The service returns the workflow ID as text/plain.
        c.workflowId = text.trim().replace(/^"|"$/g, '');
        step(c, 'Integration', 'Agent started', c.workflowId);
        return { caseId, workflowId: c.workflowId };
    },
    // The crew reports back from the field.
    'POST /api/crew-report': async (body) => {
        const c = caseOf(body);
        const report = { crewId: c.crew?.crewId ?? 'Crew 7', lineClear: body.lineClear !== false, notes: String(body.notes ?? '') };
        const res = await fetch(`${INTEGRATION_URL}/outages/${encodeURIComponent(c.workflowId)}/crew-report`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(report),
        });
        if (!res.ok) {
            throw Object.assign(new Error(await res.text()), { status: 502 });
        }
        if (c.crew) {
            c.crew.status = report.lineClear ? 'line clear' : 'repair continues';
        }
        step(c, 'Crew', 'Crew report sent', `${report.lineClear ? 'Line clear' : 'Not clear'}: ${report.notes}`);
        return { sent: true };
    },
    'POST /api/reset': () => {
        state = fresh();
        publish();
        return { reset: true };
    },
};

function readBody(req) {
    return new Promise((resolve, reject) => {
        let raw = '';
        req.on('data', (d) => { raw += d; });
        req.on('end', () => {
            try {
                resolve(raw ? JSON.parse(raw) : {});
            } catch (e) {
                reject(Object.assign(e, { status: 400 }));
            }
        });
    });
}

const TYPES = { '.html': 'text/html', '.css': 'text/css', '.js': 'text/javascript', '.svg': 'image/svg+xml' };
const PAGES = { '/': 'control.html', '/customer': 'customer.html', '/crew': 'crew.html' };

http.createServer(async (req, res) => {
    const url = new URL(req.url, 'http://localhost');
    const key = `${req.method} ${url.pathname}`;
    try {
        if (key === 'GET /api/state') {
            return send(res, 200, state);
        }
        if (key === 'GET /api/events') {
            res.writeHead(200, { 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-cache', Connection: 'keep-alive' });
            res.write(`data: ${JSON.stringify(state)}\n\n`);
            clients.add(res);
            req.on('close', () => clients.delete(res));
            return;
        }
        const handler = systems[key] ?? actions[key];
        if (handler) {
            return send(res, 200, await handler(await readBody(req)));
        }
        const file = PAGES[url.pathname] ?? url.pathname.slice(1);
        const full = path.join(PUBLIC, path.normalize(file));
        if (req.method === 'GET' && full.startsWith(PUBLIC) && fs.existsSync(full) && fs.statSync(full).isFile()) {
            res.writeHead(200, { 'Content-Type': TYPES[path.extname(full)] ?? 'application/octet-stream' });
            return fs.createReadStream(full).pipe(res);
        }
        send(res, 404, { error: `no route ${key}` });
    } catch (e) {
        console.error(`${key}: ${e.message}`);
        send(res, e.status ?? 500, { error: e.message });
    }
}).listen(PORT, () => console.log(`grid systems on :${PORT}, integration at ${INTEGRATION_URL}`));

function send(res, status, body) {
    res.writeHead(status, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify(body));
}
