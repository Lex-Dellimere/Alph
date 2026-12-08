// node's http module answering every request with the same 13-byte body, one worker per cpu given
// in WORKERS (cluster). argv: port.
const cluster = require("node:cluster");
const http = require("node:http");
const workers = Number(process.env.WORKERS || 1);
if (cluster.isPrimary && workers > 1) {
  for (let i = 0; i < workers; i++) cluster.fork();
} else {
  http
    .createServer((req, res) => {
      res.writeHead(200, { "Content-Type": "text/plain", "Content-Length": 13 });
      res.end("Hello, World!");
    })
    .listen(Number(process.argv[2]));
}
