// Inline helper for Godot 4.6.2. The loader starts each fetch synchronously.
// Restore fetch before leaving that call, including on a synchronous exception.
function withResume(file, size, start) {
    const direct = window.fetch;
    try {
        window.fetch = (...args) => {
            const response = direct(...args);
            return args[0] === file ? response.then(track) : response;
        };
        return start();
    } finally {
        window.fetch = direct;
    }

    function track(response) {
        if (!response.ok || !response.body || !size) return response;
        let reader = response.body.getReader();
        let offset = 0;
        let attempts = 0;
        return new Response(new ReadableStream({
            async pull(controller) {
                for (;;) {
                    let part;
                    try {
                        part = await reader.read();
                        if (part.done && offset !== size) throw new TypeError('Network response ended early');
                    } catch (error) {
                        if (!offset || offset >= size || attempts >= 2) throw error;
                        attempts++;
                        // Fetch decodes gzip before yielding bytes. Only append
                        // the exact missing range of this immutable, raw export.
                        const tail = await direct(file, {
                            cache: 'no-store', headers: {Range: 'bytes=' + offset + '-'},
                        });
                        const range = 'bytes ' + offset + '-' + (size - 1) + '/' + size;
                        if (tail.status !== 206 || tail.headers.get('Content-Range') !== range ||
                                tail.headers.get('Content-Encoding') || !tail.body) {
                            await tail.body?.cancel();
                            throw new TypeError('Network response did not match the export');
                        }
                        reader = tail.body.getReader();
                        continue;
                    }
                    if (part.done) {
                        controller.close();
                    } else {
                        offset += part.value.byteLength;
                        if (offset > size) throw new TypeError('Network response exceeded export size');
                        controller.enqueue(part.value);
                    }
                    return;
                }
            },
            cancel: () => reader.cancel(),
        }), {headers: response.headers});
    }
}
