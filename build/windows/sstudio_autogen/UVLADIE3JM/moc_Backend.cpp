/****************************************************************************
** Meta object code from reading C++ file 'Backend.h'
**
** Created by: The Qt Meta Object Compiler version 68 (Qt 6.8.3)
**
** WARNING! All changes made in this file will be lost!
*****************************************************************************/

#include "../../../../src/Backend.h"
#include <QtNetwork/QSslError>
#include <QtCore/qmetatype.h>

#include <QtCore/qtmochelpers.h>

#include <memory>


#include <QtCore/qxptype_traits.h>
#if !defined(Q_MOC_OUTPUT_REVISION)
#error "The header file 'Backend.h' doesn't include <QObject>."
#elif Q_MOC_OUTPUT_REVISION != 68
#error "This file was generated using the moc from 6.8.3. It"
#error "cannot be used with the include files from this version of Qt."
#error "(The moc has changed too much.)"
#endif

#ifndef Q_CONSTINIT
#define Q_CONSTINIT
#endif

QT_WARNING_PUSH
QT_WARNING_DISABLE_DEPRECATED
QT_WARNING_DISABLE_GCC("-Wuseless-cast")
namespace {
struct qt_meta_tag_ZN7BackendE_t {};
} // unnamed namespace


#ifdef QT_MOC_HAS_STRINGDATA
static constexpr auto qt_meta_stringdata_ZN7BackendE = QtMocHelpers::stringData(
    "Backend",
    "QML.Element",
    "auto",
    "QML.Singleton",
    "true",
    "sessionStateChanged",
    "",
    "signingInChanged",
    "authErrorChanged",
    "profileChanged",
    "loadStateChanged",
    "busyChanged",
    "realtimeConnectedChanged",
    "dataChanged",
    "equipmentChanged",
    "actionFinished",
    "action",
    "ok",
    "message",
    "uploadingCoverChanged",
    "coverUploadFinished",
    "url",
    "error",
    "avatarUploadFinished",
    "ctvDetailLoaded",
    "id",
    "QVariantMap",
    "detail",
    "ctvDocumentReady",
    "side",
    "login",
    "email",
    "password",
    "logout",
    "registerAccount",
    "form",
    "changePassword",
    "current",
    "next",
    "confirm",
    "refreshAll",
    "eventById",
    "invitationsForEvent",
    "QVariantList",
    "eventId",
    "inviteCandidates",
    "myInvitationById",
    "selectAdjacentEvent",
    "step",
    "saveCtv",
    "setCtvActive",
    "active",
    "deleteCtv",
    "removeCtvLogin",
    "setAccountRole",
    "role",
    "loadCtvDetail",
    "saveCtvDetail",
    "saveEvent",
    "cancelEvent",
    "deleteEvent",
    "savePosition",
    "oldName",
    "name",
    "quantity",
    "deletePosition",
    "pickEventCover",
    "uploadEventCover",
    "file",
    "pickCtvAvatar",
    "uploadCtvAvatar",
    "sendInvitations",
    "picks",
    "removeInvitation",
    "saveEquipment",
    "table",
    "row",
    "successMessage",
    "deleteEquipment",
    "respondInvitation",
    "accept",
    "reason",
    "markNotificationRead",
    "markAllNotificationsRead",
    "configured",
    "backendHost",
    "configSource",
    "sessionState",
    "signingIn",
    "authError",
    "profile",
    "isManager",
    "loading",
    "loaded",
    "refreshing",
    "loadError",
    "busy",
    "realtimeConnected",
    "revision",
    "events",
    "RecordListModel*",
    "ctvs",
    "CtvFilterModel*",
    "allCtvs",
    "jobs",
    "selectedEventId",
    "selectedEvent",
    "selectableEventCount",
    "statCtv",
    "statEvents",
    "statAccepted",
    "statPending",
    "ctvTotal",
    "specialties",
    "accounts",
    "pendingAccountCount",
    "uploadingCover",
    "assets",
    "equipmentEvents",
    "equipmentReservations",
    "equipmentMoves",
    "equipmentChecks",
    "pendingInvitations",
    "scheduleInvitations",
    "myInvitations",
    "notifications",
    "unreadCount"
);
#else  // !QT_MOC_HAS_STRINGDATA
#error "qtmochelpers.h not found or too old."
#endif // !QT_MOC_HAS_STRINGDATA

