.pragma library

function safeClamp(pos, size, margin) {
    let minCenter = margin;
    let maxCenter = size - margin;
    if (minCenter <= maxCenter) {
        return Math.max(minCenter, Math.min(maxCenter, pos));
    } else {
        let ratio = Math.max(0, Math.min(1, pos / size));
        return minCenter + ratio * (maxCenter - minCenter);
    }
}

function getTargetY(idx, activeIdx, h_ac, h_in, itemSpacing) {
    let y = 0;
    for (let i = 0; i < idx; i++) {
        y += (i === activeIdx ? h_ac : h_in) + itemSpacing;
    }
    return y;
}

function computeActiveMaskAABB(isSidebarVisible, scX, scY, scW, scH, sidebarW, currentExtraWidth, baseSidebarH, currentExtraLength, buffer, rot) {
    if (!isSidebarVisible) return Qt.rect(0, 0, 0, 0);
    let cw = scW;
    let ch = scH;
    let cx = scX + cw / 2;
    let cy = scY + ch / 2;

    let innerW = sidebarW + currentExtraWidth;
    let innerH = baseSidebarH + currentExtraLength;

    let relMinX = -cw / 2 - buffer;
    let relMaxX = -cw / 2 + innerW + buffer;
    let relMinY = -innerH / 2 - buffer;
    let relMaxY = innerH / 2 + buffer;

    let aabbX = 0, aabbY = 0, aabbW = 0, aabbH = 0;

    if (rot === 0) {
        aabbX = cx + relMinX;
        aabbY = cy + relMinY;
        aabbW = relMaxX - relMinX;
        aabbH = relMaxY - relMinY;
    } else if (rot === 180) {
        aabbX = cx - relMaxX;
        aabbY = cy - relMaxY;
        aabbW = relMaxX - relMinX;
        aabbH = relMaxY - relMinY;
    } else if (rot === -90) {
        aabbX = cx + relMinY;
        aabbY = cy - relMaxX;
        aabbW = relMaxY - relMinY;
        aabbH = relMaxX - relMinX;
    } else {
        aabbW = innerW + buffer * 2;
        aabbH = innerH + buffer * 2;
        aabbX = cx - aabbW / 2;
        aabbY = cy - aabbH / 2;
    }

    return Qt.rect(aabbX, aabbY, aabbW, aabbH);
}

function computePeekMaskAABB(isPeekVisible, pbX, pbY, pbW, pbH, buffer, rot) {
    if (!isPeekVisible) return Qt.rect(0, 0, 0, 0);
    let pw = pbW;
    let ph = pbH;
    let cx = pbX + pw / 2;
    let cy = pbY + ph / 2;

    let aabbX = 0, aabbY = 0, aabbW = 0, aabbH = 0;

    if (rot === -90) {
        aabbX = cx - ph / 2 - buffer;
        aabbY = cy - pw / 2 - buffer;
        aabbW = ph + buffer * 2;
        aabbH = pw + buffer * 2;
    } else {
        aabbX = cx - pw / 2 - buffer;
        aabbY = cy - ph / 2 - buffer;
        aabbW = pw + buffer * 2;
        aabbH = ph + buffer * 2;
    }
    return Qt.rect(aabbX, aabbY, aabbW, aabbH);
}
