#!/bin/bash

# Цвета для консольного вывода
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Функции цветного вывода
print_error() {
    echo -e "${RED} $1${NC}"
}

print_success() {
    echo -e "${GREEN} $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}$1${NC}"
}

print_info() {
    echo -e "${BLUE} $1${NC}"
}

print_step() {
    echo -e "${PURPLE} $1${NC}"
}

print_debug() {
    echo -e "${CYAN} $1${NC}"
}

# Константы
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="build"
CMAKE_LIST="CMakeLists.txt"
REPO_CONFIG=".repo_config"

# Переменные флагов
CLEAR_BUILD=false
RUN_AFTER_BUILD=false
UPDATE_REPO=false
SHOW_HELP=false

# Cправкa
show_help() {
    cat << EOF
Usage: $0 [OPTIONS]

Скрипт сборки C++ проекта

Options:
    -h, --help      Показать эту справку
    -c, --clear     Очистить директорию сборки перед сборкой
    -r, --run       Запустить программу после успешной сборки
    -u, --update    Обновить репозиторий (git pull) перед сборкой

Examples:
    $0              # Простая сборка
    $0 -c           # Очистка и сборка
    $0 -r           # Сборка и запуск
    $0 -c -r        # Очистка, сборка и запуск
    $0 -u -c -r     # Обновление, очистка, сборка и запуск
EOF
}

check_dependencies() {
    local deps=("git" "cmake" "g++" "make")
    local missing=()

    for dep in "${deps[@]}"; do
        if ! command -v "$dep" &> /dev/null; then
            missing+=("$dep")
        fi
    done

    if [[ ${#missing[@]} -gt 0 ]]; then
        print_error "Отсутствуют зависимости: ${missing[*]}"
        exit 1
    fi
}

update_repository() {
    print_step "Обновление репозитория..."
    if git pull; then
        print_success "Репозиторий успешно обновлен"
    else
        print_error "Ошибка при обновлении репозитория"
        exit 1
    fi
}

clear_build() {
    print_step "Очистка директории сборки..."
    if [[ -d "$BUILD_DIR" ]]; then
        if rm -rf "$BUILD_DIR"; then
            print_success "Директория $BUILD_DIR очищена"
        else
            print_error "Ошибка при очистке $BUILD_DIR"
            exit 1
        fi
    else
        print_info "Директория $BUILD_DIR не существует, очистка не требуется"
    fi
}

create_build_dir() {
    if [[ ! -d "$BUILD_DIR" ]]; then
        print_step "Создание директории сборки..."
        if mkdir -p "$BUILD_DIR"; then
            print_success "Директория $BUILD_DIR создана"
        else
            print_error "Ошибка при создании $BUILD_DIR"
            exit 1
        fi
    fi
}

configure_cmake() {
    print_step "Настройка CMake..."
    if cmake -S . -B "$BUILD_DIR"; then
        print_success "CMake конфигурация завершена"
    else
        print_error "Ошибка CMake конфигурации"
        exit 1
    fi
}

build_project() {
    print_step "Сборка проекта..."

    # Загрузка конфигурации сборки если есть
    local build_type="Release"
    if [[ -f "$REPO_CONFIG" ]]; then
        source "$REPO_CONFIG"
        if [[ -n "$DEFAULT_BUILD_TYPE" ]]; then
            build_type="$DEFAULT_BUILD_TYPE"
        fi
    fi

    print_info "Тип сборки: $build_type"

    if cmake --build "$BUILD_DIR" --config "$build_type" -j$(nproc); then
        print_success "Сборка завершена успешно"
    else
        print_error "Ошибка сборки"
        exit 1
    fi
}

run_program() {
    print_step "Запуск программы..."

    # Поиск исполняемого файла
    local executable
    executable=$(find "$BUILD_DIR" -type f -executable ! -name "*.so" ! -name "*.dylib" ! -name "*.dll" | head -n 1)

    if [[ -z "$executable" ]]; then
        print_error "Исполняемый файл не найден"
        exit 1
    fi

    print_info "Запуск: $executable"

    if [[ -x "$executable" ]]; then
        # Запуск с передачей всех оставшихся аргументов
        if "$executable" "$@"; then
            print_success "Программа завершилась успешно"
        else
            local exit_code=$?
            print_warning "Программа завершилась с кодом: $exit_code"
            exit $exit_code
        fi
    else
        print_error "Файл не является исполняемым: $executable"
        exit 1
    fi
}

# Функция проверки наличия CMakeLists.txt
check_cmake_lists() {
    if [[ ! -f "$CMAKE_LIST" ]]; then
        print_error "Файл $CMAKE_LIST не найден в текущей директории"
        print_info "Запустите скрипт из корневой директории проекта"
        exit 1
    fi
}

# Функция парсинга аргументов
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                SHOW_HELP=true
                shift
                ;;
            -c|--clear)
                CLEAR_BUILD=true
                shift
                ;;
            -r|--run)
                RUN_AFTER_BUILD=true
                shift
                ;;
            -u|--update)
                UPDATE_REPO=true
                shift
                ;;
            --) # Конец опций
                shift
                break
                ;;
            -*)
                print_error "Неизвестная опция: $1"
                show_help
                exit 1
                ;;
            *)
                # Неопциональные аргументы (для передачи в программу при --run)
                break
                ;;
        esac
    done
}

main() {
    print_info "Запуск скрипта сборки C++ проекта"

    # Парсинг аргументов
    parse_arguments "$@"

    # Показать справку если запрошено
    if [[ "$SHOW_HELP" == true ]]; then
        show_help
        exit 0
    fi

    # Проверка зависимостей
    check_dependencies

    # Проверка наличия CMakeLists.txt
    check_cmake_lists

    if [[ "$UPDATE_REPO" == true ]]; then
        update_repository
    fi

    if [[ "$CLEAR_BUILD" == true ]]; then
        clear_build
    fi

    # Создание директории сборки
    create_build_dir

    # Настройка CMake
    configure_cmake

    # Сборка проекта
    build_project

    # Запуск программы если запрошено
    if [[ "$RUN_AFTER_BUILD" == true ]]; then
        # Передаем оставшиеся аргументы в программу
        run_program "$@"
    fi

    print_success "Все операции завершены успешно!"
}

# Запуск основной функции со всеми аргументами
main "$@"
