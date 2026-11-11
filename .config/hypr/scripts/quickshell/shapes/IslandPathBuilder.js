.pragma library

function arc(rx, ry, clockwise, x, y) {
    let sweep = clockwise ? 1 : 0;
    return " A " + rx + " " + ry + " 0 0 " + sweep + " " + x + " " + y;
}

function line(x, y) {
    return " L " + x + " " + y;
}

function buildTopIsland(hasBottomLeftEar, hasBottomRightEar, pillWidth, pillHeight, earRadius, bottomRadius, topExtension, leftBezelExtension, rightBezelExtension) {
    if (pillHeight <= 4 || pillWidth <= 4) {
        return { fill: "", stroke: "" };
    }

    let w = pillWidth;
    let h = pillHeight;
    let re = (w < 2 * earRadius) ? Math.min(earRadius, Math.max(1, w / 2)) : earRadius;
    let rb = (w < 2 * bottomRadius) ? Math.min(bottomRadius, Math.max(1, w / 2)) : bottomRadius;
    let topExt = topExtension;
    let leftExt = leftBezelExtension;
    let rightExt = rightBezelExtension;

    if (hasBottomLeftEar) {
        let stroke = "M 0 " + (topExt + h + re)
            + line(leftExt, topExt + h + re)
            + arc(re, re, true, leftExt + re, topExt + h)
            + line(Math.max(leftExt + re, leftExt + w - rb), topExt + h)
            + arc(rb, rb, false, leftExt + w, topExt + h - rb)
            + line(leftExt + w, topExt + re)
            + arc(re, re, true, leftExt + w + re, topExt)
            + line(leftExt + w + re, 0);

        let fill = "M 0 0"
            + line(0, topExt + h + re)
            + stroke.substring(stroke.indexOf(" L "))
            + line(0, 0);

        return { fill: fill, stroke: stroke };
    }

    if (hasBottomRightEar && !hasBottomLeftEar) {
        let stroke = "M 0 0"
            + line(0, topExt)
            + arc(re, re, true, re, topExt + re)
            + line(re, topExt + h - rb)
            + arc(rb, rb, false, re + rb, topExt + h)
            + line(Math.max(re + rb, w), topExt + h)
            + arc(re, re, true, w + re, topExt + h + re)
            + line(w + re + rightExt, topExt + h + re);

        let fill = stroke
            + line(w + re + rightExt, 0)
            + line(0, 0);

        return { fill: fill, stroke: stroke };
    }

    // Interior Island (!hasBottomLeftEar && !hasBottomRightEar)
    let stroke = "M 0 0"
        + line(0, topExt)
        + arc(re, re, true, re, topExt + re)
        + line(re, topExt + h - rb)
        + arc(rb, rb, false, re + rb, topExt + h)
        + line(Math.max(re + rb, w + re - rb), topExt + h)
        + arc(rb, rb, false, w + re, topExt + h - rb)
        + line(w + re, topExt + re)
        + arc(re, re, true, w + 2 * re, topExt)
        + line(w + 2 * re, 0);

    let fill = stroke + line(0, 0);
    return { fill: fill, stroke: stroke };
}

function buildBottomIsland(pillWidth, pillHeight, earRadius, topRadius, bottomExtension) {
    let w = pillWidth;
    let h = pillHeight;
    let re = earRadius;
    let rt = topRadius;
    let botExt = bottomExtension;

    let stroke = "M 0 " + (h + botExt)
        + line(0, h)
        + arc(re, re, false, re, h - re)
        + line(re, rt)
        + arc(rt, rt, true, re + rt, 0)
        + line(Math.max(re + rt, w + re - rt), 0)
        + arc(rt, rt, true, w + re, rt)
        + line(w + re, h - re)
        + arc(re, re, false, w + 2 * re, h)
        + line(w + 2 * re, h + botExt);

    let fill = stroke + line(0, h + botExt);
    return { fill: fill, stroke: stroke };
}

