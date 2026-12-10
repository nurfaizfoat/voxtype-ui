#include <QGuiApplication>
#include <QDir>
#include <QEventLoop>
#include <QImage>
#include <QQuickItem>
#include <QQuickView>
#include <QTimer>
#include <QUrl>
#include <QDebug>
#include <algorithm>
#include <cmath>

// Renders deterministic 1920x1080 frames covering the full visualizer lifecycle:
// idle -> genie enter (water tether + meniscus + braking overshoot + jelly settle)
// -> two-phrase live speech visualization -> capture pulse + transcribing sweep
// -> genie exit + meniscus ripple -> idle loop beat.
int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    if (argc < 5 || argc > 6) return 2;

    const QUrl scene = QUrl::fromLocalFile(QString::fromLocal8Bit(argv[1]));
    const QString framesPath = QString::fromLocal8Bit(argv[2]);
    const int fps = QString::fromLocal8Bit(argv[3]).toInt();
    const double seconds = QString::fromLocal8Bit(argv[4]).toDouble();
    const QString accent = argc == 6 ? QString::fromLocal8Bit(argv[5]) : QString();
    if (fps <= 0 || seconds <= 0.0) return 2;

    QQuickView view;
    view.setColor(QColor("#080A0E"));
    view.setSource(scene);
    if (view.status() == QQuickView::Error) return 2;
    view.show();

    QTimer::singleShot(100, &app, [&]() {
        auto *stage = view.rootObject()->findChild<QQuickItem *>("recordStage");
        auto *indicator = view.rootObject()->findChild<QQuickItem *>("dictationIndicator");
        if (!stage || !indicator) { app.exit(2); return; }

        if (!accent.isEmpty()) stage->setProperty("accent", accent);

        QDir dir(framesPath);
        if (!dir.mkpath(".")) { app.exit(2); return; }

        constexpr double enterStart = 0.45;
        constexpr double enterDuration = 0.245;
        constexpr double transcribeStart = 4.70;
        constexpr double pulseDuration = 0.130;
        constexpr double exitStart = 7.20;
        constexpr double exitDuration = 0.190;

        const int total = qRound(fps * seconds);
        for (int frame = 0; frame < total; ++frame) {
            const double time = double(frame) / fps;

            double genieProgress = 0.0;
            bool isExiting = false;
            if (time < enterStart) {
                genieProgress = 0.0;
                isExiting = false;
            } else if (time < enterStart + enterDuration) {
                genieProgress = (time - enterStart) / enterDuration;
                isExiting = false;
            } else if (time < exitStart) {
                genieProgress = 1.0;
                isExiting = false;
            } else if (time < exitStart + exitDuration) {
                genieProgress = 1.0 - (time - exitStart) / exitDuration;
                isExiting = true;
            } else {
                genieProgress = 0.0;
                isExiting = true;
            }
            genieProgress = std::clamp(genieProgress, 0.0, 1.0);

            const bool transcribing = time >= transcribeStart;
            const QString daemonState = transcribing ? QStringLiteral("transcribing")
                                                     : QStringLiteral("recording");

            double statePulse = 0.0;
            if (time >= transcribeStart && time < transcribeStart + pulseDuration) {
                const double u = (time - transcribeStart) / pulseDuration;
                // Match Easing.OutQuad on pulseAnim (130ms).
                statePulse = 1.0 - (1.0 - u) * (1.0 - u);
            }

            double phase = 0.0;
            if (!transcribing) {
                // Two lively speech phrases separated by a short 0.50s breath
                // instead of a 1.85s silent trough in sin(t * 1.7).
                const double local = std::max(0.0, time - enterStart);
                double speechClock = local;
                if (local > 1.85 && local < 2.35) {
                    speechClock = 2.50; // Silent trough of sin(t * 1.7)
                } else if (local >= 2.35) {
                    speechClock = 3.70 + (local - 2.35); // Second spoken phrase
                }
                constexpr double tick = 0.04; // 25fps listening cadence
                phase = std::floor(speechClock / tick) * tick;
            } else {
                // Start the 12.5fps processing sweep cleanly from column 0.
                const double procClock = time - transcribeStart;
                constexpr double tick = 0.08;
                phase = std::floor(procClock / tick) * tick;
            }

            stage->setProperty("daemonState", daemonState);
            stage->setProperty("isExiting", isExiting);
            stage->setProperty("genieProgress", genieProgress);
            stage->setProperty("statePulse", statePulse);
            indicator->setProperty("phase", phase);
            QCoreApplication::processEvents(QEventLoop::AllEvents, 5);

            const QImage image = view.grabWindow();
            if (image.isNull()) { app.exit(2); return; }

            const QString name = QString("frame_%1.png").arg(frame, 4, 10, QLatin1Char('0'));
            if (!image.save(dir.filePath(name))) { app.exit(2); return; }
        }

        qInfo().noquote() << QString("Rendered %1 frames at %2fps (%3x%4 px)")
                                 .arg(total).arg(fps)
                                 .arg(view.width()).arg(view.height());
        app.exit(0);
    });
    return app.exec();
}
