#include "AppConfig.h"

#include <QCoreApplication>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>

bool AppConfig::isValid() const
{
    return supabaseUrl.startsWith(QLatin1String("http")) && !anonKey.isEmpty()
        && !supabaseUrl.contains(QLatin1String("YOUR-PROJECT")) && !anonKey.contains(QLatin1String("YOUR-"));
}

AppConfig AppConfig::load()
{
    // Bản web: index.html đọc respond-config.js cạnh nó rồi chuyển vào qua biến môi trường, nhờ vậy cùng một bản build
    // chạy được ở máy chủ nào cũng được mà không phải build lại. Không có thì dùng cấu hình nhúng lúc build như cũ.
    AppConfig runtime;
    runtime.supabaseUrl = qEnvironmentVariable("SSTUDIO_SUPABASE_URL").trimmed();
    while (runtime.supabaseUrl.endsWith(QLatin1Char('/')))
        runtime.supabaseUrl.chop(1);
    runtime.anonKey = qEnvironmentVariable("SSTUDIO_SUPABASE_ANON_KEY").trimmed();
    runtime.source = QStringLiteral("respond-config.js");
    if (runtime.isValid())
        return runtime;

    QStringList candidates;
    const QString fromEnv = qEnvironmentVariable("SSTUDIO_CONFIG");
    if (!fromEnv.isEmpty())
        candidates << fromEnv;
    candidates << QCoreApplication::applicationDirPath() + QStringLiteral("/app-config.json")
               << QStringLiteral(":/config/app-config.json");

    for (const QString &path : std::as_const(candidates)) {
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly))
            continue;
        const QJsonObject obj = QJsonDocument::fromJson(file.readAll()).object();
        AppConfig cfg;
        cfg.supabaseUrl = obj.value(QLatin1String("supabaseUrl")).toString().trimmed();
        while (cfg.supabaseUrl.endsWith(QLatin1Char('/')))
            cfg.supabaseUrl.chop(1);
        cfg.anonKey = obj.value(QLatin1String("supabaseAnonKey")).toString().trimmed();
        cfg.source = path.startsWith(QLatin1Char(':')) ? QStringLiteral("nhúng trong ứng dụng") : path;
        if (cfg.isValid())
            return cfg;
    }
    return {};
}
