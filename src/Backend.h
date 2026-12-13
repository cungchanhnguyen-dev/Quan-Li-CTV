#pragma once

#include "core/AppConfig.h"
#include "core/RealtimeClient.h"
#include "core/SupabaseClient.h"
#include "models/CtvFilterModel.h"
#include "models/RecordListModel.h"

#include <QDateTime>
#include <QJsonArray>
#include <QObject>
#include <QQmlEngine>
#include <QTimer>
#include <QUrl>
#include <QVariantMap>

#include <functional>

// Lớp nghiệp vụ duy nhất mà QML sử dụng: xác thực, phân quyền, tải dữ liệu,
// thao tác CTV / giải đấu / lời mời và đồng bộ realtime.
class Backend : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool configured READ configured CONSTANT)
    Q_PROPERTY(QString backendHost READ backendHost CONSTANT)
    Q_PROPERTY(QString configSource READ configSource CONSTANT)
    // "restoring" | "signedOut" | "signedIn"
    Q_PROPERTY(QString sessionState READ sessionState NOTIFY sessionStateChanged)
    Q_PROPERTY(bool signingIn READ signingIn NOTIFY signingInChanged)
    Q_PROPERTY(QString authError READ authError NOTIFY authErrorChanged)
    Q_PROPERTY(QVariantMap profile READ profile NOTIFY profileChanged)
    Q_PROPERTY(bool isManager READ isManager NOTIFY profileChanged)

    Q_PROPERTY(bool loading READ loading NOTIFY loadStateChanged)
    Q_PROPERTY(bool loaded READ loaded NOTIFY loadStateChanged)
    Q_PROPERTY(bool refreshing READ refreshing NOTIFY loadStateChanged)
    Q_PROPERTY(QString loadError READ loadError NOTIFY loadStateChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool realtimeConnected READ realtimeConnected NOTIFY realtimeConnectedChanged)

    // Tăng mỗi lần dữ liệu được dựng lại; QML dùng để tính lại các hàm tra cứu.
    Q_PROPERTY(int revision READ revision NOTIFY dataChanged)

    // --- Quản lý ---
    Q_PROPERTY(RecordListModel *events READ events CONSTANT)
    Q_PROPERTY(CtvFilterModel *ctvs READ ctvs CONSTANT)       // có tìm kiếm / lọc (trang Quản lý CTV)
    Q_PROPERTY(RecordListModel *allCtvs READ allCtvs CONSTANT) // không lọc (trang Báo cáo)
    Q_PROPERTY(RecordListModel *jobs READ jobs CONSTANT)
    Q_PROPERTY(QString selectedEventId READ selectedEventId WRITE setSelectedEventId NOTIFY dataChanged)
    Q_PROPERTY(QVariantMap selectedEvent READ selectedEvent NOTIFY dataChanged)
    Q_PROPERTY(int selectableEventCount READ selectableEventCount NOTIFY dataChanged)
    Q_PROPERTY(int statCtv READ statCtv NOTIFY dataChanged)
    Q_PROPERTY(int statEvents READ statEvents NOTIFY dataChanged)
    Q_PROPERTY(int statAccepted READ statAccepted NOTIFY dataChanged)
    Q_PROPERTY(int statPending READ statPending NOTIFY dataChanged)
    Q_PROPERTY(int ctvTotal READ ctvTotal NOTIFY dataChanged)
    Q_PROPERTY(QStringList specialties READ specialties NOTIFY dataChanged)
    // Mọi tài khoản (quản lý + CTV) cho phần phân quyền trong trang Cài đặt.
    Q_PROPERTY(RecordListModel *accounts READ accounts CONSTANT)
    Q_PROPERTY(int pendingAccountCount READ pendingAccountCount NOTIFY dataChanged)
    // Đang tải một ảnh lên (ảnh bìa giải hoặc ảnh đại diện CTV).
    Q_PROPERTY(bool uploadingCover READ uploadingCover NOTIFY uploadingCoverChanged)

    // --- Thiết bị Studio (chỉ quản lý) ---
    // Mỗi danh sách là các dòng của bảng tương ứng, giữ nguyên tên cột (code, brand_model, depart_date...).
    Q_PROPERTY(QVariantList assets READ assets NOTIFY equipmentChanged)
    Q_PROPERTY(QVariantList equipmentEvents READ equipmentEvents NOTIFY equipmentChanged)
    Q_PROPERTY(QVariantList equipmentReservations READ equipmentReservations NOTIFY equipmentChanged)
    Q_PROPERTY(QVariantList equipmentMoves READ equipmentMoves NOTIFY equipmentChanged)
    Q_PROPERTY(QVariantList equipmentChecks READ equipmentChecks NOTIFY equipmentChanged)

    // --- CTV ---
    Q_PROPERTY(RecordListModel *pendingInvitations READ pendingInvitations CONSTANT)
    Q_PROPERTY(RecordListModel *scheduleInvitations READ scheduleInvitations CONSTANT)
    Q_PROPERTY(RecordListModel *myInvitations READ myInvitations CONSTANT)

    // --- Chung ---
    Q_PROPERTY(RecordListModel *notifications READ notifications CONSTANT)
    Q_PROPERTY(int unreadCount READ unreadCount NOTIFY dataChanged)

