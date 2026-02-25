# 1. Imagen base ligera de Node.js
FROM node:20-alpine

# 2. Directorio de trabajo dentro del contenedor
WORKDIR /app

# 3. Copiar archivos de dependencias primero (mejora el cacheo)
COPY package*.json ./

# 4. Instalar solo dependencias de producción
RUN npm install --only=production

# 5. Copiar el resto del código
COPY . .

# 6. Puerto que usará el servicio (ajusta a 3001 o 3002 según la carpeta)
EXPOSE 3001 

# 7. Comando para arrancar
CMD ["node", "index.js"]