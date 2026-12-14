# OrderFlow

An event-driven online store built as a set of microservices. A customer signs in, picks products, places an order, and watches its status update in real time while payment is processed asynchronously through a message broker. Payment events are also streamed to a separate analytics service.

The goal of the project is to practice real-world backend patterns: service boundaries, an API gateway, JWT authentication, database-per-service, synchronous HTTP calls between services, and asynchronous messaging with RabbitMQ and Kafka.

## Architecture

```mermaid
flowchart LR
    client([Browser]) --> nginx[Nginx]
    nginx -->|/| frontend[Frontend<br/>React + Vite]
    nginx -->|/api| gateway[API Gateway<br/>FastAPI]

    gateway --> auth[Auth Service]
    gateway --> catalog[Catalog Service]
    gateway --> order[Order Service]

    auth --> authdb[(PostgreSQL)]
    catalog --> catalogdb[(PostgreSQL)]
    order --> orderdb[(PostgreSQL)]
    payment --> paymentdb[(PostgreSQL)]

    order -->|HTTP: get product| catalog
    order -->|HTTP: create payment| payment[Payment Service]

    payment -->|payment.succeeded| rabbit{{RabbitMQ}}
    rabbit -->|update order status| order

    payment -->|payment-events| kafka{{Kafka}}
    kafka --> analytic[Analytic Service]
    analytic --> mongo[(MongoDB)]
```

### Order flow

1. The customer registers or signs in and receives a JWT from the **Auth Service**.
2. The **API Gateway** validates the token and forwards the order request to the **Order Service**.
3. The **Order Service** fetches current product names and prices from the **Catalog Service**, stores the order, and asks the **Payment Service** to create a payment.
4. The **Payment Service** processes the payment (simulated with a short delay), marks it as succeeded, and publishes a `payment.succeeded` event to **RabbitMQ** and to the `payment-events` topic in **Kafka**.
5. The **Order Service** consumes the RabbitMQ event and moves the order to `paid`. The frontend polls the order status until it is final.
6. The **Analytic Service** consumes the Kafka topic and stores every event in **MongoDB**; they can be read through `GET /events`.

## Services

| Service | Responsibility | Stack |
|---|---|---|
| `frontend` | Storefront: catalog, cart, auth, order status | React, TypeScript, Vite |
| `api-gateway` | Single public entry point, JWT validation, request routing, order ownership checks | FastAPI, httpx, PyJWT |
| `auth-service` | Registration, login, JWT issuing, Argon2 password hashing | FastAPI, SQLAlchemy, PostgreSQL |
| `catalog-service` | Product catalog | FastAPI, SQLAlchemy, PostgreSQL |
| `order-service` | Order creation, order status, RabbitMQ consumer | FastAPI, SQLAlchemy, PostgreSQL, aio-pika |
| `payment-service` | Payment processing, event publishing | FastAPI, async SQLAlchemy, PostgreSQL, aio-pika, aiokafka |
| `analytic-service` | Kafka consumer, event storage and read API | FastAPI, aiokafka, MongoDB |
| `infra` | Docker Compose files and Nginx config | Docker Compose, Nginx |

Each service owns its own database. Services talk to each other only over HTTP or through the brokers.

## Getting started

Requirements: Docker with Docker Compose.

```bash
cd infra
cp .env.core.example .env.core        # then set JWT_SECRET
docker compose --env-file .env.core -f docker-compose.core.yml up --build -d
```

Open http://localhost:8080 (or the `NGINX_PORT` you set).

The catalog starts empty. From the repository root, add a demo product:

```bash
cd ..
./scripts/seed_products.sh
```

Then register an account in the UI, add the product to the cart, and place an order.

### Analytics stack (optional)

The analytics service runs from a separate Compose file, so it can be deployed on another machine.

```bash
cd infra
cp .env.analytic.example .env.analytic   # set KAFKA_BOOTSTRAP_SERVERS and MONGODB_PASSWORD
docker compose --env-file .env.analytic -f docker-compose.analytic.yml up --build -d
```

`KAFKA_BOOTSTRAP_SERVERS` must point to the Kafka broker of the core stack (`KAFKA_EXTERNAL_HOST:9092`). When both stacks run on different machines, set `KAFKA_EXTERNAL_HOST` and `KAFKA_BIND_HOST` in `.env.core` to the private IP of the core server. Recent events: `http://localhost:8005/events?limit=20`.

## API

All public endpoints are exposed by the gateway under `/api`.

| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/api/auth/register` | no | Create an account, returns a JWT |
| POST | `/api/auth/login` | no | Sign in, returns a JWT |
| GET | `/api/auth/me` | Bearer | Current user |
| GET | `/api/products` | no | List products |
| GET | `/api/products/{id}` | no | Get one product |
| POST | `/api/orders` | Bearer | Create an order from `items: [{product_id, quantity}]` |
| GET | `/api/orders/{id}` | Bearer | Get an order (only the owner can see it) |

Order statuses: `created` → `paid`.

## Development notes

- Every Python service reads its settings from environment variables (see `app/config.py`); the Compose files already set them for containers.
- The frontend dev server proxies `/api` to `http://localhost:8000`: run `npm install && npm run dev` in `frontend/`. Override the target with `VITE_API_PROXY_TARGET`.
- Database credentials in the Compose file are demo values for local use. Change them and use a real `JWT_SECRET` before deploying anywhere public.
- On a fresh Ubuntu server, Docker can be installed with:

  ```bash
  apt update
  apt install -y git curl ca-certificates
  curl -fsSL https://get.docker.com -o get-docker.sh
  sh get-docker.sh
  ```

## Possible improvements

- Database migrations (Alembic) instead of `create_all` on startup
- Automated tests for the services
- Retries and a dead-letter queue for failed events
- Real payment failure handling (`payment_failed` status)
