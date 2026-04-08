# 🚀 Full-Stack Deployment: Spring Boot + React

## Lab 13 — Employee Management System

A complete, production-ready full-stack application demonstrating all six deployment tasks:

| Task | Description |
|------|-------------|
| 1 | Generate React production build |
| 2 | Package Spring Boot backend as JAR |
| 3 | Configure environment variables in React |
| 4 | Run the backend JAR and verify all APIs |
| 5 | Deploy React via Nginx or Spring Boot static folder |
| 6 | Test frontend–backend integration in the browser |

---

## 📁 Project Structure

```
fullstack-deployment/
├── react-frontend/                   ← React application
│   ├── src/
│   │   ├── App.js                    ← Main component (fetches /api/employees)
│   │   ├── App.css                   ← Styling
│   │   └── index.js                  ← Entry point
│   ├── public/
│   │   └── index.html
│   ├── package.json
│   ├── .env.development              ← Dev env vars (localhost:8080)
│   └── .env.production               ← Prod env vars (your server IP)
│
├── springboot-backend/               ← Spring Boot application
│   ├── src/main/java/com/example/demo/
│   │   ├── DemoApplication.java      ← @SpringBootApplication
│   │   ├── controller/
│   │   │   └── EmployeeController.java  ← REST endpoints
│   │   ├── model/
│   │   │   └── Employee.java         ← JPA entity
│   │   ├── repository/
│   │   │   └── EmployeeRepository.java  ← Spring Data JPA
│   │   └── service/
│   │       └── EmployeeService.java  ← Business logic
│   ├── src/main/resources/
│   │   ├── application.properties    ← Default (H2 in-memory DB)
│   │   └── application-production.properties  ← MySQL config
│   └── pom.xml
│
├── nginx-config/
│   ├── employee-app.conf             ← Nginx virtual host config
│   └── employee-app.service          ← Systemd service (auto-start)
│
├── deployment-scripts/
│   ├── deploy.sh                     ← Master deployment script (Linux/Mac)
│   ├── deploy-windows.bat            ← Deployment script (Windows)
│   ├── verify-apis.sh                ← API verification tests
│   └── copy-frontend-to-backend.sh  ← Task 5 alternative (no Nginx)
│
└── README.md
```

---

## ✅ Prerequisites

| Tool | Version | Install |
|------|---------|---------|
| Node.js | ≥ 18 | https://nodejs.org |
| npm | ≥ 9 | (included with Node) |
| Java JDK | 17 | `sudo apt install openjdk-17-jdk` |
| Maven | ≥ 3.8 | `sudo apt install maven` |
| Nginx | any | `sudo apt install nginx` (optional) |
| curl | any | `sudo apt install curl` |

---

## 🔧 Step-by-Step Deployment

### TASK 1 — Generate the React Production Build

```bash
cd react-frontend
npm install
npm run build
```

This creates a `build/` folder containing optimized, minified static files.

```
build/
├── index.html
├── static/
│   ├── js/main.[hash].js       ← Minified JavaScript
│   └── css/main.[hash].css     ← Minified CSS
└── asset-manifest.json
```

> **How it works:** `npm run build` calls `react-scripts build`, which uses
> Webpack under the hood to bundle, minify, and tree-shake all JS/CSS.
> The output is completely static — no Node.js server is needed to serve it.

---

### TASK 2 — Package Spring Boot as a JAR

```bash
cd springboot-backend
mvn clean package -DskipTests
```

Output: `target/employee-management.jar` (executable fat JAR, ~20–50 MB)

The fat JAR includes:
- Your compiled classes
- All Maven dependencies
- An embedded Tomcat server
- `application.properties`

> **Why fat JAR?** Unlike a traditional WAR file requiring an external app server,
> a Spring Boot fat JAR is self-contained — run it anywhere with `java -jar`.

---

### TASK 3 — Configure Environment Variables

Environment variables for React are set at **build time** in `.env` files:

#### `.env.development` (used by `npm start`)
```properties
REACT_APP_API_URL=http://localhost:8080
REACT_APP_ENV=development
```

#### `.env.production` (used by `npm run build`)
```properties
REACT_APP_API_URL=http://your-server-ip:8080
REACT_APP_ENV=production
```

> **Important Rules:**
> - All React env vars **must** start with `REACT_APP_`
> - They are embedded into the JS bundle at build time
> - You **cannot** change them after building without rebuilding
> - Never store secrets (API keys, passwords) in React env files — they are public

**To use a custom API URL at build time:**
```bash
REACT_APP_API_URL=http://192.168.1.100:8080 npm run build
```

---

### TASK 4 — Run the Backend JAR and Verify APIs

#### Start the backend:
```bash
# Development (H2 in-memory DB)
java -jar springboot-backend/target/employee-management.jar

# Production (MySQL)
java -jar employee-management.jar --spring.profiles.active=production \
  --DB_HOST=localhost --DB_USERNAME=user --DB_PASSWORD=secret

# Background process
nohup java -jar employee-management.jar > app.log 2>&1 &
echo $! > app.pid
```

