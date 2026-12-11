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
    if (pillHeight <= 4 || pillWidth <= 4) {
        return { fill: "", stroke: "" };
    }

    let w = pillWidth;
    let h = pillHeight;
    let vScale = (earRadius + topRadius > h) ? (h / (earRadius + topRadius)) : 1.0;
    let hScale = (2 * topRadius > w) ? (w / (2 * topRadius)) : 1.0;
    let rScale = Math.min(vScale, hScale);
    let re = Math.max(1, earRadius * rScale);
    let rt = Math.max(1, topRadius * rScale);
    let xOff = earRadius - re;
    let botExt = bottomExtension;

    let stroke = "M " + xOff + " " + (h + botExt)
        + line(xOff, h)
        + arc(re, re, false, xOff + re, h - re)
        + line(xOff + re, rt)
        + arc(rt, rt, true, xOff + re + rt, 0)
        + line(Math.max(xOff + re + rt, xOff + re + w - rt), 0)
        + arc(rt, rt, true, xOff + re + w, rt)
        + line(xOff + re + w, h - re)
        + arc(re, re, false, xOff + w + 2 * re, h)
        + line(xOff + w + 2 * re, h + botExt);

    let fill = stroke + line(xOff, h + botExt);
    return { fill: fill, stroke: stroke };
}

function buildSideIsland(pillWidth, pillHeight, effectiveEar, effectiveCorner, topOffset, overshootExtension) {
    if (pillWidth <= 4 || pillHeight <= 4) {
        return { fill: "", stroke: "" };
    }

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

function buildTierTransition(xTop, xBottom, yJunction, rCorner, rEar, prevY, nextY) {
    let dx = xBottom - xTop;
    let W = Math.abs(dx);
    if (W < 1.0) {
        return line(xTop, yJunction);
    }

    let availTop = Math.max(1.0, yJunction - prevY);
    let availBottom = Math.max(1.0, nextY - yJunction);

    let maxRc = Math.min(rCorner, availTop);
    let maxRe = Math.min(rEar, availBottom);

    let scale = Math.min(1.0, W / (maxRc + maxRe));
    let rc = maxRc * scale;
    let re = maxRe * scale;

    if (dx < 0) {
        // Step to the left (lower tier is wider)
        let midX = (W < (maxRc + maxRe)) ? (xTop - re) : (xBottom + rc);
        return line(xTop, yJunction - re)
            + arc(re, re, true, xTop - re, yJunction)
            + line(midX, yJunction)
            + arc(rc, rc, false, xBottom, yJunction + rc);
    } else {
        // Step to the right (lower tier is narrower)
        let midX = (W < (maxRc + maxRe)) ? (xTop + rc) : (xBottom - re);
        return line(xTop, yJunction - rc)
            + arc(rc, rc, false, xTop + rc, yJunction)
            + line(midX, yJunction)
            + arc(re, re, true, xBottom, yJunction + re);
    }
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

    let hasWidget = p.widgetHeight > 4;
    let hasToast = p.toastHeight > 4;

    let wallPill = xPillLeft + re;
    let wallWidget = xWidgetLeft + re;
    let wallToast = xToastLeft + re;

    if (p.fullWidthMode && !p.isStandalone) {
        let leftExt = p.leftBezelExtension || 0;
        let leftWall = re;
        let stroke = "M " + (leftWall - leftExt) + " " + (topBarHeight + re)
            + line(leftWall, topBarHeight + re)
            + arc(re, re, true, leftWall + re, topBarHeight);

        if (!hasWidget && !hasToast) {
            stroke += line(xRight, topBarHeight)
                + arc(re, re, true, xRight + re, topBarHeight + re)
                + line(xRight + re + rightExt, topBarHeight + re);
        } else {
            let firstTierH = Math.max(1.0, yWidgetBottom - topBarHeight);
            let reEntry = re;
            let rbFinal = rb;
            if (!hasToast) {
                let s = Math.min(1.0, firstTierH / (re + rb));
                reEntry = Math.max(0.5, re * s);
                rbFinal = Math.max(0.5, rb * s);
            } else {
                reEntry = Math.min(re, Math.max(0.5, firstTierH * 0.5));
                let toastTierH = Math.max(1.0, yToastBottom - yWidgetBottom);
                rbFinal = Math.min(rb, Math.max(0.5, toastTierH * 0.5));
            }
            let entryX = Math.max(leftWall + re, wallWidget - reEntry);
            stroke += line(entryX, topBarHeight)
                + arc(reEntry, reEntry, true, wallWidget, topBarHeight + reEntry);
            let currentWall = wallWidget;
            let currentY = yWidgetBottom;
            if (hasToast) {
                stroke += buildTierTransition(wallWidget, wallToast, yWidgetBottom, rb, re, topBarHeight + reEntry, yToastBottom);
                currentWall = wallToast;
                currentY = yToastBottom;
            }
            stroke += line(currentWall, currentY - rbFinal)
                + arc(rbFinal, rbFinal, false, currentWall + rbFinal, currentY)
                + line(xRight, currentY)
                + arc(re, re, true, xRight + re, currentY + re)
                + line(xRight + re + rightExt, currentY + re);
        }

        let fill = stroke
            + line(xRight + re + rightExt, -topExt)
            + line(leftWall - leftExt, -topExt)
            + line(leftWall - leftExt, topBarHeight + re);

        return { fill: fill, stroke: stroke };
    }

    let startX = p.isStandalone ? xWidgetLeft : xPillLeft;
    let stroke = "M " + startX + " " + (-topExt) + line(startX, 0);

    let currentWall, currentY;

    if (p.isStandalone) {
        stroke += arc(re, re, true, wallWidget, re);
        currentWall = wallWidget;
        currentY = yWidgetBottom;
        if (hasToast) {
            stroke += buildTierTransition(wallWidget, wallToast, yWidgetBottom, rb, re, re, yToastBottom);
            currentWall = wallToast;
            currentY = yToastBottom;
        }
    } else if (!hasWidget && !hasToast) {
        // Collapsed pill
        stroke += arc(re, re, true, wallPill, re);
        currentWall = wallPill;
        currentY = topBarHeight;
    } else {
        // TopBar + Widget (and optional Toast)
        stroke += arc(re, re, true, wallPill, re);
        stroke += buildTierTransition(wallPill, wallWidget, topBarHeight, rb, re, re, yWidgetBottom);
        currentWall = wallWidget;
        currentY = yWidgetBottom;
        if (hasToast) {
            stroke += buildTierTransition(wallWidget, wallToast, yWidgetBottom, rb, re, topBarHeight, yToastBottom);
            currentWall = wallToast;
            currentY = yToastBottom;
        }
    }

    stroke += line(currentWall, currentY - rb)
        + arc(rb, rb, false, currentWall + rb, currentY)
        + line(xRight, currentY)
        + arc(re, re, true, xRight + re, currentY + re)
        + line(xRight + re + rightExt, currentY + re);

    let fill = stroke
        + line(xRight + re + rightExt, -topExt)
        + line(startX, -topExt);

    return { fill: fill, stroke: stroke };
}
