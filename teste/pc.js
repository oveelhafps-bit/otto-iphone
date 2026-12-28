// Um computador de mentira, para a prova no simulador: mostra o código, abre a caixa de Elo.swift e responde.
const net = require('node:net');
const os = require('node:os');
const crypto = require('node:crypto');
const key = crypto.randomBytes(32);
const places = Object.values(os.networkInterfaces()).flat().filter((a) => a.family === 'IPv4' && !a.internal).map((a) => a.address);
const aad = (way, n) => Buffer.from(`otto1${way}${n}`);
let got = false;
net.createServer((call) => {
  let all = '';
  call.on('error', () => {}).on('data', (piece) => {
    all += piece;
    if (!all.includes('\n')) return;
    const { n, c } = JSON.parse(all);
    const box = Buffer.from(c, 'base64');
    const open = crypto.createDecipheriv('aes-256-gcm', key, box.subarray(0, 12)).setAAD(aad('>', n)).setAuthTag(box.subarray(-16));
    const ask = JSON.parse(Buffer.concat([open.update(box.subarray(12, -16)), open.final()]));
    console.error(JSON.stringify({ ...ask, ...(ask.data && { data: ask.data.length }) }));
    const file = Buffer.from('%PDF-1.4 arquivo de mentira\n'.repeat(12000));
    const id = '7d1f0e52-3c1b-4a55-9a37-2f3f6f2f9a10';
    const more = ask.do === 'files' ? { files: got ? [] : [{ id, name: 'contrato da casa.pdf', size: file.length }] } : ask.do === 'file' ? { data: file.subarray(ask.at, ask.at + 196608).toString('base64') } : ask.do === 'got' ? ((got = true), {}) : ask.do === 'put' ? { at: ask.at + Buffer.from(ask.data, 'base64').length, done: ask.at + Buffer.from(ask.data, 'base64').length >= ask.size } : {};
    const nonce = crypto.randomBytes(12);
    const shut = crypto.createCipheriv('aes-256-gcm', key, nonce).setAAD(aad('<', n));
    const say = ask.do === 'ask' ? `Abrindo ${ask.text.replace(/^abre o /, '')}.` : '';
    const text = shut.update(JSON.stringify({ ok: true, say, title: '', text: '', code: null, buttons: [], owed: false, places, ...more }), 'utf8');
    call.end(`${JSON.stringify({ n, c: Buffer.concat([nonce, text, shut.final(), shut.getAuthTag()]).toString('base64') })}\n`);
  });
}).listen(47171, '0.0.0.0', () => console.log(`otto://ligar?d=${Buffer.from(JSON.stringify({ n: 'PC-DE-MENTIRA', p: 47171, k: key.toString('base64'), h: places })).toString('base64url')}`));
