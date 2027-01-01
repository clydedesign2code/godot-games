import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL('../tools/resume_download.js', import.meta.url), 'utf8');
const asset = '../0000000000000001/index.wasm';

function fixture(...responses) {
    const calls = [];
    const direct = (url, options) => {
        calls.push([url, options?.headers?.Range]);
        return Promise.resolve(responses.shift());
    };
    const window = { fetch: direct };
    const start = runInNewContext(source + '\nwithResume', { window, ReadableStream, Response });
    const result = start(asset, 6, () => window.fetch(asset));
    assert.equal(window.fetch, direct);
    return { calls, text: result.then(response => response.text()) };
}

function partial(data, range, encoding = '') {
    const headers = { 'Content-Range': 'bytes ' + range };
    if (encoding) headers['Content-Encoding'] = encoding;
    return new Response(data, { status: 206, headers });
}

test('complete export loads with one request', async () => {
    const { text, calls } = fixture(new Response('abcdef'));
    assert.equal(await text, 'abcdef');
    assert.deepEqual(calls, [[asset, undefined]]);
});

test('each interrupted transfer continues at the first unread decoded byte', async () => {
    const { text, calls } = fixture(new Response('ab'),
        partial('cd', '2-5/6'), partial('ef', '4-5/6'));
    assert.equal(await text, 'abcdef');
    assert.deepEqual(calls, [[asset, undefined], [asset, 'bytes=2-'], [asset, 'bytes=4-']]);
});

test('stop after two continuations', async () => {
    const { text, calls } = fixture(new Response('a'),
        partial('b', '1-5/6'), partial('c', '2-5/6'));
    await assert.rejects(text, /Network/);
    assert.equal(calls.length, 3);
});

test('never splice a full, wrong, re-encoded or oversized response', async () => {
    for (const tail of [new Response('abcdef'), partial('def', '3-5/6'),
        partial('cdef', '2-5/8'), partial('cdef', '2-5/6', 'gzip'), partial('cdefg', '2-5/6')]) {
        await assert.rejects(fixture(new Response('ab'), tail).text, /Network/);
    }
});
