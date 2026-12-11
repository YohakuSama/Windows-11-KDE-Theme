// SPDX-License-Identifier: GPL-3.0-or-later
#include "menulayout.h"
#include <KLocalizedString>
#include <QBuffer>
#include <QByteArray>
#include <QDateTime>
#include <QFile>
#include <QFileInfo>
#include <QFontMetrics>
#include <QGuiApplication>
#include <QHash>
#include <QIcon>
#include <QImageReader>
#include <QKeySequence>
#include <QMargins>
#include <QPainter>
#include <QPainterPath>
#include <QPalette>
#include <QPixmap>
#include <QPointer>
#include <QProxyStyle>
#include <QScreen>
#include <QSet>
#include <QStandardPaths>
#include <QStyleFactory>
#include <QStyleOptionMenuItem>
#include <QVariant>

namespace {
constexpr auto domain = "plasma_containmentactions_org.kde.windowsmodern.contextmenu";
constexpr qint64 maxMenuSvgBytes = 64 * 1024;
bool usable(const QAction *a) { return a && a->isVisible() && !a->isSeparator(); }
// Store semantic roles without replacing the live native action. Render
// only from the verified importer output, never from Breeze or an unrelated
// theme icon. Restore the original QAction icon when the menu is hidden.
void useSymbolic(QAction *a, const QString &role, const QString &shellAsset = {},
                 const QString &fallbackRole = {})
{
    if (!a) return;
    a->setProperty("wmMenuNativeRole", role);
    a->setProperty("wmMenuFallbackRole", fallbackRole);
    a->setProperty("wmMenuShellAsset", shellAsset);
}
bool namedIcon(const QAction *a, const QString &name)
{
    if (!a) return false;
    const auto original = a->property("wmMenuOriginalIcon");
    const auto icon = original.isValid() ? original.value<QIcon>() : a->icon();
    return icon.name() == name || icon.name() == name + QStringLiteral("-symbolic");
}
QPixmap dimmedMenuPixmap(const QImage &source, qreal dpr)
{
    QImage disabled = source.convertToFormat(QImage::Format_ARGB32);
    for (int y = 0; y < disabled.height(); ++y) {
        auto *scan = reinterpret_cast<QRgb *>(disabled.scanLine(y));
        for (int x = 0; x < disabled.width(); ++x) {
            const QRgb px = scan[x];
            const int a = (qAlpha(px) * 96) / 255;
            const int gray = qGray(qRed(px), qGreen(px), qBlue(px));
            scan[x] = qRgba(gray, gray, gray, a);
        }
    }
    auto pixmap = QPixmap::fromImage(disabled.convertToFormat(QImage::Format_ARGB32_Premultiplied));
    pixmap.setDevicePixelRatio(dpr);
    return pixmap;
}
QColor shellTwoToneAccent(const QColor &accent, bool dark)
{
    if (!accent.isValid()) return {};
    if (!dark) return accent;
    // Windows 11 FileExplorerExtensions dark SVGs use SystemAccentColorLight2 (#4CC2FF)
    // so secondary strokes stay crisp against dark Acrylic; lift dark QPalette::Highlight
    // (#0078D4) into the Light2 lightness band while preserving the user's accent hue.
    float h = 0.0f, s = 0.0f, l = 0.0f, a = 1.0f;
    accent.getHslF(&h, &s, &l, &a);
    if (h < 0.0f) {
        return QColor(0xD6, 0xD6, 0xD6);
    }
    const float liftedS = qMax(s, 0.72f);
    const float liftedL = qBound(0.64f, l + 0.24f, 0.76f);
    return QColor::fromHslF(h, liftedS, liftedL, 1.0f);
}
QVector<qreal> activeMenuScreenDprs()
{
    QVector<qreal> dprs;
    dprs.reserve(4);
    for (const QScreen *screen : QGuiApplication::screens()) {
        if (!screen) continue;
        const qreal d = screen->devicePixelRatio();
        if (d > 0.0 && !dprs.contains(d))
            dprs.append(d);
    }
    if (!dprs.contains(1.0))
        dprs.append(1.0);
    return dprs;
}
QIcon renderShellMenuSvg(const QString &shellAsset, bool dark, const QColor &accent)
{
    if (shellAsset.isEmpty() || shellAsset.contains(QLatin1Char('/')) || shellAsset.contains(QStringLiteral("..")))
        return {};
    const QColor effectiveAccent = shellTwoToneAccent(accent, dark);
    const QByteArray accentHex = effectiveAccent.isValid() ? effectiveAccent.name(QColor::HexRgb).toLatin1() : QByteArray();
    const auto cacheKey = (dark ? QStringLiteral("d:") : QStringLiteral("l:"))
        + shellAsset + QLatin1Char(':') + QString::fromLatin1(accentHex);
    static QHash<QString, QIcon> cache;
    if (const auto it = cache.constFind(cacheKey); it != cache.constEnd())
        return it.value();

    const auto path = QStandardPaths::locate(
        QStandardPaths::GenericDataLocation,
        QStringLiteral("windows-modern/shell-assets/context-menu/")
            + (dark ? QStringLiteral("dark/") : QStringLiteral("light/")) + shellAsset,
        QStandardPaths::LocateFile);
    if (path.isEmpty())
        return {};
    const QFileInfo info(path);
    if (!info.isFile() || info.isSymLink() || info.size() <= 0 || info.size() > maxMenuSvgBytes)
        return {};
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) return {};
    QByteArray svg = file.readAll();
    svg.replace(QByteArrayLiteral("viewBox=\"0 0 16 16\""),
                QByteArrayLiteral("viewBox=\"-0.5 -0.5 17 17\""));
    if (!accentHex.isEmpty()) {
        const QByteArray stockAccent = dark ? QByteArrayLiteral("#4CC2FF") : QByteArrayLiteral("#0078D4");
        svg.replace(stockAccent, accentHex);
        svg.replace(stockAccent.toLower(), accentHex);
    }
    QIcon result;
    for (const qreal dpr : activeMenuScreenDprs()) {
        const int size = qRound(16 * dpr);
        QBuffer buffer(&svg);
        if (!buffer.open(QIODevice::ReadOnly)) continue;
        QImageReader reader(&buffer, QByteArrayLiteral("svg"));
        reader.setScaledSize(QSize(size, size));
        const auto image = reader.read().convertToFormat(QImage::Format_ARGB32_Premultiplied);
        if (image.isNull()) continue;
        auto pixmap = QPixmap::fromImage(image);
        pixmap.setDevicePixelRatio(dpr);
        result.addPixmap(pixmap, QIcon::Normal);
        result.addPixmap(dimmedMenuPixmap(image, dpr), QIcon::Disabled);
    }
    if (cache.size() >= 128) cache.clear();
    if (!result.isNull()) cache.insert(cacheKey, result);
    return result;
}
bool isVectorGlyphSvg(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return false;
    const QByteArray head = file.read(maxMenuSvgBytes);
    return !head.isEmpty() && head.contains("<path") && !head.contains("<image");
}
QString locateVectorGlyphSvg(const QString &role)
{
    if (role.isEmpty()) return {};
    static QHash<QString, QString> pathCache;
    if (const auto it = pathCache.constFind(role); it != pathCache.constEnd())
        return it.value();
    QString validPath;
    const QString path = QStandardPaths::locate(
        QStandardPaths::GenericDataLocation,
        QStringLiteral("windows-modern/native-assets/icons/") + role + QStringLiteral(".svg"),
        QStandardPaths::LocateFile);
    if (!path.isEmpty()) {
        const QFileInfo info(path);
        if (info.isFile() && !info.isSymLink() && info.size() > 0
            && info.size() <= maxMenuSvgBytes && isVectorGlyphSvg(path)) {
            validPath = path;
        }
    }
    if (pathCache.size() >= 512) pathCache.clear();
    pathCache.insert(role, validPath);
    return validPath;
}
QString resolveNativeGlyphRoleForIconName(const QString &rawName)
{
    QString clean = rawName.trimmed();
    if (clean.endsWith(QStringLiteral(".svg"), Qt::CaseInsensitive))
        clean.chop(4);
    const qsizetype slash = clean.lastIndexOf(QLatin1Char('/'));
    if (slash >= 0)
        clean = clean.mid(slash + 1);
    if (clean.isEmpty())
        return {};
    // Preserve Sun Valley 3D colored places/folders unless an action explicitly
    // requested a monochrome symbolic role via useSymbolic().
    if (clean == QLatin1String("user-desktop")
        || clean == QLatin1String("user-home")
        || clean == QLatin1String("user-trash")
        || clean == QLatin1String("user-trash-full")
        || clean == QLatin1String("folder")
        || clean == QLatin1String("inode-directory")
        || (clean.startsWith(QLatin1String("folder-"))
            && clean != QLatin1String("folder-new")
            && clean != QLatin1String("folder-new-symbolic")
            && clean != QLatin1String("folder-add")
            && clean != QLatin1String("folder-add-symbolic")
            && clean != QLatin1String("folder-open")
            && clean != QLatin1String("folder-open-symbolic")
            && clean != QLatin1String("folder-open-recent")
            && clean != QLatin1String("folder-open-recent-symbolic")
            && clean != QLatin1String("folder-stash")
            && clean != QLatin1String("folder-stash-symbolic")
            && !clean.endsWith(QLatin1String("-symbolic")))) {
        return {};
    }
    static const QHash<QString, QString> kSemanticAliases = {
        {QStringLiteral("utilities-system-monitor"), QStringLiteral("actions/speedometer-symbolic")},
        {QStringLiteral("org.kde.plasma-systemmonitor"), QStringLiteral("actions/speedometer-symbolic")},
        {QStringLiteral("plasma-systemmonitor"), QStringLiteral("actions/speedometer-symbolic")},
        {QStringLiteral("ksysguard"), QStringLiteral("actions/speedometer-symbolic")},
        {QStringLiteral("system-software-install"), QStringLiteral("actions/applications-all-symbolic")},
        {QStringLiteral("org.kde.discover"), QStringLiteral("actions/applications-all-symbolic")},
        {QStringLiteral("preferences-desktop-plasma"), QStringLiteral("actions/view-list-icons-symbolic")},
        {QStringLiteral("applets"), QStringLiteral("actions/view-list-icons-symbolic")},
        {QStringLiteral("application-x-plasma"), QStringLiteral("actions/view-list-icons-symbolic")},
        {QStringLiteral("alternatives"), QStringLiteral("actions/widget-alternatives-symbolic")},
        {QStringLiteral("panel"), QStringLiteral("actions/configure-symbolic")},
        {QStringLiteral("configure-toolbars"), QStringLiteral("actions/configure-symbolic")},
        {QStringLiteral("show-desktop"), QStringLiteral("apps/preferences-desktop-display-symbolic")},
        {QStringLiteral("object-rows"), QStringLiteral("actions/view-split-top-bottom-symbolic")},
        {QStringLiteral("object-columns"), QStringLiteral("actions/view-split-left-right-symbolic")},
        {QStringLiteral("align-horizontal-left"), QStringLiteral("actions/format-justify-left-symbolic")},
        {QStringLiteral("align-horizontal-right"), QStringLiteral("actions/format-justify-right-symbolic")},
        {QStringLiteral("align-horizontal-center"), QStringLiteral("actions/format-justify-center-symbolic")},
    };
    if (const auto sit = kSemanticAliases.constFind(clean); sit != kSemanticAliases.constEnd()) {
        if (!locateVectorGlyphSvg(sit.value()).isEmpty())
            return sit.value();
    }
    static QHash<QString, QString> nameToRole;
    if (const auto it = nameToRole.constFind(clean); it != nameToRole.constEnd())
        return it.value();
    const QStringList candidates = clean.endsWith(QStringLiteral("-symbolic"))
        ? QStringList{clean, clean.left(clean.size() - 9)}
        : QStringList{clean + QStringLiteral("-symbolic"), clean};
    static const auto contexts = {
        QStringLiteral("actions/"),
        QStringLiteral("status/"),
        QStringLiteral("devices/"),
        QStringLiteral("apps/"),
        QStringLiteral("categories/"),
        QStringLiteral("places/"),
        QStringLiteral("emblems/"),
    };
    QString found;
    for (const QString &name : candidates) {
        if (name.isEmpty()) continue;
        for (const QString &ctx : contexts) {
            const QString role = ctx + name;
            if (!locateVectorGlyphSvg(role).isEmpty()) {
                found = role;
                break;
            }
        }
        if (!found.isEmpty()) break;
    }
    if (nameToRole.size() >= 256) nameToRole.clear();
    nameToRole.insert(clean, found);
    return found;
}
QIcon nativeMenuIcon(const QString &role, const QString &fallbackRole,
                     const QString &shellAsset, bool dark, const QColor &accent,
                     bool desktopNeutralTone = false)
{
    if (const QIcon twoTone = renderShellMenuSvg(shellAsset, dark, accent); !twoTone.isNull())
        return twoTone;
    QString resolvedPath;
    for (const auto &candidate : {role, fallbackRole}) {
        resolvedPath = locateVectorGlyphSvg(candidate);
        if (!resolvedPath.isEmpty())
            break;
    }
    if (resolvedPath.isEmpty()) return {};
    const QColor glyphColor = desktopNeutralTone
        ? QColor(dark ? "#E0DFDF" : "#555555")
        : QColor(dark ? "#FFFFFF" : "#1E1E1E");
    const auto key = resolvedPath + QLatin1Char(':') + glyphColor.name(QColor::HexRgb);
    static QHash<QString, QIcon> cache;
    if (const auto it = cache.constFind(key); it != cache.constEnd())
        return it.value();
    QFile svgFile(resolvedPath);
    if (!svgFile.open(QIODevice::ReadOnly)) return {};
    QByteArray svgBytes = svgFile.readAll();
    // Expand full-bleed 2048x2048 Segoe Fluent glyphs by ~0.93 px AA margin at 24x24 px
    // so bottom/outer arcs (such as view-refresh-symbolic U+E72C) never clip or flatten,
    // and render window-close / application-exit at 12 DIP (0.75x) inside the 16 DIP slot.
    const bool isCompactCloseGlyph = resolvedPath.endsWith(QLatin1String("/window-close-symbolic.svg"))
        || resolvedPath.endsWith(QLatin1String("/window-close.svg"))
        || resolvedPath.endsWith(QLatin1String("/application-exit-symbolic.svg"))
        || resolvedPath.endsWith(QLatin1String("/application-exit.svg"));
    svgBytes.replace(QByteArrayLiteral("viewBox=\"0 0 2048 2048\""),
                     isCompactCloseGlyph
                         ? QByteArrayLiteral("viewBox=\"-340 -340 2728 2728\"")
                         : QByteArrayLiteral("viewBox=\"-86 -86 2220 2220\""));
    QIcon result;
    for (const qreal dpr : activeMenuScreenDprs()) {
        const int size = qRound(16 * dpr);
        QBuffer buffer(&svgBytes);
        if (!buffer.open(QIODevice::ReadOnly)) continue;
        QImageReader reader(&buffer, QByteArrayLiteral("svg"));
        reader.setScaledSize(QSize(size, size));
        auto image = reader.read().convertToFormat(QImage::Format_ARGB32_Premultiplied);
        if (image.isNull()) continue;
        QPainter painter(&image);
        painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
        painter.fillRect(image.rect(), glyphColor);
        painter.end();
        auto pixmap = QPixmap::fromImage(image);
        pixmap.setDevicePixelRatio(dpr);
        result.addPixmap(pixmap, QIcon::Normal);
        result.addPixmap(dimmedMenuPixmap(image, dpr), QIcon::Disabled);
    }
    if (cache.size() >= 256) cache.clear();
    if (!result.isNull()) cache.insert(key, result);
    return result;
}
QIcon ensureContrastFallbackIcon(const QIcon &origIcon, bool dark, bool desktopNeutralTone)
{
    if (origIcon.isNull()) return origIcon;
    static QHash<quint64, QIcon> contrastCache;
    const quint64 cacheKey = (quint64(origIcon.cacheKey()) << 2)
        | (quint64(dark ? 1 : 0) << 1)
        | quint64(desktopNeutralTone ? 1 : 0);
    if (const auto it = contrastCache.constFind(cacheKey); it != contrastCache.constEnd()) {
        return it.value();
    }
    const QColor glyphColor = desktopNeutralTone
        ? QColor(dark ? "#E0DFDF" : "#555555")
        : QColor(dark ? "#FFFFFF" : "#1E1E1E");
    QIcon adjusted;
    bool needsRecolor = false;
    bool inspected = false;
    for (const qreal dpr : activeMenuScreenDprs()) {
        const QPixmap pm = origIcon.pixmap(QSize(16, 16), dpr, QIcon::Normal);
        if (pm.isNull()) continue;
        QImage img = pm.toImage().convertToFormat(QImage::Format_ARGB32);
        if (!inspected) {
            inspected = true;
            qint64 visiblePx = 0;
            qint64 lumaSum = 0;
            int maxChroma = 0;
            for (int y = 0; y < img.height(); ++y) {
                const auto *scan = reinterpret_cast<const QRgb *>(img.constScanLine(y));
                for (int x = 0; x < img.width(); ++x) {
                    const QRgb px = scan[x];
                    const int a = qAlpha(px);
                    if (a < 32) continue;
                    const int r = qRed(px);
                    const int g = qGreen(px);
                    const int b = qBlue(px);
                    const int hi = qMax(r, qMax(g, b));
                    const int lo = qMin(r, qMin(g, b));
                    maxChroma = qMax(maxChroma, hi - lo);
                    lumaSum += qGray(r, g, b) * a;
                    visiblePx += a;
                }
            }
            if (visiblePx > 0 && maxChroma <= 28) {
                const int avgLuma = int(lumaSum / visiblePx);
                needsRecolor = dark ? (avgLuma < 112) : (avgLuma > 164);
            }
            if (!needsRecolor) {
                if (contrastCache.size() >= 128) contrastCache.clear();
                contrastCache.insert(cacheKey, origIcon);
                return origIcon;
            }
        }
        QImage tinted = img.convertToFormat(QImage::Format_ARGB32_Premultiplied);
        QPainter painter(&tinted);
        painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
        painter.fillRect(tinted.rect(), glyphColor);
        painter.end();
        QPixmap outPm = QPixmap::fromImage(tinted);
        outPm.setDevicePixelRatio(pm.devicePixelRatio() > 0.0 ? pm.devicePixelRatio() : dpr);
        adjusted.addPixmap(outPm, QIcon::Normal);
        adjusted.addPixmap(dimmedMenuPixmap(tinted, outPm.devicePixelRatio()), QIcon::Disabled);
    }
    const QIcon finalIcon = adjusted.isNull() ? origIcon : adjusted;
    if (contrastCache.size() >= 128) contrastCache.clear();
    contrastCache.insert(cacheKey, finalIcon);
    return finalIcon;
}
void setMenuActionIcon(QAction *action, bool dark, const QColor &accent, bool panelMenu)
{
    if (!action || action->isSeparator()) return;
    if (action->property("wmMenuPreserveColorIcon").toBool())
        return;
    if (!action->property("wmMenuOriginalIcon").isValid()) {
        const QIcon orig = action->icon();
        action->setProperty("wmMenuOriginalIcon", QVariant::fromValue(orig));
        action->setProperty("wmMenuOriginalIconName", orig.name());
    }
    const QString explicitRole = action->property("wmMenuNativeRole").toString();
    const QString fallbackRole = action->property("wmMenuFallbackRole").toString();
    const QString shellAsset = action->property("wmMenuShellAsset").toString();
    if (!explicitRole.isEmpty() || !fallbackRole.isEmpty() || !shellAsset.isEmpty()) {
        const QIcon applied = nativeMenuIcon(explicitRole, fallbackRole, shellAsset,
                                             dark, accent, !panelMenu);
        action->setIcon(applied);
        action->setProperty("wmMenuAppliedIconCacheKey", applied.cacheKey());
        return;
    }
    const QIcon origIcon = action->property("wmMenuOriginalIcon").value<QIcon>();
    if (origIcon.isNull()) return;
    const QString origName = action->property("wmMenuOriginalIconName").toString();
    if (!origName.isEmpty()) {
        const QString resolvedRole = resolveNativeGlyphRoleForIconName(origName);
        if (!resolvedRole.isEmpty()) {
            // A resolved Windows role owns the action glyph. If rendering
            // fails, keep the text/action rather than leaking its KDE icon.
            const QIcon glyph = nativeMenuIcon(resolvedRole, {}, {}, dark, accent, !panelMenu);
            action->setIcon(glyph);
            action->setProperty("wmMenuAppliedIconCacheKey", glyph.cacheKey());
            return;
        }
    }
    const QIcon safeFallback = ensureContrastFallbackIcon(origIcon, dark, !panelMenu);
    action->setIcon(safeFallback);
    action->setProperty("wmMenuAppliedIconCacheKey",
                        safeFallback.cacheKey() != origIcon.cacheKey()
                            ? QVariant(safeFallback.cacheKey())
                            : QVariant());
}

