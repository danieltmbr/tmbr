// Run with scripts/e2e.sh: it starts the server and signs in.
const { defineConfig } = require('@playwright/test');

module.exports = defineConfig({
    testDir: './Tests/E2E',
    timeout: 15_000,
    workers: 1, // the tests share a server and a database
    reporter: 'list',
    outputDir: '.build/e2e-results',
    use: {
        baseURL: process.env.E2E_BASE_URL,
        channel: 'chrome',
    },
});