Q_CONSTINIT static const uint qt_meta_data_ZN7BackendE[] = {

 // content:
      12,       // revision
       0,       // classname
       2,   14, // classinfo
      48,   18, // methods
      41,  482, // properties
       0,    0, // enums/sets
       0,    0, // constructors
       0,       // flags
      15,       // signalCount

 // classinfo: key, value
       1,    2,
       3,    4,

 // signals: name, argc, parameters, tag, flags, initial metatype offsets
       5,    0,  306,    6, 0x06,   42 /* Public */,
       7,    0,  307,    6, 0x06,   43 /* Public */,
       8,    0,  308,    6, 0x06,   44 /* Public */,
       9,    0,  309,    6, 0x06,   45 /* Public */,
      10,    0,  310,    6, 0x06,   46 /* Public */,
      11,    0,  311,    6, 0x06,   47 /* Public */,
      12,    0,  312,    6, 0x06,   48 /* Public */,
      13,    0,  313,    6, 0x06,   49 /* Public */,
      14,    0,  314,    6, 0x06,   50 /* Public */,
      15,    3,  315,    6, 0x06,   51 /* Public */,
      19,    0,  322,    6, 0x06,   55 /* Public */,
      20,    3,  323,    6, 0x06,   56 /* Public */,
      23,    3,  330,    6, 0x06,   60 /* Public */,
      24,    4,  337,    6, 0x06,   64 /* Public */,
      28,    3,  346,    6, 0x06,   69 /* Public */,

 // methods: name, argc, parameters, tag, flags, initial metatype offsets
      30,    2,  353,    6, 0x02,   73 /* Public */,
      33,    0,  358,    6, 0x02,   76 /* Public */,
      34,    1,  359,    6, 0x02,   77 /* Public */,
      36,    3,  362,    6, 0x02,   79 /* Public */,
      40,    0,  369,    6, 0x02,   83 /* Public */,
      41,    1,  370,    6, 0x102,   84 /* Public | MethodIsConst  */,
      42,    1,  373,    6, 0x102,   86 /* Public | MethodIsConst  */,
      45,    1,  376,    6, 0x102,   88 /* Public | MethodIsConst  */,
      46,    1,  379,    6, 0x102,   90 /* Public | MethodIsConst  */,
      47,    1,  382,    6, 0x02,   92 /* Public */,
      49,    2,  385,    6, 0x02,   94 /* Public */,
      50,    2,  390,    6, 0x02,   97 /* Public */,
      52,    1,  395,    6, 0x02,  100 /* Public */,
      53,    1,  398,    6, 0x02,  102 /* Public */,
      54,    2,  401,    6, 0x02,  104 /* Public */,
      56,    1,  406,    6, 0x02,  107 /* Public */,
      57,    2,  409,    6, 0x02,  109 /* Public */,
      58,    2,  414,    6, 0x02,  112 /* Public */,
      59,    1,  419,    6, 0x02,  115 /* Public */,
      60,    1,  422,    6, 0x02,  117 /* Public */,
      61,    4,  425,    6, 0x02,  119 /* Public */,
      65,    2,  434,    6, 0x02,  124 /* Public */,
      66,    0,  439,    6, 0x02,  127 /* Public */,
      67,    1,  440,    6, 0x02,  128 /* Public */,
      69,    0,  443,    6, 0x02,  130 /* Public */,
      70,    1,  444,    6, 0x02,  131 /* Public */,
      71,    2,  447,    6, 0x02,  133 /* Public */,
      73,    1,  452,    6, 0x02,  136 /* Public */,
      74,    4,  455,    6, 0x02,  138 /* Public */,
      78,    3,  464,    6, 0x02,  143 /* Public */,
      79,    3,  471,    6, 0x02,  147 /* Public */,
      82,    1,  478,    6, 0x02,  151 /* Public */,
      83,    0,  481,    6, 0x02,  153 /* Public */,

 // signals: parameters
    QMetaType::Void,
    QMetaType::Void,
    QMetaType::Void,
    QMetaType::Void,
    QMetaType::Void,
    QMetaType::Void,
    QMetaType::Void,
    QMetaType::Void,
    QMetaType::Void,
    QMetaType::Void, QMetaType::QString, QMetaType::Bool, QMetaType::QString,   16,   17,   18,
    QMetaType::Void,
    QMetaType::Void, QMetaType::Bool, QMetaType::QString, QMetaType::QString,   17,   21,   22,
    QMetaType::Void, QMetaType::Bool, QMetaType::QString, QMetaType::QString,   17,   21,   22,
    QMetaType::Void, QMetaType::QString, QMetaType::Bool, 0x80000000 | 26, QMetaType::QString,   25,   17,   27,   22,
    QMetaType::Void, QMetaType::QString, QMetaType::QString, QMetaType::QString,   25,   29,   21,

 // methods: parameters
    QMetaType::Void, QMetaType::QString, QMetaType::QString,   31,   32,
    QMetaType::Void,
    QMetaType::Void, 0x80000000 | 26,   35,
    QMetaType::Void, QMetaType::QString, QMetaType::QString, QMetaType::QString,   37,   38,   39,
    QMetaType::Void,
    0x80000000 | 26, QMetaType::QString,   25,
    0x80000000 | 43, QMetaType::QString,   44,
    0x80000000 | 43, QMetaType::QString,   44,
    0x80000000 | 26, QMetaType::QString,   25,
    QMetaType::Void, QMetaType::Int,   48,
    QMetaType::Void, QMetaType::QString, 0x80000000 | 26,   25,   35,
    QMetaType::Void, QMetaType::QString, QMetaType::Bool,   25,   51,
    QMetaType::Void, QMetaType::QString,   25,
    QMetaType::Void, QMetaType::QString,   25,
    QMetaType::Void, QMetaType::QString, QMetaType::QString,   25,   55,
    QMetaType::Void, QMetaType::QString,   25,
    QMetaType::Void, QMetaType::QString, 0x80000000 | 26,   25,   35,
    QMetaType::Void, QMetaType::QString, 0x80000000 | 26,   25,   35,
    QMetaType::Void, QMetaType::QString,   25,
    QMetaType::Void, QMetaType::QString,   25,
    QMetaType::Void, QMetaType::QString, QMetaType::QString, QMetaType::QString, QMetaType::Int,   44,   62,   63,   64,
    QMetaType::Void, QMetaType::QString, QMetaType::QString,   44,   63,
    QMetaType::Void,
    QMetaType::Void, QMetaType::QUrl,   68,
    QMetaType::Void,
    QMetaType::Void, QMetaType::QUrl,   68,
    QMetaType::Void, QMetaType::QString, 0x80000000 | 43,   44,   72,
    QMetaType::Void, QMetaType::QString,   25,
    QMetaType::Void, QMetaType::QString, QMetaType::QString, 0x80000000 | 26, QMetaType::QString,   75,   25,   76,   77,
    QMetaType::Void, QMetaType::QString, QMetaType::QString, QMetaType::QString,   75,   25,   77,
    QMetaType::Void, QMetaType::QString, QMetaType::Bool, QMetaType::QString,   25,   80,   81,
    QMetaType::Void, QMetaType::QString,   25,
    QMetaType::Void,

 // properties: name, type, flags, notifyId, revision
      84, QMetaType::Bool, 0x00015401, uint(-1), 0,
      85, QMetaType::QString, 0x00015401, uint(-1), 0,
      86, QMetaType::QString, 0x00015401, uint(-1), 0,
      87, QMetaType::QString, 0x00015001, uint(0), 0,
      88, QMetaType::Bool, 0x00015001, uint(1), 0,
      89, QMetaType::QString, 0x00015001, uint(2), 0,
      90, 0x80000000 | 26, 0x00015009, uint(3), 0,
      91, QMetaType::Bool, 0x00015001, uint(3), 0,
      92, QMetaType::Bool, 0x00015001, uint(4), 0,
      93, QMetaType::Bool, 0x00015001, uint(4), 0,
      94, QMetaType::Bool, 0x00015001, uint(4), 0,
      95, QMetaType::QString, 0x00015001, uint(4), 0,
      96, QMetaType::Bool, 0x00015001, uint(5), 0,
      97, QMetaType::Bool, 0x00015001, uint(6), 0,
      98, QMetaType::Int, 0x00015001, uint(7), 0,
      99, 0x80000000 | 100, 0x00015409, uint(-1), 0,
     101, 0x80000000 | 102, 0x00015409, uint(-1), 0,
     103, 0x80000000 | 100, 0x00015409, uint(-1), 0,
     104, 0x80000000 | 100, 0x00015409, uint(-1), 0,
     105, QMetaType::QString, 0x00015103, uint(7), 0,
     106, 0x80000000 | 26, 0x00015009, uint(7), 0,
     107, QMetaType::Int, 0x00015001, uint(7), 0,
     108, QMetaType::Int, 0x00015001, uint(7), 0,
     109, QMetaType::Int, 0x00015001, uint(7), 0,
     110, QMetaType::Int, 0x00015001, uint(7), 0,
     111, QMetaType::Int, 0x00015001, uint(7), 0,
     112, QMetaType::Int, 0x00015001, uint(7), 0,
     113, QMetaType::QStringList, 0x00015001, uint(7), 0,
     114, 0x80000000 | 100, 0x00015409, uint(-1), 0,
     115, QMetaType::Int, 0x00015001, uint(7), 0,
     116, QMetaType::Bool, 0x00015001, uint(10), 0,
     117, 0x80000000 | 43, 0x00015009, uint(8), 0,
     118, 0x80000000 | 43, 0x00015009, uint(8), 0,
     119, 0x80000000 | 43, 0x00015009, uint(8), 0,
     120, 0x80000000 | 43, 0x00015009, uint(8), 0,
     121, 0x80000000 | 43, 0x00015009, uint(8), 0,
     122, 0x80000000 | 100, 0x00015409, uint(-1), 0,
     123, 0x80000000 | 100, 0x00015409, uint(-1), 0,
     124, 0x80000000 | 100, 0x00015409, uint(-1), 0,
     125, 0x80000000 | 100, 0x00015409, uint(-1), 0,
     126, QMetaType::Int, 0x00015001, uint(7), 0,

       0        // eod
};