#### Available API Endpoints:

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/api/health` | Backend health check |
| GET | `/api/employees` | List all employees |
| GET | `/api/employees/{id}` | Get employee by ID |
| GET | `/api/employees?department=X` | Filter by department |
| POST | `/api/employees` | Create new employee |
| PUT | `/api/employees/{id}` | Update employee |
| DELETE | `/api/employees/{id}` | Delete employee |
| GET | `/api/employees/stats` | Count & avg salary |
| GET | `/h2-console` | H2 DB browser (dev only) |

#### Verify with curl:
```bash
# Health check
curl http://localhost:8080/api/health

# Get all employees
curl http://localhost:8080/api/employees

# Create an employee
curl -X POST http://localhost:8080/api/employees \
  -H "Content-Type: application/json" \
  -d '{"name":"Jane Doe","department":"Engineering","salary":80000}'

# Run full test suite
chmod +x deployment-scripts/verify-apis.sh
./deployment-scripts/verify-apis.sh
```

---

### TASK 5 — Deploy React Build

#### Option A: Nginx (Recommended for Production)

```bash
# 1. Copy React build to web root
sudo mkdir -p /var/www/employee-app
sudo cp -r react-frontend/build/. /var/www/employee-app/

# 2. Install Nginx config
sudo cp nginx-config/employee-app.conf /etc/nginx/sites-available/employee-app
sudo ln -s /etc/nginx/sites-available/employee-app /etc/nginx/sites-enabled/
sudo nginx -t        # Test config
sudo systemctl reload nginx

# 3. (Optional) Auto-start backend
sudo cp nginx-config/employee-app.service /etc/systemd/system/
sudo systemctl enable employee-app
sudo systemctl start employee-app
```

**How Nginx routes traffic:**
```
Browser → :80/        → Nginx serves React index.html  (SPA routing)
Browser → :80/api/*   → Nginx proxies to Spring Boot :8080
```

#### Option B: Spring Boot Static Folder (Simple, No Nginx Needed)

```bash
# Copy React build into Spring Boot static resources
chmod +x deployment-scripts/copy-frontend-to-backend.sh
./deployment-scripts/copy-frontend-to-backend.sh

# Repackage and run
cd springboot-backend
mvn package -DskipTests
java -jar target/employee-management.jar
# App available at http://localhost:8080
```

**How it works:** Spring Boot serves anything in `src/main/resources/static/`
at the root URL. React's `index.html` becomes the default page.

---

### TASK 6 — Test in Browser

1. Open your browser and navigate to:
   - **Nginx deploy:** `http://localhost` or `http://your-server-ip`
   - **Spring Boot static:** `http://localhost:8080`

2. **What to verify:**
   - ✅ Page loads without a blank screen
   - ✅ "Backend: UP" status badge is green in the header
   - ✅ Employees tab shows data (or "No employees yet")
   - ✅ Add Employee form submits successfully
   - ✅ New employee appears in the list
   - ✅ Delete button removes an employee
   - ✅ Environment tab shows correct `REACT_APP_API_URL`
   - ✅ Browser DevTools Network tab shows `/api/*` calls returning 200

3. **If the status badge shows "DOWN":**
   - Check backend is running: `curl http://localhost:8080/api/health`
   - Check CORS: Open DevTools Console for CORS errors
   - Verify `REACT_APP_API_URL` in the Environment tab matches backend URL

---

## ⚡ One-Command Deployment

```bash
# Linux / macOS
chmod +x deployment-scripts/deploy.sh
./deployment-scripts/deploy.sh

# Windows
deployment-scripts\deploy-windows.bat
```

---

## 🛠 Troubleshooting

| Problem | Solution |
|---------|----------|
| `Port 8080 in use` | `kill $(lsof -ti:8080)` |
| `CORS error in browser` | Check `@CrossOrigin` in controller; ensure API URL matches |
| React shows blank page | Check `homepage` in package.json; check browser console |
| `npm run build` fails | Delete `node_modules/` and re-run `npm install` |
| JAR won't start | Check Java version: `java -version` (need 17+) |
| Nginx 502 Bad Gateway | Backend not running; check `systemctl status employee-app` |
| H2 console not loading | Enable in properties: `spring.h2.console.enabled=true` |

---

## 🗄 Database

**Development:** H2 in-memory database (auto-configured, no setup needed).
Access H2 console at `http://localhost:8080/h2-console`:
- JDBC URL: `jdbc:h2:mem:employeedb`
- Username: `sa`
- Password: *(leave blank)*

**Production:** Switch to MySQL by activating the production profile:
```bash
java -jar app.jar --spring.profiles.active=production \
  --DB_HOST=your-db-host \
  --DB_USERNAME=your-user \
  --DB_PASSWORD=your-password
```
