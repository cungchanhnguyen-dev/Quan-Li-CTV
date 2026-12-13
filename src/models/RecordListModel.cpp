#include "RecordListModel.h"

RecordListModel::RecordListModel(const QStringList &keys, QObject *parent)
    : QAbstractListModel(parent), m_keys(keys)
{
}

int RecordListModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_rows.size();
}

QVariant RecordListModel::data(const QModelIndex &index, int role) const
{
    const int key = role - Qt::UserRole;
    if (!index.isValid() || index.row() >= m_rows.size() || key < 0 || key >= m_keys.size())
        return {};
    return m_rows.at(index.row()).value(m_keys.at(key));
}

QHash<int, QByteArray> RecordListModel::roleNames() const
{
    QHash<int, QByteArray> names;
    for (int i = 0; i < m_keys.size(); ++i)
        names.insert(Qt::UserRole + i, m_keys.at(i).toUtf8());
    return names;
}

void RecordListModel::setRows(const QList<QVariantMap> &rows)
{
    bool sameIds = rows.size() == m_rows.size();
    for (int i = 0; sameIds && i < rows.size(); ++i)
        sameIds = rows.at(i).value(QStringLiteral("id")) == m_rows.at(i).value(QStringLiteral("id"));

    if (sameIds) {
        m_rows = rows;
        if (!m_rows.isEmpty())
            emit dataChanged(index(0), index(m_rows.size() - 1));
        return;
    }
    beginResetModel();
    m_rows = rows;
    endResetModel();
    emit countChanged();
}

QVariantMap RecordListModel::get(int row) const
{
    return row >= 0 && row < m_rows.size() ? m_rows.at(row) : QVariantMap();
}