Q_CONSTINIT const QMetaObject Backend::staticMetaObject = { {
    QMetaObject::SuperData::link<QObject::staticMetaObject>(),
    qt_meta_stringdata_ZN7BackendE.offsetsAndSizes,
    qt_meta_data_ZN7BackendE,
    qt_static_metacall,
    nullptr,
    qt_metaTypeArray<
        // property 'configured'
        bool,
        // property 'backendHost'
        QString,
        // property 'configSource'
        QString,
        // property 'sessionState'
        QString,
        // property 'signingIn'
        bool,
        // property 'authError'
        QString,
        // property 'profile'
        QVariantMap,
        // property 'isManager'
        bool,
        // property 'loading'
        bool,
        // property 'loaded'
        bool,
        // property 'refreshing'
        bool,
        // property 'loadError'
        QString,
        // property 'busy'
        bool,
        // property 'realtimeConnected'
        bool,
        // property 'revision'
        int,
        // property 'events'
        RecordListModel*,
        // property 'ctvs'
        CtvFilterModel*,
        // property 'allCtvs'
        RecordListModel*,
        // property 'jobs'
        RecordListModel*,
        // property 'selectedEventId'
        QString,
        // property 'selectedEvent'
        QVariantMap,
        // property 'selectableEventCount'
        int,
        // property 'statCtv'
        int,
        // property 'statEvents'
        int,
        // property 'statAccepted'
        int,
        // property 'statPending'
        int,
        // property 'ctvTotal'
        int,
        // property 'specialties'
        QStringList,
        // property 'accounts'
        RecordListModel*,
        // property 'pendingAccountCount'
        int,
        // property 'uploadingCover'
        bool,
        // property 'assets'
        QVariantList,
        // property 'equipmentEvents'
        QVariantList,
        // property 'equipmentReservations'
        QVariantList,
        // property 'equipmentMoves'
        QVariantList,
        // property 'equipmentChecks'
        QVariantList,
        // property 'pendingInvitations'
        RecordListModel*,
        // property 'scheduleInvitations'
        RecordListModel*,
        // property 'myInvitations'
        RecordListModel*,
        // property 'notifications'
        RecordListModel*,
        // property 'unreadCount'
        int,
        // Q_OBJECT / Q_GADGET
        Backend,
        // method 'sessionStateChanged'
        void,
        // method 'signingInChanged'
        void,
        // method 'authErrorChanged'
        void,
        // method 'profileChanged'
        void,
        // method 'loadStateChanged'
        void,
        // method 'busyChanged'
        void,
        // method 'realtimeConnectedChanged'
        void,
        // method 'dataChanged'
        void,
        // method 'equipmentChanged'
        void,
        // method 'actionFinished'
        void,
        const QString &,
        bool,
        const QString &,
        // method 'uploadingCoverChanged'
        void,
        // method 'coverUploadFinished'
        void,
        bool,
        const QString &,
        const QString &,
        // method 'avatarUploadFinished'
        void,
        bool,
        const QString &,
        const QString &,
        // method 'ctvDetailLoaded'
        void,
        const QString &,
        bool,
        const QVariantMap &,
        const QString &,
        // method 'ctvDocumentReady'
        void,
        const QString &,
        const QString &,
        const QString &,
        // method 'login'
        void,
        const QString &,
        const QString &,
        // method 'logout'
        void,
        // method 'registerAccount'
        void,
        const QVariantMap &,
        // method 'changePassword'
        void,
        const QString &,
        const QString &,
        const QString &,
        // method 'refreshAll'
        void,
        // method 'eventById'
        QVariantMap,
        const QString &,
        // method 'invitationsForEvent'
        QVariantList,
        const QString &,
        // method 'inviteCandidates'
        QVariantList,
        const QString &,
        // method 'myInvitationById'
        QVariantMap,
        const QString &,
        // method 'selectAdjacentEvent'
        void,
        int,
        // method 'saveCtv'
        void,
        const QString &,
        const QVariantMap &,
        // method 'setCtvActive'
        void,
        const QString &,
        bool,
        // method 'deleteCtv'
        void,
        const QString &,
        // method 'removeCtvLogin'
        void,
        const QString &,
        // method 'setAccountRole'
        void,
        const QString &,
        const QString &,
        // method 'loadCtvDetail'
        void,
        const QString &,
        // method 'saveCtvDetail'
        void,
        const QString &,
        const QVariantMap &,
        // method 'saveEvent'
        void,
        const QString &,
        const QVariantMap &,
        // method 'cancelEvent'
        void,
        const QString &,
        // method 'deleteEvent'
        void,
        const QString &,
        // method 'savePosition'
        void,
        const QString &,
        const QString &,
        const QString &,
        int,
        // method 'deletePosition'
        void,
        const QString &,
        const QString &,
        // method 'pickEventCover'
        void,
        // method 'uploadEventCover'
        void,
        const QUrl &,
        // method 'pickCtvAvatar'
        void,
        // method 'uploadCtvAvatar'
        void,
        const QUrl &,
        // method 'sendInvitations'
        void,
        const QString &,
        const QVariantList &,
        // method 'removeInvitation'
        void,
        const QString &,
        // method 'saveEquipment'
        void,
        const QString &,
        const QString &,
        const QVariantMap &,
        const QString &,
        // method 'deleteEquipment'
        void,
        const QString &,
        const QString &,
        const QString &,
        // method 'respondInvitation'
        void,
        const QString &,
        bool,
        const QString &,
        // method 'markNotificationRead'
        void,
        const QString &,
        // method 'markAllNotificationsRead'
        void
    >,
    nullptr
} };

