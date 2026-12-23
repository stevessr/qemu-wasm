// SPDX-License-Identifier: MIT
// npm install --no-save playwright@1.51.1; npx playwright install chromium
import assert from 'node:assert/strict';
import { chromium } from 'playwright';

const browser = await chromium.launch({ headless: true });
try {
    const page = await browser.newPage();
    const errors = [];
    page.on('pageerror', e => errors.push(e.message));
    let resolveWorkerError;
    const workerError = new Promise(resolve => { resolveWorkerError = resolve; });
    page.on('console', entry => {
        console.log(`[browser ${entry.type()}] ${entry.text()}`);
        if (entry.type() === 'error' && entry.text().includes('worker sent an error!')) {
            resolveWorkerError(entry.text());
        }
    });
    const waitForGuest = async (predicate, timeout) => {
        const result = await Promise.race([
            page.waitForFunction(predicate, null, { timeout }).then(() => null),
            workerError,
        ]);
        assert.equal(result, null, result || '');
    };
    const url = process.argv[2] || 'http://127.0.0.1:8088/';
    await page.goto(url, { waitUntil: 'domcontentloaded' });
    assert.equal(await page.evaluate(() => crossOriginIsolated), true);
    await waitForGuest(() => {
        const terminal = globalThis.qemuTerminal;
        if (document.querySelector('#status')?.dataset.state === 'error') return true;
        if (!terminal) return false;
        const buffer = terminal.buffer.active;
        for (let i = 0; i < buffer.length; i++) {
            if (buffer.getLine(i)?.translateToString().includes('LOONGARCH64_WASM_SMOKE_')) {
                return true;
            }
        }
        return false;
    }, 180_000);
    // wait until the marker is complete; serial writes can be chunked.
    await waitForGuest(() => {
        const terminal = globalThis.qemuTerminal;
        if (document.querySelector('#status')?.dataset.state === 'error') return true;
        if (!terminal) return false;
        const buffer = terminal.buffer.active;
        for (let i = 0; i < buffer.length; i++) {
            if (/LOONGARCH64_WASM_SMOKE_(OK|FAIL)/.test(buffer.getLine(i)?.translateToString() || '')) {
                return true;
            }
        }
        return false;
    }, 20_000);
    const result = await page.evaluate(() => {
        const status = document.querySelector('#status');
        const buffer = globalThis.qemuTerminal?.buffer.active;
        const lines = buffer ? Array.from({ length: buffer.length }, (_, i) =>
            buffer.getLine(i)?.translateToString(true) || '') : [];
        return { state: status?.dataset.state, status: status?.textContent, uart: lines.join('\n') };
    });
    console.log(result);
    assert.equal(result.state, 'running', result.status);
    assert.match(result.uart, /LOONGARCH64_WASM_SMOKE_OK/);
    assert.doesNotMatch(result.uart, /LOONGARCH64_WASM_SMOKE_FAIL/);
    assert.deepEqual(errors, []);
} finally {
    await browser.close();
}
