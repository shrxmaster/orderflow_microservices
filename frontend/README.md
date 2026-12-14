# OrderFlow Frontend

A minimal storefront built with React + TypeScript + Vite for the OrderFlow demo project.

The UI looks like a regular online shop: catalog, cart, checkout, order status, and a history of order events. Microservice internals are never exposed directly to the customer.

## Commands

```bash
npm install
npm run dev
npm run build
npm run lint
```

## API

All requests go through `/api`, so the frontend can run behind Nginx:

- `POST /api/auth/register` - sign up and receive a JWT.
- `POST /api/auth/login` - sign in and receive a JWT.
- `GET /api/auth/me` - validate the stored session.
- `GET /api/products` - load the product catalog.
- `POST /api/orders` - create an order (Bearer token required).
- `GET /api/orders/{id}` - polled every 1.5 seconds (Bearer token required) until the status is `paid` or `payment_failed`.

In production, Nginx proxies `/api`. With `npm run dev`, Vite proxies `/api` to
`http://localhost:8000`; override the target with `VITE_API_PROXY_TARGET`.
If the frontend and the gateway are served from different origins, pass the full public
API prefix at build time via `VITE_API_BASE_URL`.
