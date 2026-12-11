.pragma library

function getScale(mw, mh, userScale) {
    if (arguments.length === 2) {
        userScale = mh;
        mh = mw * (1080.0 / 1920.0);
    }

    if (mw <= 0 || mh <= 0) return 1.0;
    
    let rw = mw / 1920.0;
    let rh = mh / 1080.0;
    let r = Math.min(rw, rh);
    
    let baseScale = 1.0;
    
    if (r <= 1.0) {
        baseScale = Math.max(0.35, Math.pow(r, 0.85));
    } else {
        baseScale = Math.pow(r, 0.5);
    }
    
    return baseScale * (userScale !== undefined ? userScale : 1.0);
}

function s(val, scale) {
    return Math.round(val * scale);
}

function getLayout(name, mx, my, mw, mh, userScale) {
    let scale = getScale(mw, mh, userScale);

    let base = {
        // --- Top Right Popups ---
        "notifications": { w: s(400, scale), h: s(760, scale), rx: mw - s(414, scale), ry: s(60, scale), comp: "notifications/NotificationsPopup.qml", topbarOnly: true },
        "battery":   { w: s(480, scale), h: s(760, scale), rx: mw - s(494, scale), ry: s(60, scale), comp: "battery/BatteryPopup.qml",      topbarOnly: true },
        "hardware":  { w: s(350, scale), h: s(222, scale), rx: mw - s(364, scale), ry: s(60, scale), comp: "hardware/HardwarePopup.qml",     topbarOnly: true },
        "network":   { w: s(400, scale), h: s(560, scale), rx: mw - s(414, scale), ry: s(60, scale), comp: "network/NetworkPopup.qml",       topbarOnly: true },
        "volume":    { w: s(390, scale), h: s(700, scale), rx: mw - s(404, scale), ry: s(60, scale), comp: "volume/VolumePopup.qml",         topbarOnly: true },
        
        // --- Central Standard Tools ---
        "applauncher": { w: s(640, scale), h: s(560, scale), rx: Math.floor((mw/2)-(s(640, scale)/2)), ry: Math.floor((mh/2)-(s(560, scale)/2)), comp: "applauncher/appLauncher.qml" },
        "clipboard": { w: s(800, scale), h: s(700, scale), rx: Math.floor((mw/2)-(s(800, scale)/2)), ry: Math.floor((mh/2)-(s(700, scale)/2)), comp: "clipboard/ClipboardManager.qml" },
        "emoji": { w: s(520, scale), h: s(460, scale), rx: Math.floor((mw/2)-(s(520, scale)/2)), ry: Math.floor((mh/2)-(s(460, scale)/2)), comp: "emoji/EmojiPicker.qml" },

        // --- Central Large Tools ---
        "focustime": { w: s(640, scale), h: s(540, scale), rx: Math.floor((mw/2)-(s(640, scale)/2)), ry: Math.floor((mh/2)-(s(540, scale)/2)), comp: "focustime/FocusTimePopup.qml" },

        // --- Extralarge / Custom Centered ---
        "guide":     { w: s(1200, scale), h: s(750, scale), rx: Math.floor((mw/2)-(s(1200, scale)/2)), ry: Math.floor((mh/2)-(s(750, scale)/2)), comp: "guide/GuidePopup.qml" },
        "monitors":  { w: s(900, scale), h: s(490, scale), rx: Math.floor((mw/2)-(s(900, scale)/2)), ry: Math.floor((mh/2)-(s(490, scale)/2)), comp: "monitors/MonitorPopup.qml" },
        "calendar":  { w: s(940, scale), h: s(440, scale), rx: Math.floor((mw/2)-(s(940, scale)/2)), ry: s(60, scale), comp: "calendar/CalendarPopup.qml" },
        "overview":  { w: s(1400, scale), h: s(505, scale), rx: Math.floor((mw/2)-(s(1400, scale)/2)), ry: Math.floor((mh/2)-(s(505, scale)/2)), comp: "overview/OverviewPopup.qml" },
        "windowswitcher": { w: s(480, scale), h: s(108, scale), rx: Math.floor((mw/2)-(s(480, scale)/2)), ry: Math.floor((mh/2)-(s(108, scale)/2)), comp: "windowswitcher/WindowSwitcherPopup.qml" },
        "windowpicker": { w: s(640, scale), h: s(520, scale), rx: Math.floor((mw/2)-(s(640, scale)/2)), ry: Math.floor((mh/2)-(s(520, scale)/2)), comp: "windowpicker/WindowPicker.qml" },

        "wallpaper": { w: mw, h: s(650, scale), rx: 0, ry: Math.floor((mh/2)-(s(650, scale)/2)), comp: "wallpaper/WallpaperPicker.qml" },
        
        // --- Top Center ---
        "music":     { w: s(580, scale), h: s(490, scale), rx: Math.floor((mw/2)-(s(580, scale)/2)), ry: s(60, scale), comp: "music/MusicPopup.qml" },
        "nba":       { w: s(740, scale), h: s(500, scale), rx: Math.floor((mw/2)-(s(740, scale)/2)), ry: s(60, scale), comp: "nba/NbaPopup.qml" },
        
        // --- Screen Spanning Panels ---
        "settings":  { w: s(450, scale), h: mh - s(0, scale), rx: s(0, scale), ry: s(0, scale), comp: "settings/SettingsPopup.qml" },
        
        // --- Utility ---
        "hidden":    { w: 1, h: 1, rx: -5000 - mx, ry: -5000 - my, comp: "" } 
    };

    if (!base[name]) return null;
    
    let t = base[name];
    t.x = mx + t.rx;
    t.y = my + t.ry;
    
    return t;
}

function getPopupLayout(mw, mh, userScale) {
    if (arguments.length === 2) {
        userScale = mh;
        mh = mw * (1080.0 / 1920.0);
    }
    
    let scale = getScale(mw, mh, userScale);
    return {
        w: s(380, scale),
        marginTop: s(54, scale),
        marginRight: s(10, scale),
        spacing: s(10, scale),
        radius: s(12, scale),
        padding: s(12, scale)
    };
}