void Backend::qt_static_metacall(QObject *_o, QMetaObject::Call _c, int _id, void **_a)
{
    auto *_t = static_cast<Backend *>(_o);
    if (_c == QMetaObject::InvokeMetaMethod) {
        switch (_id) {
        case 0: _t->sessionStateChanged(); break;
        case 1: _t->signingInChanged(); break;
        case 2: _t->authErrorChanged(); break;
        case 3: _t->profileChanged(); break;
        case 4: _t->loadStateChanged(); break;
        case 5: _t->busyChanged(); break;
        case 6: _t->realtimeConnectedChanged(); break;
        case 7: _t->dataChanged(); break;
        case 8: _t->equipmentChanged(); break;
        case 9: _t->actionFinished((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<bool>>(_a[2])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[3]))); break;
        case 10: _t->uploadingCoverChanged(); break;
        case 11: _t->coverUploadFinished((*reinterpret_cast< std::add_pointer_t<bool>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[2])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[3]))); break;
        case 12: _t->avatarUploadFinished((*reinterpret_cast< std::add_pointer_t<bool>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[2])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[3]))); break;
        case 13: _t->ctvDetailLoaded((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<bool>>(_a[2])),(*reinterpret_cast< std::add_pointer_t<QVariantMap>>(_a[3])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[4]))); break;
        case 14: _t->ctvDocumentReady((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[2])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[3]))); break;
        case 15: _t->login((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[2]))); break;
        case 16: _t->logout(); break;
        case 17: _t->registerAccount((*reinterpret_cast< std::add_pointer_t<QVariantMap>>(_a[1]))); break;
        case 18: _t->changePassword((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[2])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[3]))); break;
        case 19: _t->refreshAll(); break;
        case 20: { QVariantMap _r = _t->eventById((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])));
            if (_a[0]) *reinterpret_cast< QVariantMap*>(_a[0]) = std::move(_r); }  break;
        case 21: { QVariantList _r = _t->invitationsForEvent((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])));
            if (_a[0]) *reinterpret_cast< QVariantList*>(_a[0]) = std::move(_r); }  break;
        case 22: { QVariantList _r = _t->inviteCandidates((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])));
            if (_a[0]) *reinterpret_cast< QVariantList*>(_a[0]) = std::move(_r); }  break;
        case 23: { QVariantMap _r = _t->myInvitationById((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])));
            if (_a[0]) *reinterpret_cast< QVariantMap*>(_a[0]) = std::move(_r); }  break;
        case 24: _t->selectAdjacentEvent((*reinterpret_cast< std::add_pointer_t<int>>(_a[1]))); break;
        case 25: _t->saveCtv((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QVariantMap>>(_a[2]))); break;
        case 26: _t->setCtvActive((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<bool>>(_a[2]))); break;
        case 27: _t->deleteCtv((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1]))); break;
        case 28: _t->removeCtvLogin((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1]))); break;
        case 29: _t->setAccountRole((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[2]))); break;
        case 30: _t->loadCtvDetail((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1]))); break;
        case 31: _t->saveCtvDetail((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QVariantMap>>(_a[2]))); break;
        case 32: _t->saveEvent((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QVariantMap>>(_a[2]))); break;
        case 33: _t->cancelEvent((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1]))); break;
        case 34: _t->deleteEvent((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1]))); break;
        case 35: _t->savePosition((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[2])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[3])),(*reinterpret_cast< std::add_pointer_t<int>>(_a[4]))); break;
        case 36: _t->deletePosition((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[2]))); break;
        case 37: _t->pickEventCover(); break;
        case 38: _t->uploadEventCover((*reinterpret_cast< std::add_pointer_t<QUrl>>(_a[1]))); break;
        case 39: _t->pickCtvAvatar(); break;
        case 40: _t->uploadCtvAvatar((*reinterpret_cast< std::add_pointer_t<QUrl>>(_a[1]))); break;
        case 41: _t->sendInvitations((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QVariantList>>(_a[2]))); break;
        case 42: _t->removeInvitation((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1]))); break;
        case 43: _t->saveEquipment((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[2])),(*reinterpret_cast< std::add_pointer_t<QVariantMap>>(_a[3])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[4]))); break;
        case 44: _t->deleteEquipment((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[2])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[3]))); break;
        case 45: _t->respondInvitation((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1])),(*reinterpret_cast< std::add_pointer_t<bool>>(_a[2])),(*reinterpret_cast< std::add_pointer_t<QString>>(_a[3]))); break;
        case 46: _t->markNotificationRead((*reinterpret_cast< std::add_pointer_t<QString>>(_a[1]))); break;
        case 47: _t->markAllNotificationsRead(); break;
        default: ;
        }
    }
    if (_c == QMetaObject::IndexOfMethod) {
        int *result = reinterpret_cast<int *>(_a[0]);
        {
            using _q_method_type = void (Backend::*)();
            if (_q_method_type _q_method = &Backend::sessionStateChanged; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 0;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)();
            if (_q_method_type _q_method = &Backend::signingInChanged; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 1;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)();
            if (_q_method_type _q_method = &Backend::authErrorChanged; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 2;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)();
            if (_q_method_type _q_method = &Backend::profileChanged; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 3;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)();
            if (_q_method_type _q_method = &Backend::loadStateChanged; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 4;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)();
            if (_q_method_type _q_method = &Backend::busyChanged; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 5;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)();
            if (_q_method_type _q_method = &Backend::realtimeConnectedChanged; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 6;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)();
            if (_q_method_type _q_method = &Backend::dataChanged; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 7;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)();
            if (_q_method_type _q_method = &Backend::equipmentChanged; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 8;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)(const QString & , bool , const QString & );
            if (_q_method_type _q_method = &Backend::actionFinished; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 9;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)();
            if (_q_method_type _q_method = &Backend::uploadingCoverChanged; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 10;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)(bool , const QString & , const QString & );
            if (_q_method_type _q_method = &Backend::coverUploadFinished; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 11;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)(bool , const QString & , const QString & );
            if (_q_method_type _q_method = &Backend::avatarUploadFinished; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 12;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)(const QString & , bool , const QVariantMap & , const QString & );
            if (_q_method_type _q_method = &Backend::ctvDetailLoaded; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 13;
                return;
            }
        }
        {
            using _q_method_type = void (Backend::*)(const QString & , const QString & , const QString & );
            if (_q_method_type _q_method = &Backend::ctvDocumentReady; *reinterpret_cast<_q_method_type *>(_a[1]) == _q_method) {
                *result = 14;
                return;
            }
        }
    }
    if (_c == QMetaObject::RegisterPropertyMetaType) {
        switch (_id) {
        default: *reinterpret_cast<int*>(_a[0]) = -1; break;
        case 16:
            *reinterpret_cast<int*>(_a[0]) = qRegisterMetaType< CtvFilterModel* >(); break;
        case 39:
        case 38:
        case 37:
        case 36:
        case 28:
        case 18:
        case 17:
        case 15:
            *reinterpret_cast<int*>(_a[0]) = qRegisterMetaType< RecordListModel* >(); break;
        }
    }
    if (_c == QMetaObject::ReadProperty) {
        void *_v = _a[0];
        switch (_id) {
        case 0: *reinterpret_cast< bool*>(_v) = _t->configured(); break;
        case 1: *reinterpret_cast< QString*>(_v) = _t->backendHost(); break;
        case 2: *reinterpret_cast< QString*>(_v) = _t->configSource(); break;
        case 3: *reinterpret_cast< QString*>(_v) = _t->sessionState(); break;
        case 4: *reinterpret_cast< bool*>(_v) = _t->signingIn(); break;
        case 5: *reinterpret_cast< QString*>(_v) = _t->authError(); break;
        case 6: *reinterpret_cast< QVariantMap*>(_v) = _t->profile(); break;
        case 7: *reinterpret_cast< bool*>(_v) = _t->isManager(); break;
        case 8: *reinterpret_cast< bool*>(_v) = _t->loading(); break;
        case 9: *reinterpret_cast< bool*>(_v) = _t->loaded(); break;
        case 10: *reinterpret_cast< bool*>(_v) = _t->refreshing(); break;
        case 11: *reinterpret_cast< QString*>(_v) = _t->loadError(); break;
        case 12: *reinterpret_cast< bool*>(_v) = _t->busy(); break;
        case 13: *reinterpret_cast< bool*>(_v) = _t->realtimeConnected(); break;
        case 14: *reinterpret_cast< int*>(_v) = _t->revision(); break;
        case 15: *reinterpret_cast< RecordListModel**>(_v) = _t->events(); break;
        case 16: *reinterpret_cast< CtvFilterModel**>(_v) = _t->ctvs(); break;
        case 17: *reinterpret_cast< RecordListModel**>(_v) = _t->allCtvs(); break;
        case 18: *reinterpret_cast< RecordListModel**>(_v) = _t->jobs(); break;
        case 19: *reinterpret_cast< QString*>(_v) = _t->selectedEventId(); break;
        case 20: *reinterpret_cast< QVariantMap*>(_v) = _t->selectedEvent(); break;
        case 21: *reinterpret_cast< int*>(_v) = _t->selectableEventCount(); break;
        case 22: *reinterpret_cast< int*>(_v) = _t->statCtv(); break;
        case 23: *reinterpret_cast< int*>(_v) = _t->statEvents(); break;
        case 24: *reinterpret_cast< int*>(_v) = _t->statAccepted(); break;
        case 25: *reinterpret_cast< int*>(_v) = _t->statPending(); break;
        case 26: *reinterpret_cast< int*>(_v) = _t->ctvTotal(); break;
        case 27: *reinterpret_cast< QStringList*>(_v) = _t->specialties(); break;
        case 28: *reinterpret_cast< RecordListModel**>(_v) = _t->accounts(); break;
        case 29: *reinterpret_cast< int*>(_v) = _t->pendingAccountCount(); break;
        case 30: *reinterpret_cast< bool*>(_v) = _t->uploadingCover(); break;
        case 31: *reinterpret_cast< QVariantList*>(_v) = _t->assets(); break;
        case 32: *reinterpret_cast< QVariantList*>(_v) = _t->equipmentEvents(); break;
        case 33: *reinterpret_cast< QVariantList*>(_v) = _t->equipmentReservations(); break;
        case 34: *reinterpret_cast< QVariantList*>(_v) = _t->equipmentMoves(); break;
        case 35: *reinterpret_cast< QVariantList*>(_v) = _t->equipmentChecks(); break;
        case 36: *reinterpret_cast< RecordListModel**>(_v) = _t->pendingInvitations(); break;
        case 37: *reinterpret_cast< RecordListModel**>(_v) = _t->scheduleInvitations(); break;
        case 38: *reinterpret_cast< RecordListModel**>(_v) = _t->myInvitations(); break;
        case 39: *reinterpret_cast< RecordListModel**>(_v) = _t->notifications(); break;
        case 40: *reinterpret_cast< int*>(_v) = _t->unreadCount(); break;
        default: break;
        }
    }
    if (_c == QMetaObject::WriteProperty) {
        void *_v = _a[0];
        switch (_id) {
        case 19: _t->setSelectedEventId(*reinterpret_cast< QString*>(_v)); break;
        default: break;
        }
    }
}

