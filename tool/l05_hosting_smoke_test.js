const origin = `http://${
  process.env.FIREBASE_HOSTING_EMULATOR_HOST ?? '127.0.0.1:5000'
}`;

const checks = [
  {
    path: '/robots.txt',
    contentType: 'text/plain',
    expected: 'Sitemap: https://tryshortly.pro/sitemap.xml',
  },
  {
    path: '/sitemap.xml',
    contentType: 'application/xml',
    expected: '<loc>https://tryshortly.pro/</loc>',
  },
];

async function main() {
  for (const check of checks) {
    const response = await fetch(`${origin}${check.path}`);
    const body = await response.text();
    const contentType = response.headers.get('content-type') ?? '';

    if (
      response.status !== 200 ||
      !contentType.includes(check.contentType) ||
      !body.includes(check.expected) ||
      body.includes('flutter_bootstrap.js')
    ) {
      throw new Error(
        `${check.path} was not served as the expected static asset: ` +
          `${response.status} ${contentType}`,
      );
    }

    console.log(`${check.path} served as static ${contentType}`);
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
