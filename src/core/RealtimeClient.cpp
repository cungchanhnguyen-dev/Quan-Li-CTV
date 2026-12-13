#include "RealtimeClient.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QUrl>
#include <QUrlQuery>

namespace {
const QLatin1String kTopic("realtime:sstudio-db");
}

RealtimeClient::RealtimeClient(QObject *parent) : QObject(parent)
{
    m_heartbeat.setInterval(25000);
    connect(&m_heartbeat, &QTimer::timeout, this, [this] {
        sendJson(QStringLiteral("phoenix"), QStringLiteral("heartbeat"), {});
    });

    m_reconnect.setSingleShot(true);
    connect(&m_reconnect, &QTimer::timeout, this, &RealtimeClient::open);

    connect(&m_socket, &QWebSocket::connected, this, [this] {
        QJsonArray changes;
        for (const QString &table : std::as_const(m_tables)) {
            changes.append(QJsonObject{{QStringLiteral("event"), QStringLiteral("*")},
                                       {QStringLiteral("schema"), QStringLiteral("public")},
                                       {QStringLiteral("table"), table}});
        }
        const QJsonObject config{{QStringLiteral("broadcast"), QJsonObject{{QStringLiteral("self"), false}}},
                                 {QStringLiteral("presence"), QJsonObject{{QStringLiteral("key"), QString()}}},
                                 {QStringLiteral("postgres_changes"), changes}};
        sendJson(kTopic, QStringLiteral("phx_join"),
                 {{QStringLiteral("config"), config}, {QStringLiteral("access_token"), m_accessToken}});
        m_heartbeat.start();
    });
    connect(&m_socket, &QWebSocket::disconnected, this, [this] {
        m_heartbeat.stop();
        setJoined(false);
        scheduleReconnect();
    });
    // Kết nối thất bại ngay từ đầu không phát `disconnected`, nên cũng phải hẹn kết nối lại ở đây.
    connect(&m_socket, &QWebSocket::errorOccurred, this, [this] { scheduleReconnect(); });
    connect(&m_socket, &QWebSocket::textMessageReceived, this, &RealtimeClient::onTextMessage);
}

void RealtimeClient::start(const QString &baseUrl, const QString &anonKey, const QString &accessToken,
                           const QStringList &tables)
{
    QUrl url(baseUrl + QStringLiteral("/realtime/v1/websocket"));
    url.setScheme(url.scheme() == QLatin1String("https") ? QStringLiteral("wss") : QStringLiteral("ws"));
    QUrlQuery query;
    query.addQueryItem(QStringLiteral("apikey"), anonKey);
    query.addQueryItem(QStringLiteral("vsn"), QStringLiteral("1.0.0"));
    url.setQuery(query);

    m_wsUrl = url.toString();
    m_accessToken = accessToken;
    m_tables = tables;
    m_wanted = true;
    m_retryMs = 2000;
    open();
}

void RealtimeClient::stop()
{
    m_wanted = false;
    m_reconnect.stop();
    m_heartbeat.stop();
    m_socket.abort();
    setJoined(false);
}

void RealtimeClient::setAccessToken(const QString &accessToken)
{
    m_accessToken = accessToken;
    if (m_joined)
        sendJson(kTopic, QStringLiteral("access_token"), {{QStringLiteral("access_token"), accessToken}});
}

void RealtimeClient::open()
{
    if (!m_wanted)
        return;
    m_socket.abort();
    m_socket.open(QUrl(m_wsUrl));
}

void RealtimeClient::scheduleReconnect()
{
    if (!m_wanted || m_reconnect.isActive())
        return;
    m_reconnect.start(m_retryMs);
    m_retryMs = qMin(m_retryMs * 2, 30000);
}

void RealtimeClient::sendJson(const QString &topic, const QString &event, const QJsonObject &payload)
{
    if (m_socket.state() != QAbstractSocket::ConnectedState)
        return;
    const QJsonObject frame{{QStringLiteral("topic"), topic},
                            {QStringLiteral("event"), event},
                            {QStringLiteral("payload"), payload},
                            {QStringLiteral("ref"), QString::number(++m_ref)}};
    m_socket.sendTextMessage(QString::fromUtf8(QJsonDocument(frame).toJson(QJsonDocument::Compact)));
}

void RealtimeClient::onTextMessage(const QString &message)
{
    const QJsonObject frame = QJsonDocument::fromJson(message.toUtf8()).object();
    if (frame.value(QLatin1String("topic")).toString() != kTopic)
        return;

    const QString event = frame.value(QLatin1String("event")).toString();
    const QJsonObject payload = frame.value(QLatin1String("payload")).toObject();

    if (event == QLatin1String("postgres_changes")) {
        const QString table = payload.value(QLatin1String("data")).toObject().value(QLatin1String("table")).toString();
        if (!table.isEmpty())
            emit tableChanged(table);
    } else if (event == QLatin1String("phx_reply")) {
        if (!m_joined && payload.value(QLatin1String("status")).toString() == QLatin1String("ok")) {
            m_retryMs = 2000;
            setJoined(true);
        } else if (payload.value(QLatin1String("status")).toString() == QLatin1String("error")) {
            m_socket.close();
        }
    } else if (event == QLatin1String("phx_error") || event == QLatin1String("phx_close")) {
        m_socket.close();
    }
}

void RealtimeClient::setJoined(bool joined)
{
    if (m_joined == joined)
        return;
    m_joined = joined;
    emit connectedChanged();
}
