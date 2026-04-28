#!/bin/bash

# ホテル請求書分析システム - IBM Cloud Code Engine デプロイスクリプト

set -euo pipefail

# 色の定義
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# デフォルト値
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$SCRIPT_DIR"
IMAGE_NAME="${IMAGE_NAME:-hotel-invoice-analyzer}"
IMAGE_TAG="${IMAGE_TAG:-latest}"
APP_NAME="${APP_NAME:-hotel-invoice-analyzer}"
SECRET_NAME="${SECRET_NAME:-watsonx-secret}"
REGION="${REGION:-us-south}"
PORT="${PORT:-8501}"
CPU="${CPU:-2}"
MEMORY="${MEMORY:-4G}"
MIN_SCALE="${MIN_SCALE:-0}"
MAX_SCALE="${MAX_SCALE:-2}"
REGISTRY_HOST="${REGISTRY_HOST:-us.icr.io}"

# ロゴ表示
echo -e "${BLUE}"
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║   ホテル請求書分析システム - Code Engine デプロイスクリプト ║"
echo "║   IBM Cloud Code Engine 用                                 ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo -e "${NC}"

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

require_command() {
    local cmd="$1"
    local message="$2"
    if ! command -v "$cmd" >/dev/null 2>&1; then
        print_error "$message"
        exit 1
    fi
}

mask_value() {
    local value="$1"
    local length="${#value}"

    if [ "$length" -le 8 ]; then
        printf '********'
    else
        printf '%s****%s' "${value:0:4}" "${value: -4}"
    fi
}

load_env_file() {
    if [ ! -f "$PROJECT_DIR/.env" ]; then
        print_warning ".env ファイルが見つかりません。"
        print_info ".env.example から .env を作成してください。"
        exit 1
    fi

    set -a
    # shellcheck disable=SC1091
    source "$PROJECT_DIR/.env"
    set +a
}

check_required_env() {
    local missing=0

    for var_name in REGISTRY_NAMESPACE CE_PROJECT_NAME WATSONX_URL WATSONX_PROJECT_ID WATSONX_API_KEY; do
        if [ -z "${!var_name:-}" ]; then
            print_error "$var_name が設定されていません。"
            missing=1
        fi
    done

    WATSONX_MODEL_NAME="${WATSONX_MODEL_NAME:-ibm/granite-13b-chat-v2}"
    MAX_FILE_SIZE_MB="${MAX_FILE_SIZE_MB:-10}"
    MAX_FILES="${MAX_FILES:-5}"
    DEBUG_MODE="${DEBUG_MODE:-false}"

    if [ "$missing" -ne 0 ]; then
        echo ""
        print_info ".env に以下を設定してください:"
        echo "  REGISTRY_NAMESPACE=your-registry-namespace"
        echo "  CE_PROJECT_NAME=your-code-engine-project"
        echo "  WATSONX_URL=https://us-south.ml.cloud.ibm.com"
        echo "  WATSONX_PROJECT_ID=your-project-id"
        echo "  WATSONX_API_KEY=your-api-key"
        exit 1
    fi
}

show_configuration() {
    FULL_IMAGE="${REGISTRY_HOST}/${REGISTRY_NAMESPACE}/${IMAGE_NAME}:${IMAGE_TAG}"

    echo ""
    print_info "現在の設定"
    echo "  Code Engine Project : ${CE_PROJECT_NAME}"
    echo "  Region              : ${REGION}"
    echo "  Registry Namespace  : ${REGISTRY_NAMESPACE}"
    echo "  Image               : ${FULL_IMAGE}"
    echo "  Application Name    : ${APP_NAME}"
    echo "  Secret Name         : ${SECRET_NAME}"
    echo "  Port                : ${PORT}"
    echo "  CPU / Memory        : ${CPU} / ${MEMORY}"
    echo "  Scale               : min=${MIN_SCALE}, max=${MAX_SCALE}"
    echo "  WATSONX_URL         : ${WATSONX_URL}"
    echo "  WATSONX_PROJECT_ID  : ${WATSONX_PROJECT_ID}"
    echo "  WATSONX_MODEL_NAME  : ${WATSONX_MODEL_NAME}"
    echo "  WATSONX_API_KEY     : $(mask_value "${WATSONX_API_KEY}")"
    echo ""
}

check_prerequisites() {
    print_info "前提条件をチェック中..."

    require_command "docker" "Docker が見つかりません。Docker または Rancher Desktop / Docker Desktop を確認してください。"
    require_command "ibmcloud" "IBM Cloud CLI が見つかりません。事前にインストールしてください。"

    if ! ibmcloud plugin list 2>/dev/null | grep -q "code-engine"; then
        print_error "Code Engine プラグインが見つかりません。'ibmcloud plugin install code-engine' を実行してください。"
        exit 1
    fi

    load_env_file
    check_required_env

    print_success "Docker: 利用可能"
    print_success "IBM Cloud CLI: 利用可能"
    print_success "Code Engine plugin: 利用可能"
    print_success ".env: 読み込み済み"
    print_success "必須環境変数: 確認済み"
}

login_registry() {
    print_info "IBM Cloud Container Registry にログイン中..."
    ibmcloud target -r "${REGION}"
    ibmcloud cr login

    if ! ibmcloud cr namespace-list | awk '{print $1}' | grep -qx "${REGISTRY_NAMESPACE}"; then
        print_warning "Namespace '${REGISTRY_NAMESPACE}' が存在しません。作成します..."
        ibmcloud cr namespace-add "${REGISTRY_NAMESPACE}"
    fi

    print_success "Container Registry ログイン完了"
}

