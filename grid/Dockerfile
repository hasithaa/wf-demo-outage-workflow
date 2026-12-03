# The simulated grid systems and the demo's three screens. No dependencies beyond Node itself.
FROM node:22-alpine
WORKDIR /app
COPY server.mjs ./
COPY public ./public
EXPOSE 8090
CMD ["node", "server.mjs"]
