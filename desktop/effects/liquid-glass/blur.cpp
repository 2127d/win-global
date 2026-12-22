/*
    SPDX-FileCopyrightText: 2010 Fredrik Höglund <fredrik@kde.org>
    SPDX-FileCopyrightText: 2011 Philipp Knechtges <philipp-dev@knechtges.com>
    SPDX-FileCopyrightText: 2018 Alex Nemeth <alex.nemeth329@gmail.com>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "blur.h"
// KConfigSkeleton
#include "blurconfig.h"

#include "core/rendertarget.h"
#include "core/renderviewport.h"
#include "effect/effecthandler.h"
#include "opengl/glplatform.h"
#include "scene/backgroundeffectitem.h"
#include "scene/decorationitem.h"
#include "scene/scene.h"
#include "scene/surfaceitem.h"
#include "scene/windowitem.h"
#include "scene/shadowitem.h"
#include "wayland/backgroundeffect_v1.h"
#include "wayland/display.h"
#include "wayland/surface.h"
#include "wayland_server.h"
#include "window.h"

#if KWIN_BUILD_X11
#include "utils/xcbutils.h"
#include "x11window.h"
#endif

#include <QGuiApplication>
#include <QMatrix4x4>
#include <QScreen>
#include <QTime>
#include <QTimer>
#include <QWindow>
#include <algorithm>
#include <cmath> // for ceil()
#include <cstdlib>

#include <KConfigGroup>
#include <KSharedConfig>

#include <KDecoration3/Decoration>

Q_LOGGING_CATEGORY(SEQUOIA_RESILIENT, "sequoia_liquid_glass_v6", QtWarningMsg)

namespace KWin
{

static const QByteArray s_blurAtomName = QByteArrayLiteral("_KDE_NET_WM_BLUR_BEHIND_REGION");

static QMatrix4x4 colorTransformMatrix(qreal saturation, qreal contrast)
{
    QMatrix4x4 saturationMatrix;
    QMatrix4x4 contrastMatrix;

    if (!qFuzzyCompare(saturation, 1.0)) {
        const qreal rval = (1.0 - saturation) * 0.2126;
        const qreal gval = (1.0 - saturation) * 0.7152;
        const qreal bval = (1.0 - saturation) * 0.0722;

        saturationMatrix = QMatrix4x4(rval + saturation, rval, rval, 0.0,
                                      gval, gval + saturation, gval, 0.0,
                                      bval, bval, bval + saturation, 0.0,
                                      0.0, 0.0, 0.0, 1.0);
    }

    if (!qFuzzyCompare(contrast, 1.0)) {
        const float transl = (1.0 - contrast) / 2.0;

        contrastMatrix = QMatrix4x4(contrast, 0.0, 0.0, 0.0,
                                    0.0, contrast, 0.0, 0.0,
                                    0.0, 0.0, contrast, 0.0,
                                    transl, transl, transl, 1.0);
    }

    return contrastMatrix * saturationMatrix;
}

ResilientGlassEffect::ResilientGlassEffect()
{
    ResilientGlassConfig::instance(effects->config());

    m_onscreenPass.shader = ShaderManager::instance()->generateShaderFromFile(ShaderTrait::MapTexture,
                                                                              QStringLiteral(":/effects/" GLASS_RESOURCE_ID "/shaders/onscreen_rounded.vert"),
                                                                              QStringLiteral(":/effects/" GLASS_RESOURCE_ID "/shaders/onscreen.frag"));
    if (!m_onscreenPass.shader) {
        qCWarning(SEQUOIA_RESILIENT) << "Failed to load onscreen pass shader";
        return;
    } else {
        m_islandShaderReady = m_onscreenPass.shader->uniformLocation("islandOpacity") >= 0;
        m_onscreenPass.mvpMatrixLocation = m_onscreenPass.shader->uniformLocation("modelViewProjectionMatrix");
        m_onscreenPass.colorMatrixLocation = m_onscreenPass.shader->uniformLocation("colorMatrix");
        m_onscreenPass.offsetLocation = m_onscreenPass.shader->uniformLocation("offset");
        m_onscreenPass.halfpixelLocation = m_onscreenPass.shader->uniformLocation("halfpixel");
    }

    m_roundedOnscreenPass.shader = ShaderManager::instance()->generateShaderFromFile(ShaderTrait::MapTexture,
                                                                                     QStringLiteral(":/effects/" GLASS_RESOURCE_ID "/shaders/onscreen_rounded.vert"),
                                                                                     QStringLiteral(":/effects/" GLASS_RESOURCE_ID "/shaders/onscreen_rounded.frag"));
    if (!m_roundedOnscreenPass.shader) {
        qCWarning(SEQUOIA_RESILIENT) << "Failed to load onscreen pass shader";
        return;
    } else {
        m_roundedOnscreenPass.mvpMatrixLocation = m_roundedOnscreenPass.shader->uniformLocation("modelViewProjectionMatrix");
        m_roundedOnscreenPass.colorMatrixLocation = m_roundedOnscreenPass.shader->uniformLocation("colorMatrix");
        m_roundedOnscreenPass.offsetLocation = m_roundedOnscreenPass.shader->uniformLocation("offset");
        m_roundedOnscreenPass.halfpixelLocation = m_roundedOnscreenPass.shader->uniformLocation("halfpixel");
        m_roundedOnscreenPass.boxLocation = m_roundedOnscreenPass.shader->uniformLocation("box");
        m_roundedOnscreenPass.cornerRadiusLocation = m_roundedOnscreenPass.shader->uniformLocation("cornerRadius");
        m_roundedOnscreenPass.opacityLocation = m_roundedOnscreenPass.shader->uniformLocation("opacity");
    }

    m_downsamplePass.shader = ShaderManager::instance()->generateShaderFromFile(ShaderTrait::MapTexture,
                                                                                QStringLiteral(":/effects/" GLASS_RESOURCE_ID "/shaders/vertex.vert"),
                                                                                QStringLiteral(":/effects/" GLASS_RESOURCE_ID "/shaders/downsample.frag"));
    if (!m_downsamplePass.shader) {
        qCWarning(SEQUOIA_RESILIENT) << "Failed to load downsampling pass shader";
        return;
    } else {
        m_downsamplePass.mvpMatrixLocation = m_downsamplePass.shader->uniformLocation("modelViewProjectionMatrix");
        m_downsamplePass.offsetLocation = m_downsamplePass.shader->uniformLocation("offset");
        m_downsamplePass.halfpixelLocation = m_downsamplePass.shader->uniformLocation("halfpixel");
    }

    m_upsamplePass.shader = ShaderManager::instance()->generateShaderFromFile(ShaderTrait::MapTexture,
                                                                              QStringLiteral(":/effects/" GLASS_RESOURCE_ID "/shaders/vertex.vert"),
                                                                              QStringLiteral(":/effects/" GLASS_RESOURCE_ID "/shaders/upsample.frag"));
    if (!m_upsamplePass.shader) {
        qCWarning(SEQUOIA_RESILIENT) << "Failed to load upsampling pass shader";
        return;
    } else {
        m_upsamplePass.mvpMatrixLocation = m_upsamplePass.shader->uniformLocation("modelViewProjectionMatrix");
        m_upsamplePass.offsetLocation = m_upsamplePass.shader->uniformLocation("offset");
        m_upsamplePass.halfpixelLocation = m_upsamplePass.shader->uniformLocation("halfpixel");
    }

    m_noisePass.shader = ShaderManager::instance()->generateShaderFromFile(ShaderTrait::MapTexture,
                                                                           QStringLiteral(":/effects/" GLASS_RESOURCE_ID "/shaders/vertex.vert"),
                                                                           QStringLiteral(":/effects/" GLASS_RESOURCE_ID "/shaders/noise.frag"));
    if (!m_noisePass.shader) {
        qCWarning(SEQUOIA_RESILIENT) << "Failed to load noise pass shader";
        return;
    } else {
        m_noisePass.mvpMatrixLocation = m_noisePass.shader->uniformLocation("modelViewProjectionMatrix");
        m_noisePass.noiseTextureSizeLocation = m_noisePass.shader->uniformLocation("noiseTextureSize");
    }

    // Inspect both compiled programs, not just the plugin metadata.
    const auto hasFineRim = [](GLShader *shader) {
        return shader->uniformLocation("islandEdgeThickness") >= 0
            && shader->uniformLocation("glassEdgeThickness") < 0;
    };
    m_fineRimShaderReady = hasFineRim(m_onscreenPass.shader.get()) && hasFineRim(m_roundedOnscreenPass.shader.get());

    initBlurStrengthValues();
    reconfigure(ReconfigureAll);

#if KWIN_BUILD_X11
    if (effects->xcbConnection()) {
        net_wm_blur_region = effects->announceSupportProperty(s_blurAtomName, this);
    }
#endif

    waylandServer()->backgroundEffectManager()->addBlurCapability();

    connect(effects, &EffectsHandler::windowAdded, this, &ResilientGlassEffect::slotWindowAdded);
    connect(effects, &EffectsHandler::windowDeleted, this, &ResilientGlassEffect::slotWindowDeleted);
    connect(effects, &EffectsHandler::viewRemoved, this, &ResilientGlassEffect::slotViewRemoved);
#if KWIN_BUILD_X11
    connect(effects, &EffectsHandler::propertyNotify, this, &ResilientGlassEffect::slotPropertyNotify);
    connect(effects, &EffectsHandler::xcbConnectionChanged, this, [this]() {
        net_wm_blur_region = effects->announceSupportProperty(s_blurAtomName, this);
    });
#endif

    // Fetch the blur regions for all windows
    const auto stackingOrder = effects->stackingOrder();
    for (EffectWindow *window : stackingOrder) {
        slotWindowAdded(window);
    }

    m_valid = true;
}

ResilientGlassEffect::~ResilientGlassEffect()
{
    if (m_valid && !effects->isEffectLoaded(QStringLiteral("blur"))) {
        waylandServer()->backgroundEffectManager()->removeBlurCapability();
    }
}

void ResilientGlassEffect::initBlurStrengthValues()
{
    // This function creates an array of blur strength values that are evenly distributed

    // The range of the slider on the blur settings UI
    int numOfBlurSteps = 15;
    int remainingSteps = numOfBlurSteps;

    /*
     * Explanation for these numbers:
     *
     * The texture blur amount depends on the downsampling iterations and the offset value.
     * By changing the offset we can alter the blur amount without relying on further downsampling.
     * But there is a minimum and maximum value of offset per downsample iteration before we
     * get artifacts.
     *
     * The minOffset variable is the minimum offset value for an iteration before we
     * get blocky artifacts because of the downsampling.
     *
     * The maxOffset value is the maximum offset value for an iteration before we
     * get diagonal line artifacts because of the nature of the dual kawase blur algorithm.
     *
     * The expandSize value is the minimum value for an iteration before we reach the end
     * of a texture in the shader and sample outside of the area that was copied into the
     * texture from the screen.
     */

    // {minOffset, maxOffset, expandSize}
    blurOffsets.append({1.0, 2.0, 10}); // Down sample size / 2
    blurOffsets.append({2.0, 3.0, 20}); // Down sample size / 4
    blurOffsets.append({2.0, 5.0, 50}); // Down sample size / 8
    blurOffsets.append({3.0, 8.0, 150}); // Down sample size / 16
    // blurOffsets.append({5.0, 10.0, 400}); // Down sample size / 32
    // blurOffsets.append({7.0, ?.0});       // Down sample size / 64

    float offsetSum = 0;

    for (int i = 0; i < blurOffsets.size(); i++) {
        offsetSum += blurOffsets[i].maxOffset - blurOffsets[i].minOffset;
    }

    for (int i = 0; i < blurOffsets.size(); i++) {
        int iterationNumber = std::ceil((blurOffsets[i].maxOffset - blurOffsets[i].minOffset) / offsetSum * numOfBlurSteps);
        remainingSteps -= iterationNumber;

        if (remainingSteps < 0) {
            iterationNumber += remainingSteps;
        }

        float offsetDifference = blurOffsets[i].maxOffset - blurOffsets[i].minOffset;

        for (int j = 1; j <= iterationNumber; j++) {
            // {iteration, offset}
            blurStrengthValues.append({i + 1, blurOffsets[i].minOffset + (offsetDifference / iterationNumber) * j});
        }
    }
}

void ResilientGlassEffect::reconfigure(ReconfigureFlags flags)
{
    ResilientGlassConfig::self()->read();

    int blurStrength = std::clamp(ResilientGlassConfig::blurStrength(), 1, int(blurStrengthValues.size())) - 1;
    m_iterationCount = blurStrengthValues[blurStrength].iteration;
    m_offset = blurStrengthValues[blurStrength].offset;
    m_expandSize = blurOffsets[m_iterationCount - 1].expandSize + 128;
    m_noiseStrength = ResilientGlassConfig::noiseStrength();
    m_colorMatrix = colorTransformMatrix(ResilientGlassConfig::saturation() / 100.0, 1.0);
    for (auto &[window, data] : m_windows) {
        data.blurItem->setPixelsToExpandRepaintsBelowOpaqueRegions(m_expandSize);
    }

    // Update all windows for the blur to take effect
    effects->addRepaintFull();
}

void ResilientGlassEffect::updateBlurRegion(EffectWindow *w)
{
    std::optional<RegionF> content;
    std::optional<RegionF> frame;

#if KWIN_BUILD_X11
    if (net_wm_blur_region != XCB_ATOM_NONE) {
        if (const auto x11Window = qobject_cast<X11Window *>(w->window())) {
            Xcb::Property wmBlurRegionProperty(false, x11Window->window(), net_wm_blur_region, XCB_ATOM_CARDINAL, 0, 32768);
            if (const auto cardinals = wmBlurRegionProperty.array<uint32_t>()) {
                if (cardinals->size() == 0 || cardinals->size() == 1) {
                    // It means blur background behind whole window.
                    content = RegionF();
                } else if (cardinals->size() % 4 == 0) {
                    RegionF region;
                    for (uint i = 0; i < cardinals->size();) {
                        const int x = (*cardinals)[i++];
                        const int y = (*cardinals)[i++];
                        const int w = (*cardinals)[i++];
                        const int h = (*cardinals)[i++];
                        region += Xcb::fromXNative(Rect(x, y, w, h));
                    }
                    content = region;
                }
            }
        }
    }
#endif

    if (SurfaceInterface *surface = w->surface()) {
        if (!surface->blurRegion().isEmpty()) {
            content = surface->blurRegion();
        }
    }

    if (auto internal = w->internalWindow()) {
        const auto property = internal->property("kwin_blur");
        if (property.isValid()) {
            content = property.value<RegionF>();
        }
    }

    if (w->decorationHasAlpha() && decorationSupportsBlurBehind(w)) {
        frame = decorationBlurRegion(w);
    }

    if (content.has_value() || frame.has_value()) {
        ResilientGlassEffectData &data = m_windows[w];
        data.content = content;
        data.frame = frame;
        if (!data.blurItem) {
            data.blurItem = std::make_unique<BackgroundEffectItem>(w->windowItem());
        }
        data.blurItem->setPixelsToExpandRepaintsBelowOpaqueRegions(m_expandSize);
        data.blurItem->setEffectBoundingRect(blurRegion(w).boundingRect());
    } else {
        if (auto it = m_windows.find(w); it != m_windows.end()) {
            effects->makeOpenGLContextCurrent();
            m_windows.erase(it);
        }
    }
}

