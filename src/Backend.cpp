#include "Backend.h"

#include <QBuffer>
#include <QFile>
#include <QImageReader>
#include <QJsonObject>
#include <QPainter>
#include <QRegularExpression>
#include <QSet>
#include <QUrl>
#include <QUuid>

#if defined(Q_OS_WASM)
#include <QtGui/private/qwasmlocalfileaccess_p.h>
#include <memory>
#elif defined(Q_OS_WIN)
#include <QGuiApplication>
#include <QWindow>
#include <qt_windows.h>
#include <commdlg.h>
#endif

namespace {

const QString kCoverBucket = QStringLiteral("event-covers");
const QString kDocumentBucket = QStringLiteral("ctv-documents"); // bucket riêng tư chứa ảnh CCCD của CTV
const int kDocumentLinkSeconds = 600;                            // thời hạn của đường link tạm tới ảnh giấy tờ
const qint64 kCoverMaxFileBytes = 25 * 1024 * 1024; // file gốc người dùng chọn
const int kCoverMaxSide = 1280;                     // cạnh dài nhất của ảnh sau khi thu nhỏ
const QString kAvatarBucket = QStringLiteral("ctv-avatars");
const int kAvatarSide = 320;                        // ảnh đại diện được cắt vuông rồi thu về cạnh này

const QString kDateFormat = QStringLiteral("dd.MM.yyyy");
const QString kTimeFormat = QStringLiteral("HH:mm");

const QStringList kEventKeys{"id", "name", "category", "venue", "coverUrl", "status", "cancelled", "isPast",
                             "startsAt", "dateText", "timeText", "deadlineText", "deadlinePassed", "positions",
                             "positionsText", "needed", "invited", "accepted", "declined", "pending"};
const QStringList kCtvKeys{"id", "fullName", "email", "hasLogin", "phone", "specialty", "avatarUrl", "isActive", "invitationId",
                           "position", "roleText", "inviteStatus", "statusKey", "eventDateText", "declineReason",
                           "totalInvited", "totalAccepted", "totalDeclined", "totalPending", "searchKey"};
const QStringList kJobKeys{"id", "eventId", "eventName", "dateText", "venue", "position", "quantity", "accepted",
                           "pending", "declined", "missing"};
const QStringList kInvitationKeys{"id", "eventId", "eventName", "category", "dateText", "startDate", "timeText", "venue",
                                  "coverUrl", "position", "status", "statusKey", "declineReason", "deadlineText",
                                  "canRespond", "conflictText", "isPast"};
const QStringList kNotificationKeys{"id", "type", "title", "body", "isRead", "timeText", "eventId", "invitationId"};
const QStringList kAccountKeys{"id", "fullName", "email", "role", "isActive", "isSelf"};
// Hồ sơ chi tiết của CTV: { cột trong ctv_details, tên trường phía giao diện }
const char *const kCtvDetailFields[][2] = {
    {"partner_type", "partnerType"}, {"english_name", "englishName"}, {"id_number", "idNumber"},
    {"id_issue_info", "idIssueInfo"}, {"tax_code", "taxCode"}, {"address", "address"},
    {"mailing_address", "mailingAddress"}, {"bank_account_name", "bankAccountName"},
    {"bank_account_number", "bankAccountNumber"}, {"bank_name", "bankName"}, {"bank_branch", "bankBranch"},
    {"vendor_link", "vendorLink"},
};

// Thiết bị Studio: { bảng, thứ tự tải }
const char *const kEquipmentTables[][2] = {
    {"assets", "code.asc"},
    {"equipment_events", "depart_date.desc,created_at.desc"},
    {"equipment_reservations", "created_at.asc"},
    {"equipment_moves", "happened_at.desc,created_at.desc"},
    {"equipment_checks", "checked_on.desc,created_at.desc"},
};

const QStringList kDefaultSpecialties{QStringLiteral("Kỹ thuật âm thanh"), QStringLiteral("Quay phim"),
                                      QStringLiteral("Hỗ trợ sân khấu"),   QStringLiteral("Ánh sáng"),
                                      QStringLiteral("MC / Bình luận"),    QStringLiteral("Trọng tài"),
                                      QStringLiteral("Hậu cần")};

QDateTime parseTime(const QJsonValue &value)
{
    return QDateTime::fromString(value.toString(), Qt::ISODateWithMs).toLocalTime();
}

QString isoUtc(const QDateTime &local)
{
    return local.toUTC().toString(Qt::ISODate);
}

// Vai trò của CTV lưu trong profiles.specialty dạng "A, B": tách thành danh sách, bỏ trùng (không phân biệt hoa thường).
QStringList splitRoles(const QString &text)
{
    QStringList roles;
    const QStringList parts = text.split(QLatin1Char(','), Qt::SkipEmptyParts);
    for (const QString &part : parts) {
        const QString role = part.simplified();
        if (!role.isEmpty() && !roles.contains(role, Qt::CaseInsensitive))
            roles << role;
    }
    return roles;
}

// Đường dẫn REST tới mọi lời mời của một vị trí trong một giải (tên vị trí có thể chứa dấu cách, "/", "&"...).
QString invitationsOfPosition(const QString &eventId, const QString &position)
{
    return QStringLiteral("/rest/v1/invitations?event_id=eq.") + eventId + QStringLiteral("&position=eq.")
           + QString::fromLatin1(QUrl::toPercentEncoding(position));
}

// Ngày của một giải: "24.12.2026", hoặc với giải kéo dài nhiều ngày "24 – 26.12.2026",
// "28.11 – 02.12.2026", "30.12.2026 – 02.01.2027".
QString dateRangeText(const QDateTime &start, const QDateTime &end)
{
    const QDate from = start.date(), to = end.date();
    if (from == to)
        return from.toString(kDateFormat);
    const QString format = from.year() != to.year() ? kDateFormat
                           : from.month() != to.month() ? QStringLiteral("dd.MM") : QStringLiteral("dd");
    return from.toString(format) + QStringLiteral(" – ") + to.toString(kDateFormat);
}

bool isValidEmail(const QString &email)
{
    static const QRegularExpression pattern(QStringLiteral("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$"));
    return pattern.match(email).hasMatch();
}

} // namespace

Backend::Backend(QObject *parent)
    : QObject(parent),
      m_config(AppConfig::load()),
      m_eventModel(kEventKeys),
      m_ctvModel(kCtvKeys),
      m_jobModel(kJobKeys),
      m_accountModel(kAccountKeys),
      m_pendingModel(kInvitationKeys),
      m_scheduleModel(kInvitationKeys),
      m_myInvitationModel(kInvitationKeys),
      m_notificationModel(kNotificationKeys)
{
    m_ctvFilter.setSourceModel(&m_ctvModel);
    m_specialties = kDefaultSpecialties; // form đăng ký cần danh sách này trước khi có dữ liệu
    m_client.configure(m_config.supabaseUrl, m_config.anonKey);

    connect(&m_client, &SupabaseClient::tokenRefreshed, this, [this] {
        m_realtime.setAccessToken(m_client.accessToken());
    });
    connect(&m_client, &SupabaseClient::sessionExpired, this, [this] {
        leaveSession(QStringLiteral("Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại."));
    });

    connect(&m_realtime, &RealtimeClient::connectedChanged, this, [this] {
        emit realtimeConnectedChanged();
        if (m_realtime.isConnected() && m_loaded)
            fetch(false); // bù các thay đổi xảy ra trong lúc mất kết nối
    });
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(250);
    connect(&m_realtime, &RealtimeClient::tableChanged, &m_debounce, qOverload<>(&QTimer::start));
    connect(&m_debounce, &QTimer::timeout, this, [this] { fetch(false); });

    // Dự phòng khi realtime không kết nối được: tự tải lại định kỳ.
    m_pollTimer.setInterval(20000);
    connect(&m_pollTimer, &QTimer::timeout, this, [this] {
        ++m_pollTick;
        if (!m_realtime.isConnected() || m_pollTick % 6 == 0)
            fetch(false);
    });

    if (configured() && m_client.hasStoredSession()) {
        m_sessionState = QStringLiteral("restoring");
        m_client.restoreSession([this](bool ok, const QJsonDocument &, const QString &) {
            if (ok)
                enterWithProfile();
            else
                setSessionState(QStringLiteral("signedOut"));
        });
    }
}

QString Backend::backendHost() const
{
    return QUrl(m_config.supabaseUrl).host();
}

// ---------------------------------------------------------------------
// Xác thực và phân quyền
// ---------------------------------------------------------------------
void Backend::setSessionState(const QString &state)
{
    if (m_sessionState == state)
        return;
    m_sessionState = state;
    emit sessionStateChanged();
}

void Backend::setAuthError(const QString &error)
{
    if (m_authError == error)
        return;
    m_authError = error;
    emit authErrorChanged();
}

void Backend::setBusy(bool busy)
{
    if (m_busy == busy)
        return;
    m_busy = busy;
    emit busyChanged();
}

void Backend::login(const QString &email, const QString &password)
{
    if (m_signingIn)
        return;
    if (email.trimmed().isEmpty() || password.isEmpty()) {
        setAuthError(QStringLiteral("Nhập email và mật khẩu."));
        return;
    }
    setAuthError({});
    m_signingIn = true;
    emit signingInChanged();
    m_client.signIn(email.trimmed(), password, [this](bool ok, const QJsonDocument &, const QString &error) {
        if (ok) {
            enterWithProfile();
            return;
        }
        m_signingIn = false;
        emit signingInChanged();
        setAuthError(error);
    });
}

void Backend::enterWithProfile()
{
    const QString path = QStringLiteral("/rest/v1/profiles?select=*&id=eq.") + m_client.userId();
    m_client.rest("GET", path, {}, {}, [this](bool ok, const QJsonDocument &data, const QString &error) {
        m_signingIn = false;
        emit signingInChanged();

        if (!ok) {
            // Lỗi mạng khi khôi phục phiên: quay về màn đăng nhập nhưng giữ refresh token cho lần sau.
            setAuthError(error);
            setSessionState(QStringLiteral("signedOut"));
            return;
        }
        const QJsonObject row = data.array().first().toObject();
        if (row.isEmpty() || !row.value(QLatin1String("is_active")).toBool()) {
            leaveSession(QStringLiteral("Tài khoản chưa được kích hoạt hoặc đã ngưng hoạt động. Liên hệ quản lý."));
            return;
        }
        m_profile = row.toVariantMap();
        emit profileChanged();
        setAuthError({});
        setSessionState(QStringLiteral("signedIn"));

        QStringList watched{QStringLiteral("profiles"), QStringLiteral("events"), QStringLiteral("invitations"),
                            QStringLiteral("notifications")};
        if (isManager()) {
            for (const auto &entry : kEquipmentTables)
                watched << QLatin1String(entry[0]);
        }
        m_realtime.start(m_client.baseUrl(), m_client.anonKey(), m_client.accessToken(), watched);
        m_pollTimer.start();
        fetch(true);
    });
}

