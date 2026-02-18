import React, { useEffect, useState } from "react";

const API_BASE = import.meta.env.VITE_API_BASE_URL || "/api";

export default function App() {
  const [items, setItems] = useState([]);
  const [text, setText] = useState("");
  const [status, setStatus] = useState("");

  // --- Estados Nuevos (PCEL) ---
  const [products, setProducts] = useState([]);
  const [searchQuery, setSearchQuery] = useState("");
  const [pcelStatus, setPcelStatus] = useState("");

  async function load() {
    const res = await fetch(`${API_BASE}/items`);
    const data = await res.json();
    setItems(data);
  }

  async function add() {
    setStatus("saving...");
    const res = await fetch(`${API_BASE}/items`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ text })
    });
    if (!res.ok) {
      setStatus("error");
      return;
    }
    setText("");
    setStatus("ok");
    await load();
  }

  // --- Funciones de PCEL (Para Estresar el Sistema) ---
  async function searchPCEL() {
    setPcelStatus("searching...");
    try {
      // Este endpoint debe existir en tu backend de Node/Express
      const res = await fetch(`${API_BASE}/pcel/search?q=${searchQuery}`);
      const data = await res.json();
      setProducts(data);
      setPcelStatus(data.length > 0 ? "results found" : "no results");
    } catch (e) {
      setPcelStatus("error connecting to backend");
    }
  }

  async function addToCart(productId) {
    try {
      const res = await fetch(`${API_BASE}/pcel/cart`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ productId })
      });
      const data = await res.json();
      alert(data.message);
    } catch (e) {
      alert("Error adding to cart");
    }
  }

  useEffect(() => { load(); }, []);

  return (
    <div style={{ fontFamily: "system-ui", padding: 24, maxWidth: 800, margin: "0 auto" }}>
      

      {/* --- NUEVA SECCIÓN: ESTRÉS PCEL --- */}
      <section style={{ padding: 16, border: "2px solid #007bff", borderRadius: 8, backgroundColor: "#f0f7ff" }}>
        <h2>Simulador de Tienda PCEL</h2>
        <p><small>Usa esta sección para estresar los microservicios y probar el HPA.</small></p>
        
        <div style={{ display: "flex", gap: 8 }}>
          <input
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            onKeyPress={(e) => e.key === 'Enter' && searchPCEL()}
            placeholder="Buscar componentes (ej. NVIDIA, Ryzen)..."
            style={{ flex: 1, padding: 8 }}
          />
          <button onClick={searchPCEL} style={{ backgroundColor: "#007bff", color: "white", border: "none", padding: "8px 16px", borderRadius: 4, cursor: "pointer" }}>
            Buscar
          </button>
        </div>
        <div style={{ marginTop: 8, color: "#0056b3", fontWeight: "bold" }}>{pcelStatus}</div>

        <div style={{ marginTop: 24 }}>
          {products.map((p) => (
            <div key={p.id} style={{ display: "flex", justifyContent: "space-between", padding: "10px 0", borderBottom: "1px solid #d1e7ff" }}>
              <span><strong>{p.name}</strong> - ${p.price}</span>
              <button onClick={() => addToCart(p.id)} style={{ padding: "4px 8px" }}>Agregar al Carrito</button>
            </div>
          ))}
        </div>
      </section>
    </div>
  );
}
