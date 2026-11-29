// Canonical host: the site lives at https://twoversions.com (see <link rel="canonical">).
// The Pages default host twoversions-site.pages.dev, its deployment / branch aliases (*.twoversions-site.pages.dev)
// and www.twoversions.com answer with a permanent redirect to the same path + query on the apex domain.
// Merged duplicate cards: /assets/redirects.json (written by build.py) maps old card paths to the card they were
// merged into. Checked on GET/HEAD to the apex host before static files, so a leftover HTML copy still 301s.
const CANON = 'twoversions.com';

let redirectMap; // successful load only; failures are retried on the next request

async function mergedRedirects(ctx, origin) {
  if (redirectMap) return redirectMap;
  try {
    const r = await ctx.env.ASSETS.fetch(new URL('/assets/redirects.json', origin));
    if (r.ok) {
      redirectMap = await r.json();
      return redirectMap;
    }
  } catch (e) { /* miss: serve the page / 404 as usual */ }
  return null;
}

export async function onRequest(ctx) {
  const url = new URL(ctx.request.url);
  const h = url.hostname.toLowerCase();
  if (h === 'www.' + CANON || h === 'twoversions-site.pages.dev' || h.endsWith('.twoversions-site.pages.dev')) {
    return new Response(null, { status: 301, headers: { Location: 'https://' + CANON + url.pathname + url.search, 'Cache-Control': 'public, max-age=86400' } });
  }
  if (h === CANON && (ctx.request.method === 'GET' || ctx.request.method === 'HEAD')) {
    const map = await mergedRedirects(ctx, url.origin);
    if (map) {
      const p = url.pathname.endsWith('/') ? url.pathname : url.pathname + '/';
      const to = map[p];
      if (to) return new Response(null, { status: 301, headers: { Location: to + url.search, 'Cache-Control': 'public, max-age=3600' } });
    }
  }
  return ctx.next();
}
