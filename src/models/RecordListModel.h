#pragma once

#include <QAbstractListModel>
#include <QQmlEngine>
#include <QVariantMap>

// Model danh sách đơn giản: mỗi dòng là một QVariantMap, tên role lấy từ danh sách khóa cố định.
class RecordListModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ANONYMOUS
    Q_PROPERTY(int count READ count NOTIFY countChanged)
public:
    explicit RecordListModel(const QStringList &keys, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int count() const { return m_rows.size(); }
    const QList<QVariantMap> &rows() const { return m_rows; }
    // Giữ nguyên vị trí cuộn khi danh sách id không đổi (chỉ phát dataChanged).
    void setRows(const QList<QVariantMap> &rows);

    Q_INVOKABLE QVariantMap get(int row) const;

signals:
    void countChanged();

private:
    QStringList m_keys;
    QList<QVariantMap> m_rows;
};
