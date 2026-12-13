#pragma once

#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QWebSocket>

// Kết nối Supabase Realtime (giao thức Phoenix qua WebSocket) và báo khi một bảng thay đổi.
// App chỉ dùng tín hiệu này để tải lại dữ liệu qua REST, nên RLS luôn là nguồn kiểm soát quyền.
class RealtimeClient : public QObject
{
    Q_OBJECT
public:
    explicit RealtimeClient(QObject *parent = nullptr);

    void start(const QString &baseUrl, const QString &anonKey, const QString &accessToken, const QStringList &tables);
    void stop();
    void setAccessToken(const QString &accessToken);
    bool isConnected() const { return m_joined; }

signals:
    void connectedChanged();
    void tableChanged(const QString &table);

private:
    void open();
    void sendJson(const QString &topic, const QString &event, const QJsonObject &payload);
    void onTextMessage(const QString &message);
    void setJoined(bool joined);
    void scheduleReconnect();

    QWebSocket m_socket;
    QTimer m_heartbeat;
    QTimer m_reconnect;
    QString m_wsUrl;
    QString m_accessToken;
    QStringList m_tables;
    int m_ref = 0;
    int m_retryMs = 2000;
    bool m_wanted = false;
    bool m_joined = false;
};
