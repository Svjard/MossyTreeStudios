async function streamParts(assets, origin, parts, writable) {
  try {
    for (const part of parts) {
      const response = await assets.fetch(new Request(new URL(part, origin)));
      if (!response.ok || !response.body) {
        throw new Error(`Could not load game asset ${part} (${response.status})`);
      }
      await response.body.pipeTo(writable, { preventClose: true });
    }
    await writable.getWriter().close();
  } catch (error) {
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
    const { readable, writable } = new TransformStream();
    void streamParts(env.ASSETS, url.origin, asset.parts, writable);
    return new Response(readable, { headers });
  },
};