bool menuHasLeadingColumn(const QMenu *menu)
{
    if (!menu) return false;
    for (const auto *action : menu->actions()) {
        if (!usable(action)) continue;
        if (action->isCheckable() || !action->icon().isNull())
            return true;
    }
    return false;
}

QAction *actionForRect(const QMenu *menu, const QRect &rect)
{
    if (!menu) return nullptr;
    const QPoint probe = rect.center();
    if (auto *direct = menu->actionAt(probe))
        return direct;
    for (auto *candidate : menu->actions()) {
        if (usable(candidate) && menu->actionGeometry(candidate) == rect)
            return candidate;
    }
    return nullptr;
}

QString visibleShortcutText(const QMenu *menu, const QAction *action, const QString &tabPart)
{
    // Windows 11 desktop background menus show shortcuts only on genuine edit
    // verbs (Paste / Undo / Redo), never KDE's F5 or Ctrl+Shift+D clutter.
    if (!action || !menu) return {};
    if (!action->property("wmMenuShowShortcut").toBool()
        && !(menu->property("wmDesktopMenuPanel").toBool() && action->isShortcutVisibleInContextMenu()))
        return {};
    if (!tabPart.isEmpty())
        return tabPart;
    return action->shortcut().toString(QKeySequence::NativeText);
}

