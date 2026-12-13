/****************************************************************************
** Generated QML type registration code
**
** WARNING! All changes made in this file will be lost!
*****************************************************************************/

#include <QtQml/qqml.h>
#include <QtQml/qqmlmoduleregistration.h>

#if __has_include(<Backend.h>)
#  include <Backend.h>
#endif
#if __has_include(<CtvFilterModel.h>)
#  include <CtvFilterModel.h>
#endif
#if __has_include(<RecordListModel.h>)
#  include <RecordListModel.h>
#endif


#if !defined(QT_STATIC)
#define Q_QMLTYPE_EXPORT Q_DECL_EXPORT
#else
#define Q_QMLTYPE_EXPORT
#endif
Q_QMLTYPE_EXPORT void qml_register_types_SStudio()
{
    QT_WARNING_PUSH QT_WARNING_DISABLE_DEPRECATED
    qmlRegisterTypesAndRevisions<Backend>("SStudio", 1);
    qmlRegisterTypesAndRevisions<CtvFilterModel>("SStudio", 1);
    qmlRegisterAnonymousType<QAbstractItemModel, 254>("SStudio", 1);
    QMetaType::fromType<QAbstractProxyModel *>().id();
    QMetaType::fromType<QSortFilterProxyModel *>().id();
    qmlRegisterTypesAndRevisions<RecordListModel>("SStudio", 1);
    QT_WARNING_POP
    qmlRegisterModule("SStudio", 1, 0);
}

static const QQmlModuleRegistration sStudioRegistration("SStudio", qml_register_types_SStudio);
