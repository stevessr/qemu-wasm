// SPDX-License-Identifier: MIT
import { guestArgs } from './args.js';

const status = document.getElementById('status');
const reportError = error => {
    status.textContent = `Boot failed: ${error instanceof Error ? error.message : String(error)}`;
    status.dataset.state = 'error';
    console.error(error);
};

async function boot() {
    if (!crossOriginIsolated || typeof SharedArrayBuffer === 'undefined') {
        throw new Error('SharedArrayBuffer requires COOP/COEP headers. Use serve.py.');
    }
    const mode = new URL(location.href).searchParams.get('mode') || globalThis.qemuGuestMode || 'smoke';
    const module = globalThis.Module;
    if (!module || typeof Terminal !== 'function' || typeof openpty !== 'function') {
        throw new Error('Packaged runtime or local terminal assets were not loaded.');
    }
    const terminal = new Terminal({ cols: 80, rows: 25, scrollback: 2000 });
    terminal.open(document.getElementById('terminal'));
    const { master, slave } = openpty();
    terminal.loadAddon(master);
    // The automated test reads the actual UART terminal buffer, not a DOM
    // placeholder or a synthetic success message.
    globalThis.qemuTerminal = terminal;
    module.arguments = guestArgs(mode);
    module.pty = slave;
    module.mainScriptUrlOrBlob = new URL('./out.js', location.href).href;
    module.locateFile = file => new URL(file, location.href).href;
    module.onAbort = reportError;
    const { default: init } = await import('./out.js');
    const instance = await init(module);
    const tty = instance.TTY || module.TTY;
    const oldPoll = tty.stream_ops.poll;
    tty.stream_ops.poll = function (stream, timeout) {
        if (!slave.readable) {
            return (slave.readable ? 1 : 0) | (slave.writable ? 4 : 0);
        }
        return oldPoll.call(stream, timeout);
    };
    // Do not overwrite a status already reported via onAbort.
    if (status.dataset.state !== 'error') {
        status.textContent = `Guest started (${mode}); see serial terminal.`;
        status.dataset.state = 'running';
    }
}

boot().catch(reportError);
