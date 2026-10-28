.pragma library

function extractNotificationData(n, currentUid) {
    let extractedActions = [];
    if (n.actions && n.actions.length > 0) {
        if (typeof n.actions[0] === "string") {
            for (let i = 0; i < n.actions.length; i += 2) {
                let actionId = n.actions[i] || "";
                let actionText = (i + 1 < n.actions.length && n.actions[i + 1]) ? n.actions[i + 1] : actionId;
                if (actionId !== "default" && actionId !== "") {
                    extractedActions.push({ "id": actionId, "text": actionText });
                }
            }
        } else {
            for (let i = 0; i < n.actions.length; i++) {
                let act = n.actions[i];
                if (!act) continue;
                let actionId = act.identifier !== undefined ? act.identifier : (act.key !== undefined ? act.key : (act.id !== undefined ? act.id : ""));
                let actionText = act.text !== undefined ? act.text : (act.label !== undefined ? act.label : (act.name !== undefined ? act.name : String(actionId)));
                if (String(actionId) !== "default" && String(actionId) !== "") {
                    extractedActions.push({ "id": String(actionId), "text": String(actionText) });
                }
            }
        }
    }

    let hints = n.hints || {};
    let desktopEntry = hints["desktop-entry"] || "";
    let senderPid = hints["sender-pid"] || hints["pid"] || hints["x-kde-originating-pid"] || 0;
    let urgencyVal = hints["urgency"] !== undefined ? hints["urgency"] : 1;
    let imgPath = hints["image-path"] || hints["image_path"] || hints["image_data"] || "";
    if (imgPath === "" && n.image !== undefined && n.image !== null) imgPath = n.image;

    return {
        "appName":      n.appName  !== "" ? n.appName  : "System",
        "summary":      n.summary  !== "" ? n.summary  : "No Title",
        "body":         n.body     !== "" ? n.body     : "",
        "iconPath":     n.appIcon  !== "" ? n.appIcon  : "",
        "imagePath":    imgPath,
        "desktopEntry": desktopEntry,
        "senderPid":    senderPid,
        "urgency":      urgencyVal,
        "timestamp":    Date.now(),
        "actionsJson":  JSON.stringify(extractedActions),
        "uid":          currentUid,
        "seen":         false
    };
}

function computeTargetOrderUids(items, isGrouped) {
    if (!isGrouped) {
        items.sort(function(a, b) {
            return (b.timestamp || 0) - (a.timestamp || 0);
        });
        return items.map(function(item) { return item.uid; });
    }

    let groups = {};
    let groupNames = [];
    for (let i = 0; i < items.length; i++) {
        let item = items[i];
        let app = item.appName || "System";
        if (!groups[app]) {
            groups[app] = [];
            groupNames.push(app);
        }
        groups[app].push(item);
    }

    for (let app in groups) {
        groups[app].sort(function(a, b) {
            return (b.timestamp || 0) - (a.timestamp || 0);
        });
    }

    groupNames.sort(function(a, b) {
        let latestA = groups[a][0] ? (groups[a][0].timestamp || 0) : 0;
        let latestB = groups[b][0] ? (groups[b][0].timestamp || 0) : 0;
        return latestB - latestA;
    });

    let targetUids = [];
    for (let i = 0; i < groupNames.length; i++) {
        let grp = groups[groupNames[i]];
        for (let j = 0; j < grp.length; j++) {
            targetUids.push(grp[j].uid);
        }
    }
    return targetUids;
}
