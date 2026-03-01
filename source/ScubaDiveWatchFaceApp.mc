import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;
import Toybox.Math;

//─────────────────────────────────────────────────────────────────
//  ScubaDiveWatchFace  –  Connect IQ Watch Face
//  Displays: Time, Depth, NDL timer, Tank pressure, Water Temp,
//            Dive timer, Max Depth, Ascent rate, Heart Rate
//─────────────────────────────────────────────────────────────────

class ScubaDiveWatchFaceApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }
    function onStart(state as Dictionary?) as Void {}
    function onStop(state as Dictionary?) as Void {}
    function getInitialView() as Array<Views or InputDelegates>? {
        return [new ScubaDiveWatchFaceView()] as Array<Views or InputDelegates>;
    }
}

//─────────────────────────────────────────────────────────────────
//  View
//─────────────────────────────────────────────────────────────────
class ScubaDiveWatchFaceView extends WatchUi.WatchFace {

    // Screen dimensions (set dynamically in onLayout)
    private var mWidth  as Number = 240;
    private var mHeight as Number = 240;
    private var mCx     as Number = 120;
    private var mCy     as Number = 120;

    // Colors – deep ocean palette
    private const C_BG          = 0x020A14; // near-black deep water
    private const C_RING        = 0x0A2535; // subtle ring
    private const C_CYAN        = 0x00E5FF; // primary accent
    private const C_CYAN_DIM    = 0x007A99; // dim accent
    private const C_GREEN       = 0x00FFCC; // depth value
    private const C_AMBER       = 0xFFAA00; // NDL / warning
    private const C_RED         = 0xFF3344; // danger
    private const C_WHITE       = 0xFFFFFF; // time
    private const C_GREY        = 0x4A6070; // labels
    private const C_GRID        = 0x051525; // grid lines