void paintFluentChevron(QPainter *painter, const QRect &rect, bool rtl, const QColor &color, bool dark, bool enabled)
{
    const QString role = rtl ? QStringLiteral("actions/go-previous-symbolic")
                             : QStringLiteral("actions/go-next-symbolic");
    const QIcon glyph = nativeMenuIcon(role, {}, {}, dark, {}, true);
    if (!glyph.isNull()) {
        painter->save();
        painter->setRenderHint(QPainter::SmoothPixmapTransform, true);
        painter->setOpacity(painter->opacity() * (enabled ? 0.85 : 0.45));
        glyph.paint(painter, rect, Qt::AlignCenter, enabled ? QIcon::Normal : QIcon::Disabled);
        painter->restore();
        return;
    }
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, true);
    QPen pen(color, 1.4, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin);
    painter->setPen(pen);
    painter->setBrush(Qt::NoBrush);
    const qreal cx = rect.center().x() + 0.5;
    const qreal cy = rect.center().y() + 0.5;
    const qreal dx = rtl ? -2.2 : 2.2;
    QPainterPath path;
    path.moveTo(cx - dx, cy - 4.0);
    path.lineTo(cx + dx, cy);
    path.lineTo(cx - dx, cy + 4.0);
    painter->drawPath(path);
    painter->restore();
}