void Backend::leaveSession(const QString &message)
{
    m_realtime.stop();
    m_pollTimer.stop();
    m_debounce.stop();
    m_client.signOut();

    m_profile.clear();
    m_rawProfiles = m_rawEvents = m_rawInvitations = m_rawNotifications = m_rawInvitationEmails = {};
    m_equipment.clear();
    m_equipmentDirty = false;
    emit equipmentChanged();
    m_selectedEventId.clear();
    m_loaded = false;
    m_fetching = false;
    m_fetchQueued = false;
    m_loadError.clear();
    m_ctvFilter.setSearchText({});
    m_ctvFilter.setSpecialty({});
    m_ctvFilter.setStatus({});
    rebuild();
    setBusy(false);

    emit profileChanged();
    emit loadStateChanged();
    setAuthError(message);
    setSessionState(QStringLiteral("signedOut"));
}

void Backend::logout()
{
    leaveSession({});
}

void Backend::registerAccount(const QVariantMap &form)
{
    const QString action = QStringLiteral("register");
    const QString fullName = form.value(QStringLiteral("fullName")).toString().trimmed();
    const QString email = form.value(QStringLiteral("email")).toString().trimmed();
    const QString password = form.value(QStringLiteral("password")).toString();

    if (fullName.isEmpty())
        return fail(action, QStringLiteral("Nhập họ và tên."));
    if (!isValidEmail(email))
        return fail(action, QStringLiteral("Email không hợp lệ."));
    if (password.size() < 6)
        return fail(action, QStringLiteral("Mật khẩu cần ít nhất 6 ký tự."));
    if (password != form.value(QStringLiteral("passwordConfirm")).toString())
        return fail(action, QStringLiteral("Hai lần nhập mật khẩu không khớp."));
    if (m_busy)
        return fail(action, QStringLiteral("Đang xử lý thao tác trước đó, vui lòng đợi."));

    // Vai trò không nằm trong metadata: trigger handle_new_user luôn tạo CTV chưa kích hoạt.
    const QJsonObject metadata{{QStringLiteral("full_name"), fullName},
                               {QStringLiteral("phone"), form.value(QStringLiteral("phone")).toString().trimmed()},
                               {QStringLiteral("specialty"), form.value(QStringLiteral("specialty")).toString().trimmed()},
                               {QStringLiteral("self_registered"), true}};
    setBusy(true);
    m_client.signUp(email, password, metadata, [this, action](bool ok, const QJsonDocument &, const QString &error) {
        setBusy(false);
        if (!ok)
            return fail(action, error);
        emit actionFinished(action, true,
                            QStringLiteral("Đăng ký thành công. Tài khoản dùng được sau khi quản lý kích hoạt."));
    });
}

void Backend::changePassword(const QString &current, const QString &next, const QString &confirm)
{
    const QString action = QStringLiteral("changePassword");
    if (m_sessionState != QLatin1String("signedIn"))
        return;
    if (current.isEmpty())
        return fail(action, QStringLiteral("Nhập mật khẩu hiện tại."));
    if (next.size() < 6)
        return fail(action, QStringLiteral("Mật khẩu mới cần ít nhất 6 ký tự."));
    if (next != confirm)
        return fail(action, QStringLiteral("Hai lần nhập mật khẩu mới không khớp."));
    if (next == current)
        return fail(action, QStringLiteral("Mật khẩu mới phải khác mật khẩu hiện tại."));
    if (m_busy)
        return fail(action, QStringLiteral("Đang xử lý thao tác trước đó, vui lòng đợi."));

    // Xác nhận mật khẩu hiện tại bằng cách đăng nhập lại (đồng thời làm mới phiên), rồi mới đổi.
    setBusy(true);
    m_client.signIn(m_profile.value(QStringLiteral("email")).toString(), current,
                    [this, action, next](bool ok, const QJsonDocument &data, const QString &error) {
        if (!ok) {
            setBusy(false);
            const QJsonObject reply = data.object();
            const bool wrongPassword = reply.value(QLatin1String("error_code")).toString() == QLatin1String("invalid_credentials")
                || (reply.value(QLatin1String("msg")).toString() + reply.value(QLatin1String("error_description")).toString())
                       .contains(QLatin1String("Invalid login credentials"));
            return fail(action, wrongPassword ? QStringLiteral("Mật khẩu hiện tại không đúng.") : error);
        }
        m_realtime.setAccessToken(m_client.accessToken());
        m_client.rest("PUT", QStringLiteral("/auth/v1/user"),
                      QJsonDocument(QJsonObject{{QStringLiteral("password"), next}}), {},
                      [this, action](bool changed, const QJsonDocument &, const QString &changeError) {
                          setBusy(false);
                          if (!changed)
                              return fail(action, changeError);
                          emit actionFinished(action, true, QStringLiteral("Đã đổi mật khẩu."));
                      });
    });
}

// ---------------------------------------------------------------------
// Tải dữ liệu
// ---------------------------------------------------------------------
void Backend::refreshAll()
{
    fetch(true);
}

void Backend::fetch(bool resetError)
{
    if (m_sessionState != QLatin1String("signedIn"))
        return;
    if (m_fetching) {
        m_fetchQueued = true;
        return;
    }
    m_fetching = true;
    m_fetchPending = 5 + (isManager() ? int(std::size(kEquipmentTables)) : 0);
    m_fetchError.clear();
    if (resetError)
        m_loadError.clear();
    emit loadStateChanged();

    const QString session = m_client.userId();
    auto load = [this, session](const QString &path, QJsonArray *target) {
        m_client.rest("GET", path, {}, {}, [this, session, target](bool ok, const QJsonDocument &data, const QString &error) {
            if (session != m_client.userId())
                return; // đã đăng xuất hoặc đổi tài khoản trong lúc chờ
            if (ok)
                *target = data.array();
            finishFetchPart(ok ? QString() : error);
        });
    };
    // RLS quyết định phạm vi: quản lý nhận toàn bộ, CTV chỉ nhận dữ liệu của mình.
    load(QStringLiteral("/rest/v1/profiles?select=*&order=full_name.asc"), &m_rawProfiles);
    load(QStringLiteral("/rest/v1/events?select=*&order=starts_at.asc"), &m_rawEvents);
    load(QStringLiteral("/rest/v1/invitations?select=*&order=sent_at.desc"), &m_rawInvitations);
    load(QStringLiteral("/rest/v1/notifications?select=*&order=created_at.desc&limit=60"), &m_rawNotifications);
    // Trạng thái thư mời (chỉ quản lý đọc được). Không đọc được, ví dụ máy chủ chưa chạy migration 0009,
    // thì coi như chưa gửi thư nào chứ không chặn cả ứng dụng.
    m_client.rest("GET", QStringLiteral("/rest/v1/invitation_emails?select=invitation_id,status"), {}, {},
                  [this, session](bool ok, const QJsonDocument &data, const QString &) {
                      if (session != m_client.userId())
                          return;
                      m_rawInvitationEmails = ok ? data.array() : QJsonArray();
                      finishFetchPart({});
                  });
    // Thiết bị Studio (chỉ quản lý đọc được). Không đọc được, ví dụ máy chủ chưa chạy migration 0011, thì giữ dữ liệu
    // đang có chứ không chặn cả ứng dụng.
    if (isManager()) {
        for (const auto &entry : kEquipmentTables) {
            const QString table = QLatin1String(entry[0]);
            m_client.rest("GET", QStringLiteral("/rest/v1/") + table + QStringLiteral("?select=*&order=") + QLatin1String(entry[1]),
                          {}, {}, [this, session, table](bool ok, const QJsonDocument &data, const QString &) {
                              if (session != m_client.userId())
                                  return;
                              if (ok) {
                                  const QVariantList rows = data.array().toVariantList();
                                  if (rows != m_equipment.value(table)) {
                                      m_equipment[table] = rows;
                                      m_equipmentDirty = true;
                                  }
                              }
                              finishFetchPart({});
                          });
        }
    }
}

void Backend::finishFetchPart(const QString &error)
{
    if (!error.isEmpty() && m_fetchError.isEmpty())
        m_fetchError = error;
    if (--m_fetchPending > 0)
        return;

    m_fetching = false;
    m_loadError = m_fetchError;
    if (m_equipmentDirty) {
        m_equipmentDirty = false;
        emit equipmentChanged();
    }
    if (m_fetchError.isEmpty()) {
        m_loaded = true;

        // Hồ sơ của chính mình có thể vừa bị quản lý sửa hoặc ngưng hoạt động.
        for (const QJsonValue &value : std::as_const(m_rawProfiles)) {
            const QJsonObject row = value.toObject();
            if (row.value(QLatin1String("id")).toString() != m_client.userId())
                continue;
            if (!row.value(QLatin1String("is_active")).toBool()) {
                leaveSession(QStringLiteral("Tài khoản đã bị ngưng hoạt động. Liên hệ quản lý."));
                return;
            }
            if (row.toVariantMap() != m_profile) {
                m_profile = row.toVariantMap();
                emit profileChanged();
            }
        }
        rebuild();
    }
    emit loadStateChanged();

    if (m_fetchQueued) {
        m_fetchQueued = false;
        fetch(false);
    }
}

// ---------------------------------------------------------------------
// Dựng model từ dữ liệu thô
// ---------------------------------------------------------------------
const Backend::EventRec *Backend::findEvent(const QString &id) const
{
    for (const EventRec &event : m_events) {
        if (event.id == id)
            return &event;
    }
    return nullptr;
}

bool Backend::isUpcoming(const EventRec &event) const
{
    return event.status == QLatin1String("scheduled") && event.end >= QDateTime::currentDateTime();
}

Backend::Counts Backend::countsFor(const QString &eventId) const
{
    Counts counts;
    for (const InviteRec &invite : m_invites) {
        if (invite.eventId != eventId)
            continue;
        ++counts.invited;
        if (invite.status == QLatin1String("accepted"))
            ++counts.accepted;
        else if (invite.status == QLatin1String("declined"))
            ++counts.declined;
        else
            ++counts.pending;
    }
    return counts;
}