select_ce_project() {
    print_info "Code Engine Project を選択中..."
    ibmcloud ce project select --name "${CE_PROJECT_NAME}"
    print_success "Code Engine Project 選択完了"
}

build_image() {
    print_info "Docker イメージをビルド中..."
    docker build -t "${FULL_IMAGE}" "${PROJECT_DIR}"
    print_success "イメージビルド完了"
}

push_image() {
    print_info "Docker イメージをプッシュ中..."
    docker push "${FULL_IMAGE}"
    print_success "イメージプッシュ完了"
}

secret_exists() {
    ibmcloud ce secret get --name "${SECRET_NAME}" >/dev/null 2>&1
}

create_or_update_secret() {
    if secret_exists; then
        print_warning "Secret '${SECRET_NAME}' は既に存在します。更新します..."
        ibmcloud ce secret delete --name "${SECRET_NAME}" --force
    else
        print_info "Secret '${SECRET_NAME}' を作成します..."
    fi

    ibmcloud ce secret create --name "${SECRET_NAME}" \
        --from-literal "WATSONX_API_KEY=${WATSONX_API_KEY}"

    print_success "Secret 設定完了"
}

application_exists() {
    ibmcloud ce application get --name "${APP_NAME}" >/dev/null 2>&1
}

create_application() {
    print_info "Code Engine Application を新規作成中..."
    ibmcloud ce application create \
        --name "${APP_NAME}" \
        --image "${FULL_IMAGE}" \
        --port "${PORT}" \
        --cpu "${CPU}" \
        --memory "${MEMORY}" \
        --min-scale "${MIN_SCALE}" \
        --max-scale "${MAX_SCALE}" \
        --env "WATSONX_URL=${WATSONX_URL}" \
        --env "WATSONX_PROJECT_ID=${WATSONX_PROJECT_ID}" \
        --env "WATSONX_MODEL_NAME=${WATSONX_MODEL_NAME}" \
        --env "MAX_FILE_SIZE_MB=${MAX_FILE_SIZE_MB}" \
        --env "MAX_FILES=${MAX_FILES}" \
        --env "DEBUG_MODE=${DEBUG_MODE}" \
        --secret-env "WATSONX_API_KEY=${SECRET_NAME}:WATSONX_API_KEY"

    print_success "Application 作成完了"
}

update_application() {
    print_info "既存の Code Engine Application を更新中..."
    ibmcloud ce application update \
        --name "${APP_NAME}" \
        --image "${FULL_IMAGE}" \
        --port "${PORT}" \
        --cpu "${CPU}" \
        --memory "${MEMORY}" \
        --min-scale "${MIN_SCALE}" \
        --max-scale "${MAX_SCALE}" \
        --env "WATSONX_URL=${WATSONX_URL}" \
        --env "WATSONX_PROJECT_ID=${WATSONX_PROJECT_ID}" \
        --env "WATSONX_MODEL_NAME=${WATSONX_MODEL_NAME}" \
        --env "MAX_FILE_SIZE_MB=${MAX_FILE_SIZE_MB}" \
        --env "MAX_FILES=${MAX_FILES}" \
        --env "DEBUG_MODE=${DEBUG_MODE}" \
        --secret-env "WATSONX_API_KEY=${SECRET_NAME}:WATSONX_API_KEY"

    print_success "Application 更新完了"
}

deploy_application() {
    create_or_update_secret

    if application_exists; then
        update_application
    else
        create_application
    fi
}

show_status() {
    echo ""
    print_info "デプロイ結果"
    ibmcloud ce application get --name "${APP_NAME}"
    echo ""
    print_info "ログ確認コマンド"
    echo "  ibmcloud ce application logs --name ${APP_NAME} --follow"
}

show_menu() {
    echo -e "${BLUE}Code Engine デプロイオプションを選択してください:${NC}"
    echo "1) ビルド + プッシュ + デプロイ"
    echo "2) ビルド + プッシュのみ"
    echo "3) Secret の作成 / 更新のみ"
    echo "4) Application のデプロイ / 更新のみ"
    echo "5) Application の状態確認"
    echo "6) Application ログ表示"
    echo "7) 終了"
    echo ""
}

confirm_execution() {
    read -r -p "続行しますか？ (y/n): " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
        print_info "キャンセルしました"
        exit 0
    fi
}

show_logs() {
    print_info "Application ログを表示します（Ctrl+C で終了）..."
    ibmcloud ce application logs --name "${APP_NAME}" --follow
}

main() {
    check_prerequisites
    show_configuration
    confirm_execution
    select_ce_project

    while true; do
        show_menu
        read -r -p "選択してください (1-7): " choice
        echo ""

        case "$choice" in
            1)
                login_registry
                build_image
                push_image
                deploy_application
                show_status
                ;;
            2)
                login_registry
                build_image
                push_image
                ;;
            3)
                create_or_update_secret
                ;;
            4)
                deploy_application
                show_status
                ;;
            5)
                show_status
                ;;
            6)
                show_logs
                ;;
            7)
                print_info "終了します"
                exit 0
                ;;
            *)
                print_error "無効な選択です"
                ;;
        esac

        echo ""
        read -r -p "Enter キーを押して続行..."
        clear
        show_configuration
    done
}

main

# Made with Bob