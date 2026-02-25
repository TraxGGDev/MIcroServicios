const express = require('express');
const cors = require('cors');
require('dotenv').config();
const app = express();
app.use(express.json());
app.use(cors());


// Puerto específico para el microservicio de búsqueda
const PORT = process.env.PORT || 3001;

const products = [
  { id: 1, name: "NVIDIA RTX 4090", price: 35000, stock: 5 },
  { id: 2, name: "Procesador AMD Ryzen 9", price: 12000, stock: 10 },
  { id: 3, name: "Memoria RAM 32GB Corsair", price: 2500, stock: 20 },
  { id: 4, name: "SSD Samsung 1TB NVMe", price: 1800, stock: 15 }
];

// Endpoint: Buscar Producto
// Ahora este servicio solo responde por esta ruta
app.get("/search", (req, res) => {
  const { q } = req.query;
  console.log(`Búsqueda recibida: "${q || 'todo'}"`); 
  
  const filtered = products.filter(p => 
    p.name.toLowerCase().includes(q?.toLowerCase() || '')
  );
  
  res.json(filtered);
});

// Endpoint de salud (Healthcheck) - Muy importante para Kubernetes
app.get("/health", (req, res) => {
  res.status(200).send("OK");
});

app.listen(PORT, () => {
  console.log(`Microservicio de Búsqueda corriendo en el puerto ${PORT}`);
});