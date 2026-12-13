cmake_minimum_required(VERSION 3.21)

project(SStudioCTV VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Network WebSockets)
qt_standard_project_setup(REQUIRES 6.5)
# QML nằm trong nhiều thư mục con của cùng một module: cần qmldir cho từng thư mục (Qt >= 6.8).
if(QT_KNOWN_POLICY_QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()

qt_add_executable(sstudio
    src/main.cpp
    src/core/AppConfig.h            src/core/AppConfig.cpp
    src/core/SupabaseClient.h       src/core/SupabaseClient.cpp
    src/core/RealtimeClient.h       src/core/RealtimeClient.cpp
    src/models/RecordListModel.h    src/models/RecordListModel.cpp
    src/models/CtvFilterModel.h     src/models/CtvFilterModel.cpp
    src/Backend.h                   src/Backend.cpp
)
target_include_directories(sstudio PRIVATE src)

set_source_files_properties(qml/Theme.qml qml/Equipment.qml qml/components/Icons.qml
    PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

# Chọn ảnh bìa giải từ máy: bản web mở hộp chọn file của trình duyệt qua API nội bộ của Qt cho WebAssembly,
# bản Windows gọi thẳng hộp chọn file của Windows. (Không dùng QtQuick.Dialogs: nó làm bản web nặng thêm ~4,5 MB.)
if(EMSCRIPTEN)
    target_link_libraries(sstudio PRIVATE Qt6::GuiPrivate)
    # index.html chuyển địa chỉ máy chủ + anon key vào ứng dụng qua biến môi trường (xem AppConfig.cpp).
    set_target_properties(sstudio PROPERTIES QT_WASM_EXTRA_EXPORTED_METHODS "ENV")
elseif(WIN32)
    target_link_libraries(sstudio PRIVATE comdlg32)
endif()

qt_add_qml_module(sstudio
    URI SStudio
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/Theme.qml
        qml/Equipment.qml
        qml/LoginPage.qml
        qml/components/Icons.qml
        qml/components/Icon.qml
        qml/components/AppBackground.qml
        qml/components/GlassPanel.qml
        qml/components/Logo.qml
        qml/components/Avatar.qml
        qml/components/AppButton.qml
        qml/components/IconButton.qml
        qml/components/AppTextField.qml
        qml/components/ComboField.qml
        qml/components/DateField.qml
        qml/components/SelectField.qml
        qml/components/StatusBadge.qml
        qml/components/StatCard.qml
        qml/components/ResponseBar.qml
        qml/components/EventCover.qml
        qml/components/EventCard.qml
        qml/components/CtvTable.qml
        qml/components/Sidebar.qml
        qml/components/InvitationCard.qml
        qml/components/BottomNavigation.qml
        qml/components/ModalDialog.qml
        qml/components/ConfirmDialog.qml
        qml/components/PopupMenu.qml
        qml/components/StateView.qml
        qml/components/Toast.qml
        qml/components/NotificationList.qml
        qml/components/InfoRow.qml
        qml/components/DataTable.qml
        qml/components/ListPanel.qml
        qml/components/ChangePasswordDialog.qml
        qml/desktop/ManagerShell.qml
        qml/desktop/PageHeader.qml
        qml/desktop/CtvManagePage.qml
        qml/desktop/OverviewPage.qml
        qml/desktop/SchedulePage.qml
        qml/desktop/EventsPage.qml
        qml/desktop/JobsPage.qml
        qml/desktop/ReportsPage.qml
        qml/desktop/SettingsPage.qml
        qml/desktop/CtvFormDialog.qml
        qml/desktop/CtvDetailDialog.qml
        qml/desktop/PositionFormDialog.qml
        qml/desktop/EventFormDialog.qml
        qml/desktop/InviteDialog.qml
        qml/desktop/EventDetailDialog.qml
        qml/desktop/RecordFormDialog.qml
        qml/desktop/AssetsPage.qml
        qml/desktop/EquipmentEventsPage.qml
        qml/desktop/EquipmentHoldDialog.qml
        qml/desktop/EquipmentMovesPage.qml
        qml/desktop/EquipmentChecksPage.qml
        qml/mobile/CtvShell.qml
        qml/mobile/HomePage.qml
        qml/mobile/MySchedulePage.qml
        qml/mobile/MyJobsPage.qml
        qml/mobile/AccountPage.qml
        qml/mobile/InvitationDetail.qml
    RESOURCES
        assets/fonts/Lexend-Regular.ttf
        assets/fonts/Lexend-Medium.ttf
        assets/fonts/Lexend-SemiBold.ttf
        assets/fonts/Lexend-Bold.ttf
        assets/images/default-cover.png
        assets/images/wave.png
)

# Cấu hình backend (URL + anon key) được nhúng vào app nếu có file cấu hình.
# Mặc định là config/app-config.json; đổi bằng -DSSTUDIO_CONFIG_FILE=<đường dẫn> (ví dụ để build bản thử với backend cục bộ).
# File này KHÔNG chứa service_role key và không được commit (xem config/app-config.example.json).
set(SSTUDIO_CONFIG_FILE "${CMAKE_CURRENT_SOURCE_DIR}/config/app-config.json" CACHE FILEPATH "File cấu hình backend nhúng vào app")
if(EXISTS "${SSTUDIO_CONFIG_FILE}")
    set_source_files_properties("${SSTUDIO_CONFIG_FILE}" PROPERTIES QT_RESOURCE_ALIAS "app-config.json")
    qt_add_resources(sstudio "appconfig"
        PREFIX "/config"
        FILES "${SSTUDIO_CONFIG_FILE}")
    message(STATUS "S Studio: nhúng ${SSTUDIO_CONFIG_FILE} vào ứng dụng")
else()
    message(WARNING "S Studio: chưa có ${SSTUDIO_CONFIG_FILE} - app sẽ báo 'chưa cấu hình backend' khi chạy")
endif()

target_link_libraries(sstudio PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Network Qt6::WebSockets)

set_target_properties(sstudio PROPERTIES
    WIN32_EXECUTABLE TRUE
    OUTPUT_NAME "SStudioCTV"
    QT_ANDROID_PACKAGE_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/android"
    QT_ANDROID_PACKAGE_NAME "vn.sstudio.ctv"
    QT_ANDROID_VERSION_NAME "${PROJECT_VERSION}"
    QT_ANDROID_VERSION_CODE 1
    QT_ANDROID_TARGET_SDK_VERSION 34
)

if(ANDROID)
    # HTTPS/WSS trên Android cần OpenSSL đi kèm APK (Qt không tự mang theo).
    include(FetchContent)
    FetchContent_Declare(android_openssl
        DOWNLOAD_EXTRACT_TIMESTAMP TRUE
        URL https://github.com/KDAB/android_openssl/archive/refs/heads/master.zip)
    FetchContent_MakeAvailable(android_openssl)
    include(${android_openssl_SOURCE_DIR}/android_openssl.cmake)
    add_android_openssl_libraries(sstudio)
endif()

include(GNUInstallDirs)
install(TARGETS sstudio
    BUNDLE DESTINATION .
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