void paintFluentCheckmark(QPainter *painter, const QRect &rect, const QColor &color, bool dark)
{
    const QIcon glyph = nativeMenuIcon(QStringLiteral("actions/dialog-ok-symbolic"),
                                       QStringLiteral("emblems/emblem-ok-symbolic"), {}, dark, {});
    if (!glyph.isNull()) {
        glyph.paint(painter, rect, Qt::AlignCenter, QIcon::Normal);
        return;
    }
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, true);
    QPen pen(color, 1.6, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin);
    painter->setPen(pen);
    painter->setBrush(Qt::NoBrush);
    const QRectF r(rect);
    QPainterPath path;
    path.moveTo(r.left() + r.width() * 0.20, r.top() + r.height() * 0.54);
    path.lineTo(r.left() + r.width() * 0.42, r.top() + r.height() * 0.76);
    path.lineTo(r.left() + r.width() * 0.82, r.top() + r.height() * 0.28);
    painter->drawPath(path);
    painter->restore();
}

// Scoped WinUI MenuFlyoutPresenter style applied exclusively to the desktop
// context menu and its submenus. Eliminates QStyleSheetStyle's rectangular
// corner bleed, truncated submenu item widths, mid-row shortcut tab stops,
// and solid Win95 submenu triangles without touching global app styling.
class DesktopMenuStyle final : public QProxyStyle
{
public:
    DesktopMenuStyle(bool dark, bool translucent, QMenu *owner)
        : QProxyStyle(QStyleFactory::create(QStringLiteral("Fusion")))
        , m_dark(dark)
        , m_translucent(translucent)
        , m_owner(owner)
    {
        setParent(owner);
    }

    void setAppearance(bool dark, bool translucent)
    {
        m_dark = dark;
        m_translucent = translucent;
    }

    int pixelMetric(PixelMetric metric, const QStyleOption *option, const QWidget *widget) const override
    {
        switch (metric) {
        case PM_MenuPanelWidth:
            return 5; // 1px outer stroke + 4px WinUI inner padding
        case PM_MenuHMargin:
        case PM_MenuVMargin:
            return 0;
        case PM_SmallIconSize:
            return 16;
        case PM_SubMenuOverlap:
            return -4;
        case PM_MenuDesktopFrameWidth:
            return 0;
        default:
            return QProxyStyle::pixelMetric(metric, option, widget);
        }
    }

    QSize sizeFromContents(ContentsType type, const QStyleOption *option,
                           const QSize &contentsSize, const QWidget *widget) const override
    {
        if (type != CT_MenuItem)
            return QProxyStyle::sizeFromContents(type, option, contentsSize, widget);
        const auto *mi = qstyleoption_cast<const QStyleOptionMenuItem *>(option);
        if (!mi)
            return QProxyStyle::sizeFromContents(type, option, contentsSize, widget);
        if (mi->menuItemType == QStyleOptionMenuItem::Separator) {
            const QString sectionTitle = mi->text.trimmed();
            if (sectionTitle.isEmpty())
                return QSize(16, 9);
            const auto *menu = qobject_cast<const QMenu *>(widget);
            const int leadPad = menuHasLeadingColumn(menu) ? 36 : 12;
            QFont secFont = mi->font;
            secFont.setPixelSize(qMax(11, QFontMetrics(mi->font, widget).height() - 4));
            const int secWidth = widget
                ? QFontMetrics(secFont, widget).horizontalAdvance(sectionTitle)
                : QFontMetrics(secFont).horizontalAdvance(sectionTitle);
            return QSize(qMax(202, leadPad + secWidth + 18), 30);
        }

        const auto *menu = qobject_cast<const QMenu *>(widget);
        const bool hasLead = menuHasLeadingColumn(menu);
        const int leading = hasLead ? 36 : 12;
        const QString raw = mi->text;
        const qsizetype tabPos = raw.indexOf(QLatin1Char('\t'));
        const QString label = tabPos >= 0 ? raw.left(tabPos) : raw;
        const QString tabShortcut = tabPos >= 0 ? raw.mid(tabPos + 1) : QString();

        const QAction *matched = nullptr;
        if (menu) {
            for (auto *candidate : menu->actions()) {
                if (usable(candidate) && candidate->text() == label) {
                    matched = candidate;
                    break;
                }
            }
        }
        const QString shortcut = visibleShortcutText(menu, matched, tabShortcut);

        const QFontMetrics fm = widget ? QFontMetrics(mi->font, widget) : QFontMetrics(mi->font);
        const int labelWidth = fm.size(Qt::TextShowMnemonic, label).width();
        int shortcutBlock = 0;
        if (!shortcut.isEmpty()) {
            QFont scFont = mi->font;
            scFont.setPixelSize(qMax(11, fm.height() - 4));
            const QFontMetrics scFm = widget ? QFontMetrics(scFont, widget) : QFontMetrics(scFont);
            shortcutBlock = 24 + scFm.horizontalAdvance(shortcut);
        }
        const int trailing = (mi->menuItemType == QStyleOptionMenuItem::SubMenu) ? 28 : 12;
        // Reserve 6 DIP slack so 150% fractional-DPI FreeType hinting never elides full-width labels.
        const int width = qMax(202, leading + labelWidth + shortcutBlock + trailing + 6);
        return QSize(width, 32);
    }

