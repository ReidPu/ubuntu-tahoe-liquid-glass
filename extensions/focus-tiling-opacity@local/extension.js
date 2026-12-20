import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import Meta from 'gi://Meta';
import St from 'gi://St';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const FOCUSED_OPACITY = 250; // ~98%
const UNFOCUSED_OPACITY = 209; // ~82%
const FULLSCREEN_OPACITY = 255; // 100%
const TRANSITION_MS = 150;
const TOP_BAR_TOUCH_THRESHOLD = 4;

export default class FocusTilingOpacityExtension extends Extension {
    enable() {
        this._displaySignals = [];
        this._overviewSignals = [];
        this._panelBoxSignals = [];
        this._layoutSignals = [];
        this._windowSignals = new Map();
        this._timers = new Set();
        this._topBarBackdropTarget = 0;

        this._topBarBackdrop = new St.Widget({
            style_class: 'top-bar-solid-backdrop',
            reactive: false,
            can_focus: false,
            opacity: 0,
            visible: false,
        });
        Main.layoutManager.uiGroup.insert_child_above(this._topBarBackdrop, global.window_group);

        const panelBox = Main.layoutManager.panelBox;
        const onPanelChange = () => {
            this._syncTopBarBackdropGeometry();
            this._updateTopBarBackdrop();
        };
        this._panelBoxSignals.push(
            panelBox.connect('notify::allocation', onPanelChange),
            panelBox.connect('notify::visible', onPanelChange),
            panelBox.connect('notify::mapped', onPanelChange)
        );
        this._layoutSignals.push(
            Main.layoutManager.connect('monitors-changed', () => this._scheduleUpdate(50))
        );
        this._syncTopBarBackdropGeometry();

        this._displaySignals.push(
            global.display.connect('notify::focus-window', () => this._scheduleUpdate(20))
        );
        this._displaySignals.push(
            global.display.connect('window-created', (_d, win) => {
                this._trackWindow(win);
                this._scheduleUpdate(80);
            })
        );
        this._displaySignals.push(
            global.display.connect('grab-op-end', () => {
                this._scheduleUpdate(60);
                this._scheduleUpdate(180);
            })
        );

        this._wsSignal = global.workspace_manager.connect('active-workspace-changed', () => {
            this._scheduleUpdate(30);
        });

        this._overviewSignals.push(
            Main.overview.connect('showing', () => this._updateAll())
        );
        this._overviewSignals.push(
            Main.overview.connect('hidden', () => this._scheduleUpdate(40))
        );

        for (const actor of global.get_window_actors()) {
            if (actor?.meta_window)
                this._trackWindow(actor.meta_window);
        }

        this._scheduleUpdate(50);
    }

    disable() {
        for (const timerId of this._timers)
            GLib.Source.remove(timerId);
        this._timers.clear();

        for (const sigId of this._displaySignals)
            global.display.disconnect(sigId);
        this._displaySignals = [];

        if (this._wsSignal) {
            global.workspace_manager.disconnect(this._wsSignal);
            this._wsSignal = null;
        }

        for (const sigId of this._overviewSignals)
            Main.overview.disconnect(sigId);
        this._overviewSignals = [];

        const panelBox = Main.layoutManager.panelBox;
        for (const sigId of this._panelBoxSignals)
            panelBox.disconnect(sigId);
        this._panelBoxSignals = [];

        for (const sigId of this._layoutSignals)
            Main.layoutManager.disconnect(sigId);
        this._layoutSignals = [];

        if (this._topBarBackdrop) {
            this._topBarBackdrop.remove_all_transitions();
            this._topBarBackdrop.destroy();
            this._topBarBackdrop = null;
        }

        for (const [win, sigIds] of this._windowSignals.entries()) {
            for (const sigId of sigIds)
                win.disconnect(sigId);
        }
        this._windowSignals.clear();

        for (const actor of global.get_window_actors()) {
            if (!actor)
                continue;
            actor.remove_all_transitions();
            actor.opacity = FULLSCREEN_OPACITY;
            delete actor._focusOpacityTarget;
        }
    }

    _scheduleUpdate(delayMs) {
        const id = GLib.timeout_add(GLib.PRIORITY_DEFAULT, delayMs, () => {
            this._timers.delete(id);
            this._updateAll();
            return GLib.SOURCE_REMOVE;
        });
        this._timers.add(id);
    }

    _trackWindow(win) {
        if (!win || this._windowSignals.has(win))
            return;

        const sigIds = [
            win.connect('size-changed', () => {
                this._scheduleUpdate(60);
                this._scheduleUpdate(180);
            }),
            win.connect('position-changed', () => this._scheduleUpdate(80)),
            win.connect('notify::fullscreen', () => this._scheduleUpdate(20)),
            win.connect('notify::minimized', () => this._scheduleUpdate(20)),
            win.connect('notify::maximized-horizontally', () => this._scheduleUpdate(20)),
            win.connect('notify::maximized-vertically', () => this._scheduleUpdate(20)),
            win.connect('unmanaged', () => {
                this._untrackWindow(win);
                this._scheduleUpdate(30);
            }),
        ];
        this._windowSignals.set(win, sigIds);
    }

    _untrackWindow(win) {
        const sigIds = this._windowSignals.get(win);
        if (!sigIds)
            return;
        for (const sigId of sigIds) {
            try {
                win.disconnect(sigId);
            } catch (_e) {
                // Window may already be finalized
            }
        }
        this._windowSignals.delete(win);
    }

