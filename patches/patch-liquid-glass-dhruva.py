#!/usr/bin/env python3
"""Idempotently patch liquid-glass and dhruva runtime files.

Patches applied:
  1. liquid-glass: install dist/extraPopupGlassManager.js (copied, self-contained) and wire
     ExtraPopupGlassManager into extension.js (real GLSL glass for Super+Space
     SwitcherPopup, Dhruva dock right-click menus, CoverflowAltTab title pills,
     and system ModalDialogs).
  2. dhruva: render window thumbnails in WindowThumbnailBuilder.js at exact
     proportional desktop shape (aspect ratio + corner radius: 0px for
     maximized/fullscreen, proportionally scaled radius for floating windows)
     with a Clutter.ShaderEffect (ThumbnailFrameEffect) that clips the window
     clone and composites a crisp 1px border directly over the outermost pixel
     for zero gap under fractional scaling; also keep PeekManager.js aligned 1:1.

Usage:
  patch-liquid-glass-dhruva.py           # apply patches (idempotent, backs up once)
  patch-liquid-glass-dhruva.py --check   # exit 0 if all patches applied, 1 otherwise
"""

from __future__ import annotations

import shutil
import sys
from pathlib import Path

HOME = Path.home()
REPO_ROOT = Path(__file__).resolve().parent.parent
EXT_DIR = HOME / ".local/share/gnome-shell/extensions"

LG_EXT = EXT_DIR / "liquid-glass@thinkingcoding1231.gmail.com"
LG_MAIN_JS = LG_EXT / "extension.js"
LG_EXTRA_SRC = REPO_ROOT / "patches/extraPopupGlassManager.js"
LG_EXTRA_DST = LG_EXT / "dist/extraPopupGlassManager.js"

DH_EXT = EXT_DIR / "dhruva@narkagni"
DH_THUMB_JS = DH_EXT / "src/ui/context-menu/WindowThumbnailBuilder.js"
DH_PEEK_JS = DH_EXT / "src/core/PeekManager.js"
DH_CSS = DH_EXT / "stylesheet.css"

LG_IMPORT_OLD = "import {OsdManager} from './dist/osdManager.js';"
LG_IMPORT_NEW = (
    "import {OsdManager} from './dist/osdManager.js';\n"
    "import {ExtraPopupGlassManager} from './dist/extraPopupGlassManager.js';"
)

LG_SETUP_OLD = "    this._osdManager.setup();"
LG_SETUP_NEW = (
    "    this._osdManager.setup();\n"
    "\n"
    "    this._extraPopupGlassManager = new ExtraPopupGlassManager(path, this._settings, this._logger);\n"
    "    this._extraPopupGlassManager.setup();"
)

LG_DISABLE_OLD = "    this._osdManager?.cleanup();"
LG_DISABLE_NEW = (
    "    this._extraPopupGlassManager?.cleanup();\n"
    "    this._extraPopupGlassManager = null;\n"
    "\n"
    "    this._osdManager?.cleanup();"
)

DH_THUMB_IMPORTS_OLD = """import St from 'gi://St';
import Clutter from 'gi://Clutter';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import { gettext as _ } from 'resource:///org/gnome/shell/extensions/extension.js';"""

DH_THUMB_IMPORTS_NEW = """import St from 'gi://St';
import Cogl from 'gi://Cogl';
import Pango from 'gi://Pango';
import GObject from 'gi://GObject';
import Clutter from 'gi://Clutter';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import { PACKAGE_VERSION } from 'resource:///org/gnome/shell/misc/config.js';
import { gettext as _ } from 'resource:///org/gnome/shell/extensions/extension.js';

const SHELL_MAJOR = parseInt(PACKAGE_VERSION.split('.')[0], 10);
const USE_STATIC_SNIPPET = SHELL_MAJOR >= 51;

const THUMB_FRAME_DECL = `
    uniform sampler2D cogl_sampler;
    uniform float u_w;
    uniform float u_h;
    uniform float u_r;
    uniform float u_border_w;
    uniform float u_border_a;

    float sdRoundedBox(vec2 p, vec2 b, float r) {
        vec2 q = abs(p) - b + vec2(r);
        return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
    }
`;

const THUMB_FRAME_BODY = `
    vec2 uv = cogl_tex_coord_in[0].st;
    vec2 size = vec2(max(1.0, u_w), max(1.0, u_h));
    vec2 halfBox = size * 0.5;
    float r = clamp(u_r, 0.0, min(halfBox.x, halfBox.y));
    float sd = sdRoundedBox(uv * size - halfBox, halfBox, r);
    float outerMask = 1.0 - smoothstep(-0.5, 0.5, sd);
    if (outerMask <= 0.001) {
        cogl_color_out = vec4(0.0);
        return;
    }
    vec4 color = texture2D(cogl_sampler, uv);
    float bw = max(1.0, u_border_w);
    float borderMask = smoothstep(-bw - 0.5, -bw + 0.5, sd);
    float ba = clamp(u_border_a, 0.0, 1.0) * borderMask;
    vec3 rgb = color.rgb * (1.0 - ba) + vec3(ba);
    float a = color.a * (1.0 - ba) + ba;
    cogl_color_out = vec4(rgb, a) * outerMask;
`;

const THUMB_FRAME_FRAG = `
${THUMB_FRAME_DECL}

void main() {
${THUMB_FRAME_BODY}
}
`;

function createThumbnailFrameSnippet() {
    const snippet = Cogl.Snippet.new(Cogl.SnippetHook.FRAGMENT, THUMB_FRAME_DECL, null);
    snippet.set_replace(THUMB_FRAME_BODY);
    return snippet;
}

const ThumbnailFrameBase = USE_STATIC_SNIPPET
    ? GObject.registerClass({ GTypeName: 'DhruvaThumbnailFrameBase' },
        class DhruvaThumbnailFrameBase extends Clutter.ShaderEffect {
            vfunc_get_static_snippet() {
                return createThumbnailFrameSnippet();
            }
        })
    : Clutter.ShaderEffect;

const ThumbnailFrameEffect = GObject.registerClass({ GTypeName: 'DhruvaThumbnailFrameEffect' },
class DhruvaThumbnailFrameEffect extends ThumbnailFrameBase {
    _init(logicalW, logicalH, cornerRadius, borderAlpha = 0.22) {
        super._init();
        if (!USE_STATIC_SNIPPET)
            this.set_shader_source(THUMB_FRAME_FRAG);

        this._w = Math.max(1, logicalW);
        this._h = Math.max(1, logicalH);
        this._r = Math.max(0, cornerRadius);
        this._borderA = borderAlpha;

        this._lastTw = -1;
        this._lastTh = -1;
        this._lastR = -1;
        this._lastBw = -1;
        this._lastBa = -1;
    }

    _setFloatUniform(name, val) {
        const gval = new GObject.Value();
        gval.init(GObject.TYPE_FLOAT);
        gval.set_float(val);
        this.set_uniform_value(name, gval);
    }

    setBorderAlpha(alpha) {
        const clamped = Math.max(0, Math.min(1, alpha));
        if (this._borderA === clamped) return;
        this._borderA = clamped;
        this._lastBa = -1;
        this.queue_repaint();
    }

    vfunc_paint_target(...args) {
        const pipeline = this.get_pipeline();
        if (pipeline)
            pipeline.set_layer_filters(0, Cogl.PipelineFilter.LINEAR, Cogl.PipelineFilter.LINEAR);

        const tex = this.get_texture();
        if (tex) {
            const tw = Math.max(1, tex.get_width());
            const th = Math.max(1, tex.get_height());
            const rs = this._w > 0 ? tw / this._w : 1.0;
            const r = this._r * rs;
            const bw = Math.max(1.0, rs);
            const ba = this._borderA;

            if (tw !== this._lastTw) {
                this._lastTw = tw;
                this._setFloatUniform('u_w', tw);
            }
            if (th !== this._lastTh) {
                this._lastTh = th;
                this._setFloatUniform('u_h', th);
            }
            if (r !== this._lastR) {
                this._lastR = r;
                this._setFloatUniform('u_r', r);
            }
            if (bw !== this._lastBw) {
                this._lastBw = bw;
                this._setFloatUniform('u_border_w', bw);
            }
            if (ba !== this._lastBa) {
                this._lastBa = ba;
                this._setFloatUniform('u_border_a', ba);
            }
        }

        super.vfunc_paint_target(...args);
    }
});"""

