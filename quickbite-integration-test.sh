#!/usr/bin/env bash

set -u

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE=(docker compose --project-directory "$SCRIPT_DIR")

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

usage() {
    echo "Usage: $0 [run | clean]"
}

compose_down() {
    "${COMPOSE[@]}" down
}

check_postgres() {
    local db_service="$1"
    local database="$2"

    "${COMPOSE[@]}" exec -T "$db_service" \
        pg_isready -U postgres -d "$database" >/dev/null 2>&1
}

run_integration_test() {
    echo -e "${YELLOW}Khởi chạy cụm QuickBite...${NC}"
    if ! "${COMPOSE[@]}" up -d --build; then
        echo -e "${RED}Không thể khởi chạy cụm Docker Compose.${NC}"
        compose_down
        return 1
    fi

    local postgres_ready=false
    local attempt
    local postgres_services=(
        "user-db-service:user_db"
        "restaurant-db-service:restaurant_db"
        "order-db-service:order_db"
        "notification-db-service:notification_db"
    )

    for attempt in 1 2 3 4 5; do
        postgres_ready=true
        for postgres_service in "${postgres_services[@]}"; do
            IFS=':' read -r db_service database <<< "$postgres_service"
            if ! check_postgres "$db_service" "$database"; then
                postgres_ready=false
                break
            fi
        done

        if [[ "$postgres_ready" == true ]]; then
            break
        fi

        echo -e "${YELLOW}PostgreSQL chưa sẵn sàng (lần $attempt/5), thử lại sau 2 giây...${NC}"
        sleep 2
    done

    if [[ "$postgres_ready" != true ]]; then
        echo -e "${RED}LỖI: PostgreSQL không sẵn sàng sau 10 giây.${NC}"
        compose_down
        return 1
    fi

    echo "PostgreSQL đã sẵn sàng. Chờ Spring Boot khởi động 5 giây..."
    sleep 5

    local gateway_status
    gateway_status="$(curl --silent --show-error --output /dev/null \
        --write-out '%{http_code}' --max-time 10 \
        http://localhost:8080/api/v1/users/actuator/health 2>/dev/null || true)"

    if [[ "$gateway_status" == "200" ]]; then
        echo -e "${GREEN}CỔNG GATEWAY HOẠT ĐỘNG ỔN ĐỊNH. HỆ THỐNG LIÊN THÔNG THÀNH CÔNG!${NC}"
        return 0
    fi

    echo -e "${RED}LỖI: Gateway không trả về 200 OK (HTTP: ${gateway_status:-không phản hồi}).${NC}"
    echo -e "${RED}30 dòng log cuối của gateway-service:${NC}"
    "${COMPOSE[@]}" logs --tail=30 gateway-service || true
    compose_down
    return 1
}

case "${1:-}" in
    run)
        run_integration_test
        ;;
    clean)
        compose_down
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac
