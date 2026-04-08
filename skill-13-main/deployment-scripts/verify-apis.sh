#!/bin/bash
# ═══════════════════════════════════════════════════════════════════════════════
#  verify-apis.sh — Task 4: Verify all backend APIs are available
#  Usage: chmod +x verify-apis.sh && ./verify-apis.sh [port]
# ═══════════════════════════════════════════════════════════════════════════════

PORT=${1:-8080}
BASE="http://localhost:$PORT/api"
PASS=0; FAIL=0

GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; NC='\033[0m'

pass() { echo -e "${GREEN}  ✔ PASS${NC} | $1"; ((PASS++)); }
fail() { echo -e "${RED}  ✘ FAIL${NC} | $1"; ((FAIL++)); }
section() { echo -e "\n${CYAN}── $1 ──${NC}"; }

echo -e "${CYAN}"
echo "═══════════════════════════════════════"
echo "   API Verification — Port $PORT"
echo "═══════════════════════════════════════"
echo -e "${NC}"

# ── Health Check ─────────────────────────────────────────────────
section "Health Check"
RES=$(curl -s -w "\n%{http_code}" "$BASE/health")
BODY=$(echo "$RES" | head -1); CODE=$(echo "$RES" | tail -1)
if [[ "$CODE" -eq 200 && "$BODY" == *"UP"* ]]; then
  pass "GET /api/health → $CODE | $BODY"
else
  fail "GET /api/health → $CODE | $BODY"
fi

# ── Create Employees ──────────────────────────────────────────────
section "POST /api/employees"
declare -A IDS
for entry in "Alice|Engineering|90000" "Bob|Marketing|65000" "Carol|HR|58000"; do
  NAME=$(echo $entry | cut -d'|' -f1)
  DEPT=$(echo $entry | cut -d'|' -f2)
  SAL=$(echo $entry | cut -d'|' -f3)
  RES=$(curl -s -w "\n%{http_code}" -X POST "$BASE/employees" \
    -H "Content-Type: application/json" \
    -d "{\"name\":\"$NAME\",\"department\":\"$DEPT\",\"salary\":$SAL}")
  BODY=$(echo "$RES" | head -1); CODE=$(echo "$RES" | tail -1)
  ID=$(echo "$BODY" | grep -o '"id":[0-9]*' | grep -o '[0-9]*' | head -1)
  if [[ "$CODE" -eq 201 ]]; then
    pass "POST /api/employees ($NAME) → $CODE | id=$ID"
    IDS[$NAME]=$ID
  else
    fail "POST /api/employees ($NAME) → $CODE | $BODY"
  fi
done

# ── Get All Employees ─────────────────────────────────────────────
section "GET /api/employees"
RES=$(curl -s -w "\n%{http_code}" "$BASE/employees")
BODY=$(echo "$RES" | head -1); CODE=$(echo "$RES" | tail -1)
COUNT=$(echo "$BODY" | grep -o '"id"' | wc -l)
if [[ "$CODE" -eq 200 && "$COUNT" -ge 3 ]]; then
  pass "GET /api/employees → $CODE | $COUNT records"
else
  fail "GET /api/employees → $CODE | count=$COUNT"
fi

# ── Get Employee by ID ────────────────────────────────────────────
section "GET /api/employees/{id}"
ALICE_ID=${IDS["Alice"]:-1}
RES=$(curl -s -w "\n%{http_code}" "$BASE/employees/$ALICE_ID")
BODY=$(echo "$RES" | head -1); CODE=$(echo "$RES" | tail -1)
if [[ "$CODE" -eq 200 && "$BODY" == *"Alice"* ]]; then
  pass "GET /api/employees/$ALICE_ID → $CODE | Found Alice"
else
  fail "GET /api/employees/$ALICE_ID → $CODE | $BODY"
fi

# ── Get by Department ─────────────────────────────────────────────
section "GET /api/employees?department=Engineering"
RES=$(curl -s -w "\n%{http_code}" "$BASE/employees?department=Engineering")
BODY=$(echo "$RES" | head -1); CODE=$(echo "$RES" | tail -1)
if [[ "$CODE" -eq 200 && "$BODY" == *"Alice"* ]]; then
  pass "GET /api/employees?department=Engineering → $CODE"
else
  fail "GET /api/employees?department=Engineering → $CODE"
fi

# ── Update Employee ───────────────────────────────────────────────
section "PUT /api/employees/{id}"
BOB_ID=${IDS["Bob"]:-2}
RES=$(curl -s -w "\n%{http_code}" -X PUT "$BASE/employees/$BOB_ID" \
  -H "Content-Type: application/json" \
  -d '{"name":"Bob Updated","department":"Marketing","salary":70000}')
BODY=$(echo "$RES" | head -1); CODE=$(echo "$RES" | tail -1)
if [[ "$CODE" -eq 200 && "$BODY" == *"Bob Updated"* ]]; then
  pass "PUT /api/employees/$BOB_ID → $CODE | Updated salary"
else
  fail "PUT /api/employees/$BOB_ID → $CODE | $BODY"
fi

# ── Stats ─────────────────────────────────────────────────────────
section "GET /api/employees/stats"
RES=$(curl -s -w "\n%{http_code}" "$BASE/employees/stats")
BODY=$(echo "$RES" | head -1); CODE=$(echo "$RES" | tail -1)
if [[ "$CODE" -eq 200 && "$BODY" == *"totalEmployees"* ]]; then
  pass "GET /api/employees/stats → $CODE | $BODY"
else
  fail "GET /api/employees/stats → $CODE | $BODY"
fi

# ── Delete Employee ───────────────────────────────────────────────
section "DELETE /api/employees/{id}"
CAROL_ID=${IDS["Carol"]:-3}
RES=$(curl -s -w "\n%{http_code}" -X DELETE "$BASE/employees/$CAROL_ID")
CODE=$(echo "$RES" | tail -1)
if [[ "$CODE" -eq 200 ]]; then
  pass "DELETE /api/employees/$CAROL_ID → $CODE"
else
  fail "DELETE /api/employees/$CAROL_ID → $CODE"
fi

# ── 404 Handling ──────────────────────────────────────────────────
section "Error Handling (404)"
RES=$(curl -s -w "\n%{http_code}" "$BASE/employees/99999")
CODE=$(echo "$RES" | tail -1)
if [[ "$CODE" -eq 404 ]]; then
  pass "GET /api/employees/99999 → $CODE (correct 404)"
else
  fail "GET /api/employees/99999 → $CODE (expected 404)"
fi

# ── Summary ───────────────────────────────────────────────────────
echo ""
echo -e "${CYAN}═══════════════════════════════════════${NC}"
TOTAL=$((PASS + FAIL))
if [[ $FAIL -eq 0 ]]; then
  echo -e "${GREEN}  ALL $TOTAL TESTS PASSED ✔${NC}"
else
  echo -e "${YELLOW}  $PASS/$TOTAL PASSED | $FAIL FAILED${NC}"
fi
echo -e "${CYAN}═══════════════════════════════════════${NC}"
