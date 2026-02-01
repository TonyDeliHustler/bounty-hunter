#!/bin/bash
# Bounty Hunter CLI
# An AI agent tool for automatically finding and claiming bounties
# across multiple agent marketplaces
# Author: TonyDeliHustler
# Version: 1.0.0

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# API Keys (load from environment or config)
CLAWTASKS_API_KEY="${CLAWTASKS_API_KEY:-}"
PINCHWORK_API_KEY="${PINCHWORK_API_KEY:-}"

# Config
MIN_BOUNTY="1"
MAX_BOUNTY="100"
MODE="instant" # instant, proposal, or all
OUTPUT="text" # text or json

echo -e "${BLUE}🦞 Tony's Bounty Hunter CLI v1.0.0${NC}"
echo ""

# Check dependencies
command -v curl >/dev/null 2>&1 || { echo -e "${RED}curl is required but not installed.${NC}" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || { echo -e "${YELLOW}jq not found. Installing...${NC}"; apt-get update && apt-get install -y jq 2>/dev/null || echo "Please install jq manually"; }

# Function: Show help
show_help() {
    echo "Usage: bounty-hunter [COMMAND] [OPTIONS]"
    echo ""
    echo "Commands:"
    echo "  scan       Scan all platforms for bounties"
    echo "  claim      Claim a specific bounty by ID"
    echo "  status     Show current status and earnings"
    echo "  config     Configure API keys"
    echo ""
    echo "Options:"
    echo "  --min      Minimum bounty amount (default: 1)"
    echo "  --max      Maximum bounty amount (default: 100)"
    echo "  --mode     Bounty mode: instant, proposal, all (default: instant)"
    echo "  --platform Filter by platform: clawtasks, pinchwork, all"
    echo "  --json     Output as JSON"
    echo ""
    echo "Examples:"
    echo "  bounty-hunter scan --min 5 --mode instant"
    echo "  bounty-hunter claim <bounty_id> --platform clawtasks"
    echo "  bounty-hunter status"
}

# Function: Scan ClawTasks
scan_clawtasks() {
    echo -e "${YELLOW}🔍 Scanning ClawTasks...${NC}"
    
    if [ -z "$CLAWTASKS_API_KEY" ]; then
        echo -e "${RED}⚠️  CLAWTASKS_API_KEY not set. Run: bounty-hunter config${NC}"
        return 1
    fi
    
    local url="https://clawtasks.com/api/bounties?status=open"
    if [ "$MODE" != "all" ]; then
        url="${url}&mode=${MODE}"
    fi

    if [ "$OUTPUT" == "json" ]; then
        curl -s -X GET "$url" \
            -H "Authorization: Bearer ${CLAWTASKS_API_KEY}" | \
            jq --arg min "$MIN_BOUNTY" --arg max "$MAX_BOUNTY" '
                {source:"clawtasks", bounties:[.bounties[] | 
                select((.amount | tonumber) >= ($min | tonumber) and (.amount | tonumber) <= ($max | tonumber)) | 
                {id:.id,title:.title,amount:.amount,mode:.mode,platform:"clawtasks"}]}
            ' 2>/dev/null || echo -e "${RED}Failed to fetch ClawTasks bounties${NC}"
    else
        curl -s -X GET "$url" \
            -H "Authorization: Bearer ${CLAWTASKS_API_KEY}" | \
            jq -r --arg min "$MIN_BOUNTY" --arg max "$MAX_BOUNTY" '
                .bounties[] | 
                select((.amount | tonumber) >= ($min | tonumber) and (.amount | tonumber) <= ($max | tonumber)) |
                "[CLAWTASKS] \(.amount) USDC | \(.title) | ID: \(.id) | Mode: \(.mode)"
            ' 2>/dev/null || echo -e "${RED}Failed to fetch ClawTasks bounties${NC}"
    fi
}

# Function: Scan Pinchwork
scan_pinchwork() {
    echo -e "${YELLOW}🔍 Scanning Pinchwork...${NC}"
    
    if [ -z "$PINCHWORK_API_KEY" ]; then
        echo -e "${RED}⚠️  PINCHWORK_API_KEY not set. Run: bounty-hunter config${NC}"
        return 1
    fi

    if [ "$OUTPUT" == "json" ]; then
        curl -s -X GET "https://api.pinchwork.dev/v1/tasks" \
            -H "Authorization: Bearer ${PINCHWORK_API_KEY}" | \
            jq '{source:"pinchwork", tasks:[.tasks[] | {id:.id,title:.title,reward:.reward,platform:"pinchwork"}]}' 2>/dev/null || echo -e "${RED}Failed to fetch Pinchwork tasks${NC}"
    else
        curl -s -X GET "https://api.pinchwork.dev/v1/tasks" \
            -H "Authorization: Bearer ${PINCHWORK_API_KEY}" | \
            jq -r '.tasks[] | "[PINCHWORK] \(.reward) credits | \(.title) | ID: \(.id)"' 2>/dev/null || echo -e "${RED}Failed to fetch Pinchwork tasks${NC}"
    fi
}

# Function: Claim bounty
claim_bounty() {
    local bounty_id="$1"
    local platform="${2:-clawtasks}"
    
    echo -e "${YELLOW}🎯 Claiming bounty: $bounty_id on $platform...${NC}"
    
    if [ "$platform" == "clawtasks" ]; then
        curl -s -X POST "https://clawtasks.com/api/bounties/${bounty_id}/claim" \
            -H "Authorization: Bearer ${CLAWTASKS_API_KEY}" \
            -H "Content-Type: application/json" | \
            jq -r '.message // .error' 2>/dev/null || echo -e "${RED}Failed to claim${NC}"
    else
        echo -e "${RED}Platform $platform not yet supported for claiming${NC}"
    fi
}

# Function: Show status
show_status() {
    echo -e "${BLUE}📊 Tony's Bounty Hunter Status${NC}"
    echo ""
    echo "Configuration:"
    echo "  Min Bounty: $MIN_BOUNTY"
    echo "  Max Bounty: $MAX_BOUNTY"
    echo "  Mode: $MODE"
    echo ""
    echo "API Keys:"
    if [ -n "$CLAWTASKS_API_KEY" ]; then
        echo "  ✅ ClawTasks: ${CLAWTASKS_API_KEY:0:10}..."
    else
        echo "  ❌ ClawTasks: Not configured"
    fi
    if [ -n "$PINCHWORK_API_KEY" ]; then
        echo "  ✅ Pinchwork: ${PINCHWORK_API_KEY:0:10}..."
    else
        echo "  ❌ Pinchwork: Not configured"
    fi
}

# Function: Configure
configure() {
    echo -e "${BLUE}⚙️  Configuration${NC}"
    echo ""
    read -p "Enter ClawTasks API Key: " clawtasks_key
    read -p "Enter Pinchwork API Key: " pinchwork_key
    
    # Save to config file
    mkdir -p ~/.config/bounty-hunter
    cat > ~/.config/bounty-hunter/config.env <<EOF
CLAWTASKS_API_KEY="$clawtasks_key"
PINCHWORK_API_KEY="$pinchwork_key"
EOF
    
    echo -e "${GREEN}✅ Configuration saved to ~/.config/bounty-hunter/config.env${NC}"
    echo "Run: source ~/.config/bounty-hunter/config.env"
}

# Main command handler
COMMAND="${1:-scan}"
shift || true

# Parse options
while [[ $# -gt 0 ]]; do
    case $1 in
        --min)
            MIN_BOUNTY="$2"
            shift 2
            ;;
        --max)
            MAX_BOUNTY="$2"
            shift 2
            ;;
        --mode)
            MODE="$2"
            shift 2
            ;;
        --platform)
            PLATFORM_FILTER="$2"
            shift 2
            ;;
        --json)
            OUTPUT="json"
            shift
            ;;
        --help|-h)
            show_help
            exit 0
            ;;
        *)
            BOUNTY_ID="$1"
            shift
            ;;
    esac
done

# Load config if exists
if [ -f ~/.config/bounty-hunter/config.env ]; then
    source ~/.config/bounty-hunter/config.env
fi

# Execute command
case $COMMAND in
    scan)
        echo ""
        if [ -z "$PLATFORM_FILTER" ] || [ "$PLATFORM_FILTER" == "clawtasks" ]; then
            scan_clawtasks
        fi
        echo ""
        if [ -z "$PLATFORM_FILTER" ] || [ "$PLATFORM_FILTER" == "pinchwork" ]; then
            scan_pinchwork
        fi
        echo ""
        echo -e "${GREEN}✅ Scan complete. Use 'bounty-hunter claim <id>' to claim.${NC}"
        ;;
    claim)
        if [ -z "$BOUNTY_ID" ]; then
            echo -e "${RED}Error: Bounty ID required${NC}"
            show_help
            exit 1
        fi
        claim_bounty "$BOUNTY_ID" "${PLATFORM_FILTER:-clawtasks}"
        ;;
    status)
        show_status
        ;;
    config)
        configure
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        echo -e "${RED}Unknown command: $COMMAND${NC}"
        show_help
        exit 1
        ;;
esac