function buildSideIsland(pillWidth, pillHeight, effectiveEar, effectiveCorner, topOffset, overshootExtension) {
    let w = pillWidth;
    let h = pillHeight;
    let re = effectiveEar;
    let rc = effectiveCorner;
    let topOff = topOffset;
    let ext = overshootExtension;

    let stroke = "M 0 0"
        + line(ext, 0)
        + arc(re, re, false, ext + re, topOff)
        + line(ext + Math.max(re, w - rc), topOff)
        + arc(rc, rc, true, ext + w, topOff + rc)
        + line(ext + w, Math.max(topOff + rc, topOff + h - rc))
        + arc(rc, rc, true, ext + Math.max(re, w - rc), topOff + h)
        + line(ext + re, topOff + h)
        + arc(re, re, false, ext, topOff + h + re)
        + line(0, topOff + h + re);

    let fill = stroke + line(0, 0);
    return { fill: fill, stroke: stroke };
}

function buildLivingRightIsland(p) {
    if (p.currentBoxW <= 4 || (!p.isStandalone && p.topBarHeight <= 4) || (p.isStandalone && p.widgetHeight <= 4)) {
        return { fill: "", stroke: "" };
    }

    let pillW = p.isStandalone ? p.widgetWidth : p.pillWidth;
    let re = (pillW < 2 * p.earRadius) ? Math.min(p.earRadius, Math.max(1, pillW / 2)) : p.earRadius;
    let rb = (pillW < 2 * p.bottomRadius) ? Math.min(p.bottomRadius, Math.max(1, pillW / 2)) : p.bottomRadius;
    let topExt = p.topExtension;
    let rightExt = p.rightBezelExtension;
    let xRight = p.xRight;
    let xPillLeft = p.xPillLeft;
    let xWidgetLeft = p.xWidgetLeft;
    let xToastLeft = p.xToastLeft;
    let topBarHeight = p.topBarHeight;
    let yWidgetBottom = p.yWidgetBottom;
    let yToastBottom = p.yToastBottom;

    let startX = p.isStandalone ? xWidgetLeft : xPillLeft;
    let stroke = "M " + startX + " " + (-topExt) + line(startX, 0);

    if (p.isStandalone) {
        stroke += arc(re, re, true, xWidgetLeft + re, re)
            + line(xWidgetLeft + re, yWidgetBottom - rb)
            + arc(rb, rb, false, xWidgetLeft + re + rb, yWidgetBottom)
            + line(xRight, yWidgetBottom)
            + arc(re, re, true, xRight + re, yWidgetBottom + re)
            + line(xRight + re + rightExt, yWidgetBottom + re);
    } else if (p.isCollapsed) {
        stroke += arc(re, re, true, xPillLeft + re, re)
            + line(xPillLeft + re, topBarHeight - rb)
            + arc(rb, rb, false, xPillLeft + re + rb, topBarHeight)
            + line(xRight, topBarHeight)
            + arc(re, re, true, xRight + re, topBarHeight + re)
            + line(xRight + re + rightExt, topBarHeight + re);
    } else if (p.isNarrower) {
        let xWEdge = Math.min(xRight, Math.max(xPillLeft + re, xWidgetLeft + re));
        let xWCorner = Math.min(xRight, Math.max(xPillLeft + re + rb, xWidgetLeft + re + rb));
        stroke += arc(re, re, true, xPillLeft + re, re)
            + line(xPillLeft + re, topBarHeight - rb)
            + arc(rb, rb, false, xPillLeft + re + rb, topBarHeight)
            + line(Math.min(xRight, Math.max(xPillLeft + re + rb, xWidgetLeft)), topBarHeight)
            + arc(re, re, true, xWEdge, topBarHeight + re)
            + line(xWEdge, Math.max(topBarHeight + re, yWidgetBottom - rb))
            + arc(rb, rb, false, xWCorner, yWidgetBottom)
            + line(xRight, yWidgetBottom)
            + arc(re, re, true, xRight + re, yWidgetBottom + re)
            + line(xRight + re + rightExt, yWidgetBottom + re);
    } else if (p.isWider) {
        stroke += arc(re, re, true, xPillLeft + re, re)
            + line(xPillLeft + re, Math.max(re, topBarHeight - re))
            + arc(re, re, true, xPillLeft, topBarHeight)
            + line(xWidgetLeft + re + rb, topBarHeight)
            + arc(rb, rb, false, xWidgetLeft + re, topBarHeight + rb)
            + line(xWidgetLeft + re, Math.max(topBarHeight + rb, yWidgetBottom - rb))
            + arc(rb, rb, false, xWidgetLeft + re + rb, yWidgetBottom)
            + line(xRight, yWidgetBottom)
            + arc(re, re, true, xRight + re, yWidgetBottom + re)
            + line(xRight + re + rightExt, yWidgetBottom + re);
    } else if (p.hasSteppedToastWide) {
        let xTEdge = Math.min(xRight, Math.max(xWidgetLeft + re, xToastLeft + re));
        let xTCorner = Math.min(xRight, Math.max(xWidgetLeft + re + rb, xToastLeft + re + rb));
        stroke += arc(re, re, true, xPillLeft + re, re)
            + line(xPillLeft + re, Math.max(re, topBarHeight - re))
            + arc(re, re, true, xPillLeft, topBarHeight)
            + line(xWidgetLeft + re + rb, topBarHeight)
            + arc(rb, rb, false, xWidgetLeft + re, topBarHeight + rb)
            + line(xWidgetLeft + re, Math.max(topBarHeight + rb, yWidgetBottom - rb))
            + arc(rb, rb, false, xWidgetLeft + re + rb, yWidgetBottom)
            + line(Math.min(xRight, Math.max(xWidgetLeft + re + rb, xToastLeft)), yWidgetBottom)
            + arc(re, re, true, xTEdge, yWidgetBottom + re)
            + line(xTEdge, Math.max(yWidgetBottom + re, yToastBottom - rb))
            + arc(rb, rb, false, xTCorner, yToastBottom)
            + line(xRight, yToastBottom)
            + arc(re, re, true, xRight + re, yToastBottom + re)
            + line(xRight + re + rightExt, yToastBottom + re);
    } else {
        // hasSteppedToastNarrow
        let xWEdge = Math.min(xRight, Math.max(xPillLeft + re, xWidgetLeft + re));
        let xWCorner = Math.min(xRight, Math.max(xPillLeft + re + rb, xWidgetLeft + re + rb));
        let xTEdge = Math.min(xRight, Math.max(xWidgetLeft + re, xToastLeft + re));
        let xTCorner = Math.min(xRight, Math.max(xWidgetLeft + re + rb, xToastLeft + re + rb));
        stroke += arc(re, re, true, xPillLeft + re, re)
            + line(xPillLeft + re, topBarHeight - rb)
            + arc(rb, rb, false, xPillLeft + re + rb, topBarHeight)
            + line(Math.min(xRight, Math.max(xPillLeft + re + rb, xWidgetLeft)), topBarHeight)
            + arc(re, re, true, xWEdge, topBarHeight + re)
            + line(xWEdge, Math.max(topBarHeight + re, yWidgetBottom - rb))
            + arc(rb, rb, false, xWCorner, yWidgetBottom)
            + line(Math.min(xRight, Math.max(xWidgetLeft + re + rb, xToastLeft)), yWidgetBottom)
            + arc(re, re, true, xTEdge, yWidgetBottom + re)
            + line(xTEdge, Math.max(yWidgetBottom + re, yToastBottom - rb))
            + arc(rb, rb, false, xTCorner, yToastBottom)
            + line(xRight, yToastBottom)
            + arc(re, re, true, xRight + re, yToastBottom + re)
            + line(xRight + re + rightExt, yToastBottom + re);
    }

    let fill = stroke
        + line(xRight + re + rightExt, -topExt)
        + line(startX, -topExt);

    return { fill: fill, stroke: stroke };
}