public:
    explicit Backend(QObject *parent = nullptr);

    bool configured() const { return m_config.isValid(); }
    QString backendHost() const;
    QString configSource() const { return m_config.source; }
    QString sessionState() const { return m_sessionState; }
    bool signingIn() const { return m_signingIn; }
    QString authError() const { return m_authError; }
    QVariantMap profile() const { return m_profile; }
    bool isManager() const { return m_profile.value(QStringLiteral("role")).toString() == QLatin1String("manager"); }

    bool loading() const { return m_fetching && !m_loaded; }
    bool loaded() const { return m_loaded; }
    bool refreshing() const { return m_fetching; }
    QString loadError() const { return m_loadError; }
    bool busy() const { return m_busy; }
    bool realtimeConnected() const { return m_realtime.isConnected(); }
    int revision() const { return m_revision; }

    RecordListModel *events() { return &m_eventModel; }
    CtvFilterModel *ctvs() { return &m_ctvFilter; }
    RecordListModel *allCtvs() { return &m_ctvModel; }
    RecordListModel *jobs() { return &m_jobModel; }
    QString selectedEventId() const { return m_selectedEventId; }
    void setSelectedEventId(const QString &id);
    QVariantMap selectedEvent() const;
    int selectableEventCount() const;
    int statCtv() const { return m_statCtv; }
    int statEvents() const { return m_statEvents; }
    int statAccepted() const { return m_statAccepted; }
    int statPending() const { return m_statPending; }
    int ctvTotal() const { return m_ctvModel.count(); }
    QStringList specialties() const { return m_specialties; }
    RecordListModel *accounts() { return &m_accountModel; }
    int pendingAccountCount() const { return m_pendingAccounts; }
    bool uploadingCover() const { return m_uploadingCover; }
    QVariantList assets() const { return m_equipment.value(QStringLiteral("assets")); }
    QVariantList equipmentEvents() const { return m_equipment.value(QStringLiteral("equipment_events")); }
    QVariantList equipmentReservations() const { return m_equipment.value(QStringLiteral("equipment_reservations")); }
    QVariantList equipmentMoves() const { return m_equipment.value(QStringLiteral("equipment_moves")); }
    QVariantList equipmentChecks() const { return m_equipment.value(QStringLiteral("equipment_checks")); }

    RecordListModel *pendingInvitations() { return &m_pendingModel; }
    RecordListModel *scheduleInvitations() { return &m_scheduleModel; }
    RecordListModel *myInvitations() { return &m_myInvitationModel; }
    RecordListModel *notifications() { return &m_notificationModel; }
    int unreadCount() const { return m_unreadCount; }

    // --- Xác thực ---
    Q_INVOKABLE void login(const QString &email, const QString &password);
    Q_INVOKABLE void logout();
    // Tự đăng ký: tài khoản mới là CTV chưa kích hoạt, chờ quản lý duyệt.
    Q_INVOKABLE void registerAccount(const QVariantMap &form);
    Q_INVOKABLE void changePassword(const QString &current, const QString &next, const QString &confirm);
    Q_INVOKABLE void refreshAll();

    // --- Tra cứu (gọi lại khi `revision` đổi) ---
    Q_INVOKABLE QVariantMap eventById(const QString &id) const;
    Q_INVOKABLE QVariantList invitationsForEvent(const QString &eventId) const;
    Q_INVOKABLE QVariantList inviteCandidates(const QString &eventId) const;
    Q_INVOKABLE QVariantMap myInvitationById(const QString &id) const;
    Q_INVOKABLE void selectAdjacentEvent(int step);

    // --- Thao tác của quản lý ---
    Q_INVOKABLE void saveCtv(const QString &id, const QVariantMap &form);
    Q_INVOKABLE void setCtvActive(const QString &id, bool active);
    // Xóa hẳn một CTV: tài khoản, hồ sơ, ảnh giấy tờ, lời mời. Không khôi phục được.
    Q_INVOKABLE void deleteCtv(const QString &id);
    Q_INVOKABLE void removeCtvLogin(const QString &id); // bỏ quyền đăng nhập, giữ nguyên thông tin CTV
    Q_INVOKABLE void setAccountRole(const QString &id, const QString &role); // "manager" | "ctv"
    // Hồ sơ chi tiết của một CTV (CCCD, thuế, ngân hàng, ảnh giấy tờ). Dữ liệu nhạy cảm nên chỉ tải khi mở xem,
    // không nằm trong dữ liệu tải sẵn. Kết quả trả qua ctvDetailLoaded rồi ctvDocumentReady.
    Q_INVOKABLE void loadCtvDetail(const QString &id);
    // Lưu hồ sơ chi tiết (tạo mới nếu CTV chưa có). form dùng cùng tên trường với ctvDetailLoaded (englishName, idNumber...);
    // chỉ những trường có trong form được ghi, để trống = xóa giá trị.
    Q_INVOKABLE void saveCtvDetail(const QString &id, const QVariantMap &form);
    Q_INVOKABLE void saveEvent(const QString &id, const QVariantMap &form);
    Q_INVOKABLE void cancelEvent(const QString &id);
    Q_INVOKABLE void deleteEvent(const QString &id); // xóa hẳn giải cùng mọi lời mời của nó
    // Vị trí công việc của một giải (trang Công việc). oldName rỗng = thêm mới; khác rỗng = sửa tên / số lượng.
    Q_INVOKABLE void savePosition(const QString &eventId, const QString &oldName, const QString &name, int quantity);
    Q_INVOKABLE void deletePosition(const QString &eventId, const QString &name); // kèm thu hồi lời mời của vị trí đó
    // Ảnh bìa giải: ảnh được thu nhỏ, chuyển sang JPEG rồi tải lên kho ảnh; kết quả báo qua coverUploadFinished.
    Q_INVOKABLE void pickEventCover();                   // mở hộp chọn file của trình duyệt (web) hoặc của Windows
    Q_INVOKABLE void uploadEventCover(const QUrl &file); // tải lên một file ảnh trên máy
    // Ảnh đại diện của CTV: ảnh được cắt vuông, thu nhỏ, chuyển sang JPEG rồi tải lên kho ảnh đại diện; kết quả báo
    // qua avatarUploadFinished. Form CTV lưu đường link vào hồ sơ khi bấm lưu (saveCtv với trường avatarUrl).
    Q_INVOKABLE void pickCtvAvatar();
    Q_INVOKABLE void uploadCtvAvatar(const QUrl &file);
    Q_INVOKABLE void sendInvitations(const QString &eventId, const QVariantList &picks);
    Q_INVOKABLE void removeInvitation(const QString &id);
    // Thiết bị Studio: thêm (id rỗng) hoặc sửa một dòng của bảng assets / equipment_events / equipment_reservations /
    // equipment_moves / equipment_checks. row dùng tên cột của bảng; chuỗi rỗng được ghi thành null. Luật nghiệp vụ
    // (trùng mã, số lượng tồn, phiếu không sửa được...) do máy chủ kiểm tra. Kết quả báo qua actionFinished với
    // action "saveEquipment" / "deleteEquipment".
    Q_INVOKABLE void saveEquipment(const QString &table, const QString &id, const QVariantMap &row, const QString &successMessage);
    Q_INVOKABLE void deleteEquipment(const QString &table, const QString &id, const QString &successMessage);

    // --- Thao tác của CTV ---
    Q_INVOKABLE void respondInvitation(const QString &id, bool accept, const QString &reason);

    // --- Thông báo ---
    Q_INVOKABLE void markNotificationRead(const QString &id);
    Q_INVOKABLE void markAllNotificationsRead();

