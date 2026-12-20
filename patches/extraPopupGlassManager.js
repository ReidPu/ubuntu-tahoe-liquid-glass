import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import St from 'gi://St';
import { BackdropGlass } from './rendering/backdropGlass.js';
import { isActorValid, ensureGlassAllocated, placeScreenGlass, GLASS_SHADOW_MAX_RADIUS } from './actors.js';
import { startSyncLoop, stopStageLoop, hexToColorArray } from './animation.js';

const SHADER_PADDING = 20;
const DHRUVA_BASE_PADDING = 12;

export class ExtraPopupGlassManager {
    _path;
    _settings;
    _logger;
    _entries;
    _childAddedId;
    _settingsIds;
    _frameSignalSlot;
    _frameSlot;

    constructor(extensionPath, settings, logger) {
        this._path = extensionPath;
        this._settings = settings;
        this._logger = logger;
        this._entries = [];
        this._childAddedId = 0;
        this._settingsIds = [];
        let frameSignalId = 0;
        let frameFirstId = 0;
        this._frameSignalSlot = {
            get: () => frameSignalId,
            set: v => { frameSignalId = v; },
        };
        this._frameSlot = {
            get: () => frameFirstId,
            set: v => { frameFirstId = v; },
        };
    }

    setup() {
        const uiGroup = Main.layoutManager.uiGroup;
        if (!uiGroup || !this._settings)
            return;

        this._watchSettings();

        this._childAddedId = uiGroup.connect('child-added', (_group, child) => {
            this._inspectActor(child);
        });

        for (const child of uiGroup.get_children())
            this._inspectActor(child);
    }

    _watchSettings() {
        const connect = (key, fn) => {
            this._settingsIds.push(this._settings.connect(`changed::${key}`, fn));
        };

        for (const key of ['quick-settings-tint-color', 'quick-settings-tint-strength']) {
            connect(key, () => {
                for (const entry of this._entries) {
                    if (entry.kind === 'switcher')
                        this._applySwitcherMaterial(entry.glass);
                }
            });
        }

        for (const key of [
            'desktop-menu-tint-color',
            'desktop-menu-tint-strength',
            'desktop-menu-blur-radius',
            'desktop-menu-brightness',
            'desktop-menu-contrast',
            'desktop-menu-saturation',
        ]) {
            connect(key, () => {
                for (const entry of this._entries) {
                    if (entry.kind === 'dhruva-menu')
                        this._applyDhruvaMenuMaterial(entry.glass);
                }
            });
        }
    }

    _findDescendant(actor, predicate) {
        if (!isActorValid(actor))
            return null;
        if (predicate(actor))
            return actor;
        if (typeof actor.get_children !== 'function')
            return null;
        for (const child of actor.get_children()) {
            const found = this._findDescendant(child, predicate);
            if (found)
                return found;
        }
        return null;
    }

    _hasEntryFor(root) {
        return this._entries.some(e => e.root === root);
    }

    _inspectActor(actor) {
        if (!isActorValid(actor) || this._hasEntryFor(actor))
            return;
        if (typeof actor.has_style_class_name !== 'function')
            return;

        if (actor.has_style_class_name('switcher-popup')) {
            this._attachSwitcher(actor);
        } else if (actor.has_style_class_name('context-menu-overlay')) {
            this._attachDhruvaMenu(actor);
        }
    }

    _applySwitcherMaterial(glass) {
        const tintHex = this._settings.get_string('quick-settings-tint-color') || '#141418';
        const tintStrength = this._settings.get_double('quick-settings-tint-strength');
        glass.setTintColor(...hexToColorArray(tintHex));
        glass.setTintStrength(tintStrength);
        glass.setBlurRadius(12);
        glass.setCornerRadius(22.0);
        glass.setBrightness(1.0);
        glass.setContrast(1.0);
        glass.setSaturation(1.4);
    }

    _applyDhruvaMenuMaterial(glass) {
        const tintHex = this._settings.get_string('desktop-menu-tint-color') || '#141418';
        const tintStrength = this._settings.get_double('desktop-menu-tint-strength');
        const blurRadius = this._settings.get_int('desktop-menu-blur-radius');
        const brightness = this._settings.get_double('desktop-menu-brightness');
        const contrast = this._settings.get_double('desktop-menu-contrast');
        const saturation = this._settings.get_double('desktop-menu-saturation');
        glass.setTintColor(...hexToColorArray(tintHex));
        glass.setTintStrength(tintStrength);
        glass.setBlurRadius(blurRadius);
        glass.setCornerRadius(18.0);
        glass.setBrightness(brightness);
        glass.setContrast(contrast);
        glass.setSaturation(saturation);
    }

