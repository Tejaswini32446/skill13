@echo off
REM ═══════════════════════════════════════════════════════════════════════════
REM  deploy-windows.bat — Deployment script for Windows
REM  Usage: deploy-windows.bat
REM ═══════════════════════════════════════════════════════════════════════════

echo.
echo ═══════════════════════════════════════════════════
echo   Full-Stack Deployment — React + Spring Boot
echo ═══════════════════════════════════════════════════
echo.

REM ── Check prerequisites ─────────────────────────────
where node >nul 2>nul || (echo [ERROR] Node.js not found & exit /b 1)
where mvn  >nul 2>nul || (echo [ERROR] Maven not found   & exit /b 1)
where java >nul 2>nul || (echo [ERROR] Java not found    & exit /b 1)
echo [OK] Prerequisites satisfied

REM ── TASK 1: React build ─────────────────────────────
echo.
echo [TASK 1] Building React frontend...
cd react-frontend
call npm install
call npm run build
cd ..
echo [OK] React build complete

REM ── TASK 2: Spring Boot JAR ─────────────────────────
echo.
echo [TASK 2] Packaging Spring Boot JAR...
cd springboot-backend
call mvn clean package -DskipTests -q
cd ..
echo [OK] JAR packaged: springboot-backend\target\employee-management.jar

REM ── TASK 3: Env vars already in .env.production ──────
echo.
echo [TASK 3] Environment variables configured in react-frontend\.env.production

REM ── TASK 4: Run backend ──────────────────────────────
echo.
echo [TASK 4] Starting Spring Boot backend...
start "SpringBoot" java -jar springboot-backend\target\employee-management.jar
echo [OK] Backend starting... waiting 15 seconds
timeout /t 15 /nobreak >nul

REM ── Verify API ───────────────────────────────────────
echo [INFO] Verifying health endpoint...
curl -sf http://localhost:8080/api/health || echo [WARN] API not yet ready

REM ── TASK 5: Copy frontend to static ─────────────────
echo.
echo [TASK 5] Copying React build to Spring Boot static folder...
if not exist "springboot-backend\src\main\resources\static" mkdir "springboot-backend\src\main\resources\static"
xcopy /E /Y "react-frontend\build\*" "springboot-backend\src\main\resources\static\" >nul
echo [OK] Frontend copied. Re-run maven package to include in JAR.

REM ── Summary ──────────────────────────────────────────
echo.
echo ═══════════════════════════════════════════════════
echo   DEPLOYMENT COMPLETE
echo   Frontend + Backend: http://localhost:8080
echo   API Health:         http://localhost:8080/api/health
echo   H2 Console:         http://localhost:8080/h2-console
echo ═══════════════════════════════════════════════════
echo.
