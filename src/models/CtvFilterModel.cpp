#include "CtvFilterModel.h"

CtvFilterModel::CtvFilterModel(QObject *parent) : QSortFilterProxyModel(parent)
{
    connect(this, &QAbstractItemModel::rowsInserted, this, &CtvFilterModel::countChanged);
    connect(this, &QAbstractItemModel::rowsRemoved, this, &CtvFilterModel::countChanged);
    connect(this, &QAbstractItemModel::modelReset, this, &CtvFilterModel::countChanged);
    connect(this, &QAbstractItemModel::layoutChanged, this, &CtvFilterModel::countChanged);
}

QString CtvFilterModel::fold(const QString &text)
{
    const QString decomposed = text.toLower().normalized(QString::NormalizationForm_D);
    QString out;
    out.reserve(decomposed.size());
    for (const QChar ch : decomposed) {
        if (ch.category() == QChar::Mark_NonSpacing)
            continue;
        out.append(ch == QChar(0x0111) ? QLatin1Char('d') : ch); // đ -> d
    }
    return out;
}

void CtvFilterModel::setSearchText(const QString &text)
{
    if (m_searchText == text)
        return;
    m_searchText = text;
    m_searchFolded = fold(text.trimmed());
    invalidateFilter();
    emit filterChanged();
}

void CtvFilterModel::setSpecialty(const QString &specialty)
{
    if (m_specialty == specialty)
        return;
    m_specialty = specialty;
    invalidateFilter();
    emit filterChanged();
}

void CtvFilterModel::setStatus(const QString &status)
{
    if (m_status == status)
        return;
    m_status = status;
    invalidateFilter();
    emit filterChanged();
}

QVariant CtvFilterModel::sourceValue(int row, const QByteArray &roleName) const
{
    const int role = sourceModel()->roleNames().key(roleName, -1);
    return role < 0 ? QVariant() : sourceModel()->index(row, 0).data(role);
}

bool CtvFilterModel::filterAcceptsRow(int sourceRow, const QModelIndex &) const
{
    if (!m_searchFolded.isEmpty() && !sourceValue(sourceRow, "searchKey").toString().contains(m_searchFolded))
        return false;
    if (!m_specialty.isEmpty()) {
        // Một CTV có thể có nhiều vai trò, lưu dạng "A, B".
        bool found = false;
        const QStringList roles = sourceValue(sourceRow, "specialty").toString().split(QLatin1Char(','));
        for (const QString &role : roles)
            found = found || role.trimmed() == m_specialty;
        if (!found)
            return false;
    }
    if (!m_status.isEmpty() && sourceValue(sourceRow, "statusKey").toString() != m_status)
        return false;
    return true;
}