const QMetaObject *Backend::metaObject() const
{
    return QObject::d_ptr->metaObject ? QObject::d_ptr->dynamicMetaObject() : &staticMetaObject;
}

void *Backend::qt_metacast(const char *_clname)
{
    if (!_clname) return nullptr;
    if (!strcmp(_clname, qt_meta_stringdata_ZN7BackendE.stringdata0))
        return static_cast<void*>(this);
    return QObject::qt_metacast(_clname);
}

int Backend::qt_metacall(QMetaObject::Call _c, int _id, void **_a)
{
    _id = QObject::qt_metacall(_c, _id, _a);
    if (_id < 0)
        return _id;
    if (_c == QMetaObject::InvokeMetaMethod) {
        if (_id < 48)
            qt_static_metacall(this, _c, _id, _a);
        _id -= 48;
    }
    if (_c == QMetaObject::RegisterMethodArgumentMetaType) {
        if (_id < 48)
            *reinterpret_cast<QMetaType *>(_a[0]) = QMetaType();
        _id -= 48;
    }
    if (_c == QMetaObject::ReadProperty || _c == QMetaObject::WriteProperty
            || _c == QMetaObject::ResetProperty || _c == QMetaObject::BindableProperty
            || _c == QMetaObject::RegisterPropertyMetaType) {
        qt_static_metacall(this, _c, _id, _a);
        _id -= 41;
    }
    return _id;
}