signals:
    void sessionStateChanged();
    void signingInChanged();
    void authErrorChanged();
    void profileChanged();
    void loadStateChanged();
    void busyChanged();
    void realtimeConnectedChanged();
    void dataChanged();
    void equipmentChanged(); // chỉ phát khi dữ liệu thiết bị thật sự khác lần tải trước
    // Kết quả mọi thao tác ghi: action là tên hàm đã gọi (ví dụ "saveEvent").
    void actionFinished(const QString &action, bool ok, const QString &message);
    void uploadingCoverChanged();
    // url là đường link công khai của ảnh vừa tải lên; form giải lưu nó vào cover_url khi bấm lưu.
    void coverUploadFinished(bool ok, const QString &url, const QString &error);
    void avatarUploadFinished(bool ok, const QString &url, const QString &error);
    // detail rỗng (ok = true) nghĩa là CTV này chưa có hồ sơ chi tiết.
    void ctvDetailLoaded(const QString &id, bool ok, const QVariantMap &detail, const QString &error);
    // side: "front" | "back". url là đường link tạm (hết hạn sau vài phút) tới ảnh CCCD; rỗng nếu không lấy được.
    void ctvDocumentReady(const QString &id, const QString &side, const QString &url);

private:
    struct EventRec {
        QString id, name, category, venue, coverUrl, status;
        QDateTime start, end, deadline;
        QVariantList positions;
        int needed = 0;
    };
    struct InviteRec {
        QString id, eventId, ctvId, position, status, reason;
        QString emailStatus; // trạng thái thư mời: sent | no_email | failed | queued, rỗng = chưa gửi thư nào
        QDateTime sentAt, respondedAt;
    };
    struct Counts {
        int invited = 0, accepted = 0, declined = 0, pending = 0;
    };

    void setSessionState(const QString &state);
    void setAuthError(const QString &error);
    void setBusy(bool busy);
    void enterWithProfile();
    void leaveSession(const QString &message);
    void fetch(bool resetError);
    void finishFetchPart(const QString &error);
    void rebuild();
    void fail(const QString &action, const QString &message);
    void mutate(const QString &action, const QByteArray &method, const QString &path, const QJsonDocument &body,
                const QString &successMessage, bool expectRows = true, std::function<void()> onSuccess = {});
    // Chọn / tải ảnh lên: avatar = true là ảnh đại diện CTV, false là ảnh bìa giải.
    void pickImage(bool avatar);
    void uploadImageFile(const QUrl &file, bool avatar);
    void uploadImageData(const QByteArray &raw, bool avatar);
    void imageUploadFinished(bool avatar, bool ok, const QString &url, const QString &error);
    void removeAvatarFile(const QString &url);

    const EventRec *findEvent(const QString &id) const;
    Counts countsFor(const QString &eventId) const;
    QVariantMap eventToMap(const EventRec &event) const;
    QString conflictText(const QString &ctvId, const EventRec &event, bool acceptedOnly) const;
    bool isUpcoming(const EventRec &event) const;
    static QString statusLabel(const QString &status);
    static QString relativeTime(const QDateTime &when);

    AppConfig m_config;
    SupabaseClient m_client;
    RealtimeClient m_realtime;
    QTimer m_pollTimer;
    QTimer m_debounce;
    int m_pollTick = 0;

    QString m_sessionState = QStringLiteral("signedOut");
    bool m_signingIn = false;
    QString m_authError;
    QVariantMap m_profile;

    bool m_fetching = false;
    bool m_fetchQueued = false;
    bool m_loaded = false;
    bool m_busy = false;
    bool m_uploadingCover = false;
    int m_fetchPending = 0;
    QString m_fetchError;
    QString m_loadError;
    int m_revision = 0;

    QJsonArray m_rawProfiles, m_rawEvents, m_rawInvitations, m_rawNotifications, m_rawInvitationEmails;
    QList<EventRec> m_events;
    QList<InviteRec> m_invites;
    QHash<QString, QVariantMap> m_ctvById;
    QHash<QString, QVariantList> m_equipment; // tên bảng -> các dòng
    bool m_equipmentDirty = false;

    RecordListModel m_eventModel;
    RecordListModel m_ctvModel;
    CtvFilterModel m_ctvFilter;
    RecordListModel m_jobModel;
    RecordListModel m_accountModel;
    RecordListModel m_pendingModel;
    RecordListModel m_scheduleModel;
    RecordListModel m_myInvitationModel;
    RecordListModel m_notificationModel;

    QString m_selectedEventId;
    int m_statCtv = 0, m_statEvents = 0, m_statAccepted = 0, m_statPending = 0;
    int m_unreadCount = 0;
    int m_pendingAccounts = 0;
    QStringList m_specialties;
};
