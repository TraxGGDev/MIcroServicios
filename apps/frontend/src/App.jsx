import React, { useEffect, useState } from "react";

// 1. Apuntamos directamente a tu backend (puerto 3000)
// Si subes esto a producción, cambiarías esta URL.
const SERVER_URL = "http://localhost:3000";

export default function App() {
  // --- Estados Base de Datos (Postgres) ---
  const [items, setItems] = useState([]);
  const [text, setText] = useState("");
  const [status, setStatus] = useState("");

  // --- Estados PCEL (Memoria) ---
  const [products, setProducts] = useState([]);
  const [searchQuery, setSearchQuery] = useState("");
  const [pcelStatus, setPcelStatus] = useState("");
  
  // Nuevo: Estado para ver el carrito en pantalla
  const [cart, setCart] = useState([]); 

  // --- 1. Lógica Base de Datos (/api/items) ---
  async function load() {
    try {
      const res = await fetch(`${SERVER_URL}/api/items`);
      const data = await res.json();
      setItems(data);
    } catch (e) {
      console.error("Error cargando items", e);
    }
  }

  async function add() {
    setStatus("saving...");
    try {
      const res = await fetch(`${SERVER_URL}/api/items`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ text })
      });
      if (!res.ok) throw new Error("Error en fetch");
      
      setText("");
      setStatus("ok");
      await load();
    } catch (e) {
      setStatus("error");
    }
  }

  // --- 2. Lógica PCEL (/search y /cart) ---
  async function searchPCEL() {
    setPcelStatus("searching...");
    try {
      // CORRECCIÓN: La ruta en el backend es /search (sin /pcel)
      const res = await fetch(`http://localhost:3000/search?q=${searchQuery}`);
      const data = await res.json();
      setProducts(data);
      setPcelStatus(data.length > 0 ? "Resultados encontrados" : "Sin resultados");
    } catch (e) {
      console.error(e);
      setPcelStatus("Error conectando al backend");
    }
  }

  async function addToCart(productId) {
    try {
      // CORRECCIÓN: La ruta en el backend es /cart y enviamos quantity opcional
      const res = await fetch(`http://localhost:3000/cart`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ productId, quantity: 1 })
      });
      
      const data = await res.json();
      
      if(res.ok) {
        // Actualizamos el carrito visual con la respuesta del servidor
        setCart(data.cartContent); 
        alert(data.message); // "Agregado: NVIDIA..."
      } else {
        alert("Error: " + data.error);
      }
    } catch (e) {
      alert("Error de conexión");
    }
  }

  useEffect(() => { load(); }, []);

  return (
    <div style={{ fontFamily: "system-ui", padding: 24, maxWidth: 800, margin: "0 auto" }}>
      
      {/* SECCIÓN 1: Base de Datos (Items) */}
      <h1>Dashboard de Pruebas</h1>
      <div style={{ marginBottom: 20, padding: 10, background: "#eee", borderRadius: 8 }}>
        <h3>Base de Datos (Postgres/Memoria)</h3>
        <input value={text} onChange={e => setText(e.target.value)} placeholder="Nuevo item..." />
        <button onClick={add} disabled={status === "saving"}>Guardar</button>
        <div style={{ marginTop: 10 }}>
            {items.map(i => <div key={i.id}>• {i.text}</div>)}
        </div>
      </div>

      {/* SECCIÓN 2: ESTRÉS PCEL */}
      <section style={{ padding: 16, border: "2px solid #007bff", borderRadius: 8, backgroundColor: "#f0f7ff" }}>
        <h2>🏪 Simulador de Tienda PCEL</h2>
        <p><small>Prueba de endpoints /search y /cart</small></p>
        
        {/* Buscador */}
        <div style={{ display: "flex", gap: 8 }}>
          <input
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            onKeyDown={(e) => e.key === 'Enter' && searchPCEL()}
            placeholder="Buscar (ej. NVIDIA, Ryzen)..."
            style={{ flex: 1, padding: 8 }}
          />
          <button onClick={searchPCEL} style={{ backgroundColor: "#007bff", color: "white", border: "none", padding: "8px 16px", borderRadius: 4, cursor: "pointer" }}>
            Buscar
          </button>
        </div>
        <div style={{ marginTop: 8, color: "#0056b3", fontWeight: "bold" }}>{pcelStatus}</div>

        {/* Resultados de Búsqueda */}
        <div style={{ marginTop: 24, display: "grid", gap: "10px" }}>
          {products.map((p) => (
            <div key={p.id} style={{ display: "flex", justifyContent: "space-between", alignItems: "center", padding: "10px", background: "white", borderRadius: 4, border: "1px solid #d1e7ff" }}>
              <span><strong>{p.name}</strong> <br/> <small>Stock: {p.stock} | Precio: ${p.price}</small></span>
              <button 
                onClick={() => addToCart(p.id)} 
                style={{ background: "#28a745", color: "white", border: "none", padding: "5px 10px", borderRadius: 4, cursor: "pointer" }}
              >
                Agregar (+1)
              </button>
            </div>
          ))}
        </div>

        {/* Visualización del Carrito (Nuevo) */}
        {cart.length > 0 && (
            <div style={{ marginTop: 30, borderTop: "2px dashed #ccc", paddingTop: 10 }}>
                <h3>🛒 Tu Carrito (Backend State)</h3>
                <ul>
                    {cart.map((item, index) => (
                        <li key={index}>
                            {item.quantity}x <strong>{item.name}</strong> - Total: ${item.price * item.quantity}
                        </li>
                    ))}
                </ul>
            </div>
        )}

      </section>
    </div>
  );
}