export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/api/health") {
      return Response.json({ ok: true, app: "Smart Calc", version: "1.2.4" });
    }

    const assetResponse = await env.ASSETS.fetch(request);
    const headers = new Headers(assetResponse.headers);
    headers.set("X-Content-Type-Options", "nosniff");
    headers.set("Referrer-Policy", "strict-origin-when-cross-origin");
    headers.set("Permissions-Policy", "microphone=(self)");
    headers.set("X-Frame-Options", "SAMEORIGIN");
    headers.set("Cross-Origin-Opener-Policy", "same-origin-allow-popups");

    // Disable immutable long-caching on entrypoint/bootstrap/app-bundle files so updates appear immediately
    if (
      url.pathname === "/" ||
      url.pathname.endsWith(".html") ||
      url.pathname.endsWith("flutter_bootstrap.js") ||
      url.pathname.endsWith("flutter_service_worker.js") ||
      url.pathname.endsWith("main.dart.js") ||
      url.pathname.endsWith("manifest.json") ||
      url.pathname.endsWith("version.json")
    ) {
      headers.set("Cache-Control", "no-cache, no-store, must-revalidate");
    }

    return new Response(assetResponse.body, {
      status: assetResponse.status,
      statusText: assetResponse.statusText,
      headers,
    });
  },
};