    _isManageable(win) {
        if (!win)
            return false;
        if (win.get_window_type() !== Meta.WindowType.NORMAL)
            return false;
        if (win.is_override_redirect() || win.is_skip_taskbar())
            return false;

        const wmClass = (win.get_wm_class() || '').toLowerCase();
        if (wmClass.includes('ding'))
            return false;

        return true;
    }

    _isTiled(win) {
        if (!win)
            return false;
        if (win.assignedTile)
            return true;
        if (typeof win.get_tile_match === 'function' && win.get_tile_match() !== null)
            return true;
        return false;
    }

    _setActorOpacity(actor, target) {
        if (!actor || actor._focusOpacityTarget === target)
            return;
        actor._focusOpacityTarget = target;
        actor.ease({
            opacity: target,
            duration: TRANSITION_MS,
            mode: Clutter.AnimationMode.EASE_OUT_QUAD,
        });
    }

    _syncTopBarBackdropGeometry() {
        if (!this._topBarBackdrop)
            return;
        const panelBox = Main.layoutManager.panelBox;
        const [px, py] = panelBox.get_transformed_position();
        const pw = Math.round(panelBox.width);
        const ph = Math.round(panelBox.height);
        if (!Number.isFinite(px) || !Number.isFinite(py) || pw <= 0 || ph <= 0)
            return;
        this._topBarBackdrop.set_position(Math.round(px), Math.round(py));
        this._topBarBackdrop.set_size(pw, ph);
    }

    _hasTopTouchingWindow() {
        const panelBox = Main.layoutManager.panelBox;
        const primaryIndex = Main.layoutManager.primaryIndex;
        const monitor = Main.layoutManager.primaryMonitor;
        if (Main.overview.visible || !panelBox.visible || !panelBox.mapped || !monitor || monitor.inFullscreen)
            return false;

        const activeWs = global.workspace_manager.get_active_workspace();
        const workArea = activeWs.get_work_area_for_monitor(primaryIndex);

        for (const actor of global.get_window_actors()) {
            const win = actor?.meta_window;
            if (!this._isManageable(win))
                continue;
            if (win.minimized || win.is_fullscreen())
                continue;
            if (win.get_monitor() !== primaryIndex || win.get_workspace() !== activeWs)
                continue;
            if (win.maximized_horizontally || win.maximized_vertically)
                return true;
            const rect = win.get_frame_rect();
            if (
                rect.y <= workArea.y + TOP_BAR_TOUCH_THRESHOLD &&
                (this._isTiled(win) || rect.width >= workArea.width * 0.9)
            )
                return true;
        }
        return false;
    }

    _updateTopBarBackdrop() {
        if (!this._topBarBackdrop)
            return;
        this._syncTopBarBackdropGeometry();
        const show = this._hasTopTouchingWindow();
        const target = show ? 255 : 0;
        if (this._topBarBackdropTarget === target && this._topBarBackdrop.visible === show)
            return;
        this._topBarBackdropTarget = target;
        if (show) {
            this._topBarBackdrop.show();
            this._topBarBackdrop.ease({
                opacity: 255,
                duration: TRANSITION_MS,
                mode: Clutter.AnimationMode.EASE_OUT_QUAD,
            });
        } else {
            this._topBarBackdrop.ease({
                opacity: 0,
                duration: TRANSITION_MS,
                mode: Clutter.AnimationMode.EASE_OUT_QUAD,
                onComplete: () => {
                    if (this._topBarBackdrop && this._topBarBackdropTarget === 0)
                        this._topBarBackdrop.hide();
                },
            });
        }
    }

    _updateAll() {
        if (Main.overview.visible) {
            for (const actor of global.get_window_actors()) {
                const win = actor?.meta_window;
                if (this._isManageable(win))
                    this._setActorOpacity(actor, FULLSCREEN_OPACITY);
            }
            this._updateTopBarBackdrop();
            return;
        }

        const focusWin = global.display.focus_window;
        const parentSet = new Set();
        let cur = focusWin;
        while (cur) {
            const parent = cur.get_transient_for();
            if (!parent || parentSet.has(parent))
                break;
            parentSet.add(parent);
            cur = parent;
        }

        let focusIsTiled = false;
        if (focusWin && this._isManageable(focusWin) && this._isTiled(focusWin)) {
            focusIsTiled = true;
        } else {
            for (const parent of parentSet) {
                if (this._isManageable(parent) && this._isTiled(parent)) {
                    focusIsTiled = true;
                    break;
                }
            }
        }

        const focusWs = focusWin
            ? focusWin.get_workspace()
            : global.workspace_manager.get_active_workspace();

        for (const actor of global.get_window_actors()) {
            const win = actor?.meta_window;
            if (!this._isManageable(win))
                continue;

            let target = UNFOCUSED_OPACITY;
            if (win.is_fullscreen() || (win.maximized_horizontally && win.maximized_vertically)) {
                target = FULLSCREEN_OPACITY;
            } else if (win === focusWin || parentSet.has(win)) {
                target = FOCUSED_OPACITY;
            } else if (
                focusIsTiled &&
                this._isTiled(win) &&
                !win.minimized &&
                win.get_workspace() === focusWs
            ) {
                target = FOCUSED_OPACITY;
            }

            this._setActorOpacity(actor, target);
        }

        this._updateTopBarBackdrop();
    }
}