    void drawPrimitive(PrimitiveElement element, const QStyleOption *option,
                       QPainter *painter, const QWidget *widget) const override
    {
        if (element == PE_FrameMenu)
            return;
        if (element == PE_PanelMenu) {
            const QRectF outerRect(option->rect);
            const QRectF strokeBounds = outerRect.adjusted(0.5, 0.5, -0.5, -0.5);
            QPainterPath fillPath;
            fillPath.addRoundedRect(outerRect, 8.0, 8.0);
            QPainterPath strokePath;
            strokePath.addRoundedRect(strokeBounds, 7.5, 7.5);

            const QColor surface = m_translucent
                ? (m_dark ? QColor(0x24, 0x24, 0x24, 140) : QColor(0xFF, 0xFF, 0xFF, 128))
                : (m_dark ? QColor(0x2C, 0x2C, 0x2C, 255) : QColor(0xF9, 0xF9, 0xF9, 255));
            const QColor border = m_dark
                ? QColor(255, 255, 255, 23)
                : QColor(0, 0, 0, 24);

            painter->save();
            // Clear the full backingstore rect (with 2px guard for 150% fractional
            // device-pixel rounding) without antialiasing so the trailing half-pixel
            // scanline never retains an opaque QPalette::Window line outside the corner.
            painter->setRenderHint(QPainter::Antialiasing, false);
            painter->setCompositionMode(QPainter::CompositionMode_Source);
            painter->fillRect(option->rect.adjusted(-2, -2, 2, 2), Qt::transparent);
            painter->setRenderHint(QPainter::Antialiasing, true);
            painter->setCompositionMode(QPainter::CompositionMode_SourceOver);
            painter->fillPath(fillPath, surface);
            painter->setPen(QPen(border, 1.0));
            painter->setBrush(Qt::NoBrush);
            painter->drawPath(strokePath);
            painter->restore();
            return;
        }
        QProxyStyle::drawPrimitive(element, option, painter, widget);
    }

