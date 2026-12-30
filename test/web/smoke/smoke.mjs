import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';
import process from 'node:process';
import { chromium } from 'playwright';

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.gif': 'image/gif',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.webp': 'image/webp',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.frag': 'text/plain; charset=utf-8',
};

const MOUNT_TIMEOUT_MS = 30_000;
const SETTLE_DELAY_MS = 2_000;

// The release bundle loads CanvasKit and fallback fonts from these CDNs, so
// they must stay reachable. Every other external request is a backend call
// (the default LNbits server health check, rates...) and is answered with a
// stub: the smoke test must not depend on a running LNbits instance.
const PASSTHROUGH_HOSTS = new Set(['www.gstatic.com', 'fonts.gstatic.com']);

const STUB_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': '*',
  'Access-Control-Allow-Headers': '*',
};

function parseUrl(url) {
  try {
    return new URL(url);
  } catch {
    return null;
  }
}

function startStaticServer(rootDir) {
  const normalizedRoot = path.resolve(rootDir);

  const server = http.createServer(async (req, res) => {
    try {
      const reqUrl = new URL(req.url ?? '/', 'http://127.0.0.1');
      let pathname = decodeURIComponent(reqUrl.pathname);
      if (pathname === '/') {
        pathname = '/index.html';
      }

      const filePath = path.resolve(normalizedRoot, `.${pathname}`);
      if (
        filePath !== normalizedRoot &&
        !filePath.startsWith(`${normalizedRoot}${path.sep}`)
      ) {
        res.writeHead(403);
        res.end('Forbidden');
        return;
      }

      const stat = await fs.stat(filePath);
      if (!stat.isFile()) {
        res.writeHead(404);
        res.end('Not Found');
        return;
      }

      const ext = path.extname(filePath).toLowerCase();
      const contentType = MIME_TYPES[ext] ?? 'application/octet-stream';
      const data = await fs.readFile(filePath);
      res.writeHead(200, { 'Content-Type': contentType });
      res.end(data);
    } catch {
      res.writeHead(404);
      res.end('Not Found');
    }
  });

  return new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', () => {
      const address = server.address();
      if (!address || typeof address === 'string') {
        reject(new Error('Failed to bind local static server'));
        return;
      }
      resolve({ server, port: address.port });
    });
  });
}

async function run() {
  const bundleDir = path.resolve(process.argv[2] ?? 'build/web');
  const indexPath = path.join(bundleDir, 'index.html');

  try {
    await fs.access(indexPath);
  } catch {
    console.error(`Web bundle not found: missing ${indexPath}`);
    process.exit(1);
  }

  const { server, port } = await startStaticServer(bundleDir);
  const origin = `http://127.0.0.1:${port}`;
  console.log(`Serving ${bundleDir} at ${origin}`);

  const pageErrors = [];
  const consoleErrors = [];
  const failedAssets = [];
  let mountError = null;

  const stubbedRequests = new Set();

  const isLocalOrigin = (url) => parseUrl(url)?.origin === origin;

  let browser;
  try {
    const executablePath = process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH;
    browser = await chromium.launch({
      headless: true,
      ...(executablePath ? { executablePath } : {}),
    });
    const context = await browser.newContext();

    await context.route(
      (url) =>
        /^https?:$/.test(url.protocol) &&
        url.origin !== origin &&
        !PASSTHROUGH_HOSTS.has(url.hostname),
      async (route) => {
        const request = route.request();
        stubbedRequests.add(`${request.method()} ${request.url()}`);
        if (request.method() === 'OPTIONS') {
          await route.fulfill({ status: 204, headers: STUB_HEADERS });
          return;
        }
        await route.fulfill({
          status: 200,
          contentType: 'application/json',
          headers: STUB_HEADERS,
          body: '{}',
        });
      },
    );

    const page = await context.newPage();

    page.on('pageerror', (err) => {
      pageErrors.push(err?.stack || err?.message || String(err));
    });

    page.on('console', (msg) => {
      if (msg.type() === 'error') {
        consoleErrors.push(msg.text());
      }
    });

    page.on('requestfailed', (req) => {
      if (isLocalOrigin(req.url())) {
        failedAssets.push(
          `FAILED ${req.method()} ${req.url()} (${req.failure()?.errorText ?? 'unknown'})`,
        );
      }
    });

    page.on('response', (res) => {
      if (isLocalOrigin(res.url()) && res.status() >= 400) {
        failedAssets.push(`HTTP ${res.status()} ${res.url()}`);
      }
    });

    try {
      await page.goto(`${origin}/`, {
        waitUntil: 'domcontentloaded',
        timeout: MOUNT_TIMEOUT_MS,
      });

      await page.waitForFunction(
        () => {
          const el =
            document.querySelector('flutter-view') ||
            document.querySelector('flt-glass-pane');
          if (!el) return false;
          const rect = el.getBoundingClientRect();
          return rect.width > 0 && rect.height > 0;
        },
        { timeout: MOUNT_TIMEOUT_MS },
      );

      await page.waitForTimeout(SETTLE_DELAY_MS);
    } catch (err) {
      mountError = err?.message || String(err);
    }
  } finally {
    if (browser) {
      await browser.close();
    }
    await new Promise((resolve) => server.close(resolve));
  }

  for (const stubbed of stubbedRequests) {
    console.log(`Stubbed external request: ${stubbed}`);
  }

  const failures = [
    ...(mountError ? [`[mount] ${mountError}`] : []),
    ...pageErrors.map((e) => `[pageerror] ${e}`),
    ...consoleErrors.map((e) => `[console.error] ${e}`),
    ...failedAssets.map((e) => `[asset] ${e}`),
  ];

  if (failures.length > 0) {
    console.error(`Web smoke test failed with ${failures.length} issue(s):`);
    for (const failure of failures) {
      console.error(`  - ${failure}`);
    }
    process.exit(1);
  }

  console.log(
    'Web smoke test passed: Flutter view mounted with 0 console/page errors and 0 missing local assets.',
  );
}

run().catch((err) => {
  console.error('Web smoke test crashed:', err);
  process.exit(1);
});
