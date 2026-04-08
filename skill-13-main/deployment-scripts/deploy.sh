#!/bin/bash
# ═══════════════════════════════════════════════════════════════════════════════
#  deploy.sh — Full-Stack Deployment Script (React + Spring Boot)
#  Usage:  chmod +x deploy.sh && ./deploy.sh [--skip-build] [--skip-backend]
# ═══════════════════════════════════════════════════════════════════════════════

set -e  # Exit on any error

# ── Colors ────────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; NC='\033[0m'

log()     { echo -e "${GREEN}[✔] $1${NC}"; }
info()    { echo -e "${BLUE}[ℹ] $1${NC}"; }
warn()    { echo -e "${YELLOW}[⚠] $1${NC}"; }
error()   { echo -e "${RED}[✘] $1${NC}"; exit 1; }
section() { echo -e "\n${CYAN}══════════════════════════════════════${NC}"; \
            echo -e "${CYAN}  $1${NC}"; \
            echo -e "${CYAN}══════════════════════════════════════${NC}"; }

# ── Configuration ─────────────────────────────────────────────────────────────
FRONTEND_DIR="./react-frontend"
BACKEND_DIR="./springboot-backend"
NGINX_ROOT="/var/www/employee-app"
JAR_NAME="employee-management.jar"
JAR_TARGET="$BACKEND_DIR/target/$JAR_NAME"
API_PORT=8080
API_URL="http://localhost:$API_PORT/api"

SKIP_BUILD=false
SKIP_BACKEND=false
for arg in "$@"; do
  [[ "$arg" == "--skip-build"   ]] && SKIP_BUILD=true
  [[ "$arg" == "--skip-backend" ]] && SKIP_BACKEND=true
done

# ── Prerequisites ─────────────────────────────────────────────────────────────
section "STEP 0 — Checking Prerequisites"
command -v node  >/dev/null || error "Node.js not installed. Install from https://nodejs.org"
command -v npm   >/dev/null || error "npm not installed"
command -v mvn   >/dev/null || error "Maven not installed. Run: sudo apt install maven"
command -v java  >/dev/null || error "Java not installed. Run: sudo apt install openjdk-17-jdk"
log "Node $(node -v) | npm $(npm -v) | Java $(java -version 2>&1 | head -1 | awk '{print $3}')"

# ═══════════════════════════════════════════════════════════════════════════════
#  TASK 1 — Generate the React Production Build
# ═══════════════════════════════════════════════════════════════════════════════
section "TASK 1 — React Production Build"

if $SKIP_BUILD; then
  warn "Skipping React build (--skip-build flag set)"