QVariantMap Backend::eventToMap(const EventRec &event) const
{
    const Counts counts = countsFor(event.id);
    QStringList positionParts;
    for (const QVariant &value : event.positions) {
        const QVariantMap position = value.toMap();
        positionParts << QStringLiteral("%1 ×%2").arg(position.value(QStringLiteral("name")).toString())
                                                .arg(position.value(QStringLiteral("quantity")).toInt());
    }
    const QDateTime now = QDateTime::currentDateTime();
    return {
        {QStringLiteral("id"), event.id},
        {QStringLiteral("name"), event.name},
        {QStringLiteral("category"), event.category},
        {QStringLiteral("venue"), event.venue},
        {QStringLiteral("coverUrl"), event.coverUrl},
        {QStringLiteral("status"), event.status},
        {QStringLiteral("cancelled"), event.status == QLatin1String("cancelled")},
        {QStringLiteral("isPast"), event.end < now},
        {QStringLiteral("startsAt"), event.start},
        {QStringLiteral("dateText"), dateRangeText(event.start, event.end)},
        {QStringLiteral("timeText"), event.start.toString(kTimeFormat) + QStringLiteral(" – ") + event.end.toString(kTimeFormat)},
        {QStringLiteral("startDate"), event.start.toString(kDateFormat)},
        {QStringLiteral("endDate"), event.end.toString(kDateFormat)},
        {QStringLiteral("startTime"), event.start.toString(kTimeFormat)},
        {QStringLiteral("endTime"), event.end.toString(kTimeFormat)},
        {QStringLiteral("deadlineDate"), event.deadline.toString(kDateFormat)},
        {QStringLiteral("deadlineTime"), event.deadline.toString(kTimeFormat)},
        {QStringLiteral("deadlineText"), event.deadline.toString(QStringLiteral("HH:mm dd.MM.yyyy"))},
        {QStringLiteral("deadlinePassed"), event.deadline < now},
        {QStringLiteral("positions"), event.positions},
        {QStringLiteral("positionsText"), positionParts.join(QStringLiteral(", "))},
        {QStringLiteral("needed"), event.needed},
        {QStringLiteral("invited"), counts.invited},
        {QStringLiteral("accepted"), counts.accepted},
        {QStringLiteral("declined"), counts.declined},
        {QStringLiteral("pending"), counts.pending},
    };
}

QString Backend::conflictText(const QString &ctvId, const EventRec &event, bool acceptedOnly) const
{
    QStringList clashes;
    for (const InviteRec &invite : m_invites) {
        if (invite.ctvId != ctvId || invite.eventId == event.id)
            continue;
        const bool accepted = invite.status == QLatin1String("accepted");
        if (!accepted && (acceptedOnly || invite.status != QLatin1String("pending")))
            continue;
        const EventRec *other = findEvent(invite.eventId);
        if (!other || other->status != QLatin1String("scheduled"))
            continue;
        if (other->start < event.end && event.start < other->end) {
            clashes << QStringLiteral("%1 (%2 %3–%4, %5)")
                           .arg(other->name, dateRangeText(other->start, other->end), other->start.toString(kTimeFormat),
                                other->end.toString(kTimeFormat),
                                accepted ? QStringLiteral("đã đồng ý") : QStringLiteral("đang chờ phản hồi"));
        }
    }
    return clashes.isEmpty() ? QString() : QStringLiteral("Trùng lịch: ") + clashes.join(QStringLiteral("; "));
}

QString Backend::relativeTime(const QDateTime &when)
{
    const qint64 seconds = when.secsTo(QDateTime::currentDateTime());
    if (seconds < 60)
        return QStringLiteral("Vừa xong");
    if (seconds < 3600)
        return QStringLiteral("%1 phút trước").arg(seconds / 60);
    if (seconds < 86400)
        return QStringLiteral("%1 giờ trước").arg(seconds / 3600);
    return when.toString(QStringLiteral("dd.MM.yyyy HH:mm"));
}

