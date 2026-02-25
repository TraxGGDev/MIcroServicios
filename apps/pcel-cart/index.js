const express = require('express');
const cors = require('cors');
const app = express();
require('dotenv').config();
app.use(express.json());
app.use(cors());

const PORT = process.env.PORT || 3002;

// Memoria local del carrito
let cart = [];

app.post('/cart', (req, res) => {
  const { productId, productName, productPrice } = req.body;
  
  // Tu lógica original: agregamos al arreglo
  cart.push({ 
    id: productId, 
    name: productName, 
    price: productPrice, 
    quantity: 1 
  });

  console.log(`Log: Producto ${productName} agregado.`);

  // Devolvemos el carrito completo tal como lo espera tu front
  return res.status(200).json({ 
    message: `Agregado: ${productName}`, 
    cartContent: cart 
  });
});

// Endpoint de salud (obligatorio para que Kubernetes no mate el pod)
app.get("/health", (req, res) => res.send("OK"));

app.listen(PORT, () => {
  console.log(`Servicio de Carrito (PCEL) en puerto ${PORT}`);
});