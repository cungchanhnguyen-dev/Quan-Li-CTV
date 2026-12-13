#include "SupabaseClient.h"

#include <QNetworkReply>
#include <QNetworkRequest>
#include <QSettings>
#include <QUrl>

namespace {
const QLatin1String kRefreshTokenKey("auth/refreshToken");
const int kTimeoutMs = 20000;
}

SupabaseClient::SupabaseClient(QObject *parent) : QObject(parent)
{
    m_refreshTimer.setSingleShot(true);
    connect(&m_refreshTimer, &QTimer::timeout, this, [this] {
        refresh([](bool, const QJsonDocument &, const QString &) {});
    });
}

void SupabaseClient::configure(const QString &url, const QString &anonKey)
{
    m_url = url;
    m_anonKey = anonKey;
}

bool SupabaseClient::hasStoredSession() const
{
    return !QSettings().value(kRefreshTokenKey).toString().isEmpty();
}

QString SupabaseClient::describeError(int httpStatus, const QJsonDocument &data, bool networkFailure)
{
    if (networkFailure)
        return QStringLiteral("Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.");

    const QJsonObject obj = data.object();
    QString message;
    for (const char *key : {"msg", "message", "error_description", "error"}) {
        message = obj.value(QLatin1String(key)).toString();
        if (!message.isEmpty())
            break;
    }
    const QString code = obj.value(QLatin1String("error_code")).toString() + obj.value(QLatin1String("code")).toString();

    if (code.contains(QLatin1String("invalid_credentials")) || message.contains(QLatin1String("Invalid login credentials")))
        return QStringLiteral("Email hoặc mật khẩu không đúng.");
    if (code.contains(QLatin1String("email_not_confirmed")) || message.contains(QLatin1String("Email not confirmed")))
        return QStringLiteral("Email chưa được xác nhận. Kiểm tra hộp thư hoặc liên hệ quản lý.");
    if (code.contains(QLatin1String("user_already_exists")) || message.contains(QLatin1String("already registered")))
        return QStringLiteral("Email này đã có tài khoản.");
    if (code.contains(QLatin1String("weak_password")))
        return QStringLiteral("Mật khẩu quá yếu (tối thiểu 6 ký tự).");
    if (code.contains(QLatin1String("over_email_send_rate_limit")) || httpStatus == 429)
        return QStringLiteral("Máy chủ đang giới hạn tần suất. Thử lại sau ít phút.");
    if (code == QLatin1String("42501") || httpStatus == 403)
        return QStringLiteral("Bạn không có quyền thực hiện thao tác này.");
    if (code == QLatin1String("23505"))
        return QStringLiteral("Dữ liệu bị trùng với bản ghi đã có.");
    if (code == QLatin1String("23503"))
        return QStringLiteral("Không thực hiện được: bản ghi này đang được dùng ở nơi khác (ví dụ đã có phiếu xuất – nhập).");
    if (!message.isEmpty())
        return message; // thông báo từ trigger nghiệp vụ đã là tiếng Việt
    return QStringLiteral("Máy chủ trả về lỗi %1.").arg(httpStatus);
}

void SupabaseClient::send(const QByteArray &method, const QString &pathAndQuery, const QByteArray &body,
                          const QByteArray &bearer, const QByteArray &prefer,
                          std::function<void(int, const QJsonDocument &, const QString &)> done,
                          const QByteArray &contentType)
{
    QNetworkRequest request{QUrl(m_url + pathAndQuery)};
    request.setTransferTimeout(kTimeoutMs);
    request.setRawHeader("apikey", m_anonKey.toUtf8());
    request.setRawHeader("Authorization", "Bearer " + (bearer.isEmpty() ? m_anonKey.toUtf8() : bearer));
    request.setRawHeader("Content-Type", contentType);
    if (!prefer.isEmpty())
        request.setRawHeader("Prefer", prefer);

    QNetworkReply *reply = m_net.sendCustomRequest(request, method, body);
    connect(reply, &QNetworkReply::finished, this, [reply, done = std::move(done)] {
        reply->deleteLater();
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        const QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
        if (status >= 200 && status < 300) {
            done(status, doc, {});
            return;
        }
        const bool networkFailure = status == 0;
        done(status, doc, describeError(status, doc, networkFailure));
    });
}

void SupabaseClient::applySession(const QJsonObject &session)
{
    m_accessToken = session.value(QLatin1String("access_token")).toString();
    m_refreshToken = session.value(QLatin1String("refresh_token")).toString();
    m_userId = session.value(QLatin1String("user")).toObject().value(QLatin1String("id")).toString();
    QSettings().setValue(kRefreshTokenKey, m_refreshToken);

    const int expiresIn = session.value(QLatin1String("expires_in")).toInt(3600);
    m_refreshTimer.start(qMax(30, expiresIn - 90) * 1000);
}

void SupabaseClient::clearSession()
{
    m_refreshTimer.stop();
    m_accessToken.clear();
    m_refreshToken.clear();
    m_userId.clear();
    QSettings().remove(kRefreshTokenKey);
}

void SupabaseClient::signIn(const QString &email, const QString &password, Callback cb)
{
    const QJsonObject body{{QStringLiteral("email"), email}, {QStringLiteral("password"), password}};
    send("POST", QStringLiteral("/auth/v1/token?grant_type=password"), QJsonDocument(body).toJson(QJsonDocument::Compact),
         {}, {}, [this, cb = std::move(cb)](int, const QJsonDocument &data, const QString &error) {
             if (error.isEmpty())
                 applySession(data.object());
             cb(error.isEmpty(), data, error);
         });
}

