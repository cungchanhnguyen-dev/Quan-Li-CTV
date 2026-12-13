#include <QFile>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlExpression>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTimer>

#ifndef Q_OS_ANDROID
// Công cụ kiểm thử giao diện (chỉ bản desktop, chỉ khi đặt biến môi trường SSTUDIO_UI_SCRIPT=<file>).
// Mỗi dòng của file: "<chờ ms>|<lệnh>", lệnh là JavaScript chạy trong ngữ cảnh Main.qml,
// hoặc "shot:<file.png>" để chụp cửa sổ, hoặc "size:<rộng>x<cao>", hoặc "quit".
static void runUiScript(QQmlApplicationEngine *engine, QQuickWindow *window, QStringList steps)
{
    if (steps.isEmpty())
        return;
    const QString step = steps.takeFirst();
    const int bar = step.indexOf(QLatin1Char('|'));
    const QString command = step.mid(bar + 1).trimmed();
    QTimer::singleShot(step.left(bar).toInt(), window, [=] {
        if (command == QLatin1String("quit")) {
            QCoreApplication::quit();
            return;
        }
        if (command.startsWith(QLatin1String("shot:"))) {
            window->grabWindow().save(command.mid(5));
        } else if (command.startsWith(QLatin1String("size:"))) {
            const QStringList size = command.mid(5).split(QLatin1Char('x'));
            window->resize(size.value(0).toInt(), size.value(1).toInt());
        } else {
            // find("objectName") tìm item trong cây giao diện; click("objectName") phát tín hiệu clicked() của nút.
            static const QString prelude = QStringLiteral(
                "(function() { function find(name, node) { node = node || stage; if (node.objectName === name) return node;"
                " const kids = node.children || []; for (let i = 0; i < kids.length; ++i) { const hit = find(name, kids[i]);"
                " if (hit) return hit; } return null; }"
                " function click(name) { const item = find(name); if (!item) throw new Error('không thấy ' + name); item.clicked(); }"
                " %1 })()");
            QQmlExpression expression(qmlContext(window), window, prelude.arg(command));
            expression.evaluate();
            if (expression.hasError())
                qWarning().noquote() << "UI script:" << expression.error().toString();
        }
        runUiScript(engine, window, steps);
    });
}
#endif

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    QCoreApplication::setOrganizationName(QStringLiteral("S Studio"));
    QCoreApplication::setApplicationName(QStringLiteral("S Studio CTV"));

    // Giao diện tự vẽ hoàn toàn; style Basic để các control không mang dáng hệ điều hành.
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    for (const char *weight : {"Regular", "Medium", "SemiBold", "Bold"}) {
        QFontDatabase::addApplicationFont(
            QStringLiteral(":/qt/qml/SStudio/assets/fonts/Lexend-%1.ttf").arg(QLatin1String(weight)));
    }
    QFont font(QStringLiteral("Lexend"));
    font.setLetterSpacing(QFont::PercentageSpacing, 97); // Lexend mặc định hơi rộng so với thiết kế
    QGuiApplication::setFont(font);

    QQmlApplicationEngine engine;
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("SStudio", "Main");

#ifndef Q_OS_ANDROID
    QFile script(qEnvironmentVariable("SSTUDIO_UI_SCRIPT"));
    if (!script.fileName().isEmpty() && !engine.rootObjects().isEmpty() && script.open(QIODevice::ReadOnly)) {
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
        runUiScript(&engine, window, QString::fromUtf8(script.readAll()).split(QLatin1Char('\n'), Qt::SkipEmptyParts));
    }
#endif

    return app.exec();
}