    void drawControl(ControlElement element, const QStyleOption *option,
                     QPainter *painter, const QWidget *widget) const override
    {
        if (element == CE_MenuEmptyArea)
            return;
        if (element != CE_MenuItem) {
            QProxyStyle::drawControl(element, option, painter, widget);
            return;
        }
        const auto *mi = qstyleoption_cast<const QStyleOptionMenuItem *>(option);
        if (!mi) return;

        painter->save();
        painter->setRenderHint(QPainter::Antialiasing, true);

        if (mi->menuItemType == QStyleOptionMenuItem::Separator) {
            const QString sectionTitle = mi->text.trimmed();
            const QColor line = m_dark ? QColor(255, 255, 255, 22) : QColor(0, 0, 0, 18);
            if (sectionTitle.isEmpty()) {
                const int y = mi->rect.center().y();
                painter->fillRect(QRect(mi->rect.left() + 6, y, qMax(0, mi->rect.width() - 12), 1), line);
                painter->restore();
                return;
            }
            if (mi->rect.top() > 8) {
                painter->fillRect(QRect(mi->rect.left() + 6, mi->rect.top() + 2,
                                        qMax(0, mi->rect.width() - 12), 1), line);
            }
            const auto *menu = qobject_cast<const QMenu *>(widget);
            const bool rtl = mi->direction == Qt::RightToLeft;
            const int leadPad = menuHasLeadingColumn(menu) ? 36 : 12;
            QFont secFont = mi->font;
            secFont.setPixelSize(qMax(11, QFontMetrics(mi->font).height() - 4));
            const QColor secColor = m_dark ? QColor("#9D9D9D") : QColor("#616161");
            const QRect titleRect = rtl
                ? QRect(mi->rect.left() + 12, mi->rect.top() + (mi->rect.top() > 8 ? 4 : 0),
                        qMax(0, mi->rect.width() - leadPad - 12),
                        qMax(0, mi->rect.height() - (mi->rect.top() > 8 ? 4 : 0)))
                : QRect(mi->rect.left() + leadPad, mi->rect.top() + (mi->rect.top() > 8 ? 4 : 0),
                        qMax(0, mi->rect.width() - leadPad - 12),
                        qMax(0, mi->rect.height() - (mi->rect.top() > 8 ? 4 : 0)));
            painter->setFont(secFont);
            painter->setPen(secColor);
            painter->drawText(titleRect,
                              Qt::AlignVCenter | (rtl ? Qt::AlignRight : Qt::AlignLeft) | Qt::TextSingleLine,
                              QFontMetrics(secFont).elidedText(sectionTitle, Qt::ElideRight, titleRect.width()));
            painter->restore();
            return;
        }

        const auto *menu = qobject_cast<const QMenu *>(widget);
        const bool rtl = mi->direction == Qt::RightToLeft;
        const bool enabled = (mi->state & State_Enabled) != 0;
        const bool selected = enabled && (mi->state & State_Selected) != 0;
        const bool sunken = enabled && (mi->state & State_Sunken) != 0;
        const QRect pill = mi->rect.adjusted(0, 2, 0, -2);

        if (selected || sunken) {
            QPainterPath pillPath;
            pillPath.addRoundedRect(QRectF(pill), 4.0, 4.0);
            const QColor fill = m_dark
                ? QColor(255, 255, 255, sunken ? 15 : 22)
                : QColor(0, 0, 0, sunken ? 15 : 10);
            painter->fillPath(pillPath, fill);
        }

        const QColor primaryText = !enabled
            ? (m_dark ? QColor("#777777") : QColor("#A0A0A0"))
            : (m_dark ? QColor("#FFFFFF") : QColor("#1B1B1B"));
        const QColor secondaryText = !enabled
            ? primaryText
            : (m_dark ? QColor("#9D9D9D") : QColor("#616161"));

        const bool hasLead = menuHasLeadingColumn(menu);
        if (hasLead) {
            const int iconX = rtl ? (pill.right() - 8 - 16 + 1) : (pill.left() + 8);
            const QRect iconRect(iconX, pill.center().y() - 7, 16, 16);
            if (mi->checked) {
                paintFluentCheckmark(painter, iconRect, primaryText, m_dark);
            } else if (!mi->icon.isNull()) {
                mi->icon.paint(painter, iconRect, Qt::AlignCenter,
                               enabled ? QIcon::Normal : QIcon::Disabled);
            }
        }

        const QString raw = mi->text;
        const qsizetype tabPos = raw.indexOf(QLatin1Char('\t'));
        const QString label = tabPos >= 0 ? raw.left(tabPos) : raw;
        const QString tabShortcut = tabPos >= 0 ? raw.mid(tabPos + 1) : QString();
        const QAction *action = actionForRect(menu, mi->rect);
        const QString shortcut = visibleShortcutText(menu, action, tabShortcut);

        const bool isSubMenu = (mi->menuItemType == QStyleOptionMenuItem::SubMenu);
        if (isSubMenu) {
            const int chevX = rtl ? (pill.left() + 8) : (pill.right() - 8 - 12 + 1);
            const QRect chevRect(chevX, pill.center().y() - 5, 12, 12);
            paintFluentChevron(painter, chevRect, rtl, secondaryText, m_dark, enabled);
        }

        const int leadPad = hasLead ? 36 : 12;
        int trailPad = isSubMenu ? 28 : 12;
        if (!shortcut.isEmpty() && !isSubMenu) {
            QFont scFont = mi->font;
            scFont.setPixelSize(qMax(11, QFontMetrics(mi->font).height() - 4));
            const QFontMetrics scFm(scFont);
            const int scWidth = scFm.horizontalAdvance(shortcut);
            const QRect scRect = rtl
                ? QRect(pill.left() + 12, pill.top(), scWidth + 2, pill.height())
                : QRect(pill.right() - 12 - scWidth, pill.top(), scWidth + 2, pill.height());
            painter->setFont(scFont);
            painter->setPen(secondaryText);
            painter->drawText(scRect, Qt::AlignVCenter | (rtl ? Qt::AlignLeft : Qt::AlignRight), shortcut);
            trailPad = scWidth + 28;
        }

        const QRect textRect = rtl
            ? QRect(pill.left() + trailPad, pill.top(),
                    qMax(0, pill.width() - leadPad - trailPad), pill.height())
            : QRect(pill.left() + leadPad, pill.top(),
                    qMax(0, pill.width() - leadPad - trailPad), pill.height());
        painter->setFont(mi->font);
        painter->setPen(primaryText);
        const int mnemonicFlag = (mi->state & State_KeyboardFocusChange)
            ? Qt::TextShowMnemonic : Qt::TextHideMnemonic;
        painter->drawText(textRect,
                          Qt::AlignVCenter | (rtl ? Qt::AlignRight : Qt::AlignLeft) | Qt::TextSingleLine | mnemonicFlag,
                          painter->fontMetrics().elidedText(label, Qt::ElideRight, textRect.width(), mnemonicFlag));
        painter->restore();
    }

private:
    bool m_dark = true;
    bool m_translucent = false;
    QPointer<QMenu> m_owner;
};
}
DesktopMenuLayout::DesktopMenuLayout()
{
    m_view.setTitle(i18nd(domain, "View"));
    useSymbolic(m_view.menuAction(), QStringLiteral("actions/view-grid-symbolic"),
                QStringLiteral("View.svg"));
    m_more.setTitle(i18nd(domain, "Show more options"));
    useSymbolic(m_more.menuAction(), QStringLiteral("actions/wm-show-more-options-symbolic"),
                QStringLiteral("expandtoclassic.svg"),
                QStringLiteral("actions/overflow-menu-symbolic"));
    m_more.setSeparatorsCollapsible(true);
    for (auto *submenu : {&m_view, &m_more}) {
        submenu->setAttribute(Qt::WA_TranslucentBackground, true);
        submenu->setWindowFlag(Qt::NoDropShadowWindowHint, true);
    }
    for (auto *a : {&m_separator1, &m_pasteSeparator, &m_separator2, &m_extensionSeparator, &m_separator3})
        a->setSeparator(true);
}
QAction *DesktopMenuLayout::named(const QList<QAction *> &actions, const QString &name)
{
    for (auto *a : actions) if (usable(a) && a->objectName() == name) return a;
    return nullptr;
}
QAction *DesktopMenuLayout::sortAction(QAction *view)
{
    if (!usable(view) || !view->menu()) return nullptr;
    for (auto *a : view->menu()->actions()) {
        if (!usable(a) || !a->menu()) continue;
        const auto children = a->menu()->actions();
        // KDE ViewPropertiesMenu starts its native sorting submenu with the
        // checkable Unsorted role (data -1). No locale-dependent text matching.
        if (namedIcon(a, QStringLiteral("view-sort"))
            || (!children.isEmpty() && children.first()->isCheckable()
                && children.first()->data().isValid() && children.first()->data().toInt() == -1))
            return a;
    }
    return nullptr;
}
QList<QAction *> DesktopMenuLayout::build(const QList<QAction *> &nativeActions,
                                         QAction *refresh, QAction *personalize,
                                         QAction *undo, QAction *openTerminal)
{
    m_view.clear();
    m_more.clear();
    QSet<QAction *> used;
    QList<QAction *> result;
    auto add = [&](QAction *a) {
        if (usable(a) && !used.contains(a)) {
            result.append(a);
            used.insert(a);
        }
    };
    auto separator = [&](QAction *a) {
        if (!result.isEmpty() && !result.last()->isSeparator()) result.append(a);
    };
    QAction *view = nullptr;
    QAction *sort = nullptr;
    for (auto *a : nativeActions) {
        if ((sort = sortAction(a))) { view = a; break; }
    }
    if (view) {
        for (auto *a : view->menu()->actions())
            if (usable(a) && a != sort) m_view.addAction(a);
        if (!m_view.actions().isEmpty()) add(m_view.menuAction());
        sort->setText(i18nd(domain, "Sort by"));
        useSymbolic(sort, QStringLiteral("actions/view-sort-symbolic"),
                    QStringLiteral("SortBy.svg"));
        add(sort);
        used.insert(view);
    }
    if (refresh) refresh->setText(i18nd(domain, "Refresh"));
    // Use Segoe Fluent Icons U+E72C (view-refresh-symbolic) so Desktop Refresh renders
    // a complete continuous clockwise arc into the top-right arrowhead rather than the
    // gapped/edge-clipped FileExplorerExtensions 16x16 variant.
    useSymbolic(refresh, QStringLiteral("actions/view-refresh-symbolic"));
    add(refresh);
    auto *nextWallpaper = named(nativeActions, QStringLiteral("nextWallpaper"));
    if (usable(nextWallpaper)) {
        nextWallpaper->setText(i18nd(domain, "Next desktop background"));
        useSymbolic(nextWallpaper, QStringLiteral("actions/media-skip-forward-symbolic"),
                    QStringLiteral("windows.nextdesktopimage.svg"));
        add(nextWallpaper);
    }
    separator(&m_separator1);
    auto *paste = named(nativeActions, QStringLiteral("paste"));
    if (paste) {
        paste->setText(i18nd(domain, "Paste"));
        paste->setProperty("wmMenuShowShortcut", true);
    }
    useSymbolic(paste, QStringLiteral("actions/edit-paste-symbolic"),
                QStringLiteral("windows.paste.svg"));
    add(paste);
    separator(&m_pasteSeparator);
    // Windows exposes real undo/redo operations only when they are available.
    // Keep the native actions and their live operation-specific text.
    if (!undo) undo = named(nativeActions, QStringLiteral("undo"));
    if (usable(undo) && undo->isEnabled()) {
        undo->setProperty("wmMenuShowShortcut", true);
        useSymbolic(undo, QStringLiteral("actions/edit-undo-symbolic"),
                    QStringLiteral("windows.undo.svg"));
        add(undo);
    }
    if (undo) used.insert(undo);
    auto *redo = named(nativeActions, QStringLiteral("redo"));
    if (usable(redo) && redo->isEnabled()) {
        redo->setProperty("wmMenuShowShortcut", true);
        useSymbolic(redo, QStringLiteral("actions/edit-redo-symbolic"),
                    QStringLiteral("windows.redo.svg"));
        add(redo);
    }
    if (redo) used.insert(redo);
    auto *newAction = named(nativeActions, QStringLiteral("newMenu"));
    if (newAction) {
        newAction->setText(i18nd(domain, "New"));
        // Preserve genuine folder and MIME file-template icons inside KNewFileMenu.
        if (auto *newSubmenu = newAction->menu())
            newSubmenu->setProperty("wmDesktopMenuPreserveIcons", true);
    }
    useSymbolic(newAction, QStringLiteral("actions/wm-context-new-symbolic"),
                QStringLiteral("windows.newitem.svg"),
                QStringLiteral("actions/document-new-symbolic"));
    add(newAction);
    separator(&m_separator2);
    for (auto *a : nativeActions)
        if (usable(a) && namedIcon(a, QStringLiteral("preferences-desktop-display"))) {
            a->setText(i18nd(domain, "Display settings"));
            useSymbolic(a, QStringLiteral("apps/preferences-desktop-display-symbolic"),
                        QStringLiteral("DisplaySettings.svg"));
            add(a);
            break;
        }
    if (nativeActions.contains(personalize)) {
        personalize->setText(i18nd(domain, "Personalize"));
        useSymbolic(personalize, QStringLiteral("apps/preferences-desktop-theme-symbolic"),
                    QStringLiteral("Personalize.svg"),
                    QStringLiteral("apps/preferences-desktop-wallpaper-symbolic"));
        add(personalize);
    }
    QAction *terminal = named(nativeActions, QStringLiteral("open_terminal"));
    if (!terminal) terminal = named(nativeActions, QStringLiteral("openTerminal"));
    if (!terminal) {
        for (auto *a : nativeActions)
            if (usable(a) && namedIcon(a, QStringLiteral("utilities-terminal"))) {
                terminal = a;
                break;
            }
    }
    if (!terminal) terminal = openTerminal;
    if (usable(terminal) && !used.contains(terminal)) {
        separator(&m_extensionSeparator);
        terminal->setText(i18nd(domain, "Open in Terminal"));
        useSymbolic(terminal, QStringLiteral("actions/utilities-terminal-symbolic"));
        add(terminal);
    }
    bool pendingSeparator = false;
    for (auto *a : nativeActions) {
        if (!a || !a->isVisible() || used.contains(a)) continue;
        if (a->isSeparator()) {
            pendingSeparator = !m_more.actions().isEmpty();
            continue;
        }
        if (pendingSeparator) m_more.addSeparator();
        pendingSeparator = false;
        m_more.addAction(a);
        used.insert(a);
    }
    if (!m_more.actions().isEmpty()) {
        separator(&m_separator3);
        add(m_more.menuAction());
    }
    while (!result.isEmpty() && result.last()->isSeparator()) result.removeLast();
    // Pre-mark all reachable submenus translucent before Qt creates any native
    // Wayland surface; otherwise early-created QWindows default to RGBX and
    // render black corners outside the 8px rounded MenuFlyoutPresenter frame.
    QList<QMenu *> submenus;
    QSet<QMenu *> seenMenus;
    for (auto *a : result) {
        if (a && a->menu() && !seenMenus.contains(a->menu())) {
            seenMenus.insert(a->menu());
            submenus.append(a->menu());
        }
    }
    while (!submenus.isEmpty()) {
        QMenu *sub = submenus.takeLast();
        if (!sub->property("wmDesktopMenuPretranslucent").toBool()
            && !sub->property("wmDesktopMenuStyled").toBool()) {
            sub->setProperty("wmDesktopMenuOriginalTranslucent",
                             sub->testAttribute(Qt::WA_TranslucentBackground));
            sub->setProperty("wmDesktopMenuOriginalNoShadow",
                             sub->windowFlags().testFlag(Qt::NoDropShadowWindowHint));
            sub->setProperty("wmDesktopMenuPretranslucent", true);
        }
        sub->setAttribute(Qt::WA_TranslucentBackground, true);
        if (!sub->isVisible())
            sub->setWindowFlag(Qt::NoDropShadowWindowHint, true);
        for (auto *childAction : sub->actions()) {
            if (childAction && childAction->menu() && !seenMenus.contains(childAction->menu())) {
                seenMenus.insert(childAction->menu());
                submenus.append(childAction->menu());
            }
        }
    }
    return result;
}