DH_CLONE_OLD = """function createThumbnailCard(menu, win, customSize, thumbScroll, onWindowClosed) {
    const card = new St.Widget({ layout_manager: new Clutter.BinLayout(), reactive: true });
    const thumbBtn = new St.Button({
        reactive: true,
        x_expand: true,
        y_expand: true,
        style_class: 'context-menu-thumb-btn'
    });

    const compPrivate = win.get_compositor_private();
    if (compPrivate) {
        const clone = new Clutter.Clone({ source: compPrivate, reactive: false });
        const rect = win.get_frame_rect();
        const w = Math.max(1, rect.width || 1);
        const h = Math.max(1, rect.height || 1);
        let thumbW = customSize;
        let thumbH = (h / w) * thumbW;
        if (thumbH > customSize * 0.8) {
            thumbH = customSize * 0.8;
            thumbW = (w / h) * thumbH;
        }
        clone.set_size(thumbW, thumbH);
        thumbBtn.set_child(new St.Bin({ child: clone, style: 'border-radius: 6px; overflow: hidden;' }));
    }

    let winTitleText = win.get_title() || _('Window');
    if (winTitleText.length > MAX_TITLE_LEN) {
        winTitleText = `${winTitleText.substring(0, 18)}...`;
    }
    const titleLbl = new St.Label({ text: winTitleText, style_class: 'context-menu-thumb-title', reactive: false });
    const labelBin = new St.Bin({
        child: titleLbl,
        x_align: Clutter.ActorAlign.FILL,
        y_align: Clutter.ActorAlign.END,
        x_expand: true,
        y_expand: true,
        style_class: 'context-menu-thumb-title-bin'
    });"""

DH_CLONE_NEW = """function createThumbnailCard(menu, win, customSize, thumbScroll, onWindowClosed) {
    const frameRect = win.get_frame_rect();
    const bufRect = (typeof win.get_buffer_rect === 'function' ? win.get_buffer_rect() : frameRect) || frameRect;
    const w = Math.max(1, frameRect.width || 1);
    const h = Math.max(1, frameRect.height || 1);
    const bufW = Math.max(w, bufRect.width || w);
    const bufH = Math.max(h, bufRect.height || h);
    const insetL = Math.max(0, frameRect.x - bufRect.x);
    const insetT = Math.max(0, frameRect.y - bufRect.y);
    const scale = Math.min(customSize / w, (customSize * 0.8) / h);
    const thumbW = Math.max(1, Math.round(w * scale));
    const thumbH = Math.max(1, Math.round(h * scale));
    const scaleX = thumbW / w;
    const scaleY = thumbH / h;
    const isMaxOrFull = Boolean(
        (win.is_maximized && win.is_maximized()) ||
        (win.maximized_horizontally && win.maximized_vertically) ||
        (win.is_fullscreen && win.is_fullscreen())
    );
    const cornerRadius = isMaxOrFull ? 0.0 : Math.max(2.0, Math.min(6.0, 12.0 * scale));
    const roundedCorner = Math.round(cornerRadius);

    const card = new St.Widget({
        layout_manager: new Clutter.BinLayout(),
        reactive: true,
        width: thumbW,
        height: thumbH,
        clip_to_allocation: true,
        x_align: Clutter.ActorAlign.CENTER,
        y_align: Clutter.ActorAlign.CENTER,
    });
    const thumbBtn = new St.Button({
        reactive: true,
        width: thumbW,
        height: thumbH,
        x_expand: false,
        y_expand: false,
        style_class: 'context-menu-thumb-btn',
        style: `border-radius: ${roundedCorner}px; border: none; padding: 0; background-color: transparent;`,
    });

    let frameEffect = null;
    const compPrivate = win.get_compositor_private();
    if (compPrivate) {
        const clone = new Clutter.Clone({ source: compPrivate, reactive: false });
        clone.set_size(Math.ceil(bufW * scaleX), Math.ceil(bufH * scaleY));
        clone.set_position(-Math.round(insetL * scaleX), -Math.round(insetT * scaleY));
        const innerClip = new St.Widget({
            width: thumbW,
            height: thumbH,
            clip_to_allocation: true,
        });
        innerClip.add_child(clone);
        const cropBox = new St.Widget({
            width: thumbW,
            height: thumbH,
            clip_to_allocation: true,
        });
        cropBox.add_child(innerClip);
        frameEffect = new ThumbnailFrameEffect(thumbW, thumbH, cornerRadius, 0.22);
        cropBox.add_effect(frameEffect);
        thumbBtn.set_child(cropBox);
    }

    let winTitleText = win.get_title() || _('Window');
    if (winTitleText.length > MAX_TITLE_LEN) {
        winTitleText = `${winTitleText.substring(0, 18)}...`;
    }
    const titleRadius = Math.max(0, roundedCorner - 1);
    const titleLbl = new St.Label({
        text: winTitleText,
        x_expand: true,
        style_class: 'context-menu-thumb-title',
        style: `border-radius: 0 0 ${titleRadius}px ${titleRadius}px; padding: 4px 8px;`,
        reactive: false,
    });
    titleLbl.clutter_text.ellipsize = Pango.EllipsizeMode.END;
    const labelBin = new St.Bin({
        child: titleLbl,
        width: thumbW,
        x_align: Clutter.ActorAlign.FILL,
        y_align: Clutter.ActorAlign.END,
        x_expand: false,
        y_expand: false,
        style_class: 'context-menu-thumb-title-bin',
        style: 'padding: 0 1px 1px 1px;',
    });"""

DH_HOVER_OLD = """    card.connectObject('enter-event', () => {
        controlsBox.ease({ opacity: 255, duration: 200, mode: Clutter.AnimationMode.EASE_OUT_BACK });
        titleLbl.ease({ opacity: 0, duration: 150 });
        thumbBtn.set_style('border-radius: 10px; background-color: rgba(255,255,255,0.15); border: 1px solid rgba(255,255,255,0.6); transition-duration: 150ms;');
        if (menu.peekManager) menu.peekManager.startPeek(win);
        return Clutter.EVENT_PROPAGATE;
    }, menu);

    card.connectObject('leave-event', () => {
        controlsBox.ease({ opacity: 0, duration: 150, mode: Clutter.AnimationMode.EASE_IN_QUAD });
        titleLbl.ease({ opacity: 255, duration: 150 });
        thumbBtn.set_style('border-radius: 10px; background-color: rgba(255,255,255,0.05); border: 1px solid rgba(255,255,255,0.08); transition-duration: 150ms;');
        if (menu.peekManager) menu.peekManager.stopPeek();
        return Clutter.EVENT_PROPAGATE;
    }, menu);"""

DH_HOVER_NEW = """    card.connectObject('enter-event', () => {
        controlsBox.ease({ opacity: 255, duration: 200, mode: Clutter.AnimationMode.EASE_OUT_BACK });
        titleLbl.ease({ opacity: 0, duration: 150 });
        if (frameEffect) frameEffect.setBorderAlpha(0.65);
        if (menu.peekManager) menu.peekManager.startPeek(win);
        return Clutter.EVENT_PROPAGATE;
    }, menu);

    card.connectObject('leave-event', () => {
        controlsBox.ease({ opacity: 0, duration: 150, mode: Clutter.AnimationMode.EASE_IN_QUAD });
        titleLbl.ease({ opacity: 255, duration: 150 });
        if (frameEffect) frameEffect.setBorderAlpha(0.22);
        if (menu.peekManager) menu.peekManager.stopPeek();
        return Clutter.EVENT_PROPAGATE;
    }, menu);"""

DH_SCROLL_OLD = """    const thumbScroll = new St.ScrollView({
        vscrollbar_policy: St.PolicyType.NEVER,
        hscrollbar_policy: windows.length > 2 ? St.PolicyType.AUTOMATIC : St.PolicyType.NEVER,
        enable_mouse_scrolling: true, 
        overlay_scrollbars: true, 
        style_class: 'context-menu-thumb-scroll',
        style: scrollStyle
    });"""

DH_SCROLL_NEW = """    const thumbScroll = new St.ScrollView({
        vscrollbar_policy: St.PolicyType.NEVER,
        hscrollbar_policy: windows.length > 2 ? St.PolicyType.AUTOMATIC : St.PolicyType.NEVER,
        enable_mouse_scrolling: true,
        overlay_scrollbars: true,
        x_align: windows.length <= 2 ? Clutter.ActorAlign.CENTER : Clutter.ActorAlign.FILL,
        style_class: 'context-menu-thumb-scroll',
        style: scrollStyle
    });"""

DH_CSS_BTN_OLD = """.context-menu-thumb-btn {
    border-radius: 8px;
    background-color: rgba(255, 255, 255, 0.05);
    transition-duration: 150ms;
    box-shadow: 0 4px 10px rgba(0, 0, 0, 0.3);
}

.context-menu-thumb-btn:hover,
.context-menu-thumb-btn:focus {
    border-radius: 10px;
    background-color: rgba(255, 255, 255, 0.15);
    box-shadow: 0 4px 16px rgba(0, 0, 0, 0.6);
}"""

DH_CSS_BTN_NEW = """.context-menu-thumb-btn {
    border-radius: 0px;
    background-color: transparent;
    border: none;
    padding: 0;
    transition-duration: 150ms;
    box-shadow: 0 4px 10px rgba(0, 0, 0, 0.3);
}

.context-menu-thumb-btn:hover,
.context-menu-thumb-btn:focus {
    border-radius: 0px;
    background-color: transparent;
    border: none;
    padding: 0;
    box-shadow: 0 4px 16px rgba(0, 0, 0, 0.6);
}"""

