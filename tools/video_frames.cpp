#include <QGuiApplication>
#include <QDir>
#include <QEventLoop>
#include <QImage>
#include <QQuickItem>
#include <QQuickView>
#include <QTimer>
#include <QUrl>
#include <QDebug>
#include <cmath>

// Grabs the native physical framebuffer for each deterministic demo frame.
// TestCase.grabImage crops in logical coordinates and loses fractional-DPR
// pixels, so capture the window and crop the indicator in physical space.
int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    if (argc < 5 || argc > 6) return 2;

    const QUrl scene = QUrl::fromLocalFile(QString::fromLocal8Bit(argv[1]));
    const QString framesPath = QString::fromLocal8Bit(argv[2]);
    const int fps = QString::fromLocal8Bit(argv[3]).toInt();
    const int seconds = QString::fromLocal8Bit(argv[4]).toInt();
    const QString accent = argc == 6 ? QString::fromLocal8Bit(argv[5]) : QString();
    if (fps <= 0 || seconds <= 0) return 2;

    QQuickView view;
    view.setColor(Qt::black);
    view.setSource(scene);
    if (view.status() == QQuickView::Error) return 2;
    view.show();

    QTimer::singleShot(100, &app, [&]() {
        auto *indicator = view.rootObject()->findChild<QQuickItem *>("recordIndicator");
        if (!indicator) { app.exit(2); return; }

        const qreal ratio = view.devicePixelRatio();
        indicator->setProperty("devicePixelRatio", ratio);
        if (!accent.isEmpty()) indicator->setProperty("accent", accent);

        QDir dir(framesPath);
        if (!dir.mkpath(".")) { app.exit(2); return; }

        const int total = fps * seconds;
        for (int frame = 0; frame < total; ++frame) {
            const double time = double(frame) / fps;
            const bool recording = std::fmod(time, 10.0) < 7.0;
            // Match the live cadence: listening at 25fps, processing at 12.5fps.
            const double tick = recording ? 0.04 : 0.08;
            indicator->setProperty("daemonState", recording ? "recording" : "transcribing");
            indicator->setProperty("phase", std::floor(time / tick) * tick);
            QCoreApplication::processEvents(QEventLoop::AllEvents, 5);

            const QImage image = view.grabWindow();
            if (image.isNull()) { app.exit(2); return; }

            const QPointF topLeft = indicator->mapToScene(QPointF(0, 0)) * ratio;
            const QRect crop(qRound(topLeft.x()), qRound(topLeft.y()),
                             qRound(indicator->width() * ratio),
                             qRound(indicator->height() * ratio));
            QImage shot = image.copy(crop);
            const QString name = QString("frame_%1.png").arg(frame, 4, 10, QLatin1Char('0'));
            if (!shot.save(dir.filePath(name))) { app.exit(2); return; }
        }

        qInfo().noquote() << QString("Rendered %1 frames at DPR %2 (%3x%4 px)")
                                 .arg(total).arg(ratio)
                                 .arg(qRound(indicator->width() * ratio))
                                 .arg(qRound(indicator->height() * ratio));
        app.exit(0);
    });
    return app.exec();
}