    _attachSwitcher(root) {
        const tryBind = () => {
            if (!isActorValid(root) || this._hasEntryFor(root))
                return true;
            const list = this._findDescendant(
                root,
                a => typeof a.has_style_class_name === 'function' && a.has_style_class_name('switcher-list')
            );
            if (!list)
                return false;

            list.add_style_class_name('liquid-glass-transparent');
            const uiGroup = Main.layoutManager.uiGroup;
            const glass = this._createGlass('switcher', uiGroup);
            this._applySwitcherMaterial(glass);
            this._registerEntry({
                kind: 'switcher',
                root,
                target: list,
                panel: null,
                glass,
                glassParent: uiGroup,
                stackBelow: root,
            });
            return true;
        };

        if (tryBind())
            return;

        let watchId = 0;
        let destroyWatchId = 0;
        const disconnectWatch = () => {
            if (watchId && isActorValid(root)) {
                try {
                    root.disconnect(watchId);
                } catch (_e) {}
            }
            watchId = 0;
            if (destroyWatchId && isActorValid(root)) {
                try {
                    root.disconnect(destroyWatchId);
                } catch (_e) {}
            }
            destroyWatchId = 0;
        };

        watchId = root.connect('child-added', () => {
            if (tryBind())
                disconnectWatch();
        });
        destroyWatchId = root.connect('destroy', disconnectWatch);
    }

    _attachDhruvaMenu(root) {
        const panel = this._findDescendant(
            root,
            a => typeof a.has_style_class_name === 'function' && a.has_style_class_name('context-menu-panel')
        );
        if (!panel)
            return;

        const menuContainer = panel.get_parent?.();
        if (!isActorValid(menuContainer))
            return;

        const bgDrawingArea = this._findDescendant(
            menuContainer,
            a => a instanceof St.DrawingArea
        );
        if (bgDrawingArea)
            bgDrawingArea.opacity = 0;

        panel.add_style_class_name('liquid-glass-transparent');
        const glass = this._createGlass('dhruva-menu', root);
        this._applyDhruvaMenuMaterial(glass);
        this._registerEntry({
            kind: 'dhruva-menu',
            root,
            target: panel,
            panel,
            menuContainer,
            bgDrawingArea,
            glass,
            glassParent: root,
            stackBelow: menuContainer,
        });
    }

    _createGlass(owner, parentActor = Main.layoutManager.uiGroup) {
        const glass = new BackdropGlass({
            extensionPath: this._path,
            settings: this._settings,
            logger: this._logger,
            owner,
        });
        glass.setPadding(SHADER_PADDING);
        glass.setIsDock(false);
        glass.setShadowMaxRadius(GLASS_SHADOW_MAX_RADIUS);
        glass.hide();
        glass._extraPopupCleaned = false;
        glass.connect('destroy', () => {
            if (!glass._extraPopupCleaned) {
                glass._extraPopupCleaned = true;
                try {
                    glass.cleanup();
                } catch (_e) {}
            }
        });
        parentActor.add_child(glass);
        return glass;
    }

    _registerEntry(entry) {
        const parent = entry.glassParent;
        if (parent && entry.stackBelow && entry.stackBelow.get_parent() === parent)
            parent.set_child_below_sibling(entry.glass, entry.stackBelow);

        entry.destroyId = entry.root.connect('destroy', () => {
            entry.destroyId = 0;
            this._removeEntry(entry);
        });

        this._entries.push(entry);
        this._ensureLoop();
    }

    _removeEntry(entry) {
        this._entries = this._entries.filter(e => e !== entry);
        if (entry.destroyId && isActorValid(entry.root)) {
            try {
                entry.root.disconnect(entry.destroyId);
            } catch (_e) {}
        }
        entry.destroyId = 0;
        if (entry.kind === 'dhruva-menu' && isActorValid(entry.bgDrawingArea))
            entry.bgDrawingArea.opacity = 255;
        if (isActorValid(entry.target))
            entry.target.remove_style_class_name('liquid-glass-transparent');
        if (entry.glass) {
            const glass = entry.glass;
            entry.glass = null;
            if (!glass._extraPopupCleaned) {
                glass._extraPopupCleaned = true;
                try {
                    glass.cleanup();
                } catch (_e) {}
            }
            if (isActorValid(glass)) {
                try {
                    glass.destroy();
                } catch (_e) {}
            }
        }
        if (this._entries.length === 0)
            stopStageLoop(this._frameSignalSlot, this._frameSlot);
    }