// SIGNAL 0
void Backend::sessionStateChanged()
{
    QMetaObject::activate(this, &staticMetaObject, 0, nullptr);
}

// SIGNAL 1
void Backend::signingInChanged()
{
    QMetaObject::activate(this, &staticMetaObject, 1, nullptr);
}

// SIGNAL 2
void Backend::authErrorChanged()
{
    QMetaObject::activate(this, &staticMetaObject, 2, nullptr);
}

// SIGNAL 3
void Backend::profileChanged()
{
    QMetaObject::activate(this, &staticMetaObject, 3, nullptr);
}

// SIGNAL 4
void Backend::loadStateChanged()
{
    QMetaObject::activate(this, &staticMetaObject, 4, nullptr);
}

// SIGNAL 5
void Backend::busyChanged()
{
    QMetaObject::activate(this, &staticMetaObject, 5, nullptr);
}

// SIGNAL 6
void Backend::realtimeConnectedChanged()
{
    QMetaObject::activate(this, &staticMetaObject, 6, nullptr);
}

// SIGNAL 7
void Backend::dataChanged()
{
    QMetaObject::activate(this, &staticMetaObject, 7, nullptr);
}

// SIGNAL 8
void Backend::equipmentChanged()
{
    QMetaObject::activate(this, &staticMetaObject, 8, nullptr);
}