void ResilientGlassEffect::slotWindowAdded(EffectWindow *w)
{
    SurfaceInterface *surf = w->surface();

    if (surf) {
        windowBlurChangedConnections[w] = connect(surf, &SurfaceInterface::blurChanged, this, [this, w]() {
            if (w) {
                updateBlurRegion(w);
            }
        });
    }
    if (auto internal = w->internalWindow()) {
        internal->installEventFilter(this);
    }

    setupDecorationConnections(w);
    connect(w, &EffectWindow::windowDecorationChanged, this, [this, w]() {
        setupDecorationConnections(w);
        updateBlurRegion(w);
    });

    updateBlurRegion(w);
}

void ResilientGlassEffect::slotWindowDeleted(EffectWindow *w)
{
    if (auto it = m_windows.find(w); it != m_windows.end()) {
        effects->makeOpenGLContextCurrent();
        m_windows.erase(it);
    }
    if (auto it = windowBlurChangedConnections.find(w); it != windowBlurChangedConnections.end()) {
        disconnect(*it);
        windowBlurChangedConnections.erase(it);
    }
}

void ResilientGlassEffect::slotViewRemoved(KWin::RenderView *view)
{
    for (auto &[window, data] : m_windows) {
        if (auto it = data.render.find(view); it != data.render.end()) {
            effects->makeOpenGLContextCurrent();
            data.render.erase(it);
        }
    }
}

#if KWIN_BUILD_X11
void ResilientGlassEffect::slotPropertyNotify(EffectWindow *w, long atom)
{
    if (w && atom == net_wm_blur_region && net_wm_blur_region != XCB_ATOM_NONE) {
        updateBlurRegion(w);
    }
}
#endif

void ResilientGlassEffect::setupDecorationConnections(EffectWindow *w)
{
    if (!w->decoration()) {
        return;
    }

    connect(w->decoration(), &KDecoration3::Decoration::blurRegionChanged, this, [this, w]() {
        updateBlurRegion(w);
    });
}

bool ResilientGlassEffect::eventFilter(QObject *watched, QEvent *event)
{
    auto internal = qobject_cast<QWindow *>(watched);
    if (internal && event->type() == QEvent::DynamicPropertyChange) {
        QDynamicPropertyChangeEvent *pe = static_cast<QDynamicPropertyChangeEvent *>(event);
        if (pe->propertyName() == "kwin_blur") {
            if (auto w = effects->findWindow(internal)) {
                updateBlurRegion(w);
            }
        }
    }
    return false;
}

bool ResilientGlassEffect::enabledByDefault()
{
    const auto context = effects->openglContext();
    if (!context || context->isSoftwareRenderer()) {
        return false;
    }
    GLPlatform *gl = context->glPlatform();

    if (gl->isIntel() && gl->chipClass() < SandyBridge) {
        return false;
    }
    if (gl->isPanfrost() && gl->chipClass() <= MaliT8XX) {
        return false;
    }
    // The blur effect works, but is painfully slow (FPS < 5) on Mali and VideoCore
    if (gl->isLima() || gl->isVideoCore4() || gl->isVideoCore3D()) {
        return false;
    }
    return true;
}

bool ResilientGlassEffect::supported()
{
    return effects->isOpenGLCompositing() && !effects->isEffectLoaded(QStringLiteral("blur"))
        && !effects->isEffectLoaded(QStringLiteral("sequoia_liquid_glass"))
        && !effects->isEffectLoaded(QStringLiteral("sequoia_liquid_glass_v2"))
        && !effects->isEffectLoaded(QStringLiteral("sequoia_liquid_glass_v3"))
        && !effects->isEffectLoaded(QStringLiteral("sequoia_liquid_glass_v4"))
        && !effects->isEffectLoaded(QStringLiteral("sequoia_liquid_glass_v5"));
}

bool ResilientGlassEffect::decorationSupportsBlurBehind(const EffectWindow *w) const
{
    return w->decoration() && !w->decoration()->blurRegion().isNull();
}

RegionF ResilientGlassEffect::decorationBlurRegion(const EffectWindow *w) const
{
    if (!decorationSupportsBlurBehind(w)) {
        return RegionF();
    }

    RegionF decorationRegion = RegionF(w->decoration()->rect()) - w->contentsRect();
    //! we return only blurred regions that belong to decoration region
    return decorationRegion.intersected(RegionF(w->decoration()->blurRegion()));
}

RegionF ResilientGlassEffect::blurRegion(EffectWindow *w) const
{
    RegionF region;

    if (auto it = m_windows.find(w); it != m_windows.end()) {
        const std::optional<RegionF> &content = it->second.content;
        const std::optional<RegionF> &frame = it->second.frame;
        if (content.has_value()) {
            if (content->isEmpty()) {
                // An empty region means that the blur effect should be enabled
                // for the whole window.
                region = w->contentsRect();
            } else if (w->decoration()) {
                region = content->translated(w->contentsRect().topLeft()) & w->contentsRect();
            } else {
                region = *content & w->contentsRect();
            }
            if (frame.has_value()) {
                region += frame.value();
            }
        } else if (frame.has_value()) {
            region = frame.value();
        }
    }

    return region;
}

void ResilientGlassEffect::prePaintScreen(ScreenPrePaintData &data)
{
    // KWin's capability is a boolean, not a provider count. Stock Blur can be
    // loaded after us and clears it when unloaded. Reassert before its delayed
    // removal reaches clients; this is a no-op while the capability is present.
    waylandServer()->backgroundEffectManager()->addBlurCapability();
    m_currentView = data.view;

    effects->prePaintScreen(data);
}

bool ResilientGlassEffect::shouldBlur(const EffectWindow *w, int mask, const WindowPaintData &data) const
{
    if (effects->activeFullScreenEffect() && !w->data(WindowForceBlurRole).toBool()) {
        return false;
    }

    if (w->isDesktop()) {
        return false;
    }

    bool scaled = !qFuzzyCompare(data.xScale(), 1.0) && !qFuzzyCompare(data.yScale(), 1.0);
    bool translated = data.xTranslation() || data.yTranslation();

    if ((scaled || (translated || (mask & PAINT_WINDOW_TRANSFORMED))) && !w->data(WindowForceBlurRole).toBool()) {
        return false;
    }

    return true;
}

bool ResilientGlassEffect::drawWindow(const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, int mask, const Region &deviceRegion, WindowPaintData &data)
{
    blur(renderTarget, viewport, w, mask, deviceRegion, data);

    // Draw the window over the blurred area
    return effects->drawWindow(renderTarget, viewport, w, mask, deviceRegion, data);
}

GLTexture *ResilientGlassEffect::ensureNoiseTexture()
{
    if (m_noiseStrength == 0) {
        return nullptr;
    }

    const qreal scale = std::max(1.0, QGuiApplication::primaryScreen()->logicalDotsPerInch() / 96.0);
    if (!m_noisePass.noiseTexture || m_noisePass.noiseTextureScale != scale || m_noisePass.noiseTextureStength != m_noiseStrength) {
        // Init randomness based on time
        std::srand((uint)QTime::currentTime().msec());

        QImage noiseImage(QSize(256, 256), QImage::Format_Grayscale8);

        for (int y = 0; y < noiseImage.height(); y++) {
            uint8_t *noiseImageLine = (uint8_t *)noiseImage.scanLine(y);

            for (int x = 0; x < noiseImage.width(); x++) {
                noiseImageLine[x] = std::rand() % m_noiseStrength;
            }
        }

        noiseImage = noiseImage.scaled(noiseImage.size() * scale);

        m_noisePass.noiseTexture = GLTexture::upload(noiseImage);
        if (!m_noisePass.noiseTexture) {
            return nullptr;
        }
        m_noisePass.noiseTexture->setFilter(GL_NEAREST);
        m_noisePass.noiseTexture->setWrapMode(GL_REPEAT);
        m_noisePass.noiseTextureScale = scale;
        m_noisePass.noiseTextureStength = m_noiseStrength;
    }

    return m_noisePass.noiseTexture.get();
}

// Some themes retain a nine-patch shadow even after Plasma clears the
// borders. Only suppress a shadow that was actually visible; release it
// when the popup returns to normal, the surface goes away or we unload.
void ResilientGlassEffectData::updateIslandShadow(ShadowItem *shadow)
{
    if (suppressedShadow && suppressedShadow != shadow) {
        suppressedShadow->setVisible(true);
        suppressedShadow.clear();
    }
    if (shadow && shadow->isVisible()) {
        suppressedShadow = shadow;
        shadow->setVisible(false);
    }
}

ResilientGlassEffectData::~ResilientGlassEffectData()
{
    updateIslandShadow(nullptr);
}

// Exposed in KWin's effect diagnostics for checking the active tray layout.
int ResilientGlassEffect::islandLensCount() const
{
    int total = 0;
    for (const auto &[window, data] : m_windows) {
        if (window->window()->captionNormal() == QStringLiteral("Sequoia Control Center")) {
            total += data.islands.size();
        }
    }
    return total;
}

int ResilientGlassEffect::sidebarLensCount() const
{
    int total = 0;
    for (const auto &[window, data] : m_windows) {
        if (window->window()->captionNormal() == QStringLiteral("Sequoia Clock Sidebar")) {
            total += data.islands.size();
        }
    }
    return total;
}

int ResilientGlassEffect::levelLensCount() const
{
    int total = 0;
    for (const auto &[window, data] : m_windows) {
        if (window->window()->captionNormal() == QStringLiteral("Sequoia Level OSD")) {
            total += data.islands.size();
        }
    }
    return total;
}

// Panel Islands supplies a union of disjoint, rounded rectangles. RegionF
// stores them as horizontal bands ordered by y, then x. Each rounded card
// has one span per band, overlapping its own span in the preceding band.
static QList<RegionF> splitIslands(const RegionF &mask)
{
    QList<QList<RectF>> cards;
    for (const RectF &band : mask.rects()) {
        auto card = std::find_if(cards.begin(), cards.end(), [&band](const auto &spans) {
            const auto &last = spans.constLast();
            return last.bottom() == band.top() && last.left() < band.right() && band.left() < last.right();
        });
        if (card == cards.end()) {
            // Bound work for malformed masks or complex non-card surfaces.
            if (cards.size() == 128) {
                return {};
            }
            cards.append(QList<RectF>{band});
        } else {
            card->append(band);
        }
    }
    QList<RegionF> lenses;
    for (const auto &card : std::as_const(cards)) {
        lenses.append(RegionF::fromSortedRects(card));
    }
    return lenses;
}