DH_PEEK_OLD = """        const { monitor } = this.dockUI.monitorManager.getCurrentMonitor();
        const rect = win.get_frame_rect();
        const w = Math.max(1, rect.width || 1);
        const h = Math.max(1, rect.height || 1);

        const scalePercent = Settings.bigPreviewSize;

        const maxW = monitor.width * (scalePercent / 100);
        const maxH = monitor.height * (scalePercent / 100);

        let previewW = w;
        let previewH = h;
        if (previewW > maxW) {
            previewW = maxW;
            previewH = (h / w) * previewW;
        }
        if (previewH > maxH) {
            previewH = maxH;
            previewW = (w / h) * previewH;
        }

        const clone = new Clutter.Clone({
            source: compPrivate,
            reactive: false
        });
        clone.set_size(previewW, previewH);

        const wrapBin = new St.Bin({
            child: clone,
            style: 'border-radius: 14px; overflow: hidden; box-shadow: none;'
        });

        if (this._pendingWrapBin) {
            if (isActorAlive(this._pendingWrapBin)) {
                this._pendingWrapBin.destroy();
            }
            this._pendingWrapBin = null;
        }
        this._pendingWrapBin = wrapBin;

        const targetX = monitor.x + (monitor.width / 2) - (previewW / 2);
        const targetY = monitor.y + (monitor.height / 2) - (previewH / 2);

        if (!isActorAlive(this.bigPreviewContainer)) return;

        const alreadyVisible = this.bigPreviewContainer.opacity > 50;

        this.bigPreviewContainer.remove_all_transitions();

        if (alreadyVisible) {
            this.bigPreviewContainer.ease({
                opacity: 0,
                scale_x: 0.97,
                scale_y: 0.97,
                duration: 160,
                mode: Clutter.AnimationMode.EASE_IN_QUAD,
                onComplete: () => {
                    if (!this._currentTarget || this._pendingWrapBin !== wrapBin) {
                        if (isActorAlive(wrapBin)) {
                            wrapBin.destroy();
                        }
                        return;
                    }

                    this._pendingWrapBin = null;
                    if (!isActorAlive(this.bigPreviewContainer)) return;

                    this.bigPreviewContainer.destroy_all_children();
                    this.bigPreviewContainer.add_child(wrapBin);
                    this.bigPreviewContainer.set_size(previewW, previewH);
                    this.bigPreviewContainer.set_pivot_point(0.5, 0.5);
                    this.bigPreviewContainer.set_position(targetX, targetY + 10);
                    this.bigPreviewContainer.set_scale(0.96, 0.96);

                    this.bigPreviewContainer.ease({
                        opacity: 255,
                        scale_x: 1.0,
                        scale_y: 1.0,
                        y: targetY,
                        duration: this._getPeekSpeed(),
                        mode: Clutter.AnimationMode.EASE_OUT_QUINT
                    });
                }
            });
        } else {
            this._pendingWrapBin = null;
            this.bigPreviewContainer.destroy_all_children();
            this.bigPreviewContainer.add_child(wrapBin);
            this.bigPreviewContainer.set_size(previewW, previewH);
            this.bigPreviewContainer.set_pivot_point(0.5, 0.5);
            this.bigPreviewContainer.set_position(targetX, targetY + 22);
            this.bigPreviewContainer.set_scale(0.94, 0.94);
            this.bigPreviewContainer.opacity = 0;

            this.bigPreviewContainer.ease({
                opacity: 255,
                scale_x: 1.0,
                scale_y: 1.0,
                y: targetY,
                duration: this._getPeekSpeed(),
                mode: Clutter.AnimationMode.EASE_OUT_QUINT
            });
        }"""

