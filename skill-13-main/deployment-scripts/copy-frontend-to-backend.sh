#!/bin/bash
# ═══════════════════════════════════════════════════════════════════════════════
#  copy-frontend-to-backend.sh
#  Task 5 Alternative: Deploy React build inside the Spring Boot JAR
#  (Use this when Nginx is NOT available)
# ═══════════════════════════════════════════════════════════════════════════════

set -e

FRONTEND_BUILD="./react-frontend/build"
BACKEND_STATIC="./springboot-backend/src/main/resources/static"

GREEN='\033[0;32m'; BLUE='\033[0;34m'; NC='\033[0m'

echo -e "${BLUE}[ℹ] Copying React build → Spring Boot static folder${NC}"
[[ -d "$FRONTEND_BUILD" ]] || { echo "Build folder not found. Run: cd react-frontend && npm run build"; exit 1; }

rm -rf "$BACKEND_STATIC"
mkdir -p "$BACKEND_STATIC"
cp -r "$FRONTEND_BUILD"/. "$BACKEND_STATIC"/

echo -e "${GREEN}[✔] Frontend copied to $BACKEND_STATIC${NC}"
echo -e "${BLUE}[ℹ] Now repackage the JAR:${NC}"
echo "    cd springboot-backend && mvn package -DskipTests"
echo "    java -jar target/employee-management.jar"
echo ""
echo -e "${BLUE}[ℹ] Access app at: http://localhost:8080${NC}"