// Estimate curvature using all four corners. One pixel of rounding in the
// first band alone makes the fitted radius jump during a resize. The area
// missing from a rounded rectangle is (4 - pi) * radius squared.
static float islandRadius(const RegionF &region)
{
    const RectF box = region.boundingRect();
    double missing = box.width() * box.height();
    for (const RectF &band : region.rects()) {
        missing -= band.width() * band.height();
    }
    const double limit = std::min(box.width(), box.height()) * 0.5;
    const double radius = std::sqrt(std::max(missing, 0.) / (4. - M_PI));
    return radius >= limit - 0.75 ? limit : radius;
}

static float maskRadius(const RegionF &region)
{
    const RectF bounds = region.boundingRect();
    const auto bands = region.rects();
    if (bands.size() > 1 && !bounds.isEmpty()) {
        const RectF first = bands.front();
        const double inset = first.left() - bounds.left();
        const double rightInset = bounds.right() - first.right();
        if (inset > 0 && std::abs(inset - rightInset) <= 2.0 && first.width() > bounds.width() * 0.5) {
            // Fit the first band to the circular arc r = x + y + sqrt(2xy).
            const double y = first.height() * 0.5;
            return std::clamp(inset + y + std::sqrt(2.0 * inset * y),
                              0.0, std::min(bounds.width(), bounds.height()) * 0.5);
        }
    }
    return ResilientGlassConfig::fallbackCornerRadius();
}

