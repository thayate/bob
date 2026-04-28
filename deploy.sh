#!/bin/bash

# ホテル請求書分析システム - デプロイスクリプト
# Rancher Desktop用クイックスタート

set -e

# 色の定義
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ロゴ表示
echo -e "${BLUE}"
echo "╔═══════════════════════════════════════════════════════╗"
echo "║   ホテル請求書分析システム - デプロイスクリプト      ║"
echo "║   Rancher Desktop用                                   ║"
echo "╚═══════════════════════════════════════════════════════╝"
echo -e "${NC}"

# 関数定義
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

# 前提条件のチェック
check_prerequisites() {
    print_info "前提条件をチェック中..."
    
    # Dockerコマンドの確認
    if ! command -v docker &> /dev/null; then
        print_error "Dockerが見つかりません。Rancher Desktopがインストールされているか確認してください。"
        exit 1
    fi
    print_success "Docker: インストール済み"
    
    # Docker Composeの確認
    if ! command -v docker compose &> /dev/null; then
        print_error "Docker Composeが見つかりません。"
        exit 1
    fi
    print_success "Docker Compose: インストール済み"
    
    # .envファイルの確認
    if [ ! -f .env ]; then
        print_warning ".envファイルが見つかりません。"
        print_info ".env.exampleから.envを作成します..."
        cp .env.example .env
        print_warning ".envファイルを編集してAPIキーを設定してください。"
        echo ""
        read -p "エディタで.envファイルを開きますか？ (y/n): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            ${EDITOR:-nano} .env
        fi
    else
        print_success ".env: 存在確認済み"
    fi
    
    # APIキーの確認
    if grep -q "WATSONX_API_KEY=$" .env || grep -q "WATSONX_API_KEY=\"\"" .env; then
        print_error "WATSONX_API_KEYが設定されていません。"
        print_info ".envファイルを編集してAPIキーを設定してください。"
        exit 1
    fi
    print_success "API設定: 確認済み"
    
    echo ""
}

# メニュー表示
show_menu() {
    echo -e "${BLUE}デプロイオプションを選択してください:${NC}"
    echo "1) 本番環境デプロイ（docker-compose.yml）"
    echo "2) 開発環境デプロイ（docker-compose.dev.yml）"
    echo "3) イメージのビルドのみ"
    echo "4) コンテナの停止"
    echo "5) コンテナの停止と削除"
    echo "6) ログの表示"
    echo "7) ステータスの確認"
    echo "8) クリーンアップ（すべて削除）"
    echo "9) 終了"
    echo ""
}

# 本番環境デプロイ
deploy_production() {
    print_info "本番環境をデプロイ中..."
    
    # イメージのビルド
    print_info "Dockerイメージをビルド中..."
    docker compose build
    
    # コンテナの起動
    print_info "コンテナを起動中..."
    docker compose up -d
    
    # 起動待機
    print_info "起動を待機中..."
    sleep 5
    
    # ステータス確認
    docker compose ps
    
    print_success "デプロイ完了！"
    print_info "アプリケーションにアクセス: http://localhost:8501"
    echo ""
    print_info "ログを表示するには: docker compose logs -f"
}

# 開発環境デプロイ
deploy_development() {
    print_info "開発環境をデプロイ中..."
    
    # イメージのビルド
    print_info "Dockerイメージをビルド中..."
    docker compose -f docker-compose.dev.yml build
    
    # コンテナの起動
    print_info "コンテナを起動中..."
    docker compose -f docker-compose.dev.yml up -d
    
    # 起動待機
    print_info "起動を待機中..."
    sleep 5
    
    # ステータス確認
    docker compose -f docker-compose.dev.yml ps
    
    print_success "デプロイ完了！"
    print_info "アプリケーションにアクセス: http://localhost:8501"
    print_warning "開発モード: コードの変更は自動的に反映されます"
    echo ""
    print_info "ログを表示するには: docker compose -f docker-compose.dev.yml logs -f"
}

# イメージのビルドのみ
build_only() {
    print_info "Dockerイメージをビルド中..."
    docker compose build
    print_success "ビルド完了！"
}

# コンテナの停止
stop_containers() {
    print_info "コンテナを停止中..."
    docker compose stop 2>/dev/null || true
    docker compose -f docker-compose.dev.yml stop 2>/dev/null || true
    print_success "コンテナを停止しました"
}

# コンテナの停止と削除
down_containers() {
    print_info "コンテナを停止して削除中..."
    docker compose down 2>/dev/null || true
    docker compose -f docker-compose.dev.yml down 2>/dev/null || true
    print_success "コンテナを削除しました"
}

# ログの表示
show_logs() {
    print_info "ログを表示します（Ctrl+Cで終了）..."
    echo ""
    if docker compose ps | grep -q "hotel-invoice-analyzer"; then
        docker compose logs -f
    elif docker compose -f docker-compose.dev.yml ps | grep -q "hotel-invoice-analyzer-dev"; then
        docker compose -f docker-compose.dev.yml logs -f
    else
        print_warning "実行中のコンテナが見つかりません"
    fi
}

# ステータスの確認
check_status() {
    print_info "コンテナのステータス:"
    echo ""
    docker compose ps 2>/dev/null || true
    docker compose -f docker-compose.dev.yml ps 2>/dev/null || true
    echo ""
    
    print_info "イメージ:"
    docker images | grep hotel-invoice-analyzer || print_warning "イメージが見つかりません"
    echo ""
    
    print_info "リソース使用状況:"
    docker stats --no-stream --format "table {{.Container}}\t{{.CPUPerc}}\t{{.MemUsage}}" 2>/dev/null | grep hotel-invoice || print_warning "実行中のコンテナが見つかりません"
}

# クリーンアップ
cleanup() {
    print_warning "すべてのコンテナ、イメージ、ボリュームを削除します。"
    read -p "続行しますか？ (y/n): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        print_info "クリーンアップ中..."
        docker compose down -v 2>/dev/null || true
        docker compose -f docker-compose.dev.yml down -v 2>/dev/null || true
        docker rmi hotel-invoice-analyzer:latest 2>/dev/null || true
        print_success "クリーンアップ完了"
    else
        print_info "キャンセルしました"
    fi
}

# メイン処理
main() {
    check_prerequisites
    
    while true; do
        show_menu
        read -p "選択してください (1-9): " choice
        echo ""
        
        case $choice in
            1)
                deploy_production
                ;;
            2)
                deploy_development
                ;;
            3)
                build_only
                ;;
            4)
                stop_containers
                ;;
            5)
                down_containers
                ;;
            6)
                show_logs
                ;;
            7)
                check_status
                ;;
            8)
                cleanup
                ;;
            9)
                print_info "終了します"
                exit 0
                ;;
            *)
                print_error "無効な選択です"
                ;;
        esac
        
        echo ""
        read -p "Enterキーを押して続行..."
        clear
    done
}

# スクリプト実行
main

# Made with Bob