void Backend::rebuild()
{
    const QString myId = m_client.userId();
    const QDateTime now = QDateTime::currentDateTime();

    // --- Giải đấu ---
    m_events.clear();
    for (const QJsonValue &value : std::as_const(m_rawEvents)) {
        const QJsonObject row = value.toObject();
        EventRec event;
        event.id = row.value(QLatin1String("id")).toString();
        event.name = row.value(QLatin1String("name")).toString();
        event.category = row.value(QLatin1String("category")).toString();
        event.venue = row.value(QLatin1String("venue")).toString();
        event.coverUrl = row.value(QLatin1String("cover_url")).toString();
        event.status = row.value(QLatin1String("status")).toString();
        event.start = parseTime(row.value(QLatin1String("starts_at")));
        event.end = parseTime(row.value(QLatin1String("ends_at")));
        event.deadline = parseTime(row.value(QLatin1String("response_deadline")));
        const QJsonArray positions = row.value(QLatin1String("positions")).toArray();
        for (const QJsonValue &positionValue : positions) {
            const QJsonObject position = positionValue.toObject();
            const int quantity = position.value(QLatin1String("quantity")).toInt();
            event.positions.append(QVariantMap{{QStringLiteral("name"), position.value(QLatin1String("name")).toString()},
                                               {QStringLiteral("quantity"), quantity}});
            event.needed += quantity;
        }
        m_events.append(event);
    }

    // --- Lời mời ---
    QHash<QString, QString> emailStatusByInvitation;
    for (const QJsonValue &value : std::as_const(m_rawInvitationEmails)) {
        const QJsonObject row = value.toObject();
        emailStatusByInvitation.insert(row.value(QLatin1String("invitation_id")).toString(),
                                       row.value(QLatin1String("status")).toString());
    }
    m_invites.clear();
    for (const QJsonValue &value : std::as_const(m_rawInvitations)) {
        const QJsonObject row = value.toObject();
        InviteRec invite;
        invite.id = row.value(QLatin1String("id")).toString();
        invite.emailStatus = emailStatusByInvitation.value(invite.id);
        invite.eventId = row.value(QLatin1String("event_id")).toString();
        invite.ctvId = row.value(QLatin1String("ctv_id")).toString();
        invite.position = row.value(QLatin1String("position")).toString();
        invite.status = row.value(QLatin1String("status")).toString();
        invite.reason = row.value(QLatin1String("decline_reason")).toString();
        invite.sentAt = parseTime(row.value(QLatin1String("sent_at")));
        invite.respondedAt = parseTime(row.value(QLatin1String("responded_at")));
        m_invites.append(invite);
    }

    // --- Giải đang chọn trên trang Quản lý CTV ---
    const EventRec *selected = findEvent(m_selectedEventId);
    if (!selected) {
        for (const EventRec &event : std::as_const(m_events)) {
            if (isUpcoming(event)) {
                selected = &event;
                break;
            }
        }
        if (!selected && !m_events.isEmpty())
            selected = &m_events.last();
        m_selectedEventId = selected ? selected->id : QString();
    }

    // --- Model giải đấu: sắp diễn ra trước (gần nhất đầu tiên), sau đó là đã qua / đã hủy ---
    QList<QVariantMap> upcomingRows, otherRows;
    m_statEvents = m_statAccepted = m_statPending = 0;
    for (const EventRec &event : std::as_const(m_events)) {
        const QVariantMap map = eventToMap(event);
        if (isUpcoming(event)) {
            upcomingRows.append(map);
            ++m_statEvents;
            m_statAccepted += map.value(QStringLiteral("accepted")).toInt();
            m_statPending += map.value(QStringLiteral("pending")).toInt();
        } else {
            otherRows.prepend(map);
        }
    }
    m_eventModel.setRows(upcomingRows + otherRows);

    // --- Nhu cầu nhân sự theo vị trí (trang Công việc) ---
    QList<QVariantMap> jobRows;
    for (const EventRec &event : std::as_const(m_events)) {
        if (!isUpcoming(event))
            continue;
        for (const QVariant &value : event.positions) {
            const QVariantMap position = value.toMap();
            const QString name = position.value(QStringLiteral("name")).toString();
            int accepted = 0, pending = 0, declined = 0;
            for (const InviteRec &invite : std::as_const(m_invites)) {
                if (invite.eventId != event.id || invite.position != name)
                    continue;
                if (invite.status == QLatin1String("accepted"))
                    ++accepted;
                else if (invite.status == QLatin1String("declined"))
                    ++declined;
                else
                    ++pending;
            }
            const int quantity = position.value(QStringLiteral("quantity")).toInt();
            jobRows.append(QVariantMap{{QStringLiteral("id"), event.id + QLatin1Char('/') + name},
                            {QStringLiteral("eventId"), event.id},
                            {QStringLiteral("eventName"), event.name},
                            {QStringLiteral("dateText"), dateRangeText(event.start, event.end)},
                            {QStringLiteral("venue"), event.venue},
                            {QStringLiteral("position"), name},
                            {QStringLiteral("quantity"), quantity},
                            {QStringLiteral("accepted"), accepted},
                            {QStringLiteral("pending"), pending},
                            {QStringLiteral("declined"), declined},
                            {QStringLiteral("missing"), qMax(0, quantity - accepted)}});
        }
    }
    m_jobModel.setRows(jobRows);

    // --- Mọi tài khoản đăng nhập, cho phần phân quyền: chờ kích hoạt lên đầu, rồi quản lý, rồi CTV ---
    QList<QVariantMap> accountRows;
    m_pendingAccounts = 0;
    for (const QJsonValue &value : std::as_const(m_rawProfiles)) {
        const QJsonObject row = value.toObject();
        // CTV chưa có (hoặc đã bị xóa) tài khoản đăng nhập mang email giữ chỗ "...invalid": không phải tài khoản.
        if (row.value(QLatin1String("email")).toString().endsWith(QLatin1String(".invalid")))
            continue;
        const bool active = row.value(QLatin1String("is_active")).toBool();
        if (!active)
            ++m_pendingAccounts;
        accountRows.append({{QStringLiteral("id"), row.value(QLatin1String("id")).toString()},
                            {QStringLiteral("fullName"), row.value(QLatin1String("full_name")).toString()},
                            {QStringLiteral("email"), row.value(QLatin1String("email")).toString()},
                            {QStringLiteral("role"), row.value(QLatin1String("role")).toString()},
                            {QStringLiteral("isActive"), active},
                            {QStringLiteral("isSelf"), row.value(QLatin1String("id")).toString() == m_client.userId()}});
    }
    auto accountRank = [](const QVariantMap &row) {
        if (!row.value(QStringLiteral("isActive")).toBool())
            return 0;
        return row.value(QStringLiteral("role")).toString() == QLatin1String("manager") ? 1 : 2;
    };
    std::stable_sort(accountRows.begin(), accountRows.end(),
                     [&accountRank](const QVariantMap &a, const QVariantMap &b) { return accountRank(a) < accountRank(b); });
    m_accountModel.setRows(accountRows);

    // --- CTV (chỉ quản lý nhận được danh sách này nhờ RLS) ---
    QList<QVariantMap> ctvRows;
    QSet<QString> specialtySet;
    m_ctvById.clear();
    m_statCtv = 0;
    for (const QJsonValue &value : std::as_const(m_rawProfiles)) {
        const QJsonObject row = value.toObject();
        if (row.value(QLatin1String("role")).toString() != QLatin1String("ctv"))
            continue;
        const QString id = row.value(QLatin1String("id")).toString();
        const QString fullName = row.value(QLatin1String("full_name")).toString();
        const QString specialty = row.value(QLatin1String("specialty")).toString();
        const bool active = row.value(QLatin1String("is_active")).toBool();
        if (active)
            ++m_statCtv;
        for (const QString &role : splitRoles(specialty))
            specialtySet.insert(role);

        // CTV chưa có tài khoản đăng nhập mang email giữ chỗ "...invalid"; email liên hệ (nếu có) nằm ở contact_email.
        const QString loginEmail = row.value(QLatin1String("email")).toString();
        const bool hasLogin = !loginEmail.endsWith(QLatin1String(".invalid"));

        QVariantMap map{{QStringLiteral("id"), id},
                        {QStringLiteral("fullName"), fullName},
                        {QStringLiteral("email"), hasLogin ? loginEmail : row.value(QLatin1String("contact_email")).toString()},
                        {QStringLiteral("hasLogin"), hasLogin},
                        {QStringLiteral("phone"), row.value(QLatin1String("phone")).toString()},
                        {QStringLiteral("specialty"), specialty},
                        {QStringLiteral("avatarUrl"), row.value(QLatin1String("avatar_url")).toString()},
                        {QStringLiteral("isActive"), active},
                        {QStringLiteral("createdAt"), parseTime(row.value(QLatin1String("created_at")))},
                        {QStringLiteral("invitationId"), QString()},
                        {QStringLiteral("position"), QString()},
                        {QStringLiteral("inviteStatus"), QStringLiteral("none")},
                        {QStringLiteral("eventDateText"), QString()},
                        {QStringLiteral("declineReason"), QString()}};

        int totalAccepted = 0, totalDeclined = 0, totalPending = 0;
        for (const InviteRec &invite : std::as_const(m_invites)) {
            if (invite.ctvId != id)
                continue;
            if (invite.status == QLatin1String("accepted"))
                ++totalAccepted;
            else if (invite.status == QLatin1String("declined"))
                ++totalDeclined;
            else
                ++totalPending;
            if (selected && invite.eventId == selected->id) {
                map[QStringLiteral("invitationId")] = invite.id;
                map[QStringLiteral("position")] = invite.position;
                map[QStringLiteral("inviteStatus")] = invite.status;
                map[QStringLiteral("eventDateText")] = dateRangeText(selected->start, selected->end);
                map[QStringLiteral("declineReason")] = invite.reason;
            }
        }
        const QString position = map.value(QStringLiteral("position")).toString();
        map[QStringLiteral("roleText")] = position.isEmpty() ? specialty : position;
        map[QStringLiteral("statusKey")] = active ? map.value(QStringLiteral("inviteStatus")) : QStringLiteral("inactive");
        map[QStringLiteral("totalInvited")] = totalAccepted + totalDeclined + totalPending;
        map[QStringLiteral("totalAccepted")] = totalAccepted;
        map[QStringLiteral("totalDeclined")] = totalDeclined;
        map[QStringLiteral("totalPending")] = totalPending;
        map[QStringLiteral("searchKey")] = CtvFilterModel::fold(
            fullName + QLatin1Char(' ') + map.value(QStringLiteral("email")).toString() + QLatin1Char(' ')
            + map.value(QStringLiteral("phone")).toString() + QLatin1Char(' ') + specialty + QLatin1Char(' ') + position);
        m_ctvById.insert(id, map);
        ctvRows.append(map);
    }
    // Thứ tự cố định theo lúc thêm CTV (dòng không nhảy khi trạng thái đổi); CTV ngưng hoạt động xuống cuối.
    std::stable_sort(ctvRows.begin(), ctvRows.end(), [](const QVariantMap &a, const QVariantMap &b) {
        const bool activeA = a.value(QStringLiteral("isActive")).toBool();
        const bool activeB = b.value(QStringLiteral("isActive")).toBool();
        if (activeA != activeB)
            return activeA;
        const QDateTime createdA = a.value(QStringLiteral("createdAt")).toDateTime();
        const QDateTime createdB = b.value(QStringLiteral("createdAt")).toDateTime();
        if (createdA != createdB)
            return createdA < createdB;
        return a.value(QStringLiteral("email")).toString() < b.value(QStringLiteral("email")).toString();
    });
    m_ctvModel.setRows(ctvRows);
    // setRows chỉ phát dataChanged khi danh sách id không đổi, nên lọc lại cho chắc.
    m_ctvFilter.invalidate();
    // Danh sách vai trò gợi ý = các vai trò đang có CTV dùng; chưa ai có vai trò nào thì dùng danh sách mặc định.
    m_specialties = specialtySet.isEmpty() ? kDefaultSpecialties : QStringList(specialtySet.values());
    m_specialties.sort(Qt::CaseInsensitive);

    // --- Lời mời của chính CTV đang đăng nhập ---
    QList<QVariantMap> mine, pendingRows, scheduleRows;
    if (!isManager()) {
        for (const InviteRec &invite : std::as_const(m_invites)) {
            const EventRec *event = invite.ctvId == myId ? findEvent(invite.eventId) : nullptr;
            if (!event)
                continue;
            const bool cancelled = event->status == QLatin1String("cancelled");
            const bool isPending = invite.status == QLatin1String("pending");
            const bool canRespond = isPending && !cancelled && now <= event->deadline;
            QString statusKey = invite.status;
            if (cancelled)
                statusKey = QStringLiteral("cancelled");
            else if (isPending && !canRespond)
                statusKey = QStringLiteral("expired");

            const QVariantMap map{
                {QStringLiteral("id"), invite.id},
                {QStringLiteral("eventId"), event->id},
                {QStringLiteral("eventName"), event->name},
                {QStringLiteral("category"), event->category},
                {QStringLiteral("dateText"), dateRangeText(event->start, event->end)},
                {QStringLiteral("startDate"), event->start.toString(kDateFormat)},
                {QStringLiteral("timeText"), event->start.toString(kTimeFormat) + QStringLiteral(" – ") + event->end.toString(kTimeFormat)},
                {QStringLiteral("venue"), event->venue},
                {QStringLiteral("coverUrl"), event->coverUrl},
                {QStringLiteral("position"), invite.position},
                {QStringLiteral("status"), invite.status},
                {QStringLiteral("statusKey"), statusKey},
                {QStringLiteral("declineReason"), invite.reason},
                {QStringLiteral("deadlineText"), event->deadline.toString(QStringLiteral("HH:mm dd.MM.yyyy"))},
                {QStringLiteral("canRespond"), canRespond},
                {QStringLiteral("conflictText"), canRespond ? conflictText(myId, *event, true) : QString()},
                {QStringLiteral("isPast"), event->end < now},
                {QStringLiteral("startsAt"), event->start},
            };
            mine.append(map);
            if (canRespond)
                pendingRows.append(map);
            if (invite.status == QLatin1String("accepted") && !cancelled && event->end >= now)
                scheduleRows.append(map);
        }
        auto byStart = [](const QVariantMap &a, const QVariantMap &b) {
            return a.value(QStringLiteral("startsAt")).toDateTime() < b.value(QStringLiteral("startsAt")).toDateTime();
        };
        std::sort(pendingRows.begin(), pendingRows.end(), byStart);
        std::sort(scheduleRows.begin(), scheduleRows.end(), byStart);
    }
    m_myInvitationModel.setRows(mine);
    m_pendingModel.setRows(pendingRows);
    m_scheduleModel.setRows(scheduleRows);

    // --- Thông báo ---
    QList<QVariantMap> notificationRows;
    m_unreadCount = 0;
    for (const QJsonValue &value : std::as_const(m_rawNotifications)) {
        const QJsonObject row = value.toObject();
        const bool isRead = row.value(QLatin1String("is_read")).toBool();
        if (!isRead)
            ++m_unreadCount;
        notificationRows.append(QVariantMap{{QStringLiteral("id"), row.value(QLatin1String("id")).toString()},
                                 {QStringLiteral("type"), row.value(QLatin1String("type")).toString()},
                                 {QStringLiteral("title"), row.value(QLatin1String("title")).toString()},
                                 {QStringLiteral("body"), row.value(QLatin1String("body")).toString()},
                                 {QStringLiteral("isRead"), isRead},
                                 {QStringLiteral("timeText"), relativeTime(parseTime(row.value(QLatin1String("created_at"))))},
                                 {QStringLiteral("eventId"), row.value(QLatin1String("event_id")).toString()},
                                 {QStringLiteral("invitationId"), row.value(QLatin1String("invitation_id")).toString()}});
    }
    m_notificationModel.setRows(notificationRows);

    ++m_revision;
    emit dataChanged();
}

// ---------------------------------------------------------------------
// Tra cứu cho QML
// ---------------------------------------------------------------------
void Backend::setSelectedEventId(const QString &id)
{
    if (m_selectedEventId == id || !findEvent(id))
        return;
    m_selectedEventId = id;
    rebuild();
}

QVariantMap Backend::selectedEvent() const
{
    const EventRec *event = findEvent(m_selectedEventId);
    return event ? eventToMap(*event) : QVariantMap();
}

int Backend::selectableEventCount() const
{
    return m_events.size();
}

void Backend::selectAdjacentEvent(int step)
{
    for (int i = 0; i < m_events.size(); ++i) {
        if (m_events.at(i).id != m_selectedEventId)
            continue;
        const int next = i + step;
        if (next >= 0 && next < m_events.size())
            setSelectedEventId(m_events.at(next).id);
        return;
    }
}

QVariantMap Backend::eventById(const QString &id) const
{
    const EventRec *event = findEvent(id);
    return event ? eventToMap(*event) : QVariantMap();
}

QString Backend::statusLabel(const QString &status)
{
    if (status == QLatin1String("accepted"))
        return QStringLiteral("Đã đồng ý");
    if (status == QLatin1String("declined"))
        return QStringLiteral("Từ chối");
    return QStringLiteral("Chờ phản hồi");
}

