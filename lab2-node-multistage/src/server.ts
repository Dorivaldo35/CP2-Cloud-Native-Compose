import express from "express";
import fs from "fs";
import os from "os";
import path from "path";

const app  = express();
const port = 3000;
const dataFile = "/data/visits.json";
const startedAt = new Date();

interface Store { count: number; lastVisit?: string; }

function readStore(): Store {
  try { return JSON.parse(fs.readFileSync(dataFile, "utf-8")); }
  catch { return { count: 0 }; }
}
function writeStore(s: Store) {
  fs.mkdirSync(path.dirname(dataFile), { recursive: true });
  fs.writeFileSync(dataFile, JSON.stringify(s));
}

app.get("/api/stats", (_req, res) => {
  const s = readStore();
  s.count = (s.count || 0) + 1;
  s.lastVisit = new Date().toISOString();
  writeStore(s);
  res.json({
    visits:    s.count,
    lastVisit: s.lastVisit,
    hostname:  os.hostname(),
    node:      process.version,
    startedAt: startedAt.toISOString()
  });
});

app.get("/api/reset", (_req, res) => {
  writeStore({ count: 0 });
  res.json({ ok: true });
});

app.get("/", (_req, res) => {
  res.sendFile(path.join(__dirname, "public", "index.html"));
});

app.use(express.static(path.join(__dirname, "public")));

app.listen(port, () => console.log(`Servidor na porta ${port}`));
