const express = require("express");
const path    = require("path");
const mysql   = require("mysql2/promise");

const app  = express();
app.use(express.json());
app.use(express.urlencoded({ extended: true }));
app.use(express.static(path.join(__dirname, "public")));

const pool = mysql.createPool({
  host:     process.env.DB_HOST     || "mysql-agenda",
  port:     process.env.DB_PORT     || 3306,
  user:     process.env.DB_USER     || "agenda",
  password: process.env.DB_PASSWORD || "agenda123",
  database: process.env.DB_NAME     || "agenda_db",
  waitForConnections: true,
  connectionLimit: 10
});

app.get("/health", (_req, res) => res.json({ status: "ok" }));

app.get("/api/contatos", async (_req, res) => {
  const [rows] = await pool.query("SELECT * FROM contatos ORDER BY id DESC");
  res.json(rows);
});

app.post("/api/contatos", async (req, res) => {
  const { nome, email } = req.body;
  if (!nome || !email) return res.status(400).json({ error: "nome e email obrigatórios" });
  const [r] = await pool.query(
    "INSERT INTO contatos (nome, email) VALUES (?, ?)",
    [nome, email]
  );
  res.status(201).json({ id: r.insertId, nome, email });
});

app.delete("/api/contatos/:id", async (req, res) => {
  await pool.query("DELETE FROM contatos WHERE id = ?", [req.params.id]);
  res.status(204).end();
});

app.listen(3000, () => console.log("API Agenda ouvindo em :3000"));