QVariantList Backend::invitationsForEvent(const QString &eventId) const
{
    QVariantList out;
    const EventRec *event = findEvent(eventId);
    if (!event)
        return out;
    for (const InviteRec &invite : m_invites) {
        if (invite.eventId != eventId)
            continue;
        const QVariantMap ctv = m_ctvById.value(invite.ctvId);
        QString emailText;
        if (invite.emailStatus == QLatin1String("sent"))
            emailText = QStringLiteral("đã gửi email");
        else if (invite.emailStatus == QLatin1String("no_email"))
            emailText = QStringLiteral("chưa có email để gửi thư mời");
        else if (invite.emailStatus == QLatin1String("failed") || invite.emailStatus == QLatin1String("queued"))
            emailText = QStringLiteral("chưa gửi được email");
        out.append(QVariantMap{
            {QStringLiteral("emailText"), emailText},
            {QStringLiteral("id"), invite.id},
            {QStringLiteral("ctvId"), invite.ctvId},
            {QStringLiteral("fullName"), ctv.value(QStringLiteral("fullName"))},
            {QStringLiteral("avatarUrl"), ctv.value(QStringLiteral("avatarUrl"))},
            {QStringLiteral("position"), invite.position},
            {QStringLiteral("status"), invite.status},
            {QStringLiteral("declineReason"), invite.reason},
            {QStringLiteral("respondedText"),
             invite.respondedAt.isValid() ? invite.respondedAt.toString(QStringLiteral("HH:mm dd.MM.yyyy")) : QString()},
            {QStringLiteral("conflictText"),
             invite.status == QLatin1String("declined") ? QString() : conflictText(invite.ctvId, *event, false)},
        });
    }
    return out;
}

QVariantList Backend::inviteCandidates(const QString &eventId) const
{
    QVariantList out;
    const EventRec *event = findEvent(eventId);
    if (!event)
        return out;

    QStringList positionNames;
    for (const QVariant &value : event->positions)
        positionNames << value.toMap().value(QStringLiteral("name")).toString();

    for (const QVariantMap &ctv : m_ctvModel.rows()) {
        if (!ctv.value(QStringLiteral("isActive")).toBool())
            continue;
        const QString id = ctv.value(QStringLiteral("id")).toString();
        QString currentStatus = QStringLiteral("none");
        QString currentPosition;
        for (const InviteRec &invite : m_invites) {
            if (invite.eventId == eventId && invite.ctvId == id) {
                currentStatus = invite.status;
                currentPosition = invite.position;
                break;
            }
        }
        const QString specialty = ctv.value(QStringLiteral("specialty")).toString();
        QString suggested = currentPosition;
        if (suggested.isEmpty()) {
            // Gợi ý vị trí đầu tiên của giải trùng với một vai trò của CTV.
            suggested = positionNames.value(0);
            for (const QString &role : splitRoles(specialty)) {
                if (positionNames.contains(role)) {
                    suggested = role;
                    break;
                }
            }
        }
        out.append(QVariantMap{
            {QStringLiteral("id"), id},
            {QStringLiteral("fullName"), ctv.value(QStringLiteral("fullName"))},
            {QStringLiteral("avatarUrl"), ctv.value(QStringLiteral("avatarUrl"))},
            {QStringLiteral("specialty"), specialty},
            {QStringLiteral("currentStatus"), currentStatus},
            {QStringLiteral("currentStatusText"), currentStatus == QLatin1String("none") ? QString() : statusLabel(currentStatus)},
            {QStringLiteral("suggestedPosition"), suggested},
            {QStringLiteral("conflictText"), conflictText(id, *event, false)},
        });
    }
    return out;
}

QVariantMap Backend::myInvitationById(const QString &id) const
{
    for (const QVariantMap &row : m_myInvitationModel.rows()) {
        if (row.value(QStringLiteral("id")).toString() == id)
            return row;
    }
    return {};
}

// ---------------------------------------------------------------------
// Thao tác ghi
// ---------------------------------------------------------------------
void Backend::fail(const QString &action, const QString &message)
{
    emit actionFinished(action, false, message);
}

void Backend::mutate(const QString &action, const QByteArray &method, const QString &path, const QJsonDocument &body,
                     const QString &successMessage, bool expectRows, std::function<void()> onSuccess)
{
    if (m_busy) {
        fail(action, QStringLiteral("Đang xử lý thao tác trước đó, vui lòng đợi."));
        return;
    }
    setBusy(true);
    m_client.rest(method, path, body, "return=representation",
                  [this, action, successMessage, expectRows, onSuccess](bool ok, const QJsonDocument &data, const QString &error) {
                      setBusy(false);
                      if (!ok) {
                          fail(action, error);
                          return;
                      }
                      // Với RLS, thao tác không được phép trả về 0 dòng thay vì báo lỗi.
                      if (expectRows && data.array().isEmpty()) {
                          fail(action, QStringLiteral("Không thực hiện được: bạn không có quyền hoặc dữ liệu đã thay đổi."));
                          fetch(false);
                          return;
                      }
                      if (onSuccess)
                          onSuccess();
                      emit actionFinished(action, true, successMessage);
                      fetch(false);
                  });
}

void Backend::saveCtv(const QString &id, const QVariantMap &form)
{
    const QString action = QStringLiteral("saveCtv");
    const QString fullName = form.value(QStringLiteral("fullName")).toString().trimmed();
    const QString email = form.value(QStringLiteral("email")).toString().trimmed();
    const QString password = form.value(QStringLiteral("password")).toString();
    const QString phone = form.value(QStringLiteral("phone")).toString().trimmed();
    // Vai trò nhập tự do, có thể nhiều (cách nhau bằng dấu phẩy) hoặc để trống.
    const QString specialty = splitRoles(form.value(QStringLiteral("specialty")).toString()).join(QStringLiteral(", "));

    if (fullName.isEmpty())
        return fail(action, QStringLiteral("Nhập họ tên CTV."));
    if (m_uploadingCover)
        return fail(action, QStringLiteral("Ảnh đang được tải lên, vui lòng đợi."));

    QJsonObject fields{{QStringLiteral("full_name"), fullName},
                       {QStringLiteral("phone"), phone.isEmpty() ? QJsonValue() : QJsonValue(phone)},
                       {QStringLiteral("specialty"), specialty.isEmpty() ? QJsonValue() : QJsonValue(specialty)}};
    // Ảnh đại diện chỉ đổi khi form có gửi avatarUrl (rỗng = bỏ ảnh, hiện lại chữ cái đầu của tên).
    const bool setsAvatar = form.contains(QStringLiteral("avatarUrl"));
    const QString avatar = form.value(QStringLiteral("avatarUrl")).toString();
    if (setsAvatar)
        fields.insert(QStringLiteral("avatar_url"), avatar.isEmpty() ? QJsonValue() : QJsonValue(avatar));

    if (!id.isEmpty()) {
        const QVariantMap current = m_ctvById.value(id);
        // Ảnh cũ không còn dùng thì xóa khỏi kho sau khi lưu xong.
        const QString oldAvatar = current.value(QStringLiteral("avatarUrl")).toString();
        const QString staleAvatar = setsAvatar && avatar != oldAvatar ? oldAvatar : QString();
        const QString currentEmail = current.value(QStringLiteral("email")).toString();
        const bool hasLogin = current.value(QStringLiteral("hasLogin")).toBool();
        const QString newEmail = email.toLower();
        if (!newEmail.isEmpty() && !isValidEmail(newEmail))
            return fail(action, QStringLiteral("Email không hợp lệ."));
        // CTV chưa có tài khoản đăng nhập: email chỉ là thông tin liên hệ, lưu thẳng vào hồ sơ (để trống = xóa email).
        if (!hasLogin && newEmail != currentEmail)
            fields.insert(QStringLiteral("contact_email"), newEmail.isEmpty() ? QJsonValue() : QJsonValue(newEmail));
        const auto saveProfile = [this, action, id, fields, staleAvatar] {
            mutate(action, "PATCH", QStringLiteral("/rest/v1/profiles?id=eq.") + id, QJsonDocument(fields),
                   QStringLiteral("Đã cập nhật thông tin CTV."), true, [this, staleAvatar] { removeAvatarFile(staleAvatar); });
        };
        if (!hasLogin || newEmail == currentEmail)
            return saveProfile();

        // CTV có tài khoản: email này cũng là email đăng nhập, nằm trong auth.users nên đổi qua hàm set_ctv_login.
        if (newEmail.isEmpty())
            return fail(action, QStringLiteral("CTV này đang đăng nhập bằng email, không để trống được."));
        if (m_busy)
            return fail(action, QStringLiteral("Đang xử lý thao tác trước đó, vui lòng đợi."));
        setBusy(true);
        m_client.rest("POST", QStringLiteral("/rest/v1/rpc/set_ctv_login"),
                      QJsonDocument(QJsonObject{{QStringLiteral("target"), id}, {QStringLiteral("new_email"), newEmail}}),
                      {}, [this, action, saveProfile](bool ok, const QJsonDocument &, const QString &error) {
            setBusy(false);
            if (!ok)
                return fail(action, error);
            saveProfile();
        });
        return;
    }

    if (!isValidEmail(email))
        return fail(action, QStringLiteral("Email không hợp lệ."));
    if (password.size() < 6)
        return fail(action, QStringLiteral("Mật khẩu tạm cần ít nhất 6 ký tự."));
    if (m_busy)
        return fail(action, QStringLiteral("Đang xử lý thao tác trước đó, vui lòng đợi."));

    // Tạo tài khoản Auth (trigger tạo profile vai trò 'ctv', chưa kích hoạt), rồi quản lý kích hoạt hồ sơ.
    setBusy(true);
    m_client.signUp(email, password, {{QStringLiteral("full_name"), fullName}},
                    [this, action, fields](bool ok, const QJsonDocument &data, const QString &error) mutable {
                        setBusy(false);
                        if (!ok)
                            return fail(action, error);
                        QString newId = data.object().value(QLatin1String("user")).toObject().value(QLatin1String("id")).toString();
                        if (newId.isEmpty())
                            newId = data.object().value(QLatin1String("id")).toString();
                        if (newId.isEmpty())
                            return fail(action, QStringLiteral("Máy chủ không trả về tài khoản mới."));
                        fields.insert(QStringLiteral("is_active"), true);
                        mutate(action, "PATCH", QStringLiteral("/rest/v1/profiles?id=eq.") + newId, QJsonDocument(fields),
                               QStringLiteral("Đã thêm CTV mới."));
                    });
}

void Backend::setCtvActive(const QString &id, bool active)
{
    mutate(QStringLiteral("setCtvActive"), "PATCH", QStringLiteral("/rest/v1/profiles?id=eq.") + id,
           QJsonDocument(QJsonObject{{QStringLiteral("is_active"), active}}),
           active ? QStringLiteral("Đã kích hoạt tài khoản.") : QStringLiteral("Đã ngưng hoạt động tài khoản."));
}