bool DesktopMenuLayout::ownsMenu(const QMenu *menu) const
{
    if (!menu) return false;
    QList<const QMenu *> pending{menu};
    QSet<const QMenu *> visited;
    while (!pending.isEmpty()) {
        const auto *current = pending.takeLast();
        if (visited.contains(current)) continue;
        visited.insert(current);
        const auto actions = current->actions();
        if (current == &m_view || current == &m_more
            || actions.contains(m_view.menuAction()) || actions.contains(m_more.menuAction())
            || actions.contains(const_cast<QAction *>(&m_separator1))
            || actions.contains(const_cast<QAction *>(&m_pasteSeparator))
            || actions.contains(const_cast<QAction *>(&m_separator2))
            || actions.contains(const_cast<QAction *>(&m_extensionSeparator))
            || actions.contains(const_cast<QAction *>(&m_separator3))) return true;
        for (auto *owner : current->menuAction()->associatedObjects())
            if (const auto *parentMenu = qobject_cast<QMenu *>(owner)) pending.append(parentMenu);
    }
    return false;
}

bool DesktopMenuLayout::darkMode(const QString &plasmaTheme, const QString &scheme, bool paletteDark)
{
    if (plasmaTheme == QStringLiteral("Windows-modern-light")) return false;
    if (plasmaTheme == QStringLiteral("Windows-modern-dark")) return true;
    if (scheme == QStringLiteral("WindowsModernLight")) return false;
    if (scheme == QStringLiteral("WindowsModernDark")) return true;
    return paletteDark;
}