DH_PEEK_NEW = """        const { monitor } = this.dockUI.monitorManager.getCurrentMonitor();
        const frameRect = win.get_frame_rect();
        const bufRect = (typeof win.get_buffer_rect === 'function' ? win.get_buffer_rect() : frameRect) || frameRect;
        const isMinimized = Boolean(win.minimized);

        let previewW;
        let previewH;
        let targetX;
        let targetY;
        let wrapBin;

        const clone = new Clutter.Clone({
            source: compPrivate,
            reactive: false
        });

        if (!isMinimized) {
            // Align 1:1 with the real window buffer rect (no offset, no double-exposure shift).
            previewW = Math.max(1, bufRect.width || 1);
            previewH = Math.max(1, bufRect.height || 1);
            targetX = bufRect.x;
            targetY = bufRect.y;
            clone.set_size(previewW, previewH);
            wrapBin = new St.Bin({
                child: clone,
                style: 'background-color: transparent; box-shadow: none;'
            });
        } else {
            // Minimized window: center on monitor and crop GTK4/Wayland CSD shadow margins.
            const w = Math.max(1, frameRect.width || 1);
            const h = Math.max(1, frameRect.height || 1);
            const bufW = Math.max(w, bufRect.width || w);
            const bufH = Math.max(h, bufRect.height || h);
            const insetL = Math.max(0, frameRect.x - bufRect.x);
            const insetT = Math.max(0, frameRect.y - bufRect.y);
            const scalePercent = Settings.bigPreviewSize;
            const maxW = monitor.width * (scalePercent / 100);
            const maxH = monitor.height * (scalePercent / 100);

            previewW = w;
            previewH = h;
            if (previewW > maxW) {
                previewW = maxW;
                previewH = (h / w) * previewW;
            }
            if (previewH > maxH) {
                previewH = maxH;
                previewW = (w / h) * previewH;
            }
            previewW = Math.round(previewW);
            previewH = Math.round(previewH);
            const scaleX = previewW / w;
            const scaleY = previewH / h;
            clone.set_size(Math.round(bufW * scaleX), Math.round(bufH * scaleY));
            clone.set_position(-Math.round(insetL * scaleX), -Math.round(insetT * scaleY));
            const cropBox = new St.Widget({
                width: previewW,
                height: previewH,
                clip_to_allocation: true,
                style: 'border-radius: 14px;',
            });
            cropBox.add_child(clone);
            wrapBin = new St.Bin({
                child: cropBox,
                style: 'border-radius: 14px; overflow: hidden; box-shadow: none;'
            });
            targetX = Math.round(monitor.x + (monitor.width / 2) - (previewW / 2));
            targetY = Math.round(monitor.y + (monitor.height / 2) - (previewH / 2));
        }

        if (this._pendingWrapBin) {
            if (isActorAlive(this._pendingWrapBin)) {
                this._pendingWrapBin.destroy();
            }
            this._pendingWrapBin = null;
        }
        this._pendingWrapBin = wrapBin;

        if (!isActorAlive(this.bigPreviewContainer)) return;

        const alreadyVisible = this.bigPreviewContainer.opacity > 50;

        this.bigPreviewContainer.remove_all_transitions();

        const showPreview = () => {
            this._pendingWrapBin = null;
            if (!isActorAlive(this.bigPreviewContainer)) return;
            this.bigPreviewContainer.destroy_all_children();
            this.bigPreviewContainer.add_child(wrapBin);
            this.bigPreviewContainer.set_size(previewW, previewH);
            this.bigPreviewContainer.set_pivot_point(0.5, 0.5);
            this.bigPreviewContainer.set_position(targetX, isMinimized ? targetY + 12 : targetY);
            this.bigPreviewContainer.set_scale(isMinimized ? 0.96 : 1.0, isMinimized ? 0.96 : 1.0);
            this.bigPreviewContainer.opacity = 0;

            this.bigPreviewContainer.ease({
                opacity: 255,
                scale_x: 1.0,
                scale_y: 1.0,
                y: targetY,
                duration: isMinimized ? this._getPeekSpeed() : 160,
                mode: isMinimized ? Clutter.AnimationMode.EASE_OUT_QUINT : Clutter.AnimationMode.EASE_OUT_QUAD
            });
        };

        if (alreadyVisible) {
            this.bigPreviewContainer.ease({
                opacity: 0,
                scale_x: isMinimized ? 0.97 : 1.0,
                scale_y: isMinimized ? 0.97 : 1.0,
                duration: 120,
                mode: Clutter.AnimationMode.EASE_IN_QUAD,
                onComplete: () => {
                    if (!this._currentTarget || this._pendingWrapBin !== wrapBin) {
                        if (isActorAlive(wrapBin)) wrapBin.destroy();
                        return;
                    }
                    showPreview();
                }
            });
        } else {
            showPreview();
        }"""


def backup_once(path: Path) -> None:
    bak = path.with_suffix(path.suffix + ".pre-local-patch.bak")
    if not bak.exists():
        shutil.copy2(path, bak)


def check_extra_module() -> bool:
    return (
        LG_EXTRA_DST.is_file()
        and not LG_EXTRA_DST.is_symlink()
        and LG_EXTRA_DST.read_bytes() == LG_EXTRA_SRC.read_bytes()
    )


def apply_replacements(path: Path, pairs: list[tuple[str, str]], check_only: bool) -> bool:
    text = path.read_text(encoding="utf-8")
    all_applied = all(new in text for _, new in pairs)
    if check_only:
        return all_applied
    if all_applied:
        return True

    bak = path.with_suffix(path.suffix + ".pre-local-patch.bak")
    if all(new in text or old in text for old, new in pairs):
        backup_once(path)
        updated = text
    elif bak.exists():
        updated = bak.read_text(encoding="utf-8")
    else:
        backup_once(path)
        updated = text

    for old, new in pairs:
        if new in updated:
            continue
        if old not in updated:
            raise RuntimeError(f"Expected anchor not found in {path}:\n{old[:160]!r}")
        if updated.count(old) != 1:
            raise RuntimeError(f"Anchor matched multiple times in {path}:\n{old[:160]!r}")
        updated = updated.replace(old, new, 1)

    path.write_text(updated, encoding="utf-8")
    return True