void Backend::deleteCtv(const QString &id)
{
    const QString action = QStringLiteral("deleteCtv");
    if (m_busy)
        return fail(action, QStringLiteral("Đang xử lý thao tác trước đó, vui lòng đợi."));
    setBusy(true);

    // Bước cuối: xóa tài khoản; hồ sơ, hồ sơ chi tiết, lời mời và thông báo của CTV bị xóa theo (cascade).
    const QString avatar = m_ctvById.value(id).value(QStringLiteral("avatarUrl")).toString();
    const auto removeAccount = [this, action, id, avatar] {
        m_client.rest("POST", QStringLiteral("/rest/v1/rpc/delete_ctv"),
                      QJsonDocument(QJsonObject{{QStringLiteral("target"), id}}), {},
                      [this, action, avatar](bool ok, const QJsonDocument &, const QString &error) {
            setBusy(false);
            if (!ok)
                return fail(action, error);
            removeAvatarFile(avatar);
            emit actionFinished(action, true, QStringLiteral("Đã xóa CTV khỏi danh sách."));
            fetch(false);
        });
    };

    // Ảnh giấy tờ nằm trong kho riêng, không tự mất khi xóa tài khoản: xóa ảnh trước để không sót dữ liệu cá nhân.
    m_client.rest("GET", QStringLiteral("/rest/v1/ctv_details?select=id_front_path,id_back_path&profile_id=eq.") + id, {}, {},
                  [this, action, removeAccount](bool ok, const QJsonDocument &data, const QString &error) {
        if (!ok) {
            setBusy(false);
            return fail(action, error);
        }
        QJsonArray files;
        const QJsonObject row = data.array().isEmpty() ? QJsonObject() : data.array().first().toObject();
        for (const char *column : {"id_front_path", "id_back_path"}) {
            const QString path = row.value(QLatin1String(column)).toString();
            if (!path.isEmpty())
                files.append(path);
        }
        if (files.isEmpty())
            return removeAccount();
        m_client.rest("DELETE", QStringLiteral("/storage/v1/object/") + kDocumentBucket,
                      QJsonDocument(QJsonObject{{QStringLiteral("prefixes"), files}}), {},
                      [this, action, removeAccount](bool removed, const QJsonDocument &, const QString &removeError) {
            if (!removed) {
                setBusy(false);
                return fail(action, QStringLiteral("Không xóa được ảnh giấy tờ của CTV: ") + removeError);
            }
            removeAccount();
        });
    });
}

void Backend::removeCtvLogin(const QString &id)
{
    mutate(QStringLiteral("removeCtvLogin"), "POST", QStringLiteral("/rest/v1/rpc/remove_ctv_login"),
           QJsonDocument(QJsonObject{{QStringLiteral("target"), id}}),
           QStringLiteral("Đã xóa tài khoản đăng nhập. Thông tin CTV vẫn giữ nguyên."), false);
}

void Backend::setAccountRole(const QString &id, const QString &role)
{
    const QString action = QStringLiteral("setAccountRole");
    const bool toManager = role == QLatin1String("manager");
    if (!toManager && role != QLatin1String("ctv"))
        return fail(action, QStringLiteral("Vai trò không hợp lệ."));
    // Cơ sở dữ liệu cũng chặn việc này (trigger guard_profile); báo sớm cho rõ.
    if (id == m_client.userId())
        return fail(action, QStringLiteral("Không thể tự đổi vai trò của chính mình."));
    mutate(action, "PATCH", QStringLiteral("/rest/v1/profiles?id=eq.") + id,
           QJsonDocument(QJsonObject{{QStringLiteral("role"), role}}),
           toManager ? QStringLiteral("Đã cấp quyền quản lý.") : QStringLiteral("Đã chuyển tài khoản thành cộng tác viên."));
}

void Backend::loadCtvDetail(const QString &id)
{
    const QString session = m_client.userId();
    m_client.rest("GET", QStringLiteral("/rest/v1/ctv_details?select=*&profile_id=eq.") + id, {}, {},
                  [this, id, session](bool ok, const QJsonDocument &data, const QString &error) {
        if (session != m_client.userId())
            return; // đã đăng xuất hoặc đổi tài khoản trong lúc chờ
        if (!ok) {
            emit ctvDetailLoaded(id, false, {}, error);
            return;
        }
        const QJsonObject row = data.array().isEmpty() ? QJsonObject() : data.array().first().toObject();
        QVariantMap detail;
        if (!row.isEmpty()) {
            for (const auto &field : kCtvDetailFields)
                detail.insert(QLatin1String(field[1]), row.value(QLatin1String(field[0])).toString());
            detail.insert(QStringLiteral("hasFront"), !row.value(QLatin1String("id_front_path")).toString().isEmpty());
            detail.insert(QStringLiteral("hasBack"), !row.value(QLatin1String("id_back_path")).toString().isEmpty());
        }
        emit ctvDetailLoaded(id, true, detail, {});

        // Bucket giấy tờ không công khai: xin đường link tạm cho từng ảnh bằng phiên đang đăng nhập.
        static const char *const sides[][2] = {{"front", "id_front_path"}, {"back", "id_back_path"}};
        for (const auto &entry : sides) {
            const char *side = entry[0];
            const QString path = row.value(QLatin1String(entry[1])).toString();
            if (path.isEmpty())
                continue;
            m_client.rest("POST", QStringLiteral("/storage/v1/object/sign/") + kDocumentBucket + QLatin1Char('/') + path,
                          QJsonDocument(QJsonObject{{QStringLiteral("expiresIn"), kDocumentLinkSeconds}}), {},
                          [this, id, session, side](bool signedOk, const QJsonDocument &reply, const QString &) {
                if (session != m_client.userId())
                    return;
                const QString relative = reply.object().value(QStringLiteral("signedURL")).toString();
                emit ctvDocumentReady(id, QLatin1String(side),
                                      signedOk && !relative.isEmpty() ? m_client.baseUrl() + QStringLiteral("/storage/v1") + relative
                                                                      : QString());
            });
        }
    });
}

void Backend::saveCtvDetail(const QString &id, const QVariantMap &form)
{
    const QString action = QStringLiteral("saveCtvDetail");
    QJsonObject row{{QStringLiteral("profile_id"), id}};
    for (const auto &field : kCtvDetailFields) {
        const QString key = QLatin1String(field[1]);
        if (!form.contains(key))
            continue;
        const QString value = form.value(key).toString().trimmed();
        row.insert(QLatin1String(field[0]), value.isEmpty() ? QJsonValue() : QJsonValue(value));
    }
    if (m_busy)
        return fail(action, QStringLiteral("Đang xử lý thao tác trước đó, vui lòng đợi."));

    setBusy(true);
    // Ghi đè theo profile_id: CTV chưa có hồ sơ chi tiết thì tạo mới; các cột không gửi lên (ảnh CCCD...) giữ nguyên.
    m_client.rest("POST", QStringLiteral("/rest/v1/ctv_details?on_conflict=profile_id"), QJsonDocument(QJsonArray{row}),
                  "resolution=merge-duplicates,return=representation",
                  [this, action](bool ok, const QJsonDocument &data, const QString &error) {
                      setBusy(false);
                      if (!ok)
                          return fail(action, error);
                      if (data.array().isEmpty())
                          return fail(action, QStringLiteral("Không lưu được: bạn không có quyền hoặc dữ liệu đã thay đổi."));
                      emit actionFinished(action, true, QStringLiteral("Đã lưu hồ sơ CTV."));
                  });
}

void Backend::saveEvent(const QString &id, const QVariantMap &form)
{
    const QString action = QStringLiteral("saveEvent");
    const QString name = form.value(QStringLiteral("name")).toString().trimmed();
    const QString venue = form.value(QStringLiteral("venue")).toString().trimmed();
    const QString category = form.value(QStringLiteral("category")).toString().trimmed();
    const QDate date = QDate::fromString(form.value(QStringLiteral("startDate")).toString().trimmed(), kDateFormat);
    // Ngày kết thúc để trống = giải diễn ra trong một ngày.
    const QString endDateText = form.value(QStringLiteral("endDate")).toString().trimmed();
    const QDate endDate = endDateText.isEmpty() ? date : QDate::fromString(endDateText, kDateFormat);
    const QTime startTime = QTime::fromString(form.value(QStringLiteral("startTime")).toString().trimmed(), kTimeFormat);
    const QTime endTime = QTime::fromString(form.value(QStringLiteral("endTime")).toString().trimmed(), kTimeFormat);
    const QDate deadlineDate = QDate::fromString(form.value(QStringLiteral("deadlineDate")).toString().trimmed(), kDateFormat);
    const QTime deadlineTime = QTime::fromString(form.value(QStringLiteral("deadlineTime")).toString().trimmed(), kTimeFormat);

    if (name.isEmpty())
        return fail(action, QStringLiteral("Nhập tên giải."));
    if (!date.isValid())
        return fail(action, QStringLiteral("Ngày bắt đầu không hợp lệ (định dạng dd.MM.yyyy)."));
    if (!endDate.isValid())
        return fail(action, QStringLiteral("Ngày kết thúc không hợp lệ (định dạng dd.MM.yyyy)."));
    if (endDate < date)
        return fail(action, QStringLiteral("Ngày kết thúc phải từ ngày bắt đầu trở đi."));
    if (!startTime.isValid() || !endTime.isValid())
        return fail(action, QStringLiteral("Giờ bắt đầu/kết thúc không hợp lệ (định dạng HH:mm)."));
    if (endDate == date && endTime <= startTime)
        return fail(action, QStringLiteral("Giải trong một ngày thì giờ kết thúc phải sau giờ bắt đầu."));
    if (venue.isEmpty())
        return fail(action, QStringLiteral("Nhập địa điểm."));
    if (!deadlineDate.isValid() || !deadlineTime.isValid())
        return fail(action, QStringLiteral("Hạn phản hồi không hợp lệ (dd.MM.yyyy và HH:mm)."));

    const QDateTime start(date, startTime);
    const QDateTime end(endDate, endTime);
    const QDateTime deadline(deadlineDate, deadlineTime);
    if (deadline > start)
        return fail(action, QStringLiteral("Hạn phản hồi phải trước giờ bắt đầu giải."));
    if (id.isEmpty() && start < QDateTime::currentDateTime())
        return fail(action, QStringLiteral("Thời gian thi đấu đã qua."));

    QJsonArray positions;
    QSet<QString> seen;
    const QVariantList rawPositions = form.value(QStringLiteral("positions")).toList();
    for (const QVariant &value : rawPositions) {
        const QVariantMap position = value.toMap();
        const QString positionName = position.value(QStringLiteral("name")).toString().trimmed();
        const int quantity = position.value(QStringLiteral("quantity")).toInt();
        if (positionName.isEmpty())
            continue;
        if (quantity < 1)
            return fail(action, QStringLiteral("Số lượng CTV cho \"%1\" phải từ 1 trở lên.").arg(positionName));
        if (seen.contains(positionName))
            return fail(action, QStringLiteral("Vị trí \"%1\" bị nhập trùng.").arg(positionName));
        seen.insert(positionName);
        positions.append(QJsonObject{{QStringLiteral("name"), positionName}, {QStringLiteral("quantity"), quantity}});
    }
    if (positions.isEmpty())
        return fail(action, QStringLiteral("Thêm ít nhất một vị trí công việc."));

    QJsonObject fields{{QStringLiteral("name"), name},
                       {QStringLiteral("category"), category.isEmpty() ? QStringLiteral("Sự kiện Esports") : category},
                       {QStringLiteral("venue"), venue},
                       {QStringLiteral("starts_at"), isoUtc(start)},
                       {QStringLiteral("ends_at"), isoUtc(end)},
                       {QStringLiteral("response_deadline"), isoUtc(deadline)},
                       {QStringLiteral("positions"), positions}};
    if (form.contains(QStringLiteral("coverUrl"))) {
        // Rỗng = dùng ảnh mặc định của app.
        const QString cover = form.value(QStringLiteral("coverUrl")).toString();
        fields.insert(QStringLiteral("cover_url"), cover.isEmpty() ? QJsonValue() : QJsonValue(cover));
    }
    if (m_uploadingCover)
        return fail(action, QStringLiteral("Ảnh bìa đang được tải lên, vui lòng đợi."));
    if (id.isEmpty()) {
        mutate(action, "POST", QStringLiteral("/rest/v1/events"), QJsonDocument(fields), QStringLiteral("Đã tạo lịch giải."));
    } else {
        mutate(action, "PATCH", QStringLiteral("/rest/v1/events?id=eq.") + id, QJsonDocument(fields),
               QStringLiteral("Đã cập nhật giải đấu."));
    }
}

