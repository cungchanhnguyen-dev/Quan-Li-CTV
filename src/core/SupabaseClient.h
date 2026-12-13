#pragma once

#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QObject>
#include <QTimer>

#include <functional>

// Lớp gọi Supabase Auth (GoTrue) và REST (PostgREST) bằng Qt Network.
// Giữ phiên đăng nhập, tự làm mới access token và lưu refresh token giữa các lần chạy.
class SupabaseClient : public QObject
{
    Q_OBJECT
public:
    using Callback = std::function<void(bool ok, const QJsonDocument &data, const QString &error)>;

    explicit SupabaseClient(QObject *parent = nullptr);

    void configure(const QString &url, const QString &anonKey);
    QString baseUrl() const { return m_url; }
    QString anonKey() const { return m_anonKey; }

    bool hasSession() const { return !m_accessToken.isEmpty(); }
    bool hasStoredSession() const;
    QString userId() const { return m_userId; }
    QString accessToken() const { return m_accessToken; }

    void signIn(const QString &email, const QString &password, Callback cb);
    // Tạo tài khoản Auth mới mà KHÔNG thay đổi phiên hiện tại (dùng khi quản lý thêm CTV).
    void signUp(const QString &email, const QString &password, const QJsonObject &metadata, Callback cb);
    void restoreSession(Callback cb);
    void signOut();

    // pathAndQuery ví dụ: "/rest/v1/events?select=*". Tự thử lại một lần nếu token hết hạn.
    void rest(const QByteArray &method, const QString &pathAndQuery, const QJsonDocument &body,
              const QByteArray &prefer, Callback cb);

    // Tải một file lên Supabase Storage bằng phiên đang đăng nhập; quyền do policy trên storage.objects quyết định.
    void upload(const QString &bucket, const QString &name, const QByteArray &data, const QByteArray &contentType,
                Callback cb);
    QString publicUrl(const QString &bucket, const QString &name) const;

signals:
    void tokenRefreshed();
    void sessionExpired();

private:
    void send(const QByteArray &method, const QString &pathAndQuery, const QByteArray &body,
              const QByteArray &bearer, const QByteArray &prefer,
              std::function<void(int httpStatus, const QJsonDocument &data, const QString &error)> done,
              const QByteArray &contentType = "application/json");
    void refresh(Callback cb);
    void applySession(const QJsonObject &session);
    void clearSession();
    static QString describeError(int httpStatus, const QJsonDocument &data, bool networkFailure);

    QNetworkAccessManager m_net;
    QTimer m_refreshTimer;
    QString m_url;
    QString m_anonKey;
    QString m_accessToken;
    QString m_refreshToken;
    QString m_userId;
};