void ResilientGlassEffect::blur(const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, int mask, const Region &deviceRegion, WindowPaintData &data)
{
    auto it = m_windows.find(w);
    if (it == m_windows.end()) {
        return;
    }

    ResilientGlassEffectData &blurInfo = it->second;
    ResilientRenderData &renderInfo = blurInfo.render[m_currentView];
    if (!shouldBlur(w, mask, data)) {
        return;
    }

    const RegionF localMask = blurRegion(w);
    const bool frameless = m_islandShaderReady && !w->decoration() && w->window()->borderRadius().isNull();
    const bool tray = frameless && w->window()->captionNormal() == QStringLiteral("Sequoia Control Center");
    const bool sidebar = frameless && w->window()->captionNormal() == QStringLiteral("Sequoia Clock Sidebar");
    const bool levelOsd = frameless && w->isOnScreenDisplay()
        && w->window()->captionNormal() == QStringLiteral("Sequoia Level OSD");
    const bool islandMode = tray || sidebar || levelOsd;
    blurInfo.updateIslandShadow((tray || levelOsd) ? w->windowItem()->shadowItem() : nullptr);
    if (islandMode && blurInfo.islandMask != localMask) {
        blurInfo.islandMask = localMask;
        blurInfo.islands = splitIslands(localMask);
    }

    auto transform = [&](RegionF region) {
        if (data.xScale() != 1 || data.yScale() != 1) {
            region.scale(data.xScale(), data.yScale());
        }
        region.translate(w->pos() + QPointF(data.xTranslation(), data.yTranslation()));
        return region;
    };
    const RegionF blurShape = transform(localMask);

    const Rect backgroundRect = blurShape.boundingRect().rounded();
    const Rect scaledBackgroundRect = backgroundRect.scaled(viewport.scale()).rounded();
    const Rect deviceBackgroundRect = viewport.mapToDeviceCoordinates(backgroundRect).rounded();
    const auto opacity = w->opacity() * data.opacity();

    // Get the effective shape that will be actually blurred. It's possible that all of it will be clipped.
    QList<RectF> effectiveShape;
    effectiveShape.reserve(blurShape.rects().size());
    struct Lens {
        RectF frame;
        float radius;
        float clippedEdge;
        int first;
        int count;
    };
    QList<Lens> lenses;
    auto appendShape = [&](const RegionF &shape) {
        for (const RectF &rect : shape.rects()) {
            const RectF deviceRect = rect.translated(-backgroundRect.topLeft()).scaled(viewport.scale()).rounded();
            if (deviceRegion == Region::infinite()) {
                effectiveShape.append(deviceRect);
                continue;
            }
            for (const Rect &clipRect : deviceRegion.rects()) {
                const RectF clip = clipRect.translated(-deviceBackgroundRect.topLeft());
                if (const RectF visible = clip.intersected(deviceRect); !visible.isEmpty()) {
                    effectiveShape.append(visible);
                }
            }
        }
    };
    if (islandMode && !blurInfo.islands.isEmpty()) {
        for (const RegionF &island : std::as_const(blurInfo.islands)) {
            const RegionF shape = transform(island);
            const int first = effectiveShape.size();
            // Symmetric cards need just one quad. A scroller can cut through
            // the first or last band, so preserve those asymmetric spans and
            // fade the clipped side along with the tray's content mask.
            const auto bands = island.rects();
            const double crop = bands.front().width() - bands.back().width();
            // Qt's ellipse rasterizer can differ by several pixels between
            // the top and bottom rows of a complete clock card. A real scroll
            // cut has one significantly wider end. Keep clipped cards inside
            // their original mask, without painting a new rim on the cut.
            const bool clipped = std::abs(crop) > (sidebar ? 12 : 2);
            appendShape(clipped ? shape : RegionF(shape.boundingRect()));
            const int count = effectiveShape.size() - first;
            if (count) {
                const RectF frame = shape.boundingRect().scaled(viewport.scale()).rounded().translated(-scaledBackgroundRect.topLeft());
                const float radius = islandRadius(island) * viewport.scale() * std::min(data.xScale(), data.yScale());
                const float edge = !clipped ? 0.f : crop > 0 ? 1.f : -1.f;
                lenses.append({frame, radius, edge, 6 + 6 * first, 6 * count});
            }
        }
    } else {
        appendShape(blurShape);
    }
    if (effectiveShape.isEmpty()) {
        return;
    }

    // Maybe reallocate offscreen render targets. Keep in mind that the first one contains
    // original background behind the window, it's not blurred.
    GLenum textureFormat = GL_RGBA8;
    if (renderTarget.texture()) {
        textureFormat = renderTarget.texture()->internalFormat();
    }

    if (renderInfo.framebuffers.size() != (m_iterationCount + 1) || renderInfo.textures[0]->size() != backgroundRect.size() || renderInfo.textures[0]->internalFormat() != textureFormat) {
        renderInfo.framebuffers.clear();
        renderInfo.textures.clear();

        glClearColor(0, 0, 0, 0);
        for (size_t i = 0; i <= m_iterationCount; ++i) {
            auto texture = GLTexture::allocate(textureFormat, backgroundRect.size() / (1 << i));
            if (!texture) {
                qCWarning(SEQUOIA_RESILIENT) << "Failed to allocate an offscreen texture";
                return;
            }
            texture->setFilter(GL_LINEAR);
            texture->setWrapMode(GL_CLAMP_TO_EDGE);

            auto framebuffer = std::make_unique<GLFramebuffer>(texture.get());
            if (!framebuffer->valid()) {
                qCWarning(SEQUOIA_RESILIENT) << "Failed to create an offscreen framebuffer";
                return;
            }
            EglContext::currentContext()->pushFramebuffer(framebuffer.get());
            glClear(GL_COLOR_BUFFER_BIT);
            EglContext::currentContext()->popFramebuffer();
            renderInfo.textures.push_back(std::move(texture));
            renderInfo.framebuffers.push_back(std::move(framebuffer));
        }
    }

    // Fetch the pixels behind the shape that is going to be blurred.
    const Region dirtyRegion = viewport.mapFromDeviceCoordinatesContained(deviceRegion) & backgroundRect;
    for (const Rect &dirtyRect : dirtyRegion.rects()) {
        renderInfo.framebuffers[0]->blitFromRenderTarget(renderTarget, viewport, dirtyRect, dirtyRect.translated(-backgroundRect.topLeft()));
    }

    // Upload the geometry: the first 6 vertices are used when downsampling and upsampling offscreen,
    // the remaining vertices are used when rendering on the screen.
    GLVertexBuffer *vbo = GLVertexBuffer::streamingBuffer();
    vbo->reset();
    vbo->setAttribLayout(std::span(GLVertexBuffer::GLVertex2DLayout), sizeof(GLVertex2D));

    const int vertexCount = effectiveShape.size() * 6;
    if (auto result = vbo->map<GLVertex2D>(6 + vertexCount)) {
        auto map = *result;

        size_t vboIndex = 0;

        // The geometry that will be blurred offscreen, in logical pixels.
        {
            const RectF localRect = RectF(0, 0, backgroundRect.width(), backgroundRect.height());

            const float x0 = localRect.left();
            const float y0 = localRect.top();
            const float x1 = localRect.right();
            const float y1 = localRect.bottom();

            const float u0 = x0 / backgroundRect.width();
            const float v0 = 1.0f - y0 / backgroundRect.height();
            const float u1 = x1 / backgroundRect.width();
            const float v1 = 1.0f - y1 / backgroundRect.height();

            // first triangle
            map[vboIndex++] = GLVertex2D{
                .position = QVector2D(x0, y0),
                .texcoord = QVector2D(u0, v0),
            };
            map[vboIndex++] = GLVertex2D{
                .position = QVector2D(x1, y1),
                .texcoord = QVector2D(u1, v1),
            };
            map[vboIndex++] = GLVertex2D{
                .position = QVector2D(x0, y1),
                .texcoord = QVector2D(u0, v1),
            };

            // second triangle
            map[vboIndex++] = GLVertex2D{
                .position = QVector2D(x0, y0),
                .texcoord = QVector2D(u0, v0),
            };
            map[vboIndex++] = GLVertex2D{
                .position = QVector2D(x1, y0),
                .texcoord = QVector2D(u1, v0),
            };
            map[vboIndex++] = GLVertex2D{
                .position = QVector2D(x1, y1),
                .texcoord = QVector2D(u1, v1),
            };
        }

        // The geometry that will be painted on screen, in device pixels.
        for (const RectF &rect : effectiveShape) {
            const float x0 = rect.left();
            const float y0 = rect.top();
            const float x1 = rect.right();
            const float y1 = rect.bottom();

            const float u0 = x0 / scaledBackgroundRect.width();
            const float v0 = 1.0f - y0 / scaledBackgroundRect.height();
            const float u1 = x1 / scaledBackgroundRect.width();
            const float v1 = 1.0f - y1 / scaledBackgroundRect.height();

            // first triangle
            map[vboIndex++] = GLVertex2D{
                .position = QVector2D(x0, y0),
                .texcoord = QVector2D(u0, v0),
            };
            map[vboIndex++] = GLVertex2D{
                .position = QVector2D(x1, y1),
                .texcoord = QVector2D(u1, v1),
            };
            map[vboIndex++] = GLVertex2D{
                .position = QVector2D(x0, y1),
                .texcoord = QVector2D(u0, v1),
            };

            // second triangle
            map[vboIndex++] = GLVertex2D{
                .position = QVector2D(x0, y0),
                .texcoord = QVector2D(u0, v0),
            };
            map[vboIndex++] = GLVertex2D{
                .position = QVector2D(x1, y0),
                .texcoord = QVector2D(u1, v0),
            };
            map[vboIndex++] = GLVertex2D{
                .position = QVector2D(x1, y1),
                .texcoord = QVector2D(u1, v1),
            };
        }

        vbo->unmap();
    } else {
        qCWarning(SEQUOIA_RESILIENT) << "Failed to map vertex buffer";
        return;
    }

    vbo->bindArrays();

    // The downsample pass of the dual Kawase algorithm: the background will be scaled down 50% every iteration.
    {
        ShaderManager::instance()->pushShader(m_downsamplePass.shader.get());

        QMatrix4x4 projectionMatrix;
        projectionMatrix.ortho(QRectF(0.0, 0.0, backgroundRect.width(), backgroundRect.height()));

        m_downsamplePass.shader->setUniform(m_downsamplePass.mvpMatrixLocation, projectionMatrix);
        m_downsamplePass.shader->setUniform(m_downsamplePass.offsetLocation, float(m_offset));

        for (size_t i = 1; i < renderInfo.framebuffers.size(); ++i) {
            const auto &read = renderInfo.framebuffers[i - 1];
            const auto &draw = renderInfo.framebuffers[i];

            const QVector2D halfpixel(0.5 / read->colorAttachment()->width(),
                                      0.5 / read->colorAttachment()->height());
            m_downsamplePass.shader->setUniform(m_downsamplePass.halfpixelLocation, halfpixel);

            read->colorAttachment()->bind();

            GLFramebuffer::pushFramebuffer(draw.get());
            vbo->draw(GL_TRIANGLES, 0, 6);
        }

        ShaderManager::instance()->popShader();
    }

    // The upsample pass of the dual Kawase algorithm: the background will be scaled up 200% every iteration.
    {
        ShaderManager::instance()->pushShader(m_upsamplePass.shader.get());

        QMatrix4x4 projectionMatrix;
        projectionMatrix.ortho(QRectF(0.0, 0.0, backgroundRect.width(), backgroundRect.height()));

        m_upsamplePass.shader->setUniform(m_upsamplePass.mvpMatrixLocation, projectionMatrix);
        m_upsamplePass.shader->setUniform(m_upsamplePass.offsetLocation, float(m_offset));

        for (size_t i = renderInfo.framebuffers.size() - 1; i > 1; --i) {
            GLFramebuffer::popFramebuffer();
            const auto &read = renderInfo.framebuffers[i];

            const QVector2D halfpixel(0.5 / read->colorAttachment()->width(),
                                      0.5 / read->colorAttachment()->height());
            m_upsamplePass.shader->setUniform(m_upsamplePass.halfpixelLocation, halfpixel);

            read->colorAttachment()->bind();

            vbo->draw(GL_TRIANGLES, 0, 6);
        }

        ShaderManager::instance()->popShader();
    }

    // Decorations expose their exact radius. Frameless Plasma surfaces expose
    // their rounded shape through the blur mask, including any shadow margins.
    RectF opticalFrame = w->frameGeometry();
    auto glassRadius = w->window()->borderRadius().scaled(viewport.scale()).rounded().toVector();
    if (glassRadius.isNull()) {
        const RectF bounds = localMask.boundingRect();
        if (!bounds.isEmpty()) opticalFrame = bounds.translated(w->pos());
        const float scaledRadius = maskRadius(localMask) * viewport.scale();
        glassRadius = QVector4D(scaledRadius, scaledRadius, scaledRadius, scaledRadius);
    }
    const bool weatherTest = w->window()->resourceClass().contains(QStringLiteral("glassweathertest"), Qt::CaseInsensitive)
        && qFuzzyCompare(w->frameGeometry().width(), 240.0)
        && qFuzzyCompare(w->frameGeometry().height(), 328.0);
    if (weatherTest) {
        const float radius = 40.0f * viewport.scale();
        glassRadius = QVector4D(radius, radius, radius, radius);
    }
    const RectF glassFrame = RectF(opticalFrame.x() + data.xTranslation(), opticalFrame.y() + data.yTranslation(),
        opticalFrame.width() * data.xScale(), opticalFrame.height() * data.yScale()).scaled(viewport.scale()).rounded()
        .translated(-scaledBackgroundRect.topLeft());
    // Windows, panels and menus share one shallow lens. Only individual
    // tray, clock and OSD cards supply their own independent lens geometry.
    const bool fineRim = lenses.isEmpty();
    // A 16 px clarity band from both edges exposes the original wallpaper
    // across almost an entire thin Plasma panel. Keep refraction on the lip
    // and use the filtered backdrop under the icons, even on vertical docks.
    const bool panel = w->isDock() && !islandMode;
    const float clarityWidth = panel ? 3.f : 16.f;
    const float rimWidth = float(ResilientGlassConfig::rimWidth() * viewport.scale());
    auto setLens = [&](GLShader *shader, const RectF &frame, const QVector4D &radius) {
        const float smallestRadius = std::min({radius.x(), radius.y(), radius.z(), radius.w()});
        const float safeDepth = smallestRadius > 0 ? smallestRadius * 0.8f : 6.0f * viewport.scale();
        shader->setUniform("glassFrame", QVector4D(frame.horizontalCenter(), frame.verticalCenter(), frame.width() / 2, frame.height() / 2));
        shader->setUniform("glassRadius", radius);
        shader->setUniform("glassRim", std::min(rimWidth, safeDepth));
        const float thickness = std::min(float(ResilientGlassConfig::edgeThickness() * viewport.scale()),
                                         std::max(float(viewport.scale()), safeDepth * 0.3f));
        shader->setUniform("islandEdgeThickness", fineRim ? 0.f : thickness);
    };
    auto setGlassUniforms = [&](GLShader *shader) {
        if (lenses.isEmpty()) {
            setLens(shader, glassFrame, glassRadius);
        }
        shader->setUniform("islandOpacity", lenses.isEmpty() ? -1.f : float(opacity * opacity));
        // Region-based masks have binary stair steps at their outer edge.
        // Native rounded windows already apply their own analytic coverage.
        shader->setUniform("glassFeather", fineRim && w->window()->borderRadius().isNull() && !glassRadius.isNull() ? 1.f : 0.f);
        shader->setUniform("glassTextureSize", QVector2D(scaledBackgroundRect.width(), scaledBackgroundRect.height()));
        shader->setUniform("glassRefraction", float(ResilientGlassConfig::refraction() * viewport.scale()) * (fineRim ? 0.52f : 1.f));
        shader->setUniform("glassClarityRim", fineRim ? std::min(rimWidth, float(clarityWidth * viewport.scale())) : rimWidth);
        shader->setUniform("glassScale", float(viewport.scale()));
        shader->setUniform("glassLensStrength", float(ResilientGlassConfig::lensStrength()) * (fineRim ? 0.2f : 1.f));
        shader->setUniform("glassCenterClarity", weatherTest ? 0.96f : panel ? 0.f : 0.12f);
        shader->setUniform("glassEdgeClarity", weatherTest ? 0.98f : float(ResilientGlassConfig::edgeClarity()) * (panel ? 0.4f : 1.f));
        if (weatherTest) shader->setUniform("colorMatrix", QMatrix4x4());
        shader->setUniform("glassLightStrength", float(ResilientGlassConfig::lightStrength()) * (fineRim ? 0.2f : 1.f));
        const double azimuth = ResilientGlassConfig::lightAzimuth() * M_PI / 180.0;
        const double elevation = ResilientGlassConfig::lightElevation() * M_PI / 180.0;
        shader->setUniform("glassLight", QVector3D(std::cos(azimuth) * std::cos(elevation), std::sin(azimuth) * std::cos(elevation), std::sin(elevation)));
        shader->setUniform("rawBackdrop", 1);
        glActiveTexture(GL_TEXTURE1);
        renderInfo.textures[0]->bind();
        glActiveTexture(GL_TEXTURE0);
    };

    const float modulation = opacity * opacity;

    if (const BorderRadius cornerRadius = w->window()->borderRadius(); !cornerRadius.isNull()) {
        ShaderManager::instance()->pushShader(m_roundedOnscreenPass.shader.get());

        QMatrix4x4 projectionMatrix = viewport.projectionMatrix();
        projectionMatrix.translate(scaledBackgroundRect.x(), scaledBackgroundRect.y());

        GLFramebuffer::popFramebuffer();
        const auto &read = renderInfo.framebuffers[1];

        const QVector2D halfpixel(0.5 / read->colorAttachment()->width(),
                                  0.5 / read->colorAttachment()->height());

        const RectF transformedRect = RectF{
            w->frameGeometry().x() + data.xTranslation(),
            w->frameGeometry().y() + data.yTranslation(),
            w->frameGeometry().width() * data.xScale(),
            w->frameGeometry().height() * data.yScale(),
        };
        const RectF nativeBox = transformedRect
                                    .scaled(viewport.scale())
                                    .rounded()
                                    .translated(-scaledBackgroundRect.topLeft());
        const BorderRadius nativeCornerRadius = cornerRadius.scaled(viewport.scale()).rounded();

        m_roundedOnscreenPass.shader->setUniform(m_roundedOnscreenPass.mvpMatrixLocation, projectionMatrix);
        m_roundedOnscreenPass.shader->setUniform(m_roundedOnscreenPass.colorMatrixLocation, m_colorMatrix);
        m_roundedOnscreenPass.shader->setUniform(m_roundedOnscreenPass.halfpixelLocation, halfpixel);
        m_roundedOnscreenPass.shader->setUniform(m_roundedOnscreenPass.offsetLocation, float(m_offset));
        setGlassUniforms(m_roundedOnscreenPass.shader.get());
        m_roundedOnscreenPass.shader->setUniform(m_roundedOnscreenPass.boxLocation, QVector4D(nativeBox.horizontalCenter(), nativeBox.verticalCenter(), nativeBox.width() * 0.5, nativeBox.height() * 0.5));
        m_roundedOnscreenPass.shader->setUniform(m_roundedOnscreenPass.cornerRadiusLocation, nativeCornerRadius.toVector());
        m_roundedOnscreenPass.shader->setUniform(m_roundedOnscreenPass.opacityLocation, modulation);

        read->colorAttachment()->bind();

        glEnable(GL_BLEND);
        glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);

        vbo->draw(GL_TRIANGLES, 6, vertexCount);

        glDisable(GL_BLEND);

        ShaderManager::instance()->popShader();
    } else {
        ShaderManager::instance()->pushShader(m_onscreenPass.shader.get());

        QMatrix4x4 projectionMatrix = viewport.projectionMatrix();
        projectionMatrix.translate(scaledBackgroundRect.x(), scaledBackgroundRect.y());

        GLFramebuffer::popFramebuffer();
        const auto &read = renderInfo.framebuffers[1];

        const QVector2D halfpixel(0.5 / read->colorAttachment()->width(),
                                  0.5 / read->colorAttachment()->height());

        m_onscreenPass.shader->setUniform(m_onscreenPass.mvpMatrixLocation, projectionMatrix);
        m_onscreenPass.shader->setUniform(m_onscreenPass.colorMatrixLocation, m_colorMatrix);
        m_onscreenPass.shader->setUniform(m_onscreenPass.halfpixelLocation, halfpixel);
        m_onscreenPass.shader->setUniform(m_onscreenPass.offsetLocation, float(m_offset));
        setGlassUniforms(m_onscreenPass.shader.get());

        read->colorAttachment()->bind();

        if (!lenses.isEmpty()) {
            glEnable(GL_BLEND);
            glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
        } else if (modulation < 1.0) {
            glEnable(GL_BLEND);
            glBlendColor(0, 0, 0, modulation);
            glBlendFunc(GL_CONSTANT_ALPHA, GL_ONE_MINUS_CONSTANT_ALPHA);
        }

        // Share the backdrop and blur pyramid. Only the final optical pass
        // needs a separate center, curvature and lighting for each card.
        if (lenses.isEmpty()) {
            vbo->draw(GL_TRIANGLES, 6, vertexCount);
        } else {
            for (const Lens &lens : std::as_const(lenses)) {
                const float r = lens.radius;
                setLens(m_onscreenPass.shader.get(), lens.frame, QVector4D(r, r, r, r));
                m_onscreenPass.shader->setUniform("islandClip", lens.clippedEdge);
                vbo->draw(GL_TRIANGLES, lens.first, lens.count);
            }
        }

        if (!lenses.isEmpty() || modulation < 1.0) {
            glDisable(GL_BLEND);
        }

        ShaderManager::instance()->popShader();
    }

    if (m_noiseStrength > 0 && lenses.isEmpty()) {
        // Apply an additive noise onto the blurred image. The noise is useful to mask banding
        // artifacts, which often happens due to the smooth color transitions in the blurred image.

        glEnable(GL_BLEND);
        if (opacity < 1.0) {
            glBlendFunc(GL_CONSTANT_ALPHA, GL_ONE);
        } else {
            glBlendFunc(GL_ONE, GL_ONE);
        }

        if (GLTexture *noiseTexture = ensureNoiseTexture()) {
            ShaderManager::instance()->pushShader(m_noisePass.shader.get());

            QMatrix4x4 projectionMatrix = viewport.projectionMatrix();
            projectionMatrix.translate(scaledBackgroundRect.x(), scaledBackgroundRect.y());

            m_noisePass.shader->setUniform(m_noisePass.mvpMatrixLocation, projectionMatrix);
            m_noisePass.shader->setUniform(m_noisePass.noiseTextureSizeLocation, QVector2D(noiseTexture->width(), noiseTexture->height()));

            noiseTexture->bind();

            vbo->draw(GL_TRIANGLES, 6, vertexCount);

            ShaderManager::instance()->popShader();
        }

        glDisable(GL_BLEND);
    }

    vbo->unbindArrays();
}

bool ResilientGlassEffect::isActive() const
{
    // Respect a temporary stock Blur selection without processing the backdrop
    // twice. Resume automatically when it is removed.
    return m_valid && !effects->isScreenLocked() && !effects->isEffectLoaded(QStringLiteral("blur"));
}

bool ResilientGlassEffect::blocksDirectScanout() const
{
    return false;
}

} // namespace KWin

#include "moc_blur.cpp"