void DesktopMenuLayout::applyAppearance(QMenu *menu, bool dark, bool translucent, bool panelMenu)
{
    if (!menu) return;
    // The shell's desktop and native panel menus share the same surface.
    // Never change application-wide styles or rewrite panel actions.
    if (!menu->property("wmDesktopMenuStyled").toBool()) {
        menu->setProperty("wmDesktopMenuOriginalStyle", menu->styleSheet());
        menu->setProperty("wmDesktopMenuOriginalPalette", QVariant::fromValue(menu->palette()));
        menu->setProperty("wmDesktopMenuOriginalMinWidth", menu->minimumWidth());
        menu->setProperty("wmDesktopMenuOriginalMargins", QVariant::fromValue(menu->contentsMargins()));
        menu->setProperty("wmDesktopMenuOriginalNoSystemBg",
                          menu->testAttribute(Qt::WA_NoSystemBackground));
        if (!menu->property("wmDesktopMenuPretranslucent").toBool()) {
            menu->setProperty("wmDesktopMenuOriginalTranslucent",
                              menu->testAttribute(Qt::WA_TranslucentBackground));
            menu->setProperty("wmDesktopMenuOriginalNoShadow",
                              menu->windowFlags().testFlag(Qt::NoDropShadowWindowHint));
        }
        menu->setProperty("wmDesktopMenuStyled", true);
    }
    menu->setProperty("wmDesktopMenuDark", dark);
    menu->setProperty("wmDesktopMenuTranslucent", translucent);
    menu->setProperty("wmDesktopMenuPanel", panelMenu);

    menu->setAttribute(Qt::WA_TranslucentBackground, true);
    menu->setAttribute(Qt::WA_NoSystemBackground, true);
    if (!panelMenu && !menu->isVisible())
        menu->setWindowFlag(Qt::NoDropShadowWindowHint, true);
    if (!menu->styleSheet().isEmpty())
        menu->setStyleSheet(QString());

    auto *customStyle = dynamic_cast<DesktopMenuStyle *>(menu->style());
    if (!customStyle) {
        customStyle = new DesktopMenuStyle(dark, translucent, menu);
        // Setting DesktopMenuStyle before/during polish also unpolishes any
        // global Kvantum style and detaches its inset BlurHelper filter.
        menu->setStyle(customStyle);
    } else {
        customStyle->setAppearance(dark, translucent);
    }
    menu->setContentsMargins(0, 0, 0, 0);

    QPalette palette = menu->palette();
    const QColor bg(dark ? "#202020" : "#F9F9F9");
    const QColor windowFill = translucent ? QColor(Qt::transparent) : bg;
    const QColor fg(dark ? "#FFFFFF" : "#1B1B1B");
    const QColor accent = palette.color(QPalette::Highlight);
    palette.setColor(QPalette::Window, windowFill);
    palette.setColor(QPalette::Base, windowFill);
    palette.setColor(QPalette::Button, bg);
    for (const auto role : {QPalette::WindowText, QPalette::Text, QPalette::ButtonText})
        palette.setColor(role, fg);
    menu->setPalette(palette);

    if (!menu->property("wmDesktopMenuPreserveIcons").toBool()) {
        for (auto *action : menu->actions()) setMenuActionIcon(action, dark, accent, panelMenu);
    }

    const int previousMinWidth = menu->property("wmDesktopMenuOriginalMinWidth").toInt();
    menu->setMinimumWidth(panelMenu ? qMax(previousMinWidth, 212) : 212);
    menu->updateGeometry();
    menu->update();
}

void DesktopMenuLayout::restoreAppearance(QMenu *menu)
{
    if (!menu || !menu->property("wmDesktopMenuStyled").toBool()) return;
    const auto previousSheet = menu->property("wmDesktopMenuOriginalStyle").toString();
    const auto palette = menu->property("wmDesktopMenuOriginalPalette").value<QPalette>();
    const int previousMinWidth = menu->property("wmDesktopMenuOriginalMinWidth").toInt();
    const QMargins previousMargins = menu->property("wmDesktopMenuOriginalMargins").value<QMargins>();
    const bool previousNoSystemBg = menu->property("wmDesktopMenuOriginalNoSystemBg").toBool();
    const bool previousTranslucent = menu->property("wmDesktopMenuOriginalTranslucent").toBool();
    const bool previousNoShadow = menu->property("wmDesktopMenuOriginalNoShadow").toBool();
    for (auto *action : menu->actions()) {
        const auto icon = action->property("wmMenuOriginalIcon");
        if (!icon.isValid()) continue;
        const QVariant appliedKey = action->property("wmMenuAppliedIconCacheKey");
        if (!appliedKey.isValid() || action->icon().cacheKey() == appliedKey.toLongLong()) {
            action->setIcon(icon.value<QIcon>());
        }
        action->setProperty("wmMenuOriginalIcon", QVariant());
        action->setProperty("wmMenuOriginalIconName", QVariant());
        action->setProperty("wmMenuAppliedIconCacheKey", QVariant());
    }
    if (auto *customStyle = dynamic_cast<DesktopMenuStyle *>(menu->style())) {
        menu->setStyle(nullptr);
        customStyle->deleteLater();
    }
    menu->setProperty("wmDesktopMenuStyled", QVariant());
    menu->setProperty("wmDesktopMenuDark", QVariant());
    menu->setProperty("wmDesktopMenuTranslucent", QVariant());
    menu->setProperty("wmDesktopMenuPanel", QVariant());
    menu->setProperty("wmDesktopMenuOriginalStyle", QVariant());
    menu->setProperty("wmDesktopMenuOriginalPalette", QVariant());
    menu->setProperty("wmDesktopMenuOriginalMinWidth", QVariant());
    menu->setProperty("wmDesktopMenuOriginalMargins", QVariant());
    menu->setProperty("wmDesktopMenuOriginalNoSystemBg", QVariant());
    menu->setProperty("wmDesktopMenuOriginalTranslucent", QVariant());
    menu->setProperty("wmDesktopMenuOriginalNoShadow", QVariant());
    menu->setProperty("wmDesktopMenuPretranslucent", QVariant());
    menu->setMinimumWidth(previousMinWidth);
    menu->setContentsMargins(previousMargins);
    menu->setAttribute(Qt::WA_NoSystemBackground, previousNoSystemBg);
    menu->setAttribute(Qt::WA_TranslucentBackground, previousTranslucent);
    if (!menu->isVisible())
        menu->setWindowFlag(Qt::NoDropShadowWindowHint, previousNoShadow);
    menu->setStyleSheet(previousSheet);
    menu->setPalette(palette);
}