void SupabaseClient::signUp(const QString &email, const QString &password, const QJsonObject &metadata, Callback cb)
{
    const QJsonObject body{{QStringLiteral("email"), email},
                           {QStringLiteral("password"), password},
                           {QStringLiteral("data"), metadata}};
    // Cố ý không gọi applySession: phiên trả về (nếu có) thuộc về tài khoản mới, không phải người đang đăng nhập.
    send("POST", QStringLiteral("/auth/v1/signup"), QJsonDocument(body).toJson(QJsonDocument::Compact), {}, {},
         [cb = std::move(cb)](int, const QJsonDocument &data, const QString &error) {
             cb(error.isEmpty(), data, error);
         });
}

void SupabaseClient::refresh(Callback cb)
{
    const QString token = m_refreshToken.isEmpty() ? QSettings().value(kRefreshTokenKey).toString() : m_refreshToken;
    if (token.isEmpty()) {
        cb(false, {}, QStringLiteral("Phiên đăng nhập đã hết hạn."));
        return;
    }
    const QJsonObject body{{QStringLiteral("refresh_token"), token}};
    send("POST", QStringLiteral("/auth/v1/token?grant_type=refresh_token"),
         QJsonDocument(body).toJson(QJsonDocument::Compact), {}, {},
         [this, cb = std::move(cb)](int status, const QJsonDocument &data, const QString &error) {
             if (error.isEmpty()) {
                 applySession(data.object());
                 emit tokenRefreshed();
                 cb(true, data, {});
                 return;
             }
             if (status >= 400 && status < 500) {
                 // Refresh token bị từ chối: buộc đăng nhập lại.
                 const bool hadSession = hasSession();
                 clearSession();
                 if (hadSession)
                     emit sessionExpired();
                 cb(false, data, QStringLiteral("Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại."));
                 return;
             }
             // Lỗi mạng: giữ nguyên token, thử lại sau.
             if (hasSession())
                 m_refreshTimer.start(30000);
             cb(false, data, error);
         });
}

void SupabaseClient::restoreSession(Callback cb)
{
    refresh(std::move(cb));
}

void SupabaseClient::signOut()
{
    if (hasSession()) {
        send("POST", QStringLiteral("/auth/v1/logout?scope=local"), "{}", m_accessToken.toUtf8(), {},
             [](int, const QJsonDocument &, const QString &) {});
    }
    clearSession();
}

void SupabaseClient::upload(const QString &bucket, const QString &name, const QByteArray &data,
                            const QByteArray &contentType, Callback cb)
{
    send("POST", QStringLiteral("/storage/v1/object/%1/%2").arg(bucket, name), data, m_accessToken.toUtf8(), {},
         [cb = std::move(cb)](int status, const QJsonDocument &reply, const QString &error) {
             if (error.isEmpty()) {
                 cb(true, reply, {});
                 return;
             }
             // Storage báo lỗi bằng tiếng Anh và có bản trả HTTP 400 kèm "statusCode" thật trong thân.
             const QJsonObject body = reply.object();
             const QString code = body.value(QLatin1String("statusCode")).toVariant().toString();
             const QString message = body.value(QLatin1String("message")).toString();
             if (status == 0)
                 cb(false, reply, error);
             else if (message.contains(QLatin1String("Bucket not found")))
                 cb(false, reply, QStringLiteral("Máy chủ chưa có kho ảnh. Hãy chạy supabase/migrations/0003_event_covers.sql."));
             else if (status == 403 || code == QLatin1String("403") || status == 401)
                 cb(false, reply, QStringLiteral("Bạn không có quyền tải ảnh lên (chỉ quản lý đang hoạt động)."));
             else if (status == 413 || code == QLatin1String("413"))
                 cb(false, reply, QStringLiteral("Ảnh quá lớn so với giới hạn của máy chủ."));
             else
                 cb(false, reply, QStringLiteral("Không tải được ảnh lên: %1").arg(message.isEmpty() ? error : message));
         },
         contentType);
}

QString SupabaseClient::publicUrl(const QString &bucket, const QString &name) const
{
    return QStringLiteral("%1/storage/v1/object/public/%2/%3").arg(m_url, bucket, name);
}

void SupabaseClient::rest(const QByteArray &method, const QString &pathAndQuery, const QJsonDocument &body,
                          const QByteArray &prefer, Callback cb)
{
    const QByteArray payload = body.isNull() ? QByteArray() : body.toJson(QJsonDocument::Compact);
    send(method, pathAndQuery, payload, m_accessToken.toUtf8(), prefer,
         [this, method, pathAndQuery, payload, prefer, cb = std::move(cb)](int status, const QJsonDocument &data,
                                                                         const QString &error) {
             if (status != 401) {
                 cb(error.isEmpty(), data, error);
                 return;
             }
             // Access token hết hạn: làm mới rồi gửi lại đúng một lần.
             refresh([this, method, pathAndQuery, payload, prefer, cb](bool ok, const QJsonDocument &, const QString &refreshError) {
                 if (!ok) {
                     cb(false, {}, refreshError);
                     return;
                 }
                 send(method, pathAndQuery, payload, m_accessToken.toUtf8(), prefer,
                      [cb](int, const QJsonDocument &retryData, const QString &retryError) {
                          cb(retryError.isEmpty(), retryData, retryError);
                      });
             });
         });
}
