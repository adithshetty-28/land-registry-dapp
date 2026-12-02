#!/bin/bash

# ============================================================
#  Land Registry DApp — One-Command Dev Startup
#  Usage: ./start-dev.sh [inspector-address]
#  Default inspector: Account #0 (0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266)
# ============================================================

INSPECTOR=${1:-"0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266"}
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo ""
echo -e "${BLUE}╔════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║   Land Registry DApp — Dev Startup     ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════╝${NC}"
echo ""

# ── Step 1: Kill lingering processes ──
echo -e "${YELLOW}[1/5] Cleaning up old processes...${NC}"
lsof -i :8545 -t 2>/dev/null | xargs -r kill -9
lsof -i :5173 -t 2>/dev/null | xargs -r kill -9
lsof -i :5174 -t 2>/dev/null | xargs -r kill -9
sleep 1
echo -e "${GREEN}      ✓ Ports 8545, 5173, 5174 cleared${NC}"

# ── Step 2: Start Hardhat node in background ──
echo -e "${YELLOW}[2/5] Starting Hardhat local blockchain...${NC}"
cd "$ROOT_DIR"
npx hardhat node > /tmp/hardhat-node.log 2>&1 &
HARDHAT_PID=$!

# Wait until node is ready
for i in {1..20}; do
  if lsof -i :8545 -t &>/dev/null; then
    echo -e "${GREEN}      ✓ Hardhat node running (PID: $HARDHAT_PID)${NC}"
    break
  fi
  if [ $i -eq 20 ]; then
    echo -e "${RED}      ✗ Hardhat node failed to start. Check /tmp/hardhat-node.log${NC}"
    exit 1
  fi
  sleep 0.5
done

# ── Step 3: Deploy contract ──
echo -e "${YELLOW}[3/5] Deploying LandRegistry contract...${NC}"
DEPLOY_OUTPUT=$(npx hardhat run scripts/deploy.js --network localhost 2>&1)
if echo "$DEPLOY_OUTPUT" | grep -q "deployed to"; then
  CONTRACT_ADDR=$(echo "$DEPLOY_OUTPUT" | grep "deployed to:" | awk '{print $NF}')
  echo -e "${GREEN}      ✓ Contract deployed: $CONTRACT_ADDR${NC}"
else
  echo -e "${RED}      ✗ Deployment failed:${NC}"
  echo "$DEPLOY_OUTPUT"
  kill $HARDHAT_PID 2>/dev/null
  exit 1
fi

# ── Step 4: Grant inspector role ──
echo -e "${YELLOW}[4/5] Granting INSPECTOR_ROLE to $INSPECTOR...${NC}"
GRANT_OUTPUT=$(TARGET_ADDRESS="$INSPECTOR" npx hardhat run scripts/grantInspector.js --network localhost 2>&1)
if echo "$GRANT_OUTPUT" | grep -q "Success"; then
  echo -e "${GREEN}      ✓ INSPECTOR_ROLE granted${NC}"
else
  echo -e "${RED}      ✗ Grant failed:${NC}"
  echo "$GRANT_OUTPUT"
  kill $HARDHAT_PID 2>/dev/null
  exit 1
fi

# ── Step 5: Start frontend ──
echo -e "${YELLOW}[5/5] Starting React frontend...${NC}"
echo ""
echo -e "${BLUE}══════════════════════════════════════════${NC}"
echo -e "${GREEN}  Everything is ready! Open your browser:${NC}"
echo -e "${GREEN}  → http://localhost:5173${NC}"
echo -e "${BLUE}══════════════════════════════════════════${NC}"
echo ""
echo -e "  MetaMask settings:"
echo -e "  • Network Name : Hardhat Local"
echo -e "  • RPC URL      : http://127.0.0.1:8545"
echo -e "  • Chain ID     : 31337"
echo -e "  • Inspector    : $INSPECTOR"
echo ""
echo -e "${YELLOW}  Press Ctrl+C to stop everything.${NC}"
echo ""

# Trap Ctrl+C to kill hardhat too
cleanup() {
  echo ""
  echo -e "${YELLOW}Shutting down...${NC}"
  kill $HARDHAT_PID 2>/dev/null
  exit 0
}
trap cleanup INT TERM

cd "$ROOT_DIR/client"
npm run dev -- --host