    _ensureLoop() {
        startSyncLoop(this._frameSignalSlot, this._frameSlot, {
            alive: () => this._entries.length > 0,
            honourFreeze: true,
            errorTag: 'ExtraPopupGlass',
            step: () => this._syncAll(),
        });
    }

    _dhruvaArrowInsets(panel) {
        const insets = { top: 0, bottom: 0, left: 0, right: 0 };
        if (!panel || typeof panel.get_theme_node !== 'function') {
            insets.bottom = 12;
            return insets;
        }
        try {
            const node = panel.get_theme_node();
            insets.top = Math.max(0, node.get_padding(St.Side.TOP) - DHRUVA_BASE_PADDING);
            insets.bottom = Math.max(0, node.get_padding(St.Side.BOTTOM) - DHRUVA_BASE_PADDING);
            insets.left = Math.max(0, node.get_padding(St.Side.LEFT) - DHRUVA_BASE_PADDING);
            insets.right = Math.max(0, node.get_padding(St.Side.RIGHT) - DHRUVA_BASE_PADDING);
        } catch (_e) {
            insets.bottom = 12;
        }
        return insets;
    }

    _syncAll() {
        const uiGroup = Main.layoutManager.uiGroup;
        for (const entry of [...this._entries]) {
            if (!isActorValid(entry.root) || !isActorValid(entry.target) || !isActorValid(entry.glass)) {
                this._removeEntry(entry);
                continue;
            }

            const glass = entry.glass;
            const parent = entry.glassParent;
            const below = entry.stackBelow;
            if (isActorValid(parent) && isActorValid(below) && below.get_parent() === parent &&
                glass.get_parent() === parent && glass.get_next_sibling() !== below) {
                parent.set_child_below_sibling(glass, below);
            }

            if (!entry.root.visible || !entry.root.mapped || !entry.target.visible || !entry.target.mapped) {
                glass.hide();
                continue;
            }

            const opacity = Math.min(entry.root.get_paint_opacity(), entry.target.get_paint_opacity());
            if (opacity <= 0) {
                glass.hide();
                continue;
            }

            const box = entry.target.get_transformed_extents();
            let x = box.get_x();
            let y = box.get_y();
            let w = box.get_width();
            let h = box.get_height();

            if (![x, y, w, h].every(Number.isFinite) || !(w > 1) || !(h > 1)) {
                glass.hide();
                continue;
            }

            if (entry.kind === 'dhruva-menu') {
                const insets = this._dhruvaArrowInsets(entry.panel);
                x += insets.left;
                y += insets.top;
                w -= (insets.left + insets.right);
                h -= (insets.top + insets.bottom);
                if (!(w > 1) || !(h > 1)) {
                    glass.hide();
                    continue;
                }
            }

            let monitorIndex = Main.layoutManager.findIndexForActor(entry.target);
            if (monitorIndex < 0)
                monitorIndex = Main.layoutManager.primaryIndex;
            const monitor = Main.layoutManager.monitors[monitorIndex] || Main.layoutManager.primaryMonitor;
            if (!monitor) {
                glass.hide();
                continue;
            }

            let glassX = monitor.x;
            let glassY = monitor.y;
            if (parent !== uiGroup && isActorValid(parent)) {
                const [parentX, parentY] = parent.get_transformed_position();
                if (Number.isFinite(parentX) && Number.isFinite(parentY)) {
                    glassX = monitor.x - parentX;
                    glassY = monitor.y - parentY;
                }
            }

            const rect = {
                x: x - monitor.x - SHADER_PADDING,
                y: y - monitor.y - SHADER_PADDING,
                w: w + SHADER_PADDING * 2,
                h: h + SHADER_PADDING * 2,
            };

            glass.opacity = opacity;
            glass.show();
            ensureGlassAllocated(glass);
            placeScreenGlass(glass, glassX, glassY, monitor.width, monitor.height, rect);
            glass.setResolution(monitor.width, monitor.height);
            glass.setGlassGeometry(rect.x, rect.y, rect.w, rect.h);
            glass.syncSources();
        }
    }

    cleanup() {
        stopStageLoop(this._frameSignalSlot, this._frameSlot);
        const uiGroup = Main.layoutManager.uiGroup;
        if (this._childAddedId && uiGroup) {
            uiGroup.disconnect(this._childAddedId);
            this._childAddedId = 0;
        }
        for (const id of this._settingsIds) {
            try {
                this._settings?.disconnect(id);
            } catch (_e) {}
        }
        this._settingsIds = [];
        for (const entry of [...this._entries])
            this._removeEntry(entry);
    }
}
