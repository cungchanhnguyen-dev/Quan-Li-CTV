#pragma once

#include <QString>

// Cấu hình kết nối backend. Chỉ chứa URL và anon key (khóa công khai, được bảo vệ bởi RLS).
// Tuyệt đối không đặt service_role key ở đây.
struct AppConfig
{
    QString supabaseUrl;
    QString anonKey;
    QString source; // nơi đọc được cấu hình, để hiển thị trong phần Cài đặt

    bool isValid() const;

    // Thứ tự tìm: biến môi trường SSTUDIO_CONFIG -> app-config.json cạnh file chạy
    // -> cấu hình nhúng lúc build (config/app-config.json).
    static AppConfig load();
};
