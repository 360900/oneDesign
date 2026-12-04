import QtQuick

// Turns wheel events into whole steps: one per notch of a mouse wheel, and on a touchpad one per swipe, or
// one every few pixels for a value such as volume. Qt passes a touchpad's scroll on as 12 wheel units per
// pixel, so counting it in notches would step every 10 px of finger travel.
// One instance can serve several handlers in one place: a swipe stays over the spot where it began.
QtObject {
    // finger travel, in pixels, before a swipe makes its step
    property int swipeDistance: 40
    // finger travel, in pixels, per step of a value
    property int valueDistance: 30

    property real accX: 0 // towards the next step: eighths of a degree for a wheel, pixels for a swipe
    property real accY: 0
    property bool spent: false // this swipe has made its step
    property bool swiping: false
    property double last: 0

    function reset() {
        accX = 0;
        accY = 0;
        spent = false;
    }

    // Steps in the event, positive for up, the way the content scrolls (so natural scrolling turns it round,
    // as everywhere in KDE). Options:
    //   sideways: scrolling right counts as up
    //   value:    a swipe keeps stepping as it goes instead of stepping once
    function take(e, opts) {
        const o = opts || {};
        // Wayland marks a touchpad's scroll with phases, but names every wheel's device a touchpad;
        // X11 has no phases but names the real device
        const swipe = e.phase !== Qt.NoScrollPhase
            || (Qt.platform.pluginName === "xcb" && !!e.device && e.device.type === PointerDevice.TouchPad);
        const now = Date.now();
        // a swipe ends when the fingers lift; where that goes unreported, a pause ends it
        if (e.phase === Qt.ScrollBegin || e.phase === Qt.ScrollEnd || swipe !== swiping || (swipe && now - last > 200))
            reset();
        swiping = swipe;
        last = now;

        const unit = swipe ? 12 : 1;
        const x = o.sideways ? -e.angleDelta.x / unit : 0;
        const y = e.angleDelta.y / unit;
        // a turn the other way starts over
        accX = accX * x < 0 ? x : accX + x;
        accY = accY * y < 0 ? y : accY + y;
        if (spent) return 0;

        const across = Math.abs(accX) > Math.abs(accY);
        const a = across ? accX : accY;
        const size = !swipe ? 120 : o.value ? valueDistance : swipeDistance;
        const steps = Math.trunc(a / size);
        if (!steps) return 0;
        if (swipe && !o.value) {
            spent = true;
            return Math.sign(steps);
        }
        if (across) { accX -= steps * size; accY = 0; }
        else { accY -= steps * size; accX = 0; }
        return steps;
    }
}
