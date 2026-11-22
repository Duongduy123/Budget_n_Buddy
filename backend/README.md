# Budget&Buddy Backend (Spring Boot + Java 17)

Minimum Viable Product (MVP) REST API backend for the **Budget&Buddy** personal expense and budgeting application.

## Tech Stack
- **Language**: Java 17
- **Framework**: Spring Boot 3.3.5 (Spring Web, Spring Data JPA)
- **Database**: H2 Database (persisted file-based database in `./data/budgetbuddydb`)
- **Build Tool**: Apache Maven

---

## Running the Backend

You can run the application directly using Maven:

```bash
cd backend
mvn spring-boot:run
```

Or on Windows:
```cmd
run.bat
```

Once started:
- API Base URL: `http://localhost:8081/api`
- H2 Console: `http://localhost:8081/h2-console` (JDBC URL: `jdbc:h2:file:./data/budgetbuddydb`, User: `sa`, Password: empty)

---

## Seed Accounts (Demo Data)

The backend automatically seeds demo accounts, budget data, and initial transactions upon startup:

| Account | Email | Password | Role |
|---|---|---|---|
| Demo User | `demo@budgetbuddy.vn` | `demo123` | Default App User (`demo_user_001`) |
| Test User | `test@budgetbuddy.vn` | `test123` | Secondary User (`test_user_002`) |

---

## API Endpoints

### 1. Health Check
- `GET /api/health` — Checks service health status.

### 2. Authentication & Users
- `POST /api/auth/login` — Authenticates user credentials.
  - Body: `{ "email": "demo@budgetbuddy.vn", "password": "demo123" }`
- `POST /api/auth/register` — Registers a new user.
  - Body: `{ "name": "User Name", "email": "user@example.com", "password": "secret" }`
- `GET /api/auth/users/{id}` — Retrieves user profile info.

### 3. Transactions
- `GET /api/transactions?userId={userId}&year={year}&month={month}` — Fetches transactions (optionally filtered by month).
- `GET /api/transactions/{id}` — Fetches single transaction details.
- `POST /api/transactions` — Creates a new transaction.
- `PUT /api/transactions/{id}` — Updates an existing transaction.
- `DELETE /api/transactions/{id}` — Deletes a transaction.
- `GET /api/transactions/summary?userId={userId}&year={year}&month={month}` — Spending summary (totals and category breakdown).

### 4. Budgets
- `GET /api/budgets?userId={userId}` — Lists all user budgets.
- `GET /api/budgets/month?userId={userId}&year={year}&month={month}` — Gets budget and category limits for a specific month.
- `POST /api/budgets` — Creates or updates a monthly budget.
- `PUT /api/budgets/{id}` — Updates an existing budget.
- `DELETE /api/budgets/{id}` — Deletes a budget.

### 5. Natural-Language Expense Parser (FR2 / FR3)
- `POST /api/expenses/parse` — Parses natural language expense descriptions (in Vietnamese or English).
  - Body: `{ "text": "Hôm nay tôi đi Grab hết 45.000 đồng, ăn trưa 60.000 đồng và mua cà phê 30.000 đồng." }`
  - Returns structured candidate transactions with extracted amounts, categories, dates, and titles.