void Backend::pickEventCover() { pickImage(false); }
void Backend::uploadEventCover(const QUrl &file) { uploadImageFile(file, false); }
void Backend::pickCtvAvatar() { pickImage(true); }
void Backend::uploadCtvAvatar(const QUrl &file) { uploadImageFile(file, true); }

void Backend::imageUploadFinished(bool avatar, bool ok, const QString &url, const QString &error)
{
    if (avatar)
        emit avatarUploadFinished(ok, url, error);
    else
        emit coverUploadFinished(ok, url, error);
}

// Xóa một ảnh đại diện không còn hồ sơ nào dùng khỏi kho. Lỗi thì bỏ qua: chỉ sót lại một file không ai trỏ tới.
void Backend::removeAvatarFile(const QString &url)
{
    const QString prefix = m_client.publicUrl(kAvatarBucket, QString());
    if (!url.startsWith(prefix) || url.size() == prefix.size())
        return;
    m_client.rest("DELETE", QStringLiteral("/storage/v1/object/") + kAvatarBucket,
                  QJsonDocument(QJsonObject{{QStringLiteral("prefixes"), QJsonArray{url.mid(prefix.size())}}}), {},
                  [](bool, const QJsonDocument &, const QString &) {});
}

void Backend::pickImage(bool avatar)
{
    if (m_uploadingCover)
        return;
#if defined(Q_OS_WASM)
    // Trình duyệt hỏi kích thước file (acceptFile), chép nội dung vào bộ đệm ta cấp, rồi gọi fileDataReady.
    auto data = std::make_shared<QByteArray>();
    auto rejected = std::make_shared<bool>(false);
    QWasmLocalFileAccess::openFile(
        "Images (*.jpg *.jpeg *.png)", [](bool) {},
        [this, avatar, data, rejected](uint64_t size, const std::string &) -> char * {
            if (size > uint64_t(kCoverMaxFileBytes)) {
                *rejected = true;
                imageUploadFinished(avatar, false, {}, QStringLiteral("File ảnh quá lớn (tối đa 25 MB)."));
                return nullptr;
            }
            data->resize(qsizetype(size));
            return data->data();
        },
        [this, avatar, data, rejected] {
            if (!*rejected)
                uploadImageData(*data, avatar);
        });
#elif defined(Q_OS_WIN)
    // Hộp chọn file của Windows (chặn cho tới khi người dùng chọn xong hoặc hủy).
    const std::wstring title = (avatar ? QStringLiteral("Chọn ảnh đại diện") : QStringLiteral("Chọn ảnh bìa giải")).toStdWString();
    const std::wstring filter = (QStringLiteral("Ảnh (*.jpg, *.jpeg, *.png)") + QChar(u'\0')
                                 + QStringLiteral("*.jpg;*.jpeg;*.png") + QChar(u'\0')).toStdWString();
    wchar_t path[1024] = L"";
    OPENFILENAMEW dialog = {};
    dialog.lStructSize = sizeof(dialog);
    const QWindow *window = QGuiApplication::focusWindow();
    dialog.hwndOwner = window ? reinterpret_cast<HWND>(window->winId()) : nullptr;
    dialog.lpstrTitle = title.c_str();
    dialog.lpstrFilter = filter.c_str();
    dialog.lpstrFile = path;
    dialog.nMaxFile = DWORD(std::size(path));
    dialog.Flags = OFN_EXPLORER | OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_HIDEREADONLY | OFN_NOCHANGEDIR;
    if (GetOpenFileNameW(&dialog))
        uploadImageFile(QUrl::fromLocalFile(QString::fromWCharArray(path)), avatar);
#else
    imageUploadFinished(avatar, false, {}, QStringLiteral("Bản này chưa hỗ trợ chọn ảnh từ máy. Hãy dùng bản web hoặc bản Windows."));
#endif
}

void Backend::uploadImageFile(const QUrl &file, bool avatar)
{
    QFile source(file.toLocalFile());
    if (!source.open(QIODevice::ReadOnly)) {
        imageUploadFinished(avatar, false, {}, QStringLiteral("Không mở được file ảnh."));
        return;
    }
    if (source.size() > kCoverMaxFileBytes) {
        imageUploadFinished(avatar, false, {}, QStringLiteral("File ảnh quá lớn (tối đa 25 MB)."));
        return;
    }
    uploadImageData(source.readAll(), avatar);
}