def main() -> int:
    check_only = "--check" in sys.argv[1:]
    if not LG_EXTRA_SRC.exists():
        print(f"ERROR: missing source file {LG_EXTRA_SRC}", file=sys.stderr)
        return 1

    if check_only:
        ok_extra = check_extra_module()
        ok_lg = apply_replacements(
            LG_MAIN_JS,
            [(LG_IMPORT_OLD, LG_IMPORT_NEW), (LG_SETUP_OLD, LG_SETUP_NEW), (LG_DISABLE_OLD, LG_DISABLE_NEW)],
            check_only=True,
        )
        ok_dh_js = apply_replacements(
            DH_THUMB_JS,
            [
                (DH_THUMB_IMPORTS_OLD, DH_THUMB_IMPORTS_NEW),
                (DH_CLONE_OLD, DH_CLONE_NEW),
                (DH_HOVER_OLD, DH_HOVER_NEW),
                (DH_SCROLL_OLD, DH_SCROLL_NEW),
            ],
            check_only=True,
        )
        ok_dh_peek = apply_replacements(DH_PEEK_JS, [(DH_PEEK_OLD, DH_PEEK_NEW)], check_only=True)
        ok_dh_css = apply_replacements(DH_CSS, [(DH_CSS_BTN_OLD, DH_CSS_BTN_NEW)], check_only=True)
        status = {
            "liquid-glass extraPopupGlassManager.js": ok_extra,
            "liquid-glass extension.js": ok_lg,
            "dhruva WindowThumbnailBuilder.js": ok_dh_js,
            "dhruva PeekManager.js": ok_dh_peek,
            "dhruva stylesheet.css": ok_dh_css,
        }
        for name, ok in status.items():
            print(f"{'OK' if ok else 'MISSING'}: {name}")
        return 0 if all(status.values()) else 1

    # Install self-contained extraPopupGlassManager.js copy (safe if repo is deleted)
    if not check_extra_module():
        if LG_EXTRA_DST.exists() or LG_EXTRA_DST.is_symlink():
            LG_EXTRA_DST.unlink()
        LG_EXTRA_DST.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(LG_EXTRA_SRC, LG_EXTRA_DST)
    print(f"INSTALLED_OK: {LG_EXTRA_DST}")

    # Apply liquid-glass extension.js patch
    apply_replacements(
        LG_MAIN_JS,
        [(LG_IMPORT_OLD, LG_IMPORT_NEW), (LG_SETUP_OLD, LG_SETUP_NEW), (LG_DISABLE_OLD, LG_DISABLE_NEW)],
        check_only=False,
    )
    print(f"PATCHED_OK: {LG_MAIN_JS}")

    # Apply dhruva WindowThumbnailBuilder.js patch
    apply_replacements(
        DH_THUMB_JS,
        [
            (DH_THUMB_IMPORTS_OLD, DH_THUMB_IMPORTS_NEW),
            (DH_CLONE_OLD, DH_CLONE_NEW),
            (DH_HOVER_OLD, DH_HOVER_NEW),
            (DH_SCROLL_OLD, DH_SCROLL_NEW),
        ],
        check_only=False,
    )
    print(f"PATCHED_OK: {DH_THUMB_JS}")

    # Apply dhruva PeekManager.js patch
    apply_replacements(DH_PEEK_JS, [(DH_PEEK_OLD, DH_PEEK_NEW)], check_only=False)
    print(f"PATCHED_OK: {DH_PEEK_JS}")

    # Apply dhruva stylesheet.css patch
    apply_replacements(DH_CSS, [(DH_CSS_BTN_OLD, DH_CSS_BTN_NEW)], check_only=False)
    print(f"PATCHED_OK: {DH_CSS}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
