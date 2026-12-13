#pragma once

#include <QQmlEngine>
#include <QSortFilterProxyModel>

// Tìm kiếm (không phân biệt dấu tiếng Việt) và lọc CTV theo chuyên môn / trạng thái.
class CtvFilterModel : public QSortFilterProxyModel
{
    Q_OBJECT
    QML_ANONYMOUS
    Q_PROPERTY(QString searchText READ searchText WRITE setSearchText NOTIFY filterChanged)
    Q_PROPERTY(QString specialty READ specialty WRITE setSpecialty NOTIFY filterChanged)
    Q_PROPERTY(QString status READ status WRITE setStatus NOTIFY filterChanged)
    Q_PROPERTY(bool filtered READ filtered NOTIFY filterChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
public:
    explicit CtvFilterModel(QObject *parent = nullptr);

    QString searchText() const { return m_searchText; }
    void setSearchText(const QString &text);
    QString specialty() const { return m_specialty; }
    void setSpecialty(const QString &specialty);
    QString status() const { return m_status; }
    void setStatus(const QString &status);
    bool filtered() const { return !m_searchText.isEmpty() || !m_specialty.isEmpty() || !m_status.isEmpty(); }
    int count() const { return rowCount(); }

    // Bỏ dấu + chữ thường, dùng chung cho khóa tìm kiếm.
    static QString fold(const QString &text);

signals:
    void filterChanged();
    void countChanged();

protected:
    bool filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const override;

private:
    QVariant sourceValue(int row, const QByteArray &roleName) const;

    QString m_searchText;
    QString m_searchFolded;
    QString m_specialty;
    QString m_status;
};
