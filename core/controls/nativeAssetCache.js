// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

const _pathCache = new Map();
const _roleCache = new Map();
const _validRoleRe = /^[A-Za-z0-9_.+-]+$/;
const _defaultContexts = ["status", "actions", "devices", "apps", "emblems", "categories", "places"];

const _fallbackRoles = Object.freeze({
    "audio-volume-disabled": "audio-volume-muted-symbolic",
    "audio-volume-disabled-symbolic": "audio-volume-muted-symbolic",
    "battery-profile-balanced": "speedometer-symbolic",
    "battery-profile-balanced-symbolic": "speedometer-symbolic",
    "wm-cast-symbolic": "video-display-symbolic",
    "system-suspend-inhibited": "system-suspend-uninhibited-symbolic",
    "system-suspend-inhibited-symbolic": "system-suspend-uninhibited-symbolic"
});

function locateCached(relative, locateFn) {
    if (!relative) return "";
    if (_pathCache.has(relative)) return _pathCache.get(relative);
    const found = String(locateFn(relative) || "");
    if (_pathCache.size >= 512) _pathCache.clear();
    _pathCache.set(relative, found);
    return found;
}

function resolveDirectRole(role, locateFn, contexts, baseDir) {
    role = String(role || "");
    if (!role || !_validRoleRe.test(role)) return "";
    const ctxList = contexts || _defaultContexts;
    const prefix = baseDir || "windows-modern/native-assets/icons/";
    const key = prefix + "|" + ctxList.join(",") + "|" + role;
    if (_roleCache.has(key)) return _roleCache.get(key);
    const names = role.endsWith("-symbolic") ? [role, role.slice(0, -9)]
        : [role + "-symbolic", role];
    let resolved = "";
    outer: for (let i = 0; i < names.length; ++i) {
        const name = names[i];
        for (let j = 0; j < ctxList.length; ++j) {
            const file = locateCached(prefix + ctxList[j] + "/" + name + ".svg", locateFn);
            if (file.length > 0) {
                resolved = file;
                break outer;
            }
        }
    }
    if (_roleCache.size >= 512) _roleCache.clear();
    _roleCache.set(key, resolved);
    return resolved;
}

function resolveRole(role, locateFn, contexts) {
    const direct = resolveDirectRole(role, locateFn, contexts);
    if (direct.length > 0) return direct;
    const alt = _fallbackRoles[String(role || "")] || "";
    return alt.length > 0 ? resolveDirectRole(alt, locateFn, contexts) : "";
}