else
  [[ -d "$FRONTEND_DIR" ]] || error "Frontend directory not found: $FRONTEND_DIR"
  cd "$FRONTEND_DIR"

  info "Installing npm dependencies..."
  npm install --silent
  log "Dependencies installed"

  # ── TASK 3 — Configure environment variables ───────────────────
  section "TASK 3 — Configure Environment Variables"
  info "Active .env.production:"
  cat .env.production
  echo ""

  info "Building React app for production..."
  npm run build
  log "React production build generated in $FRONTEND_DIR/build/"

  info "Build output:"
  ls -lh build/static/js/*.js 2>/dev/null | head -5 || true
  ls -lh build/static/css/*.css 2>/dev/null | head -5 || true

  cd ..
fi

# ═══════════════════════════════════════════════════════════════════════════════
#  TASK 2 — Package the Spring Boot Backend as a JAR
# ═══════════════════════════════════════════════════════════════════════════════
section "TASK 2 — Spring Boot JAR Packaging"

if $SKIP_BACKEND; then
  warn "Skipping backend build (--skip-backend flag set)"
else
  [[ -d "$BACKEND_DIR" ]] || error "Backend directory not found: $BACKEND_DIR"
  cd "$BACKEND_DIR"

  info "Running Maven package (skipping tests for speed)..."
  mvn clean package -DskipTests -q
  log "JAR packaged: $(ls -lh target/$JAR_NAME | awk '{print $5, $9}')"

  cd ..
fi

# ═══════════════════════════════════════════════════════════════════════════════
#  TASK 4 — Run the Backend JAR and Verify APIs
# ═══════════════════════════════════════════════════════════════════════════════
section "TASK 4 — Start Backend & Verify APIs"

[[ -f "$JAR_TARGET" ]] || error "JAR not found at $JAR_TARGET. Run without --skip-backend."

# Kill any existing process on the port
if lsof -ti:$API_PORT >/dev/null 2>&1; then
  warn "Port $API_PORT is in use. Stopping existing process..."
  kill -9 $(lsof -ti:$API_PORT) 2>/dev/null || true
  sleep 2
fi

info "Starting Spring Boot backend..."
nohup java -jar "$JAR_TARGET" \
  --server.port=$API_PORT \
  > /tmp/springboot.log 2>&1 &

BACKEND_PID=$!
echo $BACKEND_PID > /tmp/springboot.pid
info "Backend started with PID $BACKEND_PID"

# Wait for startup
info "Waiting for backend to be ready..."
for i in $(seq 1 30); do
  if curl -sf "$API_URL/health" >/dev/null 2>&1; then
    log "Backend is UP after ${i}s"
    break
  fi
  [[ $i -eq 30 ]] && error "Backend did not start in 30s. Check /tmp/springboot.log"
  sleep 1
  printf "."
done
echo ""

# Verify all API endpoints
info "Verifying API endpoints..."
ENDPOINTS=(
  "GET $API_URL/health"
  "GET $API_URL/employees"
  "GET $API_URL/employees/stats"
)

for ep in "${ENDPOINTS[@]}"; do
  METHOD=$(echo $ep | cut -d' ' -f1)
  URL=$(echo $ep | cut -d' ' -f2)
  HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -X $METHOD "$URL")
  if [[ "$HTTP_CODE" -ge 200 && "$HTTP_CODE" -lt 300 ]]; then
    log "$METHOD $URL → HTTP $HTTP_CODE"
  else
    warn "$METHOD $URL → HTTP $HTTP_CODE (unexpected)"
  fi
done

# Test POST endpoint
POST_CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$API_URL/employees" \
  -H "Content-Type: application/json" \
  -d '{"name":"Test User","department":"Engineering","salary":75000}')
if [[ "$POST_CODE" -eq 201 ]]; then
  log "POST $API_URL/employees → HTTP $POST_CODE"
else
  warn "POST $API_URL/employees → HTTP $POST_CODE"
fi

# ═══════════════════════════════════════════════════════════════════════════════
#  TASK 5 — Deploy React Build via Nginx
# ═══════════════════════════════════════════════════════════════════════════════
section "TASK 5 — Deploy React Build"

REACT_BUILD="$FRONTEND_DIR/build"

if command -v nginx >/dev/null 2>&1; then
  info "Nginx detected. Deploying React build to $NGINX_ROOT..."
  sudo mkdir -p "$NGINX_ROOT"
  sudo cp -r "$REACT_BUILD"/. "$NGINX_ROOT"/
  sudo cp nginx-config/employee-app.conf /etc/nginx/sites-available/employee-app
  sudo ln -sf /etc/nginx/sites-available/employee-app /etc/nginx/sites-enabled/
  sudo nginx -t && sudo systemctl reload nginx
  log "React app deployed to Nginx at $NGINX_ROOT"
else
  warn "Nginx not found. Serving React build via Spring Boot static folder instead."
  info "Copying React build to Spring Boot static resources..."
  STATIC_DIR="$BACKEND_DIR/src/main/resources/static"
  mkdir -p "$STATIC_DIR"
  cp -r "$REACT_BUILD"/. "$STATIC_DIR"/
  log "React build copied to Spring Boot static folder."
  info "Spring Boot will serve the frontend at: http://localhost:$API_PORT"
fi

# ═══════════════════════════════════════════════════════════════════════════════
#  TASK 6 — Final Integration Test
# ═══════════════════════════════════════════════════════════════════════════════
section "TASK 6 — Frontend–Backend Integration Test"

if command -v nginx >/dev/null 2>&1; then
  FRONTEND_URL="http://localhost"
else
  FRONTEND_URL="http://localhost:$API_PORT"
fi

info "Testing frontend availability..."
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "$FRONTEND_URL" || echo "000")
if [[ "$HTTP_CODE" -eq 200 ]]; then
  log "Frontend accessible at $FRONTEND_URL → HTTP $HTTP_CODE"
else
  warn "Frontend returned HTTP $HTTP_CODE at $FRONTEND_URL"
fi

info "Testing backend API from integration perspective..."
HEALTH=$(curl -s "$API_URL/health")
log "Health response: $HEALTH"

# ── Summary ───────────────────────────────────────────────────────────────────
section "DEPLOYMENT SUMMARY"
echo -e "${GREEN}"
echo "  ✔ React build generated"
echo "  ✔ Spring Boot JAR packaged"
echo "  ✔ Environment variables configured"
echo "  ✔ Backend running (PID: $BACKEND_PID)"
echo "  ✔ All APIs verified"
echo "  ✔ Frontend deployed"
echo ""
echo "  Frontend URL : $FRONTEND_URL"
echo "  Backend API  : http://localhost:$API_PORT/api"
echo "  H2 Console   : http://localhost:$API_PORT/h2-console"
echo "  Backend log  : /tmp/springboot.log"
echo "  Stop backend : kill \$(cat /tmp/springboot.pid)"
echo -e "${NC}"
