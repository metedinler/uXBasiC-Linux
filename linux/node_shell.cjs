'use strict';
// Explicit Node preload for trusted programs. No implicit browser capability.
const {spawnSync} = require('node:child_process');
const helper = require('node:path').join(__dirname, 'out', 'uxb-shell');
globalThis.uxbLinuxShell = (command, nowait, timeout, dir, out, err) => {
    const args = [command, nowait, timeout, dir, out, err].map(v => String(v ?? ''));
    const result = spawnSync(helper, args, {encoding: 'utf8', stdio: ['inherit','pipe','pipe']});
    if (result.error) throw result.error;
    if (result.status !== 0) throw new Error(result.stderr.trim() || 'SHELL failed');
    const fields = result.stdout.split('\0');
    if (fields.length !== 3 || !/^-?\d+$/.test(fields[2])) throw new Error('SHELL invalid provider response');
    return [fields[0], fields[1], Number(fields[2])];
};