void Backend::uploadImageData(const QByteArray &raw, bool avatar)
{
    if (m_uploadingCover)
        return;

    QBuffer input;
    input.setData(raw);
    input.open(QIODevice::ReadOnly);
    QImageReader reader(&input);
    reader.setAutoTransform(true); // ảnh chụp bằng điện thoại thường lưu hướng xoay trong EXIF
    const QSize original = reader.size();
    if (original.isValid() && qMax(original.width(), original.height()) > kCoverMaxSide)
        reader.setScaledSize(original.scaled(kCoverMaxSide, kCoverMaxSide, Qt::KeepAspectRatio));
    QImage image = reader.read();
    if (image.isNull()) {
        imageUploadFinished(avatar, false, {}, QStringLiteral("Không đọc được ảnh. Hãy dùng file JPG hoặc PNG."));
        return;
    }
    if (qMax(image.width(), image.height()) > kCoverMaxSide)
        image = image.scaled(kCoverMaxSide, kCoverMaxSide, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    if (avatar) {
        // Cắt vuông: ảnh ngang lấy phần giữa; ảnh dọc lấy lệch lên trên vì khuôn mặt thường nằm ở nửa trên.
        const int side = qMin(image.width(), image.height());
        image = image.copy((image.width() - side) / 2, (image.height() - side) / 4, side, side);
        if (side > kAvatarSide)
            image = image.scaled(kAvatarSide, kAvatarSide, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    if (image.hasAlphaChannel()) {
        // JPEG không có nền trong suốt: đặt ảnh bìa lên nền tối của app, ảnh đại diện lên nền trắng.
        QImage flat(image.size(), QImage::Format_RGB32);
        flat.fill(avatar ? QColor(Qt::white) : QColor(0x14, 0x16, 0x3a));
        QPainter painter(&flat);
        painter.drawImage(0, 0, image);
        painter.end();
        image = flat;
    }

    // Luôn lưu lại thành JPEG mới: file nhỏ, đúng một định dạng, và không mang theo EXIF (vị trí chụp...) của ảnh gốc.
    QByteArray jpeg;
    QBuffer output(&jpeg);
    output.open(QIODevice::WriteOnly);
    if (!image.save(&output, "JPEG", 86)) {
        imageUploadFinished(avatar, false, {}, QStringLiteral("Không xử lý được ảnh này."));
        return;
    }

    // Mỗi lần tải lên một tên file mới nên đường link không bao giờ trỏ tới ảnh cũ đã được cache.
    const QString bucket = avatar ? kAvatarBucket : kCoverBucket;
    const QString name = QUuid::createUuid().toString(QUuid::WithoutBraces) + QStringLiteral(".jpg");
    m_uploadingCover = true;
    emit uploadingCoverChanged();
    m_client.upload(bucket, name, jpeg, "image/jpeg", [this, avatar, bucket, name](bool ok, const QJsonDocument &, const QString &error) {
        m_uploadingCover = false;
        emit uploadingCoverChanged();
        imageUploadFinished(avatar, ok, ok ? m_client.publicUrl(bucket, name) : QString(), error);
    });
}

void Backend::cancelEvent(const QString &id)
{
    mutate(QStringLiteral("cancelEvent"), "PATCH", QStringLiteral("/rest/v1/events?id=eq.") + id,
           QJsonDocument(QJsonObject{{QStringLiteral("status"), QStringLiteral("cancelled")}}),
           QStringLiteral("Đã hủy giải đấu và báo cho các CTV liên quan."));
}

void Backend::deleteEvent(const QString &id)
{
    // Lời mời và thông báo gắn với giải bị xóa theo (cascade); CTV không nhận thông báo như khi hủy giải.
    mutate(QStringLiteral("deleteEvent"), "DELETE", QStringLiteral("/rest/v1/events?id=eq.") + id, {},
           QStringLiteral("Đã xóa giải đấu."));
}

void Backend::savePosition(const QString &eventId, const QString &oldName, const QString &name, int quantity)
{
    const QString action = QStringLiteral("savePosition");
    const EventRec *event = findEvent(eventId);
    if (!event)
        return fail(action, QStringLiteral("Chọn giải cho vị trí này."));
    const QString newName = name.simplified();
    if (newName.isEmpty())
        return fail(action, QStringLiteral("Nhập tên vị trí."));
    if (quantity < 1)
        return fail(action, QStringLiteral("Số lượng CTV cần phải từ 1 trở lên."));

    const QJsonObject entry{{QStringLiteral("name"), newName}, {QStringLiteral("quantity"), quantity}};
    QJsonArray positions;
    bool replaced = false;
    for (const QVariant &value : event->positions) {
        const QVariantMap position = value.toMap();
        const QString current = position.value(QStringLiteral("name")).toString();
        if (!oldName.isEmpty() && current == oldName) {
            positions.append(entry);
            replaced = true;
        } else if (current == newName) {
            return fail(action, QStringLiteral("Giải này đã có vị trí \"%1\".").arg(newName));
        } else {
            positions.append(QJsonObject{{QStringLiteral("name"), current},
                                         {QStringLiteral("quantity"), position.value(QStringLiteral("quantity")).toInt()}});
        }
    }
    if (oldName.isEmpty())
        positions.append(entry);
    else if (!replaced)
        return fail(action, QStringLiteral("Vị trí này không còn trong giải. Hãy tải lại dữ liệu."));

    const QString eventPath = QStringLiteral("/rest/v1/events?id=eq.") + eventId;
    const QJsonDocument body(QJsonObject{{QStringLiteral("positions"), positions}});
    const QString message = oldName.isEmpty() ? QStringLiteral("Đã thêm vị trí.") : QStringLiteral("Đã cập nhật vị trí.");
    if (oldName.isEmpty() || oldName == newName)
        return mutate(action, "PATCH", eventPath, body, message);

    // Đổi tên: lời mời ghi vị trí theo tên, nên đổi theo trước để số liệu và lời mời của CTV không lệch.
    if (m_busy)
        return fail(action, QStringLiteral("Đang xử lý thao tác trước đó, vui lòng đợi."));
    setBusy(true);
    m_client.rest("PATCH", invitationsOfPosition(eventId, oldName),
                  QJsonDocument(QJsonObject{{QStringLiteral("position"), newName}}), {},
                  [this, action, eventPath, body, message](bool ok, const QJsonDocument &, const QString &error) {
        setBusy(false);
        if (!ok)
            return fail(action, error);
        mutate(action, "PATCH", eventPath, body, message);
    });
}

void Backend::deletePosition(const QString &eventId, const QString &name)
{
    const QString action = QStringLiteral("deletePosition");
    const EventRec *event = findEvent(eventId);
    QJsonArray positions;
    if (event) {
        for (const QVariant &value : event->positions) {
            const QVariantMap position = value.toMap();
            if (position.value(QStringLiteral("name")).toString() != name)
                positions.append(QJsonObject::fromVariantMap(position));
        }
    }
    if (!event || positions.size() == event->positions.size())
        return fail(action, QStringLiteral("Vị trí này không còn trong giải. Hãy tải lại dữ liệu."));
    if (positions.isEmpty())
        return fail(action, QStringLiteral("Giải phải còn ít nhất một vị trí. Muốn bỏ hẳn thì xóa giải trong Lịch giải."));
    if (m_busy)
        return fail(action, QStringLiteral("Đang xử lý thao tác trước đó, vui lòng đợi."));

    // Thu hồi các lời mời của vị trí này trước, rồi mới bỏ vị trí khỏi giải.
    setBusy(true);
    m_client.rest("DELETE", invitationsOfPosition(eventId, name), {}, {},
                  [this, action, eventId, positions](bool ok, const QJsonDocument &, const QString &error) {
        setBusy(false);
        if (!ok)
            return fail(action, error);
        mutate(action, "PATCH", QStringLiteral("/rest/v1/events?id=eq.") + eventId,
               QJsonDocument(QJsonObject{{QStringLiteral("positions"), positions}}), QStringLiteral("Đã xóa vị trí."));
    });
}

void Backend::sendInvitations(const QString &eventId, const QVariantList &picks)
{
    const QString action = QStringLiteral("sendInvitations");
    QJsonArray rows;
    for (const QVariant &value : picks) {
        const QVariantMap pick = value.toMap();
        const QString ctvId = pick.value(QStringLiteral("ctvId")).toString();
        const QString position = pick.value(QStringLiteral("position")).toString().trimmed();
        if (ctvId.isEmpty())
            continue;
        if (position.isEmpty())
            return fail(action, QStringLiteral("Chọn vị trí công việc cho từng CTV được mời."));
        // status 'pending' kèm merge-duplicates: mời lại người đã từ chối sẽ đưa lời mời về trạng thái chờ.
        rows.append(QJsonObject{{QStringLiteral("event_id"), eventId},
                                {QStringLiteral("ctv_id"), ctvId},
                                {QStringLiteral("position"), position},
                                {QStringLiteral("status"), QStringLiteral("pending")},
                                {QStringLiteral("invited_by"), m_client.userId()}});
    }
    if (rows.isEmpty())
        return fail(action, QStringLiteral("Chọn ít nhất một CTV để gửi lời mời."));
    if (m_busy)
        return fail(action, QStringLiteral("Đang xử lý thao tác trước đó, vui lòng đợi."));

    setBusy(true);
    const int total = rows.size();
    m_client.rest("POST", QStringLiteral("/rest/v1/invitations?on_conflict=event_id,ctv_id"), QJsonDocument(rows),
                  "resolution=merge-duplicates,return=representation",
                  [this, action, total](bool ok, const QJsonDocument &data, const QString &error) {
                      if (!ok || data.array().size() != total) {
                          setBusy(false);
                          if (!ok)
                              return fail(action, error);
                          return fail(action, QStringLiteral("Chỉ gửi được %1/%2 lời mời.").arg(data.array().size()).arg(total));
                      }
                      // Lời mời đã nằm trong hệ thống; gửi tiếp thư mời tới email của từng CTV (dịch vụ gửi thư phía máy chủ).
                      // Thư gửi lỗi không làm mất lời mời, chỉ báo lại cho quản lý biết.
                      QJsonArray ids;
                      for (const QJsonValue &row : data.array())
                          ids.append(row.toObject().value(QLatin1String("id")));
                      m_client.rest("POST", QStringLiteral("/functions/v1/send-invitation-emails"),
                                    QJsonDocument(QJsonObject{{QStringLiteral("invitation_ids"), ids}}), {},
                                    [this, action, total](bool mailOk, const QJsonDocument &result, const QString &mailError) {
                                        setBusy(false);
                                        QString message = QStringLiteral("Đã gửi %1 lời mời").arg(total);
                                        if (!mailOk) {
                                            message += QStringLiteral(", nhưng chưa gửi được email: ") + mailError;
                                        } else {
                                            const QJsonObject counts = result.object();
                                            const int sent = counts.value(QLatin1String("sent")).toInt();
                                            const int noEmail = counts.value(QLatin1String("no_email")).toInt();
                                            const int failed = counts.value(QLatin1String("failed")).toInt();
                                            message += QStringLiteral(" · %1 email đã gửi").arg(sent);
                                            if (noEmail > 0)
                                                message += QStringLiteral(" · %1 CTV chưa có email").arg(noEmail);
                                            if (failed > 0)
                                                message += QStringLiteral(" · %1 email gửi lỗi").arg(failed);
                                            message += QLatin1Char('.');
                                        }
                                        emit actionFinished(action, true, message);
                                        fetch(false);
                                    });
                  });
}

// ---------------------------------------------------------------------
// Thiết bị Studio
// ---------------------------------------------------------------------
namespace {
bool isEquipmentTable(const QString &table)
{
    for (const auto &entry : kEquipmentTables) {
        if (table == QLatin1String(entry[0]))
            return true;
    }
    return false;
}
} // namespace

void Backend::saveEquipment(const QString &table, const QString &id, const QVariantMap &row, const QString &successMessage)
{
    const QString action = QStringLiteral("saveEquipment");
    if (!isEquipmentTable(table)) {
        fail(action, QStringLiteral("Không có bảng dữ liệu này."));
        return;
    }
    QJsonObject body;
    for (auto it = row.constBegin(); it != row.constEnd(); ++it) {
        QJsonValue value = QJsonValue::fromVariant(it.value());
        if (value.isString()) {
            const QString text = value.toString().trimmed();
            value = text.isEmpty() ? QJsonValue() : QJsonValue(text);
        }
        body.insert(it.key(), value);
    }
    const QString path = QStringLiteral("/rest/v1/") + table;
    if (id.isEmpty())
        mutate(action, "POST", path, QJsonDocument(body), successMessage);
    else
        mutate(action, "PATCH", path + QStringLiteral("?id=eq.") + id, QJsonDocument(body), successMessage);
}

void Backend::deleteEquipment(const QString &table, const QString &id, const QString &successMessage)
{
    const QString action = QStringLiteral("deleteEquipment");
    if (!isEquipmentTable(table) || id.isEmpty()) {
        fail(action, QStringLiteral("Không có dữ liệu để xóa."));
        return;
    }
    mutate(action, "DELETE", QStringLiteral("/rest/v1/") + table + QStringLiteral("?id=eq.") + id, {}, successMessage);
}

void Backend::removeInvitation(const QString &id)
{
    mutate(QStringLiteral("removeInvitation"), "DELETE", QStringLiteral("/rest/v1/invitations?id=eq.") + id, {},
           QStringLiteral("Đã thu hồi lời mời."));
}

void Backend::respondInvitation(const QString &id, bool accept, const QString &reason)
{
    QJsonObject fields{{QStringLiteral("status"), accept ? QStringLiteral("accepted") : QStringLiteral("declined")}};
    const QString trimmed = reason.trimmed();
    fields.insert(QStringLiteral("decline_reason"), accept || trimmed.isEmpty() ? QJsonValue() : QJsonValue(trimmed));
    // Điều kiện status=pending tránh ghi đè nếu lời mời vừa được xử lý ở nơi khác.
    mutate(QStringLiteral("respondInvitation"), "PATCH",
           QStringLiteral("/rest/v1/invitations?id=eq.%1&status=eq.pending").arg(id), QJsonDocument(fields),
           accept ? QStringLiteral("Đã đồng ý tham gia.") : QStringLiteral("Đã gửi phản hồi từ chối."));
}

void Backend::markNotificationRead(const QString &id)
{
    m_client.rest("PATCH", QStringLiteral("/rest/v1/notifications?id=eq.") + id,
                  QJsonDocument(QJsonObject{{QStringLiteral("is_read"), true}}), {},
                  [this](bool ok, const QJsonDocument &, const QString &) {
                      if (ok)
                          fetch(false);
                  });
}

void Backend::markAllNotificationsRead()
{
    if (m_unreadCount == 0)
        return;
    m_client.rest("PATCH", QStringLiteral("/rest/v1/notifications?is_read=eq.false&user_id=eq.") + m_client.userId(),
                  QJsonDocument(QJsonObject{{QStringLiteral("is_read"), true}}), {},
                  [this](bool ok, const QJsonDocument &, const QString &) {
                      if (ok)
                          fetch(false);
                  });
}