    // Demo dive data (replace with real sensor data if available)
    private var mDiveTimeSec    as Number  = 0;
    private var mDepthM         as Float   = 18.4f;
    private var mMaxDepthM      as Float   = 21.2f;
    private var mNdlMin         as Number  = 47;
    private var mTankBar        as Number  = 186;
    private var mWaterTempC     as Number  = 14;
    private var mAscentRate     as Float   = 4.2f; // m/min, safe < 9
    private var mSacLMin        as Number  = 17;
    private var mDiveActive     as Boolean = true;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        mWidth  = dc.getWidth();
        mHeight = dc.getHeight();
        mCx     = mWidth  / 2;
        mCy     = mHeight / 2;
    }

    // Called every minute in low-power, every second in high-power
    function onUpdate(dc as Graphics.Dc) as Void {
        // Tick dive timer when active
        if (mDiveActive) {
            mDiveTimeSec++;
        }

        dc.setAntiAlias(true);
        drawBackground(dc);
        drawGrid(dc);
        drawDepthRings(dc);
        drawBezel(dc);
        drawDepthArc(dc);
        drawTankArc(dc);
        drawCenterTime(dc);
        drawDepthPanel(dc);
        drawNdlPanel(dc);
        drawBottomStats(dc);
        drawDiveTimer(dc);
        drawAscentBar(dc);
        drawStatusIcons(dc);
        drawModeLabel(dc);
    }

    //─── Background ───────────────────────────────────────────────
    private function drawBackground(dc as Graphics.Dc) as Void {
        dc.setColor(C_BG, C_BG);
        dc.clear();
        // Subtle radial vignette – draw concentric circles fading lighter at center
        var steps = 8;
        for (var i = steps; i > 0; i--) {
            var r = (mCx.toFloat() * i / steps).toNumber();
            var alpha = (i == steps) ? 0x020A14 : 0x031220;
            dc.setColor(alpha, -1);
            dc.fillCircle(mCx, mCy, r);
        }
    }

    //─── Subtle grid overlay ──────────────────────────────────────
    private function drawGrid(dc as Graphics.Dc) as Void {
        dc.setColor(C_GRID, -1);
        var spacing = 20;
        // Only draw inside the circle
        for (var x = spacing; x < mWidth; x += spacing) {
            dc.drawLine(x, 0, x, mHeight);
        }
        for (var y = spacing; y < mHeight; y += spacing) {
            dc.drawLine(0, y, mWidth, y);
        }
        // Mask outside circle with bg
        dc.setColor(C_BG, C_BG);
    }

    //─── Concentric depth rings (decorative) ─────────────────────
    private function drawDepthRings(dc as Graphics.Dc) as Void {
        var radii = [90, 70, 50, 30];
        for (var i = 0; i < radii.size(); i++) {
            var r = radii[i];
            dc.setPenWidth(1);
            dc.setColor(C_RING, -1);
            dc.drawCircle(mCx, mCy, r);
        }
    }

    //─── Outer bezel with tick marks ─────────────────────────────
    private function drawBezel(dc as Graphics.Dc) as Void {
        var outerR = mCx - 2;
        // Bezel ring
        dc.setPenWidth(3);
        dc.setColor(0x0D2030, -1);
        dc.drawCircle(mCx, mCy, outerR);

        // Tick marks every 6° (60 ticks)
        for (var i = 0; i < 60; i++) {
            var angle  = (i * 6 - 90).toFloat() * Math.PI / 180.0;
            var isMajor = (i % 5 == 0);
            var innerR  = isMajor ? outerR - 8 : outerR - 4;
            var color   = isMajor ? C_CYAN : C_CYAN_DIM;
            dc.setPenWidth(isMajor ? 2 : 1);
            dc.setColor(color, -1);
            dc.drawLine(
                (mCx + innerR * Math.cos(angle)).toNumber(),
                (mCy + innerR * Math.sin(angle)).toNumber(),
                (mCx + outerR * Math.cos(angle)).toNumber(),
                (mCy + outerR * Math.sin(angle)).toNumber()
            );
        }

        // Bezel numbers at 0, 10, 20, 30, 40, 50
        var numR = outerR - 14;
        var nums = [0, 10, 20, 30, 40, 50];
        for (var i = 0; i < nums.size(); i++) {
            var deg   = nums[i] * 6 - 90;
            var angle = deg.toFloat() * Math.PI / 180.0;
            var nx    = (mCx + numR * Math.cos(angle)).toNumber();
            var ny    = (mCy + numR * Math.sin(angle)).toNumber();
            dc.setColor(C_CYAN, -1);
            dc.drawText(nx, ny, Graphics.FONT_XTINY,
                nums[i].toString(),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    //─── Depth progress arc (left side, 180° sweep) ───────────────
    private function drawDepthArc(dc as Graphics.Dc) as Void {
        var arcR   = mCx - 14;
        var maxD   = 40.0f; // max displayable depth in meters
        var pct    = mDepthM / maxD;
        if (pct > 1.0f) { pct = 1.0f; }
        var sweepDeg = (pct * 150.0f).toNumber();

        // Background arc (left half, 195° to 345°)
        dc.setPenWidth(4);
        dc.setColor(0x051525, -1);
        dc.drawArc(mCx, mCy, arcR, Graphics.ARC_CLOCKWISE, 195, 345);

        // Filled depth arc – green fading to cyan
        var arcColor = (mDepthM > 30.0f) ? C_RED : (mDepthM > 20.0f) ? C_AMBER : C_GREEN;
        dc.setColor(arcColor, -1);
        dc.drawArc(mCx, mCy, arcR, Graphics.ARC_CLOCKWISE, 195, 195 + sweepDeg);
    }

    //─── Tank pressure arc (right side, 180° sweep) ───────────────
    private function drawTankArc(dc as Graphics.Dc) as Void {
        var arcR   = mCx - 14;
        var maxBar = 232.0f;
        var pct    = mTankBar.toFloat() / maxBar;
        if (pct > 1.0f) { pct = 1.0f; }
        var sweepDeg = (pct * 150.0f).toNumber();

        // Background arc (right half, 345° to 195° = 195° at top, sweeping right)
        dc.setPenWidth(4);
        dc.setColor(0x051525, -1);
        dc.drawArc(mCx, mCy, arcR, Graphics.ARC_COUNTER_CLOCKWISE, 345, 195);

        // Filled tank arc
        var arcColor = (mTankBar < 70) ? C_RED : (mTankBar < 100) ? C_AMBER : C_CYAN;
        dc.setColor(arcColor, -1);
        dc.drawArc(mCx, mCy, arcR, Graphics.ARC_COUNTER_CLOCKWISE, 345, 345 - sweepDeg);
    }

    //─── Center time ──────────────────────────────────────────────
    private function drawCenterTime(dc as Graphics.Dc) as Void {
        var clockTime = System.getClockTime();
        var h = clockTime.hour.format("%02d");
        var m = clockTime.min.format("%02d");
        var s = clockTime.sec.format("%02d");

        // HH:MM – large white
        dc.setColor(C_WHITE, -1);
        dc.drawText(mCx, mCy - 10,
            Graphics.FONT_NUMBER_THAI_HOT,
            h + ":" + m,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Seconds – small cyan below
        dc.setColor(C_CYAN, -1);
        dc.drawText(mCx, mCy + 22,
            Graphics.FONT_SMALL,
            s,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //─── Left panel: Depth ────────────────────────────────────────
    private function drawDepthPanel(dc as Graphics.Dc) as Void {
        var px = mCx - 72;
        var py = mCy;

        // Label
        dc.setColor(C_GREY, -1);
        dc.drawText(px, py - 22, Graphics.FONT_XTINY, "DEPTH",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Value
        var depthStr = mDepthM.format("%.1f");
        dc.setColor(C_GREEN, -1);
        dc.drawText(px, py, Graphics.FONT_NUMBER_MEDIUM, depthStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Unit
        dc.setColor(C_GREY, -1);
        dc.drawText(px, py + 20, Graphics.FONT_XTINY, "m",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //─── Right panel: NDL ─────────────────────────────────────────
    private function drawNdlPanel(dc as Graphics.Dc) as Void {
        var px = mCx + 72;
        var py = mCy;

        var ndlColor = (mNdlMin <= 5) ? C_RED : (mNdlMin <= 15) ? C_AMBER : C_AMBER;

        // Label
        dc.setColor(C_GREY, -1);
        dc.drawText(px, py - 22, Graphics.FONT_XTINY, "NDL",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Value
        dc.setColor(ndlColor, -1);
        dc.drawText(px, py, Graphics.FONT_NUMBER_MEDIUM, mNdlMin.toString(),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Unit
        dc.setColor(C_GREY, -1);
        dc.drawText(px, py + 20, Graphics.FONT_XTINY, "min",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //─── Bottom stats: 3 cells ────────────────────────────────────
    private function drawBottomStats(dc as Graphics.Dc) as Void {
        var y       = mCy + 70;
        var cells   = [
            [mCx - 60, "TEMP",     mWaterTempC.toString() + "°C"],
            [mCx,      "MAX D",    mMaxDepthM.format("%.1f") + "m"],
            [mCx + 60, "SAC",      mSacLMin.toString() + "L"]
        ] as Array;

        for (var i = 0; i < cells.size(); i++) {
            var cell = cells[i];
            var cx   = cell[0] as Number;
            // Small background box
            dc.setColor(0x051A28, -1);
            dc.fillRoundedRectangle(cx - 26, y - 16, 52, 32, 4);
            dc.setColor(0x0A2535, -1);
            dc.setPenWidth(1);
            dc.drawRoundedRectangle(cx - 26, y - 16, 52, 32, 4);
            // Label
            dc.setColor(C_GREY, -1);
            dc.drawText(cx, y - 8, Graphics.FONT_XTINY, cell[1] as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            // Value
            dc.setColor(C_CYAN, -1);
            dc.drawText(cx, y + 8, Graphics.FONT_TINY, cell[2] as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    //─── Top: Dive timer ──────────────────────────────────────────
    private function drawDiveTimer(dc as Graphics.Dc) as Void {
        var mm = mDiveTimeSec / 60;
        var ss = mDiveTimeSec % 60;
        var timerStr = mm.format("%02d") + ":" + ss.format("%02d");

        dc.setColor(C_GREY, -1);
        dc.drawText(mCx, mCy - 62, Graphics.FONT_XTINY, "DIVE TIME",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(C_CYAN_DIM, -1);
        dc.drawText(mCx, mCy - 48, Graphics.FONT_SMALL, timerStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //─── Ascent rate bar ──────────────────────────────────────────
    private function drawAscentBar(dc as Graphics.Dc) as Void {
        var bx = mCx - 35;
        var by = mCy + 45;
        var bw = 70;
        var bh = 5;
        var maxRate  = 9.0f;
        var pct      = mAscentRate / maxRate;
        if (pct > 1.0f) { pct = 1.0f; }
        var fillW = (pct * bw.toFloat()).toNumber();

        // Background
        dc.setColor(0x051A28, -1);
        dc.fillRoundedRectangle(bx, by, bw, bh, 2);

        // Fill
        var barColor = (mAscentRate > 9.0f) ? C_RED : (mAscentRate > 7.0f) ? C_AMBER : C_GREEN;
        dc.setColor(barColor, -1);
        dc.fillRoundedRectangle(bx, by, fillW, bh, 2);

        // Label
        var safeStr = (mAscentRate <= 9.0f) ? "ASCENT SAFE" : "ASCENT FAST!";
        dc.setColor((mAscentRate <= 9.0f) ? C_GREY : C_AMBER, -1);
        dc.drawText(mCx, by + 10, Graphics.FONT_XTINY, safeStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //─── Status icons row ─────────────────────────────────────────
    private function drawStatusIcons(dc as Graphics.Dc) as Void {
        // Tank % indicator small dot
        var tankPct = mTankBar * 100 / 232;
        var dotColor = (tankPct > 40) ? C_GREEN : (tankPct > 20) ? C_AMBER : C_RED;
        dc.setColor(dotColor, -1);
        dc.fillCircle(mCx - 50, mCy - 85, 4);

        // Dive active dot
        dc.setColor(mDiveActive ? C_CYAN : C_GREY, -1);
        dc.fillCircle(mCx + 50, mCy - 85, 4);
    }

    //─── DIVE mode label ──────────────────────────────────────────
    private function drawModeLabel(dc as Graphics.Dc) as Void {
        var bx = mCx - 22;
        var by = mCy - 98;
        dc.setColor(0x002535, -1);
        dc.fillRoundedRectangle(bx, by, 44, 14, 3);
        dc.setPenWidth(1);
        dc.setColor(C_CYAN, -1);
        dc.drawRoundedRectangle(bx, by, 44, 14, 3);
        dc.setColor(C_CYAN, -1);
        dc.drawText(mCx, by + 7, Graphics.FONT_XTINY, "DIVE",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Low-power partial update – only refresh the seconds digit
    function onPartialUpdate(dc as Graphics.Dc) as Void {
        var clockTime = System.getClockTime();
        var s = clockTime.sec.format("%02d");
        // Redraw seconds area only
        var cx = mCx;
        var cy = mCy + 22;
        var w  = 60;
        var h  = 20;
        dc.setColor(C_BG, C_BG);
        dc.fillRectangle(cx - w/2, cy - h/2, w, h);
        dc.setColor(C_CYAN, -1);
        dc.drawText(cx, cy, Graphics.FONT_SMALL, s,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function onEnterSleep() as Void {}
    function onExitSleep()  as Void {}
}
