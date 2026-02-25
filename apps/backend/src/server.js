import express from "express";
import cors from "cors";
import dotenv from "dotenv";
import { createPool, ensureSchema, isMemoryMode } from "./db.js";

dotenv.config();

const app = express();
app.use(cors());
app.use(express.json());

const port = process.env.PORT || 3000;

let memItems = [{ id: 1, text: "Hello FinLab", created_at: new Date().toISOString() }];
let httpServer;

const memoryMode = isMemoryMode();
const pool = createPool();

function parseIntOrDefault(value, fallback) {
  const parsed = Number.parseInt(String(value || ""), 10);
  return Number.isNaN(parsed) ? fallback : parsed;
}

function delay(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function initDatabase() {
  if (!pool) return;

  const maxAttempts = parseIntOrDefault(process.env.DB_INIT_MAX_ATTEMPTS, 30);
  const retryDelayMs = parseIntOrDefault(process.env.DB_INIT_RETRY_DELAY_MS, 1000);

  for (let attempt = 1; attempt <= maxAttempts; attempt += 1) {
    try {
      await ensureSchema(pool);
      console.log(`DB schema ready (attempt ${attempt}/${maxAttempts})`);
      return;
    } catch (error) {
      if (attempt === maxAttempts) throw error;
      console.error(
        `DB init failed (attempt ${attempt}/${maxAttempts}), retrying in ${retryDelayMs}ms:`,
        error.message
      );
      await delay(retryDelayMs);
    }
  }
}

async function dbOk() {
  if (!pool) return true; // Memory mode is always ready.
  const res = await pool.query("SELECT 1 AS ok");
  return res?.rows?.[0]?.ok === 1;
}

app.get("/healthz", (req, res) => res.status(200).send("ok"));

app.get("/readyz", async (req, res) => {
  try {
    const ok = await dbOk();
    return ok ? res.status(200).send("ready") : res.status(503).send("not ready");
  } catch (e) {
    return res.status(503).send("not ready");
  }
});

app.get("/api/items", async (req, res) => {
  try {
    if (!pool) return res.json(memItems);
    const { rows } = await pool.query("SELECT id, text, created_at FROM items ORDER BY id DESC LIMIT 200");
    return res.json(rows);
  } catch (e) {
    console.error(e);
    return res.status(500).json({ error: "db_error" });
  }
});

app.post("/api/items", async (req, res) => {
  const text = String(req.body?.text || "").trim();
  if (!text) return res.status(400).json({ error: "text_required" });

  try {
    if (!pool) {
      const nextId = (memItems[0]?.id || 0) + 1;
      const item = { id: nextId, text, created_at: new Date().toISOString() };
      memItems = [item, ...memItems];
      return res.status(201).json(item);
    }
    const { rows } = await pool.query(
      "INSERT INTO items(text) VALUES($1) RETURNING id, text, created_at",
      [text]
    );
    return res.status(201).json(rows[0]);
  } catch (e) {
    console.error(e);
    return res.status(500).json({ error: "db_error" });
  }
});

//Bloque de PCEL

//  const products = [
//   { id: 1, name: "NVIDIA RTX 4090", price: 35000, stock: 5 },
//   { id: 2, name: "Procesador AMD Ryzen 9", price: 12000, stock: 10 }
// ];

// const cart = [];


// app.get("/search", (req, res)=>{
//   const {q} = req.query;
//   const filtered = products.filter(p => p.name.toLowerCase().includes(q?.toLowerCase() || ''));
//   res.json(filtered);
// });

// // Endpoint: Agregar al carrito
// app.post('/cart', (req, res) => {
 
//   const { productId } = req.body;
//   const productIndex = products.findIndex(p => p.id === parseInt(productId));
//   const product = products[productIndex];
  
//   if (!product) return res.status(404).json({ error: "Producto no encontrado" });

//   cart.push({
//       ...product, // Copia los datos del producto
//       quantity: 1
//   });

//   return res.status(200).json({ 
//     message: `Agregado: ${product.name}`, 
//     cartContent: cart
//   });
  
// });

async function start() {
  if (pool) {
    pool.on("error", (err) => console.error("Postgres pool error:", err));
    console.log("DB mode: postgres");
    await initDatabase();
  } else if (memoryMode) {
    console.warn("DB mode: memory (set DB_MODE=postgres to use PostgreSQL)");
  }

  httpServer = app.listen(port, () => {
    console.log(`API listening on 0.0.0.0:${port}`);
  });
}

async function shutdown(signal) {
  console.log(`${signal} received, shutting down`);

  if (httpServer) {
    await new Promise((resolve) => httpServer.close(resolve));
  }

  if (pool) {
    await pool.end();
  }
}

for (const signal of ["SIGINT", "SIGTERM"]) {
  process.on(signal, () => {
    shutdown(signal)
      .then(() => process.exit(0))
      .catch((error) => {
        console.error("Shutdown failed:", error);
        process.exit(1);
      });
  });
}

start().catch((error) => {
  console.error("Startup failed:", error);
  process.exit(1);
});
