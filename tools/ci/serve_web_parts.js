async function streamParts(assets, origin, parts, writable) {
  try {
    for (const part of parts) {
      const response = await assets.fetch(new Request(new URL(part, origin), {
        headers: { "Accept-Encoding": "identity" },
      }));
      if (!response.ok || !response.body) {
        throw new Error(`Could not load game asset ${part} (${response.status})`);
      }
      await response.body.pipeTo(writable, { preventClose: true });
    }
    await writable.close();
  } catch (error) {
    console.error("Could not stream game asset", error);
    await writable.abort(error).catch(() => {});
  }
}

export default {
  fetch(request, env) {
    const url = new URL(request.url);
    const asset = splitAssets[url.pathname];
    if (!asset) {
      return env.ASSETS.fetch(request);
    }
    if (request.method !== "GET" && request.method !== "HEAD") {
      return new Response(null, { status: 405, headers: { Allow: "GET, HEAD" } });
    }

    const headers = { "Content-Type": asset.contentType };
    if (request.method === "HEAD") {
      return new Response(null, { headers });
    }
    // The runtime advertises and enforces the original export size.
    const { readable, writable } = new FixedLengthStream(asset.byteLength);
    void streamParts(env.ASSETS, url.origin, asset.parts, writable);
    return new Response(readable, { headers });
  },
};