// SIGNAL 9
void Backend::actionFinished(const QString & _t1, bool _t2, const QString & _t3)
{
    void *_a[] = { nullptr, const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t1))), const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t2))), const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t3))) };
    QMetaObject::activate(this, &staticMetaObject, 9, _a);
}

// SIGNAL 10
void Backend::uploadingCoverChanged()
{
    QMetaObject::activate(this, &staticMetaObject, 10, nullptr);
}

// SIGNAL 11
void Backend::coverUploadFinished(bool _t1, const QString & _t2, const QString & _t3)
{
    void *_a[] = { nullptr, const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t1))), const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t2))), const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t3))) };
    QMetaObject::activate(this, &staticMetaObject, 11, _a);
}

// SIGNAL 12
void Backend::avatarUploadFinished(bool _t1, const QString & _t2, const QString & _t3)
{
    void *_a[] = { nullptr, const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t1))), const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t2))), const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t3))) };
    QMetaObject::activate(this, &staticMetaObject, 12, _a);
}

// SIGNAL 13
void Backend::ctvDetailLoaded(const QString & _t1, bool _t2, const QVariantMap & _t3, const QString & _t4)
{
    void *_a[] = { nullptr, const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t1))), const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t2))), const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t3))), const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t4))) };
    QMetaObject::activate(this, &staticMetaObject, 13, _a);
}

// SIGNAL 14
void Backend::ctvDocumentReady(const QString & _t1, const QString & _t2, const QString & _t3)
{
    void *_a[] = { nullptr, const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t1))), const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t2))), const_cast<void*>(reinterpret_cast<const void*>(std::addressof(_t3))) };
    QMetaObject::activate(this, &staticMetaObject, 14, _a);
}
QT_WARNING_POP
